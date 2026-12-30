## 3.2.1

3.2.0 was tagged but never reached pub.dev, which refused it: it accepts `hook/build.dart` and `hook/link.dart` only, and the build hook imported two more files from `hook/src/`. 3.2.1 carries all of 3.2.0, below.

### Fixes

* The code of the build hook lives in `lib/src/hook/`, which the public library doesn't export, and `hook/build.dart` imports it through `package:fiber_opaldb_dart/src/hook/`. `hook/` holds `build.dart` alone, so pub.dev accepts the package.
* The CI fails when `hook/` holds anything besides `build.dart` and `link.dart`, which the publish dry run doesn't check.

## 3.2.0

The package works on its own: it ships the native engine of opaldb, which the private package `fiber_opaldb` used to add. A project depends on `fiber_opaldb_dart` alone.

### Features

* The engine comes compiled for 12 targets in `native/prebuilt/<target>/`: macOS, Linux and Windows on x64 and arm64, iOS, its arm64 and x64 simulators, and Android on arm, arm64 and x64. Each library has a `manifest.json` with its SHA-256, its size, its Rust triple, the digest of its sources and the commit of `fiber_opaldb_core` it was built from.
* A build hook (`hook/build.dart`) hands the library of the target to the Dart build as the code asset `package:fiber_opaldb_dart/native` once its bytes match its manifest. It refuses a library that doesn't match, a target with no library, and an app that supports an iOS older than 15 or an Android older than API 24. `dart run`, `dart test`, `dart build` and Flutter run it: no Rust, no C compiler.
* For the developers of the engine, `hooks.user_defines.fiber_opaldb_dart.source_build: true` (with `core_path`, `../core` by default) builds the engine from a clone of `fiber_opaldb_core` instead. `tool/dev_setup.sh` clones the two repositories side by side.
* `tool/prebuilt_check.dart` checks the delivered libraries against their manifests and against what each system asks of them. The CI runs it, the tests of the hook on Linux x64 and arm64, macOS and Windows, and the whole suite on the native engine on Linux and macOS (`OPALDB_ENGINE=native dart test -P native`).
* `doc/guide.md`, the guide of opaldb, comes with the package, with a section on the engine.

### Fixes

* The engine takes its write lock on Windows. The engine of `fiber_opaldb` 3.1.0 opened the lock file to append only, a handle that `LockFileEx` refuses, so every write of a tree on Windows failed with `The lock of this file could not be taken`. The lock file is now opened to read and write, never truncated, and the libraries of every target were built again from the fixed commit of `fiber_opaldb_core`. The paths of the Android NDK are also built with the separators of the system, on Windows too.

### Changes

* The code asset of the engine is `package:fiber_opaldb_dart/native`, which the bindings name. It was `package:fiber_opaldb/native`, which only `fiber_opaldb` provided.
* The `StateError` of a missing library stays, but no program built by `dart run`, `dart test`, `dart build` or Flutter reaches it any more. It only shows in a build that skips the build hooks, and its message now says how to build rather than which package to add.
* The libraries of every target were built from commit 1bbb915 of `fiber_opaldb_core`, with the folders of the build machine remapped, so that no library holds a local path.
* Depends on `hooks` and `code_assets`, at their latest versions.

### Migration

* A project that depended on `fiber_opaldb` depends on `fiber_opaldb_dart` `^3.2.1` instead, imports `package:fiber_opaldb_dart/fiber_opaldb_dart.dart`, and runs `dart run build_runner build`, so that the generated code imports it too. `dart run fiber_opaldb:repair` and `sweep` become `dart run fiber_opaldb_dart:repair` and `sweep`, and the user-define `fiber_opaldb: source_build` becomes `fiber_opaldb_dart: source_build`.

## 3.1.0

### Features

* `OdbTreeFile.delete(path)` removes a tree file, every section of it, with what opaldb keeps around it: its line in the `.gitattributes` of its folder, every other line kept in its order and the file removed once empty, and the state of the clone, the lock, the epochs and the plain bytes of the assets, in the git folder or the cache folder. It throws the new `OdbDeleteRefused` while a tree on the file is open in the program, and waits for a write of another program to end. A file removed by hand still has its line and its state removed.
* Every write checks the line of a tree file in `.gitattributes`, and the `.gitignore` and `.gitattributes` of `.nodes/` and `.assets/` of a folder tree, and puts back what a person, a checkout or a tool removed while the tree was open; before, they were written at the first write of the session only. A write that finds them in place costs one `stat` each and writes nothing: `.gitattributes` is read again only when its time of change or its size moved. A tree file outside of a git work tree still gets no line.

