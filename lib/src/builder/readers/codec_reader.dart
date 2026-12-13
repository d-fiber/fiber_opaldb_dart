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

import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';

import '../specs/codec_kind.dart';
import '../specs/value_codec.dart';
import '../support/opaldb_library.dart';
import 'names_reader.dart';

/// The codec of [type], one of the types `opaldb` writes as text, or `null`
/// for any other type, a model or a type `opaldb` refuses. Nullability is
/// the caller's: `int?` gives the codec of `int`.
///
/// ```dart
/// codecOf(intType)!.runtime; // const OdbIntCodec()
/// codecOf(shadeType)!.runtime; // const OdbEnumCodec<Shade>(Shade.values)
/// ```
ValueCodec? codecOf(DartType type) {
  if (type.isDartCoreString) {
    return const PlainCodec(CodecKind.string);
  }
  if (isAsset(type)) return const PlainCodec(CodecKind.asset);
  if (type.element case final EnumElement element) {
    final names = enumNamesOf(element);
    return EnumCodec(
      element.name!,
      xmlTexts: names.xmlTexts,
      storedTexts: names.storedTexts,
      namesConstant: names.constant,
    );
  }
  return switch (_coreName(type)) {
    final core? => switch (_coreCodecs[core]) {
      final kind? => PlainCodec(kind),
      null => null,
    },
    null => null,
  };
}

/// Whether [type] is `OdbAsset` of this package, a file, written as the
/// attributes of its element and kept in its tree apart.
bool isAsset(DartType type) {
  final element = type.element;
  return element != null && element.name == 'OdbAsset' && isOpaldbLibrary(element.library);
}

/// The codec of `opaldb` of each type of `dart:core` written as text.
const _coreCodecs = {
  'int': CodecKind.integer,
  'double': CodecKind.fraction,
  'num': CodecKind.number,
  'bool': CodecKind.flag,
  'BigInt': CodecKind.bigInt,
  'DateTime': CodecKind.dateTime,
  'Uri': CodecKind.uri,
};

/// The name of [type] when it is a class of `dart:core`, or `null`.
String? _coreName(DartType type) {
  final element = type.element;
  if (element == null || !element.library!.isDartCore) return null;
  return element.name;
}
