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

import 'package:meta/meta.dart';
import 'package:path/path.dart' as p;

import '../../disk/git_folder.dart';
import '../../disk/live_files.dart';
import '../../disk/write_lock.dart';
import '../../engine/odb_engine.dart';
import '../../identity/odb_clock.dart';
import '../../identity/odb_known.dart';
import '../../identity/odb_stamp.dart';
import '../../nodes/doc/node_doc.dart';
import '../../nodes/ops/node_anchor.dart';
import '../../nodes/ops/node_bytes.dart';
import '../../nodes/ops/node_op.dart';
import '../../nodes/ops/node_value.dart';
import '../../xml/reading.dart';
import '../assets/asset_history.dart';
import '../assets/asset_store.dart';
import '../assets/asset_sweep.dart';
import '../assets/tree_file_assets.dart';
import '../folder/journal_folder.dart';
import '../folder/journal_heads.dart';
import '../folder/journal_name.dart';
import '../records/journal_frames.dart';
import '../records/journal_record.dart';
import '../records/journal_tables.dart';
import '../tree_file/odb_damaged_line.dart';
import '../tree_file/tree_file.dart';
import '../tree_file/tree_file_place.dart';
import '../tree_file/tree_file_read.dart';
import '../writers/writer_epoch.dart';
import '../writers/writer_knowledge.dart';
import 'journal_read.dart';
import 'removal_retention.dart';

part 'folder_journals.dart';
part 'record_application.dart';
part 'store_epoch.dart';
part 'store_medium.dart';
part 'tree_file_journal.dart';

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
/// final store = NodeStore('my.library', replica: 'kQ3f9xYv2LmA0pZc7rT1sw');
/// store.append('bookstore.xml', ops: ops);
/// store.doc('bookstore.xml').isExisting; // true
/// ```
final class NodeStore {
  /// The section of the tree file this store reads and writes, `''` for
  /// the section without a name or a store of a folder.
  final String section;

  /// Where this store keeps its journals: a folder of journals, or a
  /// section of a tree file.
  final _StoreMedium _medium;

  /// The author whose journals this store keeps safe from git, the id of
  /// the writer of a tree that merges, `default` for one that does not; or
  /// `null` for a store whose [replica] names its journal for good.
  final String? author;

  /// The epoch of [author] this store last checked, or `null` before.
  WriterEpoch? _epoch;

  /// The files each writer put aside in its trash, by writer, as the latest
  /// [TrashRecord] of its journal gives them; the store of the assets reads
  /// it to keep a copy of a file it names that another writer put aside.
  final _trash = <String, Map<String, OdbStamp>>{};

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

  /// The stamp of the journals when they were last read.
  FileStamp _seen = FileStamp.missing;

  /// When, in milliseconds, [refresh] first left a journal that went back unread because git
  /// held its index then, or `null` while it reads what it finds.
  int? _rewindHeldSince;

  /// What this store knows of the writers of the tree.
  final WriterKnowledge _knowledge;

  /// What this store keeps of the removals it forgot, and when it may
  /// forget one.
  late final _retention = RemovalRetention(knowledge: _knowledge, now: _now);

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
  var _resets = 0;

  /// How many [holding] calls run now, during which [refresh] reads
  /// nothing.
  var _holds = 0;

  /// The appends [together] gathers, or `null` outside of it.
  List<_Gathered>? _gathered;

  /// The bytes of records a line of a compacted tree file holds at most,
  /// so that a merge or a diff of the file deals in lines of a sane size.
  static const _lineRecords = 64 * 1024;

  /// The files git reads in `.nodes` and `.assets`, by their path in the
  /// tree, all of them committed, the same in every clone.
  static const gitFiles = {
    '.nodes/.gitignore': '.*\n!/.gitignore\n!/.gitattributes\n',
    '.nodes/.gitattributes': '* binary\n',
    '.assets/.gitignore': '.*\n!/.gitignore\n!/.gitattributes\n*.preview\n*.writing\n',
    '.assets/.gitattributes': '* binary\n',
  };

