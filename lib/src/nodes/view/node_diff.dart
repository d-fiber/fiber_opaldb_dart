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

import 'package:opaldb/src/engine/odb_model_cleanness.dart';
import 'package:opaldb/src/fields/collections/list_odb.dart';
import 'package:opaldb/src/fields/collections/map_odb.dart';
import 'package:opaldb/src/identity/odb_clock.dart';
import 'package:opaldb/src/identity/odb_positions.dart';
import 'package:opaldb/src/nodes/ops/node_entry.dart';
import 'package:opaldb/src/nodes/ops/node_op.dart';
import 'package:opaldb/src/nodes/ops/node_value.dart';
import 'package:opaldb/src/nodes/view/node_flatten.dart';
import 'package:opaldb/src/nodes/view/node_values.dart';
import 'package:opaldb/src/nodes/view/node_view.dart';
import 'package:opaldb/src/schema/odb_field.dart';
import 'package:opaldb/src/schema/odb_model_type.dart';
import 'package:opaldb/src/schema/odb_value_codec.dart';
import 'package:opaldb/src/xml/reading.dart';

/// The operations that turn the document of [view] into [model], a model
/// read from it that a caller changed, each stamped by [clock].
///
/// A value set is a write of its field, a model set a creation of the
/// model and of what it holds, a model removed a removal; an entry added
/// to a list is created at a key between its neighbours, an entry removed
/// is removed, and the entries a sort or a move put out of the order of
/// their keys get new places, those that kept their order keeping theirs.
/// Only what the model reached is walked, and each field changed is
/// compared with what its node holds in the document now: a value set
/// back to what the node holds writes nothing. A sealed field travels as
/// its sealed text, so [model] is sealed first.
///
/// ```dart
/// final store = view.read()..name.set('Uptown');
/// diffNodes(type, view, store, clock); // [NodeSetOp(..., root, 'name', 'Uptown')]
/// ```
List<NodeOp> diffNodes<M extends Object>(
  OdbModelType<M> type,
  NodeView<M> view,
  M model,
  OdbClock clock,
) {
  final save = _Save(view, clock)..diff(type, model, view.rootId);
  return save.ops;
}

/// One save of a model read from a view: what every node it walks shares,
/// the view, the clock and the operations found so far.
final class _Save {
  /// The save of a model read from [view], stamped by [clock].
  _Save(this.view, this.clock);

  /// The view the model reads.
  final NodeView<Object> view;

  /// The clock of the writer, which stamps each operation.
  final OdbClock clock;

  /// The operations found, in the order they were stamped.
  final ops = <NodeOp>[];

  /// Adds the operations that turn the node [id], of [type], into [model].
  void diff<M extends Object>(OdbModelType<M> type, M model, NodeId id) =>
      type.visitFields(_Differ(this, model, id));
}

/// Turns the changes of the fields of one node into operations.
final class _Differ<M extends Object> implements OdbFieldVisitor<M, void> {
  /// The differ of [after], the node [id], for [save].
  _Differ(this.save, this.after, this.id);

  /// The save this node belongs to.
  final _Save save;

  /// The node as the caller changed it.
  final M after;

  /// The id of the node.
  final NodeId id;

  /// The view the model reads.
  NodeView<Object> get _view => save.view;

  /// Adds [op] to the operations of the save.
  void _add(NodeOp op) => save.ops.add(op);

  /// The next stamp of the clock of the writer.
  NodeId _stamp() => save.clock.next();

  /// The place [key] of the field named [name] of this node.
  NodePlace _placeIn(String name, String key) => NodePlace(id, name, key);

  /// The sealed text the field [name] of this node holds in the document,
  /// as the value a node keeps, `null` for none.
  NodeValue _storedSealed(String name) => switch (_view.doc.valueOf(id, name)) {
    NodeSealed(:final text) when text.isNotEmpty => NodeSealed(text),
    _ => null,
  };

