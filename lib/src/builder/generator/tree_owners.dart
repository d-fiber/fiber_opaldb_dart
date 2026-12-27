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
import 'package:glob/glob.dart';
import 'package:path/path.dart' as p;
import 'package:source_gen/source_gen.dart';

import '../readers/model_reader.dart';
import '../readers/tree_reader.dart';
import '../readers/tree_roots.dart';

/// A tree of the package and the classes it reaches, by [classKey].
final class TreeModels {
  /// The library that declares the tree.
  final AssetId asset;

  /// The key of every model and every folder class the tree reaches.
  final Set<String> reached;

  /// The key of every folder class the tree holds per key.
  final Set<String> keyed;

  /// The tree of [asset], which reaches [reached] and holds [keyed] per key.
  const TreeModels({required this.asset, required this.reached, required this.keyed});
}

/// The generated library of another tree that writes a model or a folder
/// class this tree reaches.
final class Owner {
  /// How the generated library of this tree imports it.
  final String uri;

  /// Whether the tree of this library holds the folder class it is given
  /// per key, which puts the key in its description.
  final bool Function(ClassElement folder) isKeyed;

  /// The library at [uri], which tells by [isKeyed] how it holds a folder.
  const Owner({required this.uri, required this.isKeyed});
}

/// Every tree of the package of the build but its input, each with the
/// classes it reaches, in the order that names the owner of a model.
///
/// A tree whose library does not build is left out: its own build stops
/// on it and says why.
Future<List<TreeModels>> otherTrees(BuildStep buildStep) async {
  final found = <TreeModels>[];
  await for (final asset in buildStep.findAssets(_sources)) {
    if (asset == buildStep.inputId || asset.path.endsWith('.g.dart')) continue;
    if (!(await buildStep.readAsString(asset)).contains('OpalDB')) continue;
    if (!await buildStep.resolver.isLibrary(asset)) continue;
    final library = await buildStep.resolver.libraryFor(asset);
    final roots = rootsOf(library);
    if (roots.isEmpty) continue;
    try {
      final trees = readTrees(roots);
      final byName = {for (final tree in trees) tree.className: tree};
      final models = readModelsOf(trees);
      found.add(
        TreeModels(
          asset: asset,
          reached: {
            for (final model in models) classKey(model.element),
            for (final tree in trees)
              if (!tree.isRoot) classKey(tree.element),
          },
          keyed: {
            for (final tree in trees)
              if (!tree.isRoot && tree.isKeyedIn(byName)) classKey(tree.element),
          },
        ),
      );
    } on InvalidGenerationSourceError {
      continue;
    }
  }
  return found..sort((a, b) => _order(a: a.asset, b: b.asset));
}

/// The generated library that writes [element], a model or a folder
/// class, for the tree of [input], or `null` when the tree of [input]
/// writes it itself.
///
/// A model or a folder class two trees of the package reach is written
/// once, by the first of [others] in their order. A class of another
/// package is looked for through the imports of [library], by [extension],
/// the extension its generated library adds, `$BookOdb` for a model and
/// `$MemberTree` for a folder.
Owner? ownerOf({
  required ClassElement element,
  required String extension,
  required AssetId input,
  required List<TreeModels> others,
  required LibraryElement library,
}) {
  final key = classKey(element);
  for (final other in others) {
    if (_order(a: other.asset, b: input) > 0) break;
    if (other.reached.contains(key)) {
      return Owner(
        uri: _uriOf(tree: other.asset, input: input),
        isKeyed: (folder) => other.keyed.contains(classKey(folder)),
      );
    }
  }
  final uri = element.library.uri;
  if (!uri.isScheme('package') || uri.pathSegments.first == input.package) return null;
  for (final imported in library.firstFragment.libraryImports) {
    final namespace = imported.importedLibrary?.exportNamespace;
    final found = namespace?.get2(extension);
    if (found is ExtensionElement && found.extendedType.element == element) {
      return Owner(
        uri: '${found.library.uri}',
        isKeyed: (folder) => switch (namespace?.get2('${folder.name}Of')) {
          final ClassElement description => description.getField('key') != null,
          _ => false,
        },
      );
    }
  }
  return null;
}

/// The key that names [element] the same in every library of a build: the
/// URI of its library and its name.
String classKey(InterfaceElement element) => '${element.library.uri}#${element.name}';

/// The sources of the package a tree may live in, which are searched for
/// the other trees of the package.
final _sources = Glob(
  '{lib,bin,benchmark,example,integration_test,test,tool,web}/**.dart',
);

/// The order of two libraries that declare trees, for the owner of a
/// model: one in `lib/` first, since any other library may import it, then
/// by path.
int _order({required AssetId a, required AssetId b}) {
  final isALib = a.path.startsWith('lib/');
  final isBLib = b.path.startsWith('lib/');
  if (isALib != isBLib) return isALib ? -1 : 1;
  return a.path.compareTo(b.path);
}

/// How the generated library of [input] names the generated library of
/// the tree of [tree]: by its `package:` URI under `lib/`, by its path from
/// [input] anywhere else.
String _uriOf({required AssetId tree, required AssetId input}) {
  final generated = tree.changeExtension('.g.dart').path;
  if (generated.startsWith('lib/')) return 'package:${tree.package}/${generated.substring(4)}';
  return p.url.relative(generated, from: p.url.dirname(input.path));
}
