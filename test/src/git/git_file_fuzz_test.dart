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

import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';
import 'package:fiber_opaldb_dart/src/journal/store/node_store.dart';
import 'package:fiber_opaldb_dart/src/journal/tree_file/tree_file.dart';
import 'package:fiber_opaldb_dart/src/tree/keys/file_seals.dart' show lostKeyHint;
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../../example/models/book.dart';
import '../../../example/models/bookstore.dart';
import '../../../example/models/loan.dart';
import '../../../example/tree/library.dart';
import '../builder/models/catalog_tree.dart';
import '../builder/models/gallery_tree.dart';
import '../support/git_sandbox.dart';
import '../support/test_engine.dart';

/// How many seeds the fuzzer runs, each a sandbox of its own.
const seeds = 50;

/// How many steps each seed takes.
const steps = 40;

/// The name of the tree file of every clone, at the root of its work tree.
const fileName = 'design.forge';

const librarySection = OdbStorage.file(section: 'library');

const catalogSection = OdbStorage.file(section: 'catalog');

const museumSection = OdbStorage.file(section: 'museum');

Book book(String title) => Book()
  ..title.setModel(Title()..text.set(title))
  ..author.set('x');

List<String> titlesOf(Library library) => [
  if (library.bookstore.isExisting)
    for (final entry in library.bookstore.getSync().books) entry.title.value.text.value,
];

String stateOf(Library library) =>
    library.bookstore.isExisting ? library.bookstore.getSync().toXml().toXmlString() : '';

Loan loan(String title) => Loan()
  ..until.set(DateTime.utc(2026, 12))
  ..book.setModel(book(title));

/// Adds the book [title] to [library], creating its bookstore when a revert
/// took it away.
Future<void> addBook({required Library library, required String title}) => library.bookstore.isExisting
    ? library.bookstore.update((store) => store.books.addModel(book(title)))
    : library.bookstore.save(Bookstore()..books.addModel(book(title)));

/// What [catalog] holds, every novel by its key.
String novelsOf(Catalog catalog) {
  final novels = novelMapOf(catalog);
  return ([...novels.keys]..sort()).map((key) => '$key:${novels[key]}').toList().join('|');
}

/// The novels of [catalog] by their keys, each as [novelOf] writes it.
Map<String, String> novelMapOf(Catalog catalog) => {
  for (final key in catalog.novels.all.keys) key: novelOf(catalog.novels.key(key).getSync()!),
};

/// The SHA-256 of the cover of [museum], `-` without one.
String coverOf(Museum museum) => museum.gallery.isExisting ? museum.gallery.getSync().cover.value?.sha256 ?? '-' : '-';

/// The bytes of an asset of [size] bytes drawn from [random].
OdbAsset assetOf({required Random random, required int size, required String name}) => OdbAsset.bytes(
  bytes: Uint8List.fromList([for (var index = 0; index < size; index++) random.nextInt(256)]),
  name: '$name.bin',
);

/// What [novel] holds, field by field, an unset field as `null`.
String novelOf(Novel novel) {
  final author = novel.author.isHoldingValue ? novel.author.value : null;
  return [
    novel.title.clearValue,
    novel.year.clearValue,
    novel.genre.clearValue,
    author?.name.clearValue,
    author?.born.clearValue,
  ].join(';');
}

/// One clone of a run, both sections of its tree file open the whole run,
/// and what the run knows of the books it added.
final class Player {
  final GitClone clone;
  final OdbWriter writer;
  late Library library;
  late Catalog catalog;
  late Museum museum;

  /// The private key [library] holds.
  late String key;

  /// The books added since the last commit, which a reset or a stash may
  /// take away.
  final pending = <String>[];

  /// The books committed but not pushed yet.
  final committed = <String>[];

  /// Whether a stash of this clone holds changes.
  bool isStashed = false;

  /// The branch checked out besides `main`, if any.
  String? branch;

  Player({required this.clone, required this.writer});

  /// The tree file of this clone.
  String get file => p.join(clone.path, fileName);
}

/// Whether git stopped in [clone] in the operation whose state it keeps
/// under [name] in `.git`.
bool isUnderWay({required GitClone clone, required String name}) =>
    FileSystemEntity.typeSync(p.join(clone.path, '.git', name)) != FileSystemEntityType.notFound;

/// Repairs the tree file of [clone], which git stopped on.
Future<void> repair(GitClone clone) async {
  final file = p.join(clone.path, fileName);
  if (!File(file).existsSync()) return;
  final repair = await OdbRepair.run(file);
  expect(repair.unrecoverable, isEmpty);
}

