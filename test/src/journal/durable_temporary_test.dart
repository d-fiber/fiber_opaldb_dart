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
import 'dart:isolate';
import 'dart:typed_data';

import 'package:fiber_opaldb_dart/src/disk/durable_temporary.dart';
import 'package:fiber_opaldb_dart/src/media/link_or_copy.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../support/test_engine.dart';

void main() {
  useTestEngine();
  late Directory folder;

  setUp(() => folder = Directory.systemTemp.createTempSync('opaldb_durable'));
  tearDown(() => folder.deleteSync(recursive: true));

  /// The temporaries left in [folder].
  List<String> temporaries() => [
    for (final entry in folder.listSync())
      if (entry.path.endsWith(DurableTemporary.suffix)) p.basename(entry.path),
  ];

  test('gives two writers of one target two temporaries', () {
    // Arrange
    final target = p.join(folder.path, 'a.zst');

    // Act
    final first = DurableTemporary.beside(target);
    final second = DurableTemporary.beside(target);

    // Assert
    expect(first.path, isNot(second.path));
    expect(p.basename(first.path), startsWith('a.zst.'));
    expect(temporaries(), hasLength(2));
  });

  test('keeps the name of a temporary of the longest target in 255 bytes', () {
    // Arrange
    final target = p.join(folder.path, 'é' * 127);

    // Act
    final temporary = DurableTemporary.beside(target);

    // Assert
    expect(utf8.encode(p.basename(temporary.path)).length, lessThan(256));
    expect(temporary.existsSync(), isTrue);
  });

  test('leaves one whole file when isolates race on one target', () async {
    // Arrange
    final target = p.join(folder.path, 'shared.bin');
    final sizes = [for (var writer = 0; writer < 8; writer++) 1 << 20 | writer];

    // Act
    await Future.wait([
      for (var index = 0; index < sizes.length; index++)
        Isolate.run(() => _writeWhole(target: target, value: index, size: sizes[index])),
    ]);

    // Assert
    final held = File(target).readAsBytesSync();
    final writer = sizes.indexOf(held.length);
    expect(writer, isNot(-1), reason: 'a size one writer wrote');
    expect(held.every((byte) => byte == writer), isTrue);
    expect(temporaries(), isEmpty);
  });

  test('copies one whole file when isolates link or copy one target', tags: 'engine', () async {
    // Arrange
    final sources = [
      for (var writer = 0; writer < 6; writer++)
        File(p.join(folder.path, 'source-$writer'))..writeAsBytesSync(
          Uint8List(1 << 20 | writer)..fillRange(0, 1, writer),
        ),
    ];
    final target = p.join(folder.path, 'copied');

    // Act
    await Future.wait(
      sources.map((source) => Isolate.run(() => _linkOrCopy(source: source.path, target: target))).toList(),
    );

    // Assert
    final held = File(target).readAsBytesSync();
    expect(sources.map((source) => source.lengthSync()), contains(held.length));
    expect(temporaries(), isEmpty);
  });

  test('sweeps only the temporaries older than its age', () {
    // Arrange
    final old = File(p.join(folder.path, 'a.zst.writing'))
      ..writeAsStringSync('left by an earlier version')
      ..setLastModifiedSync(DateTime.now().subtract(const Duration(days: 2)));
    final live = DurableTemporary.beside(p.join(folder.path, 'a.zst'))..writeAsStringSync('still written');
    final target = File(p.join(folder.path, 'a.zst'))
      ..writeAsStringSync('the file itself')
      ..setLastModifiedSync(DateTime.now().subtract(const Duration(days: 2)));

    // Act
    final removed = DurableTemporary.sweep(folder);

    // Assert
    expect(removed, 1);
    expect(old.existsSync(), isFalse);
    expect(live.existsSync(), isTrue);
    expect(target.readAsStringSync(), 'the file itself');
  });
}

/// Writes [size] bytes of [value] into [target] through a temporary of its
/// own, renamed once whole.
void _writeWhole({required String target, required int value, required int size}) {
  final partial = DurableTemporary.beside(target);
  final sink = partial.openSync(mode: FileMode.write);
  for (var at = 0; at < size; at += 1 << 16) {
    final length = size - at < 1 << 16 ? size - at : 1 << 16;
    sink.writeFromSync(Uint8List(length)..fillRange(0, length, value));
  }
  sink.closeSync();
  partial.renameSync(target);
}

/// Links or copies [source] into [target].
void _linkOrCopy({required String source, required String target}) =>
    linkOrCopy(source: File(source), target: File(target));
