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
import 'package:opaldb/src/annotations/annotations.dart';
import 'package:opaldb/src/builder/model_reader.dart';
import 'package:opaldb/src/builder/model_writer.dart';
import 'package:opaldb/src/builder/schema_writer.dart';
import 'package:opaldb/src/builder/tree_reader.dart';
import 'package:opaldb/src/builder/tree_writer.dart';
import 'package:path/path.dart' as p;
import 'package:source_gen/source_gen.dart';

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
  /// The generator.
  const OpaldbGenerator();

  /// The annotation of the root of a tree.
  static const _builder = TypeChecker.typeNamed(
    OpalDB,
    inPackage: 'opaldb',
  );

  /// The sources of the package a tree may live in, which are searched for
  /// the other trees of the package.
  static final _sources = Glob(
    '{lib,bin,benchmark,example,integration_test,test,tool,web}/**.dart',
  );

  @override
  Future<String?> generate(LibraryReader library, BuildStep buildStep) async {
    final roots = _rootsOf(library.element);
    if (roots.isEmpty) return null;
    final input = buildStep.inputId;
    final trees = readTrees(library.element, roots);
    final byName = {for (final tree in trees) tree.className: tree};
    final reached = _modelsOf(trees);
    _checkNames(reached, trees);
    final others = await _otherTrees(buildStep);
    final shared = <String, List<String>>{};
    final models = <ModelSpec>[];
    for (final model in reached) {
      final owner = _ownerOf(
        model.element,
        '\$${model.className}Odb',
        input,
        others,
        library.element,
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
          : _ownerOf(
              tree.element,
              '\$${tree.className}Tree',
              input,
              others,
              library.element,
            );
      if (owner == null) {
        written.add(tree);
        continue;
      }
      _checkHeldAlike(tree, byName, owner);
      (shared[owner.uri] ??= []).addAll(folderPublicNames(tree));
    }
    final libraries = {
      library.element,
      for (final tree in written) ...[
        tree.element.library,
        for (final part in tree.parts) ...[
          ?part.model?.library,
          ?part.tree?.library,
        ],
      ],
      for (final model in models) ...model.libraries,
    };
    return [
      _imports(libraries, shared, input),
      for (final model in models) ...[writeModel(model), writeBuilder(model)],
      for (final tree in written) writeTree(tree, byName),
      ..._entryClasses(library, written),
      for (final tree in trees)
        if (tree.isRoot) writeSchema(tree, byName, reached),
    ].join('\n\n');
  }

  /// Refuses the folder [tree] when this library holds it per key and the
  /// tree that writes it, [owner], does not, or the other way round: its
  /// description, `<Folder>Of`, carries the key of each folder only when it
  /// is held per key, and both trees share the one [owner] writes.
  static void _checkHeldAlike(
    TreeSpec tree,
    Map<String, TreeSpec> trees,
    _Owner owner,
  ) {
    final isKeyedHere = isKeyed(tree, trees);
    if (owner.isKeyed(tree.element) == isKeyedHere) return;
    throw InvalidGenerationSourceError(
      '`${tree.className}` is held ${isKeyedHere ? '' : 'not '}per key here '
      'and ${isKeyedHere ? 'not ' : ''}per key by the tree of '
      '`${owner.uri}`, which writes its class and its description '
      '`${tree.className}Of`: hold it the same way in both trees.',
      element: tree.element,
    );
  }

  /// Refuses two classes or enums of one name that [models] and [trees]
  /// reach from two libraries, and a class whose name a generated class
  /// takes: the generated library names each of them by its name alone, and
  /// declares `<Model>Of`, `<Folder>Of`, `<Tree>Content` and `$<Tree>`
  /// beside them, so either would leave it a library that does not compile.
  static void _checkNames(List<ModelSpec> models, List<TreeSpec> trees) {
    final declared = <String, InterfaceElement>{};
    void declare(InterfaceElement element) {
      final name = element.name!;
      final other = declared.putIfAbsent(name, () => element);
      if (_key(other) == _key(element)) return;
      throw InvalidGenerationSourceError(
        '`$name` of `${element.library.uri}` and `$name` of '
        '`${other.library.uri}` share a name, by which the generated library '
        'names both: rename one of them.',
        element: element,
      );
    }

    for (final model in models) {
      declare(model.element);
      model.types.forEach(declare);
    }
    for (final tree in trees) {
      declare(tree.element);
      for (final part in tree.parts) {
        if (part.model case final model?) declare(model);
      }
    }
    final generated = {
      for (final model in models) '${model.className}Of': model.className,
      for (final tree in trees) ...{
        '${tree.className}Content': tree.className,
        '\$${tree.className}': tree.className,
        if (!tree.isRoot) '${tree.className}Of': tree.className,
      },
    };
    for (final MapEntry(key: name, value: owner) in generated.entries) {
      if (declared[name] case final taken?) {
        throw InvalidGenerationSourceError(
          '`$name` is the name the generated library gives a class of '
          '`$owner`, which `$name` of `${taken.library.uri}` already takes: '
          'rename one of them.',
          element: taken,
        );
      }
    }
  }

  /// The classes of [library] marked `OpalDB`, the roots of its trees.
  static List<ClassElement> _rootsOf(LibraryElement library) => [
    for (final root in LibraryReader(library).annotatedWith(_builder))
      if (root.element case final ClassElement element) element,
  ];

  /// Every tree of the package of the build but its input, each with the
  /// classes it reaches, in the order that names the owner of a model.
  ///
  /// A tree whose library does not build is left out: its own build stops
  /// on it and says why.
  static Future<List<_TreeModels>> _otherTrees(BuildStep buildStep) async {
    final found = <_TreeModels>[];
    await for (final asset in buildStep.findAssets(_sources)) {
      if (asset == buildStep.inputId || asset.path.endsWith('.g.dart')) {
        continue;
      }
      if (!(await buildStep.readAsString(asset)).contains('OpalDB')) {
        continue;
      }
      if (!await buildStep.resolver.isLibrary(asset)) continue;
      final library = await buildStep.resolver.libraryFor(asset);
      final roots = _rootsOf(library);
      if (roots.isEmpty) continue;
      try {
        final trees = readTrees(library, roots);
        final byName = {for (final tree in trees) tree.className: tree};
        final models = _modelsOf(trees);
        found.add(
          _TreeModels(
            asset,
            {
              for (final model in models) _key(model.element),
              for (final tree in trees)
                if (!tree.isRoot) _key(tree.element),
            },
            {
              for (final tree in trees)
                if (!tree.isRoot && isKeyed(tree, byName)) _key(tree.element),
            },
          ),
        );
      } on InvalidGenerationSourceError {
        continue;
      }
    }
    return found..sort((a, b) => _order(a.asset, b.asset));
  }

  /// The generated library that writes [element], a model or a folder
  /// class, for the tree of [input], or `null` when the tree of [input]
  /// writes it itself.
  ///
  /// A class of another package is looked for through the imports of
  /// [library], by [extension], the extension its generated library adds,
  /// `$BookOdb` for a model and `$MemberTree` for a folder.
  static _Owner? _ownerOf(
    ClassElement element,
    String extension,
    AssetId input,
    List<_TreeModels> others,
    LibraryElement library,
  ) {
    final key = _key(element);
    for (final other in others) {
      if (_order(other.asset, input) > 0) break;
      if (other.reached.contains(key)) {
        return _Owner(
          _uriOf(other.asset, input),
          (folder) => other.keyed.contains(_key(folder)),
        );
      }
    }
    final uri = element.library.uri;
    if (!uri.isScheme('package') || uri.pathSegments.first == input.package) {
      return null;
    }
    for (final imported in library.firstFragment.libraryImports) {
      final namespace = imported.importedLibrary?.exportNamespace;
      final found = namespace?.get2(extension);
      if (found is ExtensionElement && found.extendedType.element == element) {
        return _Owner(
          '${found.library.uri}',
          (folder) => switch (namespace?.get2('${folder.name}Of')) {
            final ClassElement description =>
              description.getField('key') != null,
            _ => false,
          },
        );
      }
    }
    return null;
  }
}

