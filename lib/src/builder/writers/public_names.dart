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

import '../specs/tree_part.dart';
import '../specs/tree_spec.dart';
import 'entry_class_writer.dart';

/// The public names the generator writes for the model [name]: its reader,
/// its extension, its description, the five extensions that take the
/// description, and its fields and queries (`writeQueries`), which the
/// library of a tree that reaches a model another tree writes exports from
/// that tree.
///
/// ```dart
/// publicNames('Book'); // [readBook, $BookOdb, BookOf, $BookOfField, ..., $BookFields, $BookQueries]
/// ```
List<String> publicNames(String name) => [
  'read$name',
  '\$${name}Odb',
  '${name}Of',
  for (final kind in ['Field', 'Optional', 'List', 'Map', 'MapEntry']) '\$${name}Of$kind',
  '\$${name}Fields',
  '\$${name}Queries',
];

/// The public names the generator writes for the folder class [tree]: its
/// class, its extension, its content, its description and the entry class
/// of each file per key it holds, which the library of a tree that holds a
/// folder another tree writes exports from that tree.
///
/// ```dart
/// folderPublicNames(member); // [$Member, $MemberTree, MemberContent, MemberOf, BorrowedOf]
/// ```
List<String> folderPublicNames(TreeSpec tree) => [
  '\$${tree.className}',
  '\$${tree.className}Tree',
  '${tree.className}Content',
  '${tree.className}Of',
  for (final part in tree.parts.whereType<FilesPart>()) entryClassOf(part),
];
