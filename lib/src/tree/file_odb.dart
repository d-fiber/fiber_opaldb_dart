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
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:meta/meta.dart';
import 'package:path/path.dart' as p;
import 'package:xml/xml.dart';

import '../crypto/odb_crypto.dart';
import '../crypto/odb_seal.dart';
import '../engine/odb_file_codec.dart';
import '../fields/values/odb_asset.dart';
import '../journal/durable_temporary.dart';
import '../journal/node_store.dart';
import '../nodes/doc/node_doc.dart';
import '../nodes/doc/node_source.dart';
import '../nodes/ops/node_anchor.dart';
import '../nodes/ops/node_op.dart';
import '../nodes/view/node_view.dart';
import '../schema/odb_model_type.dart';
import '../xml/odb_entity_mapping.dart';
import '../xml/reading.dart';
import '../xml/xml_line_ends.dart';
import 'file_watch.dart';
import 'odb_tree_root.dart';
import 'write_lock.dart';

/// One file of a tree, read as a model and written back.
///
/// A tree declared by `@OpalDB` gives one node per `FileOdb` getter, and
/// the node does what each file of a project needs: a read that builds the
/// model again only when the file changed, a stream that follows it, and a
/// write that never loses a change made by another program in between. Each
/// read gives a model of its own, which the caller changes in place and
/// saves.
///
/// The file is a document of the table of nodes of the tree
/// (`NodeStore`): each model a node, each change a few operations added to
/// the journal of its writer, so that saving one book of a million writes
/// that book. XML is what [exportXml] writes, on demand.
///
/// A missing file reads as `empty` gives it: a model without values for a
/// file every tree holds, `null` for a file a tree may lack. In a tree that
/// merges its writers, a save never refuses: its changes merge with those
/// of the others. In any other tree a save is refused with an
/// [OdbConflict] when the file changed since the model was read, and
/// [update] reads, changes and writes under one lock, so two programs never
/// lose each other's change.
///
/// A model with fields marked `.sealed()` keeps them sealed in the file. A read
/// opens them with the private key of the tree's `OdbCrypto` when it has one,
/// and leaves them closed otherwise; a save seals each value set since with
/// the tree's public key, and writes the others back as they were read.
///
/// ```dart
/// final store = await library.bookstore.get();
/// store.books.add(
///   const BookOf(title: TitleOf(text: 'Learning XML'), author: 'Erik T. Ray'),
/// );
/// await library.bookstore.save(store);
///
/// await library.bookstore.update((store) => store.name.set('Downtown'));
/// library.bookstore.stream.listen((store) => print(store.books.length));
/// await library.bookstore.exportXml(path: 'export/bookstore.xml');
/// ```
final class FileOdb<T> {
  /// The node of the file at [path], relative to [folder] and written with
  /// `/`, read by [read], written by [write], and read as [empty] gives when
  /// the file is missing.
  ///
  /// With [codec], the codec of the root of the file, each model is a node
  /// and each change a change of the nodes it touches: the tree gives one
  /// for a model the generator describes. Without it, a class written by hand, the file
  /// is one node holding its XML, read by [read] and written by [write].
  ///
  /// [beforeCreate] runs before a save creates the file, and refuses it by
  /// throwing: a part of keys refuses there a key that another one spells
  /// otherwise.
  FileOdb(
    this.folder,
    this.path, {
    required T Function(XmlElement element) read,
    required XmlElement Function(T model) write,
    required T Function() empty,
    OdbTreeRoot? root,
    List<OdbSealedPlace> Function(T model)? sealed,
    OdbFileCodec<Object>? codec,
    void Function()? beforeCreate,
  }) : file = File(p.joinAll([folder, ...p.posix.split(path)])),
       _read = read,
       _write = write,
       _empty = empty,
       _root = root ?? OdbTreeRoot(folder),
       _sealed = sealed,
       _codec = codec,
       _beforeCreate = beforeCreate {
    _root.onClose(_release);
  }

  /// The folder of the tree.
  final String folder;

  /// The path of the file in [folder], with `/`.
  final String path;

