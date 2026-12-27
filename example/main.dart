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
import 'package:path/path.dart' as p;

import 'tree/library.dart';

/// The folder of the library, in the temporary folder of the system,
/// removed once the example ran.
String get _path => p.join(Directory.systemTemp.path, 'example.lib');

/// The private key of `PRIVATE_KEY`, which opens the loans of a library an
/// earlier run kept, or `null` when it is not set.
String? get _givenKey => Platform.environment['PRIVATE_KEY'];

/// The private key the library opens with: the one of `PRIVATE_KEY`, or a
/// key drawn now when that is not set.
final String _privateKey = _givenKey ?? OdbKeyPair.generate().privateKey;

/// Keeps a library in a folder the way a project would: initializes it with
/// its path and the private key of `PRIVATE_KEY`, or a key drawn now when
/// that is not set, creates every file of it at once, a member and his loan
/// included, from the descriptions of its `…Of` classes, shaped as the
/// tree, registers a second member and changes the books in the live
/// content of the whole tree, which saves itself, prints every XML file as
/// it lies on disk and the size of every other one, then reads the loan
/// again without the private key.
Future<void> main() async {
  final library = Library();

  if (!library.isInitialized.value) {
    final isInitialized = await library.initialize(
      path: _path,
      privateKey: _privateKey,
    );

    if (!isInitialized) {
      exitCode = -1;
      return;
    }
  }

  try {
    const learningXml = BookOf(
      title: TitleOf(text: 'Learning XML', style: 'italic'),
      author: 'Erik T. Ray',
    );

    await library.create(
      bookstore: const BookstoreOf(
        name: 'Downtown',
        books: [
          learningXml,
          BookOf(
            title: TitleOf(text: 'XML in a Nutshell'),
            author: 'Elliotte Rusty Harold',
          ),
          BookOf(
            title: TitleOf(text: 'Effective XML'),
            author: 'Elliotte Rusty Harold',
          ),
        ],
      ),
      shelves: const ShelvesOf(main: ShelfOf(label: 'Ground floor')),
      settings: const SettingsOf(lends: true),
      members: [
        MemberOf(
          key: 'ray',
          card: const CardOf(name: 'Ray Smith'),
          borrowed: [
            BorrowedOf(
              key: 'learning-xml',
              value: LoanOf(
                book: learningXml,
                until: DateTime.utc(2026, 12, 15),
              ),
            ),
          ],
        ),
      ],
    );
    stdout.writeln('exists after create: ${library.isExists.value}');

    final saving = library.saveState.listen(
      (state) => stdout.writeln('save: ${state.runtimeType}'),
    );
    final content = await library.get();
    content.member('ada').card.set(const CardOf(name: 'Ada Byron'));
    content.bookstore.value.books
      ..add(
        const BookOf(
          title: TitleOf(text: 'XML Pocket Reference'),
          author: 'Simon St. Laurent',
        ),
      )
      ..removeWhere((book) => book.title.value.text.value == 'Effective XML');
    content.bookstore.value.books.first.title.set(
      const TitleOf(text: 'Learning XML', style: 'bold'),
    );
    await library.flush();
    await saving.cancel();

    final files = [
      for (final entity in Directory(_path).listSync(recursive: true))
        if (entity is File) entity,
    ]..sort((a, b) => a.path.compareTo(b.path));
    for (final file in files) {
      final name = p.relative(file.path, from: _path);
      if (p.extension(name) == '.xml') {
        stdout
          ..writeln('--- $name')
          ..write(file.readAsStringSync());
      } else {
        stdout.writeln('--- $name, ${file.lengthSync()} bytes');
      }
    }

    stdout.writeln(
      _givenKey == null
          ? 'a key was drawn: keep it (${_privateKey.length} chars) in '
                'PRIVATE_KEY to open the loans'
          : 'the loans open with PRIVATE_KEY',
    );
    final keyless = Library();
    await keyless.initialize(path: _path);
    final sealed = keyless.member('ray').borrowed.key('learning-xml').getSync()!;
    stdout.writeln(
      'without the key, the book is open: ${sealed.book.isUnsealed}, '
      'and the loan runs until ${sealed.until.value}',
    );
  } finally {
    if (library.isInitialized.value && library.isExists.value) {
      Directory(_path).deleteSync(recursive: true);
    }
  }
}
