# opaldb

A local database for Dart: plain classes kept in a tree of files, read and written by code that build_runner generates.

A tree lives in a folder, but its files are not on the disk one by one: each writer keeps its changes in a binary journal of its own under `.nodes/`, and opaldb reads every file of the tree from these journals, so that saving one book of a million writes that book alone. XML is the readable form of a model, which `toXml()` writes and `read<Model>` reads, and what `exportXml` writes when a person wants to read, diff or commit the tree; the tree never reads an export back. Several people can change the same tree at once: opaldb merges their journals, whether the folder is shared through git, a synced folder or a relay. A value can be sealed in its file, and the files a tree holds, such as images, are stored once under their SHA-256 in `.assets/`.

opaldb runs on the Dart VM, in a command-line tool, a server or a desktop app. It does not run in a browser: its native engine, written in Rust, is built by a build hook, which needs Rust and a C compiler on the machine.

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

## Setup

Install Rust and a C compiler. The version of Rust the native engine needs is written in `native/rust-toolchain.toml`. The first `dart run` or `dart test` builds the engine.

## Examples

- `example/main.dart` keeps a library of books in a folder, with a sealed value.
- `example/design/main.dart` keeps a design file, with its styles, components and pages, changed by two designers at once.
