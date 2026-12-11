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

import 'package:opaldb/src/fields/collections/list_odb.dart';
import 'package:opaldb/src/fields/values/field_marks.dart';
import 'package:opaldb/src/fields/values/object_odb.dart';
import 'package:opaldb/src/fields/values/value_odb.dart';
import 'package:opaldb/src/tree/file_odb.dart';
import 'package:opaldb/src/tree/files_odb.dart';
import 'package:opaldb/src/tree/folders_odb.dart';

/// Marks the root of a tree of a project's files: which file or folder
/// holds which model. It is the only annotation of `opaldb`.
///
/// A project kept as a tree of files reads, follows and writes each of
/// them the same way, and declaring the tree once keeps its shape, and the
/// shape of every model it holds, in one place. Each abstract member names a
/// part of the tree, its path coming from the member's name: the path of a
/// file within the journals of the tree, and where `exportXml` writes it:
///
/// | The member | The part | Its path |
/// | --- | --- | --- |
/// | `FileOdb<M> get name` | one file, a [FileOdb] | `name.xml` |
/// | `Folder get name` | a folder with its own tree | `name/` |
/// | `FilesOdb<M> get name` | one file per key, a [FilesOdb] | `name/{key}.xml` |
/// | `Folder name(String key)` | one folder per key, each with its own tree | `names/<key>/` |
///
/// A `Folder` is a plain abstract class that declares its members the same
/// way, without annotation or constructor; a class held from another library
/// is an `abstract interface class`, which the generated code may implement.
/// Only the root is marked: a folder class marked so is refused.
///
/// The models need no annotation either. `dart run build_runner build` finds
/// every class the tree holds, the model of each file and every class those
/// hold through an [ObjectOdb], a [ListOdb] or a `MapOdb`, wherever they are
/// declared, and writes all of them into `<library>.g.dart`, a library of
/// its own beside the root, which imports every library it names and which
/// the library of the root imports and exports:
/// for each model its descriptor, `read<Model>(XmlElement)`, the extension
/// `$<Model>Odb` that adds `toXml()`, and the description `<Model>Of`. A
/// model is a class built by its unnamed constructor without arguments,
/// whose fields hold their values in an object changed in place, a
/// [ValueOdb] such as [StringOdb], an [ObjectOdb], an [OptionalOdb], a
/// [ListOdb] or a `MapOdb`; any other field is left out of the file. A class
/// with its own `fromXml` and `toXml()` is read and written by them.
///
/// Every name comes from the code. A field is a child element named after
/// it, or an attribute named after it when its initializer ends in
/// `.attribute()` ([OdbFieldMarks]), and its value stays sealed in the file
/// when it ends in `.sealed()`. The root element of a file is the class
/// name with its first letter lowered (`Bookstore` gives `<bookstore>`); a
/// [ListOdb] is an element named after the field that holds one element
/// per entry, named after the class of the entries lowered, or after the
/// field in the singular for values (`tags` gives `<tags><tag>a</tag></tags>`).
///
/// It also holds `$<Class>`, the class that implements the root, which its
/// factory names, and the one of each folder class it reaches, and for each
/// of them an extension
/// `$<Class>Tree` that adds the [FoldersOdb] of each folder per key
/// (`members` for `member`), `isExists`, `layout`, every file of the whole
/// tree, `create`, which writes every file of the tree at once from the
/// descriptions it is given, shaped as the tree (`<Model>Of` for a file,
/// `<Folder>Of` for a folder), and `check`, which names the files of the
/// folder no part of the tree reads. A model or a folder class two trees
/// of two libraries reach is written once, by the first of them, the trees
/// of `lib/` first; the other imports it and exports its names, so a
/// library that imports both trees sees each name once.
///
/// A field is built where it is declared, by its class then its marks, so
/// that the generator reads them: a field built by a function or by the
/// constructor stops the build, rather than losing its marks.
///
/// The root is built without a folder and gets one by `initialize`, with
/// the private key of its sealed fields; until then every read and write
/// refuses, and `isInitialized` tells it as a value and a stream. Its folder
/// may not exist after that: only `create` makes it, and `isExists` tells
/// it. Each class also gets `<Class>Content`, the models of its whole tree
/// read at once, live: a change made in place is saved by itself.
///
/// ```dart
/// final class Bookstore {
///   final name = StringOdb.optional().attribute(); // <bookstore name="...">
///   final books = ListOdb<Book>(); // <books><book>...</book></books>
/// }
///
/// @OpalDB()
/// abstract interface class Library {
///   factory Library() = $Library;
///
///   FileOdb<Bookstore> get bookstore; // bookstore.xml
///
///   Shelves get shelves; // shelves/
///
///   Member member(String key); // members/<key>/
/// }
///
/// final library = Library();
/// if (!library.isInitialized.value) {
///   await library.initialize(path: 'my.library', privateKey: key);
/// }
/// if (!library.isExists.value) {
///   await library.create(bookstore: const BookstoreOf(name: 'Downtown'));
/// }
/// final content = await library.get();
/// content.bookstore.value.name.set('Uptown'); // saved by itself
/// readBookstore(content.bookstore.value.toXml()); // a copy, read back
/// ```
final class OpalDB {
  /// Marks the class.
  const OpalDB();
}