/// Runs git with [arguments] in [clone], and while git stops, repairs the
/// tree file and lets git go on; the file itself never stops git.
Future<void> resolving({required GitClone clone, required List<String> arguments}) async {
  clone.git(arguments: arguments, isChecked: false);
  for (var round = 0; round < 100; round++) {
    final isRebasing = isUnderWay(clone: clone, name: 'rebase-merge') || isUnderWay(clone: clone, name: 'rebase-apply');
    final isReverting = isUnderWay(clone: clone, name: 'REVERT_HEAD');
    final isMerging = isUnderWay(clone: clone, name: 'MERGE_HEAD');
    final isPicking = isUnderWay(clone: clone, name: 'CHERRY_PICK_HEAD');
    if (!isRebasing && !isReverting && !isMerging && !isPicking) break;
    expect(clone.git(arguments: ['diff', '--name-only', '--diff-filter=U']).trim(), isNot(contains(fileName)));
    await repair(clone);
    if (isRebasing) {
      clone
        ..git(arguments: ['add', '--all'])
        ..git(arguments: ['-c', 'core.editor=true', 'rebase', '--continue'], isChecked: false);
      if (clone.git(arguments: ['ls-files', '-u']).trim().isEmpty && isUnderWay(clone: clone, name: 'rebase-merge')) {
        clone.git(arguments: ['rebase', '--skip'], isChecked: false);
      }
    } else {
      clone.git(arguments: ['commit', '--quiet', '--allow-empty', '--no-edit']);
    }
  }
  expect(clone.git(arguments: ['ls-files', '-u']).trim(), isEmpty);
}

/// Whether the ring of keys of the library section of [file] holds the
/// public key of [privateKey].
bool isInRing({required String file, required String privateKey}) {
  final publicKey = 'publicKey="${OdbKeyPair.of(privateKey).publicKey}"';
  if (!File(file).existsSync()) return false;
  return TreeFile.scan(File(file).readAsBytesSync(), first: 1).lines.any(
    (line) =>
        line.kind == TreeLineKind.key &&
        line.section == 'library' &&
        utf8.decode(TreeFile.decode(line.words[2])).contains(publicKey),
  );
}

/// Opens the library of [player] again with the first key of [keys], the
/// latest first, the tree takes.
Future<void> initializeKeyed({required Player player, required List<String> keys}) async {
  await player.library.dispose();
  for (final key in keys.reversed) {
    if (!File(player.file).existsSync()) File(player.file).createSync(recursive: true);
    try {
      final library = await Library.initialize(
        path: player.file,
        writer: player.writer,
        privateKey: key,
        storage: librarySection,
      );
      addTearDown(library.dispose);
      player
        ..library = library
        ..key = key;
      return;
    } on OdbKeyRefusedError {
      // the next key, older, may be the one the ring holds
    }
  }
  fail('no key opens ${player.file}');
}

Future<void> flush(Player player) async {
  await player.library.flush();
  await player.catalog.flush();
  await player.museum.flush();
}

Future<Museum> createMuseum({required String file, required OdbWriter writer}) async {
  if (!File(file).existsSync()) File(file).createSync(recursive: true);
  final museum = await Museum.initialize(path: file, writer: writer, storage: museumSection);
  addTearDown(museum.dispose);
  return museum;
}

Future<Library> createLibrary({required String file, required OdbWriter writer}) async {
  if (!File(file).existsSync()) File(file).createSync(recursive: true);
  final library = await Library.initialize(path: file, writer: writer, storage: librarySection);
  addTearDown(library.dispose);
  return library;
}

Future<Catalog> createCatalog({required String file, required OdbWriter writer}) async {
  if (!File(file).existsSync()) File(file).createSync(recursive: true);
  final catalog = await Catalog.initialize(path: file, writer: writer, storage: catalogSection);
  addTearDown(catalog.dispose);
  return catalog;
}

