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
import 'package:source_gen/source_gen.dart';

import '../specs/model_spec.dart';
import '../specs/tree_part.dart';
import '../specs/tree_spec.dart';
import 'tree_owners.dart';

/// Refuses two classes or enums of one name that [models] and [trees]
/// reach from two libraries, and a class whose name a generated class
/// takes: the generated library names each of them by its name alone, and
/// declares `<Model>Of`, `<Folder>Of`, `<Tree>Content` and `$<Tree>`
/// beside them, so either would leave it a library that does not compile.
void checkNames({required List<ModelSpec> models, required List<TreeSpec> trees}) {
  final declared = <String, InterfaceElement>{};
  void declare(InterfaceElement element) {
    final name = element.name!;
    final other = declared.putIfAbsent(name, () => element);
    if (classKey(other) == classKey(element)) return;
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
      if (part case ModelPart(:final model)) declare(model);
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

/// Refuses the folder [tree] when this library holds it per key and the
/// tree that writes it, [owner], does not, or the other way round: its
/// description, `<Folder>Of`, carries the key of each folder only when it
/// is held per key, and both trees share the one [owner] writes.
void checkHeldAlike({required TreeSpec tree, required Map<String, TreeSpec> trees, required Owner owner}) {
  final isKeyedHere = tree.isKeyedIn(trees);
  if (owner.isKeyed(tree.element) == isKeyedHere) return;
  throw InvalidGenerationSourceError(
    '`${tree.className}` is held ${isKeyedHere ? '' : 'not '}per key here '
    'and ${isKeyedHere ? 'not ' : ''}per key by the tree of '
    '`${owner.uri}`, which writes its class and its description '
    '`${tree.className}Of`: hold it the same way in both trees.',
    element: tree.element,
  );
}
