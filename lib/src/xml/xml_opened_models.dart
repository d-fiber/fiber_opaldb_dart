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

import 'package:opaldb/src/fields/values/sealed_value.dart';
import 'package:opaldb/src/schema/odb_field.dart';
import 'package:opaldb/src/schema/odb_model_type.dart';
import 'package:opaldb/src/xml/odb_entity_mapping.dart';
import 'package:opaldb/src/xml/xml_model_writing.dart';

/// Makes [model], the model a field sealed whole holds once opened, tell
/// [holder] each change made inside it: [holder] then holds its value in
/// the clear again, so that the next save seals it anew, and calls what a
/// live model gives it at a change.
///
/// A field sealed whole is one sealed text in the file: the tree opens it
/// into a model, but a change of one of that model's fields changes no
/// text, and without this call a save would write the text read, the
/// change lost. Each field of [model], and of every model it holds, tells
/// [holder]; a list or a map of it, or a model set in one of its fields,
/// follows again what it holds after each change, so that an entry added
/// and then changed tells too. A class written by hand holds no field the
/// engine sees, and is left as it is.
///
/// ```dart
/// followOpened(field.kind, loan.book, book);
/// book.author.set('Ray'); // loan.book is sealed again by the next save
/// ```
void followOpened<C extends Object>(
  OdbModelKind<C> kind,
  SealedValue<C> holder,
  C model,
) {
  final type = kind.asType;
  if (type == null) return;
  late final _Follower<C> follower;
  void edited() {
    if (identical(holder.clearValue, model)) holder.replaceWith(model);
  }

  void grown() {
    edited();
    if (identical(holder.clearValue, model)) type.visitFields(follower);
  }

  follower = _Follower(model, edited: edited, grown: grown);
  type.visitFields(follower);
}

/// The model each field sealed whole held before a refresh closed it,
/// which [reuseOpened] fills again when the tree opens the new text, so
/// that the model a caller holds stays the one the field holds.
final _opened = Expando<Object>('opened');

/// Keeps the model [holder] holds in the clear, if any, for [reuseOpened],
/// before a refresh gives [holder] the new sealed text of another writer.
void keepOpened(SealedValue<Object> holder) {
  final held = holder.clearValue;
  if (held != null) _opened[holder] = held;
}

/// The model to open [holder] with: [fresh], just read from its new sealed
/// text, or the model [holder] held before a refresh ([keepOpened]), made
/// in place to hold what [fresh] holds, the objects of [fresh] taken over.
///
/// Inside a field sealed whole no entry has a node of its own, so an entry
/// of a list is found by its content ([_matched]): one that holds what it
/// held stays the object the caller holds, wherever it moved, and one that
/// changed is filled in place. A model held in a field or under a key of a
/// map stays and is filled in turn.
C reuseOpened<C extends Object>(
  OdbModelKind<C> kind,
  SealedValue<C> holder,
  C fresh,
) {
  final kept = _opened[holder];
  _opened[holder] = null;
  final type = kind.asType;
  if (kept is! C || type == null) return fresh;
  type.visitFields(_Filler(kept, fresh));
  return kept;
}

/// Sets, on each field of a model and of the models it holds, what it
/// calls at a change.
final class _Follower<M extends Object> implements OdbFieldVisitor<M, void> {
  /// The follower of [model], whose values call [edited] and whose lists,
  /// maps and models call [grown].
  _Follower(this.model, {required this.edited, required this.grown});

  /// The model followed.
  final M model;

  /// What a value calls at a change.
  final void Function() edited;

  /// What a field that holds models calls at a change, which follows the
  /// models it holds then.
  final void Function() grown;

  /// Follows [held], of [kind], a model the followed model holds.
  void _follow<C extends Object>(OdbModelKind<C> kind, C held) {
    final type = kind.asType;
    if (type == null) return;
    type.visitFields(_Follower(held, edited: edited, grown: grown));
  }

  @override
  void value<T extends Object>(OdbValueField<M, T> field) =>
      field.holderOf(model).onEdited = edited;

  @override
  void object<C extends Object>(OdbObjectField<M, C> field) {
    final holder = field.holderOf(model)..onEdited = grown;
    if (holder.clearValue case final held?) _follow(field.kind, held);
  }

  @override
  void valueList<V extends Object>(OdbValueListField<M, V> field) =>
      field.holderOf(model).onEdited = edited;

  @override
  void modelList<C extends Object>(OdbModelListField<M, C> field) {
    final list = field.holderOf(model)..onEdited = grown;
    for (final entry in list) {
      _follow(field.kind, entry);
    }
  }

  @override
  void valueMap<K extends Object, V extends Object>(
    OdbValueMapField<M, K, V> field,
  ) => field.holderOf(model).onEdited = edited;

  @override
  void modelMap<K extends Object, V extends Object>(
    OdbModelMapField<M, K, V> field,
  ) {
    final map = field.holderOf(model)..onEdited = grown;
    for (final value in map.values) {
      _follow(field.kind, value);
    }
  }
}

