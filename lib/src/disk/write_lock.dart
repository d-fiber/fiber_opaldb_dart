// Copyright (C) 2026 Fiber
//
// All rights reserved. This script, including its code and logic, is the
// exclusive property of Fiber. Redistribution, reproduction,
// or modification of any part of this script is strictly prohibited
// without prior written permission from Fiber.
//
// Conditions of use:
// - The code may not be copied, duplicated, or used, in whole or in part,
//   for any purpose without explicit authorization.
// - Redistribution of this code, with or without modification, is not
//   permitted unless expressly agreed upon by Fiber.
// - The name "Fiber" and any associated branding, logos, or
//   trademarks may not be used to endorse or promote derived products
//   or services without prior written approval.
//
// Disclaimer:
// THIS SCRIPT AND ITS CODE ARE PROVIDED "AS IS" WITHOUT WARRANTY OF ANY KIND,
// EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO WARRANTIES OF MERCHANTABILITY,
// FITNESS FOR A PARTICULAR PURPOSE, OR NON-INFRINGEMENT. IN NO EVENT SHALL
// Fiber BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL,
// EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING BUT NOT LIMITED TO LOSS OF USE,
// DATA, PROFITS, OR BUSINESS INTERRUPTION) ARISING OUT OF OR RELATED TO THE USE
// OR INABILITY TO USE THIS SCRIPT, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
//
// Unauthorized copying or reproduction of this script, in whole or in part,
// is a violation of applicable intellectual property laws and will result
// in legal action.

import 'dart:async';
import 'dart:ffi';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'package:path/path.dart' as p;

import 'disk_sync.dart';
import 'native.dart';

/// The lock of one file of a tree, held by one writer at a time across the
/// isolates and the processes of the machine.
///
/// A save reads the date of a file, compares it with its read and writes; two
/// writers doing that at once would both see the old date and the second
/// would erase the first's change. The lock makes the comparison and the write
/// one step. Within an isolate, the holders of a path wait in turn; across
/// the isolates and the processes, an exclusive lock on the lock file at
/// that path makes them wait too.
///
/// A tree keeps its lock files in `.opaldb/local/locks/` ([fileOf]), which
/// a `.gitignore` of its own keeps out of git: the lock lives with the
/// folder it guards, inside the sandbox of an app on iOS and Android, and
/// every program that opens the folder takes the same one, whatever its
/// temporary folder. A lock file that `git clean -fdx` removes while a
/// holder waits for it is not trusted: the engine locks the file the path
/// names once the lock is taken.
///
/// The lock is the engine's (`opaldb_lock_take` of `opaldb-ffi`), a lock
/// of the open file, `fcntl(F_OFD_SETLK)`: the lock of the process that
/// `RandomAccessFile.lock` takes is given to every isolate of the program
/// alike, so two isolates writing one journal at once would mix their
/// writes. The engine's lock excludes two isolates as it excludes two
/// programs, a program holding the lock of the process included. An
/// isolate never blocks its thread on it: it tries, and tries again a
/// moment later while another holder has it.
///
/// ```dart
/// await WriteLock(WriteLock.fileOf('my.library', name: 'crypto')).hold(write);
/// ```
final class WriteLock {
  /// The lock of the lock file at [path], the same instance for every
  /// spelling of it, a link to one of its folders included, and on macOS
  /// two cases or two normalizations of one name, which the file system
  /// spells alike.
  factory WriteLock(String path) {
    final canonical = p.canonicalize(_resolved(path));
    return _locks.putIfAbsent(canonical, () => WriteLock._(canonical));
  }

  /// The lock of the canonical [_path].
  WriteLock._(this._path);

