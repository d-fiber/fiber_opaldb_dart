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

import 'dart:typed_data';

import 'package:meta/meta.dart';

import '../../journal/records/journal_record.dart';
import '../../journal/records/journal_tables.dart';
import '../../nodes/ops/node_bytes.dart';

/// The bytes of a journal of [records], one batch, which a repair writes
/// into a journal of a new epoch.
@internal
Uint8List journalOf(List<OpRecord> records) {
  final out = NodeWriter();
  final tables = JournalTables();
  for (final record in records) {
    record.writeTo(out: out, tables: tables);
  }
  final bytes = out.toBytes();
  final head = NodeWriter();
  BatchRecord(
    length: bytes.length,
    crc: crc32(bytes: bytes),
  ).writeTo(out: head, tables: JournalTables());
  return (BytesBuilder(copy: false)
        ..add(head.toBytes())
        ..add(bytes))
      .takeBytes();
}
