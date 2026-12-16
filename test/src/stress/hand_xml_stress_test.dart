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
import 'package:xml/xml.dart' show XmlException;

import '../../../example/tree/library.dart';
import '../support/test_engine.dart';

/// The outcome of reading [text] as a bookstore: its XML written again,
/// or the type of the error it threw.
String outcomeOf(String text) {
  try {
    final element = XmlDocument.parse(text).rootElement;
    return xmlFileText(readBookstore(element).toXml());
  } on XmlException {
    return 'XmlException';
  } on OdbReadError {
    return 'OdbReadError';
  }
}

void main() {
  useTestEngine();
  const book =
      '<book><title style="s"><text>One</text></title> '
      '<author>Ray</author></book>';

  test('a bookstore edited by hand reads, or refuses with an error of the '
      'XML or an OdbReadError, never another error', () {
    // Arrange
    final texts = {
      'plain': '<bookstore name="a"><books>$book</books></bookstore>',
      'bom': '﻿<bookstore name="a"><books>$book</books></bookstore>',
      'crlf': [
        '<?xml version="1.0"?>',
        '<bookstore name="a">',
        '<books>$book</books>',
        '</bookstore>',
      ].join('\r\n'),
      'unknown element': '<bookstore><extra/><books>$book<shelf/></books></bookstore>',
      'unknown attribute': '<bookstore name="a" color="red"/>',
      'duplicated attribute': '<bookstore name="a" name="b"/>',
      'duplicated field': '<bookstore><books>$book</books><books>$book</books></bookstore>',
      'missing author':
          '<bookstore><books><book><title><text>x</text></title></book>'
          '</books></bookstore>',
      'missing title':
          '<bookstore><books><book><author>x</author></book></books>'
          '</bookstore>',
      'other root': '<library/>',
      'text where a model is': '<bookstore><books><book>text</book></books></bookstore>',
      'entities': [
        '<bookstore name="&amp;&lt;&#x1F600;">',
        '<books>$book</books></bookstore>',
      ].join(),
      'cdata':
          '<bookstore><books><book><title><text><![CDATA[<x>]]></text>'
          '</title><author>a</author></book></books></bookstore>',
      'namespace': '<o:bookstore xmlns:o="urn:x" name="a"/>',
      'undeclared entity': '<bookstore name="&nope;"/>',
      'cut': '<bookstore name="a"><books>',
      'empty': '',
      'latin1 declared': '<?xml version="1.0" encoding="ISO-8859-1"?><bookstore name="é"/>',
    };

    // Act
    final outcomes = {
      for (final MapEntry(:key, :value) in texts.entries) key: outcomeOf(value),
    };

    // Assert
    expect(outcomes['plain'], contains('<author>Ray</author>'));
    expect(outcomes['bom'], outcomes['plain']);
    expect(outcomes['crlf'], outcomes['plain']);
    expect(outcomes['missing author'], 'OdbReadError');
    expect(outcomes['text where a model is'], 'OdbReadError');
    expect(outcomes['cut'], 'XmlException');
    expect(outcomes['empty'], 'XmlException');
    expect(outcomes['entities'], contains('&amp;&lt;'));
    expect(outcomes['cdata'], contains('<text>&lt;x'));
    printOnFailure('$outcomes');
  });
}
