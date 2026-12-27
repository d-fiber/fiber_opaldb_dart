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

// coverage:ignore-file

/// The C functions of a document of nodes in the engine of `opaldb`, as
/// `dart:ffi` calls them.
///
/// Each function is the one of the same name in the crate `opaldb-ffi` of
/// `fiber_opaldb_core`, found in the library that the build hook of
/// `fiber_opaldb` hands to the Dart build as the code asset
/// `package:fiber_opaldb/native`; this package holds no library. A document is
/// named by a handle, a number the engine checks at each call, so that one
/// freed or made up is refused rather than read. Every operation, node and
/// field crosses in the bytes of the operations, and every answer is written
/// into a buffer the caller hands, its length at `written`: an answer longer
/// than the buffer gives -5 and stays until [opaldbDocAnswer] copies it.
///
/// A call whose work is bounded, a value, a slot, a node, a lookup, is a
/// leaf call, the cheapest `dart:ffi` makes. A call whose work grows with
/// the document or with the bytes it takes, applying operations, an order,
/// the keys of a map, a window of entries, forgetting nodes, copying an
/// answer, is not: a leaf call keeps its thread from the garbage collector
/// until it returns, and a collection waits for every thread of the group,
/// so that every isolate of the program would wait for an apply of a
/// million books. Every buffer lives in native memory, which the collector
/// never moves.
@DefaultAsset('package:fiber_opaldb/native')
library;

import 'dart:ffi';

/// A new document, empty, and its handle, or zero when the engine holds
/// four million already.
@Native<Uint64 Function()>(symbol: 'opaldb_doc_new', isLeaf: true)
external int opaldbDocNew();

/// Frees the document whose handle [handle] carries as its address; a
/// handle freed already frees nothing. A finalizer calls it.
@Native<Void Function(Pointer<Void>)>(symbol: 'opaldb_doc_free')
external void opaldbDocFree(Pointer<Void> handle);

/// Applies the operations of the [length] bytes at [ops], writes at
/// [changed], which has room for [capacity] flags, a one for each that
/// changed the document and a zero for each that did not, for as many as
/// it has room for, and gives their number; gives a negative code for bytes
/// that are no operations, those before them applied.
@Native<Int32 Function(Uint64, Pointer<Uint8>, Size, Pointer<Uint8>, Size)>(
  symbol: 'opaldb_doc_apply',
)
external int opaldbDocApply(
  int handle,
  Pointer<Uint8> ops,
  int length,
  Pointer<Uint8> changed,
  int capacity,
);

/// Applies the operations of one file, the [length] bytes at [ops] written
/// by a table of names of their own, writes at [changed] a flag for each
/// of the first [capacity], and gives their number, or a negative code for
/// bytes that are no operations, those before them applied.
@Native<Int32 Function(Uint64, Pointer<Uint8>, Size, Pointer<Uint8>, Size)>(
  symbol: 'opaldb_doc_apply_file',
)
external int opaldbDocApplyFile(
  int handle,
  Pointer<Uint8> ops,
  int length,
  Pointer<Uint8> changed,
  int capacity,
);

/// Gives one when the document holds the one operation of the [length]
/// bytes at [op] already, zero when it does not.
@Native<Int32 Function(Uint64, Pointer<Uint8>, Size)>(
  symbol: 'opaldb_doc_has_applied',
  isLeaf: true,
)
external int opaldbDocHasApplied(int handle, Pointer<Uint8> op, int length);

/// The number of operations that changed the document, or a negative code.
@Native<Int64 Function(Uint64)>(symbol: 'opaldb_doc_length', isLeaf: true)
external int opaldbDocLength(int handle);

/// Writes the write of the root as an operation, or nothing before one.
@Native<Int32 Function(Uint64, Pointer<Uint8>, Size, Pointer<Uint64>)>(
  symbol: 'opaldb_doc_root',
  isLeaf: true,
)
external int opaldbDocRoot(
  int handle,
  Pointer<Uint8> out,
  int capacity,
  Pointer<Uint64> written,
);

/// Writes the latest stamp applied.
@Native<Int32 Function(Uint64, Pointer<Uint8>, Size, Pointer<Uint64>)>(
  symbol: 'opaldb_doc_latest',
  isLeaf: true,
)
external int opaldbDocLatest(
  int handle,
  Pointer<Uint8> out,
  int capacity,
  Pointer<Uint64> written,
);

/// Writes the value of the field that the [length] bytes at [query] name,
/// a node then the name of its field, the null value for none.
@Native<
  Int32 Function(
    Uint64,
    Pointer<Uint8>,
    Size,
    Pointer<Uint8>,
    Size,
    Pointer<Uint64>,
  )
