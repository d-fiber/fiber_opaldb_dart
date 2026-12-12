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
import 'dart:isolate';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;
import 'package:meta/meta.dart';
import 'package:path/path.dart' as p;

import '../identity/odb_clock.dart';
import '../identity/odb_known.dart';
import '../identity/odb_stamp.dart';
import '../media/asset_form.dart';
import '../nodes/doc/node_doc.dart';
import '../nodes/ops/node_anchor.dart';
import '../nodes/ops/node_bytes.dart';
import '../nodes/ops/node_op.dart';
import '../nodes/ops/node_value.dart';
import '../nodes/pages/node_page.dart';
import '../tree/asset_history.dart';
import '../tree/file_watch.dart';
import '../tree/write_lock.dart';
import '../xml/reading.dart';
import 'asset_store.dart';
import 'asset_sweep.dart';
import 'durable_temporary.dart';
import 'journal_folder.dart';
import 'journal_record.dart';
import 'recent_removal.dart';
import 'tree_file.dart';
import 'tree_file_place.dart';
import 'writer_epoch.dart';
import 'writer_knowledge.dart';

/// The journals of every writer of a tree, and the document of nodes of
/// each of its files that they make.
///
/// Each writer adds its operations to a file of its own,
/// `.nodes/<writer>.<generation>.log`, and never touches the others, so a
/// folder shared through git never holds a file two writers changed. A journal is binary: each record is its length, then
/// either an operation with the path of its file in the tree, a file and a
/// writer being named in full the first time and by their index after, or
/// one of the two lines of what a writer knows. [refresh] reads what each
/// journal gained since it last read it, and only that; a record cut short,
/// that a writer has not finished writing, waits for the next read.
///
/// A journal does not grow without end: once it holds twice what it held
/// after its last compaction, and at least [compactAt] bytes, [append]
/// compacts it. The writer then writes, as its next generation, the
/// operations that give every document as it sees it ([NodeDoc.compactedInPages]),
/// and removes its older generations; only the latest generation of each
/// writer is read, and a new one makes every journal read again.
///
/// A journal knows, for each writer, up to which stamp it holds every
/// operation of that writer or what replaced it ([known]), so that an
/// operation it knows is not applied again. The
/// removal of a node is forgotten at a compaction once every writer it
/// knows of ([writers]) compacted knowing the removal and the creation of
/// the node.
///
/// ```dart
/// final store = NodeStore('my.library', 'kQ3f9xYv2LmA0pZc7rT1sw');
/// store.append('bookstore.xml', ops);
/// store.doc('bookstore.xml').exists; // true
/// ```
final class NodeStore {
  /// The journals of the tree in [folder], this writer being [replica],
  /// whose clock reads the time from [now], the time of the machine by
  /// default; a test gives its own to see a write from the future wait.
  ///
  /// The files a stop left plain in `.assets` are packed in the
  /// background from here on, unless [packs] is `false`, which the store
  /// of a sweep, read in a background isolate, gives.
  ///
  /// With an [author], the store keeps the journals of that author in this
  /// clone safe from git ([WriterEpoch]): [replica] is then the epoch the
  /// author last wrote in this clone, or a new one, and changes whenever
  /// git took the journal of the epoch back. Without one, [replica] names
  /// the journal for good, which a test of the journals gives.
  NodeStore(
    this.folder,
    String replica, {
    int Function()? now,
    bool packs = true,
    this.author,
  }) : _replica = replica,
       _now = now ?? (() => DateTime.now().millisecondsSinceEpoch),
       clock = OdbClock(replica, now: now),
       assets = AssetStore(p.join(folder, '.assets'), replica: replica),
       journals = JournalFolder(folder, replica),
       _knowledge = WriterKnowledge(replica),
       section = '',
       _tree = null,
       _place = null {
    if (packs) assets.packer.scan();
    assets.trash = _trash;
  }

  /// The store of the section [section] of the tree file at [folder], whose
  /// state lives in [place], this writer being [replica].
  NodeStore._inFile(
    this.folder,
    String replica, {
    required this.section,
    required TreeFilePlace place,
    required this.author,
    int Function()? now,
  }) : _replica = replica,
       _now = now ?? (() => DateTime.now().millisecondsSinceEpoch),
       clock = OdbClock(replica, now: now),
       assets = AssetStore(place.assetsFolder, replica: replica),
       journals = JournalFolder(place.folder, replica),
       _knowledge = WriterKnowledge(replica),
       _tree = TreeFile(folder),
       _place = place {
    assets
      ..trash = _trash
      ..recover = _recoverAssets;
  }

  /// The store of the section [section] of the tree file at [file], written
  /// by [author] in this clone, whose epoch is the one this clone last
  /// wrote that section in for that author, or a new one ([WriterEpoch]).
  ///
  /// The lock, the epochs and the plain bytes of the assets live in the
  /// state of the clone ([TreeFilePlace]), never beside the file; [place]
  /// puts them elsewhere, which a reading of a file outside of any tree
  /// gives. Nothing is written before the first write.
  factory NodeStore.inFile(
    String file, {
    required String section,
    required String author,
    TreeFilePlace? place,
    int Function()? now,
  }) {
    final at = place ?? TreeFilePlace.of(file);
    final epoch = WriterEpoch.read(at.epochFile(section: section, author: author));
    return NodeStore._inFile(
      file,
      epoch?.id ?? WriterEpoch.newId(),
      section: section,
      place: at,
      author: author,
      now: now,
    );
  }

  /// The store of the tree in [folder] written by [author] in this clone,
  /// whose journal is the epoch this clone last wrote for that author, or a
  /// new one ([WriterEpoch]); nothing is written before the first write or
  /// [join].
  factory NodeStore.of(
    String folder, {
    required String author,
    int Function()? now,
  }) {
    final epoch = WriterEpoch.read(_epochFileOf(folder, author));
    return NodeStore(
      folder,
      epoch?.id ?? WriterEpoch.newId(),
      now: now,
      author: author,
    );
  }

  /// The section of the tree file this store reads and writes, `''` for
  /// the section without a name or a store of a folder.
  final String section;

  /// The tree file this store keeps its journal in, or `null` for a store
  /// of a folder.
  final TreeFile? _tree;

  /// Where the clone keeps its state of the tree file, or `null` for a
  /// store of a folder.
  final TreeFilePlace? _place;

  /// Whether this store keeps its journal in one tree file.
  bool get isFile => _tree != null;

  /// How many bytes the lines of [section] took at the last reading of the
  /// tree file, its own appends since included.
  int get sectionBytes => _sectionBytes;

  /// What was read of the tree file.
  final _file = _FileRead();

  /// How many bytes the lines of [section] took when the file was read, the
  /// size a compaction is weighed against.
  var _sectionBytes = 0;

  /// The texts of the public keys of [section] the tree file holds, each
  /// once.
  final _keyTexts = <String>[];

  /// The parts of each asset read from the tree file so far, by SHA-256,
  /// until it is whole.
  final _assetParts = <String, _AssetParts>{};

  /// The SHA-256 of each asset the tree file holds whole.
  final _fileAssets = <String>{};

  /// The SHA-256 of each asset saved since the last write, which the next
  /// write adds to the tree file before its records.
  final _pendingAssets = <String>[];

  /// The lines of the tree file left out at its last reading, and why:
  /// their checksum did not match, their shape was none of a tree file, or
  /// their records did not read. A reader never fails on one, and
  /// `OdbTreeFile.inspect` lists them.
  List<OdbDamagedLine> get damaged => List.unmodifiable(_damaged);
  final _damaged = <OdbDamagedLine>[];

  /// The folder whose changes tell that the journals moved: `.nodes` of a
  /// folder, or the folder that holds a tree file.
  String get watchedFolder => switch (_tree) {
    final tree? => tree.file.parent.path,
    null => journals.directory.path,
  };

  /// The author whose journals this store keeps safe from git, the id of
  /// the writer of a tree that merges, `default` for one that does not; or
  /// `null` for a store whose [replica] names its journal for good.
  final String? author;

  /// The epoch of [author] this store last checked, or `null` before.
  WriterEpoch? _epoch;

  /// The file of the epoch of [author] in the tree in [folder].
  static File _epochFileOf(String folder, String author) =>
      File(p.join(folder, '.opaldb', 'local', 'writers', '$author.json'));

  /// Whether [_writeGitFiles] ran for this store.
  bool _isGitReady = false;

  /// The files each writer put aside in its trash, by writer, as the latest
  /// [TrashRecord] of its journal gives them; the store of the assets reads
  /// it to keep a copy of a file it names that another writer put aside.
  final _trash = <String, Map<String, OdbStamp>>{};

  /// How long a writer may stay silent before it stops holding back the
  /// removals every other writer read, thirty days; tests shorten it.
  ///
  /// A writer that never comes back, or never writes enough to compact,
  /// would otherwise keep every removal of every file, since nothing says
  /// it read them. A writer silent longer is retired: a compaction forgets
  /// a removal it did not read, and absorbs its journal, so that what that
  /// journal still holds never comes back, however a reader orders the
  /// journals.
  @visibleForTesting
  static Duration retireAfter = const Duration(days: 30);