  /// The lock file [name] of the tree in [treeFolder]:
  /// `.opaldb/local/locks/<name>.lock`.
  ///
  /// `.opaldb/local/` holds what stays on this machine, and a lock taken
  /// on such a file first writes `.opaldb/local/.gitignore`, which ignores
  /// the whole folder, itself included, so that nothing of it is ever
  /// committed, without touching a `.gitignore` of the developer.
  ///
  /// ```dart
  /// WriteLock.fileOf('my.library', name: 'crypto');
  /// // 'my.library/.opaldb/local/locks/crypto.lock'
  /// ```
  static String fileOf(String treeFolder, {required String name}) =>
      p.join(treeFolder, '.opaldb', _localFolder, _locksFolder, '$name.lock');

  /// The folder of a tree that stays on this machine, under `.opaldb`.
  static const _localFolder = 'local';

  /// The folder of the lock files, under [_localFolder].
  static const _locksFolder = 'locks';

  /// [path] with every link of its longest part that exists resolved, and
  /// the letters of that part as the disk writes them.
  ///
  /// The lock is named after its path: a tree opened through a link to its
  /// folder, or `/tmp` and `/private/tmp` on macOS, or another case of its
  /// letters on a disk that ignores case, would otherwise take a lock of
  /// its own for the same journal, and two saves would both read before
  /// either wrote, the second erasing the first. The journal itself may
  /// not exist yet, so the part after the longest that exists is kept as
  /// written.
  static String _resolved(String path) {
    var existing = p.normalize(p.absolute(path));
    final missing = <String>[];
    while (true) {
      try {
        final real = Directory(existing).resolveSymbolicLinksSync();
        return p.joinAll([real, ...missing.reversed]);
      } on FileSystemException {
        final parent = p.dirname(existing);
        if (parent == existing) return path;
        missing.add(p.basename(existing));
        existing = parent;
      }
    }
  }

  /// The canonical path the lock guards.
  final String _path;

  /// The end of the last holding asked for, which the next one waits for.
  Future<void> _holding = Future.value();

  /// Runs [action] while holding the lock, and returns what it returns.
  ///
  /// The lock is given back when [action] ends, by a value or by an error,
  /// and the error goes on to the caller. [action] runs in a zone that says
  /// it holds the lock, and a holding asked from that zone, by [action] or
  /// by any code it awaits, runs at once instead of waiting for itself: a
  /// transaction of a tree holds the lock of its journal for its whole
  /// body, and the saves of that body take it again.
  ///
  /// ```dart
  /// await lock.hold(() => lock.hold(write)); // runs write, holding it once
  /// ```
  Future<T> hold<T>(FutureOr<T> Function() action) {
    final outer = Zone.current[_heldKey];
    final within = outer is _Holding ? outer : null;
    if (within != null && within.holds(this)) return Future.sync(action);
    final previous = _holding;
    final done = Completer<void>();
    _holding = done.future;
    return previous.then((_) async {
      try {
        final taken = await _take();
        final holding = _Holding(this, taken: taken, outer: within);
        try {
          return await runZoned(() => Future.sync(action), zoneValues: {_heldKey: holding});
        } finally {
          holding.isHeld = false;
          opaldbLockGiveBack(taken);
        }
      } finally {
        done.complete();
      }
    });
  }

  /// The key under which a zone keeps the holdings its code runs in.
  static final _heldKey = Object();

  /// Checks, right before a write, that every lock the code runs within
  /// ([hold]) is still the lock every other holder takes.
  ///
  /// A lock file removed while it is held, as `git clean -fdx` removes
  /// `.opaldb/local/` with the locks in it, leaves this holder locking a
  /// file no other holder opens, while another program creates and locks
  /// a new file of the same name: both would write one journal at once.
  /// The engine then locks the file the path names now, at once, and the
  /// writer reads its journals again before it writes, as every write of a
  /// tree does after this check, so that what another program wrote
  /// meanwhile is never taken for the tail of a crash. Code that holds no
  /// lock passes.
  ///
  /// Throws a [FileSystemException] when another holder has the lock file
  /// its path names now, before anything is written, and when the lock
  /// cannot be checked.
  ///
  /// ```dart
  /// await lock.hold(() {
  ///   WriteLock.keepHeld();
  ///   journal.writeAsBytesSync(bytes, mode: FileMode.append);
  /// });
  /// ```
  static void keepHeld() {
    final zone = Zone.current[_heldKey];
    for (var holding = zone is _Holding ? zone : null; holding != null; holding = holding.outer) {
      if (!holding.isHeld) continue;
      final code = opaldbLockKeep(holding.taken);
      if (code == 2) holding.lock._ignoreLocalFolder();
      if (code > 0) continue;
      throw FileSystemException(
        code == 0
            ? 'The lock of this file was removed while it was held, by git clean -fdx or by hand, '
                  'and another program holds it now: nothing was written. Save again, and flush '
                  'before cleaning the folder.'
            : 'The lock of this file could not be checked',
        holding.lock._path,
      );
    }
  }