/// The models the parts of [trees] hold, each class once.
List<ModelSpec> _modelsOf(List<TreeSpec> trees) {
  final written = <ClassElement>{};
  final models = <ModelSpec>[];
  for (final tree in trees) {
    for (final part in tree.parts) {
      final model = part.model;
      if (model == null) continue;
      models.addAll(readModels(model, written));
    }
  }
  return models;
}

/// A tree of the package and the classes it reaches, by [_key].
final class _TreeModels {
  /// The tree of [asset], which reaches [reached] and holds [keyed] per key.
  const _TreeModels(this.asset, this.reached, this.keyed);

  /// The library that declares the tree.
  final AssetId asset;

  /// The key of every model and every folder class the tree reaches.
  final Set<String> reached;

  /// The key of every folder class the tree holds per key.
  final Set<String> keyed;
}

/// The generated library of another tree that writes a model or a folder
/// class this tree reaches.
final class _Owner {
  /// The library at [uri], which tells by [isKeyed] how it holds a folder.
  const _Owner(this.uri, this.isKeyed);

  /// How the generated library of this tree imports it.
  final String uri;

  /// Whether the tree of this library holds the folder class it is given
  /// per key, which puts the key in its description.
  final bool Function(ClassElement folder) isKeyed;
}

/// The key that names [element] the same in every library of a build: the
/// URI of its library and its name.
String _key(InterfaceElement element) =>
    '${element.library.uri}#${element.name}';

