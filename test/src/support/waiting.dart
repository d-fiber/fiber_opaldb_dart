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

import 'package:test/test.dart';

/// Waits until [holds] is true, looking every ten milliseconds, and fails
/// the test when it is not within ten seconds.
///
/// A tree does part of its work in the background, a packing, a preview,
/// the read of a journal a pull brought, so a test waits for what it checks rather
/// than for a number of turns of the event loop, which a loaded machine
/// may not give it.
///
/// ```dart
/// await eventually(() => b.gallery.getSync().cover.value != null);
/// ```
Future<void> eventually(bool Function() holds) async {
  final until = DateTime.now().add(const Duration(seconds: 10));
  while (!holds() && DateTime.now().isBefore(until)) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  expect(holds(), isTrue, reason: 'not within ten seconds');
}

/// Removes [folder] and everything in it, trying again for a second when
/// a file appears in it meanwhile, as one the packer of a tree writes in
/// the background after the test is over.
Future<void> removeFolder(Directory folder) async {
  for (var attempt = 0; ; attempt++) {
    try {
      if (folder.existsSync()) folder.deleteSync(recursive: true);
      return;
    } on FileSystemException {
      if (attempt == 20) rethrow;
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
  }
}