  /// Where the file is in the folder of the tree, which names it for the
  /// locks and the folders of a tree, and which [exportXml] writes to by
  /// default.
  final File file;

  /// Builds a model from the root element of the file.
  final T Function(XmlElement element) _read;

  /// Writes a model as the root element of the file.
  final XmlElement Function(T model) _write;

  /// The model of a missing file.
  final T Function() _empty;

  /// The root of the tree, whose folder must exist, whose store keeps the
  /// nodes and whose keys open and seal.
  final OdbTreeRoot _root;

  /// The keys of the tree.
  OdbCrypto get _crypto => _root.crypto;

  /// The sealed fields of a model, or `null` for a model that has none.
  final List<OdbSealedPlace> Function(T model)? _sealed;

  /// The engine of the root of the file, or `null` for a class written by
  /// hand.
  final OdbFileCodec<Object>? _codec;

  /// What runs before a save creates the file, or `null`.
  final void Function()? _beforeCreate;

  /// The store of the tree.
  NodeStore get _store => _root.store;

  /// The path of the document of the file in the store: its path from the
  /// folder of the tree, with `/`.
  late final String docPath = p.posix.joinAll(
    p.split(p.relative(file.path, from: _root.folder)),
  );

  /// The view built last, with the document and its length it was built
  /// from, `null` before the first or for a missing file.
  _HeldView? _view;

  /// The view each copy handed out comes from, which its save is told
  /// apart from.
  final _viewOf = Expando<NodeView<Object>>();

  /// The document and its length when each model was read or saved, which a
  /// save in a tree that does not merge compares with the document now.
  final _readAt = Expando<FileStamp>();

  /// What each live model this node handed out calls at a change of one of
  /// its fields, which a save gives again to the fields of the model, those
  /// of the entries the caller added included.
  final _onEditedOf = Expando<void Function()>();

  /// The live models this node handed out, held weakly so that a model the
  /// caller dropped goes, which [_refreshLive] gives the changes of other
  /// writers.
  final _live = <WeakReference<Object>>[];

  /// How many live models [_live] held when it last dropped those gone,
  /// which tells when to drop them again so that it never grows more than
  /// twice what is alive.
  var _liveKept = 0;

  /// Whether the tree refreshes this file each time the journals move
  /// under it, which the first live model asks.
  var _isFollowed = false;

  /// The watch behind [stream].
  late final _watch = _root.watchOf<T>(() => stampNow, getSync);

  /// Lets go of the view read last and of the live models handed out,
  /// which the tree calls once it is closed.
  void _release() {
    _view = null;
    _live.clear();
    _liveKept = 0;
    _isFollowed = false;
  }

  /// A model of the file as it is now, of its own, saved by itself.
  ///
  /// The model is live: each change of one of its fields, or of a model it
  /// holds, is saved once the caller's code of this turn ran, without any
  /// call, and the tree's `saveState` tells where the saves stand. The
  /// changes of other writers come into it in place, those a pull or another
  /// program writes as they arrive and those another model of this file saves, once it
  /// holds no change of its own unsaved: a change of its own is saved
  /// first, merged with theirs, and the model then holds both. The objects
  /// it holds stay the same, a book a screen holds included, unless another
  /// writer removed it. A tree that does not merge its writers refuses a
  /// save of a model changed while another program changed the file,
  /// which `saveState` shows as failed.
  ///
  /// A file written by a class by hand, and a missing file, give a model
  /// that is not live: the caller writes it by [save].
  ///
  /// ```dart
  /// final store = library.bookstore.getSync();
  /// store.name.set('Downtown'); // saved once this turn ends
  /// ```
  ///
  /// Throws an [OdbReadError] naming the file when its nodes do not read as
  /// the model, which a journal written by another program can hold.
  T getSync() {
    _root.requireExists();
    late final T model;
    return model = _copy(
      open: true,
      onEdited: () => _root.autosave.edited(model as Object, () => save(model)),
    );
  }

  /// A model of the file as it is now, each of whose fields calls
  /// [onEdited] at a change, which the read of a whole tree hands out so
  /// that it saves the tree together.
  ///
  /// Throws as [getSync] does.
  @internal
  T readLive(void Function() onEdited) {
    _root.requireExists();
    return _copy(open: true, onEdited: onEdited);
  }