  /// The time of this machine, in milliseconds.
  final int Function() _now;

  /// The size, in bytes, under which a journal is never compacted, a
  /// megabyte; tests lower it to compact small journals.
  @visibleForTesting
  static int compactAt = 1 << 20;

  /// The number of entries from which a compaction writes a list in pages,
  /// and about how many each page holds; tests lower it to page small
  /// lists.
  @visibleForTesting
  static int pageSize = 1000;

  /// The folder of the tree.
  final String folder;

  /// The bytes of the files of the tree, in `.assets`.
  final AssetStore assets;

  /// The journals of the tree as files, in `.nodes`.
  final JournalFolder journals;

  /// How long a write waits, at most, before the journal is forced to the
  /// disk, one second; tests shorten it.
  ///
  /// A write is in the journal as soon as it returns, which a crash of the
  /// program does not undo: only a machine that stops in this window may
  /// lose it. Forcing every write instead would make each one wait for the
  /// disk, a few milliseconds on a laptop and more on a phone, while the
  /// writes of one second share one wait.
  @visibleForTesting
  static Duration syncAfter = const Duration(seconds: 1);

  /// The timer of the next [flush], set by the first write after the last
  /// one, `null` while nothing waits.
  Timer? _syncTimer;

  /// Forces to the disk every write of this writer's journal not forced yet,
  /// at once, which a program calls before it quits or goes to the
  /// background; writes reach the disk within [syncAfter] without it.
  ///
  /// ```dart
  /// store.append('bookstore.xml', ops);
  /// store.flush(); // survives a power cut from here
  /// ```
  ///
  /// It holds the program until the disk answers; a program with an
  /// interface calls [flushInBackground].
  void flush() {
    _syncTimer?.cancel();
    _syncTimer = null;
    if (_tree case final tree?) {
      tree.sync();
    } else {
      journals.sync();
    }
  }

  /// Forces to the disk what [flush] forces, from an isolate of its own
  /// ([JournalFolder.syncInBackground]), which the tree calls at its
  /// `flush` and each [syncAfter]: the program goes on while the disk
  /// works.
  ///
  /// ```dart
  /// await store.flushInBackground(); // survives a power cut from here
  /// ```
  Future<void> flushInBackground() {
    _syncTimer?.cancel();
    _syncTimer = null;
    return _tree?.syncInBackground() ?? journals.syncInBackground();
  }

  /// Lets go of everything the store read, its documents first, and of the
  /// timer of the next sync, which the tree calls once it is closed, after
  /// it flushed: a tree a program dropped holds no memory, and one the
  /// program still holds holds no document.
  void close() {
    _syncTimer?.cancel();
    _syncTimer = null;
    _forgetRead();
  }

  /// Sets the timer of the next sync, unless one is set already.
  void _syncSoon() => _syncTimer ??= Timer(syncAfter, () {
    _syncTimer = null;
    unawaited(_tree?.syncInBackground() ?? journals.syncInBackground());
  });

  /// The id of this writer, which names its journal and every stamp it
  /// gives.
  String get replica => _replica;
  String _replica;

  /// The clock of this writer, moved past every stamp read.
  final OdbClock clock;

  /// The operations and pages read whose latest stamp is too far ahead of
  /// the time of this machine ([OdbClock.isAhead]), each with the path of
  /// its file: kept in the journals, applied by [refresh] once the time
  /// catches up, and written again by [compact], so that none is lost.
  final _ahead = <FileRecord>[];

  /// The document of each file, by its path in the tree.
  final _docs = <String, NodeDoc>{};

  /// What was read of each journal, by its path.
  final _reads = <String, _JournalRead>{};

  /// The stamp of the journals when they were last read.
  FileStamp _seen = FileStamp.missing;

  /// What this store knows of the writers of the tree.
  final WriterKnowledge _knowledge;

  /// For each writer of a journal another compaction absorbed, what the
  /// absorbing writer knew then: a record of that journal within one of
  /// these is held by the absorbing writer, or replaced, and is skipped.
  ///
  /// A compaction absorbs again every writer a generation it read absorbed,
  /// even one back at work: the generation it compacted while retired may
  /// still hold what a removal forgot, and skipping what the compacting
  /// writer holds itself costs nothing.
  var _absorbed = <String, List<Map<String, OdbStamp>>>{};

  /// For each file, by its path, and each writer, its latest removal there
  /// a compaction forgot while a retired writer had not read it, which a
  /// side lacking it takes the whole state of that file again for.
  var _forgotten = <String, Map<String, OdbStamp>>{};

  /// For each file, the nodes whose removal a compaction forgot lately,
  /// each with its removal and the time of this machine it was forgotten
  /// at, in milliseconds: every generation lists them, and a reader takes
  /// no operation on them from any journal ([NodeDoc.forgotten]).
  ///
  /// A writer that read a generation of another before its next one, as a
  /// folder still syncing gives it, would otherwise write a node that one
  /// removed and forgot into its own compaction, and bring it back for
  /// good. A node stays listed [retireAfter] at least, so that a writer
  /// that comes into the tree meanwhile is known, then until every writer
  /// at work compacted knowing its removal; a retired one is absorbed.
  var _recent = <String, Map<NodeId, RecentRemoval>>{};

  /// The latest generation of each writer when the journals were last read,
  /// so that a new one makes them read again from the start.
  final _generations = <String, int>{};

  /// The nodes the model of each document reaches, by its path, for the
  /// files a tree opened, which a compaction keeps the writes of.
  final _reached = <String, Set<NodeId> Function(NodeDoc doc)>{};

  /// The generation of the journal of this writer, read from the disk on
  /// first use, and followed when another program of the same writer
  /// compacts ([_replaced]), so that a write never lands in a generation
  /// that readers no longer read.
  int? _generation;

  /// The size of the journal of this writer when it was last compacted, or
  /// written first in this run.
  int _compactedSize = 0;

  /// The folder of the journals.

  /// How many times this store forgot every document it read, which a
  /// compaction, a generation another writer replaced, or a journal git took
  /// back makes it do ([refresh]): what was derived from its documents, as
  /// the indexes of a query, is stale once it moved, and is built again.
  int get resets => _resets;
  var _resets = 0;

  /// How many [holding] calls run now, during which [refresh] reads
  /// nothing.
  var _holds = 0;

  /// Runs [read] while [refresh] reads nothing new, and returns what it
  /// returns: a reader that refreshed once then reads many documents, as a
  /// query does, sees them all at one point of the journals, and lists the
  /// journals once rather than once per document.
  ///
  /// ```dart
  /// store.refresh();
  /// final titles = store.holding(() => [for (final path in paths) titleOf(store.doc(path))]);
  /// ```
  T holding<T>(T Function() read) {
    _holds++;
    try {
      return read();
    } finally {
      _holds--;
    }
  }

  /// The journal this writer appends to, its latest generation.
  File get own => journals.journalOf(_generation ??= journals.latestGeneration());

  /// The path of the lock file of the journal of this writer, the same for
  /// every generation and, with an [author], for every epoch.
  ///
  /// A tree file has one lock, in the state of the clone, which every
  /// section and every author takes: its lines are appended one writer at a
  /// time.
  String get lockPath => switch (author) {
    _ when _place != null => _place.lockPath,
    final author? => WriteLock.fileOf(folder, name: 'writer.$author'),
    null => journals.lockPath,
  };

  /// The stamp of every journal, which moves when any of them grows.
  FileStamp get stamp => switch (_tree) {
    final tree? => FileStamp.of([tree.file]),
    null => FileStamp.of(journals.latest()),
  };

  /// For each writer, the stamp up to which this store holds every
  /// operation of that writer, or one that replaced its effect; a writer
  /// left out has none known.
  Map<String, OdbStamp> get known => Map.unmodifiable(_knowledge.known);

  /// For each writer this store knows of, what it knew when it last
  /// compacted its journal, empty for one that never did.
  Map<String, Map<String, OdbStamp>> get writers => {
    for (final MapEntry(:key, :value) in _knowledge.writers.entries) key: Map.unmodifiable(value),
  };

  /// The document of the file at [path] in the tree, empty until an
  /// operation reaches it.
  NodeDoc doc(String path) => _docs[path] ??= NodeDoc()
    ..forgotten = {...?_recent[path]?.keys}
    ..assets = assets.folder;

  /// The paths of the files that exist, created and not removed since.
  Iterable<String> get paths => [
    for (final MapEntry(:key, :value) in _docs.entries)
      if (value.exists) key,
  ];

  /// The paths of the files an operation reached, those removed since
  /// included, which a repair compares from one point of git to another.
  Iterable<String> get documentPaths => [..._docs.keys];

