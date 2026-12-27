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

import 'package:crypto/crypto.dart' as crypto;
import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';
import 'package:fiber_opaldb_dart/src/media/asset_form.dart';
import 'package:fiber_opaldb_dart/src/media/asset_packing.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../support/test_engine.dart';

void main() {
  useTestEngine();
  late Directory folder;

  setUp(() => folder = Directory.systemTemp.createTempSync('opaldb_limits'));
  tearDown(() {
    OdbMediaLimits.apply(OdbMediaLimits.defaults);
    folder.deleteSync(recursive: true);
  });

  /// The zstd form of [size] zero bytes in [folder], packed past the ratio
  /// of the defaults, as a peer that ignores them could send it.
  StoredAsset zeros(int size) {
    final bytes = Uint8List(size);
    final sha256 = crypto.sha256.convert(bytes).toString();
    File(p.join(folder.path, sha256)).writeAsBytesSync(bytes);
    OdbMediaLimits.apply(const OdbMediaLimits(mostRatio: 1 << 40));
    expect(packAsset(folder: folder.path, sha256: sha256), AssetForm.zstd);
    OdbMediaLimits.apply(OdbMediaLimits.defaults);
    return StoredAsset.find(folder: folder.path, sha256: sha256)!;
  }

  test('refuses a zstd bomb past its ratio before unpacking it whole', () {
    // Arrange
    final bomb = zeros(64 << 20);
    final target = File(p.join(folder.path, 'plain'));

    // Act
    void unpack() => bomb.unpackTo(target: target);

    // Assert
    expect(bomb.file.lengthSync(), lessThan(64 << 10));
    expect(unpack, throwsA(isA<OdbMediaLimitException>()));
    expect(() => bomb.plainDigest, throwsA(isA<FileSystemException>()));
    expect(target.existsSync(), isFalse);
  });

  test('refuses a form past the size its asset declares', () {
    // Arrange
    final stored = zeros(1 << 20);
    final target = File(p.join(folder.path, 'plain'));
    OdbMediaLimits.apply(const OdbMediaLimits(mostRatio: 1 << 40));

    // Act
    void short() => stored.unpackTo(target: target, size: 1000);
    stored.unpackTo(target: target, size: 1 << 20);

    // Assert
    expect(short, throwsA(isA<OdbMediaLimitException>()));
    expect(target.lengthSync(), 1 << 20);
  });

  test('never packs a form past the limits in force', () {
    // Arrange
    final bytes = Uint8List(16 << 20);
    final sha256 = crypto.sha256.convert(bytes).toString();
    File(p.join(folder.path, sha256)).writeAsBytesSync(bytes);

    // Act
    final form = packAsset(folder: folder.path, sha256: sha256);

    // Assert
    expect(form, AssetForm.raw, reason: 'zeros compress past 1024 times');
  });

  test(
    'refuses a limit that is not positive',
    () => expect(
      () => OdbMediaLimits.apply(const OdbMediaLimits(mostPixels: 0)),
      throwsArgumentError,
    ),
  );
}
