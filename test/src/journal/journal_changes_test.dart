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

import 'package:fiber_opaldb_dart/src/journal/folder/journal_changes.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../support/test_engine.dart';
import '../support/waiting.dart';

void main() {
  useTestEngine();
  late Directory folder;

  setUp(() => folder = Directory.systemTemp.createTempSync('opaldb_follow'));
  tearDown(() => removeFolder(folder));

  test(
    'tells of a write made before the following of its folder started',
    () async {
      final nodes = Directory(p.join(folder.path, '.nodes'))..createSync();
      var moves = 0;
      JournalChanges.follow(nodes.path, moved: () => moves++);
      File(p.join(nodes.path, 'other.1.log')).writeAsStringSync('a write');
      await eventually(() => moves > 0);
    },
  );

  test('tells a follower that joins the followers of a write made before', () async {
    final nodes = Directory(p.join(folder.path, '.nodes'))..createSync();
    var first = 0;
    JournalChanges.follow(nodes.path, moved: () => first++);
    await eventually(() => first > 0);
    final before = first;
    File(p.join(nodes.path, 'other.1.log')).writeAsStringSync('a write');
    await eventually(() => first > before);
    var second = 0;
    JournalChanges.follow(nodes.path, moved: () => second++);
    await eventually(() => second > 0);
  });
}