  /// Tells a compaction which nodes the model of the document at [path]
  /// reaches, by [reached], so that it drops the writes to the others.
  void know(String path, Set<NodeId> Function(NodeDoc doc) reached) => _reached[path] = reached;

  /// Adds [known], what another side told it held once this store received
  /// what that side sent, to what this store knows.
  void learn(Map<String, OdbStamp> known) {
    _observeOwn(known);
    for (final MapEntry(key: writer, value: stamp) in known.entries) {
      _knowledge.know(writer, stamp);
    }
  }

  /// Moves the clock past what [known] says of this writer, so that no
  /// stamp it gives next falls within what is known of it already.
  ///
  /// A compaction keeps what this writer knew of itself, but drops a write
  /// another writer's removal made void: once restarted, the clock reads no
  /// operation of that stamp. A clock set back meanwhile, or the same writer
  /// on a machine whose clock is behind, would then stamp a new write within
  /// what every side counts as known, and each would skip it as held.
  void _observeOwn(Map<String, OdbStamp> known) {
    if (known[replica] case final own?) clock.observe(own);
  }

  /// Creates the journal of this writer when it has none, so that every
  /// writer of the folder knows of it, and holds back the removals it may
  /// not have read, even before it writes.
  ///
  /// A journal that does not read leaves the journal of this writer for
  /// its first write, and the error for the first read of the file it
  /// breaks.
  ///
  /// A tree file is never written by a join: opening a file changes
  /// nothing git would see but its `.gitattributes`.
  void join() {
    _ensureEpoch();
    if (isFile) return;
    if (own.existsSync()) return;
    _knowledge.meet(replica);
    try {
      _note(WritersRecord(_knowledge.writers));
    } on OdbReadError {
      return;
    }
  }

  /// Reads the records each journal gained since the last read, and
  /// applies their operations; a record still being written waits for the
  /// next read. A file a request waits for that a sync service copied in
  /// meanwhile completes its request first ([AssetStore.noticeArrivals]).
  ///
  /// Throws an [OdbReadError] naming a journal that holds a record which is
  /// no operation, again at each call until the journal changes.
  void refresh() {
    if (_holds > 0) return;
    assets.noticeArrivals();
    _applyCaughtUp();
    if (isFile) {
      _refreshFile();
      return;
    }
    final logs = journals.latest();
    final now = FileStamp.of(logs);
    if (now == _seen) return;
    if (_isRewound(logs)) {
      _restart();
      _replaced(logs);
    } else if (_replaced(logs)) {
      _forgetRead();
    }
    if (_reads.isEmpty) {
      final heads = JournalHeads.of(logs);
      _absorbed = heads.absorbed;
      _forgotten = heads.forgotten;
      _recent = heads.recent;
    }
    _reads.removeWhere((path, _) => !logs.any((log) => log.path == path));
    for (final log in [
      for (final log in logs)
        if (!_absorbed.containsKey(JournalName.of(log)?.writer)) log,
      for (final log in logs)
        if (_absorbed.containsKey(JournalName.of(log)?.writer)) log,
    ]) {
      _readJournal(log);
    }
    _seen = now;
  }

  /// Adds [ops], made by this writer on the file at [path], to its journal,
  /// written to the disk before it returns, and applies them; compacts the
  /// journal once it grew enough.
  ///
  /// The compaction a journal grown enough asks for comes last, once the
  /// operations are dropped: the save of a list of a million books holds
  /// some eight hundred megabytes of them, which would otherwise stay
  /// alive through the compaction beside what it builds.
  ///
  /// Throws an [ArgumentError] for a [path] some system cannot hold
  /// ([JournalRecord.isTreePath]), before anything is written.
  void append(String path, List<NodeOp> ops) {
    if (!JournalRecord.isTreePath(path)) {
      throw ArgumentError.value(path, 'path', 'is no portable path of a tree');
    }
    for (final op in ops) {
      for (final sha256 in _assetsOf(op)) {
        assets.protect(sha256, op.latest);
      }
    }
    if (ops.isEmpty) return;
    if (_gathered case final gathered?) {
      gathered.add(_Gathered(path, ops));
      _applyOwn(path, ops);
      return;
    }
    _keep(path, ops);
    _compactIfDue();
  }

  /// The appends [together] gathers, or `null` outside of it.
  List<_Gathered>? _gathered;

  /// Runs [writes], whose appends, on any files, are written as one batch
  /// once it returns: a reader of the journal sees all of them or, after a
  /// crash in between, none. Each append applies at once, so that what
  /// [writes] reads next sees it; nothing is written when [writes] throws,
  /// and this store then reads its journals again, forgetting them.
  ///
  /// ```dart
  /// store.together(() {
  ///   store.append('bookstore.xml', storeOps);
  ///   store.append('.opaldb/versions/2', versionOps);
  /// });
  /// ```
  void together(void Function() writes) {
    if (!begin()) {
      writes();
      return;
    }
    try {
      writes();
    } on Object {
      abandon();
      rethrow;
    }
    commit();
  }

  /// Whether [begin] runs now: the appends are gathered until [commit] or
  /// [abandon].
  bool get isGathering => _gathered != null;

  /// Starts gathering the appends of every file, which [commit] writes as
  /// one batch, the way [together] does for a body that awaits: a
  /// transaction of a tree runs its body between the two.
  ///
  /// The store reads the journals once, then nothing more until [commit] or
  /// [abandon]: what other writers or git bring meanwhile waits on the disk,
  /// so that every read of the batch sees one state of the journals and the
  /// appends of the batch, and no reading again from the start drops the
  /// appends applied but not written yet. The epoch is checked once, here,
  /// and again at [commit].
  ///
  /// Returns `false`, and changes nothing, while a batch is gathered
  /// already: the caller then joins it.
  bool begin() {
    if (_gathered != null) return false;
    _ensureEpoch();
    refresh();
    _gathered = [];
    _holds++;
    return true;
  }

  /// Writes the appends gathered since [begin] to the end of the journal of
  /// this writer as one batch ([BatchRecord]), then reads what the journals
  /// gained meanwhile.
  ///
  /// The batch is one append to one journal: a crash in the middle of it
  /// leaves a batch cut short, which no reader applies and the next write
  /// cuts off, and a commit of git in the middle of it a batch a puller
  /// reads only once the rest arrives. The journals are read before the
  /// batch is written, so that it lands after what this writer read; when
  /// that read started over from the disk, a rewind of git or a compaction
  /// of another program, the appends gathered are applied again on the
  /// documents read anew.
  ///
  /// Throws when the journal does not take the batch, after forgetting what
  /// the store read, as [abandon] does, so that nothing of the batch stays
  /// applied.
  void commit() {
    final gathered = _gathered;
    if (gathered == null) return;
    _gathered = null;
    _holds--;
    if (gathered.isEmpty) return;
    try {
      _ensureEpoch();
      final resets = _resets;
      refresh();
      if (_resets != resets) {
        for (final _Gathered(:path, :ops) in gathered) {
          _applyOwn(path, ops);
        }
      }
      if (isFile) {
        _appendRecords([
          for (final _Gathered(:path, :ops) in gathered)
            for (final op in ops) OpRecord(path, op),
        ]);
      } else {
        final journal = own;
        final read = _reads[journal.path] ??= _JournalRead(isOrdered: true);
        final out = NodeWriter();
        for (final _Gathered(:path, :ops) in gathered) {
          for (final op in ops) {
            OpRecord(path, op).writeTo(out, read.tables);
          }
        }
        final from = _append(journal, _batched(out.written), read);
        if (_compactedSize == 0) _compactedSize = from;
      }
    } on Object {
      _forgetRead();
      rethrow;
    }
    gathered.clear();
    _compactIfDue();
  }

  /// Drops the appends gathered since [begin] without writing them, and
  /// forgets what the store read when one was applied, so that the next
  /// [refresh] reads the documents again from the journals as they are.
  void abandon() {
    final gathered = _gathered;
    if (gathered == null) return;
    _gathered = null;
    _holds--;
    if (gathered.isNotEmpty) _forgetRead();
  }

  /// Applies [ops], made by this writer on the file at [path], without
  /// writing them.
  void _applyOwn(String path, List<NodeOp> ops) {
    final document = doc(path);
    for (final op in ops) {
      document.apply(op);
      if (op.stamp.replica == replica || op.stamp.isAnchor) {
        _knowledge.know(replica, op.latest);
      }
    }
  }

  /// Forgets every journal read, so that the next [refresh] reads them all
  /// again: what [together] applied without writing goes.
  void _forgetRead() {
    _resets++;
    _docs.clear();
    _reads.clear();
    _trash.clear();
    _knowledge.known.clear();
    _ahead.clear();
    _seen = FileStamp.missing;
    _file.reset();
    _sectionBytes = 0;
    _keyTexts.clear();
    _assetParts.clear();
    _fileAssets.clear();
    _damaged.clear();
  }