  /// Makes [model], which the write of a whole tree is about to save, call
  /// [onEdited] at each next change, a model the caller built and set
  /// included.
  @internal
  void own(T model, void Function() onEdited) {
    if (model != null) _onEditedOf[model as Object] = onEdited;
  }

  /// A model of the file as it is now, of its own, read without blocking.
  ///
  /// Throws as [getSync] does.
  Future<T> get() async => getSync();

  /// The model of the file as it is now, the value [stream] follows.
  T get value => _watch.value;

  /// The model: once as soon as a listener listens, then once more each
  /// time the file changes.
  Stream<T> get stream => _watch.stream;

  /// Writes [model], read from this node or built, or removes the file for
  /// `null` in a tree that may lack it; the file is created when it is
  /// missing.
  ///
  /// In a tree that merges its writers, a save never refuses: it adds the
  /// changes of [model] since its read to the journal of this writer, and
  /// the changes of others made meanwhile merge with them. A model built by
  /// the caller replaces the file whole. In any other tree, a save throws an
  /// [OdbConflict], and writes nothing, when the file changed since this
  /// model was read or exists for a built model: the caller reads it again
  /// and redoes its change, or calls [update].
  Future<void> save(T model) async {
    _root.requireExists();
    if (needsSeal(model)) await _crypto.ensurePublicKey();
    await WriteLock(_store.lockPath).hold(() => _put(model, refuse: true));
  }

  /// Reads the file, lets [change] change its model in place, and writes it,
  /// under one lock that every other save and update of the tree waits for.
  ///
  /// Returns the model as written. A file a tree may lack gives `null` to
  /// [change] when it is missing, and that model is written as it was: a
  /// file is created by [save].
  Future<T> update(FutureOr<void> Function(T model) change) async {
    _root.requireExists();
    return WriteLock(_store.lockPath).hold(() async {
      _root.requireExists();
      final model = _copy(open: true);
      await change(model);
      if (needsSeal(model)) await _crypto.ensurePublicKey();
      await _put(model, refuse: false);
      return model;
    });
  }

  /// Writes the file as it is now as XML, at [path], or at its own place in
  /// the folder of the tree, and removes it there when the file is missing.
  ///
  /// The XML is the root element of the model indented by two spaces after
  /// an XML declaration, sealed values sealed, which another program reads
  /// or a person looks at in a shared repository. It is a copy: a tree
  /// never reads it back, its nodes staying the only source. The data of a
  /// tree a migration ran on says its version after the declaration,
  /// `<?opaldb schema="2"?>`, which `xmlSchemaVersion` reads.
  ///
  /// The files the model names, a picture or a PDF, are written beside it
  /// as their plain bytes, into [assets], `assets/` next to the XML by
  /// default, each as `<sha256>/<name>`: the XML names a file by its
  /// SHA-256, which finds its folder. A file the tree does not hold yet is
  /// waited for first, so an export waits for a file a pull has not
  /// brought yet.
  ///
  /// ```dart
  /// await library.bookstore.exportXml(path: 'export/bookstore.xml');
  /// // export/bookstore.xml, export/assets/9f86d0…/cover.png
  /// ```
  Future<void> exportXml({String? path, String? assets}) async {
    _root.requireExists();
    if (path == null && _root.isFile) {
      throw ArgumentError.notNull('path: a tree kept in one file has no folder to export into');
    }
    final target = File(path ?? file.path);
    final model = _copy(open: false);
    if (model == null) {
      if (target.existsSync()) target.deleteSync();
      return;
    }
    final codec = _codec;
    final written = codec == null ? xmlFileText(_write(model)) : utf8.decode(codec.render(model));
    final version = _root.storedVersion;
    final text = version == 0 ? written : written.replaceFirst('?>\n', '?>\n<?opaldb schema="$version"?>\n');
    target.parent.createSync(recursive: true);
    writeFileAtomically(target, text);
    await _exportAssets(assets ?? p.join(target.parent.path, 'assets'));
  }