  @override
  void value<T extends Object>(OdbValueField<M, T> field) {
    final holder = field.holderOf(after);
    if (!holder.isChanged) return;
    final NodeValue written;
    final NodeValue was;
    if (field.isSealed) {
      written = _sealedValue(holder.sealedText);
      was = _storedSealed(field.storedName);
    } else {
      final clear = holder.clearValue;
      if (clear == null && field.isRequired) {
        throw unsetNodeValue(after, field.name);
      }
      written = _clearValue(field.codec, clear);
      was = _storedClear(field);
    }
    if (written == was) return;
    _add(NodeSetOp(_stamp(), id, field.storedName, written));
  }

  /// The value the field [field] of this node holds in the document, read
  /// and written again through its codec, as a save of the value read
  /// would write it, `null` for none: what the document holds as it is for
  /// a value of another type, which a migration replaces ([isMigrating]).
  NodeValue _storedClear<T extends Object>(OdbValueField<M, T> field) {
    final stored = _view.doc.valueOf(id, field.storedName);
    if (stored == null || stored is NodeSealed) return null;
    try {
      return nodeValueOf(
        field.codec,
        _view.readValue(field.codec, stored, field.name),
      );
    } on OdbReadError {
      if (!isMigrating) rethrow;
      return stored;
    }
  }

  @override
  void object<C extends Object>(OdbObjectField<M, C> field) {
    final holder = field.holderOf(after);
    if (field.isSealed) {
      final text = holder.sealedText;
      if (!holder.isChanged ||
          _sealedValue(text) == _storedSealed(field.storedName)) {
        return;
      }
      _add(NodeSetOp(_stamp(), id, field.storedName, _sealedValue(text)));
      return;
    }
    final held = holder.clearValue;
    final child = _view.childOf(id, field.storedName);
    if (holder.isChanged) {
      if (held == null) {
        if (field.isRequired) throw unsetNodeValue(after, field.name);
        if (child != null) _add(NodeRemoveOp(_stamp(), child));
        return;
      }
      _add(
        nodeCreation(
          field.kind,
          held,
          _placeIn(field.storedName, ''),
          save.clock,
        ),
      );
      return;
    }
    final type = field.kind.asType;
    if (held == null) return;
    if (child == null) {
      // A required model its data did not hold, read as its default: the
      // save gives it a node, so that a change inside it is kept.
      _add(
        nodeCreation(
          field.kind,
          held,
          _placeIn(field.storedName, ''),
          save.clock,
        ),
      );
      return;
    }
    if (type == null) return;
    save.diff(type, held, child);
  }

  @override
  void valueList<V extends Object>(OdbValueListField<M, V> field) {
    final list = field.holderOf(after);
    if (!list.isChanged) return;
    final source = _view.listOf(id, field.storedName);
    _ListPlaces(
      differ: this,
      name: field.storedName,
      list: list,
      entries: source.entries,
      isCopy: identical(viewListOf(list.source), source),
      create: (entry, place) => _add(
        NodeCreateOp(_stamp(), place, {'': nodeValueOf(field.codec, entry)}),
      ),
    ).write();
  }

  @override
  void modelList<C extends Object>(OdbModelListField<M, C> field) {
    final list = field.holderOf(after);
    final source = _view.listOf(id, field.storedName);
    final isCopy = identical(viewListOf(list.source), source);
    if (list.isChanged) {
      _ListPlaces(
        differ: this,
        name: field.storedName,
        list: list,
        entries: source.entries,
        isCopy: isCopy,
        create: (entry, place) =>
            _add(nodeCreation(field.kind, entry, place, save.clock)),
      ).write();
    }
    final type = field.kind.asType;
    if (type == null || !isCopy) return;
    for (final MapEntry(key: origin, value: entry) in list.reached.entries) {
      if (isCleanModel(type, entry) || origin >= source.length) continue;
      save.diff(type, entry, source.idAt(origin));
    }
  }