### Fixes

* The line of a tree file whose name holds a space, a quote or a backslash, which git reads quoted (`"/my shop.library" merge=union text eol=lf`), is found again: the check split the line at its spaces, never matched the quoted pattern, and added the line once more at every session.

## 3.0.1

### Fixes

* A Flutter app that draws SVG resolves with opaldb again. 3.0.0 asked for `xml` 7.4.0 or later, while `flutter_svg` reaches `vector_graphics_compiler` 1.3.10, which takes `xml` up to 7.2.0 only, so the two could not share a lock. `xml` is back at `^7.0.1`, as in 2.1.0; nothing reads an API of 7.4.
* The test of a large asset packs under the most ratio on every engine. Its content repeated so often that zstd packed it past `mostRatio`, and the native engine, rightly, kept it raw, while the test engine packed it. The content is now seeded noise that packs about two to one with either.

## 3.0.0

The API follows the naming guide of Fiber: a collection of a tree is read and written through a selector and an operation, and what decrypts a sealed value is named `unseal`.

### Breaking changes

* `FilesOdb` and `FoldersOdb` select what they work on. `key(k)` gives one entry: the `FileOdb` of a file, or the tree of a folder. `all` and `keys([...])` give a `FileSelection` or a `FolderSelection`, which reads with `get()` (and `getSync()` for files), follows with `value` and `stream`, and removes with `delete()`. A selection of keys keeps the order of the list and leaves out the keys with nothing on disk. The files on disk, their paths and their bytes do not change, and a folder declared by a method, `Member member(String key)`, is still the tree `members.key(key)` gives.
  *Migration:* rename the calls as the table says.
* A tree is built by the static `initialize` of its class, which gives it its folder and hands it over ready: `final library = await Library.initialize(path: 'my.library', privateKey: key)`. A tree has no constructor and no `isInitialized` any more, since one never exists without its folder. A root declares `static const initialize = $Library.initialize;` in place of `factory Library() = $Library;`, and the builder refuses the old form with that sentence.
  *Migration:* replace `Library()` then `initialize(...)` by `await Library.initialize(...)`, drop the reads of `isInitialized`, and catch `OdbKeyRefusedError` where `initialize` answered `false`.
* A private key the tree refuses, the key of a pair its ring does not hold, a text that is no key, or the key a later rotation replaced, throws an `OdbKeyRefusedError` in place of answering `false`. The tree it would have been is disposed, and nothing changes in the folder but what a replaced key lets it seal again under the current key, as before.
* The code follows the rules of fiber_lint 2.0.2, which the package now runs with no `ignore`: a function with two parameters or more takes them named, a boolean reads as a question, `is…`, a list operation on a field is `append` rather than `addAll`, and a value is never a record. The generated code calls the new names.
  *Migration:* rename the calls as the table says, then run `dart run build_runner build` so the generated code follows.
* `OdbExists` implements `OdbLive<bool>`, a value read now (`value`) and followed (`stream`), and `OdbFlag` is removed with `isInitialized`.
* What decrypts a sealed value is named `unseal`, as the rule `no_open_word` of fiber_lint asks. The generated code calls the new names.
  *Migration:* rename the calls as the table says, then run `dart run build_runner build` so the generated code follows. The members of the engine behind them, which no caller reaches, are renamed the same way.

