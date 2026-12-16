# fiber_opaldb_dart

[![CI](https://github.com/d-fiber/fiber_opaldb_dart/actions/workflows/ci.yml/badge.svg)](https://github.com/d-fiber/fiber_opaldb_dart/actions/workflows/ci.yml)

The API of opaldb, a local database for Dart: plain classes kept in a tree of files, read and written by code that build_runner generates.

A tree lives in a folder. Each writer keeps its changes in a binary journal of its own, so saving one book of a million writes that book alone, and several people share the folder through git without a conflict to solve: opaldb merges the journals of every writer. XML is the readable form of a model, values can be sealed, and files such as images are stored once under their SHA-256. A tree can also live in one file of checksummed lines that git merges with `merge=union`.

This package holds the API, the types, the builder and the declarations of `dart:ffi` of the native engine, but not the engine itself: a program calls it through the code asset `package:fiber_opaldb/native`, which the package `fiber_opaldb` of the Fiber team provides with its build hook. Without it, the first call to the engine throws a `StateError` that says so. It runs on the Dart VM, not in a browser.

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
  factory Shop() = $Shop;

  FilesOdb<Book> get books;
}
```

`dart run build_runner build` writes `shop.g.dart`. `books` then holds one file per book, read with `get`, followed with `stream`, written with `save` or `update`, and queried with `where`, `orderBy` and `limit`, typed by the fields of the model. `transaction` writes any number of files at once, and `exportXml` writes a tree as XML files. See [`example/main.dart`](https://github.com/d-fiber/fiber_opaldb_dart/blob/main/example/main.dart) for a library of books, members and sealed loans.

The builder writes the import of `package:fiber_opaldb_dart/fiber_opaldb_dart.dart` in the generated code; its option `library` names another library that exports this API.

The changes are in [CHANGELOG.md](https://github.com/d-fiber/fiber_opaldb_dart/blob/main/CHANGELOG.md).
