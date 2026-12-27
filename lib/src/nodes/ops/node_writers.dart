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

import '../../identity/odb_stamp.dart';
import 'node_bytes.dart';

/// The writers and the names of fields a file of operations names, each by
/// its index, so that a stamp takes a few bytes instead of the 22
/// characters of its writer, and a field of a million books is named once.
///
/// A writer or a name is written whole the first time a file names it,
/// then by its index: a reader of the file meets them in the same order,
/// and shares one [String] for each name it reads, which a document then
/// holds once instead of once per node.
final class NodeWriters {
  /// The index of each writer met, by its id.
  final _indexes = <String, int>{};

  /// The writers met, in order.
  final _ids = <String>[];

  /// The index of each name of a field met, by the name.
  final _nameIndexes = <String, int>{};

  /// The names of fields met, in order, each one [String] that every read
  /// of it shares.
  final _names = <String>[];

  /// The number of writers met.
  int get length => _ids.length;

  /// Writes [stamp]: its writer, by index after its first time, then its
  /// time and counter.
  void writeStamp(NodeWriter out, {required OdbStamp stamp}) {
    final index = _indexes[stamp.replica];
    if (index == null) {
      _indexes[stamp.replica] = _ids.length;
      _ids.add(stamp.replica);
      out
        ..uint(0)
        ..text(stamp.replica);
    } else {
      out.uint(index + 1);
    }
    out
      ..uint(stamp.wall)
      ..uint(stamp.counter);
  }

  /// The stamp [writeStamp] wrote.
  ///
  /// Throws a [FormatException] for a writer no earlier stamp named.
  OdbStamp readStamp(NodeReader input) {
    final index = input.uint();
    final String replica;
    if (index == 0) {
      replica = input.text();
      _indexes[replica] = _ids.length;
      _ids.add(replica);
    } else {
      if (index > _ids.length) throw const FormatException('No writer');
      replica = _ids[index - 1];
    }
    return OdbStamp(wall: input.uint(), counter: input.uint(), replica: replica);
  }

  /// Writes [name], the name of a field: in full the first time, then by
  /// its index, since a list of a million books names `author` and `title`
  /// a million times.
  void writeName(NodeWriter out, {required String name}) {
    final index = _nameIndexes[name];
    if (index == null) {
      _nameIndexes[name] = _names.length;
      _names.add(name);
      out
        ..uint(0)
        ..text(name);
    } else {
      out.uint(index + 1);
    }
  }

  /// The name [writeName] wrote, the same [String] each time it comes back.
  ///
  /// Throws a [FormatException] for an index no earlier name took.
  String readName(NodeReader input) {
    final index = input.uint();
    if (index == 0) {
      final name = input.text();
      _nameIndexes[name] = _names.length;
      _names.add(name);
      return name;
    }
    if (index > _names.length) throw const FormatException('No name');
    return _names[index - 1];
  }
}