| Before | After |
| --- | --- |
| `files[key]` (`FilesOdb`) | `files.key(key)` |
| `files.keys` | `files.all.keys` |
| `files.getSync()`, `files.get()` | `files.all.getSync()`, `files.all.get()` |
| `files.value`, `files.stream` | `files.all.value`, `files.all.stream` |
| `files.remove(key)` | `files.keys([key]).delete()` |
| none | `files.all.delete()`, `files.keys([...]).getSync()` and the other operations of a `FileSelection` |
| `folders[key]` (`FoldersOdb`) | `folders.key(key)` |
| `folders.keys` | `folders.all.get()` |
| `folders.value`, `folders.stream` | `folders.all.value`, `folders.all.stream` |
| `folders.remove(key)` | `folders.keys([key]).delete()` |
| none | `folders.all.delete()`, `folders.keys([...]).get()` |
| `openText(sealed, privateKey:, binding:)` | `unsealText(sealed, privateKey:, binding:)` |
| `openSealed(field, value:)` (generated code) | `unsealField(field, value:)` |
| `OdbFileCodec.openSealed(model, open:)` | `OdbFileCodec.unsealPlaces(model, unseal:)` |
| `openSealedPlaces(type, model:, path:, open:)` | `unsealPlacesOf(type, model:, path:, unseal:)` |
| `OdbSealedPlace.open`, its argument `open:` | `OdbSealedPlace.unseal`, `unseal:` |
| `SealedValue.openWith(value)` | `SealedValue.unsealWith(value)` |
| `SealedValue.isOpen` | `SealedValue.isUnsealed` |
| `SealedValue.openValue` | `SealedValue.unsealedValue` |
| `Library()`, then `library.initialize(path: ...)` | `await Library.initialize(path: ...)` |
| `factory Library() = $Library;` (the root of a tree) | `static const initialize = $Library.initialize;` |
| `initialize` answers `false` for a refused key | `initialize` throws `OdbKeyRefusedError` |
| `<Tree>.isInitialized`, `OdbTreeSlot.isInitialized`, `OdbFlag` | removed: a tree exists ready |
| `OdbTreeSlot.initialize` answers `Future<bool>` | `Future<void>`, once per slot |
| `OdbCrypto.initialize(privateKey:)` | `OdbCrypto.hold(privateKey:)`, internal: `initialize` of the tree calls it |
| `FileOdb.exists`, `MapOdbEntry.exists`, `NodeSource.exists` | `isExisting` |
| `OdbNewFile.needsSeal`, `OdbTreeWrite.needsSeal` | `isSealNeeded` |
| `OdbModelType(holdsSealed: ...)`, `.holdsSealed` | `isHoldingSealed` |
| `hasValue`, `hasSource`, `merges` | `isHoldingValue`, `isSourced`, `isMerging` |
| `JournalChanges.bySystem`, `.dropsEvents` | `isBySystem`, `isDroppingEvents` |
| `ListOdb.addAllModels(Iterable)` | `ListOdb.appendModels(List)` |
| `list.addAll(entries)` (`ListOdbEdit`) | `list.append(entries)`, a `List` |
| `ListOdb.readAll(entries)` (generated code) | `ListOdb.hold(entries)` |
| `BoolOdb(true)`, `BoolOdb.optional(true)` | `BoolOdb(isOn: true)`, `BoolOdb.optional(isOn: true)` |
| `list.insert(index, entry: entry)`, of a model or of a description | `list.insert(index: index, entry: entry)` |
| `OdbAsset.bytes(bytes, name: ...)`, `OdbAsset.file(file)` | `OdbAsset.bytes(bytes: bytes, name: ...)`, `OdbAsset.file(file: file)` |
| `unsealText(sealed, privateKey:, binding:)`, `sealText(clear, ...)` | `unsealText(sealed: ..., ...)`, `sealText(clear: ..., ...)` |
| `OdbTreeRoot(folder, ...)`, `liveOf(stamp, build:)`, `unknownFiles(layout, path:)`, `migrate(migrations, ...)` | `OdbTreeRoot(folder: ...)`, `liveOf(stamp: ..., build:)`, `unknownFiles(layout: ..., path:)`, `migrate(migrations: ...)` |
| `FilesOdb(folder, ...)`, `FoldersOdb(folder, ...)`, `FileOdb(folder, ...)`, `OdbExists(folder)`, `LiveFiles(stamp, build:)` | the same with `folder:` and `stamp:` named |
| `OdbTreeCrypto(keys, files:)`, `OdbTreeCrypto.rotate(privateKey: k)`, `.restore(privateKey: k)` | `OdbTreeCrypto(keys: ..., files:)`, `.rotate(k)`, `.restore(k)` |
| `OdbLayoutFile(path, model:)`, `OdbNewFile(node, model:)`, `OdbFileContent(value, build:)` | `OdbLayoutFile(path: ..., model:)`, `OdbNewFile(node: ..., model:)`, `OdbFileContent(value: ..., build:)` |
| `OdbDisposedError(tree, folder:)`, `OdbGitConflict(folder, ...)`, `OdbSweepRefused(folder, ...)`, `OdbSaveFailed(error, ...)` | the first argument named: `tree:`, `folder:`, `error:` |
| `OdbQuery(index, ...)`, `OdbRows.valueOf(path, ...)`, `keysBetween(path, ...)`, `OdbCondition.isMetIn(rows, ...)`, `compareIn(rows, ...)` | the first argument named: `index:`, `path:`, `rows:` |
| `OdbValueCodec.formatIn(value, ...)`, `readElement(attribute, ...)`, `OdbEnumCodec(values, names:)` | `formatIn(value: ...)`, `readElement(attribute: ...)`, `OdbEnumCodec(values: ..., names:)` |
| `OdbTreeFile.fromFolder(folder, ...)`, `exportFiles(files, ...)`, `folderAt(folder, ...)`, `checkNewTreeKey(key, ...)` | the first argument named: `folder:`, `files:`, `key:` |
| generated-code helpers `readXmlModel(type, ...)`, `readKind`, `writeKind`, `registerContent`, `put(key, ...)`, `live(onEdited, ...)`, `requireAttribute`, `requireChild`, `childrenNamed`, `textElement`, `renamed`, `requireValue`, `sealedTextOf`, `readSealed`, `unsealField`, `OdbFileCodec.read`, `diff`, `flatten`, `rebase`, `refresh`, `unsealPlaces`, `SealedValue.copyOf`, `readAs`, `readSealed`, `ListOdb.indexOf`, `keepReached`, `rebase`, `MapOdb.readFrom` | the same, every argument named |
| extensions `ListOdbEdit`, `MapOdbEdit`, `MapOdbEntrySet`, `ObjectOdbSet`, `OptionalObjectOdbSet`, `OdbFieldMarks`, `OdbListMarks`, `OdbMapMarks`, `OdbCryptoRotation` | the same name ending in `Extension`, with the same members |

