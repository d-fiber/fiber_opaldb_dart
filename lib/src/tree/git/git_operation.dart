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

import 'dart:io';

import 'package:meta/meta.dart';
import 'package:path/path.dart' as p;

/// The name of the first mark of an operation of git under way that
/// [gitFolder] holds, or `null` when none is: a merge, a rebase, a
/// cherry-pick or a revert, stopped on conflicts or waiting to go on, and a
/// bisect when [isBisectIncluded].
///
/// Opening a tree needs to know whether git may hold conflicts in it, and a
/// sweep of its assets refuses to read the refs while any of these moves
/// them, a bisect included.
///
/// ```dart
/// gitOperationUnderWay('.git'); // 'MERGE_HEAD' during a merge, else null
/// ```
@internal
String? gitOperationUnderWay({required String gitFolder, bool isBisectIncluded = false}) {
  for (final name in _marks) {
    if (name == _bisect && !isBisectIncluded) continue;
    if (FileSystemEntity.typeSync(p.join(gitFolder, name)) != FileSystemEntityType.notFound) return name;
  }
  return null;
}

/// The mark of a bisect under way.
const _bisect = 'BISECT_LOG';

/// The marks git leaves in its folder while an operation is under way, in
/// the order they are looked for.
const _marks = [
  'MERGE_HEAD',
  'REBASE_HEAD',
  'CHERRY_PICK_HEAD',
  'REVERT_HEAD',
  _bisect,
  'rebase-merge',
  'rebase-apply',
];