  @override
  void valueMap<K extends Object, V extends Object>(
    OdbValueMapField<M, K, V> field,
  ) {
    final map = field.holderOf(after);
    if (!map.isChanged) return;
    final ids = _view.keysOf(id, field.storedName);
    final texts = _keyTexts(map, field.keyCodec);
    final moved = _movedKeys(ids.keys, texts);
    _removeKeys(ids, texts);
    for (final MapEntry(:key, :value) in map.entries) {
      final text = field.keyCodec.format(key);
      final node = ids[text];
      final written = nodeValueOf(field.codec, value);
      if (node != null && !moved.contains(text)) {
        final was = _view.readEntry(field.codec, node, field.name);
        if (nodeValueOf(field.codec, was) == written) continue;
        _add(NodeSetOp(_stamp(), node, '', written));
        continue;
      }
      _add(
        NodeCreateOp(_stamp(), _placeIn(field.storedName, text), {'': written}),
      );
    }
  }

  @override
  void modelMap<K extends Object, V extends Object>(
    OdbModelMapField<M, K, V> field,
  ) {
    final map = field.holderOf(after);
    final ids = _view.keysOf(id, field.storedName);
    final type = field.kind.asType;
    final texts = _keyTexts(map, field.keyCodec);
    final moved = _movedKeys(ids.keys, texts);
    _removeKeys(ids, texts);
    for (final MapEntry(:key, :value) in map.entries) {
      final text = field.keyCodec.format(key);
      final node = ids[text];
      if (!moved.contains(text) && map.originOf(key) >= 0 && node != null) {
        if (type != null) save.diff(type, value, node);
        continue;
      }
      _add(
        nodeCreation(
          field.kind,
          value,
          _placeIn(field.storedName, text),
          save.clock,
        ),
      );
    }
  }

  /// The text of each key of [map] through [codec], in the order of the
  /// map, which the keys of its node are compared with.
  static Set<String> _keyTexts<K extends Object, V>(
    MapOdb<K, V> map,
    OdbValueCodec<K> codec,
  ) => {for (final key in map.keys) codec.format(key)};

  /// Adds the removal of the node of each key of [ids], the keys the
  /// document holds by their text, that [kept] no longer holds.
  void _removeKeys(Map<String, NodeId> ids, Set<String> kept) {
    for (final MapEntry(key: text, value: node) in ids.entries) {
      if (!kept.contains(text)) _add(NodeRemoveOp(_stamp(), node));
    }
  }

  /// The value a node keeps for the sealed [text], or `null` for none.
  static NodeValue _sealedValue(String? text) =>
      text == null ? null : NodeSealed(text);

  /// The value a node keeps for [value], written through [codec], or `null`
  /// for none.
  static NodeValue _clearValue<T extends Object>(
    OdbValueCodec<T> codec,
    T? value,
  ) => value == null ? null : nodeValueOf(codec, value);
}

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
/// _ListPlaces(differ: this, name: 'books', list: list, entries: entries,
///     isCopy: true, create: create).write();
/// ```
final class _ListPlaces<E extends Object> {
  /// The places of [list], the list [name] of the node of [differ], which
  /// held [entries], read from them when [isCopy], [create] adding the
  /// creation of a new entry at a place.
  _ListPlaces({
    required this.differ,
    required this.name,
    required this.list,
    required this.entries,
    required this.isCopy,
    required this.create,
  });

  /// The differ of the node that holds the list.
  final _Differ<Object> differ;

  /// The name of the field of the list.
  final String name;

  /// The list as the caller changed it.
  final ListOdb<E> list;

  /// The entries the list held, in order, each with its id and key.
  final List<NodeEntry> entries;

  /// Whether [list] reads the entries [entries], its origins indexes among
  /// them ([ListOdb.source]): a list set whole reads none.
  final bool isCopy;

