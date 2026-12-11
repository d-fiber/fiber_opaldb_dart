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

import 'dart:async';

import 'package:meta/meta.dart';
import 'package:opaldb/src/nodes/doc/node_source.dart';
import 'package:opaldb/src/nodes/ops/node_value.dart';
import 'package:opaldb/src/schema/odb_field.dart';
import 'package:opaldb/src/schema/odb_model_type.dart';
import 'package:opaldb/src/tree/file_odb.dart';
import 'package:xml/xml.dart';

/// One step of the data of a tree, from the version before to [version]:
/// what a change of the models that a rename, a default or a new field
/// does not cover needs, a field that changes its type, a field split in
/// two, or a value computed from others.
///
/// A tree is given its migrations by `initialize`. The data of a folder
/// carries the version of the last migration that ran on it, none at
/// first; each migration of a later version runs once, in order, on the
/// content of the whole tree, and its changes are written with the new
/// version in one batch of the journal, so that a stop in the middle leaves
/// the data as it was before the migration.
///
/// ```dart
/// await library.initialize(
///   path: 'my.library',
///   migrations: [
///     OdbMigration(
///       version: 2,
///       migrate: (OdbMigrating<LibraryContent> migrating) {
///         for (final book in migrating.content.bookstore.books) {
///           final pages = migrating.stored(book).valueOf('pages');
///           if (pages is String) book.pages.set(int.parse(pages));
///         }
///       },
///     ),
///   ],
/// );
/// ```
final class OdbMigration<C> {
  /// The migration that brings the data to [version], 1 or more, by
  /// [migrate].
  const OdbMigration({required this.version, required this.migrate});

  /// The version the data holds once [migrate] ran, above that of every
  /// migration before it.
  final int version;

  /// Changes the content of the tree that [OdbMigrating.content] gives in
  /// place; what it changed is written once it returns. It must give the
  /// same result each time it runs on the same data: two writers that open
  /// the same folder at once may both run it.
  final FutureOr<void> Function(OdbMigrating<C> migrating) migrate;
}

/// What a migration reads and changes: the [content] of the tree, read
/// by the models of this program, and what its journals hold, read by
/// [stored].
///
/// A value the models of this program can not read, one stored as a text
/// that a field now reads as a number, reads as missing in [content], the
/// default of its field or none, and stays readable by [stored].
final class OdbMigrating<C> {
  /// The content of a tree whose data holds the version [from].
  @internal
  OdbMigrating(this.content, {required this.from, required this.files});

  /// The content of the tree, whose changes are written once the migration
  /// returns.
  final C content;

  /// The version of the data before this migration, 0 for data no
  /// migration ran on.
  final int from;

  /// The files read into [content], each with the model it gave.
  final Map<FileOdb<Object?>, Object?> files;

  /// The node of each model of [content], found at the first [stored].
  Map<Object, StoredNode>? _nodes;

  /// What the journals hold for [model], a model of [content]: the values
  /// of its node by the names they are stored under, a field this program
  /// no longer declares or one it reads as another type included.
  ///
  /// Throws an [ArgumentError] for a model that is not part of [content]
  /// or that the migration added.
  ///
  /// ```dart
  /// migrating.stored(book).valueOf('name'); // 'Erik T. Ray', of a removed field
  /// ```
  StoredNode stored(Object model) {
    final nodes = _nodes ??= _paired(files);
    return nodes[model] ??
        (throw ArgumentError.value(
          model,
          'model',
          'is no model the journals hold in this content',
        ));
  }
}

/// What the journals hold for one model: its values, and the models it
/// holds, by the names they are stored under.
///
/// ```dart
/// final node = migrating.stored(book);
/// node.valueOf('pages'); // '320', a text before the field was an int
/// node.childOf('cover')?.valueOf('color');
/// node.entriesOf('notes').length;
/// ```
final class StoredNode {
  /// The node [_id] of [_doc].
  StoredNode._(this._doc, this._id);

  /// The document the node lies in.
  final NodeSource _doc;

  /// The node.
  final NodeId _id;

  /// The value stored under [name]: a `String`, an `int`, a `double` or a
  /// `bool`, or `null` for none, for a value sealed and for a file.
  Object? valueOf(String name) => switch (_doc.valueOf(_id, name)) {
    final String text => text,
    final int number => number,
    final double number => number,
    final bool flag => flag,
    _ => null,
  };

  /// The model stored under [name], an object field, or `null`.
  StoredNode? childOf(String name) => switch (_doc.slotOf(_id, name)) {
    final NodeId id => StoredNode._(_doc, id),
    null => null,
  };