  /// Keeps [record] in [_ahead] when its latest stamp is too far ahead of
  /// the time of this machine, and says whether it did.
  bool _waits(FileRecord record) {
    if (!clock.isAhead(record.latest)) return false;
    if (!_ahead.contains(record)) _ahead.add(record);
    return true;
  }

  /// Applies each operation and page of [_ahead] the time of this machine
  /// caught up with.
  void _applyCaughtUp() {
    if (_ahead.isEmpty) return;
    for (final record in [..._ahead]) {
      if (clock.isAhead(record.latest)) continue;
      _ahead.remove(record);
      clock.observe(record.latest);
      switch (record) {
        case OpRecord(:final path, :final op):
          doc(path).apply(op);
        case PageRecord(:final path, :final page):
          doc(path).addPage(page);
      }
    }
  }

  /// Writes the next generation of the journal of this writer, the
  /// operations that give every document as this writer sees it and those
  /// that wait for the time of this machine to catch up, removes the older
  /// ones, and reads every journal again, so that the memory holds no
  /// write a later one replaced either.
  ///
  /// The next generation is written whole before the older ones go, so a
  /// writer stopped in between leaves two generations, which read as one.
  void compact() {
    if (isFile) return _compactFile();
    _ensureEpoch();
    refresh();
    final out = NodeWriter();
    final tables = JournalTables();
    final retired = {
      for (final writer in _knowledge.writers.keys)
        if (_isRetired(writer)) writer,
      for (final writer in _absorbed.keys)
        if (writer != replica) writer,
    };
    for (final MapEntry(key: path, value: document) in _docs.entries) {
      document.readPagesWhere(_forgetsIn);
      final reach = _reached[path];
      final NodeCompaction(:ops, :pages) = document.compactedInPages(
        pageSize: pageSize,
        reach: reach == null
            ? null
            : () {
                if (!document.exists) return null;
                try {
                  return reach(document);
                } on OdbReadError {
                  return null;
                }
              },
        forget: (removal) => _isForgotten(path, removal),
      );
      for (final op in ops) {
        OpRecord(path, op).writeTo(out, tables);
      }
      for (final page in pages) {
        PageRecord(path, page).writeTo(out, tables);
      }
    }
    for (final record in _ahead) {
      record.writeTo(out, tables);
    }
    WritersRecord(_knowledge.writers).writeTo(out, tables);
    if (_trash[replica] case final trashed? when trashed.isNotEmpty) {
      TrashRecord(trashed).writeTo(out, tables);
    }
    KnownRecord(_knowledge.known).writeTo(out, tables);
    final older = [...journals.ownGenerations()];
    final next = (_generation ??= journals.latestGeneration()) + 1;
    final head = NodeWriter();
    _pruneRecent();
    final record = HeadRecord(
      retired: retired,
      known: _knowledge.known,
      forgotten: _forgotten,
      recent: _recent,
    );
    if (!record.isEmpty) record.writeTo(head, JournalTables());
    final records = out.toBytes();
    BatchRecord(
      records.length,
      crc32(records),
      isWhole: true,
    ).writeTo(head, JournalTables());
    final bytes =
        (BytesBuilder(copy: false)
              ..add(head.toBytes())
              ..add(records))
            .takeBytes();
    journals.replace(journals.journalOf(next), bytes);
    _generation = next;
    _compactedSize = bytes.length;
    _noteEpoch(length: bytes.length, end: bytes);
    journals.removeAll([
      for (final generation in older) journals.journalOf(generation),
    ]);
    _knowledge.writers[replica] = {..._knowledge.known};
    _forgetRead();
    refresh();
  }

  /// Sweeps the files of `.assets` in the background, once a day at most
  /// ([AssetStore.sweepEvery]): a background isolate reads every journal
  /// for the files the documents still name ([sweepFacts]), and the store
  /// of the assets removes those unnamed long enough ([AssetStore.sweep]).
  ///
  /// A tree opened again sweeps when the day is over, and so does each
  /// compaction; a sweep that fails, a journal that does not read for
  /// instance, removes nothing.
  void sweepAssets() {
    if (isFile || !assets.isSweepDue) return;
    assets.noteSweep();
    final folder = this.folder;
    final replica = this.replica;
    unawaited(
      Isolate.run(
        () => NodeStore(folder, replica, packs: false).sweepFacts(),
      ).then(_sweepLocked, onError: (Object _) {}),
    );
  }

  /// Sweeps `.assets` with [facts] under the lock of the journal of this
  /// writer, which a save holds too, since another program of the same
  /// writer may be writing that journal when the trash is noted in it.
  ///
  /// It is a method of its own rather than a closure of [sweepAssets]:
  /// a closure there that names `this` would put the store in the context
  /// the closure sent to the background isolate shares, which no isolate
  /// can receive, and the sweep would never run.
  Future<void> _sweepLocked(AssetSweepFacts facts) => WriteLock(lockPath).hold(() => _sweepWith(facts));

  /// Sweeps `.assets` at once with what the journals say now, as a sweep
  /// in the background does, which a test runs to see each step.
  @visibleForTesting
  void sweepNow([AssetSweepFacts? facts]) => _sweepWith(facts ?? sweepFacts());

  /// Sweeps `.assets` with [facts], and writes the trash of this writer
  /// into its journal when the sweep put a file aside or took one back,
  /// each file put aside stamped now.
  void _sweepWith(AssetSweepFacts facts) {
    final own = {...?_trash[replica]};
    if (!assets.sweep(facts, trash: own, stamp: clock.next)) return;
    _trash[replica] = own;
    _note(TrashRecord(own));
  }

  /// What a sweep of `.assets` needs to know, read from every journal
  /// with every page decoded: the files the documents name, those the
  /// operations still waiting for the clock name too, what each writer
  /// knows and knew, and the writers retired.
  AssetSweepFacts sweepFacts() {
    refresh();
    return AssetSweepFacts(
      replica: replica,
      referenced: {
        for (final document in _docs.values) ...document.referencedAssets(),
        for (final record in _ahead)
          if (record case OpRecord(:final op)) ..._assetsOf(op),
      },
      known: {..._knowledge.known},
      writers: {
        for (final MapEntry(:key, :value) in _knowledge.writers.entries) key: {...value},
      },
      retired: {
        for (final writer in _knowledge.writers.keys)
          if (_isRetired(writer)) writer,
      },
      trash: {
        for (final MapEntry(:key, :value) in _trash.entries) key: {...value},
      },
    );
  }

  /// The SHA-256 of each file [op] names.
  static Iterable<String> _assetsOf(NodeOp op) sync* {
    switch (op) {
      case NodeCreateOp(:final values, :final inner):
        for (final value in values.values) {
          if (value is NodeAsset) yield value.text.split(' ').first;
        }
        for (final inside in inner) {
          yield* _assetsOf(inside);
        }
      case NodeSetOp(:final value):
        if (value is NodeAsset) yield value.text.split(' ').first;
      case NodePlaceOp() || NodeRemoveOp() || NodeRootOp():
    }
  }

  /// Removes every file whose path is under the folder [folder] of the
  /// tree, `members/ray` for instance, by a removal of each in the journal
  /// of this writer.
  void removeUnder(String folder) {
    refresh();
    final prefix = '$folder/';
    for (final path in [...paths]) {
      if (!path.startsWith(prefix)) continue;
      append(path, [NodeRootOp(clock.next(), null)]);
    }
  }

  /// Writes [ops] on the file at [path] to the end of the journal of this
  /// writer, on the disk before it returns, and applies them; the caller
  /// compacts the journal next when it grew enough ([_compactIfDue]).
  void _keep(String path, List<NodeOp> ops) {
    final from = _write(path, ops);
    if (isFile) {
      _applyOwn(path, ops);
      return;
    }
    final document = doc(path);
    for (final op in ops) {
      document.apply(op);
      if (op.stamp.replica == replica) _knowledge.know(replica, op.latest);
    }
    if (_compactedSize == 0) _compactedSize = from;
  }

  /// Writes the tree file again, [section] as the operations and pages
  /// that give every document as this writer sees it, every other line as
  /// it was, each once, and reads it again; the caller holds [lockPath].
  ///
  /// A compaction runs on one clone while others append, and git merges the
  /// two with `merge=union`, so that a merge may keep older lines next to
  /// the compacted ones. It therefore never forgets a removal and never
  /// drops a document no longer reached: an older line a merge brings back
  /// then changes nothing. A file git changed while the compaction read it
  /// stays as it is, compacted on a later save.
  void _compactFile() {
    final tree = _tree!;
    _ensureEpoch();
    refresh();
    final seen = _seen;
    final bytes = tree.file.readAsBytesSync();
    if (FileStamp.of([tree.file]) != seen) return;
    final kept = <String>[];
    final keptTexts = <String>{};
    for (final line in TreeFile.scan(bytes, first: 1).lines) {
      if (line.isComment) continue;
      if (line.damage case final damage? when damage != OdbLineDamage.unknown) continue;
      if (line.kind == TreeLineKind.records && line.section == section) continue;
      if (keptTexts.add(line.text)) kept.add(line.text);
    }
    final lines = _linesOf(stateRecords());
    if (FileStamp.of([tree.file]) != seen) return;
    _noteEpoch(length: 0, end: Uint8List(0));
    tree.replace([...kept, ...lines]);
    _restartFile();
    refresh();
    _compactedSize = _sectionBytes;
  }