  /// Adds the creation of a new entry at a place, with its stamp.
  final void Function(E entry, NodePlace place) create;

  /// Adds the operations that give the list the order of [list].
  void write() {
    if (isCopy && _writeInPlace()) return;
    final _Origins(:origins, :added) = _origins();
    _removeDropped(origins);
    final stays = _staying(origins);
    for (final gap in _gaps(stays)) {
      _placeGap(gap, origins, added);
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
    return _Origins(origins, added);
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
        differ._add(NodeRemoveOp(differ._stamp(), entries[origin].id));
      }
    }
  }

  /// Which entries of [list], whose indexes in [entries] are [origins],
  /// keep their place: the longest run of their ranks, unless two entries
  /// of one key it keeps side by side leave no key for those between them
  /// ([_placesFit]), when it is the longest run of their keys instead.
  List<bool> _staying(List<int> origins) {
    final byRank = _longestRun<int>(
      List.generate(origins.length, (index) {
        final origin = origins[index];
        return origin < 0 ? null : origin;
      }),
      (a, b) => a.compareTo(b),
    );
    if (_placesFit(byRank, origins)) return byRank;
    return _longestRun<String>(
      List.generate(
        origins.length,
        (index) => origins[index] < 0 ? null : _keyAt(origins, index),
      ),
      (a, b) => a.compareTo(b),
    );
  }

  /// Whether a key fits between the two entries that stay around each gap
  /// of [stays]: the one before has a smaller key than the one after.
  ///
  /// The entries of a list come sorted by key, so the longest run of their
  /// ranks is the longest run of their keys, found without reading a key;
  /// only two entries a writer gave the same key, which [_longestRun] of
  /// the ranks may keep side by side around a new one, leave no key between
  /// them.
  bool _placesFit(List<bool> stays, List<int> origins) => _gaps(stays).every(
    (gap) =>
        gap.start == 0 ||
        gap.end == stays.length ||
        _keyAt(origins, gap.start - 1).compareTo(_keyAt(origins, gap.end)) < 0,
  );

  /// Gives the entries of [gap], between two that stay, keys from one
  /// chain of this writer: a move for an entry the list held, whose index
  /// [origins] gives, a creation for one [added] or that [list] holds.
  void _placeGap(
    _Gap gap,
    List<int> origins,
    List<E?> added,
  ) {
    final keys = OdbPositions.run(
      gap.start > 0 ? _keyAt(origins, gap.start - 1) : null,
      gap.end < origins.length ? _keyAt(origins, gap.end) : null,
      gap.end - gap.start,
      differ.save.clock.replica,
    );
    var index = gap.start;
    for (final key in keys) {
      final origin = origins[index];
      final place = differ._placeIn(name, key);
      if (origin >= 0) {
        differ._add(NodePlaceOp(differ._stamp(), entries[origin].id, place));
      } else {
        create(added[index] ?? list[index], place);
      }
      index++;
    }
  }

  /// The key the entry at [index] of [list] held, whose index in
  /// [entries] [origins] gives.
  String _keyAt(List<int> origins, int index) => entries[origins[index]].key;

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
        differ._add(NodeRemoveOp(differ._stamp(), entries[origin].id));
      }
      for (var entry = 0; entry < inserted.length; entry++) {
        create(inserted[entry], differ._placeIn(name, keys[at][entry]));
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
      groups.add(_Group(next, start, inserted));
      inserted = [];
      next = start + list.pieceLength(piece);
    }
    groups.add(_Group(next, entries.length, inserted));
    return groups;
  }

  /// The keys of the entries [group] inserts, between the entries around
  /// it, or `null` when those two share a key, which leaves none between.
  List<String>? _keysOf(_Group<E> group) {
    final _Group(:start, :end, :inserted) = group;
    if (inserted.isEmpty) return const [];
    final previous = start > 0 ? entries[start - 1].key : null;
    final following = end < entries.length ? entries[end].key : null;
    if (previous != null &&
        following != null &&
        previous.compareTo(following) >= 0) {
      return null;
    }
    return OdbPositions.run(
      previous,
      following,
      inserted.length,
      differ.save.clock.replica,
    );
  }
}

