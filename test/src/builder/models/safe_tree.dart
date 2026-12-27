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

import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';

import 'safe_tree.g.dart';

export 'safe_tree.g.dart';

/// A lock whose pin is sealed, the entry of a list of a root.
final class Lock {
  /// The name of the lock.
  final name = StringOdb().attribute();

  /// The pin, sealed in the file.
  final pin = StringOdb().sealed();
}

/// A safe of locks, a root whose list of locks may be long enough to
/// be written in pages.
final class Safe {
  /// The label of the safe.
  final label = StringOdb.optional().attribute();

  /// The locks.
  final locks = ListOdb<Lock>();

  /// A safe without locks.
  Safe();
}

/// A tree of one safe, whose locks each hold a sealed pin.
@OpalDB()
abstract interface class Vault {
  /// The tree, given its folder by `initialize`.
  /// Builds the tree at its folder, and hands it over ready.
  static const initialize = $Vault.initialize;

  /// The safe, `safe.xml`.
  FileOdb<Safe> get safe;
}
