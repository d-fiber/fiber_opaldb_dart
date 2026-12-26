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

import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

/// The words of the watch family, which `stream` and "follow" replace.
const List<String> _retiredStreamWords = ['watch', 'watched', 'watcher', 'watching', 'watches', 'watchable'];

/// The words of the teardown that `dispose` replaces.
const List<String> _retiredTeardownWords = ['close', 'closed', 'closes', 'closing'];

/// The names of `dart:core` that end with a scope word and that the
/// generated code may call.
const List<String> _coreNames = ['hashAll', 'hashAllUnordered', 'addAll', 'containsAll', 'replaceAll', 'forEach'];

/// The one directive the generated code may hold, in its header.
const String _header = '// GENERATED CODE - DO NOT MODIFY BY HAND\n// ignore_for_file: type=lint\n';

/// The libraries the builder wrote for the tests and the example, which
/// their freshness keeps equal to what it writes now.
List<File> _generatedFiles() => [
  for (final folder in [p.join('test', 'src', 'builder', 'models'), 'example'])
    ...Directory(folder).listSync(recursive: true).whereType<File>().where((file) => file.path.endsWith('.g.dart')),
];

/// The lower-case words of [identifier], split at each capital letter and
/// each underscore.
List<String> _wordsOf(String identifier) => identifier
    .replaceAllMapped(RegExp('([a-z0-9])([A-Z])'), (match) => '${match[1]}_${match[2]}')
    .split(RegExp(r'[_$]'))
    .where((word) => word.isNotEmpty)
    .map((word) => word.toLowerCase())
    .toList();

/// The names of [code] that break the naming rules: a word of the watch
/// family, a teardown named `close`, an `open` of setup, or a member named
/// after its scope.
List<String> _bannedNamesOf(String code) {
  final identifiers = RegExp(r'[A-Za-z_$][A-Za-z0-9_$]*').allMatches(code).map((match) => match[0]!).toSet();
  return identifiers.where((identifier) {
    final words = _wordsOf(identifier);
    final isRetiredStreamWord = words.any(_retiredStreamWords.contains);
    final isRetiredTeardownWord = words.any(_retiredTeardownWords.contains);
    final isOpen = words.firstOrNull == 'open' || identifier == 'isOpen' || identifier == 'isOpened';
    final isScoped = RegExp(r'^_?[a-z]+(All|Each|Many)$').hasMatch(identifier) && !_coreNames.contains(identifier);
    return isRetiredStreamWord || isRetiredTeardownWord || isOpen || isScoped;
  }).toList();
}

/// The `ignore` directives of [code] other than the one of [_header].
List<String> _ignoresOf(String code) => [
  for (final line in code.replaceFirst(_header, '').split('\n'))
    if (line.contains('ignore:') || line.contains('ignore_for_file:')) line.trim(),
];

void main() {
  test('the check finds each kind of banned name, and passes the names of dart:core', () {
    // Arrange
    const code = r'''
late final _watch = _root.watchOf<Content>(build: _read);
Future<void> close() => $Tree._slot.close();
bool get isClosed => isOpen;
static Future<Tree> open() async => Tree.openInMemory();
void deleteAll() => upsertEach(insertMany);
int get hashCode => Object.hashAll([stopwatch, opener]);
void addAll(Iterable<Of> entries) => setModels(entries);
''';

    // Act
    final banned = _bannedNamesOf(code);

    // Assert
    expect(banned, [
      '_watch',
      'watchOf',
      'close',
      'isClosed',
      'isOpen',
      'open',
      'openInMemory',
      'deleteAll',
      'upsertEach',
      'insertMany',
    ]);
  });

  test('the check finds an ignore outside the header', () {
    // Arrange
    const code = '$_header// ignore: use_setters_to_change_properties\nvoid _live() {}\n';

    // Act
    final ignores = _ignoresOf(code);

    // Assert
    expect(ignores, ['// ignore: use_setters_to_change_properties']);
  });

  test('the generated libraries hold no watch word, no close, no open of setup and no scoped member', () {
    // Arrange
    final files = _generatedFiles();

    // Act
    final banned = {for (final file in files) file.path: _bannedNamesOf(file.readAsStringSync())}
      ..removeWhere((_, names) => names.isEmpty);

    // Assert
    expect(files.map((file) => p.basename(file.path)), containsAll(['library.g.dart', 'desk_tree.g.dart']));
    expect(files, hasLength(greaterThanOrEqualTo(11)));
    expect(banned, isEmpty);
  });

  test('the generated libraries start with the header, whose ignore is the only one', () {
    // Arrange
    final files = _generatedFiles();

    // Act
    final withoutHeader = [
      for (final file in files)
        if (!file.readAsStringSync().contains(_header)) file.path,
    ];
    final ignores = {for (final file in files) file.path: _ignoresOf(file.readAsStringSync())}
      ..removeWhere((_, lines) => lines.isEmpty);

    // Assert
    expect(withoutHeader, isEmpty);
    expect(ignores, isEmpty);
  });
}
