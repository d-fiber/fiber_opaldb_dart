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

  /// The sealed fields of the models of the file, which a read opens and
  /// a save seals.
  late final _seals = FileSeals<T>(path: path, crypto: _crypto, sealed: _sealed, codec: _codec);

  /// The sealed fields of a model, or `null` for a model that has none.
  final List<OdbSealedPlace> Function(T model)? _sealed;

  /// The engine of the root of the file, or `null` for a class written by
  /// hand.
  final OdbFileCodec<Object>? _codec;

  /// What runs before a save creates the file, or `null`.
  final void Function()? _beforeCreate;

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

  /// The live models this node handed out, which [_refreshLive] gives the
  /// changes of other writers.
  final _live = LiveModels();

  /// Whether the tree refreshes this file each time the journals move
  /// under it, which the first live model asks.
  var _isFollowed = false;

  /// The live value behind [stream].
  late final _liveValue = _root.liveOf<T>(stamp: () => stampNow, build: getSync);

  /// The node of the file at [path], relative to [folder] and written with
  /// `/`, read by `read`, written by `write`, and read as `empty` gives when
  /// the file is missing.
  ///
  /// With `codec`, the codec of the root of the file, each model is a node
  /// and each change a change of the nodes it touches: the tree gives one
  /// for a model the generator describes. Without it, a class written by hand, the file
  /// is one node holding its XML, read by `read` and written by `write`.
  ///
  /// `beforeCreate` runs before a save creates the file, and refuses it by
  /// throwing: a part of keys refuses there a key that another one spells
  /// otherwise.
  FileOdb({
    required this.folder,
    required this.path,
    required this._read,
    required this._write,
    required this._empty,
    OdbTreeRoot? root,
    this._sealed,
    this._codec,
    this._beforeCreate,
  }) : file = File(p.joinAll([folder, ...p.posix.split(path)])),
       _root = root ?? OdbTreeRoot(folder: folder) {
    _root.onDispose(_release);
  }

  /// The keys of the tree.
  OdbCrypto get _crypto => _root.crypto;

  /// The store of the tree.
  NodeStore get _store => _root.store;

  /// Lets go of the view read last and of the live models handed out,
  /// which the tree calls once it is disposed.
  void _release() {
    _view = null;
    _live.clear();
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
      isUnsealed: true,
      onEdited: () => _root.autosave.edited(model as Object, save: () => save(model)),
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
    return _copy(isUnsealed: true, onEdited: onEdited);
  }

  /// Makes [model], which the write of a whole tree is about to save, call
  /// [onEdited] at each next change, a model the caller built and set
  /// included.
  @internal
  void own({required T model, required void Function() onEdited}) {
    if (model != null) _onEditedOf[model as Object] = onEdited;
  }

  /// A model of the file as it is now, of its own, read without blocking.
  ///
  /// Throws as [getSync] does.
  Future<T> get() async => getSync();

  /// The model of the file as it is now, the value [stream] follows.
  T get value => _liveValue.value;

  /// The model: once as soon as a listener listens, then once more each
  /// time the file changes.
  Stream<T> get stream => _liveValue.stream;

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
    await WriteLock(_store.lockPath).hold(() => _put(model, isRefusing: true));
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
      final model = _copy(isUnsealed: true);
      await change(model);
      if (needsSeal(model)) await _crypto.ensurePublicKey();
      await _put(model, isRefusing: false);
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
    final model = _copy(isUnsealed: false);
    if (model == null) {
      if (target.existsSync()) target.deleteSync();
      return;
    }
    final codec = _codec;
    final written = codec == null ? xmlFileText(_write(model)) : utf8.decode(codec.render(model));
    final version = _root.storedVersion;
    final text = version == 0 ? written : written.replaceFirst('?>\n', '?>\n<?opaldb schema="$version"?>\n');
    target.parent.createSync(recursive: true);
    writeFileAtomically(file: target, text: text);
    await exportAssets(store: _store, docPath: docPath, folder: assets ?? p.join(target.parent.path, 'assets'));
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
    if (model == null) return !isExisting;
    final view = _viewOf[model as Object];
    if (view == null) return !isExisting && isEmpty(model);
    final codec = _codec;
    return codec != null && codec.isClean(model);
  }

  /// Whether a save of [model] seals a value, so that the tree needs its
  /// public key first, and the file changes.
  @internal
  bool needsSeal(T model) => _seals.needsSeal(model);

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
    if (!doc.isExisting) return FileStamp.missing;
    return FileStamp.ofNames([
      '$docPath:${identityHashCode(doc)}:${doc.length}',
    ]);
  }

  /// Whether the file exists.
  @internal
  bool get isExisting {
    _store.refresh();
    return _store.doc(docPath).isExisting;
  }

  /// The path of the lock every save of the tree holds, which the write of
  /// a whole tree takes once for all its files.
  @internal
  String get lockPath => _store.lockPath;

  /// Whether the tree merges the writers of this file, so that the write of
  /// a whole tree does not refuse a file another writer changed.
  @internal
  bool get isMerging => _root.isMerging;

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
  Future<void> putUnlocked(T model) => _put(model, isRefusing: false);

  /// The sealed fields of [model], which the key operations of the tree
  /// walk.
  @internal
  List<OdbSealedPlace> sealedPlacesOf(T model) => _seals.placesOf(model);

  /// A model of the file as it is now, its sealed fields opened when the
  /// tree holds its key, and not live: what a query reads the values of
  /// the file from, and drops.
  ///
  /// Throws as [getSync] does.
  @internal
  T readQueried() => _copy(isUnsealed: true);

  /// A model of the file whose sealed fields stay closed, which a reset of
  /// the tree reads without any key.
  @internal
  T getSealed() {
    _root.requireExists();
    return _copy(isUnsealed: false);
  }

  /// The view of the document of the file as it is now, built again only
  /// when the document changed, or `null` for a missing file.
  ///
  /// Throws an [OdbReadError] naming the file when its nodes do not read.
  NodeView<Object>? _viewNow() {
    _store.refresh();
    final doc = _store.doc(docPath);
    if (_codec case final codec?) {
      _store.know(path: docPath, reached: codec.reached);
    }
    if (!doc.isExisting) {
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
    _view = _HeldView(view: view, doc: doc, length: doc.length);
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
    final text = root == null ? null : doc.valueOf(root, field: '');
    if (text is! String) return _empty();
    try {
      return _read(XmlDocument.parse(xmlLineEnds(text)).rootElement);
    } on XmlException catch (error) {
      throw OdbReadError('$path: ${error.message}');
    }
  }

  /// A model of the file for a caller, of its own, a view on the
  /// document of the file ([NodeView.read]), or the empty model for a
  /// missing file; a sealed field stays sealed unless [isUnsealed], and each
  /// field of a model of a file of nodes calls [onEdited] at a change.
  T _copy({required bool isUnsealed, void Function()? onEdited}) {
    final codec = _codec;
    final stamp = stampNow;
    if (codec == null) {
      final model = _handModel();
      if (isUnsealed) _seals.unseal(model);
      if (model != null) _readAt[model] = stamp;
      return model;
    }
    final view = _viewNow();
    if (view == null) {
      final model = _empty();
      if (model != null) _readAt[model] = FileStamp.missing;
      return model;
    }
    final model = codec.read(view: view, onEdited: onEdited) as T;
    if (onEdited != null) {
      _onEditedOf[model as Object] = onEdited;
      _keepLive(model);
    }
    if (isUnsealed) _seals.unseal(model);
    _viewOf[model as Object] = view;
    _readAt[model] = stamp;
    return model;
  }

  /// Adds to the journal of this writer the changes of [model], `null` to
  /// remove the file.
  ///
  /// With [isRefusing], in a tree that does not merge, a model read before the
  /// file changed, or built while it exists, is refused. In a tree that
  /// merges, the changes of [model] since its read merge with those of
  /// other writers made meanwhile.
  ///
  /// Throws an [OdbConflict] for a refused save.
  Future<void> _put(T model, {required bool isRefusing}) async {
    final change = prepare(model, isRefusing: isRefusing);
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
  FileChange<T>? prepare(T model, {required bool isRefusing}) {
    final store = _store
      ..ensureEpoch()
      ..refresh();
    _root.requireWritable();
    final doc = store.doc(docPath);
    if (model != null && !doc.isExisting) _beforeCreate?.call();
    if (isRefusing && !isMerging) {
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
      if (!doc.isExisting) return null;
      ops = [NodeRootOp(store.clock.next(), root: null)];
    } else {
      _seals.seal(model);
      final view = _viewOf[model as Object];
      final current = _view;
      isForeign = view != null && (current == null || !identical(current.view, view) || current.length != doc.length);
      if (view == null || !doc.isExisting || codec == null) {
        final created = codec == null
            ? [
                NodeCreateOp(
                  store.clock.next(),
                  place: null,
                  values: {
                    '': _write(
                      model,
                    ).toXmlString(entityMapping: odbEntityMapping),
                  },
                ),
              ]
            : codec.flatten(model: model, clock: store.clock);
        ops = anchoredCreation(
          created.single as NodeCreateOp,
          last: doc.rootOp,
          clock: store.clock,
        );
      } else {
        ops = codec.diff(view: view, model: model, clock: store.clock);
      }
    }
    return FileChange._(model: model, ops: ops, isForeign: isForeign);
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
    _store.append(docPath, ops: change._takeOps());
    final after = _viewNow();
    if (model != null && after != null && codec != null) {
      if (change._isForeign) {
        _refresh(model: model as Object, view: after);
      } else {
        codec.rebase(model: model as Object, view: after, onEdited: _onEditedOf[model]);
        _viewOf[model] = after;
        _readAt[model] = stampNow;
      }
    }
    _refreshLive();
    _liveValue.compare();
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
    for (final model in _live.alive) {
      final view = _viewOf[model];
      if (view == null || identical(view, now) || !codec.isClean(model)) continue;
      _refresh(model: model, view: now);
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
    for (final model in _live.alive) {
      if (_viewOf[model] == null) continue;
      _refresh(model: model, view: now);
    }
  }

  /// Makes [model], which holds no change unsaved, a model read from
  /// [view] in place, its sealed fields opened again and its stamp the one of the
  /// file now.
  void _refresh({required Object model, required NodeView<Object> view}) {
    _codec!.refresh(model: model, view: view, onEdited: _onEditedOf[model]);
    _seals.unseal(model as T);
    _viewOf[model] = view;
    _readAt[model] = stampNow;
  }

  /// Keeps [model], a live model handed out, for [_refreshLive]; the first
  /// one also asks the tree to refresh this file each time the journals
  /// bring a change of it.
  void _keepLive(Object model) {
    if (!_isFollowed) {
      _isFollowed = true;
      _root
        ..onReceived(docPath, refresh: _refreshLive)
        ..onRolledBack(_rereadLive);
    }
    _live.add(model);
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
    return sameBytes(first: written, second: missing);
  }

  /// The XML [model] writes, or `null` for a model that misses a required
  /// value and does not render.
  Uint8List? _rendered(T model) {
    final codec = _codec;
    try {
      return codec == null ? utf8.encode(xmlFileText(_write(model))) : codec.render(model as Object);
    } on Object catch (error) {
      // A model that misses a required value refuses to render with a StateError.
      if (error is! StateError) rethrow;
      return null;
    }
  }
}

/// A view of a file kept with the document and the length it was built
/// from, which a later read reuses while the document has not grown.
///
/// The length tells a document that only received operations since apart
/// from the same document object at the same point, so a view is rebuilt
/// exactly when the file changed.
final class _HeldView {
  /// The view built.
  final NodeView<Object> view;

  /// The document the view was built from.
  final NodeDoc doc;

  /// The length of [doc] when the view was built.
  final int length;

  /// The view [view] built from [doc] when it held [length] operations.
  const _HeldView({required this.view, required this.doc, required this.length});

  /// Whether this view is still the one of [now], the document of the file
  /// now: the same document, of the same length.
  bool isOf(NodeDoc now) => identical(doc, now) && length == now.length;
}