  /// Takes the lock of the engine for [_path], trying again after a wait
  /// that grows from one millisecond to [_longestWait] while another
  /// holder has it, and gives the number that names it.
  ///
  /// Throws a [FileSystemException] when the lock file cannot be created
  /// or locked.
  Future<int> _take() async {
    _ignoreLocalFolder();
    var wait = const Duration(milliseconds: 1);
    while (true) {
      final taken = using((arena) {
        final held = arena<Uint64>();
        final code = opaldbLockTake(
          _path.toNativeUtf8(allocator: arena).cast(),
          held,
        );
        return code == 1 ? held.value : code;
      });
      if (taken > 0) return taken;
      if (taken < 0) {
        throw FileSystemException(
          'The lock of this file could not be taken',
          _path,
        );
      }
      await Future<void>.delayed(wait);
      if (wait < _longestWait) wait *= 2;
    }
  }

  /// Writes the `.gitignore` of the local folder of a tree when [_path]
  /// lies in it ([fileOf]), unless it is there already: at each take, since
  /// `git clean -fdx` removes the folder, the `.gitignore` with it.
  void _ignoreLocalFolder() {
    final locks = p.dirname(_path);
    final local = p.dirname(locks);
    if (p.basename(locks) != _locksFolder ||
        p.basename(local) != _localFolder ||
        p.basename(p.dirname(local)) != '.opaldb') {
      return;
    }
    writeFileOnce(File(p.join(local, '.gitignore')), text: '*\n');
  }

  /// The longest wait between two tries of a lock another holder has.
  static const _longestWait = Duration(milliseconds: 50);

  /// The lock of each canonical path of this isolate.
  static final Map<String, WriteLock> _locks = {};
}

/// Writes [text] into [file] unless it exists, in one step, by a temporary
/// file of a name of its own renamed over it: several programs may write
/// the same [file] at once, and the last rename leaves the same text. A
/// failure leaves [file] as it was, for the next call.
///
/// ```dart
/// writeFileOnce(File('my.library/.gitattributes'), text: text);
/// ```
void writeFileOnce(File file, {required String text}) {
  if (file.existsSync()) return;
  try {
    file.parent.createSync(recursive: true);
    File(
        p.join(
          file.parent.path,
          '.${p.basename(file.path)}.$pid.${_random.nextInt(1 << 32)}.tmp',
        ),
      )
      ..writeAsStringSync(text)
      ..renameSync(file.path);
  } on FileSystemException {
    return;
  }
}

/// The source of the names of the temporary files of [writeFileOnce].
final _random = Random();

/// Writes [text] into [file] in one step, as [replaceFileAtomically] does,
/// and leaves alone a [file] that already holds [text], so its date does not
/// move for nothing.
///
/// It reads [file] to compare; a caller that knows the file holds another
/// text calls [replaceFileAtomically] instead.
///
/// ```dart
/// writeFileAtomically(File('my.library/bookstore.xml'), text: text);
/// ```
void writeFileAtomically(File file, {required String text}) {
  if (file.existsSync() && file.readAsStringSync() == text) return;
  replaceFileAtomically(file, text: text);
}

