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

import 'dart:io';
import 'dart:math';

import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';
import 'package:fiber_opaldb_dart/src/tree/keys/file_seals.dart' show lostKeyHint;
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../../example/models/book.dart';
import '../../../example/models/bookstore.dart';
import '../../../example/models/loan.dart';
import '../../../example/tree/library.dart';
import '../builder/models/catalog_tree.dart';
import '../support/git_sandbox.dart';
import '../support/test_engine.dart';

/// How many seeds the fuzzer runs, each a sandbox of its own.
const seeds = 50;

/// How many steps each seed takes.
const steps = 40;

Book book(String title) => Book()
  ..title.setModel(Title()..text.set(title))
  ..author.set('x');

List<String> titlesOf(Library library) =>
    library.bookstore.getSync().books.map((entry) => entry.title.value.text.value).toList();

String stateOf(Library library) => library.bookstore.getSync().toXml().toXmlString();

Loan loan(String title) => Loan()
  ..until.set(DateTime.utc(2026, 12))
  ..book.setModel(book(title));

/// The catalog of [clone], a second tree beside its library, whose
/// novels hold the model of their author.
String catalogOf(GitClone clone) => p.join(clone.path, 'catalog');

/// What [catalog] holds, every novel by its key.
String novelsOf(Catalog catalog) {
  final novels = novelMapOf(catalog);
  return ([...novels.keys]..sort()).map((key) => '$key:${novels[key]}').toList().join('|');
}

/// The novels of [catalog] by their keys, each as [novelOf] writes it.
Map<String, String> novelMapOf(Catalog catalog) => {
  for (final key in catalog.novels.all.keys) key: novelOf(catalog.novels.key(key).getSync()!),
};

/// What [novel] holds, field by field, an unset field as `null`: a revert
/// of the creation of a novel another clone created too takes back the
/// values it wrote, a required one included, which its XML would refuse.
String novelOf(Novel novel) {
  final author = novel.author.isHoldingValue ? novel.author.value : null;
  return [
    novel.title.clearValue,
    novel.year.clearValue,
    novel.rating.clearValue,
    novel.isLent.clearValue,
    novel.genre.clearValue,
    novel.tags.join(','),
    author?.name.clearValue,
    author?.born.clearValue,
    novel.note.clearValue,
  ].join(';');
}

/// One clone of a run, its trees open the whole run, and what the run
/// knows of the books it added.
final class Player {
  final GitClone clone;
  Library library;

  /// The catalog of [clone] ([catalogOf]).
  late Catalog catalog;

  /// The novels created with the day their author was born since the last
  /// commit, as [pending] for books.
  final pendingBorn = <String>[];

  /// Those committed but not pushed yet.
  final committedBorn = <String>[];

  /// The private key [library] holds.
  String key;

  /// The books added since the last commit and since the last reset or
  /// stash, which may take them away, or not: a journal git does not track
  /// yet stays through both.
  final pending = <String>[];

  /// The books committed but not pushed yet.
  final committed = <String>[];

  /// Whether a stash of this clone holds changes.
  bool isStashed = false;

  /// The branch checked out besides `main`, if any.
  String? branch;

  Player({required this.clone, required this.library, required this.key});
}

/// Whether git stopped in [clone] in the operation whose state it keeps
/// under [name] in `.git`.
bool isUnderWay({required GitClone clone, required String name}) =>
    FileSystemEntity.typeSync(p.join(clone.path, '.git', name)) != FileSystemEntityType.notFound;

/// Repairs both trees of [clone], which git stopped on.
Future<void> repair(GitClone clone) async {
  for (final folder in [clone.tree, catalogOf(clone)]) {
    if (!Directory(folder).existsSync()) continue;
    final repair = await OdbRepair.run(folder);
    expect(repair.unrecoverable, isEmpty);
  }
}