>(symbol: 'opaldb_doc_value', isLeaf: true)
external int opaldbDocValue(
  int handle,
  Pointer<Uint8> query,
  int length,
  Pointer<Uint8> out,
  int capacity,
  Pointer<Uint64> written,
);

/// Writes the entries of the list that the [length] bytes at [query] name,
/// their number then each node and its key, and gives zero; or gives one,
/// writing nothing, when the caller holds the order the document gave
/// last for that list, [held] 1 rather than 0, and the list has not
/// changed since. The C side takes a `bool`, which every ABI Dart runs on
/// passes as this one byte.
@Native<
  Int32 Function(
    Uint64,
    Pointer<Uint8>,
    Size,
    Uint8,
    Pointer<Uint8>,
    Size,
    Pointer<Uint64>,
  )
>(symbol: 'opaldb_doc_order')
external int opaldbDocOrder(
  int handle,
  Pointer<Uint8> query,
  int length,
  int held,
  Pointer<Uint8> out,
  int capacity,
  Pointer<Uint64> written,
);

/// Writes the node that the object field, or the key of a map, the
/// [length] bytes at [query] name holds, or nothing for none.
@Native<
  Int32 Function(
    Uint64,
    Pointer<Uint8>,
    Size,
    Pointer<Uint8>,
    Size,
    Pointer<Uint64>,
  )
>(symbol: 'opaldb_doc_slot', isLeaf: true)
external int opaldbDocSlot(
  int handle,
  Pointer<Uint8> query,
  int length,
  Pointer<Uint8> out,
  int capacity,
  Pointer<Uint64> written,
);

/// Writes the keys of the map that the [length] bytes at [query] name that
/// hold a value, as [opaldbDocOrder] writes entries.
@Native<
  Int32 Function(
    Uint64,
    Pointer<Uint8>,
    Size,
    Pointer<Uint8>,
    Size,
    Pointer<Uint64>,
  )
>(symbol: 'opaldb_doc_keys')
external int opaldbDocKeys(
  int handle,
  Pointer<Uint8> query,
  int length,
  Pointer<Uint8> out,
  int capacity,
  Pointer<Uint64> written,
);

/// Keeps the shape of the [length] bytes at [shape], and gives its index,
/// which [opaldbDocRead] and [opaldbDocReadEntries] name, or a negative
/// code for bytes that are no shape.
@Native<Int32 Function(Uint64, Pointer<Uint8>, Size)>(
  symbol: 'opaldb_doc_shape',
  isLeaf: true,
)
external int opaldbDocShape(int handle, Pointer<Uint8> shape, int length);

/// Writes the read of the node that the [length] bytes at [query] name, a
/// node then the index of a shape: for each field of the shape, the value
/// of a value field, and for an object field a zero, or a one, the node it
/// holds and its read by the shape of the field.
@Native<
  Int32 Function(
    Uint64,
    Pointer<Uint8>,
    Size,
    Pointer<Uint8>,
    Size,
    Pointer<Uint64>,
  )
>(symbol: 'opaldb_doc_read', isLeaf: true)
external int opaldbDocRead(
  int handle,
  Pointer<Uint8> query,
  int length,
  Pointer<Uint8> out,
  int capacity,
  Pointer<Uint64> written,
);

/// Writes the window of a list that the [length] bytes at [query] name, a
/// node, the name of its field, the index of a shape, the rank of the
/// first entry and the number of entries: their number, then for each
/// its node and its read, as [opaldbDocRead] writes one.
@Native<
  Int32 Function(
    Uint64,
    Pointer<Uint8>,
    Size,
    Pointer<Uint8>,
    Size,
    Pointer<Uint64>,
  )
>(symbol: 'opaldb_doc_read_entries')
external int opaldbDocReadEntries(
  int handle,
  Pointer<Uint8> query,
  int length,
  Pointer<Uint8> out,
  int capacity,
  Pointer<Uint64> written,
);

/// Makes the nodes the [length] bytes at [nodes] name, their number then
/// each of them, those the document forgot.
@Native<Int32 Function(Uint64, Pointer<Uint8>, Size)>(
  symbol: 'opaldb_doc_forget',
)
external int opaldbDocForget(int handle, Pointer<Uint8> nodes, int length);

/// Writes the last answer of the document, the one a call that gave -5
/// kept.
@Native<Int32 Function(Uint64, Pointer<Uint8>, Size, Pointer<Uint64>)>(
  symbol: 'opaldb_doc_answer',
)
external int opaldbDocAnswer(
  int handle,
  Pointer<Uint8> out,
  int capacity,
  Pointer<Uint64> written,
);