  /// The operations and pages that give every document read as it is now,
  /// each value with its stamp and every removal kept, then the operations
  /// still waiting for the clock: what the compaction of a tree file
  /// writes, and what a copy of a folder into a tree file writes.
  ///
  /// None of it is forgotten, so that older lines a merge keeps beside
  /// them change nothing.
  List<FileRecord> stateRecords() {
    final records = <FileRecord>[];
    for (final MapEntry(key: path, value: document) in _docs.entries) {
      final NodeCompaction(:ops, :pages) = document.compactedInPages(pageSize: pageSize);
      records
        ..addAll([for (final op in ops) OpRecord(path, op)])
        ..addAll([for (final page in pages) PageRecord(path, page)]);
    }
    return records..addAll(_ahead);
  }

  /// The lines of [section] that hold [records], each of at most
  /// [_lineRecords] bytes of records unless one record alone is larger.
  List<String> _linesOf(List<FileRecord> records) => recordLines(records, section: section, origin: replica);

  /// The lines of the section [section] of a tree file that hold
  /// [records], written by the epoch [origin], each of at most
  /// [_lineRecords] bytes of records unless one record alone is larger,
  /// and each read alone.
  static List<String> recordLines(List<FileRecord> records, {required String section, required String origin}) {
    final lines = <String>[];
    var out = NodeWriter();
    var tables = JournalTables();
    void end() {
      if (out.length == 0) return;
      lines.add(TreeFile.lineOf(['j1', TreeFile.wordOf(section), origin, TreeFile.encode(out.written)]));
      out = NodeWriter();
      tables = JournalTables();
    }

    for (final record in records) {
      record.writeTo(out, tables);
      if (out.length >= _lineRecords) end();
    }
    end();
    return lines;
  }

  /// The bytes of records a line of a compacted tree file holds at most,
  /// so that a merge or a diff of the file deals in lines of a sane size.
  static const _lineRecords = 64 * 1024;

  /// Compacts the journal of this writer when it holds at least [compactAt]
  /// bytes and twice what its last compaction wrote.
  void _compactIfDue() {
    if (isFile) {
      if (_sectionBytes >= compactAt && _sectionBytes >= 2 * _compactedSize) _compactFile();
      return;
    }
    final size = own.lengthSync();
    if (size >= compactAt && size >= 2 * _compactedSize) compact();
  }

  /// Writes [ops] on the file at [path] to the end of the journal of this
  /// writer, on the disk before it returns, without applying them, and
  /// returns the length the journal had before.
  int _write(String path, List<NodeOp> ops) {
    _ensureEpoch();
    refresh();
    if (isFile) return _appendRecords([for (final op in ops) OpRecord(path, op)]);
    final journal = own;
    final read = _reads[journal.path] ??= _JournalRead(isOrdered: true);
    final out = NodeWriter();
    for (final op in ops) {
      OpRecord(path, op).writeTo(out, read.tables);
    }
    return _append(journal, _batched(out.written), read);
  }

  /// Writes [record], which is no operation, to the end of the journal of
  /// this writer.
  void _note(JournalRecord record) {
    _ensureEpoch();
    refresh();
    if (isFile) return;
    final journal = own;
    final read = _reads[journal.path] ??= _JournalRead(isOrdered: true);
    final out = NodeWriter();
    record.writeTo(out, read.tables);
    _append(journal, _batched(out.written), read);
  }

  /// [records], the records of one append, after the head of their batch
  /// ([BatchRecord]), as two parts the journal writes one after the other
  /// rather than one copy of both.
  static List<Uint8List> _batched(Uint8List records) {
    final head = NodeWriter();
    BatchRecord(records.length, crc32(records)).writeTo(head, JournalTables());
    return [head.written, records];
  }

  /// Adds [parts] to the end of [journal], and notes them as read in
  /// [read] when nothing was left unread before them; returns where they
  /// start.
  ///
  /// The bytes of the journal a read left unread are the tail a crash
  /// left, a batch cut short or zeros ([BatchRecord]): every save holds the
  /// lock of the tree, so no other program is writing them. They are cut
  /// off first, since a batch appended after them would never be read.
  int _append(File journal, List<Uint8List> parts, _JournalRead read) {
    if (author == null && journal.existsSync() && journal.lengthSync() > read.at) {
      journals.truncate(journal, read.at);
    }
    final from = journals.append(journal, parts);
    _syncSoon();
    final length = parts.fold(0, (total, part) => total + part.length);
    final builder = BytesBuilder(copy: false);
    parts.forEach(builder.add);
    final end = builder.takeBytes();
    if (read.at == from) {
      read
        ..at = from + length
        ..ended(end);
    }
    _noteEpoch(length: from + length, end: end);
    return from;
  }

  /// Makes sure the journal this writer appends to is the one its epoch
  /// last wrote, as that write left it, and starts a new epoch otherwise
  /// ([WriterEpoch]); does nothing without an [author].
  ///
  /// Another program of the same author in this clone may have started a
  /// new epoch meanwhile: this store then writes there too. The clock
  /// goes on past the latest stamp any epoch of the author gave here, so
  /// that a new epoch never gives a stamp an older one gave.
  ///
  /// Does nothing while a batch is gathered ([begin]), whose [commit]
  /// checks the epoch once its appends are all made.
  @internal
  void ensureEpoch() {
    if (_gathered == null) _ensureEpoch();
  }

  /// Makes sure the journal this writer appends to is the one its epoch
  /// last wrote ([ensureEpoch]).
  ///
  /// It first checks that the lock held is still the one every other
  /// holder takes ([WriteLock.keepHeld]): every write and every compaction
  /// comes through here, and reads the journals again right after, so that
  /// a lock file `git clean -fdx` removed while it was held is locked again,
  /// or the write refused, before anything is written.
  void _ensureEpoch() {
    WriteLock.keepHeld();
    final author = this.author;
    if (author == null) return;
    _writeGitFiles();
    final place = _place;
    final fingerprint = place?.fingerprint() ?? WriterEpoch.fingerprintOf(folder);
    final file = place?.epochFile(section: section, author: author) ?? _epochFileOf(folder, author);
    final held = WriterEpoch.read(file);
    if (held != null) clock.observe(held.clock);
    final epoch = held != null && held.fingerprint == fingerprint && (place != null || held.isOn(journals))
        ? held
        : (WriterEpoch.fresh(fingerprint, clock: clock.latest)..write(file));
    if (epoch.id != replica) _switchTo(epoch.id);
    _epoch = epoch;
  }

  /// Notes in the epoch of this writer that its journal now stands
  /// [length] bytes long, ending with [end]; does nothing without an
  /// [author].
  void _noteEpoch({required int length, required Uint8List end}) {
    final author = this.author;
    final epoch = _epoch;
    if (author == null || epoch == null) return;
    if (_place case final place?) {
      _epoch = epoch.after(generation: 0, length: 0, end: Uint8List(0), clock: clock.latest)
        ..write(place.epochFile(section: section, author: author));
      return;
    }
    _epoch = epoch.after(
      generation: _generation ?? journals.latestGeneration(),
      length: length,
      end: end,
      clock: clock.latest,
    )..write(_epochFileOf(folder, author));
  }

  /// Makes [id] the epoch this store writes and stamps with: its journal
  /// is read by the next [refresh] like any other.
  void _switchTo(String id) {
    _replica = id;
    clock.replica = id;
    journals.replica = id;
    _knowledge.replica = id;
    _generation = null;
    _compactedSize = 0;
  }

  /// Writes the `.gitignore` and the `.gitattributes` of `.nodes` and of
  /// `.assets`, unless the folder holds them already: git then leaves out
  /// the files a write keeps only for a moment and the previews each clone
  /// makes again, and never merges, diffs or converts the ends of the lines
  /// of a journal, which only grows, or of a file of `.assets`, which never
  /// changes. The files of the developer, such as a `.gitignore` above the
  /// tree, stay as they are.
  ///
  /// They come with the first write of the tree, those of `.assets` too,
  /// so that a clone that pulls the tree before it writes never makes them
  /// on its own: git refuses to pull a file over one it does not track,
  /// even of the same bytes.
  ///
  /// A tree file gets the line of the `.gitattributes` of its folder that
  /// lets git merge it instead ([TreeFilePlace.ensureGitAttributes]).
  void _writeGitFiles() {
    if (_isGitReady) return;
    _isGitReady = true;
    if (_place case final place?) {
      place.ensureGitAttributes();
      return;
    }
    for (final MapEntry(key: path, value: text) in gitFiles.entries) {
      writeFileOnce(File(p.join(folder, path)), text);
    }
  }