/// Writes [text] into [file] in one step, without reading it first: a reader
/// sees the old text or the new one, never half of it.
///
/// The text goes into a hidden file beside [file], `.<name>.tmp`, forced to
/// the disk past the cache of the drive, then replaces it by a rename,
/// which a file system does at once, and the folder is forced too
/// ([DiskSync]), so that a power cut leaves the old text or the new one. The
/// folders of [file] are created when missing.
///
/// ```dart
/// replaceFileAtomically(File('my.library/bookstore.xml'), text: text);
/// ```
void replaceFileAtomically(File file, {required String text}) {
  file.parent.createSync(recursive: true);
  final hidden = File(p.join(file.parent.path, '.${p.basename(file.path)}.tmp'))..writeAsStringSync(text);
  DiskSync.file(hidden);
  hidden.renameSync(file.path);
  DiskSync.folder(file.parent);
}

/// Writes [bytes] into [file] in one step, as [replaceBytesAtomically]
/// does, and leaves alone a [file] that already holds [bytes].
///
/// It reads [file] to compare; a caller that knows the file holds other
/// bytes calls [replaceBytesAtomically] instead.
///
/// ```dart
/// writeBytesAtomically(File('my.library/bookstore.xml'), bytes: bytes);
/// ```
void writeBytesAtomically(File file, {required Uint8List bytes}) {
  if (file.existsSync() && sameBytes(file.readAsBytesSync(), second: bytes)) return;
  replaceBytesAtomically(file, bytes: bytes);
}

/// Writes [bytes] into [file] in one step, without reading it first, by a
/// hidden file beside it renamed over it, as [replaceFileAtomically] writes
/// a text.
///
/// ```dart
/// replaceBytesAtomically(File('my.library/bookstore.xml'), bytes: bytes);
/// ```
void replaceBytesAtomically(File file, {required Uint8List bytes}) {
  file.parent.createSync(recursive: true);
  final hidden = File(p.join(file.parent.path, '.${p.basename(file.path)}.tmp'))..writeAsBytesSync(bytes);
  DiskSync.file(hidden);
  hidden.renameSync(file.path);
  DiskSync.folder(file.parent);
}

/// Whether [first] and [second] hold the same bytes, compared eight at a
/// time where both start on a boundary of eight.
///
/// ```dart
/// sameBytes(Uint8List.fromList([1, 2]), second: Uint8List.fromList([1, 2])); // true
/// ```
bool sameBytes(Uint8List first, {required Uint8List second}) {
  if (identical(first, second)) return true;
  final length = first.length;
  if (length != second.length) return false;
  var index = 0;
  if (first.offsetInBytes % 8 == 0 && second.offsetInBytes % 8 == 0) {
    final words = length ~/ 8;
    final a = Uint64List.view(first.buffer, first.offsetInBytes, words);
    final b = Uint64List.view(second.buffer, second.offsetInBytes, words);
    for (var word = 0; word < words; word++) {
      if (a[word] != b[word]) return false;
    }
    index = words * 8;
  }
  for (; index < length; index++) {
    if (first[index] != second[index]) return false;
  }
  return true;
}

/// One holding of a [WriteLock], which the zone of its action keeps, and
/// the holding it runs within, if any.
///
/// A holding ends with its action: code of that zone that runs later, a
/// listener of a stream or a timer made inside, waits for the lock as any
/// other code does.
final class _Holding {
  /// The holding of [lock], taken as [taken], inside [outer].
  _Holding(this.lock, {required this.taken, required this.outer});

  /// The lock held.
  final WriteLock lock;

  /// The number the engine names the lock taken by.
  final int taken;

  /// The holding this one runs within, or `null`.
  final _Holding? outer;

  /// Whether the action still runs, holding [lock].
  bool isHeld = true;

  /// Whether [held] is held by this holding or one it runs within.
  bool holds(WriteLock held) {
    for (_Holding? holding = this; holding != null; holding = holding.outer) {
      if (holding.isHeld && identical(holding.lock, held)) return true;
    }
    return false;
  }
}
