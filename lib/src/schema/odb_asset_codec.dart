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

import '../fields/values/odb_asset.dart';
import '../xml/reading.dart';
import 'odb_value_codec.dart';

/// A file a model holds, kept as one text in a node and written as the
/// attributes of its element: `<cover name="cover.png" type="image/png"
/// size="48213" sha256="9f86d0…"/>`.
///
/// ```dart
/// const OdbAssetCodec().attributesOf(cover)!['size']; // '48213'
/// ```
final class OdbAssetCodec extends OdbValueCodec<OdbAsset> {
  /// The codec of a file.
  const OdbAssetCodec();

  /// The attribute of the name of the file.
  static const _name = 'name';

  /// The attribute of the media type of the file, read as
  /// [OdbAsset.defaultType] when it is absent.
  static const _type = 'type';

  /// The attribute of the number of bytes, in decimal.
  static const _size = 'size';

  /// The attribute of the SHA-256 of the bytes, in lowercase hexadecimal.
  static const _sha256 = 'sha256';

  @override
  String format(OdbAsset value) => value.text;

  @override
  OdbAsset parse(String text) => OdbAsset.parse(text);

  @override
  Map<String, String> attributesOf(OdbAsset value) => {
    _name: value.name,
    _type: value.type,
    _size: '${value.size}',
    _sha256: value.sha256,
  };

  @override
  OdbAsset readElement(
    String? Function(String name) attribute, {
    required String text,
    required String place,
  }) {
    final name = attribute(_name);
    final size = int.tryParse(attribute(_size) ?? '');
    final sha256 = attribute(_sha256);
    if (name == null || size == null || size < 0 || sha256 == null || !OdbAsset.isSha256(sha256)) {
      throw OdbReadError(
        '$place holds no file: it needs a name, a size and a sha256.',
      );
    }
    return OdbAsset(
      sha256: sha256,
      size: size,
      name: name,
      type: attribute(_type) ?? OdbAsset.defaultType,
    );
  }
}