### Fixes

* A journal whose last save a crash left as zeros now reads in every case. The reader looks for a batch after a batch that does not match, to tell a journal changed on the disk from the tail of a crash, and took a batch of no byte for one: the checksum of nothing is 0, as zeros read, so the head of the cut save, when its checksum ended with the byte that opens a batch, read as a batch after it, and the journal was refused as changed on the disk. An empty batch is never taken for a batch after now, since no writer appends one.
* A live model no longer goes back for a moment while git writes the journals in a pull, a checkout or a reset. Git writes again each journal it changes, so one it is writing reads empty or cut short, and a tree read it as a rewind: the operations of that writer went from every document until the next change of the journals. A journal that went back is now left unread while git holds the index of its work tree, for at most five seconds, and read once git lets go of it.

## 2.1.0

* A tree can declare a folder per key by a getter, `FoldersOdb<Wing> get wings`, as well as by a method, `Wing wing(String key)`. The getter reaches a folder with `wings['east']` and lists them with `wings.keys`; both forms keep the folders at `wings/<key>/` with the same files and the same layout, and read what the other wrote, so a tree moves from one to the other with no migration. The name of the getter ends with `s`, and each folder is named by the name without it, `{wing}` in the layout.

## 2.0.0

* Renames the members and types named after a watch or a close, as the naming rules of Fiber ask: a value that follows files is live (`liveOf`, `LiveFiles`), and the teardown of a tree is `dispose`, so it pairs with `initialize`. `initialize` keeps its shape: it returns `Future<bool>`, `false` for a private key the ring of the tree does not hold, and `isInitialized` stays an `OdbFlag`. A disposed tree cannot be initialized again, and its `initialize` throws an `OdbDisposedError`.
* The generated library starts with `// GENERATED CODE - DO NOT MODIFY BY HAND` and `// ignore_for_file: type=lint`, after the license of the option `header`, and holds no other `ignore`. The content of a tree with one part no longer carries `// ignore: use_setters_to_change_properties`, and a tree library that exports its generated library no longer gets the import of the generated library of another tree, which it gave back already (`// ignore: unnecessary_import` before).
* The generated tree keeps its live value in `_live`, read through `liveOf`, and its extension gives `dispose()` and `isDisposed` in place of `close()` and `isClosed`. A member of a tree can no longer be named `dispose`, and can now be named `close`.
* A test checks that the code the builder writes for the tests and the example holds no word of the watch family, no `close`, no `open` of setup and no member named after its scope, and no `ignore` but the one of its header.
* `xml` is written `^7.0.1`, the same versions as `>=7.0.1 <8.0.0`.

