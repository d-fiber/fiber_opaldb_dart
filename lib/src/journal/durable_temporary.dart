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

import 'package:meta/meta.dart';
import 'package:path/path.dart' as p;

/// The temporaries a file is written into beside its place before a rename
/// puts it there whole, one of its own for every writer.
///
/// Two writers of one target, two isolates, two programs, or Dart and the
/// engine of `opaldb-os`, each write a temporary nobody else opens, created
/// only when no file holds its name, so that neither empties the other's
/// and the last rename wins with a whole file. A temporary is named
/// `<start>.<process>-<counter>-<random>.writing`, as the durable files of
/// the engine are: `start` is the target, or a hidden name a caller
/// chooses, cut so that the whole name holds in the 255 bytes a file name
/// may take.
///
/// ```dart
/// final partial = DurableTemporary.beside('my.design/.assets/ab12.zst');
/// partial.writeAsBytesSync(bytes, flush: true);
/// partial.renameSync('my.design/.assets/ab12.zst');
/// ```
@internal
abstract final class DurableTemporary {
  /// Creates a new empty temporary whose name starts as [start] does, in
  /// the folder of [start], and gives it.
  ///
  /// Throws a [FileSystemException] when it cannot be created, its folder
  /// missing for instance.
  static File beside(String start) {
    final folder = p.dirname(start);
    final stem = p.basename(start);
    for (var tries = 0; ; tries++) {
      final file = File(p.join(folder, _uniqueName(stem)));
      try {
        file.createSync(exclusive: true);
        return file;
      } on PathExistsException {
        if (tries >= 16) rethrow;
      }
    }
  }

  /// Removes from [folder] the temporaries untouched for [olderThan] or
  /// longer, those a crash or a stop left, and gives their number.
  ///
  /// The rule is the age alone, never the name, so that a temporary
  /// another writer is still writing is never taken from it: a writer at
  /// work touches its temporary at least once a second. A temporary of an
  /// earlier version, `<target>.writing`, goes too. A file that does not go
  /// is left for the next sweep.
  ///
  /// ```dart
  /// DurableTemporary.sweep(Directory('my.design/.assets')); // 0
  /// ```
  static int sweep(Directory folder, {Duration olderThan = staleAfter}) {
    final List<FileSystemEntity> entries;
    try {
      entries = folder.listSync(followLinks: false);
    } on FileSystemException {
      return 0;
    }
    final now = DateTime.now();
    var removed = 0;
    for (final entry in entries.whereType<File>()) {
      if (!entry.path.endsWith(suffix)) continue;
      try {
        if (now.difference(entry.lastModifiedSync()) < olderThan) continue;
        entry.deleteSync();
        removed++;
      } on FileSystemException {
        continue;
      }
    }
    return removed;
  }

  /// What the name of every temporary ends with.
  static const suffix = '.writing';

  /// The age past which [sweep] takes a temporary for one a crash left, a
  /// day, as the sweep of the engine.
  static const staleAfter = Duration(days: 1);

  /// The longest name of a file, in UTF-8 bytes.
  static const _longestName = 255;

  /// The temporaries this isolate created, which makes each name unique
  /// within it.
  static var _created = 0;

  /// The random part of each name, which tells two isolates of one
  /// process, or two machines of one shared folder, apart.
  static final _random = Random.secure();

  /// The name of a new temporary that starts with [stem], cut at a
  /// character so that the whole name holds in [_longestName] bytes.
  static String _uniqueName(String stem) {
    final random = [
      for (var index = 0; index < 4; index++)
        _random.nextInt(1 << 16).toRadixString(16).padLeft(4, '0'),
    ].join();
    final unique =
        '.${pid.toRadixString(16)}-${(_created++).toRadixString(16)}-'
        '$random$suffix';
    final room = _longestName - unique.length;
    var cut = stem;
    while (utf8.encode(cut).length > room) {
      cut = String.fromCharCodes(cut.runes.take(cut.runes.length - 1));
    }
    return '$cut$unique';
  }
}
