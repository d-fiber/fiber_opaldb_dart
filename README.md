# opaldb

Dart classes written to XML and read back by code that build_runner generates, and the tree of XML files a project keeps them in.

A tree lives in a folder of plain XML files that a person can read, diff and commit. Several people can change the same tree at once: each writer keeps a journal of its changes, and opaldb merges them, whether the folder is shared through git, a synced folder or a relay. A value can be sealed in its file, and the files a tree holds, such as images, are stored once under their SHA-256.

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

`dart run build_runner build` writes `shop.g.dart`. `books` is then a folder `books/` with one file `<key>.xml` per book, read with `get`, followed with `stream` and written with `save` or `update`.

## Setup

Install Rust and a C compiler. The version of Rust the native engine needs is written in `native/rust-toolchain.toml`. The first `dart run` or `dart test` builds the engine.

## Examples

- `example/main.dart` keeps a library of books in a folder, with a sealed value.
- `example/design/main.dart` keeps a design file, with its styles, components and pages, changed by two designers at once.
