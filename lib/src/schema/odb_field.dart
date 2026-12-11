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
import 'dart:typed_data';

import 'package:meta/meta.dart';
import 'package:opaldb/src/fields/collections/list_odb.dart';
import 'package:opaldb/src/fields/collections/map_odb.dart';
import 'package:opaldb/src/fields/values/sealed_value.dart';
import 'package:opaldb/src/schema/odb_map_names.dart';
import 'package:opaldb/src/schema/odb_model_type.dart';
import 'package:opaldb/src/schema/odb_value_codec.dart';

/// One field of a model as its file holds it: an attribute, a value or model
/// element, a list or a map.
///
/// Each case reaches its holder in a model by a function of its own, typed
/// by what it holds, so the engine never casts.
sealed class OdbField<M extends Object> {
  /// The field [name] of the class, written as the attribute or element
  /// [xmlName].
  OdbField(this.name, this.xmlName);

  /// The Dart name of the field, which a refusal names.
  final String name;

  /// The attribute or element the field writes.
  final String xmlName;

  /// The UTF-8 of [xmlName], which the engine copies into each file it
  /// writes rather than encoding the name again.
  late final Uint8List nameBytes = utf8.encode(xmlName);

  /// Whether the field is written as an attribute of the element of its
  /// model, which only a value field may be.
  @internal
  bool get isAttribute => false;

  /// Whether the field is marked `.sealed()`, its file keeping it sealed,
  /// which only a value or a model field may be.
  @internal
  bool get isSealed => false;

  /// The place, from [path], the place of its model, that a sealed text of
  /// this field is bound to: `loan/book` for the element `book` of the
  /// model at `loan`.
  ///
  /// The walk that opens sealed fields and the one that finds those to
  /// seal again name a field by this place alike, or a save would seal a
  /// value its tree then fails to open.
  @internal
  String bindingIn(String path) => '$path/$xmlName';

  /// Calls the method of [visitor] for the case of this field, with the
  /// types this field holds, so the visitor builds lists and maps of the
  /// right type.
  R accept<R>(OdbFieldVisitor<M, R> visitor);
}

/// What the engine does with each case of field, one method per case, each
/// given the types the field holds.
///
/// A `switch` on a field would see its types as `Object`, and a list read
/// that way would be a `List<Object>` that the `ListOdb<String>` of the
/// model refuses; [OdbField.accept] calls these methods with the real types.
abstract interface class OdbFieldVisitor<M extends Object, R> {
  /// A value field.
  R value<T extends Object>(OdbValueField<M, T> field);

  /// A model field.
  R object<C extends Object>(OdbObjectField<M, C> field);

  /// A list of values.
  R valueList<E extends Object>(OdbValueListField<M, E> field);

  /// A list of models.
  R modelList<E extends Object>(OdbModelListField<M, E> field);

  /// A map of values.
  R valueMap<K extends Object, V extends Object>(
    OdbValueMapField<M, K, V> field,
  );

  /// A map of models.
  R modelMap<K extends Object, V extends Object>(
    OdbModelMapField<M, K, V> field,
  );
}

/// A value: an attribute, or an element that holds its text.
final class OdbValueField<M extends Object, T extends Object>
    extends OdbField<M> {
  /// The field [name] of a model, reached by [holderOf] and written by
  /// [codec], as an element unless [isAttribute], required unless
  /// [isRequired] is false, sealed when [isSealed].
  OdbValueField(
    String name,
    this.holderOf,
    this.codec, {
    this.isAttribute = false,
    this.isRequired = true,
    this.isSealed = false,
  }) : super(name, name);

  /// The holder of the value in a model.
  final SealedValue<T> Function(M model) holderOf;

  /// The text of the value.
  final OdbValueCodec<T> codec;

  /// Whether the value is an attribute, an element otherwise.
  @override
  final bool isAttribute;

  /// Whether the file must hold the value, a `ValueOdb`; an `OptionalOdb`
  /// is left out while it holds none.
  final bool isRequired;

  /// Whether the value is sealed in the file, marked `.sealed()`.
  @override
  final bool isSealed;

  /// The place of an attribute is its model's place and its name joined by
  /// `@` (`loan@token`), that of an element as [OdbField.bindingIn] says.
  @override
  @internal
  String bindingIn(String path) =>
      isAttribute ? '$path@$xmlName' : super.bindingIn(path);

  /// The text of the value [model] holds in the clear, which a seal seals,
  /// or `null` when it holds none or is not open.
  @internal
  String? clearTextOf(M model) => switch (holderOf(model).clearValue) {
    final value? => codec.format(value),
    null => null,
  };

  @override
  R accept<R>(OdbFieldVisitor<M, R> visitor) => visitor.value(this);
}