| Removed | Replacement |
| --- | --- |
| `OdbTreeRoot.watchOf(stamp, build:)` | `OdbTreeRoot.liveOf(stamp, build:)` |
| `FileWatch` (`package:fiber_opaldb_dart/fiber_opaldb_dart.dart`) | `LiveFiles` |
| `FileWatch.close(refusal)`, `FileWatch.isClosed` | `LiveFiles.dispose(refusal)`, `LiveFiles.isDisposed` |
| `OdbTreeRoot.close()`, `OdbTreeRoot.isClosed` | `OdbTreeRoot.dispose()`, `OdbTreeRoot.isDisposed` |
| `OdbTreeRoot.onClose(release)` | `OdbTreeRoot.onDispose(release)` |
| `OdbTreeRoot.requireOpen()` | `OdbTreeRoot.requireNotDisposed()` |
| `OdbTreeSlot.close()`, `OdbTreeSlot.isClosed` | `OdbTreeSlot.dispose()`, `OdbTreeSlot.isDisposed` |
| `OdbFlag.close()` | `OdbFlag.dispose()` |
| `OdbExists.close(refusal)` | `OdbExists.dispose(refusal)` |
| `OdbAutosave.close(refusal)` | `OdbAutosave.dispose(refusal)` |
| `OdbClosedError` | `OdbDisposedError` |
| generated `<Tree>.close()`, `<Tree>.isClosed` | generated `<Tree>.dispose()`, `<Tree>.isDisposed` |
| generated private `_watch` of a tree | generated private `_live` |

## 1.1.2

* Generates closures whose parameters are inferred, `holderOf: (model) => model.title`, so that the generated code analyzes without a warning under `avoid_types_on_closure_parameters`.

## 1.1.1

* Accepts `xml` from 7.0.1 (`>=7.0.1 <8.0.0`) and not only 7.2: `vector_graphics_compiler`, which Flutter apps get through `flutter_svg`, holds `xml` at 7.0.1 or lower, so an app with both packages could not resolve 1.1.0.

## 1.1.0

* Requires Dart 3.14, which the latest `xml` (7.2.0) asks for, and the latest `analyzer` (14.8.0, now that `build_runner` 2.17.2 runs with it), `crypto`, `dart_style`, `glob` and `xml`.
* Generates trees that keep their folder in a field named apart from the `folder` argument of their constructor, so that the generated code analyzes without an issue under `prefer_initializing_formals` of Dart 3.14, on every language version of the package that holds it.

## 1.0.0

