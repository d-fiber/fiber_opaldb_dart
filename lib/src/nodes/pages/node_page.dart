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

import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:opaldb/src/identity/odb_stamp.dart';
import 'package:opaldb/src/nodes/ops/node_bytes.dart';
import 'package:opaldb/src/nodes/ops/node_entry.dart';
import 'package:opaldb/src/nodes/ops/node_op.dart';
import 'package:opaldb/src/nodes/ops/node_value.dart';
import 'package:opaldb/src/nodes/ops/node_writers.dart';
import 'package:opaldb/src/nodes/pages/native.dart';

/// A run of consecutive entries of one list of a document, with everything
/// they hold, kept as the bytes a compaction wrote until a read needs them.
///
/// A journal compacted from a list of a million books holds a thousand
/// pages of a thousand books each. A reader takes in each page by what its
/// head says, the field it belongs to, the keys of its first and last
/// entries, how many entries it holds, the latest stamp of each writer it
/// holds operations of and which nodes it may hold, and decodes it only
/// when a read reaches one of its entries or a write reaches one of its
/// nodes: opening the list and reading one book decodes one page. A page
/// no write reached is copied as it is by the next compaction, and a side
/// that knows what it holds ([isKnownBy]) is not sent it. Two writers who
/// compacted the same entries write the same bytes, so a page met in two
/// journals ([digest]) is taken once.
///
/// ```dart
/// final page = NodePage.of(
///   parent: bookstore,
///   field: 'books',
///   first: 'a0',
///   last: 'a2',
///   count: 3,
///   ops: creations,
/// );
/// page.covers('a1'); // true
/// page.read(); // the creations, decoded
/// ```
final class NodePage {
  /// The page of [count] live entries of the list [field] of [parent],
  /// keyed from [first] to [last], whose operations [body] holds, encoded.
  NodePage({
    required this.parent,
    required this.field,
    required this.first,
    required this.last,
    required this.count,
    required this.removals,
    required this.latests,
    required this.filter,
    required this.digest,
    required this.body,
    this.isDeflated = false,
  });

  /// The page of the entries of the list [field] of [parent] whose
  /// operations are [ops], [count] of them live, keyed from [first] to
  /// [last].
  factory NodePage.of({
    required NodeId parent,
    required String field,
    required String first,
    required String last,
    required int count,
    required List<NodeOp> ops,
  }) {
    final out = NodeWriter();
    final writers = NodeWriters();
    out.uint(ops.length);
    final latests = <String, OdbStamp>{};
    final ids = <NodeId>[];
    var removals = 0;
    for (final op in ops) {
      if (op is NodeRemoveOp) removals++;
      op.write(out, writers);
      _latestsOf(op, latests);
      _idsOf(op, ids);
    }
    final body = deflated(out.toBytes());
    return NodePage(
      parent: parent,
      field: field,
      first: first,
      last: last,
      count: count,
      removals: removals,
      latests: [...latests.values],
      filter: NodeIdFilter.of(ids),
      digest: digestOf(body),
      body: body,
      isDeflated: true,
    );
  }

  /// The page [write] wrote.
  ///
  /// Throws a [FormatException] for bytes that are no page.
  factory NodePage.readFrom(
    NodeReader input,
    NodeWriters writers, {
    required bool isDeflated,
  }) {
    final parent = writers.readStamp(input);
    final field = writers.readName(input);
    final first = input.text();
    final last = input.text();
    final count = input.uint();
    final removals = input.uint();
    final latests = [
      for (var index = input.uint(); index > 0; index--)
        writers.readStamp(input),
    ];
    final filter = NodeIdFilter.readFrom(input);
    final digest = input.take(32);
    final body = input.take(input.uint());
    return NodePage(
      parent: parent,
      field: field,
      first: first,
      last: last,
      count: count,
      removals: removals,
      latests: latests,
      filter: filter,
      digest: digest,
      body: body,
      isDeflated: isDeflated,
    );
  }

  /// The node that holds the list.
  final NodeId parent;

  /// The name of the list, as the XML names it.
  final String field;

  /// The position key of the first entry, removed ones included.
  final String first;

  /// The position key of the last entry, removed ones included.
  final String last;

  /// How many entries of the page are not removed.
  final int count;

  /// How many removals the page holds, which a compaction decodes the page
  /// to forget once every writer is past them.
  final int removals;

  /// The latest stamp of each writer whose operations the page holds, one
  /// per writer, which a store meets and its clock observes before the page
  /// is decoded.
  final List<OdbStamp> latests;

  /// The latest stamp an operation of the page holds.
  OdbStamp get latest => latests.fold(
    OdbStamp.zero,
    (latest, stamp) => stamp.isAfter(latest) ? stamp : latest,
  );

  /// The nodes the operations of the page touch, which a write checks
  /// before it applies, so that it never misses one that lives here.
  final NodeIdFilter filter;

  /// The SHA-256 of [body], the same for the same entries compacted by two
  /// writers.
  final Uint8List digest;

