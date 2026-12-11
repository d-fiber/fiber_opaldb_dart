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

import 'package:meta/meta.dart';
import 'package:opaldb/src/schema/odb_field.dart';
import 'package:xml/xml.dart';

/// What the generator says about one class of models: its name, how it is
/// built, and each field it writes, in the order of the file.
///
/// The engine of `opaldb` reads, writes, copies and seals a model through its
/// type alone, so the generated part holds one constant description per
/// class and no code of its own, and every class follows the same rules.
/// A root gives its type to the tree that holds its file through the
/// extension the generator writes for it (`$BookstoreOdb.odbType`).
///
/// [fields] is given as a function, read once on first use, because a class
/// may hold itself (a section of sections), and a field names the type of
/// the class it holds.
///
/// ```dart
/// final bookType = OdbModelType<Book>('Book', Book.new, () => [
///   OdbObjectField<Book, Title>('title', (book) => book.title, titleType),
///   OdbValueField<Book, String>('author', (book) => book.author,
///       const OdbStringCodec()),
/// ]);
/// readXmlModel(bookType, element); // a Book
/// ```
final class OdbModelType<M extends Object> extends OdbModelKind<M> {
  /// The type of the class [className], built by [create], whose fields
  /// [fields] gives; [rootName] names the element of a root, [storedName]
  /// the first name of the class when it was renamed since, and
  /// [holdsSealed] says whether a field of it, or of a class it holds, is
  /// marked `.sealed()`.
  OdbModelType(
    this.className,
    this.create,
    List<OdbField<M>> Function() fields, {
    this.rootName,
    String? storedName,
    this.holdsSealed = false,
  }) : _fields = fields,
       _storedName = storedName;

  /// The name of the class, which a refusal names (`Book.title`).
  final String className;

  /// The element a root is written under, or `null` for a class a field
  /// holds, whose element the field names.
  final String? rootName;

  /// The name given to the class by the constructor, `null` when it is
  /// [rootName].
  final String? _storedName;

  /// The first name of the class in the files, the oldest name its
  /// `OdbNames` gives, or [rootName] for a class never renamed: the place
  /// a sealed text of the root of a file, or of an entry of a list, is
  /// bound to, which a rename of the class leaves where it was.
  String? get storedName => _storedName ?? rootName;

  /// Builds a model without values, which a read fills.
  final M Function() create;

  /// The names the journals keep the fields under, [OdbField.storedName].
  @internal
  late final Set<String> storedNames = {
    for (final field in fields) field.storedName,
  };

  /// A model as [create] builds it, whose fields hold their defaults.
  late final M _blank = create();

  /// The value a required [field] holds when its data holds none: the value
  /// it is built with, `StringOdb('Anonymous')`, or `null` for a field
  /// built without one and for an optional field.
  @internal
  T? defaultOf<T extends Object>(OdbValueField<M, T> field) =>
      field.isRequired ? field.holderOf(_blank).clearValue : null;

  /// The model a required [field] holds when its data holds none: a model
  /// built anew as the field builds it, or `null`, as [defaultOf] says.
  @internal
  C? defaultModelOf<C extends Object>(OdbObjectField<M, C> field) =>
      field.isRequired ? field.holderOf(create()).clearValue : null;

  @override
  final bool holdsSealed;

  /// The function that lists the fields.
  final List<OdbField<M>> Function() _fields;

  @override
  OdbModelType<M> get asType => this;

  /// Every field written to XML, those of the superclasses first.
  late final List<OdbField<M>> fields = List.unmodifiable(_fields());

  /// The fields written as attributes, in their order.
  late final List<OdbField<M>> attributeFields = List.unmodifiable(
    fields.where((field) => field.isAttribute),
  );

  /// The fields written as child elements, in their order.
  late final List<OdbField<M>> childFields = List.unmodifiable(
    fields.where((field) => !field.isAttribute),
  );

  /// The fields marked `.sealed()`, in their order, which a read gives their
  /// sealed text after every other field.
  late final List<OdbField<M>> sealedFields = List.unmodifiable(
    fields.where((field) => field.isSealed),
  );

  /// Calls the method of [visitor] for each field, in the order of the
  /// file, which every walk of the engine over a model does.
  ///
  /// ```dart
  /// bookType.visitFields(_FieldReader(book, element));
  /// ```
  @internal
  void visitFields(OdbFieldVisitor<M, void> visitor) {
    for (final field in fields) {
      field.accept(visitor);
    }
  }

  /// What [action] gives for this type, called with the type of its models,
  /// for a caller that holds it as a type of any model.
  @internal
  R withType<R>(R Function<X extends Object>(OdbModelType<X> type) action) =>
      action<M>(this);

  /// The name of [field] in a refusal, its class and its Dart name
  /// (`Book.title`), as every writer of the engine words it.
  @internal
  String labelOf(OdbField<M> field) => '$className.${field.name}';
}

/// How the engine reads and writes a model a field holds: by the type the
/// generator wrote for its class, or by the methods of a class written by
/// hand.
sealed class OdbModelKind<M extends Object> {
  /// A kind of model.
  const OdbModelKind();

  /// This kind as the descriptor of a class the generator wrote, or `null`
  /// for a class written by hand, which the engine asks for rather than
  /// testing the type of the kind, a test that costs a check of its type
  /// argument on each model.
  OdbModelType<M>? get asType;

  /// Whether a model of this kind holds a sealed field, itself or in a
  /// class it holds; a class written by hand never does, since the engine
  /// does not see its fields, so a walk for sealed fields skips it.
  bool get holdsSealed;
}

/// A class written by hand, read by its own `fromXml` and written by its own
/// `toXml()`, which the engine renames to the element of its field.
///
/// ```dart
/// OdbHandModel<Code>(Code.fromXml, (code) => code.toXml());
/// ```
final class OdbHandModel<M extends Object> extends OdbModelKind<M> {
  /// The class read by [fromXml] and written by [toXml].
  const OdbHandModel(this.fromXml, this.toXml);

  /// Reads a model from its element.
  final M Function(XmlElement element) fromXml;

  /// Writes a model as an element, under any name.
  final XmlElement Function(M model) toXml;

  @override
  OdbModelType<M>? get asType => null;

  @override
  @internal
  bool get holdsSealed => false;
}