  /// The files git reads in `.nodes` and `.assets`, by their path in the
  /// tree, all of them committed, the same in every clone.
  static const gitFiles = {
    '.nodes/.gitignore': '.*\n!/.gitignore\n!/.gitattributes\n',
    '.nodes/.gitattributes': '* binary\n',
    '.assets/.gitignore': '.*\n!/.gitignore\n!/.gitattributes\n*.preview\n*.writing\n',
    '.assets/.gitattributes': '* binary\n',
  };

  /// Reads the lines the tree file gained since the last read, and applies
  /// those of [section]; reads it again from the start when it is no longer
  /// what was read, shorter or with other bytes where the read ended, as
  /// git leaves it after a checkout, a reset, a revert or a compaction of
  /// another program.
  ///
  /// A line that does not read is left out and noted in [damaged], never
  /// thrown: the rest of the file reads as if it were not there.
  void _refreshFile() {
    final tree = _tree!;
    final now = FileStamp.of([tree.file]);
    if (now == _seen) return;
    final length = tree.length;
    if (length < 0) {
      if (_file.at > 0) _restartFile();
      _seen = now;
      return;
    }
    if (_file.at > 0 && (length < _file.at || !_file.isOn(tree))) _restartFile();
    if (length > _file.at) {
      final bytes = tree.range(_file.at, length);
      final scan = TreeFile.scan(bytes, first: _file.line);
      for (final line in scan.lines) {
        _applyLine(line);
      }
      if (scan.length > 0) {
        _file
          ..at += scan.length
          ..line += scan.lines.length
          ..ended(Uint8List.sublistView(bytes, 0, scan.length));
      }
    }
    _seen = now;
  }

  /// Forgets everything read of the tree file, so that it is read again
  /// from its start.
  void _restartFile() {
    _forgetRead();
    _knowledge.clear();
  }

  /// Applies [line] of the tree file: the records and the keys of
  /// [section], each line on its own.
  void _applyLine(TreeFileLine line) {
    if (line.isComment) return;
    if (line.damage case final damage?) {
      _damaged.add(OdbDamagedLine(line: line.number, damage: damage));
      return;
    }
    if (line.kind == TreeLineKind.asset) return _applyAssetPart(line);
    if (line.section != section) return;
    switch (line.kind) {
      case TreeLineKind.records:
        _sectionBytes += line.text.length + 1;
        final records = _recordsOf(line);
        if (records == null) {
          _damaged.add(OdbDamagedLine(line: line.number, damage: OdbLineDamage.unreadable));
          return;
        }
        final read = _JournalRead(isOrdered: false);
        for (final record in records) {
          _applyRecord(record, read, null);
        }
      case TreeLineKind.key:
        _sectionBytes += line.text.length + 1;
        try {
          final text = utf8.decode(TreeFile.decode(line.words[2]));
          if (!_keyTexts.contains(text)) _keyTexts.add(text);
        } on FormatException {
          _damaged.add(OdbDamagedLine(line: line.number, damage: OdbLineDamage.unreadable));
        }
      case TreeLineKind.asset || null:
        return;
    }
  }

  /// Notes the part of an asset [line] holds; the last part of an asset
  /// puts its bytes in the folder of [assets], unless it holds them.
  ///
  /// The assets are shared by every section, so that each store of the file
  /// reads them all.
  void _applyAssetPart(TreeFileLine line) {
    final sha256 = line.words[1];
    if (_fileAssets.contains(sha256)) return;
    final part = AssetPart.parse(line.words[2])!;
    final parts = _assetParts[sha256];
    final held = parts == null || parts.count != part.parts
        ? _assetParts[sha256] = _AssetParts(part.parts, isHeld: assets.holds(sha256))
        : parts;
    held.add(part.part, held.isHeld ? null : line.words[3]);
    if (!held.isWhole) return;
    _assetParts.remove(sha256);
    if (!held.isHeld) {
      final bytes = held.bytes();
      if (crypto.sha256.convert(bytes).toString() != sha256) {
        _damaged.add(OdbDamagedLine(line: line.number, damage: OdbLineDamage.unreadable));
        return;
      }
      final target = p.join(assets.folder, sha256);
      Directory(assets.folder).createSync(recursive: true);
      DurableTemporary.beside(target)
        ..writeAsBytesSync(bytes, flush: true)
        ..renameSync(target);
      assets.noticeArrivals();
    }
    _fileAssets.add(sha256);
  }

  /// The SHA-256 of each asset the tree file holds whole, as it reads now.
  List<String> get fileAssets {
    refresh();
    return [..._fileAssets]..sort();
  }

  /// Notes the asset [sha256], which [assets] keeps, so that the next write
  /// adds it to the tree file, unless the file holds it already.
  ///
  /// Throws an [ArgumentError] for an asset over [TreeFile.assetLimit].
  void shareAsset(String sha256) {
    if (!isFile || _fileAssets.contains(sha256) || _pendingAssets.contains(sha256)) return;
    final stored = StoredAsset.find(assets.folder, sha256);
    if (stored == null) return;
    final size = stored.form == AssetForm.raw ? stored.file.lengthSync() : stored.plainDigest.size;
    if (size > TreeFile.assetLimit) {
      throw ArgumentError.value(
        sha256,
        'asset',
        'holds $size bytes, more than the ${TreeFile.assetLimit} a tree file keeps: keep it in a folder tree',
      );
    }
    _pendingAssets.add(sha256);
  }

  /// The lines of the asset [sha256], or none when [assets] lost it.
  List<String> _assetLinesOf(String sha256) {
    final bytes = _plainBytesOf(sha256);
    return bytes == null ? const [] : TreeFile.assetLinesOf(sha256, bytes);
  }

  /// The plain bytes of the asset [sha256] that [assets] holds, whatever
  /// its form, or `null` when it holds none.
  Uint8List? _plainBytesOf(String sha256) {
    final stored = StoredAsset.find(assets.folder, sha256);
    if (stored == null) return null;
    if (stored.form == AssetForm.raw) return stored.file.readAsBytesSync();
    final plain = DurableTemporary.beside(p.join(assets.folder, sha256));
    try {
      stored.unpackTo(plain);
      return plain.readAsBytesSync();
    } finally {
      if (plain.existsSync()) plain.deleteSync();
    }
  }

  /// Brings the assets [sha256s] back into the tree file from the history
  /// of git, and reads it again; gives those it brought back.
  Future<List<String>> _recoverAssets(List<String> sha256s) async {
    final back = await restoreTreeFileAssets(folder, sha256s, lockPath: lockPath);
    if (back.isNotEmpty) refresh();
    return back;
  }

  /// The operations and pages of the line of records [line], every one of
  /// them read before any applies, or `null` when one does not read.
  List<FileRecord>? _recordsOf(TreeFileLine line) {
    final source = '${p.basename(folder)} ${line.words[2]}';
    try {
      final input = NodeReader(TreeFile.decode(line.words[3]));
      final read = _JournalRead(isOrdered: false);
      final records = <FileRecord>[];
      while (!input.isDone) {
        final body = _frameOf(input);
        if (body == null) return null;
        final record = _recordOf(body, read, source);
        if (record is! FileRecord) return null;
        records.add(record);
      }
      return records;
    } on FormatException {
      return null;
    } on OdbReadError {
      return null;
    }
  }

  /// Adds [records] to the tree file as one line of [section], and returns
  /// where the line starts; the caller applies their operations.
  int _appendRecords(List<FileRecord> records) {
    final out = NodeWriter();
    final tables = JournalTables();
    for (final record in records) {
      record.writeTo(out, tables);
    }
    final shared = [
      for (final sha256 in _pendingAssets)
        if (!_fileAssets.contains(sha256)) sha256,
    ];
    final start = _appendLines([
      for (final sha256 in shared) ..._assetLinesOf(sha256),
      TreeFile.lineOf(['j1', TreeFile.wordOf(section), replica, TreeFile.encode(out.written)]),
    ]);
    _fileAssets.addAll(shared);
    _pendingAssets.clear();
    return start;
  }

  /// Adds [lines] to the end of the tree file, at once, and returns where
  /// they start.
  ///
  /// The epoch notes the clock first, so that a crash right after the
  /// write never lets a later run give a stamp the lines hold. The lines
  /// count as read when nothing was left unread before them.
  int _appendLines(List<String> lines) {
    final tree = _tree!;
    _noteEpoch(length: 0, end: Uint8List(0));
    final written = tree.append(lines);
    _syncSoon();
    final isCaughtUp = _file.at == written.start;
    if (isCaughtUp) {
      final from = written.end > 4096 ? written.end - 4096 : 0;
      _file
        ..at = written.end
        ..line += written.lines
        ..ended(tree.range(from, written.end));
      for (final line in lines) {
        _sectionBytes += line.length + 1;
      }
      _seen = FileStamp.of([tree.file]);
    }
    return written.start;
  }

