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

import '../../fields/values/sealed_value.dart';
import '../../schema/odb_schema.dart';
import 'xml_model_filler.dart';
import 'xml_model_follower.dart';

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
/// followUnsealed(field.kind, holder: loan.book, model: book);
/// book.author.set('Ray'); // loan.book is sealed again by the next save
/// ```
void followUnsealed<C extends Object>({
  required OdbModelKind<C> kind,
  required SealedValue<C> holder,
  required C model,
}) {
  final type = kind.asType;
  if (type == null) return;
  late final XmlModelFollower<C> follower;
  void edited() {
    if (identical(holder.clearValue, model)) holder.replaceWith(model);
  }

  void grown() {
    edited();
    if (identical(holder.clearValue, model)) type.visitFields(follower);
  }

  follower = XmlModelFollower(model: model, edited: edited, grown: grown);
  type.visitFields(follower);
}

/// The model each field sealed whole held before a refresh closed it,
/// which [reuseUnsealed] fills again when the tree opens the new text, so
/// that the model a caller holds stays the one the field holds.
final _unsealed = Expando<Object>('unsealed');

/// Keeps the model [holder] holds in the clear, if any, for [reuseUnsealed],
/// before a refresh gives [holder] the new sealed text of another writer.
void keepUnsealed(SealedValue<Object> holder) {
  final held = holder.clearValue;
  if (held != null) _unsealed[holder] = held;
}

/// The model to open [holder] with: [fresh], just read from its new sealed
/// text, or the model [holder] held before a refresh ([keepUnsealed]), made
/// in place to hold what [fresh] holds, the objects of [fresh] taken over.
///
/// Inside a field sealed whole no entry has a node of its own, so an entry
/// of a list is found by its content ([XmlModelFiller]): one that holds what it
/// held stays the object the caller holds, wherever it moved, and one that
/// changed is filled in place. A model held in a field or under a key of a
/// map stays and is filled in turn.
C reuseUnsealed<C extends Object>(
  OdbModelKind<C> kind, {
  required SealedValue<C> holder,
  required C fresh,
}) {
  final kept = _unsealed[holder];
  _unsealed[holder] = null;
  final type = kind.asType;
  if (kept is! C || type == null) return fresh;
  type.visitFields(XmlModelFiller(model: kept, fresh: fresh));
  return kept;
}