/// Runs git with [arguments] in [clone], and while git stops a merge, a
/// rebase or a revert on conflicts, repairs the trees and lets git go on.
Future<void> resolving({required GitClone clone, required List<String> arguments}) async {
  clone.git(arguments: arguments, isChecked: false);
  for (var round = 0; round < 100; round++) {
    final isRebasing = isUnderWay(clone: clone, name: 'rebase-merge') || isUnderWay(clone: clone, name: 'rebase-apply');
    final isReverting = isUnderWay(clone: clone, name: 'REVERT_HEAD');
    final isMerging = isUnderWay(clone: clone, name: 'MERGE_HEAD');
    if (!isRebasing && !isReverting && !isMerging) break;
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

/// Pops the stash of [clone], and when git stops on conflicts, repairs the
/// tree and drops the stash, whose changes the repair kept.
Future<void> pop(GitClone clone) async {
  clone.git(arguments: ['stash', 'pop', '--quiet'], isChecked: false);
  if (clone.git(arguments: ['ls-files', '-u']).trim().isEmpty) return;
  await repair(clone);
  clone.git(arguments: ['stash', 'drop', '--quiet']);
}

/// Whether the ring of keys of [clone] holds the public key of
/// [privateKey].
bool isInRing({required GitClone clone, required String privateKey}) {
  final publicKey = 'publicKey="${OdbKeyPair.of(privateKey).publicKey}"';
  final ring = Directory(p.join(clone.tree, '.opaldb', 'keys'));
  final files = [
    File(p.join(clone.tree, 'crypto.xml')),
    if (ring.existsSync()) ...ring.listSync().whereType<File>(),
  ];
  return files.any((file) => file.existsSync() && file.readAsStringSync().contains(publicKey));
}

/// Opens [player] again with the first key of [keys], the latest first,
/// the tree takes: a key a later rotation replaced seals what it opens
/// under the current one and is refused, and a key the ring lost comes
/// back when it opens a value.
Future<void> initializeKeyed({required Player player, required OdbWriter writer, required List<String> keys}) async {
  await player.library.dispose();
  for (final key in keys.reversed) {
    try {
      final library = await Library.initialize(path: player.clone.tree, writer: writer, privateKey: key);
      addTearDown(library.dispose);
      player
        ..library = library
        ..key = key;
      return;
    } on OdbKeyRefusedError {
      // the next key, older, may be the one the ring holds
    }
  }
  fail('no key opens ${player.clone.tree}');
}

/// Writes what waits in both trees of [player].
Future<void> flush(Player player) async {
  await player.library.flush();
  await player.catalog.flush();
}

Future<Catalog> createCatalog({required GitClone clone, required OdbWriter writer}) async {
  Directory(catalogOf(clone)).createSync(recursive: true);
  final catalog = await Catalog.initialize(path: catalogOf(clone), writer: writer);
  addTearDown(catalog.dispose);
  return catalog;
}

Future<Library> createTree({required GitClone clone, required OdbWriter writer}) async {
  Directory(clone.tree).createSync(recursive: true);
  final library = await Library.initialize(path: clone.tree, writer: writer);
  addTearDown(library.dispose);
  return library;
}

void main() {
  useTestEngine();
  late final List<OdbWriter> writers;

  setUpAll(() async {
    writers = [
      for (var index = 0; index < 3; index++) await OdbWriter.generate(),
    ];
  });

  for (var seed = 0; seed < seeds; seed++) {
    test('seed $seed converges and loses no pushed book', () async {
      final random = Random(seed);
      final sandbox = GitSandbox();
      addTearDown(sandbox.delete);
      final keys = [OdbKeyPair.generate().privateKey];
      final first = sandbox.clone(name: 'p0');
      final starter = await createTree(clone: first, writer: writers[0]);
      await starter.bookstore.save(Bookstore()..name.set('Start'));
      await starter.flush();
      first.sync(message: 'start');
      final start = first.git(arguments: ['rev-parse', 'HEAD']).trim();
      final players = [Player(clone: first, library: starter, key: keys.first)];
      for (var index = 1; index < 3; index++) {
        final clone = sandbox.clone(name: 'p$index')..pull();
        players.add(
          Player(
            clone: clone,
            library: await createTree(clone: clone, writer: writers[index]),
            key: keys.first,
          ),
        );
      }
      for (var index = 0; index < players.length; index++) {
        await initializeKeyed(player: players[index], writer: writers[index], keys: keys);
        players[index].catalog = await createCatalog(clone: players[index].clone, writer: writers[index]);
      }
      final bornPushed = <String>{};
      final touched = <String>{};
      final pushed = <String>{};
      final removed = <String>{};
      final added = <String>{};
      final log = <String>[];

      Future<void> commit(Player player) async {
        player.committedBorn.addAll(player.pendingBorn);
        player.pendingBorn.clear();
        await flush(player);
        player.clone.record('step');
        player.committed.addAll(player.pending);
        player.pending.clear();
      }

      Future<void> pull({required Player player, required bool isRebase}) async {
        if (!player.clone.isHoldingRemoteCommits) return;
        await resolving(
          clone: player.clone,
          arguments: [
            'pull',
            '--quiet',
            if (isRebase) '--rebase' else '--no-rebase',
            'origin',
            'main',
          ],
        );
      }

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
        bornPushed.addAll(player.committedBorn);
        player.committedBorn.clear();
      }

      for (var step = 0; step < steps; step++) {
        final index = random.nextInt(players.length);
        final player = players[index];
        final library = player.library;
        final roll = random.nextInt(100);
        final title = 's$seed-$step';
        if (roll < 17) {
          log.add('$index add $title');
          await library.bookstore.update(
            (store) => store.books.addModel(book(title)),
          );
          player.pending.add(title);
          added.add(title);
        } else if (roll < 21) {
          final key = 'n${random.nextInt(3)}';
          final isBorn = random.nextBool();
          log.add('$index novel $key born: $isBorn');
          if (player.catalog.novels.key(key).getSync() != null) continue;
          final author = Writer()..name.set('p$index-$step');
          if (isBorn) author.born.set(DateTime.utc(1900 + step));
          await player.catalog.novels
              .key(key)
              .save(
                Novel()
                  ..title.set(key)
                  ..year.set(step)
                  ..genre.set(Genre.novel)
                  ..author.setModel(author),
              );
          if (isBorn) player.pendingBorn.add(key);
        } else if (roll < 27) {
          log.add('$index name');
          await library.bookstore.update((store) => store.name.set(title));
        } else if (roll < 34) {
          final books = library.bookstore.getSync().books;
          if (books.isEmpty) continue;
          final at = random.nextInt(books.length);
          log.add('$index author $at');
          await library.bookstore.update(
            (store) => store.books[at].author.set(title),
          );
        } else if (roll < 39) {
          final books = library.bookstore.getSync().books;
          if (books.isEmpty) continue;
          final at = random.nextInt(books.length);
          removed.add(books[at].title.value.text.value);
          log.add('$index remove ${books[at].title.value.text.value}');
          await library.bookstore.update((store) => store.books.removeAt(at));
        } else if (roll < 47) {
          log.add('$index commit');
          await commit(player);
        } else if (roll < 56) {
          log.add('$index pull');
          await flush(player);
          if (player.branch == null) await pull(player: player, isRebase: random.nextBool());
        } else if (roll < 65) {
          final isRebase = random.nextBool();
          log.add('$index push rebase: $isRebase');
          await push(player: player, isRebase: isRebase);
        } else if (roll < 71) {
          log.add('$index branch');
          await commit(player);
          if (player.branch case final branch?) {
            await merge(player: player, branch: branch);
          } else {
            player.branch = 'b$step';
            player.clone.git(arguments: ['checkout', '--quiet', '-b', 'b$step']);
          }
        } else if (roll < 76) {
          log.add('$index reset');
          await flush(player);
          player.clone.git(arguments: ['reset', '--quiet', '--hard']);
          player.pending.clear();
          player.pendingBorn.clear();
        } else if (roll < 81) {
          await flush(player);
          if (!player.isStashed) {
            log.add('$index stash');
            player.clone.git(arguments: ['stash', '--quiet']);
            player.isStashed = player.clone.git(arguments: ['stash', 'list']).trim().isNotEmpty;
            player.pending.clear();
            player.pendingBorn.clear();
            player.pendingBorn.clear();
          } else {
            log.add('$index pop');
            await pop(player.clone);
            player.isStashed = false;
          }
        } else if (roll < 87) {
          final commits = player.clone
              .git(arguments: ['log', '--no-merges', '--format=%H', '-n', '12', '--', 'library'])
              .trim()
              .split('\n')
              .where((line) => line.isNotEmpty && line != start)
              .toList();
          if (commits.isEmpty) continue;
          final reverted = commits[random.nextInt(commits.length)];
          final isCommitted = !random.nextBool();
          log.add('$index revert ${commits.indexOf(reverted)} no-commit: ${!isCommitted}');
          await commit(player);
          final before = titlesOf(library).toSet();
          final novelsBefore = novelMapOf(player.catalog);
          if (!isCommitted) {
            player.clone.git(arguments: ['revert', '--no-commit', reverted], isChecked: false);
            if (isUnderWay(clone: player.clone, name: 'REVERT_HEAD')) await repair(player.clone);
            player.clone.git(arguments: ['commit', '--quiet', '--allow-empty', '-m', 'revert']);
          } else {
            await resolving(clone: player.clone, arguments: ['revert', '--no-edit', reverted]);
          }
          removed.addAll(before.difference(titlesOf(library).toSet()));
          final novelsAfter = novelMapOf(player.catalog);
          touched.addAll([
            for (final key in {...novelsBefore.keys, ...novelsAfter.keys})
              if (novelsBefore[key] != novelsAfter[key]) key,
          ]);
        } else if (roll < 91) {
          log.add('$index rotate');
          if (!isInRing(clone: player.clone, privateKey: player.key)) {
            await initializeKeyed(player: player, writer: writers[index], keys: keys);
          }
          final next = OdbKeyPair.generate().privateKey;
          try {
            await player.library.rotateKey(privateKey: next);
            keys.add(next);
            player.key = next;
          } on OdbReadError catch (error) {
            expect(error.message, contains(lostKeyHint), reason: log.join(', '));
            log.add('$index rotation refused');
          }
        } else if (roll < 95) {
          log.add('$index loan $title');
          if (!isInRing(clone: player.clone, privateKey: player.key)) {
            await initializeKeyed(player: player, writer: writers[index], keys: keys);
          }
          await player.library.loans.key(title).save(loan(title));
        } else if (roll < 97) {
          log.add('$index reopen');
          await initializeKeyed(player: player, writer: writers[index], keys: keys);
        } else {
          log.add('$index clean $title');
          await commit(player);
          added.add(title);
          final saving = library.bookstore.update((store) => store.books.addModel(book(title)));
          final cleaning = Process.run('git', ['clean', '-fdx', '--quiet'], workingDirectory: player.clone.path);
          await saving;
          await cleaning;
          await flush(player);
        }
        final fresh = await createTree(clone: player.clone, writer: writers[index]);
        expect(
          stateOf(player.library),
          stateOf(fresh),
          reason: 'step $step of seed $seed: ${log.join(', ')}',
        );
        await fresh.dispose();
        final freshCatalog = await createCatalog(clone: player.clone, writer: writers[index]);
        expect(
          novelsOf(player.catalog),
          novelsOf(freshCatalog),
          reason: 'step $step of seed $seed: ${log.join(', ')}',
        );
        await freshCatalog.dispose();
      }
      for (final player in players) {
        if (player.isStashed) {
          await flush(player);
          await pop(player.clone);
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
      final late = sandbox.clone(name: 'late');
      final reader = await createTree(clone: late, writer: await OdbWriter.generate());
      expect(stateOf(reader), states.single, reason: log.join(', '));
      final titles = titlesOf(reader).toSet();
      expect(
        pushed.difference(removed).difference(titles),
        isEmpty,
        reason: log.join(', '),
      );
      expect(titles.difference(added), isEmpty, reason: log.join(', '));
      final novels = players.map((player) => novelsOf(player.catalog)).toSet();
      expect(novels, hasLength(1), reason: log.join(', '));
      final lateCatalog = await createCatalog(clone: late, writer: await OdbWriter.generate());
      expect(novelsOf(lateCatalog), novels.single, reason: log.join(', '));
      for (final key in bornPushed.difference(touched)) {
        expect(
          lateCatalog.novels.key(key).getSync()?.author.value.born.value,
          isNotNull,
          reason: '$key: ${log.join(', ')}',
        );
      }
      final keeper = Player(clone: late, library: reader, key: keys.first);
      final writer = await OdbWriter.generate();
      for (final key in keys) {
        // Each key seals again what it unseals under the current one, refused or not.
        try {
          await (await Library.initialize(path: late.tree, writer: writer, privateKey: key)).dispose();
        } on OdbKeyRefusedError {
          // a replaced key is refused once its values are sealed again
        }
      }
      await initializeKeyed(player: keeper, writer: writer, keys: keys);
      for (final id in keeper.library.loans.all.keys) {
        final read = keeper.library.loans.key(id).getSync()!;
        expect(read.book.isUnsealed, isTrue, reason: 'loan $id: ${log.join(', ')}');
        expect(read.book.value.title.value.text.value, id, reason: log.join(', '));
      }
    }, timeout: const Timeout(Duration(minutes: 2)));
  }
}
