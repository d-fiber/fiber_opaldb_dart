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

import '../specs/field_entry.dart';
import '../specs/model_spec.dart';
import '../specs/tree_part.dart';
import '../specs/tree_spec.dart';

/// Every model the tree [root] reaches through its files and the files of
/// its folders in [trees], in the order `writeSchema` writes them: the
/// model of each file in the order of the members, folders walked where
/// they stand, then the classes each model holds, breadth first.
///
/// A class written by hand is left out, since [models] does not describe
/// it; a field names it by 0 instead.
List<ModelSpec> reachedModels({
  required TreeSpec root,
  required Map<String, TreeSpec> trees,
  required List<ModelSpec> models,
}) {
  final byName = {for (final model in models) model.className: model};
  final reached = <String, ModelSpec>{};
  final queue = <ModelSpec>[];
  void reach(String name) {
    final model = byName[name];
    if (model == null || reached.containsKey(name)) return;
    reached[name] = model;
    queue.add(model);
  }

  final walked = <String>{};
  void walk(TreeSpec tree) {
    if (!walked.add(tree.className)) return;
    for (final part in tree.parts) {
      switch (part) {
        case ModelPart(:final model):
          reach(model.name!);
        case SubtreePart(:final tree):
          if (trees[tree.name] case final folder?) walk(folder);
      }
    }
  }

  walk(root);
  while (queue.isNotEmpty) {
    for (final field in queue.removeAt(0).fields) {
      if (field.entry case ModelEntry(:final model) when !model.isDeclaringMethods) {
        reach(model.className);
      }
    }
  }
  return [...reached.values];
}
