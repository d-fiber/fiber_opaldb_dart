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

import 'package:opaldb/opaldb.dart';
import 'package:test/test.dart';

import '../../../example/models/book.dart';
import '../../../example/models/bookstore.dart';
import '../../../example/tree/library.dart';
import '../support/git_sandbox.dart';

/// How many seeds the fuzzer runs, each a sandbox of its own.
const seeds = 50;

/// How many steps each seed takes.
const steps = 40;

Book book(String title) => Book()
  ..title.setModel(Title()..text.set(title))
  ..author.set('x');

List<String> titlesOf(Library library) => [
  for (final entry in library.bookstore.getSync().books)
    entry.title.value.text.value,
];

String stateOf(Library library) =>
    library.bookstore.getSync().toXml().toXmlString();

/// One clone of a run, its tree open the whole run, and what the run knows
/// of the books it added.
final class Player {
  Player(this.clone, this.library);

  final GitClone clone;

  Library library;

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
}

Future<Library> openTree(GitClone clone, OdbWriter writer) async {
  Directory(clone.tree).createSync(recursive: true);
  final library = Library();
  addTearDown(library.close);
  expect(await library.initialize(path: clone.tree, writer: writer), isTrue);
  return library;
}

void main() {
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
      final first = sandbox.clone('p0');
      final starter = await openTree(first, writers[0]);
      await starter.bookstore.save(Bookstore()..name.set('Start'));
      await starter.flush();
      first.sync('start');
      final players = [Player(first, starter)];
      for (var index = 1; index < 3; index++) {
        final clone = sandbox.clone('p$index')..pull();
        players.add(Player(clone, await openTree(clone, writers[index])));
      }
      final pushed = <String>{};
      final removed = <String>{};
      final added = <String>{};
      final log = <String>[];

      Future<void> commit(Player player) async {
        await player.library.flush();
        player.clone.commitAll('step');
        player.committed.addAll(player.pending);
        player.pending.clear();
      }

      Future<void> push(Player player, {required bool isRebase}) async {
        await commit(player);
        if (player.branch case final branch?) {
          player.clone
            ..git(['checkout', '--quiet', 'main'])
            ..git(['merge', '--quiet', '--no-edit', branch])
            ..git(['branch', '--quiet', '-D', branch]);
          player.branch = null;
        }
        player.clone.sync('push', isRebase: isRebase);
        pushed.addAll(player.committed);
        player.committed.clear();
      }

      for (var step = 0; step < steps; step++) {
        final index = random.nextInt(players.length);
        final player = players[index];
        final library = player.library;
        final roll = random.nextInt(100);
        final title = 's$seed-$step';
        if (roll < 25) {
          log.add('$index add $title');
          await library.bookstore.update(
            (store) => store.books.addModel(book(title)),
          );
          player.pending.add(title);
          added.add(title);
        } else if (roll < 33) {
          log.add('$index name');
          await library.bookstore.update((store) => store.name.set(title));
        } else if (roll < 41) {
          final books = library.bookstore.getSync().books;
          if (books.isEmpty) continue;
          final at = random.nextInt(books.length);
          log.add('$index author $at');
          await library.bookstore.update(
            (store) => store.books[at].author.set(title),
          );
        } else if (roll < 46) {
          final books = library.bookstore.getSync().books;
          if (books.isEmpty) continue;
          final at = random.nextInt(books.length);
          removed.add(books[at].title.value.text.value);
          log.add('$index remove ${books[at].title.value.text.value}');
          await library.bookstore.update((store) => store.books.removeAt(at));
        } else if (roll < 56) {
          log.add('$index commit');
          await commit(player);
        } else if (roll < 66) {
          log.add('$index pull');
          await library.flush();
          if (player.branch == null) player.clone.pull();
        } else if (roll < 76) {
          final isRebase = random.nextBool();
          log.add('$index push rebase: $isRebase');
          await push(player, isRebase: isRebase);
        } else if (roll < 82) {
          log.add('$index branch');
          await commit(player);
          if (player.branch == null) {
            player.branch = 'b$step';
            player.clone.git(['checkout', '--quiet', '-b', 'b$step']);
          } else {
            player.clone.git(['checkout', '--quiet', 'main']);
            player.clone.git([
              'merge',
              '--quiet',
              '--no-edit',
              player.branch!,
            ]);
            player.clone.git(['branch', '--quiet', '-D', player.branch!]);
            player.branch = null;
          }
        } else if (roll < 88) {
          log.add('$index reset');
          await library.flush();
          player.clone.git(['reset', '--quiet', '--hard']);
          player.pending.clear();
        } else if (roll < 94) {
          await library.flush();
          if (!player.isStashed) {
            log.add('$index stash');
            player.clone.git(['stash', '--quiet']);
            player.isStashed = player.clone
                .git(['stash', 'list'])
                .trim()
                .isNotEmpty;
            player.pending.clear();
          } else {
            log.add('$index pop');
            player.clone.git(['stash', 'pop', '--quiet']);
            player.isStashed = false;
          }
        } else {
          log.add('$index reopen');
          await library.close();
          player.library = await openTree(player.clone, writers[index]);
        }
        final fresh = await openTree(player.clone, writers[index]);
        expect(
          stateOf(player.library),
          stateOf(fresh),
          reason: 'step $step of seed $seed: ${log.join(', ')}',
        );
        await fresh.close();
      }
      for (final player in players) {
        if (player.isStashed) {
          await player.library.flush();
          player.clone.git(['stash', 'pop', '--quiet']);
          player.isStashed = false;
        }
      }
      for (var round = 0; round < 2; round++) {
        for (final player in players) {
          await push(player, isRebase: round == 0);
        }
      }
      final states = {for (final player in players) stateOf(player.library)};
      expect(states, hasLength(1), reason: log.join(', '));
      final late = sandbox.clone('late');
      final reader = await openTree(late, await OdbWriter.generate());
      expect(stateOf(reader), states.single, reason: log.join(', '));
      final titles = titlesOf(reader).toSet();
      expect(
        pushed.difference(removed).difference(titles),
        isEmpty,
        reason: log.join(', '),
      );
      expect(titles.difference(added), isEmpty, reason: log.join(', '));
    }, timeout: const Timeout(Duration(minutes: 2)));
  }
}