  /// The entries stored under [name], a list, in order.
  List<StoredNode> entriesOf(String name) => [
    for (final entry in _doc.orderOf(_id, name)) StoredNode._(_doc, entry.id),
  ];

  /// The entries stored under [name], a map, by the text of their keys.
  Map<String, StoredNode> keysOf(String name) => {
    for (final entry in _doc.keysOf(_id, name))
      entry.key: StoredNode._(_doc, entry.id),
  };
}

/// The node of each model of [files], found by walking each model with the
/// document of its file.
Map<Object, StoredNode> _paired(Map<FileOdb<Object?>, Object?> files) {
  final nodes = Map<Object, StoredNode>.identity();
  for (final MapEntry(key: file, value: model) in files.entries) {
    final type = file.modelType;
    final doc = file.storedDoc;
    final root = doc.root;
    if (type == null || model == null || root == null) continue;
    type.withType(<X extends Object>(OdbModelType<X> type) {
      _pair(type, model as X, StoredNode._(doc, root), nodes);
    });
  }
  return nodes;
}

/// Notes [node] as the node of [model], of [type], and pairs what it holds.
void _pair<M extends Object>(
  OdbModelType<M> type,
  M model,
  StoredNode node,
  Map<Object, StoredNode> nodes,
) {
  nodes[model] = node;
  type.visitFields(_Pairing(model, node, nodes));
}

/// Pairs the models one model holds with the nodes its node holds.
final class _Pairing<M extends Object> implements OdbFieldVisitor<M, void> {
  /// The pairing of the fields of [model], whose node is [node].
  _Pairing(this.model, this.node, this.nodes);

  /// The model whose fields this pairs.
  final M model;

  /// Its node.
  final StoredNode node;

  /// The pairs found so far.
  final Map<Object, StoredNode> nodes;

  /// Pairs [held], of [kind], with [child].
  void _held<C extends Object>(OdbModelKind<C> kind, C held, StoredNode child) {
    final type = kind.asType;
    if (type == null) {
      nodes[held] = child;
    } else {
      _pair(type, held, child, nodes);
    }
  }

  @override
  void value<T extends Object>(OdbValueField<M, T> field) {}

  @override
  void object<C extends Object>(OdbObjectField<M, C> field) {
    if (field.isSealed) return;
    final held = field.holderOf(model).clearValue;
    final child = node.childOf(field.storedName);
    if (held != null && child != null) _held(field.kind, held, child);
  }

  @override
  void valueList<V extends Object>(OdbValueListField<M, V> field) {}

  @override
  void modelList<C extends Object>(OdbModelListField<M, C> field) {
    final entries = node.entriesOf(field.storedName);
    final held = [...field.holderOf(model)];
    for (
      var index = 0;
      index < held.length && index < entries.length;
      index++
    ) {
      _held(field.kind, held[index], entries[index]);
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
    final keys = node.keysOf(field.storedName);
    for (final MapEntry(:key, :value) in field.holderOf(model).entries) {
      if (keys[field.keyCodec.format(key)] case final child?) {
        _held(field.kind, value, child);
      }
    }
  }
}

/// The error of a write refused because the data of the tree holds a later
/// version than the migrations of this program know: a newer program
/// migrated it, and this one, which would write it in an older shape, only
/// reads it.
final class OdbVersionError implements Exception {
  /// The refusal of a write of data at [stored] by a program whose
  /// migrations reach [known].
  const OdbVersionError({required this.stored, required this.known});

  /// The version the data holds.
  final int stored;

  /// The version of the last migration of this program.
  final int known;

  @override
  String toString() =>
      'OdbVersionError: the data holds version $stored, and this program '
      'knows migrations up to $known only: it reads the data, and a newer '
      'program writes it.';
}

/// The version of the data an XML file exported from a tree holds, as its
/// `<?opaldb schema="2"?>` line says, or 0 for a file without one: data no
/// migration ran on, or XML a person wrote.
///
/// A program that imports an export checks it against the version of its
/// last migration, and migrates what it reads itself when it is older.
///
/// ```dart
/// xmlSchemaVersion(XmlDocument.parse(File('bookstore.xml').readAsStringSync()));
/// ```
int xmlSchemaVersion(XmlDocument document) {
  for (final node in document.children) {
    if (node case XmlProcessing(target: 'opaldb', :final value)) {
      final found = RegExp(r'schema="(\d+)"').firstMatch(value);
      if (found != null) return int.parse(found[1]!);
    }
  }
  return 0;
}