  /// The text of each file of [gitFiles] by the file of this tree, which
  /// every write of a folder checks.
  late final Map<File, String> _gitFileTexts = {
    for (final MapEntry(key: path, value: text) in gitFiles.entries) File(p.join(folder, path)): text,
  };

  /// The journals of the tree in [folder], this writer being [replica],
  /// whose clock reads the time from [now], the time of the machine by
  /// default; a test gives its own to see a write from the future wait.
  ///
  /// The files a stop left plain in `.assets` are packed in the
  /// background from here on, unless [isPacking] is `false`, which the store
  /// of a sweep, read in a background isolate, gives.
  ///
  /// With an [author], the store keeps the journals of that author in this
  /// clone safe from git ([WriterEpoch]): [replica] is then the epoch the
  /// author last wrote in this clone, or a new one, and changes whenever
  /// git took the journal of the epoch back. Without one, [replica] names
  /// the journal for good, which a test of the journals gives.
  NodeStore({required this.folder, required String replica, int Function()? now, bool isPacking = true, this.author})
    : _replica = replica,
      _now = now ?? (() => DateTime.now().millisecondsSinceEpoch),
      clock = OdbClock(replica: replica, now: now),
      assets = AssetStore(folder: p.join(folder, '.assets'), replica: replica),
      journals = JournalFolder(treeFolder: folder, replica: replica),
      _knowledge = WriterKnowledge(replica),
      section = '',
      _medium = _FolderMedium() {
    if (isPacking) assets.packer.scan();
    assets.trash = _trash;
  }

