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

import 'package:xml/xml.dart';

import '../../crypto/odb_crypto.dart';
import '../../schema/odb_schema.dart';
import '../../xml/odb_entity_mapping.dart';
import '../../xml/reading.dart';
import '../../xml/xml_line_ends.dart';
import 'xml_model_reading.dart';
import 'xml_model_writing.dart';
import 'xml_unsealed_models.dart';

/// The sealed fields of [model], of [type], and of the models it holds,
/// each bound to its place from [path]: `loan/book`, `loan@token`, or
/// `bookstore/books/book/title` in a class held by a list.
///
/// The code generated for a root calls it from its `sealedPlaces`, which its
/// tree walks to open, seal, rotate and reset.
List<OdbSealedPlace> xmlSealedPlaces<M extends Object>(
  OdbModelType<M> type, {
  required M model,
  required String path,
}) {
  final places = _SealedPlaces(type: type, model: model, path: path);
  type.visitFields(places);
  return places.places;
}

/// Opens, by [unseal], the sealed places of [model], of [type], at [path],
/// as [xmlSealedPlaces] finds them, those of an entry of a list the model
/// did not build yet once a caller reaches it.
///
/// A read of a file of a million books with a sealed field each opens the
/// books it reaches, and decodes no other page of the file. [unseal] is
/// called once for [model], with the places it holds now, then once for
/// each entry as it is reached; a refusal of [unseal] for an entry surfaces
/// where the caller reaches it.
///
/// ```dart
/// unsealPlacesOf(type: type, model: copy, path: 'library', unseal: (places) => places.forEach(unseal));
/// ```
void unsealPlacesOf<M extends Object>({
  required OdbModelType<M> type,
  required M model,
  required String path,
  required void Function(List<OdbSealedPlace> places) unseal,
}) {
  final places = _SealedPlaces(type: type, model: model, path: path, unseal: unseal);
  type.visitFields(places);
  unseal(places.places);
}

/// The sealed places of [model], of [kind], at [path]; none for a class
/// written by hand.
List<OdbSealedPlace> sealedPlacesOfKind<C extends Object>({
  required OdbModelKind<C> kind,
  required C model,
  required String path,
}) => switch (kind.asType) {
  final type? when type.isHoldingSealed => xmlSealedPlaces(type, model: model, path: path),
  _ => const [],
};

/// Collects the sealed places of [model] and of the models it holds.
final class _SealedPlaces<M extends Object> implements OdbFieldVisitor<M, void> {
  /// The type of [model].
  final OdbModelType<M> type;

  /// The model walked.
  final M model;

  /// The place of [model] from the root of its file.
  final String path;

  /// Where the places of an entry reached later go, or `null` to find
  /// every place now.
  final void Function(List<OdbSealedPlace> places)? unseal;

  /// The places found, in the order of the fields.
  final places = <OdbSealedPlace>[];

  /// The places of [model], of [type], at [path]; with [unseal], those of an
  /// entry of a list not built yet go to [unseal] once it is reached.
  _SealedPlaces({required this.type, required this.model, required this.path, this.unseal});

  /// The places of [held], of [kind], at [at], found as this walk finds
  /// them: those of an entry it holds go to [unseal] too once reached.
  List<OdbSealedPlace> _of<C extends Object>({required OdbModelKind<C> kind, required C held, required String at}) {
    final type = kind.asType;
    if (type == null || !type.isHoldingSealed) return const [];
    final inner = _SealedPlaces(type: type, model: held, path: at, unseal: unseal);
    type.visitFields(inner);
    return inner.places;
  }

  @override
  void value<T extends Object>(OdbValueField<M, T> field) {
    if (!field.isSealed) return;
    final holder = field.holderOf(model);
    final place = 'the sealed value of ${type.labelOf(field)}';
    places.add(
      OdbSealedPlace(
        field: holder,
        binding: field.bindingIn(path),
        clear: () => field.clearTextOf(model),
        unseal: (clear) => unsealField(
          field: holder,
          value: field.codec.read(clear, place: place),
        ),
      ),
    );
  }

  @override
  void object<C extends Object>(OdbObjectField<M, C> field) {
    final holder = field.holderOf(model);
    final at = field.bindingIn(path);
    if (field.isSealed) {
      places.add(
        OdbSealedPlace(
          field: holder,
          binding: at,
          clear: () => switch (clearValueOf(holder)) {
            final value? => writeKind(
              kind: field.kind,
              model: value,
              name: field.storedName,
              isStored: true,
            ).toXmlString(entityMapping: odbEntityMapping),
            null => null,
          },
          unseal: (clear) {
            final unsealed = reuseUnsealed(
              field.kind,
              holder: holder,
              fresh: readKind(
                kind: field.kind,
                element: XmlDocument.parse(xmlLineEnds(clear)).rootElement,
              ),
            );
            unsealField(field: holder, value: unsealed);
            followUnsealed(kind: field.kind, holder: holder, model: unsealed);
          },
        ),
      );
      return;
    }
    if (holder.clearValue case final held?) {
      places.addAll(_of(kind: field.kind, held: held, at: at));
    }
  }

  @override
  void valueList<V extends Object>(OdbValueListField<M, V> field) {}

  @override
  void modelList<C extends Object>(OdbModelListField<M, C> field) {
    if (!field.kind.isHoldingSealed) return;
    final at = field.entryBindingIn(path);
    final list = field.holderOf(model);
    final unseal = this.unseal;
    if (unseal != null && list.source != null) {
      for (final entry in list.builtEntries) {
        places.addAll(_of(kind: field.kind, held: entry, at: at));
      }
      list.onTake = (entry) => unseal(_of(kind: field.kind, held: entry, at: at));
      return;
    }
    for (final entry in list) {
      places.addAll(_of(kind: field.kind, held: entry, at: at));
    }
  }

  @override
  void valueMap<K extends Object, V extends Object>(
    OdbValueMapField<M, K, V> field,
  ) {}

  @override
  void modelMap<K extends Object, V extends Object>(
    OdbModelMapField<M, K, V> field,
  ) {
    if (!field.kind.isHoldingSealed) return;
    final at = field.valueBindingIn(path);
    for (final value in field.holderOf(model).values) {
      places.addAll(_of(kind: field.kind, held: value, at: at));
    }
  }
}