  /// The texts of the public keys [section] holds, each once, as the tree
  /// file holds them now.
  List<String> get keyTexts {
    refresh();
    return [..._keyTexts];
  }

  /// Adds the public key [text] to [section], unless it holds it already;
  /// the caller holds [lockPath].
  void addKey(String text) {
    _ensureEpoch();
    refresh();
    if (_keyTexts.contains(text)) return;
    _appendLines([
      TreeFile.lineOf(['k1', TreeFile.wordOf(section), TreeFile.encode(Uint8List.fromList(utf8.encode(text)))]),
    ]);
    _keyTexts.add(text);
  }

  /// Removes every public key of [section] from the tree file, which a
  /// reset of the keys does; the caller holds [lockPath].
  void clearKeys() {
    _ensureEpoch();
    final tree = _tree!;
    final length = tree.length;
    if (length <= 0) return;
    final lines = TreeFile.scan(tree.range(0, length), first: 1).lines;
    tree.replace([
      for (final line in lines)
        if (!line.isComment && !(line.kind == TreeLineKind.key && line.section == section)) line.text,
    ]);
    _forgetRead();
  }

  /// Whether a journal read since the last [refresh] is no longer what was
  /// read of it: gone, shorter, or with other bytes where the read ended,
  /// as git leaves it after a checkout, a reset or a rebase.
  bool _isRewound(List<File> logs) {
    final latest = {for (final log in logs) log.path};
    final writers = {for (final log in logs) JournalName.of(log)?.writer};
    for (final MapEntry(key: path, value: read) in _reads.entries) {
      if (read.at == 0) continue;
      if (!latest.contains(path)) {
        if (writers.contains(JournalName.of(File(path))?.writer)) continue;
        return true;
      }
      try {
        final file = File(path);
        if (file.lengthSync() < read.at) return true;
        if (read.tailLength == 0) continue;
        final tail = JournalFolder.range(
          file,
          read.at - read.tailLength,
          read.at,
        );
        if (crc32(tail) != read.tail) return true;
      } on FileSystemException {
        return true;
      }
    }
    return false;
  }

  /// Forgets every journal read and everything learned from them, so that
  /// the next read starts over from what the disk holds now.
  void _restart() {
    _forgetRead();
    _knowledge.clear();
    _generations.clear();
    _generation = null;
    _compactedSize = 0;
  }

  /// Reads the records [log] gained since it was last read.
  void _readJournal(File log) {
    final named = JournalName.of(log);
    final read = _reads[log.path] ??= _JournalRead(
      isOrdered: named?.generation == 1,
    );
    final startedAt = read.at;
    final length = log.lengthSync();
    if (length < read.at) {
      _reads.remove(log.path);
      _readJournal(log);
      return;
    }
    if (length == read.at) return;
    final bytes = JournalFolder.range(log, read.at, length);
    final input = NodeReader(bytes);
    final writer = named?.writer;
    if (writer != null) _knowledge.meet(writer);
    final source = p.basename(log.path);
    while (!input.isDone) {
      final start = input.at;
      final body = _frameOf(input);
      final isBatch = body != null && (body.first == BatchRecord.tag || body.first == BatchRecord.wholeTag);
      if (read.isBatched && !isBatch || body == null) {
        if (read.isBatched ? !_batchAfter(bytes, start + 1) : _isTail(bytes, start)) {
          break;
        }
        throw _changed(source);
      }
      final record = _recordOf(body, read, source);
      if (record is! BatchRecord) {
        _applyRecord(record, read, writer);
        read.at += input.at - start;
        continue;
      }
      read.isBatched = true;
      final from = input.at;
      if (record.length < 0 || record.length > bytes.length - from) {
        if (!record.isWhole && !_batchAfter(bytes, start + 1)) break;
        throw _changed(source);
      }
      final end = from + record.length;
      if (crc32(bytes, from, end) != record.crc) {
        if (!record.isWhole && !_batchAfter(bytes, start + 1)) break;
        throw _changed(source);
      }
      final batch = NodeReader(Uint8List.sublistView(bytes, from, end));
      while (!batch.isDone) {
        final held = _frameOf(batch);
        if (held == null) {
          throw OdbReadError('$source holds a record that is no operation.');
        }
        _applyRecord(_recordOf(held, read, source), read, writer);
      }
      input.at = end;
      read.at += end - start;
    }
    if (read.at > startedAt) {
      read.ended(Uint8List.sublistView(bytes, 0, read.at - startedAt));
    }
  }

  /// The error of a journal [source] whose bytes changed on the disk: a
  /// batch or a record that does not read, followed by a batch that does.
  static OdbReadError _changed(String source) => OdbReadError(
    '$source changed on the disk: some of its records no longer match '
    'their checksum.',
  );

  /// Whether a batch whose CRC-32 matches starts somewhere in [bytes] after
  /// [from]: what tells bytes that changed in the middle of a journal from
  /// the tail a crash left, after which nothing reads.
  ///
  /// Each offset is tried, a crash leaving no frame to follow; most fail at
  /// their first byte, which must open a frame of a batch head.
  static bool _batchAfter(Uint8List bytes, int from) {
    for (var at = from; at < bytes.length; at++) {
      final input = NodeReader(bytes, at);
      final body = _frameOf(input);
      if (body == null || body.first != BatchRecord.tag && body.first != BatchRecord.wholeTag) {
        continue;
      }
      try {
        final head = NodeReader(body, 1);
        final length = head.uint();
        final crc = head.u32();
        if (length < 0 || length > bytes.length - input.at) continue;
        if (crc32(bytes, input.at, input.at + length) == crc) return true;
      } on FormatException {
        continue;
      }
    }
    return false;
  }

  /// The body of the record [input] holds next, its frame taken off, or
  /// `null` when its frame is cut short or no frame.
  static Uint8List? _frameOf(NodeReader input) {
    final start = input.at;
    try {
      final size = input.uint();
      if (size <= 0 || size > input.bytes.length - input.at) {
        input.at = start;
        return null;
      }
      return input.take(size);
    } on FormatException {
      input.at = start;
      return null;
    }
  }

  /// Whether the bytes of [bytes] from [start] are the tail a crash left in
  /// a journal written before batches: a frame cut short, or zeros from
  /// there to the end.
  static bool _isTail(Uint8List bytes, int start) {
    final input = NodeReader(bytes, start);
    try {
      final size = input.uint();
      if (size < 0 || size > bytes.length - input.at) return true;
    } on FormatException {
      return true;
    }
    for (var at = start; at < bytes.length; at++) {
      if (bytes[at] != 0) return false;
    }
    return true;
  }

  /// The record [body] holds, whose writers and paths [read] names, read
  /// from the journal [source].
  ///
  /// Throws an [OdbReadError] naming [source] for a body that is no
  /// record, a creation nested deeper than the stack of the reading holds
  /// included.
  ///
  /// The reading of a creation goes down the stack a call a level, and a
  /// journal forged by another program can nest creations a million deep
  /// in a few megabytes: the [StackOverflowError] it raises is refused as
  /// any other record that is no operation, before anything of it reaches
  /// a document. The reading takes more stack a level than the passes
  /// that follow it, so a creation that reads, some five thousand levels
  /// at most on the stack of an isolate, goes through them too. The
  /// native engine walks creations on the heap and reads any depth.
  static JournalRecord _recordOf(
    Uint8List body,
    _JournalRead read,
    String source,
  ) {
    try {
      return JournalRecord.read(NodeReader(body), read.tables, source: source);
    } on FormatException {
      throw OdbReadError('$source holds a record that is no operation.');
      // ignore: avoid_catching_errors
    } on StackOverflowError {
      throw OdbReadError('$source holds a record that is no operation.');
    }
  }

  /// Applies [record], read from a journal of [writer] whose reading is
  /// [read].
  void _applyRecord(JournalRecord record, _JournalRead read, String? writer) {
    switch (record) {
      case OpRecord(:final path, :final op):
        _knowledge
          ..meet(op.stamp.replica)
          ..see(op.stamp.replica, op.stamp);
        if (writer != null) _knowledge.see(writer, op.latest);
        if (_isAbsorbed(writer, [op.stamp, ..._innerStamps(op)])) {
          return;
        }
        if (_waits(record)) return;
        clock.observe(op.latest);
        // The lines of a tree file come in any order once git merged or
        // picked them, so what this writer wrote last says nothing of an
        // older line read later: each applies, which changes nothing twice.
        if (!isFile && _isKnown(op) && !_holdsUnknown(op)) return;
        doc(path).apply(op);
        if ((op.stamp.replica == writer || op.stamp.isAnchor) && writer != null && read.isOrdered) {
          _knowledge.know(writer, op.latest);
        }
      case PageRecord(:final path, :final page):
        for (final stamp in page.latests) {
          _knowledge
            ..meet(stamp.replica)
            ..see(stamp.replica, stamp);
        }
        if (writer != null) _knowledge.see(writer, page.latest);
        if (_isAbsorbed(writer, page.latests)) return;
        if (_waits(record)) return;
        clock.observe(page.latest);
        doc(path).addPage(page);
      case BatchRecord():
        break;
      case KnownRecord(:final known):
        _observeOwn(known);
        learn(known);
        if (writer != null) {
          _knowledge.join({writer: known});
          for (final stamp in known.values) {
            _knowledge.see(writer, stamp);
          }
        }
        read.isOrdered = true;
      case HeadRecord():
        break;
      case WritersRecord(:final writers):
        _knowledge.join(writers);
      case TrashRecord(:final trashed):
        if (writer == null) return;
        _trash[writer] = {...trashed};
        if (read.isOrdered && trashed.isNotEmpty) {
          _knowledge.know(
            writer,
            trashed.values.reduce((a, b) => a.isAfter(b) ? a : b),
          );
        }
    }
  }

