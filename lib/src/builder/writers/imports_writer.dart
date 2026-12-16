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
import 'package:path/path.dart' as p;

import '../support/opaldb_library.dart';

/// The imports of the generated library of [input]: [library], which gives
/// the API of opaldb, each of
/// [libraries] outside the SDK and this package, by its `package:` URI
/// or, for a library outside `lib/` of the package of [input], by its path
/// from the generated file, and each generated library of [shared], which
/// it also exports with the names it shows; the `package:` ones first, each
/// group sorted, as the analysis of a project orders them. The import of a
/// library of [shared] is kept beside its export although the library of
/// the tree may already give its names, by exporting this generated
/// library: a tree library that only imports it would not.
String writeImports(
  Set<LibraryElement> libraries, {
  required Map<String, List<String>> shared,
  required AssetId input,
  required String library,
}) {
  final packages = <String>{library};
  final paths = <String>{};
  void add(String uri) => (uri.startsWith('package:') ? packages : paths).add(uri);
  for (final library in libraries) {
    final uri = library.uri;
    if (uri.isScheme('dart') || isOpaldbLibrary(library)) {
      continue;
    }
    if (uri.isScheme('package')) {
      add('$uri');
    } else if (uri.isScheme('asset') && uri.pathSegments.first == input.package) {
      final path = uri.pathSegments.skip(1).join('/');
      add(p.url.relative(path, from: p.url.dirname(input.path)));
    }
  }
  shared.keys.forEach(add);
  final exports = [...shared.keys]..sort(_directiveOrder);
  String import(String uri) =>
      shared.containsKey(uri) ? "// ignore: unnecessary_import\nimport '$uri';" : "import '$uri';";
  return [
    for (final uri in [...packages]..sort()) import(uri),
    if (paths.isNotEmpty) '',
    for (final path in [...paths]..sort()) import(path),
    if (exports.isNotEmpty) '',
    for (final uri in exports) "export '$uri' show ${(shared[uri]!.toSet().toList()..sort()).join(', ')};",
  ].join('\n');
}

/// The order of two directives: `package:` ones first, then by text.
int _directiveOrder(String a, String b) {
  final isPackage = a.startsWith('package:');
  if (isPackage != b.startsWith('package:')) return isPackage ? -1 : 1;
  return a.compareTo(b);
}