/// The keys of [after], a map read where the keys were [before], that a
/// caller removed and set again, which a read map moves to its end: those that
/// come after a key that came after them in [before].
Set<K> _movedKeys<K>(Iterable<K> before, Iterable<K> after) {
  final places = <K, int>{};
  var index = 0;
  for (final key in before) {
    places[key] = index++;
  }
  final moved = <K>{};
  var highest = -1;
  for (final key in after) {
    final place = places[key];
    if (place == null) continue;
    if (place < highest) {
      moved.add(key);
    } else {
      highest = place;
    }
  }
  return moved;
}

/// The runs of entries [stays] does not keep, each from its first index
/// to the index past its last.
///
/// ```dart
/// _gaps([true, false, false, true, false]); // _Gap(1, 3), _Gap(4, 5)
/// ```
Iterable<_Gap> _gaps(List<bool> stays) sync* {
  var index = 0;
  while (index < stays.length) {
    if (stays[index]) {
      index++;
      continue;
    }
    var end = index;
    while (end < stays.length && !stays[end]) {
      end++;
    }
    yield _Gap(index, end);
    index = end;
  }
}

/// Which of [keys], `null` left out, form the longest run in strictly
/// increasing order by [compare]: the entries that keep their place.
List<bool> _longestRun<T extends Object>(
  List<T?> keys,
  int Function(T a, T b) compare,
) {
  final tails = <int>[];
  final previous = List<int>.filled(keys.length, -1);
  for (var index = 0; index < keys.length; index++) {
    final key = keys[index];
    if (key == null) continue;
    var low = 0;
    var high = tails.length;
    while (low < high) {
      final middle = (low + high) >> 1;
      if (compare(keys[tails[middle]]!, key) < 0) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    if (low > 0) previous[index] = tails[low - 1];
    if (low == tails.length) {
      tails.add(index);
    } else {
      tails[low] = index;
    }
  }
  final run = List.filled(keys.length, false);
  for (var at = tails.isEmpty ? -1 : tails.last; at >= 0; at = previous[at]) {
    run[at] = true;
  }
  return run;
}

/// Where each entry of a changed list comes from ([_ListPlaces._origins]),
/// the two lists side by side, one item per entry of the list.
final class _Origins<E> {
  /// The origins [origins], with the entries [added].
  const _Origins(this.origins, this.added);

  /// The index in the entries the list held of each entry, `-1` for an
  /// entry added, or for any entry of a list that reads no entries.
  final List<int> origins;

  /// Each entry added, at the index of its origin `-1`, `null` for an entry
  /// the list held, which the list itself gives.
  final List<E?> added;
}

/// A run of consecutive entries of a list that do not keep their place
/// ([_gaps]), from [start] to the index past its last.
final class _Gap {
  /// The run from [start] to [end], [end] excluded.
  const _Gap(this.start, this.end);

  /// The index of the first entry of the run.
  final int start;

  /// The index past the last entry of the run.
  final int end;
}

/// A piece of a list that only inserted and removed entries
/// ([_ListPlaces._groups]): the entries it held from [start] to [end] that
/// it dropped, then the entries [inserted] in their place.
final class _Group<E> {
  /// The group that drops the entries from [start] to [end] and inserts
  /// [inserted].
  const _Group(this.start, this.end, this.inserted);

  /// The index, among the entries the list held, of the first entry
  /// dropped, or of the entry the insertion comes before when none is.
  final int start;

  /// The index past the last entry dropped, [start] when none is.
  final int end;

  /// The entries inserted after those dropped, in order, maybe none.
  final List<E> inserted;
}