/// The order of two libraries that declare trees, for the owner of a
/// model: one in `lib/` first, since any other library may import it, then
/// by path.
int _order(AssetId a, AssetId b) {
  final aLib = a.path.startsWith('lib/');
  final bLib = b.path.startsWith('lib/');
  if (aLib != bLib) return aLib ? -1 : 1;
  return a.path.compareTo(b.path);
}

/// How the generated library of [input] names the generated library of
/// the tree of [tree]: by its `package:` URI under `lib/`, by its path from
/// [input] anywhere else.
String _uriOf(AssetId tree, AssetId input) {
  final generated = tree.changeExtension('.g.dart').path;
  if (generated.startsWith('lib/')) {
    return 'package:${tree.package}/${generated.substring(4)}';
  }
  return p.url.relative(generated, from: p.url.dirname(input.path));
}

/// The imports of the generated library of [input]: this package, each of
/// [libraries] outside the SDK and this package, by its `package:` URI
/// or, for a library outside `lib/` of the package of [input], by its path
/// from the generated file, and each generated library of [shared], which
/// it also exports with the names it shows; the `package:` ones first, each
/// group sorted, as the analysis of a project orders them. The import of a
/// library of [shared] is kept beside its export although the library of
/// the tree may already give its names, by exporting this generated
/// library: a tree library that only imports it would not.
String _imports(
  Set<LibraryElement> libraries,
  Map<String, List<String>> shared,
  AssetId input,
) {
  final packages = <String>{'package:opaldb/opaldb.dart'};
  final paths = <String>{};
  void add(String uri) =>
      (uri.startsWith('package:') ? packages : paths).add(uri);
  for (final library in libraries) {
    final uri = library.uri;
    if (uri.isScheme('dart') || uri.toString().startsWith('package:opaldb/')) {
      continue;
    }
    if (uri.isScheme('package')) {
      add('$uri');
    } else if (uri.isScheme('asset') &&
        uri.pathSegments.first == input.package) {
      final path = uri.pathSegments.skip(1).join('/');
      add(p.url.relative(path, from: p.url.dirname(input.path)));
    }
  }
  shared.keys.forEach(add);
  final exports = [...shared.keys]..sort(_directiveOrder);
  String import(String uri) => shared.containsKey(uri)
      ? "// ignore: unnecessary_import\nimport '$uri';"
      : "import '$uri';";
  return [
    for (final uri in [...packages]..sort()) import(uri),
    if (paths.isNotEmpty) '',
    for (final path in [...paths]..sort()) import(path),
    if (exports.isNotEmpty) '',
    for (final uri in exports)
      "export '$uri' show ${(shared[uri]!.toSet().toList()..sort()).join(', ')};",
  ].join('\n');
}

/// The order of two directives: `package:` ones first, then by text.
int _directiveOrder(String a, String b) {
  final aPackage = a.startsWith('package:');
  if (aPackage != b.startsWith('package:')) return aPackage ? -1 : 1;
  return a.compareTo(b);
}

/// The entry classes of the files per key of [trees], one per name: two
/// parts of one name share their class, and are refused when they hold
/// different models, or when the name is taken by another class of
/// [library] or by the description of a model or a folder.
Iterable<String> _entryClasses(LibraryReader library, List<TreeSpec> trees) {
  final taken = {
    for (final element in library.element.classes) ...[
      element.name!,
      '${element.name}Of',
    ],
    for (final tree in trees)
      for (final part in tree.parts) ...[part.typeName, '${part.typeName}Of'],
  };
  final written = <String, _EntryClassOwner>{};
  for (final tree in trees) {
    for (final part in tree.parts) {
      if (part.kind != TreePartKind.files) continue;
      final name = entryClassOf(part);
      final owner = '${tree.className}.${part.name}';
      if (written[name] case final other?) {
        if (entryValueOf(other.part) != entryValueOf(part)) {
          throw InvalidGenerationSourceError(
            '`$owner` and `${other.owner}` would share the entry class `$name` '
            'for two models: rename one of them.',
          );
        }
        continue;
      }
      if (taken.contains(name)) {
        throw InvalidGenerationSourceError(
          '`$owner` describes its entries by `$name`, which another class '
          'already takes: rename the member.',
        );
      }
      written[name] = _EntryClassOwner(part, owner);
    }
  }
  return [for (final first in written.values) writeEntryClass(first.part)];
}

/// The first part that names an entry class, and the member that declares
/// it, which the next part of that name is compared with and, when it holds
/// another model, named beside it.
final class _EntryClassOwner {
  /// The part [part] declared by the member [owner].
  const _EntryClassOwner(this.part, this.owner);

  /// The part of files per key.
  final TreePart part;

  /// The member that declares [part], as `Tree.member`.
  final String owner;
}