* Adds `@OpalDB`, which declares a tree of files and folders kept in per-writer journals, and the builder that generates its code with `dart run build_runner build`; that code calls only the public API of `fiber_opaldb_dart`, so the package that holds it analyzes without a warning.
* Takes at most one positional argument in every function, method and constructor of the API, and in the code the builder generates: what follows the first argument is named, `books.insert(0, entry: ...)`, `write.file(tree.bookstore, model: store)`, so that a call says what it passes; a comparator keeps its two positional arguments, as `List.sort` takes them.
* Adds the fields a model holds its values in: `StringOdb`, `IntOdb`, `ObjectOdb`, `ListOdb`, `MapOdb`, `AssetOdb` and the others, written as elements, as attributes with `.attribute()` or sealed with `.sealed()`, a required field and an optional one reading alike whether it holds a value or a model; a value is written by an `OdbValueCodec`, a sealed family the engine handles by an exhaustive `switch`, an enum by an `OdbEnumCodec` of its values; the public keys of a tree that seals are a ring, one file per key in `.opaldb/keys/`, so that two rotations made at once on two clones merge, and `initialize` given a key a later rotation replaced seals what it opens under the current key, or brings back a key a revert of its rotation took out of the ring.
* Adds the evolution of models: `.renamedFrom(...)`, `.named(...)`, `.entriesNamed(...)`, `OdbNames` and `OdbEnumNames` keep data written under earlier names readable, a required field reads its default from older data, and `OdbMigration` changes the data of a tree once, at a version older programs no longer write.
* Adds `exportXml`, which writes a tree, a folder or a file as XML, and `odbEntityMapping`, with which every XML opaldb writes escapes a carriage return of a text as `&#xD;`, so that it reads back the same with every version of `package:xml`.
* Adds the merge of the changes of several writers, the folder shared through git: each clone writes journals of its own, a tree follows what git does to its folder while it is open, a save whose lock file `git clean -fdx` removed while it was held locks it again or writes nothing, two clones creating the same file keep what both wrote, field by field down to the models of its object fields, `dart run fiber_opaldb_dart:repair` resolves the conflict of a folder copied with its local state, and a `git revert` of any commit is finished by the repair when git stops on a journal: the journals stay as the branch holds them and a journal of its own takes the commit back, field by field, as does a merge with a branch that took bytes of a journal back.
* Adds the queries of a `FilesOdb`, typed by the fields of its model: `where`, `orderBy`, `offset` and `limit`, conditions joined by `&`, `|` and `.not`, and `keys`, `getSync`, `get`, `value` and `stream`, evaluated over the merged journals with indexes kept in memory only, built again after a compaction or a rewind of git; the generator writes `$<Model>Fields` and `$<Model>Queries` for each model.
* Adds `transaction`, whose body writes any number of files as one batch of the journal, read whole or not at all by a reader, after a crash or through git; its reads see its own writes, a body that throws writes nothing and reads every live model again, and what other writers bring meanwhile is read once it is written.
* Adds `close`, which saves what waits, then ends every stream of a tree and lets go of the watch of its journals and of what it read; a tree used after it closed throws an `OdbClosedError`.
* Adds the assets of a tree, named by their SHA-256 and stored with their previews and compressed forms; opaldb never removes one on its own, `OdbAssets.sweep` and `dart run fiber_opaldb_dart:sweep` remove those no branch, tag, remote ref, stash or worktree names, and a file a clone still names comes back from the history of git when it is read, or with `OdbAssets.restore`.
* Declares the native engine of opaldb, written in Rust, through `dart:ffi` without holding it: its functions name the code asset `package:fiber_opaldb/native`, which the package `fiber_opaldb` provides with its build hook, prebuilt for macOS, Linux, Windows, iOS and Android and checked by SHA-256. Without it, the first call to the engine throws a `StateError` that says which package to add. The tests run on an engine written in Dart, those that need the native one tagged `engine`.
* Adds `OdbStorage.file()`, a sealed family with `OdbStorage.folder()` (`OdbFileStorage` and `OdbFolderStorage`, told apart by a `switch`), which keeps a tree, or several trees in sections, in one file of checksummed lines that git merges with `merge=union` without a conflict or any setup: a line cut short or changed is left out and reported by `OdbTreeFile.inspect`, a transaction is one line, the state of each clone lives in its git folder or in the cache folder of the system, and the first write in a repository adds the line of the file to `.gitattributes`; a section that grew is compacted in place without forgetting a removal, so that git merges a compaction with the writes of another clone, and the file stays small. `OdbRepair.run` and `dart run fiber_opaldb_dart:repair` repair a tree file: they finish `git revert --no-commit` of any commit, resolve the conflict of a clone that merged the file without `merge=union` by keeping the lines of both sides, and take out torn lines and committed marks of a conflict. The assets of a tree file live in the file, as lines named by their SHA-256 that every clone reads, kept once, up to `OdbTreeFile.assetLimit` each; `OdbAssets.sweep` and `OdbAssets.restore` take them out and bring them back from git. `OdbTreeFile.fromFolder` copies a folder tree into a section of a tree file, its documents with their stamps, its keys and its assets, so that the copies two clones make merge with no conflict. Outside of git the state of a clone lives in the cache folder of the system, that of the app on Android, or under `OdbTreeFile.stateRoot`.
* Accepts every `analyzer` 14 from 14.4 to 14.7, so that the package resolves beside packages that require `analyzer` ^14.7; `analyzer` 14.8 breaks the resolver of `build_runner` 2.17.1.
* Adds the option `library` of the builder, the library the generated code imports the API from, `package:fiber_opaldb_dart/fiber_opaldb_dart.dart` by default.
