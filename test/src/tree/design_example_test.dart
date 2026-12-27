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

import 'package:test/test.dart';

import '../../../example/design/main.dart' as design;
import '../support/test_engine.dart';

void main() {
  useTestEngine();
  test('the design example ends with both designers on one file', () async {
    final lines = <String>[];
    await design.play(say: lines.add);
    expect(lines, contains('Both designers see the same file: true'));
    expect(
      lines,
      contains(
        'After the merge, Ray sees the brand colour #5B3DF5, and Ana the reply: '
        '"Shorter now, and it holds on two lines."',
      ),
    );
    for (final picture in ['hero.svg', 'logos.svg', 'arrow.svg']) {
      expect(
        lines.where((line) => line.startsWith('  $picture, image/svg+xml, ')),
        hasLength(1),
        reason: '$picture read from the copy of Ray',
      );
      expect(
        lines.where((line) => line.endsWith(' bytes, $picture')),
        hasLength(2),
        reason: '$picture in the .assets of both copies',
      );
    }
    expect(
      lines.where((line) => line.contains('Ray, without the key')).single,
      endsWith('can open it: false'),
    );
    expect(lines.last, contains('<layer id="1:7" name="Quote"'));
    expect(lines.last, contains('<layer id="1:6" name="Logos"'));
  });
}