/// Makes each field of a model hold what the same field of a fresh model
/// holds, taking its objects, without telling a change.
final class _Filler<M extends Object> implements OdbFieldVisitor<M, void> {
  /// The filler of [model] from [fresh], a model read now and dropped after.
  _Filler(this.model, this.fresh);

  /// The model filled.
  final M model;

  /// The model read from the new sealed text.
  final M fresh;

  @override
  void value<T extends Object>(OdbValueField<M, T> field) {
    final from = field.holderOf(fresh);
    field.holderOf(model).copyOf(from, from.clearValue);
  }

  @override
  void object<C extends Object>(OdbObjectField<M, C> field) {
    final from = field.holderOf(fresh);
    final to = field.holderOf(model);
    final given = from.clearValue;
    final held = to.clearValue;
    final type = field.kind.asType;
    if (given != null && held != null && type != null) {
      type.visitFields(_Filler(held, given));
      to.copyOf(from, held);
      return;
    }
    to.copyOf(from, given);
  }

  @override
  void valueList<V extends Object>(OdbValueListField<M, V> field) =>
      field.holderOf(model).readAll([...field.holderOf(fresh)]);

  @override
  void modelList<C extends Object>(OdbModelListField<M, C> field) => field
      .holderOf(model)
      .readAll(
        _matched(
          field.kind,
          field.xmlName,
          [...field.holderOf(model)],
          [...field.holderOf(fresh)],
        ),
      );

  @override
  void valueMap<K extends Object, V extends Object>(
    OdbValueMapField<M, K, V> field,
  ) => field.holderOf(model).readFrom({
    for (final MapEntry(:key, :value) in field.holderOf(fresh).entries)
      key: value,
  });

  @override
  void modelMap<K extends Object, V extends Object>(
    OdbModelMapField<M, K, V> field,
  ) {
    final to = field.holderOf(model);
    final from = field.holderOf(fresh);
    final type = field.kind.asType;
    final held = {for (final MapEntry(:key, :value) in to.entries) key: value};
    final filled = <K, V>{};
    for (final MapEntry(:key, :value) in from.entries) {
      final kept = held[key];
      if (kept == null || type == null) {
        filled[key] = value;
      } else {
        type.visitFields(_Filler(kept, value));
        filled[key] = kept;
      }
    }
    to.readFrom(filled, movesReplaced: true);
  }
}

/// The entries of a list of models of [kind], named [name], inside a field
/// sealed whole, once a refresh gave it [fresh] for the [held] it had:
/// each object of [held] the caller may hold stays when it can.
///
/// No entry has a node, so the content is the key, as a reconciler of a
/// list without keys takes it: an entry of [fresh] whose XML is the XML of
/// an entry of [held] takes that entry, the first one left of the same
/// XML, so that an entry left alone stays the same object wherever another
/// writer moved it. The entries left on both sides pair in order: each
/// entry of [held] left is filled in place with the entry of [fresh] at
/// the same rank among those left, an entry changed staying the same
/// object, and what [fresh] adds beyond that is taken as it is. A class
/// written by hand cannot be filled, and pairs only by its XML. Each entry
/// is written once, a cost of the size of the list that only a field
/// sealed whole pays, a small model.
///
/// ```dart
/// _matched(kind, 'items', [pen, ink], [inkRead, tapeRead]); // [ink, pen filled as tape]
/// ```
List<C> _matched<C extends Object>(
  OdbModelKind<C> kind,
  String name,
  List<C> held,
  List<C> fresh,
) {
  final waiting = <String, List<int>>{};
  for (var index = held.length - 1; index >= 0; index--) {
    if (_textOf(kind, held[index], name) case final text?) {
      (waiting[text] ??= []).add(index);
    }
  }
  final taken = List<bool>.filled(held.length, false);
  final matched = List<C?>.filled(fresh.length, null);
  for (var index = 0; index < fresh.length; index++) {
    final text = _textOf(kind, fresh[index], name);
    final same = text == null ? null : waiting[text];
    if (same == null || same.isEmpty) continue;
    final at = same.removeLast();
    taken[at] = true;
    matched[index] = held[at];
  }
  final type = kind.asType;
  var left = 0;
  for (var index = 0; index < fresh.length; index++) {
    if (matched[index] != null) continue;
    while (left < held.length && taken[left]) {
      left++;
    }
    if (type == null || left == held.length) {
      matched[index] = fresh[index];
      continue;
    }
    final kept = held[left++];
    type.visitFields(_Filler(kept, fresh[index]));
    matched[index] = kept;
  }
  return [for (final entry in matched) entry!];
}

/// The XML [entry], of [kind], writes as an entry named [name], or `null`
/// for one that misses a required value and does not write, which then
/// pairs by rank only.
String? _textOf<C extends Object>(OdbModelKind<C> kind, C entry, String name) {
  try {
    return writeKind(
      kind,
      entry,
      name,
    ).toXmlString(entityMapping: odbEntityMapping);
    // ignore: avoid_catching_errors
  } on StateError {
    return null;
  }
}
