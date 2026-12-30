# Using opaldb

The guide of opaldb: how a project keeps its data in a tree, shares it through git and repairs it. Every class and option is documented in the code, in the [API reference](https://pub.dev/documentation/fiber_opaldb_dart/latest/).

```dart
import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';

import 'shop.g.dart';

export 'shop.g.dart';

final class Book {
  final title = StringOdb();

  final authors = ListOdb<String>();
}

@OpalDB()
abstract interface class Shop {
  /// Builds the tree at its folder, and hands it over ready.
  static const initialize = $Shop.initialize;

  FilesOdb<Book> get books;
}
```

`dart run build_runner build` writes `shop.g.dart`. `final shop = await Shop.initialize(path: 'shop.library')` builds the tree at its folder and hands it over ready; a private key it refuses throws an `OdbKeyRefusedError`. `books` then holds one file per book, `books/<key>.xml` in the tree: `books.key('drift')` is one of them, read with `get`, followed with `stream` and written with `save` or `update`; `books.all` and `books.keys([...])` select several, read with `get`, followed with `stream` and removed with `delete`. `exportXml` writes them as XML files under a folder of your choice.

A folder per key, each with a tree of its own, is a getter of the folders or a method that takes the key:

```dart
abstract interface class Member {
  FileOdb<Card> get card;
}

@OpalDB()
abstract interface class Club {
  /// Builds the tree at its folder, and hands it over ready.
  static const initialize = $Club.initialize;

  FoldersOdb<Member> get members; // or: Member member(String key);
}
```

`club.members.key('ana').card` reaches the card of a member, `club.members.all.get()` lists them and `club.members.keys(['ana']).delete()` removes one. Both forms keep the folders at `members/<key>/`, with the same files, so a tree moves from one to the other with no migration. The name of the getter ends with `s`; each folder is named by the name without it, `members/{member}/card.xml` in the layout.

XML parsers read every `\r\n` and lone `\r` of a document as `\n`, as `package:xml` does from its version 7.2: opaldb writes a carriage return of a text as `&#xD;`, so that it reads back as itself. Pass `odbEntityMapping` when you write the `toXml()` of a model yourself:

```dart
book.toXml().toXmlString(entityMapping: odbEntityMapping);
```

## Queries

A `FilesOdb` of a model answers queries typed by the fields of the model: the generated code gives it `where`, `orderBy` and `query`, whose function receives the fields, so that a typo or a value of the wrong type does not compile.

```dart
final byRay = shop.books
    .where((book) => book.authors.contains('Ray') & book.title.startsWith('A').not)
    .orderBy((book) => book.title.descending)
    .limit(10);

byRay.keys;        // ['odes', 'drift', ...], in order
byRay.getSync();   // {'odes': Book, ...}, live models that save by themselves
byRay.stream.listen(show); // again each time what the query finds changes
```

A text compares, orders and has `startsWith`, `endsWith` and `contains`; a number, a `BigInt` and a `DateTime` compare and order (`isEqualTo`, `isGreaterThan`, `isAtLeast`, `isLessThan`, `isAtMost`, `isBetween`, `isIn`); a flag has `isTrue` and `isFalse`; an enum orders as declared; a list of values has `contains`, `containsAny`, `isEmpty` and `isNotEmpty`; every value has `isNull` and `isNotNull`; and a model held in a field leads to its own fields, `book.title.text`. Conditions join with `&` and `|`, and `.not` turns one around; a second `orderBy` orders what the first leaves tied, and `offset` and `limit` take a page. A file without the value is in no range and comes last in any order.

A query reads the files as the journals of every writer merge them, a pull included. It keeps in memory what it read of each file, and the files sorted by each value it compared or ordered by, so that asking again reads only the files that changed. These indexes are never written to the disk: they are dropped and built again whenever the tree reads its journals again from the start, after a compaction, or after git took a journal back by a checkout, a reset or a rebase, so that a query never answers from a stale index.

## Transactions

`transaction` runs a body whose writes, on any number of files, reach the journal together: a reader, a crash or a pull sees all of them or none.

```dart
await shop.transaction((tx) async {
  final odes = tx.books.key('odes').getSync()!;
  odes.authors.remove('Ray');
  await tx.books.key('drift').save(Book()..title.set('Drift')..authors.add('Ray'));
  await tx.books.keys(['tide']).delete();
});
```

Inside the body, every read sees what the body wrote already, and the saves of its live models wait for its end instead of reaching the journal one by one. If the body throws, nothing is written, every live model of the tree reads its files again, and the error comes out of `transaction`. Saves made outside the body wait for it, and a transaction started inside another joins it. What other writers and a pull bring during the body is read right after the transaction is written, and streams emit then, once.

## Sharing with git

git is how several people, or several machines of one person, share a tree: commit the folder, push, pull, merge, rebase and branch as with any code. opaldb gives git no conflict to solve: each clone writes journals of its own, which only grow, and the files of `.assets/` never change, so every merge takes each file whole from the side that changed it, and opaldb merges the journals when it reads them. Two clones that change the same field keep the later change; two clones that add entries to a list keep both; two clones that create the same file at once keep what both wrote, field by field down to the models of its object fields. Two clones that put a model at once in the object field of a file that already exists keep the later one whole.

What to commit: the whole folder of the tree. opaldb writes, with the first write of a tree, a `.gitignore` and a `.gitattributes` in `.nodes/` and in `.assets/`, which you commit too, and puts back at the next write one that went missing. They keep out the temporary files and the previews each clone makes again, and mark every journal and file as binary, so that git never merges, diffs or converts the ends of their lines, even with `core.autocrlf`. The public keys of a tree that seals, in `.opaldb/keys/`, are committed too. What stays on the machine lives in `.opaldb/local/`, which ignores itself: the locks of the programs that write, and which journal this clone writes. Never commit it, and never copy it to another clone.

```dart
await library.flush(); // every save, and every file of .assets, on the disk
```

```sh
git add my.library && git commit -m "Ana's changes"
git pull    # a merge or a rebase
git push
```

Call `flush` before git reads the folder, so that a commit holds every save; commit before you pull, since git refuses to pull a file over one it does not track yet, even of the same bytes, as the `.gitignore` of a tree two clones created on their own.

A program may keep the tree open while git changes the folder: a checkout of another branch, a pull, a `reset --hard`, a `stash` and its `pop`, a revert, a `clean -fdx` or a rebase. A `clean -fdx` while a save holds the lock of its journal removes the lock file too: the save locks the file anew and reads the journals again before it writes, or, when another program took the new file meanwhile, writes nothing and throws a `FileSystemException` that says so. Commit before a `clean -fdx`, which removes the journals git does not track yet. The tree then reads what the folder holds, the streams tell the change, and the next save goes on from there. A save after git took back writes of this clone goes to a new journal, so that no write ever lands in a journal another branch holds otherwise. Each `git worktree` and each copy of a clone writes journals of its own too.

**Reverting a commit.** `git revert` of any commit works. A journal is a history that only grows, so git cannot take a commit out of the middle of one: when the journal of the commit was written again since, git stops on it, and opening the tree throws an `OdbGitConflict`. Run the repair, which keeps every journal as the branch holds it and writes, in a journal of its own, the changes that take the commit back: what the commit wrote and nobody wrote again since goes back to what it was, what it added goes, what it removed comes back. Then let git go on:

```sh
git revert <commit>              # git stops on .nodes/
dart run fiber_opaldb_dart:repair my.library
git revert --continue
```

When git does not stop, it took the bytes of the commit back from the journals itself, which takes its writes back as well. `git revert --no-commit <commit>`, then the repair, then `git commit`, takes the commit back the repair's way in every case, which also covers writes a compaction of another clone copied meanwhile.

**When git still reports a conflict.** A conflict in `.nodes/` comes from one of two things: two clones wrote the same journal, which only happens when a folder was copied with `.opaldb/local/` in a way opaldb could not tell, as a restore of a whole disk; or a branch took back, by a revert git made alone, bytes of a journal that another branch grew since. Opening the tree then throws an `OdbGitConflict` naming the files. Do not pick a side, which would drop writes or bring back what was reverted; run the repair, which keeps the writes of both sides and the revert, then finish the merge or the rebase:

```sh
dart run fiber_opaldb_dart:repair my.library
git commit --no-edit             # or git rebase --continue
```

A `git stash pop` git stops on, after a revert of a commit the stash came after, is repaired the same way; drop the stash then, with `git stash drop`. `OdbRepair.run('my.library')` does the same from code, and names what it could not resolve.

**Sealed values and their keys.** The public keys of a tree that seals live in `.opaldb/keys/`, one file per key, which you commit: `rotateKey` adds the file of the new key and changes no other, so two clones that rotate at once, or that seal a first value under two keys, merge without a conflict. The key of the later rotation seals from then on, and each field keeps its later write, sealed under one key or the other. Each holder of a key a later rotation replaced gives it to `initialize` once: the tree seals again, under the current key, every value that key opens, then throws an `OdbKeyRefusedError`, and the holder of the current key reads them all. A revert or a reset of the commit of a rotation can take its key out of the ring while values sealed under it remain: `initialize` given that key adds it back when a value of the tree opens with it, and until then a read of such a value throws an `OdbReadError` that says so. Keep a replaced key until every clone has pulled the rotation.

**Files no tree names any more** stay in `.assets/`: another branch, a tag, a stash, or a clone that has not pulled yet may still name them, so opaldb never deletes one on its own. Remove them when you choose:

```sh
dart run fiber_opaldb_dart:sweep my.library --dry-run # what it would remove
dart run fiber_opaldb_dart:sweep my.library           # removes them; commit the removal
```

`OdbAssets.sweep('my.library')` does the same from code. It asks git what every branch, tag, remote ref, stash and worktree names, the index and the files on the disk included, and removes a file only when none of them names it and the last commit holds it, so that a save under way never loses its file; it refuses while a merge, a rebase, a cherry-pick, a revert or a bisect is under way. Outside of git it removes a file no document names once it is an hour old. Git cannot see commits a clone has not pushed: sweep once every clone has pushed. A file a clone still names after it pulls the removal, or that a later revert names again, comes back from the history of git the first time it is read, or with `OdbAssets.restore('my.library')`.

**A newer version of the data.** A migration a newer program runs reaches every clone with the next pull; an older program there still reads the tree and refuses to write it with an `OdbVersionError`, until it is updated.

## One file instead of a folder

A tree can live in one file rather than a folder: give `initialize` `OdbStorage.file()`. Everything goes in that file, as lines of text, one per save, which git merges with its built-in `merge=union` driver: commit the file, push, pull, merge and rebase with no conflict and nothing to set up, on macOS, Linux and Windows alike. Several trees share one file by naming a section each. A section that grew is compacted in place, which git merges with the writes of other clones as well: the file holds the state, git the history.

```dart
final project = await Project.initialize(
  path: 'design.forge',
  writer: writer,
  storage: const OdbStorage.file(section: 'project'),
);
final theme = await Theme.initialize(path: 'design.forge', writer: writer, storage: const OdbStorage.file(section: 'theme'));
```

The first write in a git repository adds `/design.forge merge=union text eol=lf` to the `.gitattributes` next to the file, which you commit; every later write puts it back if a checkout, a tool or a hand removed it, at the cost of one `stat` when it is in place. `OdbTreeFile.writeGitAttributes('design.forge')` writes it on demand. What stays on the machine, the lock and which writer this clone is, lives in the git folder of the clone, or in the cache folder of the system outside of git (the cache folder of the app on Android and iOS, or `OdbTreeFile.stateRoot` when you set it), so `git clean -fdx` loses nothing and nothing lies beside the file. A line cut short or changed by hand is left out, never a crash; `OdbTreeFile.inspect('design.forge')` names it. The assets of the tree go in the file too, as lines of base64 named by their SHA-256, each kept once however many saves, sections or clones add it, up to 32 MiB each; `dart run fiber_opaldb_dart:sweep design.forge` takes out those nothing names any more, and one a clone still names comes back from the history of git.

A tree kept in a folder moves into a section of a file with `OdbTreeFile.fromFolder`, its documents, keys and assets included; remove the folder once it returns, and commit. Every value keeps its stamp, so the copies two clones make of the folder, each before it pulls the other, merge with no conflict:

```dart
await OdbTreeFile.fromFolder(folder: 'shop.library', file: 'design.forge', section: 'shop');
Directory('shop.library').deleteSync(recursive: true);
```

`OdbTreeFile.delete` removes a tree file, every section of it, with its line of `.gitattributes`, every other line kept and the file removed once empty, and the state the clone keeps of it in the git folder or the cache folder. It throws an `OdbDeleteRefused` while a tree on the file is open in the program, so dispose of every tree on it first, and waits for a write of another program to end:

```dart
await project.dispose();
await theme.dispose();
await OdbTreeFile.delete('design.forge');
```

Under `merge=union`, `git revert` of an older commit changes nothing: git cannot take out the lines of one commit from a file that keeps the lines of both sides. Revert it the way opaldb can, which takes back what the commit wrote and keeps what came after:

```sh
git revert --no-commit <commit>
dart run fiber_opaldb_dart:repair design.forge
git commit
```

The same repair resolves the conflict of a clone that merged the file without its line of `.gitattributes`, keeping the lines of both sides, and takes out the lines that no longer read.

## Disposing of a tree

A tree holds what it read, the following of its journals and the streams it handed out until you dispose of it. `dispose` saves what waits, as `flush` does, then lets go of all of it: every stream of the tree, of its files and of its folders ends, and any later use throws an `OdbDisposedError`. A disposed tree cannot be used again: call `initialize` of its class for a new tree on the folder.

```dart
await library.dispose();
```

## The native engine

The engine of opaldb, which takes the locks, compresses the pages and packs the media, is a native library that comes with this package for macOS, Linux and Windows on x64 and arm64, iOS and its simulators, and Android on arm, arm64 and x64. Its build hook checks the library of the target against the SHA-256 of its manifest and hands it to the Dart build: `dart run`, `dart test`, `dart build` and Flutter bundle it with nothing to install, no Rust and no C compiler. An app supports iOS 15 or later and Android API 24 or later, the oldest a Flutter app supports.

The developers of the engine try a change before it is delivered by building it from a clone of its sources, with this in the `pubspec.yaml` of the root package, never committed:

```yaml
hooks:
  user_defines:
    fiber_opaldb_dart:
      source_build: true
      core_path: ../core
```
