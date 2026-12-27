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

import 'package:analyzer/dart/element/element.dart';
import 'package:build/build.dart';
import 'package:source_gen/source_gen.dart';

import '../readers/model_reader.dart';
import '../readers/tree_reader.dart';
import '../readers/tree_roots.dart';
import '../specs/model_spec.dart';
import '../specs/tree_part.dart';
import '../specs/tree_spec.dart';
import '../support/opaldb_library.dart';
import '../writers/description_writer.dart';
import '../writers/entry_class_writer.dart';
import '../writers/imports_writer.dart';
import '../writers/model_writer.dart';
import '../writers/public_names.dart';
import '../writers/query_writer.dart';
import '../writers/schema_writer.dart';
import '../writers/tree_writer.dart';
import 'name_checks.dart';
import 'tree_owners.dart';

/// Writes the library `<file>.g.dart` of each library that declares a tree
/// marked `OpalDB`: the class that implements each tree and each folder
/// it reaches, and every model those hold, found from the trees, with the
/// imports of every library they come from.
///
/// A model carries no annotation, and a class two levels down, the `Book`
/// of the `Bookstore` of a file, is declared in a library the tree does not
/// import; a part could name only what its library imports, so the
/// generated code is a library of its own, which imports what it names and
/// which the library of the tree imports and exports. It reads the whole
/// library at once, so that a class two trees or two models hold gets one
/// reader and one writer.
///
/// A model or a folder class two trees of the package reach is written
/// once, by its owner:
/// the first of those trees with the libraries of `lib/` first, then by
/// path, which every tree of the package works out alike from the sources.
/// Every other tree imports the owner's generated library and exports the
/// public names of the class from it, so that a library importing two trees
/// sees one `readBook`, one `BookOf` and one `$MemberTree`, never two. A
/// class of another package is written by a tree of that package when the
/// library of the tree imports it, and by this tree otherwise. A folder
/// class two trees share is held per key by both or by neither, since its
/// description carries the key only when it is.
final class OpaldbGenerator extends Generator {
  /// The library the generated code imports the API of opaldb from: that
  /// of `fiber_opaldb_dart`, or that of a package which exports it and
  /// which the project depends on instead, so that the import names a
  /// package of the project.
  final String library;

  /// The generator, whose code imports the API of opaldb from [library].
  const OpaldbGenerator({this.library = defaultOpaldbLibrary});

  @override
  Future<String?> generate(LibraryReader library, BuildStep buildStep) async {
    final roots = rootsOf(library.element);
    if (roots.isEmpty) return null;
    final input = buildStep.inputId;
    final trees = readTrees(roots);
    final byName = {for (final tree in trees) tree.className: tree};
    final reached = readModelsOf(trees);
    checkNames(models: reached, trees: trees);
    final others = await otherTrees(buildStep);
    final shared = <String, List<String>>{};
    final models = <ModelSpec>[];
    for (final model in reached) {
      final owner = ownerOf(
        element: model.element,
        extension: '\$${model.className}Odb',
        input: input,
        others: others,
        library: library.element,
      );
      if (owner == null) {
        models.add(model);
      } else {
        (shared[owner.uri] ??= []).addAll(publicNames(model.className));
      }
    }
    final written = <TreeSpec>[];
    for (final tree in trees) {
      final owner = tree.isRoot
          ? null
          : ownerOf(
              element: tree.element,
              extension: '\$${tree.className}Tree',
              input: input,
              others: others,
              library: library.element,
            );
      if (owner == null) {
        written.add(tree);
        continue;
      }
      checkHeldAlike(tree: tree, trees: byName, owner: owner);
      (shared[owner.uri] ??= []).addAll(folderPublicNames(tree));
    }
    final libraries = {
      library.element,
      for (final tree in written) ...[
        tree.element.library,
        for (final part in tree.parts)
          switch (part) {
            ModelPart(:final model) => model.library,
            SubtreePart(:final tree) => tree.library,
          },
      ],
      for (final model in models) ...model.libraries,
    };
    return [
      writeImports(
        libraries: libraries,
        shared: shared,
        isReexported: _isReexported(library: library.element, input: input),
        input: input,
        library: this.library,
      ),
      for (final model in models) ...[writeModel(model), writeBuilder(model), writeQueries(model)],
      for (final tree in written) writeTree(tree: tree, trees: byName),
      ...writeEntryClasses(library: library.element, trees: written),
      for (final tree in trees)
        if (tree.isRoot) writeSchema(tree, trees: byName, models: reached),
    ].join('\n\n');
  }
}

/// Whether [library], the library of the trees of [input], exports the
/// library generated for it, which then gives the generated library back
/// every name it exports.
bool _isReexported({required LibraryElement library, required AssetId input}) {
  final generated = input.changeExtension('.g.dart').uri;
  return library.firstFragment.libraryExports.any(
    (export) => switch (export.uri) {
      DirectiveUriWithRelativeUriString(:final relativeUriString) => input.uri.resolve(relativeUriString) == generated,
      _ => false,
    },
  );
}
