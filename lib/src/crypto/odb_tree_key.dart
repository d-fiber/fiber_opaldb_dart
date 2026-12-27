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
import 'dart:math';

import 'package:meta/meta.dart';
import 'package:xml/xml.dart';

import '../identity/odb_stamp.dart';
import '../xml/xml_file_text.dart';
import '../xml/xml_line_ends.dart';
import 'odb_seal.dart';

/// One public key of the ring of a tree, and the stamp of the rotation that
/// added it: [OdbStamp.zero] for the first key of a tree, which every clone
/// writes alike.
///
/// ```dart
/// final key = OdbTreeKey.read(File('my.library/.opaldb/keys/1f...e0.xml').readAsStringSync(), name: '1f...e0.xml');
/// key.publicKey; // 'Hq3...'
/// ```
@internal
@immutable
final class OdbTreeKey implements Comparable<OdbTreeKey> {
  /// The public key, in base64url.
  final String publicKey;

  /// The stamp of the rotation that added it.
  final OdbStamp stamp;

  /// The source of the writers of [after].
  static final _random = Random.secure();

  /// The key [publicKey], added at [stamp].
  const OdbTreeKey({required this.publicKey, required this.stamp});

  /// The key the text [text] of the file [name] holds.
  ///
  /// Throws a [FormatException] for a file that holds no public key, or a
  /// stamp that does not read: a wall or a counter that is no number of 0
  /// or more, or no writer.
  factory OdbTreeKey.read({required String text, required String name}) {
    final root = XmlDocument.parse(xmlLineEnds(text)).rootElement;
    final key = root.getAttribute('publicKey');
    if (key == null) throw FormatException('$name holds no publicKey attribute.');
    final wall = root.getAttribute('wall');
    if (wall == null) return OdbTreeKey(publicKey: key, stamp: OdbStamp.zero);
    final wallNumber = int.tryParse(wall);
    final counter = int.tryParse(root.getAttribute('counter') ?? '');
    final writer = root.getAttribute('writer');
    if (wallNumber == null || wallNumber < 0 || counter == null || counter < 0 || writer == null) {
      throw FormatException('$name holds a stamp that does not read.');
    }
    return OdbTreeKey(
      publicKey: key,
      stamp: OdbStamp(wall: wallNumber, counter: counter, replica: writer),
    );
  }

  /// The name of its file in the ring: the 32 bytes of the key in
  /// hexadecimal, which no file system folds as it folds the case of
  /// base64url.
  String get fileName => '${hexOfKey(publicKey)}.xml';

  /// The text of its file, the same bytes on every clone that writes it.
  String get text => xmlFileText(
    XmlElement.tag(
      'crypto',
      attributes: [
        XmlAttribute(const XmlName.parts('publicKey'), publicKey),
        if (stamp != OdbStamp.zero) ...[
          XmlAttribute(const XmlName.parts('wall'), '${stamp.wall}'),
          XmlAttribute(const XmlName.parts('counter'), '${stamp.counter}'),
          XmlAttribute(const XmlName.parts('writer'), stamp.replica),
        ],
      ],
    ),
  );

  /// A stamp later than the one of every key of [keys], at [now] or later,
  /// with a writer of its own drawn at random: a rotation made after another
  /// one was pulled wins over it, and two made at once are ordered alike on
  /// every clone.
  static OdbStamp after(List<OdbTreeKey> keys, {required int now}) {
    final latest = keys.fold(OdbStamp.zero, (latest, key) => key.stamp.isAfter(latest) ? key.stamp : latest);
    final writer = base64Url.encode([for (var index = 0; index < 12; index++) _random.nextInt(256)]);
    return now > latest.wall
        ? OdbStamp(wall: now, counter: 0, replica: writer)
        : OdbStamp(wall: latest.wall, counter: latest.counter + 1, replica: writer);
  }

  @override
  int compareTo(OdbTreeKey other) {
    final byStamp = stamp.compareTo(other.stamp);
    return byStamp != 0 ? byStamp : publicKey.compareTo(other.publicKey);
  }

  @override
  bool operator ==(Object other) => other is OdbTreeKey && other.publicKey == publicKey && other.stamp == stamp;

  @override
  int get hashCode => Object.hash(publicKey, stamp);
}