void main() {
  useTestEngine();
  late final List<OdbWriter> writers;
  late int compactAt;

  setUpAll(() async {
    writers = [
      for (var index = 0; index < 3; index++) await OdbWriter.generate(),
    ];
    compactAt = NodeStore.compactAt;
    NodeStore.compactAt = 6 * 1024;
  });

  tearDownAll(() => NodeStore.compactAt = compactAt);

  for (var seed = 0; seed < seeds; seed++) {
    test('seed $seed converges in one file and loses no pushed book', () async {
      final random = Random(seed);
      final sandbox = GitSandbox();
      addTearDown(sandbox.delete);
      final keys = [OdbKeyPair.generate().privateKey];
      final players = [
        for (var index = 0; index < 3; index++)
          Player(
            clone: sandbox.clone(name: 'p$index', settings: {if (index == 2) 'core.autocrlf': 'true'}),
            writer: writers[index],
          ),
      ];
      final pushed = <String>{};
      final removed = <String>{};
      final added = <String>{};
      final log = <String>[];

      Future<void> commit(Player player) async {
        await flush(player);
        player.clone.record('step');
        player.committed.addAll(player.pending);
        player.pending.clear();
      }

      Future<void> pull({required Player player, required bool isRebase}) => resolving(
        clone: player.clone,
        arguments: [
          'pull',
          '--quiet',
          if (isRebase) '--rebase' else '--no-rebase',
          'origin',
          'main',
        ],
      );

      Future<void> merge({required Player player, required String branch}) async {
        player.clone.git(arguments: ['checkout', '--quiet', 'main']);
        await resolving(clone: player.clone, arguments: ['merge', '--quiet', '--no-edit', branch]);
        player.clone.git(arguments: ['branch', '--quiet', '-D', branch]);
        player.branch = null;
      }

      Future<void> push({required Player player, required bool isRebase}) async {
        await commit(player);
        if (player.branch case final branch?) await merge(player: player, branch: branch);
        await pull(player: player, isRebase: isRebase);
        player.clone.git(arguments: ['push', '--quiet', 'origin', 'HEAD:main']);
        pushed.addAll(player.committed);
        player.committed.clear();
      }

      for (final player in players) {
        player.library = await createLibrary(file: player.file, writer: player.writer);
        player.catalog = await createCatalog(file: player.file, writer: player.writer);
        player.museum = await createMuseum(file: player.file, writer: player.writer);
        await player.library.bookstore.save(Bookstore()..name.set('Start ${player.clone.path}'));
        await initializeKeyed(player: player, keys: keys);
        await flush(player);
      }
      for (var round = 0; round < 2; round++) {
        for (final player in players) {
          await push(player: player, isRebase: round == 0);
        }
      }
      final start = players.last.clone.git(arguments: ['rev-parse', 'HEAD']).trim();

      for (var step = 0; step < steps; step++) {
        final index = random.nextInt(players.length);
        final player = players[index];
        final clone = player.clone;
        final library = player.library;
        final roll = random.nextInt(106);
        final title = 's$seed-$step';
        if (roll < 16) {
          log.add('$index add $title');
          await addBook(library: library, title: title);
          player.pending.add(title);
          added.add(title);
        } else if (roll < 20) {
          final key = 'n${random.nextInt(3)}';
          log.add('$index novel $key');
          if (player.catalog.novels.key(key).getSync() != null) continue;
          await player.catalog.novels
              .key(key)
              .save(
                Novel()
                  ..title.set(key)
                  ..year.set(step)
                  ..genre.set(Genre.novel)
                  ..author.setModel(Writer()..name.set('p$index-$step')),
              );
        } else if (roll < 25) {
          log.add('$index name');
          if (!library.bookstore.isExisting) continue;
          await library.bookstore.update((store) => store.name.set(title));
        } else if (roll < 31) {
          final books = titlesOf(library);
          if (books.isEmpty) continue;
          final at = random.nextInt(books.length);
          log.add('$index author $at');
          await library.bookstore.update((store) => store.books[at].author.set(title));
        } else if (roll < 35) {
          final books = titlesOf(library);
          if (books.isEmpty) continue;
          final at = random.nextInt(books.length);
          removed.add(books[at]);
          log.add('$index remove ${books[at]}');
          await library.bookstore.update((store) => store.books.removeAt(at));
        } else if (roll < 42) {
          log.add('$index commit');
          await commit(player);
        } else if (roll < 50) {
          log.add('$index pull');
          await flush(player);
          if (player.branch == null) await pull(player: player, isRebase: random.nextBool());
        } else if (roll < 58) {
          final isRebase = random.nextBool();
          log.add('$index push rebase: $isRebase');
          await push(player: player, isRebase: isRebase);
        } else if (roll < 63) {
          log.add('$index branch');
          await commit(player);
          if (player.branch case final branch?) {
            await merge(player: player, branch: branch);
          } else {
            player.branch = 'b$step';
            clone.git(arguments: ['checkout', '--quiet', '-b', 'b$step']);
          }
        } else if (roll < 67) {
          log.add('$index reset');
          await flush(player);
          clone.git(arguments: ['reset', '--quiet', '--hard']);
          player.pending.clear();
        } else if (roll < 71) {
          await flush(player);
          if (!player.isStashed) {
            log.add('$index stash');
            clone.git(arguments: ['stash', '--quiet']);
            player.isStashed = clone.git(arguments: ['stash', 'list']).trim().isNotEmpty;
            player.pending.clear();
          } else {
            log.add('$index pop');
            await commit(player);
            clone.git(arguments: ['stash', 'pop', '--quiet']);
            expect(clone.git(arguments: ['ls-files', '-u']).trim(), isEmpty, reason: log.join(', '));
            player.isStashed = false;
          }
        } else if (roll < 77) {
          final commits = clone
              .git(arguments: ['log', '--no-merges', '--format=%H', '-n', '12', '$start..HEAD', '--', fileName])
              .trim()
              .split('\n')
              .where((line) => line.isNotEmpty)
              .toList();
          if (commits.isEmpty) continue;
          final reverted = commits[random.nextInt(commits.length)];
          final isCommitted = random.nextInt(3) == 0;
          log.add('$index revert ${commits.indexOf(reverted)} no-commit: ${!isCommitted}');
          await commit(player);
          final before = titlesOf(library).toSet();
          if (!isCommitted) {
            clone.git(arguments: ['revert', '--no-commit', reverted], isChecked: false);
            if (isUnderWay(clone: clone, name: 'REVERT_HEAD')) await repair(clone);
            clone.git(arguments: ['commit', '--quiet', '--allow-empty', '-m', 'revert']);
          } else {
            clone.git(arguments: ['revert', '--no-edit', reverted], isChecked: false);
            expect(clone.git(arguments: ['ls-files', '-u']).trim(), isEmpty, reason: log.join(', '));
            if (isUnderWay(clone: clone, name: 'REVERT_HEAD')) clone.git(arguments: ['revert', '--quit']);
          }
          removed.addAll(before.difference(titlesOf(library).toSet()));
        } else if (roll < 80) {
          log.add('$index cherry-pick');
          if (player.branch != null) continue;
          await commit(player);
          clone.git(arguments: ['fetch', '--quiet', 'origin']);
          final commits = clone
              .git(arguments: ['log', '--no-merges', '--format=%H', 'HEAD..origin/main', '--', fileName])
              .trim()
              .split('\n')
              .where((line) => line.isNotEmpty)
              .toList();
          if (commits.isEmpty) continue;
          await resolving(
            clone: clone,
            arguments: ['cherry-pick', '--allow-empty', commits[random.nextInt(commits.length)]],
          );
        } else if (roll < 83) {
          log.add('$index worktree $title');
          if (player.branch != null) continue;
          await commit(player);
          final folder = p.join(sandbox.root.path, 'w$seed-$step');
          clone.git(arguments: ['worktree', 'add', '--quiet', '-b', 'w$step', folder]);
          final file = p.join(folder, fileName);
          final other = await createLibrary(file: file, writer: player.writer);
          await addBook(library: other, title: title);
          await other.dispose();
          GitClone(folder).record('worktree');
          clone.git(arguments: ['worktree', 'remove', '--force', folder]);
          await resolving(clone: clone, arguments: ['merge', '--quiet', '--no-edit', 'w$step']);
          clone.git(arguments: ['branch', '--quiet', '-D', 'w$step']);
          player.committed.add(title);
          added.add(title);
        } else if (roll < 86) {
          log.add('$index checkout');
          if (player.branch != null) continue;
          await commit(player);
          clone.git(arguments: ['checkout', '--quiet', 'HEAD~1']);
          expect(
            stateOf(library),
            stateOf(await createLibrary(file: player.file, writer: player.writer)),
            reason: log.join(', '),
          );
          clone.git(arguments: ['checkout', '--quiet', 'main']);
        } else if (roll < 90) {
          log.add('$index rotate');
          if (!isInRing(file: player.file, privateKey: player.key)) await initializeKeyed(player: player, keys: keys);
          final next = OdbKeyPair.generate().privateKey;
          try {
            await player.library.rotateKey(privateKey: next);
            keys.add(next);
            player.key = next;
          } on OdbReadError catch (error) {
            expect(error.message, contains(lostKeyHint), reason: log.join(', '));
            log.add('$index rotation refused');
          }
        } else if (roll < 94) {
          log.add('$index loan $title');
          if (!isInRing(file: player.file, privateKey: player.key)) await initializeKeyed(player: player, keys: keys);
          await player.library.loans.key(title).save(loan(title));
        } else if (roll < 97) {
          log.add('$index reopen');
          await initializeKeyed(player: player, keys: keys);
          await player.catalog.dispose();
          player.catalog = await createCatalog(file: player.file, writer: player.writer);
        } else if (roll < 100) {
          log.add('$index clean $title');
          await commit(player);
          added.add(title);
          final saving = addBook(library: library, title: title);
          final cleaning = Process.run('git', ['clean', '-fdx', '--quiet'], workingDirectory: clone.path);
          await saving;
          await cleaning;
          await flush(player);
          player.pending.add(title);
        } else {
          final size = random.nextBool() ? 3000 : 60000 + random.nextInt(60000);
          log.add('$index cover $size');
          await player.museum.gallery.save(Gallery()..cover.set(assetOf(random: random, size: size, name: title)));
        }
        final freshMuseum = await createMuseum(file: player.file, writer: player.writer);
        expect(coverOf(player.museum), coverOf(freshMuseum), reason: 'step $step of seed $seed: ${log.join(', ')}');
        await freshMuseum.dispose();
        final fresh = await createLibrary(file: player.file, writer: player.writer);
        expect(stateOf(player.library), stateOf(fresh), reason: 'step $step of seed $seed: ${log.join(', ')}');
        await fresh.dispose();
        final freshCatalog = await createCatalog(file: player.file, writer: player.writer);
        expect(
          novelsOf(player.catalog),
          novelsOf(freshCatalog),
          reason: 'step $step of seed $seed: ${log.join(', ')}',
        );
        await freshCatalog.dispose();
        expect(File(player.file).readAsStringSync(), isNot(contains('\r')), reason: log.join(', '));
      }
      for (final player in players) {
        if (player.isStashed) {
          await commit(player);
          player.clone.git(arguments: ['stash', 'pop', '--quiet']);
          player.isStashed = false;
        }
      }
      for (var round = 0; round < 2; round++) {
        for (final player in players) {
          await push(player: player, isRebase: round == 0);
        }
      }
      final states = players.map((player) => stateOf(player.library)).toSet();
      expect(states, hasLength(1), reason: log.join(', '));
      final late = Player(
        clone: sandbox.clone(name: 'late'),
        writer: await OdbWriter.generate(),
      );
      final reader = await createLibrary(file: late.file, writer: late.writer);
      expect(stateOf(reader), states.single, reason: log.join(', '));
      final titles = titlesOf(reader).toSet();
      expect(pushed.difference(removed).difference(titles), isEmpty, reason: log.join(', '));
      expect(titles.difference(added), isEmpty, reason: log.join(', '));
      final covers = players.map((player) => coverOf(player.museum)).toSet();
      expect(covers, hasLength(1), reason: log.join(', '));
      final lateMuseum = await createMuseum(file: late.file, writer: late.writer);
      expect(coverOf(lateMuseum), covers.single, reason: log.join(', '));
      if (lateMuseum.gallery.isExisting) {
        final cover = lateMuseum.gallery.getSync().cover.value;
        if (cover != null) {
          final bytes = await cover.read().timeout(const Duration(seconds: 30));
          expect(bytes, hasLength(cover.size), reason: log.join(', '));
        }
      }
      final novels = players.map((player) => novelsOf(player.catalog)).toSet();
      expect(novels, hasLength(1), reason: log.join(', '));
      expect(
        novelsOf(await createCatalog(file: late.file, writer: late.writer)),
        novels.single,
        reason: log.join(', '),
      );
      for (final player in players) {
        final report = await OdbTreeFile.inspect(player.file);
        expect(report.damaged, isEmpty, reason: log.join(', '));
        expect(report.sections, contains('library'), reason: log.join(', '));
      }
      for (final key in keys) {
        // Each key seals again what it unseals under the current one, refused or not.
        try {
          await (await Library.initialize(
            path: late.file,
            writer: late.writer,
            privateKey: key,
            storage: librarySection,
          )).dispose();
        } on OdbKeyRefusedError {
          // a replaced key is refused once its values are sealed again
        }
      }
      late.library = reader;
      await initializeKeyed(player: late, keys: keys);
      for (final id in late.library.loans.all.keys) {
        final read = late.library.loans.key(id).getSync()!;
        expect(read.book.isUnsealed, isTrue, reason: 'loan $id: ${log.join(', ')}');
        expect(read.book.value.title.value.text.value, id, reason: log.join(', '));
      }
    }, timeout: const Timeout(Duration(minutes: 3)));
  }
}
