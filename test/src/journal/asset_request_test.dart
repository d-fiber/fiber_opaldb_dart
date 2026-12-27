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

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';
import 'package:fiber_opaldb_dart/src/journal/store/node_store.dart';
import 'package:test/test.dart';

import '../support/test_engine.dart';
import '../support/waiting.dart';

OdbAsset fileOf(String text) => OdbAsset.bytes(bytes: Uint8List.fromList(utf8.encode(text)), name: '$text.bin');

void main() {
  useTestEngine();
  late Directory folder;

  setUp(() => folder = Directory.systemTemp.createTempSync('opaldb_request'));
  tearDown(() => removeFolder(folder));

  NodeStore writer() => NodeStore(folder: folder.path, replica: 'a', isPacking: false)..join();

  test('completes a request once the same file is saved here', () async {
    final store = writer();
    final cover = fileOf('cover');
    var isArrived = false;
    unawaited(store.assets.request(cover.sha256).then((_) => isArrived = true));
    store.assets.keep(cover);
    await eventually(() => isArrived);
  });

  test('completes a request once a sync service copied the file in', () async {
    final store = writer();
    final cover = fileOf('cover');
    var isArrived = false;
    unawaited(store.assets.request(cover.sha256).then((_) => isArrived = true));
    cover.writeTo(store.assets.folder);
    store.refresh();
    await eventually(() => isArrived);
  });
}
