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

import '../../fields/collections/list_odb.dart';
import '../../identity/odb_clock.dart';
import '../../identity/odb_positions.dart';
import '../ops/node_entry.dart';
import '../ops/node_op.dart';
import '../ops/node_value.dart';
import 'list_runs.dart';

/// The operations that give one list of one node the order of a list read
/// from it: removals for the entries it no longer holds, new places for those
/// out of order, and creations for the new ones; a list set whole, no
/// longer read from the node, removes all of them.
///
/// The entries kept in place are the longest run that is already in the
/// order of its keys, so a move or a sort writes the fewest places.
///
/// The entries between two that stay take their keys together, from a
/// chain of this writer (`OdbPositions.run`), so that another writer
/// inserting at the same place, in one save or in several, sees the
/// entries of each side by side and not dealt out in turn.
///
/// ```dart
/// ListPlaces(parent: store, name: 'books', clock: clock, ops: ops,
///     list: list, entries: entries, isCopy: true, create: create).write();
/// ```
final class ListPlaces<E extends Object> {
  /// The node that holds the list.
  final NodeId parent;

  /// The name of the field of the list.
  final String name;

  /// The clock of the writer, which stamps each operation.
  final OdbClock clock;

  /// The operations of the save, which this adds to.
  final List<NodeOp> ops;

  /// The list as the caller changed it.
  final ListOdb<E> list;

  /// The entries the list held, in order, each with its id and key.
  final List<NodeEntry> entries;

  /// Whether [list] reads the entries [entries], its origins indexes among
  /// them ([ListOdb.source]): a list set whole reads none.
  final bool isCopy;

  /// Adds the creation of a new entry at a place, with its stamp.
  final void Function(E entry, NodePlace place) create;

  /// The places of [list], the list [name] of [parent], which held
  /// [entries], read from them when [isCopy], each operation stamped by
  /// [clock] and added to [ops], [create] adding the creation of a new
  /// entry at a place.
  ListPlaces({
    required this.parent,
    required this.name,
    required this.clock,
    required this.ops,
    required this.list,
    required this.entries,
    required this.isCopy,
    required this.create,
  });

  /// Adds [op] to the operations of the save.
  void _add(NodeOp op) => ops.add(op);

  /// The next stamp of the clock of the writer.
  NodeId _stamp() => clock.next();

  /// The place [key] in the list.
  NodePlace _placeAt(String key) => NodePlace(parent: parent, field: name, key: key);

  /// Adds the operations that give the list the order of [list].
  void write() {
    if (isCopy && _writeInPlace()) return;
    final _Origins(:origins, :added) = _origins();
    _removeDropped(origins);
    final stays = _staying(origins);
    for (final gap in gapsOf(stays)) {
      _placeGap(gap: gap, origins: origins, added: added);
    }
  }

  /// The index in [entries] of each entry of [list], `-1` for an entry
  /// added or a list that reads no entries, with the entry itself for each one
  /// added, `null` for the others.
  _Origins<E> _origins() {
    final origins = <int>[];
    final added = <E?>[];
    for (var piece = 0; piece < list.pieceCount; piece++) {
      final inserted = list.pieceEntries(piece);
      if (inserted != null) {
        for (final entry in inserted) {
          origins.add(-1);
          added.add(entry);
        }
        continue;
      }
      final first = list.pieceStart(piece);
      for (var at = 0; at < list.pieceLength(piece); at++) {
        origins.add(isCopy ? first + at : -1);
        added.add(null);
      }
    }
    return _Origins(origins: origins, added: added);
  }

  /// Adds the removal of each entry of [entries] that no index of
  /// [origins] names.
  void _removeDropped(List<int> origins) {
    final kept = List.filled(entries.length, false);
    for (final origin in origins) {
      if (origin >= 0) kept[origin] = true;
    }
    for (var origin = 0; origin < entries.length; origin++) {
      if (!kept[origin]) {
        _add(NodeRemoveOp(_stamp(), node: entries[origin].id));
      }
    }
  }

  /// Which entries of [list], whose indexes in [entries] are [origins],
  /// keep their place: the longest run of their ranks, unless two entries
  /// of one key it keeps side by side leave no key for those between them
  /// ([_placesFit]), when it is the longest run of their keys instead.
  List<bool> _staying(List<int> origins) {
    final byRank = longestRun<int>(
      keys: List.generate(origins.length, (index) {
        final origin = origins[index];
        return origin < 0 ? null : origin;
      }),
      compare: (a, b) => a.compareTo(b),
    );
    if (_placesFit(byRank, origins: origins)) return byRank;
    return longestRun<String>(
      keys: List.generate(
        origins.length,
        (index) => origins[index] < 0 ? null : _keyAt(origins: origins, index: index),
      ),
      compare: (a, b) => a.compareTo(b),
    );
  }

  /// Whether a key fits between the two entries that stay around each gap
  /// of [stays]: the one before has a smaller key than the one after.
  ///
  /// The entries of a list come sorted by key, so the longest run of their
  /// ranks is the longest run of their keys, found without reading a key;
  /// only two entries a writer gave the same key, which [longestRun] of
  /// the ranks may keep side by side around a new one, leave no key between
  /// them.
  bool _placesFit(List<bool> stays, {required List<int> origins}) => gapsOf(stays).every(
    (gap) =>
        gap.start == 0 ||
        gap.end == stays.length ||
        _keyAt(origins: origins, index: gap.start - 1).compareTo(_keyAt(origins: origins, index: gap.end)) < 0,
  );