  /// The operations of the page, encoded with a table of writers and names
  /// of its own, so that the page reads alone and a compaction copies it
  /// as it is, compressed when [isDeflated].
  final Uint8List body;

  /// Whether [body] is compressed by raw DEFLATE, as every page a
  /// compaction writes is; a page of an older journal is not.
  ///
  /// The entries of one list repeat their field names, their writers and
  /// much of their text, and DEFLATE takes a page of a thousand books to
  /// about a fifth of its bytes. A page is compressed alone, as a block of
  /// RocksDB is, so that a read inflates the page it opens and no other,
  /// and a reader keeps the compressed bytes of the pages it has not read.
  final bool isDeflated;

  /// The entries of the page, in order, as they were when it was decoded:
  /// the order a view taken before then reads.
  List<NodeEntry>? entries;

  /// The name of the journal the page was read from, which an error in its
  /// body names.
  String source = 'a journal';

  /// Whether the page was decoded into its document.
  bool get isRead => entries != null;

  /// The operations of the page, decoded.
  ///
  /// Throws a [FormatException] for a body that holds no operations, or
  /// whose digest is no longer [digest]: a page changed on the disk since a
  /// compaction wrote it.
  List<NodeOp> read() {
    final actual = digestOf(body);
    for (var at = 0; at < 32; at++) {
      if (actual[at] != digest[at]) throw const FormatException('Changed');
    }
    final input = NodeReader(isDeflated ? inflated(body) : body);
    final writers = NodeWriters();
    final count = input.uint();
    final ops = [
      for (var index = 0; index < count; index++) NodeOp.read(input, writers),
    ];
    if (!input.isDone) throw const FormatException('Page longer than its ops');
    return ops;
  }

  /// Whether a side that knows each writer up to its stamp in [known] holds
  /// every operation of the page already, so that it needs none of them.
  ///
  /// ```dart
  /// page.isKnownBy(const {}); // false
  /// page.isKnownBy(store.known); // true once the side read this page
  /// ```
  bool isKnownBy(Map<String, OdbStamp> known) => latests.every((stamp) {
    final held = known[stamp.replica];
    return held != null && !stamp.isAfter(held);
  });

  /// Whether [key] lies between the first and the last key of the page.
  bool covers(String key) =>
      first.compareTo(key) <= 0 && key.compareTo(last) <= 0;

  /// Whether the keys of the page and those of [other] meet.
  bool meets(NodePage other) =>
      first.compareTo(other.last) <= 0 && other.first.compareTo(last) <= 0;

  /// Writes the head and the body of this page, the parent through
  /// [writers] of the journal.
  void write(NodeWriter out, NodeWriters writers) {
    writers
      ..writeStamp(out, parent)
      ..writeName(out, field);
    out
      ..text(first)
      ..text(last)
      ..uint(count)
      ..uint(removals)
      ..uint(latests.length);
    for (final stamp in latests) {
      writers.writeStamp(out, stamp);
    }
    filter.write(out);
    out
      ..bytes(digest)
      ..uint(body.length)
      ..bytes(body);
  }

  /// [bytes] compressed by raw DEFLATE at level 6, which [inflated] takes
  /// back; the same bytes always give the same output, on any machine and
  /// with any version of the Dart SDK, so that two writers who compacted
  /// the same entries write the same page.
  ///
  /// The compressor is the one of the engine (`NodePage::deflated` of the
  /// crate `opaldb-core`), frozen: its output is the one `ZLibEncoder(raw:
  /// true)` of `dart:io` gave every page written before, but the zlib of
  /// the SDK may change from one version to the next, and a page whose
  /// bytes moved would lose its digest. The bytes are compressed where
  /// they lie, by a leaf call, and only the compressed ones are copied.
  ///
  /// Throws a [StateError] in the one case the engine refuses, a panic
  /// inside it.
  ///
  /// ```dart
  /// NodePage.inflated(NodePage.deflated(bytes)); // bytes
  /// ```
  static Uint8List deflated(Uint8List bytes) {
    final output = Uint8List(opaldbPageDeflateBound(bytes.length));
    final written = Uint64List(1);
    final code = opaldbPageDeflate(
      bytes.address,
      bytes.length,
      output.address,
      output.length,
      written.address,
    );
    if (code != 0) throw StateError('The engine compressed no page: $code');
    return output.sublist(0, written[0]);
  }

  /// [bytes], compressed by [deflated], as they were.
  ///
  /// Throws a [FormatException] for bytes that do not inflate.
  static Uint8List inflated(Uint8List bytes) {
    try {
      return Uint8List.fromList(_inflate.convert(bytes));
    } on FileSystemException {
      throw const FormatException('No compressed page');
    }
  }

  /// The decoder of [inflated].
  static final _inflate = ZLibDecoder(raw: true);

  /// The digest of [body], 32 bytes.
  static Uint8List digestOf(Uint8List body) =>
      Uint8List.fromList(sha256.convert(body).bytes);

