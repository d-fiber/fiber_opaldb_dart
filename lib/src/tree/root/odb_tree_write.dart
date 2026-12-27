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

part of 'odb_tree_root.dart';

/// The files and folders the content of a tree holds now, which the content
/// gives to the snapshot it was read through at each save.
final class OdbTreeWrite {
  /// The snapshot of the read.
  final OdbSnapshot _snapshot;

  /// Each file and the model it holds now, `null` for a file removed.
  final _files = <_FileWrite<Object?>>[];

  /// Each folder per key removed, by its part and its key.
  final _folders = <_RemovedFolder>[];

  /// The keys of each part now, which the snapshot keeps after the write.
  final _keys = Map<Object, Set<String>>.identity();

  /// A write compared with [_snapshot].
  OdbTreeWrite._(this._snapshot);

  /// Writes [model] into the file of [node], or removes it when [model] is
  /// `null`; a file whose model did not change is left alone.
  void file<T>({required FileOdb<T> node, required T model}) => _files.add(_FileWrite(node: node, model: model));

  /// Removes the folder [key] of [part], with every file in it.
  void removed({required FoldersOdb<Object?> part, required String key}) =>
      _folders.add(_RemovedFolder(part: part, key: key));

  /// The keys of [part] the read saw and those of [now], the keys the
  /// content holds now, so that a key removed from the content is written
  /// as removed.
  Iterable<String> keys({required Object part, required Iterable<String> now}) {
    final current = now.toSet();
    _keys[part] = current;
    return {...?_snapshot._keys[part], ...current};
  }
}

/// One file of a write and the model it holds now.
final class _FileWrite<T> {
  /// The node of the file.
  final FileOdb<T> node;

  /// The model the file holds now, `null` for a file removed.
  final T model;

  /// Whether a save of [model] seals a value, which changes the file.
  late final bool isSealNeeded = node.needsSeal(model);

  /// The operations [prepare] made for [model], `null` before it ran or
  /// when the model changes nothing.
  FileChange<T>? _change;

  /// [node] holding [model].
  _FileWrite({required this.node, required this.model});

  /// Makes [model] call [onEdited] at each next change, once saved.
  void own(void Function() onEdited) => node.own(model: model, onEdited: onEdited);

  /// Makes the operations that write [model], without writing them, so
  /// that a model missing a required value throws before any file of the
  /// write is touched.
  ///
  /// Throws what [FileOdb.prepare] throws.
  void prepare() => _change = node.prepare(model, isRefusing: false);

  /// Writes the operations [prepare] made, if any.
  void apply() {
    if (_change case final change?) node.apply(change);
  }
}

/// A folder per key a write removes: the part that holds it and its key.
final class _RemovedFolder {
  /// The part of the folders per key.
  final FoldersOdb<Object?> part;

  /// The key of the folder removed.
  final String key;

  /// The folder [key] of [part].
  const _RemovedFolder({required this.part, required this.key});

  /// The path of the folder removed.
  String get path => part.folderOf(key).path;
}