  /// Writes the plain bytes of every file the model of this file names
  /// into [folder], each as `<sha256>/<name>`, fetched first when the tree
  /// does not hold it yet, so that an export holds what its XML names.
  ///
  /// The SHA-256 a file element of the XML carries finds its folder, and
  /// the name it carries the file inside, the name the file was imported
  /// with; a file already there is left as it is, so that two files of
  /// the tree that name one image copy it once.
  Future<void> _exportAssets(String folder) async {
    final store = _store.assets;
    for (final text in _store.doc(docPath).referencedAssetTexts()) {
      final OdbAsset asset;
      try {
        asset = OdbAsset.parse(text).placedIn(store.folder);
      } on FormatException {
        continue;
      }
      final name = p.basename(asset.name);
      final target = File(
        p.join(folder, asset.sha256, name.isEmpty ? 'file' : name),
      );
      if (target.existsSync()) continue;
      await asset.fetch();
      target.parent.createSync(recursive: true);
      final partial = DurableTemporary.beside(target.path);
      try {
        await asset.openRead().pipe(partial.openWrite());
        partial.renameSync(target.path);
      } on Object {
        if (partial.existsSync()) partial.deleteSync();
        rethrow;
      }
    }
  }

  /// The stamp of the file at the read of [model], or [FileStamp.missing]
  /// for `null` or a model this node did not read, which the read of a
  /// whole tree keeps to refuse a conflict.
  @internal
  FileStamp readStampOf(T model) => model == null ? FileStamp.missing : _readAt[model as Object] ?? FileStamp.missing;

  /// Whether [model] holds what the file held when this node handed it
  /// out, unchanged since, which the write of a whole tree leaves alone.
  ///
  /// A model handed out for a missing file is unchanged while the file is
  /// still missing and the model is still what a missing file reads as.
  @internal
  bool isUnchanged(T model) {
    if (model == null) return !exists;
    final view = _viewOf[model as Object];
    if (view == null) return !exists && isEmpty(model);
    final codec = _codec;
    return codec != null && codec.isClean(model);
  }

  /// Whether a save of [model] seals a value, so that the tree needs its
  /// public key first, and the file changes.
  @internal
  bool needsSeal(T model) {
    if (model == null) return false;
    final codec = _codec;
    if (codec == null) {
      return sealedPlacesOf(
        model,
      ).any((place) => !place.field.isSealed && place.clear() != null);
    }
    if (_sealed == null) return false;
    return codec.changedSealsOf(model as Object).any((seal) => !seal.field.isSealed && seal.clear() != null);
  }

  /// Writes the public key of the tree's keys into its ring when it is
  /// not there yet, before a write that seals.
  ///
  /// Throws a [StateError] for a tree opened without keys.
  @internal
  Future<void> ensurePublicKey() => _crypto.ensurePublicKey();

  /// The stamp of the file now: its document and how many operations it
  /// applied, so that it moves with each change of this file only.
  @internal
  FileStamp get stampNow {
    _store.refresh();
    final doc = _store.doc(docPath);
    if (!doc.exists) return FileStamp.missing;
    return FileStamp.ofNames([
      '$docPath:${identityHashCode(doc)}:${doc.length}',
    ]);
  }

  /// Whether the file exists.
  @internal
  bool get exists {
    _store.refresh();
    return _store.doc(docPath).exists;
  }

  /// The path of the lock every save of the tree holds, which the write of
  /// a whole tree takes once for all its files.
  @internal
  String get lockPath => _store.lockPath;

  /// Whether the tree merges the writers of this file, so that the write of
  /// a whole tree does not refuse a file another writer changed.
  @internal
  bool get merges => _root.merges;

  /// The document of this file in the journals, which a migration reads
  /// the values of its nodes from.
  @internal
  NodeSource get storedDoc => _store.doc(docPath);

  /// The type of the model of this file, or `null` for a class written by
  /// hand.
  @internal
  OdbModelType<Object>? get modelType => _codec?.type;

  /// The model of the file while it is missing, which the write of a whole
  /// tree compares a file it never read with.
  @internal
  T emptyModel() => _empty();

