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

import 'desk_tree.g.dart';
import 'matrix.dart' show Code;
import 'wing.dart';

export 'desk_tree.g.dart';

/// A thing kept in a drawer, a plain held class.
final class Item {
  /// The name of the thing.
  final name = StringOdb().attribute();
}

/// A drawer sealed whole in its desk: a label, the things in it, its words,
/// its counts and its boxes, which have no node of their own in the file.
final class Drawer {
  /// The label of the drawer.
  final label = StringOdb().attribute();

  /// The things in the drawer, in order.
  final items = ListOdb<Item>();

  /// The words written on the drawer, in order.
  final tags = ListOdb<String>();

  /// How many of each thing the drawer holds.
  final counts = MapOdb<String, int>();

  /// The things kept in each box of the drawer.
  final boxes = MapOdb<String, Item>();
}

/// A desk that holds classes written by hand and a drawer sealed whole,
/// the models whose refresh keeps the objects a caller holds by their
/// content rather than by a node.
final class Desk {
  /// The code of the desk, a class written by hand.
  final code = ObjectOdb.optional<Code>();

  /// Other codes, each a class written by hand.
  final codes = ListOdb<Code>();

  /// The drawer, sealed whole.
  final drawer = ObjectOdb.optional<Drawer>().sealed();

  /// The things on each corner of the desk, each a node of its own.
  final corners = MapOdb<String, Item>();

  /// The height of each leg of the desk.
  final legs = MapOdb<String, int>();

  /// A desk without values.
  Desk();
}

/// A tree of one desk.
@OpalDB()
abstract interface class Office {
  /// An office not initialized yet.
  /// Builds the tree at its folder, and hands it over ready.
  static const initialize = $Office.initialize;

  /// The file of the desk.
  FileOdb<Desk> get desk;

  /// The folder of the wing [key], a folder class the tree `Annex` holds
  /// too.
  Wing wing(String key);
}
