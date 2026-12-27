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

import 'package:fiber_opaldb_dart/src/identity/odb_known.dart';
import 'package:fiber_opaldb_dart/src/identity/odb_stamp.dart';
import 'package:fiber_opaldb_dart/src/journal/folder/journal_name.dart';
import 'package:fiber_opaldb_dart/src/journal/writers/writer_knowledge.dart';
import 'package:test/test.dart';

import '../support/test_engine.dart';

const early = OdbStamp(wall: 1000, counter: 0, replica: 'a');
const late = OdbStamp(wall: 2000, counter: 0, replica: 'a');

void main() {
  useTestEngine();
  test('a known table covers a stamp up to the one it holds', () {
    final known = {'a': early};
    expect(known.covers(early), isTrue);
    expect(known.covers(late), isFalse);
    expect(known.covers(const OdbStamp(wall: 1, counter: 0, replica: 'b')), isFalse);
  });

  test('a known table keeps the later stamp only', () {
    final known = {'a': late};
    expect(known.raise(stamp: early), isFalse);
    expect(known['a'], late);
    expect(<String, OdbStamp>{}.raise(stamp: early, writer: 'x'), isTrue);
  });

  test('a writer silent since before the bound is retired', () {
    final writers = WriterKnowledge('me')
      ..meet('a')
      ..see(writer: 'a', stamp: early);
    expect(writers.isRetired(writer: 'a', silentBefore: 1500), isTrue);
    expect(writers.isRetired(writer: 'a', silentBefore: 500), isFalse);
    expect(writers.isRetired(writer: 'me', silentBefore: 1 << 40), isFalse);
    expect(writers.isRetired(writer: 'never', silentBefore: 0), isTrue);
  });

  test('joining what writers knew says whether it learned something', () {
    final writers = WriterKnowledge('me');
    expect(
      writers.join({
        'b': {'a': early},
      }),
      isTrue,
    );
    expect(
      writers.join({
        'b': {'a': early},
      }),
      isFalse,
    );
    expect(
      writers.join({
        'b': {'a': late},
      }),
      isTrue,
    );
  });

  test('a journal is named after its writer and generation', () {
    final name = JournalName.of(File('.nodes/a.2.log'))!;
    expect(name.writer, 'a');
    expect(name.generation, 2);
    expect(JournalName.of(File('.nodes/a.log')), isNull);
    expect(JournalName.of(File('.nodes/a.x.log')), isNull);
  });
}
