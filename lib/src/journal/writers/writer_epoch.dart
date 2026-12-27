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

import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:meta/meta.dart';
import 'package:path/path.dart' as p;

import '../../disk/write_lock.dart';
import '../../identity/odb_stamp.dart';
import '../../nodes/ops/node_bytes.dart';
import '../folder/journal_folder.dart';

/// The journal one author of a clone appends to, and how it stood after
/// the last write there, as `.opaldb/local/writers/<author>.json` keeps it,
/// a file git ignores.
///
/// git may take a journal back to an older state, or to another one, at any
/// time: a checkout of another branch, a reset, a stash, a rebase. A writer
/// that then appended to it would write a history no other branch holds,
/// and the next merge of the two branches would meet one binary file
/// changed on both sides. A writer therefore appends to its journal only
/// when the journal is exactly as its last write left it ([isOn]): same
/// generation, same length, same last bytes. Otherwise it starts a new
/// journal under a new id, an epoch, and never touches the old one again,
/// so that every journal only ever grows along every branch.
///
/// The id is drawn at random, so that two clones, or two branches of one
/// clone, never write one journal. The [fingerprint] ties the file to the
/// folder it lives in: a folder copied elsewhere, with this file, starts a
/// new epoch instead of writing the journal of the original.
///
/// ```dart
/// final epoch = WriterEpoch.read(file) ?? WriterEpoch.fresh(fingerprint);
/// epoch.isOn(journals); // true when the journal is as it was left
/// ```
@immutable
final class WriterEpoch {
  /// The id of the journal, `.nodes/<id>.<generation>.log`, and of every
  /// stamp of this epoch.
  final String id;

  /// What tells the folder this epoch was made in from a copy of it.
  final String fingerprint;

  /// The generation of the journal after the last write, 0 before any.
  final int generation;

  /// The length of the journal after the last write.
  final int length;

  /// How many bytes at the end of the journal [tail] covers, 64 KiB at most.
  final int tailLength;

  /// The CRC-32 of the last [tailLength] bytes of the journal.
  final int tail;

  /// The time of the latest stamp of the clock after the last write.
  final int wall;

  /// The counter of the latest stamp of the clock after the last write.
  final int counter;

  /// The most bytes [tail] covers.
  static const tailMost = 64 * 1024;

  /// The epoch [id] of the folder [fingerprint], whose journal stood at
  /// generation [generation], [length] bytes long and ending with
  /// [tailLength] bytes of CRC-32 [tail], after its last write, the clock
  /// of its writer at [wall] and [counter] then.
  const WriterEpoch({
    required this.id,
    required this.fingerprint,
    required this.generation,
    required this.length,
    required this.tailLength,
    required this.tail,
    required this.wall,
    required this.counter,
  });

  /// A new epoch of the folder [fingerprint], with a new id, that has
  /// written nothing yet, its clock going on from [clock].
  factory WriterEpoch.fresh({required String fingerprint, required OdbStamp clock}) => WriterEpoch(
    id: newId(),
    fingerprint: fingerprint,
    generation: 0,
    length: 0,
    tailLength: 0,
    tail: 0,
    wall: clock.wall,
    counter: clock.counter,
  );

  /// The epoch [file] holds, or `null` for a file that is missing or does
  /// not read, which a new epoch replaces.
  static WriterEpoch? read(File file) {
    try {
      final json = jsonDecode(file.readAsStringSync());
      if (json case {
        'id': final String id,
        'fingerprint': final String fingerprint,
        'generation': final int generation,
        'length': final int length,
        'tailLength': final int tailLength,
        'tail': final int tail,
        'wall': final int wall,
        'counter': final int counter,
      }) {
        return WriterEpoch(
          id: id,
          fingerprint: fingerprint,
          generation: generation,
          length: length,
          tailLength: tailLength,
          tail: tail,
          wall: wall,
          counter: counter,
        );
      }
    } on FileSystemException {
      return null;
    } on FormatException {
      return null;
    }
    return null;
  }

  /// A new id: 16 random bytes in base64url without padding, which never
  /// holds a dot, so that it names a journal.
  static String newId() {
    final random = Random.secure();
    final bytes = Uint8List.fromList([
      for (var index = 0; index < 16; index++) random.nextInt(256),
    ]);
    return base64Url.encode(bytes).replaceAll('=', '');
  }

  /// The latest stamp of the clock after the last write.
  OdbStamp get clock => OdbStamp(wall: wall, counter: counter, replica: id);

  /// Whether the journal of this epoch in [journals] stands as the last
  /// write left it: no generation of it before any write, or its latest
  /// generation the one written, of the length written, ending with the
  /// bytes written.
  bool isOn(JournalFolder journals) {
    final generations = journals.generationsOf(id).toList();
    if (generation == 0) return generations.isEmpty;
    if (generations.isEmpty || generations.reduce(max) != generation) return false;
    final journal = journals.journalOf(generation, replica: id);
    try {
      if (journal.lengthSync() != length) return false;
      final bytes = JournalFolder.range(file: journal, start: length - tailLength, end: length);
      return bytes.length == tailLength && crc32(bytes: bytes) == tail;
    } on FileSystemException {
      return false;
    }
  }

  /// This epoch after a write that left its journal at [generation],
  /// [length] bytes long, ending with [end], its clock at [clock].
  WriterEpoch after({
    required int generation,
    required int length,
    required Uint8List end,
    required OdbStamp clock,
  }) {
    final tail = end.length <= tailMost ? end : Uint8List.sublistView(end, end.length - tailMost);
    return WriterEpoch(
      id: id,
      fingerprint: fingerprint,
      generation: generation,
      length: length,
      tailLength: tail.length,
      tail: crc32(bytes: tail),
      wall: clock.wall,
      counter: clock.counter,
    );
  }

  /// Writes this epoch to [file], by a rename, without forcing it to the
  /// disk: an epoch lost to a power cut, or cut short, reads as none or
  /// as one the journal does not match, and the writer starts a new one,
  /// which is always safe.
  void write(File file) {
    file.parent.createSync(recursive: true);
    File('${file.path}.writing')
      ..writeAsStringSync(
        jsonEncode({
          'id': id,
          'fingerprint': fingerprint,
          'generation': generation,
          'length': length,
          'tailLength': tailLength,
          'tail': tail,
          'wall': wall,
          'counter': counter,
        }),
      )
      ..renameSync(file.path);
  }

  /// The fingerprint of the tree in [treeFolder]: its canonical path, and
  /// the id and the time of change of `.opaldb/local/clone`, a file made
  /// once with a random id.
  ///
  /// A copy of the folder, by any tool, makes that file again, with
  /// another time of change, which the system sets and no copy keeps; a
  /// folder moved or reached by another path has another path. Either
  /// starts a new epoch.
  ///
  /// It writes the `.gitignore` of `.opaldb/local/` again when it is
  /// missing: `git clean -fdx` removes the whole folder, and the state a
  /// writer writes there next must stay out of the commits.
  static String fingerprintOf(String treeFolder) {
    writeFileOnce(File(p.join(treeFolder, '.opaldb', 'local', '.gitignore')), text: '*\n');
    final mark = File(p.join(treeFolder, '.opaldb', 'local', 'clone'));
    if (!mark.existsSync()) {
      mark.parent.createSync(recursive: true);
      mark.writeAsStringSync(newId());
    }
    final changed = mark.statSync().changed.microsecondsSinceEpoch;
    final path = p.canonicalize(
      Directory(treeFolder).resolveSymbolicLinksSync(),
    );
    return '$path\n${mark.readAsStringSync()}\n$changed';
  }
}
