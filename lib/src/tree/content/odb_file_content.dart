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

/// One file of the content of a tree: its model [value], replaced by [set]
/// from a description.
///
/// The content `get` gives holds each file of the tree in one: the caller
/// changes the model in place through [value], or gives the file a whole
/// new model by its `<Model>Of`, without building the model itself. [M] is
/// the model, nullable for a file the tree may lack, and [D] what describes
/// it, `null` removing such a file.
///
/// ```dart
/// content.bookstore.value.name.set('Uptown');
/// content.member('ada').card.set(const CardOf(name: 'Ada'));
/// content.settings.set(null); // settings.xml goes at the next save
/// ```
final class OdbFileContent<M, D> {
  /// A file holding the model it starts with, whose descriptions `build`
  /// turns into models.
  OdbFileContent(this._value, {required M Function(D) build}) : _build = build;

  /// Builds the model of a description.
  final M Function(D description) _build;

  /// The model the file holds now.
  M _value;

  /// The model the file holds now, which the caller may change in place.
  M get value => _value;

  /// What the tree that read this content calls at each change, so that it
  /// saves the content by itself, or `null` for a content the caller built.
  void Function()? _onEdited;

  /// Makes this part tell the tree that read it of each change from now on,
  /// which the generated `readFrom` calls once the content is read.
  // ignore: avoid_setters_without_getters
  set onEdited(void Function()? onEdited) => _onEdited = onEdited;

  /// Gives the file the model [description] describes, in place of any.
  void set(D description) => setModel(_build(description));

  /// Gives the file [model] itself, in place of any: one read elsewhere or
  /// built by a cascade, and the one the generated `readFrom` read.
  // ignore: use_setters_to_change_properties
  void setModel(M model) {
    _value = model;
    _onEdited?.call();
  }
}
