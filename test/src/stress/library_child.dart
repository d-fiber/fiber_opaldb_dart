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

import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';

import '../../../example/models/book.dart';
import '../../../example/tree/library.dart';

/// A program the stress tests start as a process of its own, which writes
/// a library the test reads afterwards, alone or beside another one.
///
/// The tests compile it once with `dart build cli` and run it as
/// `library_child <folder> <mode> <tag> <count> [<private key>]`, the
/// private key of the writer last:
///
/// - `add` adds `count` books titled `<tag>-<n>`, one save each, in a tree
///   that merges its writers when a private key is given;
/// - `count` reads the name of the bookstore as a number and writes it back
///   plus one, `count` times, each by `update`, in a tree that does not
///   merge;
/// - `forever` adds books until the process is killed, printing `ready`
///   after the first save.
Future<void> main(List<String> arguments) async {
  final [folder, mode, tag, count, ...rest] = arguments;
  Directory(folder).createSync(recursive: true);
  final library = Library();
  final writer = rest.isEmpty ? null : await OdbWriter.fromPrivateKey(rest.first);
  if (!await library.initialize(path: folder, writer: writer)) exit(2);
  switch (mode) {
    case 'add':
      for (var index = 0; index < int.parse(count); index++) {
        await library.bookstore.update(
          (store) => store.books.addModel(
            Book()
              ..title.setModel(Title()..text.set('$tag-$index'))
              ..author.set(tag),
          ),
        );
      }
    case 'count':
      for (var index = 0; index < int.parse(count); index++) {
        await library.bookstore.update(
          (store) => store.name.set('${int.parse(store.name.value ?? '0') + 1}'),
        );
      }
    case 'forever':
      for (var index = 0; ; index++) {
        await library.bookstore.update(
          (store) => store.books.addModel(
            Book()
              ..title.setModel(Title()..text.set('$tag-$index'))
              ..author.set('x' * (index % 300)),
          ),
        );
        if (index == 0) stdout.writeln('ready');
      }
  }
  await library.flush();
  exit(0);
}