  /// Gives the entries of [gap], between two that stay, keys from one
  /// chain of this writer: a move for an entry the list held, whose index
  /// [origins] gives, a creation for one [added] or that [list] holds.
  void _placeGap({required ListGap gap, required List<int> origins, required List<E?> added}) {
    final keys = OdbPositions.run(
      before: gap.start > 0 ? _keyAt(origins: origins, index: gap.start - 1) : null,
      after: gap.end < origins.length ? _keyAt(origins: origins, index: gap.end) : null,
      count: gap.end - gap.start,
      writer: clock.replica,
    );
    var index = gap.start;
    for (final key in keys) {
      final origin = origins[index];
      final place = _placeAt(key);
      if (origin >= 0) {
        _add(NodePlaceOp(_stamp(), node: entries[origin].id, place: place));
      } else {
        create(added[index] ?? list[index], place);
      }
      index++;
    }
  }

  /// The key the entry at [index] of [list] held, whose index in
  /// [entries] [origins] gives.
  String _keyAt({required List<int> origins, required int index}) => entries[origins[index]].key;

  /// Adds what [write] adds when [list] only inserted and removed entries
  /// of [entries], working run by run of its pieces instead of entry by
  /// entry, and says whether it did; it adds nothing, and says no, for a
  /// list that moved or sorted an entry, or that inserts between two
  /// entries of one key, which [write] takes entry by entry.
  ///
  /// Inserting one book into a list of a million holds three pieces, the
  /// books before, the new one and the books after: the save reads the keys
  /// of the two books around the new one, and nothing else.
  bool _writeInPlace() {
    final groups = _groups();
    if (groups == null) return false;
    final keys = <List<String>>[];
    for (final group in groups) {
      final groupKeys = _keysOf(group);
      if (groupKeys == null) return false;
      keys.add(groupKeys);
    }
    for (var at = 0; at < groups.length; at++) {
      final _Group(:start, :end, :inserted) = groups[at];
      for (var origin = start; origin < end; origin++) {
        _add(NodeRemoveOp(_stamp(), node: entries[origin].id));
      }
      for (var entry = 0; entry < inserted.length; entry++) {
        create(inserted[entry], _placeAt(keys[at][entry]));
      }
    }
    return true;
  }

  /// The pieces of [list] as groups, each the entries of [entries] from
  /// `start` to `end` it dropped, and the entries `inserted` after them,
  /// or `null` when a piece goes back in [entries], a move.
  List<_Group<E>>? _groups() {
    final groups = <_Group<E>>[];
    var next = 0;
    var inserted = <E>[];
    for (var piece = 0; piece < list.pieceCount; piece++) {
      final added = list.pieceEntries(piece);
      if (added != null) {
        inserted = [...inserted, ...added];
        continue;
      }
      final start = list.pieceStart(piece);
      if (start < next) return null;
      groups.add(_Group(start: next, end: start, inserted: inserted));
      inserted = [];
      next = start + list.pieceLength(piece);
    }
    groups.add(_Group(start: next, end: entries.length, inserted: inserted));
    return groups;
  }

  /// The keys of the entries [group] inserts, between the entries around
  /// it, or `null` when those two share a key, which leaves none between.
  List<String>? _keysOf(_Group<E> group) {
    final _Group(:start, :end, :inserted) = group;
    if (inserted.isEmpty) return const [];
    final previous = start > 0 ? entries[start - 1].key : null;
    final following = end < entries.length ? entries[end].key : null;
    if (previous != null && following != null && previous.compareTo(following) >= 0) return null;
    return OdbPositions.run(
      before: previous,
      after: following,
      count: inserted.length,
      writer: clock.replica,
    );
  }
}

/// Where each entry of a changed list comes from ([ListPlaces._origins]),
/// the two lists side by side, one item per entry of the list.
final class _Origins<E> {
  /// The index in the entries the list held of each entry, `-1` for an
  /// entry added, or for any entry of a list that reads no entries.
  final List<int> origins;

  /// Each entry added, at the index of its origin `-1`, `null` for an entry
  /// the list held, which the list itself gives.
  final List<E?> added;

  /// The origins [origins], with the entries [added].
  const _Origins({required this.origins, required this.added});
}

/// A piece of a list that only inserted and removed entries
/// ([ListPlaces._groups]): the entries it held from [start] to [end] that
/// it dropped, then the entries [inserted] in their place.
final class _Group<E> {
  /// The index, among the entries the list held, of the first entry
  /// dropped, or of the entry the insertion comes before when none is.
  final int start;

  /// The index past the last entry dropped, [start] when none is.
  final int end;

  /// The entries inserted after those dropped, in order, maybe none.
  final List<E> inserted;

  /// The group that drops the entries from [start] to [end] and inserts
  /// [inserted].
  const _Group({required this.start, required this.end, required this.inserted});
}
