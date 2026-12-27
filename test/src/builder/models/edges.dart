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

import 'edges.g.dart';

export 'edges.g.dart';

/// A state whose values carry a dollar and mixed case, written by name.
enum Phase {
  /// A plain value.
  calm,

  /// A value whose name holds a dollar, which a text may hold.
  $raw,

  /// A value in camel case.
  inUse,
}

/// The revision a model takes from a mixin, whose fields the model writes
/// after those of its superclass.
mixin Revised {
  /// The revision, an attribute.
  final revision = IntOdb.optional().attribute();
}

/// A superclass whose field comes first.
abstract class Identified {
  /// The identifier, an attribute.
  final id = StringOdb.optional().attribute();
}

/// Fields named after words the language keeps for itself in some places,
/// and after the names the generated code uses for its own variables.
final class Words extends Identified with Revised {
  /// A field named `required`.
  final required = StringOdb.optional();

  /// A field named `get`.
  final get = StringOdb.optional();

  /// A field named `set`, an attribute.
  final set = IntOdb.optional().attribute();

  /// A field named `late`.
  final late = ListOdb<String>();

  /// A field named `factory`.
  final factory = MapOdb<String, int>();

  /// A field named `model`, the name of the parameter of each holder.
  final model = StringOdb.optional();

  /// A field named `element`, the name of the parameter of each reader.
  final element = StringOdb.optional();

  /// A field named `entry`, the name of the loop variable of each list.
  final entry = ListOdb<Leaf>();

  /// A field named `entries`.
  final entries = MapOdb<String, Leaf>();

  /// A list named `s`, whose entries keep its name.
  final s = ListOdb<int>();
}

/// A leaf, the smallest model.
final class Leaf {
  /// The text of the leaf.
  final text = StringOdb.optional();
}

/// A node that holds nodes, as deep as a caller makes it.
final class Node {
  /// The name of the node, an attribute.
  final name = StringOdb.optional().attribute();

  /// The nodes under this one.
  final nodes = ListOdb<Node>();

  /// The nodes by key.
  final named = MapOdb<String, Node>();
}

/// Every value at its edges: texts, numbers, moments and keys that a file
/// has to escape or keep exactly.
final class Extremes {
  /// A text element.
  final text = StringOdb.optional();

  /// A text attribute.
  final label = StringOdb.optional().attribute();

  /// A whole number element.
  final whole = IntOdb.optional();

  /// A whole number attribute.
  final count = IntOdb.optional().attribute();

  /// A floating point number element.
  final real = DoubleOdb.optional();

  /// A floating point number attribute.
  final ratio = DoubleOdb.optional().attribute();

  /// A number.
  final number = NumOdb.optional();

  /// A big whole number.
  final big = BigIntOdb.optional();

  /// A moment element.
  final moment = DateTimeOdb.optional();

  /// A moment attribute.
  final since = DateTimeOdb.optional().attribute();

  /// An address attribute.
  final link = UriOdb.optional().attribute();

  /// A phase.
  final phase = EnumOdb.optional<Phase>().attribute();

  /// Texts, empty ones included.
  final texts = ListOdb<String>();

  /// Numbers.
  final reals = ListOdb<double>();

  /// Texts by text key.
  final byText = MapOdb<String, String>();

  /// Texts by number key.
  final byReal = MapOdb<double, String>();

  /// Texts by whole number key.
  final byWhole = MapOdb<int, String>();

  /// Texts by moment key.
  final byMoment = MapOdb<DateTime, String>();

  /// Phases by phase key.
  final byPhase = MapOdb<Phase, Phase>();

  /// A text sealed in the file.
  final secret = StringOdb.optional().sealed();
}

/// A tree of every edge, which gives the generator the models to write.
@OpalDB()
abstract interface class Edges {
  /// A tree not initialized yet.
  /// Builds the tree at its folder, and hands it over ready.
  static const initialize = $Edges.initialize;

  /// The file of the words.
  FileOdb<Words> get words;

  /// The file of the deepest nodes.
  FileOdb<Node?> get node;

  /// The file of every value at its edges.
  FileOdb<Extremes> get extremes;

  /// The files of values by key.
  FilesOdb<Extremes> get keyed;
}
