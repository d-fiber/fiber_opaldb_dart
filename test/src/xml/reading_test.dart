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

import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';
import 'package:test/test.dart';
import 'package:xml/xml.dart';

import '../support/test_engine.dart';

enum _Shelf { top, bottom }

void main() {
  useTestEngine();
  test('a storage is equal to one of the same kind and section', () {
    // Arrange
    const folder = OdbStorage.folder();
    const file = OdbStorage.file(section: 'design');

    // Act
    const sameFile = OdbStorage.file(section: 'design');
    const otherFile = OdbStorage.file(section: 'theme');

    // Assert
    expect(folder, const OdbStorage.folder());
    expect(folder.hashCode, const OdbStorage.folder().hashCode);
    expect(file, sameFile);
    expect(file.hashCode, sameFile.hashCode);
    expect(file, isNot(otherFile));
    expect(file, isNot(folder));
    expect('$folder', 'OdbStorage.folder()');
    expect('$file', 'OdbStorage.file(section: design)');
  });

  test('requireChild gives the child it names, or says which element lacks it', () {
    // Arrange
    final book = XmlDocument.parse('<book><title>Drift</title></book>').rootElement;

    // Act
    final title = requireChild(element: book, name: 'title');
    void missing() => requireChild(element: book, name: 'author');

    // Assert
    expect(title.innerText, 'Drift');
    expect(
      missing,
      throwsA(isA<OdbReadError>().having((error) => '$error', 'text', '<book> has no <author> element.')),
    );
  });

  test('enumParser reads the name of a value, and lists them for another text', () {
    // Arrange
    final parse = enumParser(_Shelf.values);

    // Act
    final shelf = parse('bottom');
    void unknown() => parse('middle');

    // Assert
    expect(shelf, _Shelf.bottom);
    expect(
      unknown,
      throwsA(isA<FormatException>().having((error) => error.message, 'message', contains('top, bottom'))),
    );
  });
}
