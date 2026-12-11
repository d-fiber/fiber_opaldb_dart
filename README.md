# opaldb

A local database for Dart: plain classes kept in a tree of files, read and written by code that build_runner generates.

A tree lives in a folder, but its files are not on the disk one by one: each writer keeps its changes in a binary journal of its own under `.nodes/`, and opaldb reads every file of the tree from these journals, so that saving one book of a million writes that book alone. XML is the readable form of a model, which `toXml()` writes and `read<Model>` reads, and what `exportXml` writes when a person wants to read, diff or commit the tree; the tree never reads an export back. Several people can change the same tree at once: opaldb merges their journals, whether the folder is shared through git, a synced folder or a relay. A value can be sealed in its file, and the files a tree holds, such as images, are stored once under their SHA-256 in `.assets/`.

opaldb runs on the Dart VM, in a command-line tool, a server or a desktop app. It does not run in a browser. Its native engine, written in Rust, comes already compiled with the package, so a project that depends on opaldb installs nothing else.

```dart
import 'package:opaldb/opaldb.dart';

import 'shop.g.dart';

export 'shop.g.dart';

final class Book {
  final title = StringOdb();

  final authors = ListOdb<String>();
}

@OpalDB()
abstract interface class Shop {
  factory Shop() = $Shop;

  FilesOdb<Book> get books;
}
```

`dart run build_runner build` writes `shop.g.dart`. `books` then holds one file per book, `books/<key>.xml` in the tree, read with `get`, followed with `stream` and written with `save` or `update`; `exportXml` writes them as XML files under a folder of your choice.

## Changing a model

Data written by an older version of your models keeps reading, and an older program that still opens the same folder keeps working:

- Rename a field and say what it was called: `final writer = StringOdb().renamedFrom('author');`. The journals keep the value under its first name, so nothing is lost and older programs still read it; the XML export uses the new name.
- Give a field an XML name of its own with `.named('class')`, and the entries of a list theirs with `.entriesNamed('status')`.
- Rename a class with a constant: `static const names = OdbNames(renamedFrom: ['tome']);`, and the values of an enum with `OdbEnumNames`, which also picks the value of a text it does not know.
- Add a required field with a default, `final pages = IntOdb(100);`: data that lacks it reads the default.
- For anything else, such as a field that changes type or splits in two, give `initialize` a migration. It runs once on the whole tree, and its changes are written at once with the new version of the data. A program older than that version still reads the tree, and refuses to write it.

```dart
await shop.initialize(
  path: 'my.shop',
  migrations: [
    OdbMigration(
      version: 1,
      migrate: (OdbMigrating<ShopContent> migrating) {
        for (final key in shop.books.keys) {
          final book = migrating.content.books(key).value!;
          final size = migrating.stored(book).valueOf('size');
          if (size is String) book.pages.set(int.parse(size));
        }
      },
    ),
  ],
);
```

## Requirements

Dart 3.11 or later, and nothing else: no Rust, no C compiler. The package holds its engine already compiled for every desktop:

| System | Architectures |
| --- | --- |
| macOS | arm64, x64 |
| Linux (glibc 2.28 or later: Debian 10, Ubuntu 20.04, RHEL 8 and later) | x64, arm64 |
| Windows | x64, arm64 |

The build hook of opaldb hands Dart the library of the machine it builds for, after checking it against the SHA-256 recorded next to it; a library that does not match is refused, not loaded. Android and iOS are not supported yet.

## Building the engine from its sources

Only the contributors of opaldb need this. Building the engine needs Rust, installed with [rustup](https://rustup.rs), which picks the version written in `native/rust-toolchain.toml`, and a C compiler (the Xcode Command Line Tools on macOS, gcc or clang on Linux, the Visual Studio Build Tools on Windows).

The `pubspec.yaml` of this repository asks the hook for a build from the sources, so `dart run` and `dart test` here always test the engine of `native/`:

```yaml
hooks:
  user_defines:
    opaldb:
      source_build: true
```

A project that depends on opaldb can write the same in its own `pubspec.yaml` to build the engine itself. The hook also builds from the sources for a system no library is prebuilt for, and says what to install when cargo is missing.

The prebuilt libraries live in `native/prebuilt/<system>-<architecture>/`, each with a `manifest.json` that records its SHA-256 and the digest of the sources it was built from. After a change under `native/`, build them again:

```sh
dart run tool/prebuilt.dart build macos-arm64 macos-x64    # on a Mac
dart run tool/prebuilt.dart build linux-x64 linux-arm64 windows-x64 windows-arm64
dart run tool/prebuilt.dart check
```

Linux is built with [cargo-zigbuild](https://github.com/rust-cross/cargo-zigbuild), so that the library loads on old glibc versions, and Windows too when built from another system; both need `zig` and `cargo-zigbuild` on the path. The `prebuilt` workflow builds every target on its own system and commits the libraries. `check`, which runs on every pull request and in `dart test`, fails while a library was built from other sources than those of `native/`.

## Examples

- `example/main.dart` keeps a library of books in a folder, with a sealed value.
- `example/design/main.dart` keeps a design file, with its styles, components and pages, changed by two designers at once.