  /// Whether [op] is known already, applied or replaced.
  bool _isKnown(NodeOp op) => _knowledge.known.covers(op.stamp);

  /// Whether a creation [op] holds a creation this store does not know.
  bool _holdsUnknown(NodeOp op) =>
      op is NodeCreateOp &&
      op.inner.any(
        (inner) => !_isKnown(inner) || _holdsUnknown(inner),
      );

  /// Whether [page], not decoded, may hold a removal [_isForgotten]
  /// drops: it holds removals, and every writer known knows every
  /// operation it holds, so that a compaction decodes it first and
  /// forgets them; a page left undecoded keeps its removals.
  bool _forgetsIn(NodePage page) =>
      page.removals > 0 &&
      page.isKnownBy(_knowledge.known) &&
      _knowledge.writers.entries.every(
        (writer) => writer.key == replica || page.isKnownBy(writer.value) || _isRetired(writer.key),
      );

  /// Whether every writer known is past [removal]: compacted knowing it and
  /// the creation of its node, so that no journal holds the creation any
  /// more, and each ignores it if an older copy brings it back.
  bool _isForgotten(String path, NodeRemoveOp removal) {
    final created = removal.node;
    bool knows(Map<String, OdbStamp> known) => known.covers(removal.stamp) && known.covers(created);

    if (!knows(_knowledge.known)) return false;
    var heldBack = false;
    for (final MapEntry(key: writer, value: known) in _knowledge.writers.entries) {
      if (writer == replica || knows(known)) continue;
      if (!_isRetired(writer)) return false;
      heldBack = true;
    }
    if (heldBack) _forget(path, {removal.stamp.replica: removal.stamp});
    (_recent[path] ??= {}).putIfAbsent(
      removal.node,
      () => RecentRemoval(removal: removal.stamp, at: _now()),
    );
    return true;
  }

  /// Whether [writer], another one, has been silent longer than
  /// [retireAfter], or never showed itself at work, so that it no longer
  /// holds back a removal.
  bool _isRetired(String writer) => _knowledge.isRetired(
    writer,
    silentBefore: _now() - retireAfter.inMilliseconds,
  );

  /// Keeps in [_forgotten], for the file at [path], the latest of each
  /// writer's removals in [removals].
  void _forget(String path, Map<String, OdbStamp> removals) {
    final held = _forgotten[path] ??= {};
    for (final MapEntry(key: writer, value: stamp) in removals.entries) {
      held.raise(stamp, writer: writer);
    }
  }

  /// Leaves out of [_recent] each node listed at least [retireAfter] whose
  /// removal every writer at work but this one compacted knowing.
  void _pruneRecent() {
    final since = _now() - retireAfter.inMilliseconds;
    for (final removals in _recent.values) {
      removals.removeWhere(
        (_, held) =>
            held.at <= since &&
            _knowledge.writers.entries.every(
              (writer) => writer.key == replica || _isRetired(writer.key) || writer.value.covers(held.removal),
            ),
      );
    }
    _recent.removeWhere((_, removals) => removals.isEmpty);
  }

  /// Whether a record of the journal of [writer] whose stamps are [stamps]
  /// lies within what a compaction that absorbed that journal knew.
  bool _isAbsorbed(String? writer, Iterable<OdbStamp> stamps) {
    final contexts = _absorbed[writer];
    if (writer == null || contexts == null) return false;
    return contexts.any(
      (context) => stamps.every(context.covers),
    );
  }

  /// The stamps of the creations [op] holds, at every depth.
  static Iterable<OdbStamp> _innerStamps(NodeOp op) sync* {
    if (op is! NodeCreateOp) return;
    for (final inner in op.inner) {
      yield inner.stamp;
      yield* _innerStamps(inner);
    }
  }

  /// Whether a writer of [logs] has a new latest generation since the last
  /// read, which may leave out what an older one brought back, so that the
  /// journals are read again from the start; keeps the new ones.
  ///
  /// A new generation of this writer itself, which another program of the
  /// same writer compacted, becomes the one [own] names: appending to the
  /// older one would write where no reader reads.
  bool _replaced(List<File> logs) {
    var replaced = false;
    for (final log in logs) {
      final named = JournalName.of(log);
      if (named == null) continue;
      final JournalName(:writer, :generation) = named;
      final was = _generations[writer];
      if (was != null && was != generation) replaced = true;
      _generations[writer] = generation;
      final own = _generation;
      if (writer == replica && own != null && own != generation) {
        _generation = generation;
        _compactedSize = 0;
      }
    }
    return replaced;
  }
}

/// What was read of one journal: how far, and the writers and paths it
/// named so far.
final class _JournalRead {
  /// The reading of a journal from its start; [isOrdered] for one whose
  /// operations of its writer come in the order it made them from there.
  _JournalRead({required this.isOrdered});

  /// The bytes read, up to the end of the last whole record.
  int at = 0;

  /// The writers and the paths the journal named so far.
  final tables = JournalTables();

  /// Whether the operations of its writer read from here come in the
  /// order it made them: past the end of its compacted part.
  /// Whether a batch was read in the journal ([BatchRecord]), after which
  /// every record comes in one: a record outside a batch is then the tail
  /// a crash left, or bytes changed on the disk.
  bool isBatched = false;

  bool isOrdered;

  /// How many bytes before [at] [tail] covers, 4 KiB at most.
  int tailLength = 0;

  /// The CRC-32 of the [tailLength] bytes before [at], which tells a
  /// journal git replaced from the one read.
  int tail = 0;

  /// Notes that [end] are the bytes just before [at].
  void ended(Uint8List end) {
    final from = end.length > 4096 ? end.length - 4096 : 0;
    tailLength = end.length - from;
    tail = crc32(end, from);
  }
}

/// What a store read of its tree file: how far, which line comes next, and
/// the last bytes read, which tell a file git replaced from the one read.
final class _FileRead {
  /// The bytes read, up to the end of the last line that ended.
  int at = 0;

  /// The number of the next line, from 1.
  int line = 1;

  /// How many bytes before [at] [tail] covers, 4 KiB at most.
  int tailLength = 0;

  /// The CRC-32 of the [tailLength] bytes before [at].
  int tail = 0;

  /// Notes that [end] are the bytes just before [at].
  void ended(Uint8List end) {
    final from = end.length > 4096 ? end.length - 4096 : 0;
    tailLength = end.length - from;
    tail = crc32(end, from);
  }

  /// Whether [tree] still holds, before [at], the bytes read there.
  bool isOn(TreeFile tree) {
    if (tailLength == 0) return true;
    try {
      return crc32(tree.range(at - tailLength, at)) == tail;
    } on FileSystemException {
      return false;
    }
  }

  /// Forgets what was read, so that the file is read from its start.
  void reset() {
    at = 0;
    line = 1;
    tailLength = 0;
    tail = 0;
  }
}

/// The operations of one append [NodeStore.together] gathers.
final class _Gathered {
  /// The operations [ops] on the file at [path].
  const _Gathered(this.path, this.ops);

  /// The path of the file.
  final String path;

  /// The operations.
  final List<NodeOp> ops;
}

/// The parts of one asset of a tree file read so far.
final class _AssetParts {
  _AssetParts(this.count, {required this.isHeld});

  /// How many parts the asset has.
  final int count;

  /// Whether the folder of assets holds the asset already, so that its
  /// parts are counted and not kept.
  final bool isHeld;

  /// The base64url text of each part read, by its number, `null` for an
  /// asset held already.
  final _texts = <int, String?>{};

  /// Notes the part [part], whose text is [text].
  void add(int part, String? text) => _texts[part] = text;

  /// Whether every part was read.
  bool get isWhole => _texts.length == count;

  /// The bytes of the asset, its parts in order.
  Uint8List bytes() {
    final builder = BytesBuilder(copy: false);
    for (var part = 1; part <= count; part++) {
      builder.add(TreeFile.decode(_texts[part]!));
    }
    return builder.takeBytes();
  }
}
