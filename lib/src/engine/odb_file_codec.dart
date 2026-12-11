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

import 'dart:typed_data';

import 'package:opaldb/src/crypto/odb_crypto.dart';
import 'package:opaldb/src/engine/odb_changed_seals.dart';
import 'package:opaldb/src/engine/odb_model_cleanness.dart';
import 'package:opaldb/src/engine/odb_model_rebase.dart';
import 'package:opaldb/src/engine/odb_model_refresh.dart';
import 'package:opaldb/src/engine/odb_new_assets.dart';
import 'package:opaldb/src/fields/values/odb_asset.dart';
import 'package:opaldb/src/identity/odb_clock.dart';
import 'package:opaldb/src/nodes/doc/node_source.dart';
import 'package:opaldb/src/nodes/ops/node_op.dart';
import 'package:opaldb/src/nodes/ops/node_value.dart';
import 'package:opaldb/src/nodes/view/node_diff.dart';
import 'package:opaldb/src/nodes/view/node_flatten.dart';
import 'package:opaldb/src/nodes/view/node_reach.dart';
import 'package:opaldb/src/nodes/view/node_view.dart';
import 'package:opaldb/src/schema/odb_model_type.dart';
import 'package:opaldb/src/xml/xml_model_rendering.dart';
import 'package:opaldb/src/xml/xml_sealed_places.dart';

/// The engine of `opaldb` bound to the root [type] of a file, which a
/// `FileOdb` reads, writes and seals its models through.
///
/// A file of a tree holds models of a type it knows only as `Object`, a
/// `FileOdb<Bookstore?>` being a file of `Bookstore`, and the engine needs
/// the exact type of each model it walks; the tree builds one codec per
/// file from the descriptor of its root, `OdbFileCodec($BookstoreOdb.odbType)`,
/// which keeps that type. A file without a codec, whose root is a class
/// written by hand, is one node holding its XML, read and written by its
/// own `fromXml` and `toXml()`.
///
/// Each method names the type of the root explicitly: called from a
/// method that returns `Object`, the engine would otherwise be given
/// `Object` as the type of the models, and refuse the visitors of the
/// fields of `Bookstore`. For the same reason the tree builds a codec with
/// its type written out, `OdbFileCodec<Bookstore>(...)`.
///
/// ```dart
/// final codec = OdbFileCodec<Bookstore>($BookstoreOdb.odbType);
/// final view = codec.view(doc)!;
/// final store = codec.read(view); // a Bookstore
/// ```
final class OdbFileCodec<M extends Object> {
  /// The codec of the files whose root is [type].
  const OdbFileCodec(this.type);

  /// The descriptor of the root.
  final OdbModelType<M> type;

  /// The element of the root.
  String get rootName => type.rootName!;

  /// The view of [doc], or `null` for a document without a root.
  NodeView<Object>? view(NodeSource doc) => NodeView.of<M>(type, doc);

  /// A model of the root read from [view], of its own, for a caller
  /// ([NodeView.read]): its sealed fields closed, and each field calling
  /// [onEdited] at a change, for a model the tree hands out live.
  Object read(NodeView<Object> view, {void Function()? onEdited}) =>
      (view as NodeView<M>).read(onEdited: onEdited);

  /// The operations that turn [view] into [model], a model read from it
  /// that a caller changed, stamped by [clock].
  List<NodeOp> diff(NodeView<Object> view, Object model, OdbClock clock) =>
      diffNodes<M>(type, view as NodeView<M>, model as M, clock);

  /// The creations of [model], a root, and of everything it holds, stamped
  /// by [clock].
  List<NodeOp> flatten(Object model, OdbClock clock) =>
      flattenNodes<M>(type, model as M, null, clock);

  /// The nodes the model of [doc] reaches, which a compaction keeps.
  Set<NodeId> reached(NodeSource doc) => reachedNodes<M>(type, doc);

  /// Makes [model], saved, a model read from [view], the view of the
  /// document after the save, so that its next changes are told apart from
  /// those it was saved with; each field of a live model calls [onEdited]
  /// at its next change.
  void rebase(
    Object model,
    NodeView<Object> view, {
    void Function()? onEdited,
  }) => rebaseModel<M>(type, model as M, view, onEdited: onEdited);

  /// Whether [model] holds what the document held when it was read.
  bool isClean(Object model) => isCleanModel<M>(type, model as M);

  /// Makes [model], a model that holds no change unsaved, a model read
  /// from [view] in place, keeping the models it holds ([refreshModel]):
  /// what a live model does once the changes of another writer reached its
  /// file.
  void refresh(
    Object model,
    NodeView<Object> view, {
    void Function()? onEdited,
  }) => refreshModel<M>(type, model as M, view, onEdited: onEdited);

  /// The bytes of the file of [model] as XML, which an export writes.
  Uint8List render(Object model) => renderXmlFile<M>(type, model as M);

  /// Opens, by [open], the sealed fields of [model], a model read, those of an
  /// entry of a list once a caller reaches it ([openSealedPlaces]).
  void openSealed(
    Object model,
    void Function(List<OdbSealedPlace> places) open,
  ) => openSealedPlaces<M>(type, model as M, type.storedName!, open);

  /// The files of [model] made here, whose bytes a save writes into the
  /// tree first ([newAssets]).
  List<OdbAsset> newAssetsOf(Object model) => newAssets<M>(type, model as M);

  /// The sealed fields of [model] that may hold a value to seal.
  List<OdbChangedSeal> changedSealsOf(Object model) =>
      changedSeals<M>(type, model as M, type.storedName!);
}
