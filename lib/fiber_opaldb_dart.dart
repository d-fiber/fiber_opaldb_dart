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

/// A local database for Dart: plain classes kept in a tree of files, read
/// and written by code that build_runner generates.
///
/// A tree lives in a folder, where each writer keeps its changes in a binary
/// journal of its own under `.nodes/`, and every file of the tree is read
/// from these journals. XML is the readable form of a model, which `toXml()`
/// writes and `read<Model>` reads, and what `exportXml` writes when a person
/// wants to read, diff or commit the tree.
///
/// A class marked `OpalDB` declares a tree of files and folders, each
/// named after its member: a `FileOdb` per file, a class per folder, a
/// `FilesOdb` per file per key, and a method per folder per key, read with
/// `get`, followed with `stream` and written with `save` or `update`. It is
/// the only annotation: `dart run build_runner build` finds every model the
/// tree holds and writes all of them into `<library>.g.dart`, which the
/// library of the tree imports and exports.
///
/// A model is a plain class whose fields hold their values in objects
/// changed in place, `StringOdb`, `IntOdb`, `ObjectOdb`, `ListOdb`, `MapOdb`
/// and the others; a field is a child element unless its initializer ends
/// in `.attribute()`, and its value stays sealed in the file when it ends in
/// `.sealed()`.
///
/// A `FilesOdb` of a model answers queries typed by its fields, which the
/// generated code gives:
/// `shop.books.where((book) => book.title.text.startsWith('A')).limit(10)`.
///
/// The library also exports the classes of `package:xml` the generated code
/// names, so a model file imports this library alone.
///
/// ```dart
/// import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';
///
/// import 'shop.g.dart';
///
/// export 'shop.g.dart';
///
/// final class Book {
///   final title = ObjectOdb<Title>();
///
///   final authors = ListOdb<String>();
/// }
///
/// final class Title {
///   final style = StringOdb.optional().attribute();
///
///   final text = StringOdb(); // <title style="..."><text>...</text></title>
/// }
///
/// @OpalDB()
/// abstract interface class Shop {
///   static const initialize = $Shop.initialize;
///
///   FilesOdb<Book> get books; // books/<key>.xml
/// }
/// ```
library;

export 'package:xml/xml.dart' show XmlAttribute, XmlDocument, XmlElement, XmlName, XmlText;

export 'src/annotations/annotations.dart';
export 'src/crypto/odb_crypto.dart' hide OdbCryptoRotationExtension, OdbFolderRing, OdbKeyRing, OdbTreeKey;
export 'src/crypto/odb_seal.dart' hide hexOfKey;
export 'src/disk/live_files.dart';
export 'src/fields/collections/entry_changes.dart';
export 'src/fields/collections/list_odb.dart';
export 'src/fields/collections/map_odb.dart';
export 'src/fields/values/asset_odb.dart';
export 'src/fields/values/field_marks.dart';
export 'src/fields/values/object_odb.dart';
export 'src/fields/values/odb_asset.dart';
export 'src/fields/values/sealed_value.dart';
export 'src/fields/values/value_odb.dart';
export 'src/identity/odb_writer.dart';
export 'src/journal/tree_file/odb_damaged_line.dart' show OdbDamagedLine, OdbLineDamage;
export 'src/media/media_limits.dart';
export 'src/model/odb_file_codec.dart';
export 'src/model/xml/xml_model_reading.dart';
export 'src/model/xml/xml_model_writing.dart';
export 'src/model/xml/xml_sealed_places.dart';
export 'src/query/odb_column.dart';
export 'src/query/odb_condition.dart';
export 'src/query/odb_list_column.dart';
export 'src/query/odb_path.dart';
export 'src/query/odb_query.dart';
export 'src/schema/odb_names.dart';
export 'src/schema/odb_schema.dart';
export 'src/schema/odb_value_codec.dart';
export 'src/tree/content/odb_content.dart';
export 'src/tree/content/odb_entries.dart';
export 'src/tree/content/odb_file_content.dart';
export 'src/tree/content/odb_folders.dart';
export 'src/tree/export/xml_schema_version.dart';
export 'src/tree/facade/export_files.dart';
export 'src/tree/facade/files_odb.dart';
export 'src/tree/facade/odb_new_file.dart';
export 'src/tree/facade/odb_tree_crypto.dart';
export 'src/tree/facade/odb_tree_slot.dart';
export 'src/tree/file/odb_delete_refused.dart';
export 'src/tree/file/odb_storage.dart';
export 'src/tree/file/odb_tree_file.dart';
export 'src/tree/file/odb_tree_file_copy.dart';
export 'src/tree/file/odb_tree_file_report.dart';
export 'src/tree/git/odb_asset_sweep.dart';
export 'src/tree/git/odb_assets.dart';
export 'src/tree/git/odb_git_conflict.dart';
export 'src/tree/git/odb_repair.dart';
export 'src/tree/git/odb_sweep_refused.dart';
export 'src/tree/layout/folder_at.dart';
export 'src/tree/layout/odb_layout.dart';
export 'src/tree/layout/tree_key.dart';
export 'src/tree/root/odb_tree_root.dart';
export 'src/tree/state/odb_autosave.dart';
export 'src/tree/state/odb_conflict.dart';
export 'src/tree/state/odb_disposed_error.dart';
export 'src/tree/state/odb_exists.dart';
export 'src/tree/state/odb_live.dart';
export 'src/tree/state/odb_save_state.dart';
export 'src/tree/state/odb_version_error.dart';
export 'src/xml/odb_entity_mapping.dart';
export 'src/xml/reading.dart';
export 'src/xml/writing.dart';
export 'src/xml/xml_file_text.dart';