  /// Writes or removes the file without its lock, which the write of a
  /// whole tree takes first, and without refusing a conflict, which it
  /// refused already.
  @internal
  Future<void> putUnlocked(T model) => _put(model, refuse: false);

  /// The sealed fields of [model], which the key operations of the tree
  /// walk.
  @internal
  List<OdbSealedPlace> sealedPlacesOf(T model) => model == null || _sealed == null ? const [] : _sealed(model);

  /// A model of the file as it is now, its sealed fields opened when the
  /// tree holds its key, and not live: what a query reads the values of
  /// the file from, and drops.
  ///
  /// Throws as [getSync] does.
  @internal
  T readQueried() => _copy(open: true);

  /// A model of the file whose sealed fields stay closed, which a reset of
  /// the tree reads without any key.
  @internal
  T getUnopened() {
    _root.requireExists();
    return _copy(open: false);
  }

  /// The view of the document of the file as it is now, built again only
  /// when the document changed, or `null` for a missing file.
  ///
  /// Throws an [OdbReadError] naming the file when its nodes do not read.
  NodeView<Object>? _viewNow() {
    _store.refresh();
    final doc = _store.doc(docPath);
    if (_codec case final codec?) {
      _store.know(docPath, codec.reached);
    }
    if (!doc.exists) {
      _view = null;
      return null;
    }
    final held = _view;
    if (held != null && held.isOf(doc)) return held.view;
    final codec = _codec;
    if (codec == null) return null;
    final NodeView<Object> view;
    try {
      view = codec.view(doc)!;
    } on OdbReadError catch (error) {
      throw OdbReadError('$path: ${error.message}');
    }
    _view = _HeldView(view, doc, doc.length);
    return view;
  }

  /// The model of a file of a class written by hand, read from the XML its
  /// one node holds, or the empty model for a missing file.
  ///
  /// Throws an [OdbReadError] naming the file when that XML does not read.
  T _handModel() {
    _store.refresh();
    final doc = _store.doc(docPath);
    final root = doc.root;
    final text = root == null ? null : doc.valueOf(root, '');
    if (text is! String) return _empty();
    try {
      return _read(XmlDocument.parse(xmlLineEnds(text)).rootElement);
    } on XmlException catch (error) {
      throw OdbReadError('$path: ${error.message}');
    }
  }

  /// A model of the file for a caller, of its own, a view on the
  /// document of the file ([NodeView.read]), or the empty model for a
  /// missing file; a sealed field stays closed unless [open], and each
  /// field of a model of a file of nodes calls [onEdited] at a change.
  T _copy({required bool open, void Function()? onEdited}) {
    final codec = _codec;
    final stamp = stampNow;
    if (codec == null) {
      final model = _handModel();
      if (open) _open(model);
      if (model != null) _readAt[model] = stamp;
      return model;
    }
    final view = _viewNow();
    if (view == null) {
      final model = _empty();
      if (model != null) _readAt[model] = FileStamp.missing;
      return model;
    }
    final model = codec.read(view, onEdited: onEdited) as T;
    if (onEdited != null) {
      _onEditedOf[model as Object] = onEdited;
      _keepLive(model);
    }
    if (open) _open(model);
    _viewOf[model as Object] = view;
    _readAt[model] = stamp;
    return model;
  }

  /// Adds to the journal of this writer the changes of [model], `null` to
  /// remove the file.
  ///
  /// With [refuse], in a tree that does not merge, a model read before the
  /// file changed, or built while it exists, is refused. In a tree that
  /// merges, the changes of [model] since its read merge with those of
  /// other writers made meanwhile.
  ///
  /// Throws an [OdbConflict] for a refused save.
  Future<void> _put(T model, {required bool refuse}) async {
    final change = prepare(model, refuse: refuse);
    if (change != null) apply(change);
  }