/// A model held by an `ObjectOdb` or its optional field, written as the
/// element of the field.
final class OdbObjectField<M extends Object, C extends Object>
    extends OdbField<M> {
  /// The field [name] of a model, reached by [holderOf], holding a model
  /// of [kind], required unless [isRequired] is false, sealed whole when
  /// [isSealed].
  OdbObjectField(
    String name,
    this.holderOf,
    this.kind, {
    this.isRequired = true,
    this.isSealed = false,
  }) : super(name, name);

  /// The holder of the model in a model, an `ObjectOdb` or its optional
  /// field.
  final SealedValue<C> Function(M model) holderOf;

  /// How the model is read and written.
  final OdbModelKind<C> kind;

  /// Whether the file must hold the model, an `ObjectOdb`.
  final bool isRequired;

  /// Whether the model is sealed whole, its XML kept as a sealed text.
  @override
  final bool isSealed;

  @override
  R accept<R>(OdbFieldVisitor<M, R> visitor) => visitor.object(this);
}

/// A list of values, `<field><entry>text</entry>...</field>`.
final class OdbValueListField<M extends Object, E extends Object>
    extends OdbField<M> {
  /// The field [name] of a model, reached by [holderOf], each entry an
  /// element [entryName] written by [codec].
  OdbValueListField(
    String name,
    this.holderOf,
    this.entryName,
    this.codec,
  ) : super(name, name);

  /// The list in a model.
  final ListOdb<E> Function(M model) holderOf;

  /// The element of each entry.
  final String entryName;

  /// The UTF-8 of [entryName].
  late final Uint8List entryBytes = utf8.encode(entryName);

  /// The text of each entry.
  final OdbValueCodec<E> codec;

  @override
  R accept<R>(OdbFieldVisitor<M, R> visitor) => visitor.valueList(this);
}

/// A list of models, `<field><entry ...>...</entry>...</field>`.
final class OdbModelListField<M extends Object, E extends Object>
    extends OdbField<M> {
  /// The field [name] of a model, reached by [holderOf], each entry an
  /// element [entryName] holding a model of [kind].
  OdbModelListField(
    String name,
    this.holderOf,
    this.entryName,
    this.kind,
  ) : super(name, name);

  /// The list in a model.
  final ListOdb<E> Function(M model) holderOf;

  /// The element of each entry.
  final String entryName;

  /// The UTF-8 of [entryName].
  late final Uint8List entryBytes = utf8.encode(entryName);

  /// How each entry is read and written.
  final OdbModelKind<E> kind;

  /// The place, from [path], of each entry, whose sealed fields are bound
  /// under it: `bookstore/books/book`.
  @internal
  String entryBindingIn(String path) => '${bindingIn(path)}/$entryName';

  @override
  R accept<R>(OdbFieldVisitor<M, R> visitor) => visitor.modelList(this);
}

/// A map of values,
/// `<field><entry><key>k</key><value>v</value></entry>...</field>`.
final class OdbValueMapField<
  M extends Object,
  K extends Object,
  V extends Object
>
    extends OdbField<M> {
  /// The field [name] of a model, reached by [holderOf], its keys written by
  /// [keyCodec] and its values by [codec].
  OdbValueMapField(String name, this.holderOf, this.keyCodec, this.codec)
    : super(name, name);

  /// The map in a model.
  final MapOdb<K, V> Function(M model) holderOf;

  /// The text of each key.
  final OdbValueCodec<K> keyCodec;

  /// The text of each value.
  final OdbValueCodec<V> codec;

  @override
  R accept<R>(OdbFieldVisitor<M, R> visitor) => visitor.valueMap(this);
}

/// A map of models, each `<value>` holding the attributes and children of
/// its model.
final class OdbModelMapField<
  M extends Object,
  K extends Object,
  V extends Object
>
    extends OdbField<M> {
  /// The field [name] of a model, reached by [holderOf], its keys written by
  /// [keyCodec] and its values models of [kind].
  OdbModelMapField(String name, this.holderOf, this.keyCodec, this.kind)
    : super(name, name);

  /// The map in a model.
  final MapOdb<K, V> Function(M model) holderOf;

  /// The text of each key.
  final OdbValueCodec<K> keyCodec;

  /// How each value is read and written.
  final OdbModelKind<V> kind;

  /// The place, from [path], of each value, whose sealed fields are bound
  /// under it: `library/loans/entry/value`.
  @internal
  String valueBindingIn(String path) =>
      '${bindingIn(path)}/$xmlMapEntryName/$xmlMapValueName';

  @override
  R accept<R>(OdbFieldVisitor<M, R> visitor) => visitor.modelMap(this);
}