  /// Keeps in [latests], by writer, the latest stamp of [op] and of the
  /// creations it holds.
  static void _latestsOf(NodeOp op, Map<String, OdbStamp> latests) {
    final held = latests[op.stamp.replica];
    if (held == null || op.stamp.isAfter(held)) {
      latests[op.stamp.replica] = op.stamp;
    }
    if (op is NodeCreateOp) {
      for (final inner in op.inner) {
        _latestsOf(inner, latests);
      }
    }
  }

  /// Adds to [ids] every node [op] touches.
  static void _idsOf(NodeOp op, List<NodeId> ids) {
    switch (op) {
      case NodeCreateOp(:final id, :final inner):
        ids.add(id);
        for (final held in inner) {
          _idsOf(held, ids);
        }
      case NodeSetOp(:final node) ||
          NodePlaceOp(:final node) ||
          NodeRemoveOp(:final node):
        ids.add(node);
      case NodeRootOp():
    }
  }
}

/// The nodes a page may hold, as a Bloom filter: a node of the page is
/// always said held, another one rarely, about one in a thousand.
///
/// It lets a write tell, without decoding a page, whether one of the nodes
/// it touches may live there: sixteen bits per node, six of them set by
/// each, so a page of a thousand books and their titles takes four
/// kilobytes.
///
/// ```dart
/// final filter = NodeIdFilter.of([id]);
/// filter.mayHold(id); // true
/// ```
final class NodeIdFilter {
  /// The filter whose bits are [bits].
  NodeIdFilter(this.bits);

  /// The filter of [ids].
  factory NodeIdFilter.of(List<NodeId> ids) {
    final filter = NodeIdFilter(
      Uint8List(((ids.length * 16 + 7) >> 3).clamp(8, 1 << 24)),
    );
    for (final id in ids) {
      filter._positions(id, filter._set);
    }
    return filter;
  }

  /// The filter [write] wrote.
  ///
  /// Throws a [FormatException] for a filter of no bytes, which
  /// [NodeIdFilter.of] never writes, so that only a forged page holds one:
  /// [mayHold] would divide by its size of zero, and the error would not be
  /// one that the reading of a journal drops the record for.
  factory NodeIdFilter.readFrom(NodeReader input) {
    final bits = input.take(input.uint());
    if (bits.isEmpty) throw const FormatException('No filter');
    return NodeIdFilter(bits);
  }

  /// The number of bits each node sets.
  static const _hashes = 6;

  /// The bits of the filter.
  final Uint8List bits;

  /// Whether [id] may be one of the nodes of the filter.
  bool mayHold(NodeId id) {
    var held = true;
    _positions(id, (bit) {
      if (bits[bit >> 3] & (1 << (bit & 7)) == 0) held = false;
    });
    return held;
  }

  /// Sets the bit [bit].
  void _set(int bit) => bits[bit >> 3] |= 1 << (bit & 7);

  /// Calls [visit] with each bit of [id], from two hashes of its time,
  /// counter and writer, each mixed by the finalizer of murmur3, so that
  /// two stamps a counter apart set unrelated bits; the same on every
  /// machine, unlike `Object.hashCode`.
  void _positions(NodeId id, void Function(int bit) visit) {
    final first = hashOf(id);
    final second = _mix(first ^ 0x9E3779B9) | 1;
    final size = bits.length * 8;
    for (var index = 0; index < _hashes; index++) {
      visit((first + index * second) % size);
    }
  }

  /// A hash of [id] over 32 bits, from its time, counter and writer, each
  /// mixed by the finalizer of murmur3, so that two stamps a counter apart
  /// hash apart; the same on every machine, unlike `Object.hashCode`.
  ///
  /// A filter draws its bits from it, and a compaction cuts its pages after
  /// the entries whose hash a page size divides, so that two writers cut
  /// the same pages from the same entries.
  ///
  /// ```dart
  /// NodeIdFilter.hashOf(id) == NodeIdFilter.hashOf(id); // on any machine
  /// ```
  static int hashOf(NodeId id) {
    var writer = 0x811c9dc5;
    for (final unit in id.replica.codeUnits) {
      writer = ((writer ^ unit) * 0x01000193) & 0xFFFFFFFF;
    }
    final wall = _mix((id.wall & 0xFFFFFFFF) ^ _mix(id.wall >>> 32));
    return _mix(writer ^ _mix(id.counter ^ wall));
  }

  /// The finalizer of murmur3, which spreads every bit of [value], 32 bits,
  /// over all 32 bits of the result.
  static int _mix(int value) {
    var mixed = value ^ (value >>> 16);
    mixed = (mixed * 0x85EBCA6B) & 0xFFFFFFFF;
    mixed ^= mixed >>> 13;
    mixed = (mixed * 0xC2B2AE35) & 0xFFFFFFFF;
    return mixed ^ (mixed >>> 16);
  }

  /// Writes the bits after their count.
  void write(NodeWriter out) => out
    ..uint(bits.length)
    ..bytes(bits);
}