  /// The operations a save of [model] adds, checked but not written yet,
  /// or `null` when it adds none: what the write of a whole tree gathers
  /// for every file before it writes one, so that a model it refuses
  /// leaves every file as it was.
  ///
  /// Throws as [_put] does, and a [StateError] for a model that misses a
  /// required value.
  @internal
  FileChange<T>? prepare(T model, {required bool refuse}) {
    final store = _store
      ..ensureEpoch()
      ..refresh();
    _root.requireWritable();
    final doc = store.doc(docPath);
    if (model != null && !doc.exists) _beforeCreate?.call();
    if (refuse && !merges) {
      final readAt = model == null ? null : _readAt[model as Object] ?? FileStamp.missing;
      if (readAt != null && readAt != stampNow) {
        throw OdbConflict(
          '$path changed since this model was read: read it again and redo '
          'the change.',
        );
      }
    }
    final codec = _codec;
    final List<NodeOp> ops;
    var isForeign = false;
    if (model == null) {
      if (!doc.exists) return null;
      ops = [NodeRootOp(store.clock.next(), null)];
    } else {
      _seal(model);
      final view = _viewOf[model as Object];
      final current = _view;
      isForeign = view != null && (current == null || !identical(current.view, view) || current.length != doc.length);
      if (view == null || !doc.exists || codec == null) {
        final created = codec == null
            ? [
                NodeCreateOp(store.clock.next(), null, {
                  '': _write(
                    model,
                  ).toXmlString(entityMapping: odbEntityMapping),
                }),
              ]
            : codec.flatten(model, store.clock);
        ops = anchoredCreation(
          created.single as NodeCreateOp,
          last: doc.rootOp,
          clock: store.clock,
        );
      } else {
        ops = codec.diff(view, model, store.clock);
      }
    }
    return FileChange._(model, ops, isForeign: isForeign);
  }

  /// Writes the operations of [change] to the journal of this writer, and
  /// makes its model a model read from the file as it is then, the changes of
  /// other writers merged with its own included; the other live models of
  /// this file receive the change too ([_refreshLive]).
  @internal
  void apply(FileChange<T> change) {
    if (change._ops.isEmpty) return;
    final model = change._model;
    final codec = _codec;
    if (model != null && codec != null) {
      for (final asset in codec.newAssetsOf(model)) {
        _store.assets.keep(asset);
        _store.shareAsset(asset.sha256);
      }
    }
    _store.append(docPath, change._takeOps());
    final after = _viewNow();
    if (model != null && after != null && codec != null) {
      if (change._isForeign) {
        _refresh(model as Object, after);
      } else {
        codec.rebase(model as Object, after, onEdited: _onEditedOf[model]);
        _viewOf[model] = after;
        _readAt[model] = stampNow;
      }
    }
    _refreshLive();
    _watch.compare();
  }

  /// Gives each live model of this file that holds no change unsaved the
  /// file as it is now, in place, when it was read or refreshed before the
  /// last change: what a tree calls once the journals brought changes of
  /// other writers to this file, and what a save of this file does for the other
  /// models of it.
  ///
  /// A model with a change of its own unsaved is left alone: its save,
  /// which the autosave makes at the end of the turn, merges both, and
  /// refreshes it then. A model the caller dropped is forgotten.
  ///
  /// Throws an [OdbReadError] naming the file when its nodes do not read.
  @internal
  void refreshLive() => _refreshLive();

  /// The body of [refreshLive].
  void _refreshLive() {
    final codec = _codec;
    if (codec == null || _live.isEmpty) return;
    final now = _viewNow();
    if (now == null) return;
    for (final reference in [..._live]) {
      final model = reference.target;
      if (model == null) continue;
      final view = _viewOf[model];
      if (view == null || identical(view, now) || !codec.isClean(model)) {
        continue;
      }
      _refresh(model, now);
    }
  }

  /// Gives each live model of this file the file as it is now, in place,
  /// those with a change of their own unsaved included, whose change goes:
  /// what a transaction that failed does, its changes never written.
  ///
  /// Throws an [OdbReadError] naming the file when its nodes do not read.
  void _rereadLive() {
    if (_codec == null || _live.isEmpty) return;
    final now = _viewNow();
    if (now == null) return;
    for (final reference in [..._live]) {
      final model = reference.target;
      if (model == null || _viewOf[model] == null) continue;
      _refresh(model, now);
    }
  }

