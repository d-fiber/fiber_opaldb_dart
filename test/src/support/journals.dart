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
import 'dart:typed_data';

import 'package:fiber_opaldb_dart/src/journal/records/journal_record.dart';
import 'package:fiber_opaldb_dart/src/journal/writers/writer_epoch.dart';
import 'package:fiber_opaldb_dart/src/nodes/ops/node_bytes.dart';
import 'package:path/path.dart' as p;

/// The id of the epoch [author] writes in the tree in [folder].
String epochOf({required String folder, String author = 'default'}) => WriterEpoch.read(
  File(p.join(folder, '.opaldb', 'local', 'writers', '$author.json')),
)!.id;

/// The journals of the epoch [author] writes in the tree in [folder], the
/// oldest generation first.
List<File> journalsOf({required String folder, String author = 'default'}) {
  final epoch = epochOf(folder: folder, author: author);
  final journals = [
    for (final entity in Directory(p.join(folder, '.nodes')).listSync())
      if (entity is File && p.basename(entity.path).startsWith('$epoch.') && entity.path.endsWith('.log')) entity,
  ];
  int generationOf(File file) => int.parse(p.basename(file.path).split('.')[1]);
  return journals..sort((a, b) => generationOf(a).compareTo(generationOf(b)));
}

/// The latest journal [author] writes in the tree in [folder].
File journalOf({required String folder, String author = 'default'}) => journalsOf(folder: folder, author: author).last;

/// How many batches ([BatchRecord]) the journal [bytes] holds from the
/// byte [from], where a record starts, to its end.
int batchesIn({required Uint8List bytes, required int from}) {
  final reader = NodeReader(bytes: bytes, at: from);
  var batches = 0;
  while (!reader.isDone) {
    final size = reader.uint();
    final start = reader.at;
    if (reader.byte() == BatchRecord.tag) {
      batches++;
      final length = reader.uint();
      reader.at = start + size + length;
    } else {
      reader.at = start + size;
    }
  }
  return batches;
}
