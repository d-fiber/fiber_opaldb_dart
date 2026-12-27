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

import '../specs/tree_part.dart';
import '../specs/tree_spec.dart';
import '../support/dart_names.dart';
import 'model_part_code.dart';

/// The entry classes of the files per key of [trees], one per name: two
/// parts of one name share their class, and are refused when they hold
/// different models, or when the name is taken by another class of
/// [library] or by the description of a model or a folder.
Iterable<String> writeEntryClasses({required LibraryElement library, required List<TreeSpec> trees}) {
  final taken = {
    for (final element in library.classes) ...[
      element.name!,
      '${element.name}Of',
    ],
    for (final tree in trees)
      for (final part in tree.parts) ...[part.typeName, '${part.typeName}Of'],
  };
  final written = <String, _EntryClassOwner>{};
  for (final tree in trees) {
    for (final part in tree.parts.whereType<FilesPart>()) {
      final name = entryClassOf(part);
      final owner = '${tree.className}.${part.name}';
      if (written[name] case final other?) {
        if (describedType(other.part) != describedType(part)) {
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
      written[name] = _EntryClassOwner(part: part, owner: owner);
    }
  }
  return written.values.map((first) => writeEntryClass(first.part)).toList();
}

/// The name of the class that describes one entry of the file per key
/// [part], after the member: `LoansOf` for `loans`.
String entryClassOf(FilesPart part) => '${capitalized(part.name)}Of';

/// The source of the class that describes one entry of the file per key
/// [part]: its `key`, the name of its file, and its `value`, the
/// description of its model.
///
/// ```dart
/// LoansOf(key: 'ray', value: LoanOf(book: book));
/// ```
String writeEntryClass(FilesPart part) {
  final name = entryClassOf(part);
  return [
    'final class $name {',
    'const $name({required this.key, required this.value});',
    'final String key;',
    'final ${describedType(part)} value;',
    '}',
  ].join('\n');
}

/// The first part that names an entry class, and the member that declares
/// it, which the next part of that name is compared with and, when it holds
/// another model, named beside it.
final class _EntryClassOwner {
  /// The part of files per key.
  final FilesPart part;

  /// The member that declares [part], as `Tree.member`.
  final String owner;

  /// The part [part] declared by the member [owner].
  const _EntryClassOwner({required this.part, required this.owner});
}