  /// Makes [model], which holds no change unsaved, a model read from
  /// [view] in place, its sealed fields opened again and its stamp the one of the
  /// file now.
  void _refresh(Object model, NodeView<Object> view) {
    _codec!.refresh(model, view, onEdited: _onEditedOf[model]);
    _open(model as T);
    _viewOf[model] = view;
    _readAt[model] = stampNow;
  }

  /// Keeps [model], a live model handed out, for [_refreshLive], and drops
  /// those gone once the list doubled; the first one also asks the tree to
  /// refresh this file each time the journals bring a change of it.
  void _keepLive(Object model) {
    if (!_isFollowed) {
      _isFollowed = true;
      _root
        ..onReceived(docPath, _refreshLive)
        ..onRolledBack(_rereadLive);
    }
    _live.add(WeakReference(model));
    if (_live.length > 2 * _liveKept + 8) {
      _live.removeWhere((reference) => reference.target == null);
      _liveKept = _live.length;
    }
  }

  /// Whether [model] is what a missing file reads as, which the write of a
  /// whole tree leaves unwritten for a file it never read: it writes what
  /// that model writes, or misses a required value as that model does.
  @internal
  bool isEmpty(T model) {
    if (model == null) return true;
    final empty = _empty();
    if (empty == null) return false;
    final written = _rendered(model);
    final missing = _rendered(empty);
    if (written == null || missing == null) return written == missing;
    return sameBytes(written, missing);
  }

  /// The XML [model] writes, or `null` for a model that misses a required
  /// value and does not render.
  Uint8List? _rendered(T model) {
    final codec = _codec;
    try {
      return codec == null ? utf8.encode(xmlFileText(_write(model))) : codec.render(model as Object);
      // ignore: avoid_catching_errors
    } on StateError {
      return null;
    }
  }

  /// Opens the sealed fields of [model] with the private key of the tree,
  /// when it holds one: in a model of the engine, those of an entry of a
  /// list the first time a caller reaches it, so that a read decodes no
  /// page it does not need.
  ///
  /// Throws an [OdbReadError] naming the file when a value does not open,
  /// from the read, or from the access to the entry of a list that holds
  /// it, unless the ring of the tree holds several keys
  /// ([OdbCrypto.holdsSeveral]): the value may then be sealed under another
  /// of them, by a rotation another clone made at once, and stays closed
  /// until a tree given that key seals it again under the current one.
  void _open(T model) {
    if (model == null || _sealed == null) return;
    final String? opening;
    try {
      opening = _crypto.openingKey;
    } on OdbSealError catch (error) {
      throw OdbReadError('$path: ${error.message}');
    }
    final key = opening;
    if (key == null) return;
    final isLenient = _crypto.holdsSeveral;
    final rotating = _crypto.rotatingKey;
    void open(Iterable<OdbSealedPlace> places) {
      for (final place in places) {
        if (place.field.isOpen) continue;
        final String clear;
        try {
          clear = _openWith(place, key, rotating);
        } on OdbSealError catch (error) {
          if (isLenient) continue;
          throw OdbReadError('$path: ${error.message} $lostKeyHint');
        }
        place.open(clear);
      }
    }

    final codec = _codec;
    if (codec == null) {
      open(sealedPlacesOf(model));
    } else {
      codec.openSealed(model as Object, open);
    }
  }

  /// The clear text of [place], opened with [key], or with [rotating], the
  /// key of a rotation under way, which sealed it already.
  ///
  /// Throws an [OdbSealError] when neither opens it.
  String _openWith(OdbSealedPlace place, String key, String? rotating) {
    final sealed = place.field.sealedText!;
    try {
      return openText(sealed, privateKey: key, binding: place.binding);
    } on OdbSealError {
      if (rotating == null) rethrow;
      return openText(sealed, privateKey: rotating, binding: place.binding);
    }
  }