  /// The store of the section [section] of the tree file at [folder], whose
  /// state lives in [place], this writer being [replica].
  NodeStore._inFile({
    required this.folder,
    required String replica,
    required this.section,
    required TreeFilePlace place,
    required this.author,
    int Function()? now,
  }) : _replica = replica,
       _now = now ?? (() => DateTime.now().millisecondsSinceEpoch),
       clock = OdbClock(replica: replica, now: now),
       assets = AssetStore(folder: place.assetsFolder, replica: replica),
       journals = JournalFolder(treeFolder: place.folder, replica: replica),
       _knowledge = WriterKnowledge(replica),
       _medium = _TreeFileMedium(tree: TreeFile(folder), place: place) {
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
  factory NodeStore.inFile({
    required String file,
    required String section,
    required String author,
    TreeFilePlace? place,
    int Function()? now,
  }) {
    final at = place ?? TreeFilePlace.of(file);
    final epoch = WriterEpoch.read(at.epochFile(section: section, author: author));
    return NodeStore._inFile(
      folder: file,
      replica: epoch?.id ?? WriterEpoch.newId(),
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
  factory NodeStore.of({required String folder, required String author, int Function()? now}) {
    final epoch = WriterEpoch.read(_epochFileOf(folder: folder, author: author));
    return NodeStore(
      folder: folder,
      replica: epoch?.id ?? WriterEpoch.newId(),
      now: now,
      author: author,
    );
  }

  /// Whether this store keeps its journal in one tree file.
  bool get isFile => _medium is _TreeFileMedium;

  /// The canonical path of the tree file this store keeps its journal in,
  /// or `null` for a store of a folder.
  String? get treeFile => switch (_medium) {
    _TreeFileMedium(:final place) => place.file,
    _FolderMedium() => null,
  };

  /// How many bytes the lines of [section] took at the last reading of the
  /// tree file, its own appends since included.
  int get sectionBytes => switch (_medium) {
    _TreeFileMedium(:final sectionBytes) => sectionBytes,
    _FolderMedium() => 0,
  };

  /// The lines of the tree file left out at its last reading, and why:
  /// their checksum did not match, their shape was none of a tree file, or
  /// their records did not read. A reader never fails on one, and
  /// `OdbTreeFile.inspect` lists them.
  List<OdbDamagedLine> get damaged => List.unmodifiable(switch (_medium) {
    _TreeFileMedium(:final damaged) => damaged,
    _FolderMedium() => const <OdbDamagedLine>[],
  });

  /// The folder whose changes tell that the journals moved: `.nodes` of a
  /// folder, or the folder that holds a tree file.
  String get followedFolder => switch (_medium) {
    _TreeFileMedium(:final tree) => tree.file.parent.path,
    _FolderMedium() => journals.directory.path,
  };

  /// The file of the epoch of [author] in the tree in [folder].
  static File _epochFileOf({required String folder, required String author}) =>
      File(p.join(folder, '.opaldb', 'local', 'writers', '$author.json'));

  /// How long a writer may stay silent before it stops holding back the
  /// removals every other writer read, thirty days; tests shorten it
  /// ([RemovalRetention.retireAfter]).
  @visibleForTesting
  static Duration get retireAfter => RemovalRetention.retireAfter;

  @visibleForTesting
  static set retireAfter(Duration value) => RemovalRetention.retireAfter = value;

  /// Forces to the disk every write of this writer's journal not forced yet,
  /// at once, which a program calls before it quits or goes to the
  /// background; writes reach the disk within [syncAfter] without it.
  ///
  /// ```dart
  /// store.append('bookstore.xml', ops: ops);
  /// store.flush(); // survives a power cut from here
  /// ```
  ///
  /// It holds the program until the disk answers; a program with an
  /// interface calls [flushInBackground].
  void flush() {
    _syncTimer?.cancel();
    _syncTimer = null;
    switch (_medium) {
      case _TreeFileMedium(:final tree):
        tree.sync();
      case _FolderMedium():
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
    return _syncInBackground();
  }

  /// Lets go of everything the store read, its documents first, and of the
  /// timer of the next sync, which the tree calls once it is disposed, after
  /// it flushed: a tree a program dropped holds no memory, and one the
  /// program still holds holds no document.
  void dispose() {
    _syncTimer?.cancel();
    _syncTimer = null;
    _forgetRead();
  }

  /// Sets the timer of the next sync, unless one is set already.
  void _syncSoon() => _syncTimer ??= Timer(syncAfter, () {
    _syncTimer = null;
    unawaited(_syncInBackground());
  });

  /// Forces the journals to the disk from an isolate of their own.
  Future<void> _syncInBackground() => switch (_medium) {
    _TreeFileMedium(:final tree) => tree.syncInBackground(),
    _FolderMedium() => journals.syncInBackground(),
  };

  /// The id of this writer, which names its journal and every stamp it
  /// gives.
  String get replica => _replica;

  /// Whether the last [refresh] left a journal that went back unread,
  /// waiting for git to finish writing it: what a tree with live models
  /// reads again a moment later, as no change of a journal may follow.
  bool get isRewindHeld => _rewindHeldSince != null;

  /// How many times this store forgot every document it read, which a
  /// compaction, a generation another writer replaced, or a journal git took
  /// back makes it do ([refresh]): what was derived from its documents, as
  /// the indexes of a query, is stale once it moved, and is built again.
  int get resets => _resets;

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
  String get lockPath => switch (_medium) {
    _TreeFileMedium(:final place) => place.lockPath,
    _FolderMedium() => switch (author) {
      final author? => WriteLock.fileOf(folder, name: 'writer.$author'),
      null => journals.lockPath,
    },
  };

  /// The stamp of every journal, which moves when any of them grows.
  FileStamp get stamp => switch (_medium) {
    _TreeFileMedium(:final tree) => FileStamp.of([tree.file]),
    _FolderMedium() => FileStamp.of(journals.latest()),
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
    ..forgotten = {...?_retention.recent[path]?.keys}
    ..assets = assets.folder;

  /// The paths of the files that exist, created and not removed since.
  Iterable<String> get paths => [
    for (final MapEntry(:key, :value) in _docs.entries)
      if (value.isExisting) key,
  ];

  /// The paths of the files an operation reached, those removed since
  /// included, which a repair compares from one point of git to another.
  Iterable<String> get documentPaths => [..._docs.keys];

  /// Tells a compaction which nodes the model of the document at [path]
  /// reaches, by [reached], so that it drops the writes to the others.
  void know({required String path, required Set<NodeId> Function(NodeDoc doc) reached}) => _reached[path] = reached;

  /// Adds [known], what another side told it held once this store received
  /// what that side sent, to what this store knows.
  void learn(Map<String, OdbStamp> known) {
    _observeOwn(known);
    for (final MapEntry(key: writer, value: stamp) in known.entries) {
      _knowledge.know(writer: writer, stamp: stamp);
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
    switch (_medium) {
      case final _TreeFileMedium file:
        _refreshFile(file);
      case final _FolderMedium folder:
        _refreshFolder(folder);
    }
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
  void append(String path, {required List<NodeOp> ops}) {
    if (!JournalRecord.isTreePath(path)) {
      throw ArgumentError.value(path, 'path', 'is no portable path of a tree');
    }
    for (final op in ops) {
      for (final sha256 in _assetsOf(op)) {
        assets.protect(sha256, stamp: op.latest);
      }
    }
    if (ops.isEmpty) return;
    if (_gathered case final gathered?) {
      gathered.add(_Gathered(path: path, ops: ops));
      _applyOwn(path: path, ops: ops);
      return;
    }
    _keep(path: path, ops: ops);
    _compactIfDue();
  }

  /// Runs [writes], whose appends, on any files, are written as one batch
  /// once it returns: a reader of the journal sees all of them or, after a
  /// crash in between, none. Each append applies at once, so that what
  /// [writes] reads next sees it; nothing is written when [writes] throws,
  /// and this store then reads its journals again, forgetting them.
  ///
  /// ```dart
  /// store.together(() {
  ///   store.append('bookstore.xml', ops: storeOps);
  ///   store.append('.opaldb/versions/2', ops: versionOps);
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
          _applyOwn(path: path, ops: ops);
        }
      }
      final records = [
        for (final _Gathered(:path, :ops) in gathered)
          for (final op in ops) OpRecord(path, op: op),
      ];
      switch (_medium) {
        case final _TreeFileMedium file:
          _appendRecords(records: records, file: file);
        case final _FolderMedium folder:
          final from = _appendBatch(records: records, folder: folder);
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

  /// Forgets every journal read, so that the next [refresh] reads them all
  /// again: what [together] applied without writing goes.
  void _forgetRead() {
    _resets++;
    _docs.clear();
    _trash.clear();
    _knowledge.known.clear();
    _ahead.clear();
    _seen = FileStamp.missing;
    _medium.forget();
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
    switch (_medium) {
      case final _TreeFileMedium file:
        _compactFile(file);
      case _FolderMedium():
        _compactFolder();
    }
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
    final engine = OdbEngine.current;
    unawaited(
      Isolate.run(() {
        OdbEngine.current = engine;
        return NodeStore(folder: folder, replica: replica, isPacking: false).sweepFacts();
      }).then(_sweepLocked, onError: (Object _) {}),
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
      retired: _retention.retired,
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
  void prune(String folder) {
    refresh();
    final prefix = '$folder/';
    for (final path in [...paths]) {
      if (!path.startsWith(prefix)) continue;
      append(path, ops: [NodeRootOp(clock.next(), root: null)]);
    }
  }

  /// Writes [ops] on the file at [path] to the end of the journal of this
  /// writer, on the disk before it returns, and applies them; the caller
  /// compacts the journal next when it grew enough ([_compactIfDue]).
  void _keep({required String path, required List<NodeOp> ops}) {
    final from = _write(path: path, ops: ops);
    switch (_medium) {
      case _TreeFileMedium():
        _applyOwn(path: path, ops: ops);
      case _FolderMedium():
        final document = doc(path);
        for (final op in ops) {
          document.apply(op);
          if (op.stamp.replica == replica) _knowledge.know(writer: replica, stamp: op.latest);
        }
        if (_compactedSize == 0) _compactedSize = from;
    }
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
        ..addAll(ops.map<FileRecord>((op) => OpRecord(path, op: op)).toList())
        ..addAll(pages.map<FileRecord>((page) => PageRecord(path, page: page)).toList());
    }
    return records..addAll(_ahead);
  }

  /// The lines of the section [section] of a tree file that hold
  /// [records], written by the epoch [origin], each of at most
  /// [_lineRecords] bytes of records unless one record alone is larger,
  /// and each read alone.
  static List<String> recordLines({
    required List<FileRecord> records,
    required String section,
    required String origin,
  }) {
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
      record.writeTo(out: out, tables: tables);
      if (out.length >= _lineRecords) end();
    }
    end();
    return lines;
  }

  /// Compacts the journal of this writer when it holds at least [compactAt]
  /// bytes and twice what its last compaction wrote.
  void _compactIfDue() {
    switch (_medium) {
      case final _TreeFileMedium file:
        final size = file.sectionBytes;
        if (size >= compactAt && size >= 2 * _compactedSize) _compactFile(file);
      case _FolderMedium():
        final size = own.lengthSync();
        if (size >= compactAt && size >= 2 * _compactedSize) compact();
    }
  }

  /// Writes [ops] on the file at [path] to the end of the journal of this
  /// writer, on the disk before it returns, without applying them, and
  /// returns the length the journal had before.
  int _write({required String path, required List<NodeOp> ops}) {
    _ensureEpoch();
    refresh();
    final records = ops.map((op) => OpRecord(path, op: op)).toList();
    return switch (_medium) {
      final _TreeFileMedium file => _appendRecords(records: records, file: file),
      final _FolderMedium folder => _appendBatch(records: records, folder: folder),
    };
  }

  /// Writes [record], which is no operation, to the end of the journal of
  /// this writer; a tree file holds none.
  void _note(JournalRecord record) {
    _ensureEpoch();
    refresh();
    if (_medium case final _FolderMedium folder) _appendBatch(records: [record], folder: folder);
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

  /// The SHA-256 of each asset the tree file holds whole, as it reads now.
  List<String> get fileAssets {
    refresh();
    return switch (_medium) {
      _TreeFileMedium(:final assets) => assets.whole,
      _FolderMedium() => [],
    };
  }

  /// Notes the asset [sha256], which [assets] keeps, so that the next write
  /// adds it to the tree file, unless the file holds it already.
  ///
  /// Throws an [ArgumentError] for an asset over [TreeFile.assetLimit].
  void shareAsset(String sha256) {
    if (_medium case _TreeFileMedium(assets: final shared)) shared.share(sha256, assets: assets);
  }

  /// Brings the assets [sha256s] back into the tree file from the history
  /// of git, and reads it again; gives those it brought back.
  Future<List<String>> _recoverAssets(List<String> sha256s) async {
    final back = await restoreTreeFileAssets(file: folder, sha256s: sha256s, lockPath: lockPath);
    if (back.isNotEmpty) refresh();
    return back;
  }

  /// The texts of the public keys [section] holds, each once, as the tree
  /// file holds them now.
  List<String> get keyTexts {
    refresh();
    return switch (_medium) {
      _TreeFileMedium(:final keyTexts) => [...keyTexts],
      _FolderMedium() => [],
    };
  }

  /// Adds the public key [text] to [section], unless it holds it already;
  /// the caller holds [lockPath].
  void addKey(String text) {
    _ensureEpoch();
    refresh();
    final file = _medium as _TreeFileMedium;
    if (file.keyTexts.contains(text)) return;
    _appendLines(
      lines: [
        TreeFile.lineOf(['k1', TreeFile.wordOf(section), TreeFile.encode(Uint8List.fromList(utf8.encode(text)))]),
      ],
      file: file,
    );
    file.keyTexts.add(text);
  }

  /// Removes every public key of [section] from the tree file, which a
  /// reset of the keys does; the caller holds [lockPath].
  void dropRing() {
    _ensureEpoch();
    final tree = (_medium as _TreeFileMedium).tree;
    final length = tree.length;
    if (length <= 0) return;
    final lines = TreeFile.scan(tree.range(start: 0, end: length), first: 1).lines;
    tree.replace([
      for (final line in lines)
        if (!line.isComment && !(line.kind == TreeLineKind.key && line.section == section)) line.text,
    ]);
    _forgetRead();
  }
}

/// The operations of one append [NodeStore.together] gathers.
final class _Gathered {
  /// The path of the file.
  final String path;

  /// The operations.
  final List<NodeOp> ops;

  /// The operations [ops] on the file at [path].
  const _Gathered({required this.path, required this.ops});
}