  /// Seals with the tree's public key each value of [model] set since it was
  /// read.
  void _seal(T model) {
    final codec = _codec;
    if (codec != null) {
      if (_sealed == null || model == null) return;
      for (final seal in codec.changedSealsOf(model as Object)) {
        if (seal.field.isSealed) continue;
        final clear = seal.clear();
        if (clear == null) continue;
        seal.field.sealedAs(
          sealText(
            clear,
            publicKey: _crypto.publicKey!,
            binding: seal.binding,
          ),
        );
      }
      return;
    }
    for (final place in sealedPlacesOf(model)) {
      if (place.field.isSealed) continue;
      final clear = place.clear();
      if (clear == null) continue;
      place.field.sealedAs(
        sealText(clear, publicKey: _crypto.publicKey!, binding: place.binding),
      );
    }
  }
}

/// The text of a file whose root element is [root]: an XML declaration, then
/// the element indented by two spaces, then a new line.
///
/// Only elements that hold elements alone are indented: an element that
/// holds text keeps its text as it is, spaces and new lines included, since
/// indenting it would change the value a read gives back.
///
/// ```dart
/// xmlFileText(XmlElement.tag('note')); // '<?xml version="1.0" encoding="UTF-8"?>\n<note/>\n'
/// ```
String xmlFileText(XmlElement root) =>
    '<?xml version="1.0" encoding="UTF-8"?>\n'
    '${root.toXmlString(pretty: true, indent: '  ', preserveWhitespace: _holdsText, entityMapping: odbEntityMapping)}\n';

/// Whether [node] holds text, which [xmlFileText] does not indent.
bool _holdsText(XmlNode node) =>
    node is XmlElement && node.children.any((child) => child is XmlText || child is XmlCDATA);

/// What an [OdbReadError] of a sealed value that does not open adds: the
/// value may be sealed under a key the ring of the tree lost, which a
/// `git revert` or a `git reset` of the commit of a rotation takes out of
/// it, and the holder of that key brings it back.
@internal
const lostKeyHint =
    'If a git revert or reset took back the rotation of a key, give '
    'initialize the private key of that rotation: the tree adds its key back.';

/// The folder at [path], written with `/`, inside [folder].
///
/// ```dart
/// folderAt('my.library', 'shelves'); // 'my.library/shelves'
/// ```
String folderAt(String folder, String path) => p.joinAll([folder, ...p.posix.split(path)]);

/// The operations a save of one file adds, checked before the write of a
/// whole tree writes any of them.
final class FileChange<T> {
  /// The change of [_model] by [_ops].
  FileChange._(this._model, this._ops, {required bool isForeign}) : _isForeign = isForeign;

  /// The model saved, `null` for a removal.
  final T _model;

  /// The operations, in order.
  List<NodeOp> _ops;

  /// The operations, which this change then no longer holds, so that the
  /// store drops them once written, before it compacts.
  List<NodeOp> _takeOps() {
    final ops = _ops;
    _ops = const [];
    return ops;
  }

  /// Whether the changes of another writer arrived since the read of
  /// [_model].
  final bool _isForeign;
}

/// A save refused because the file changed since its model was read, or
/// exists while the model was built.
///
/// ```dart
/// try {
///   await library.bookstore.save(store);
/// } on OdbConflict {
///   await library.bookstore.update((store) => store.name.set('Downtown'));
/// }
/// ```
final class OdbConflict implements Exception {
  /// The refusal that [message] explains.
  OdbConflict(this.message);

  /// What changed, and what the caller does about it.
  final String message;

  @override
  String toString() => message;
}

/// A view of a file kept with the document and the length it was built
/// from, which a later read reuses while the document has not grown.
///
/// The length tells a document that only received operations since apart
/// from the same document object at the same point, so a view is rebuilt
/// exactly when the file changed.
final class _HeldView {
  /// The view [view] built from [doc] when it held [length] operations.
  const _HeldView(this.view, this.doc, this.length);

  /// The view built.
  final NodeView<Object> view;

  /// The document the view was built from.
  final NodeDoc doc;

  /// The length of [doc] when the view was built.
  final int length;

  /// Whether this view is still the one of [now], the document of the file
  /// now: the same document, of the same length.
  bool isOf(NodeDoc now) => identical(doc, now) && length == now.length;
}
