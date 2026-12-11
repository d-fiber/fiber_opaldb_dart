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

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;
import 'package:image/image.dart' as img;
import 'package:opaldb/opaldb.dart';
import 'package:opaldb/src/journal/asset_store.dart';
import 'package:opaldb/src/media/asset_form.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../builder/models/gallery_tree.dart';
import '../support/waiting.dart';

img.Image picture(int width, int height) {
  final image = img.Image(width: width, height: height, numChannels: 4);
  for (final pixel in image) {
    final x = pixel.x;
    final y = pixel.y;
    pixel
      ..r = (x * 7 + y * 3) % 256
      ..g = x % 251
      ..b = y % 241
      ..a = (x ~/ 16 + y ~/ 16) % 5 == 0 ? 0 : 255;
  }
  return image;
}

String sha256Of(List<int> bytes) => crypto.sha256.convert(bytes).toString();

Future<List<int>> streamed(OdbAsset asset) =>
    asset.openRead().fold<List<int>>([], (all, chunk) => all..addAll(chunk));

void main() {
  late Directory folder;

  setUp(() => folder = Directory.systemTemp.createTempSync('opaldb_form'));
  tearDown(() => removeFolder(folder));

  Future<Museum> museum() async {
    final tree = Museum();
    expect(await tree.initialize(path: folder.path), isTrue);
    return tree;
  }

  String assets() => p.join(folder.path, '.assets');

  Future<StoredAsset> packed(String sha256, AssetForm form) async {
    final deadline = DateTime.now().add(const Duration(seconds: 60));
    while (true) {
      final stored = StoredAsset.find(assets(), sha256);
      if (stored != null && stored.form == form) return stored;
      if (DateTime.now().isAfter(deadline)) {
        fail('$sha256 was not kept as ${form.name}: ${stored?.form}');
      }
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
  }

  test('keeps a JPEG as Lepton and reads back its very bytes', () async {
    final tree = await museum();
    final jpeg = img.encodeJpg(picture(640, 480), quality: 85);
    final asset = OdbAsset.bytes(jpeg, name: 'photo.jpg', type: 'image/jpeg');
    expect(asset.sha256, sha256Of(jpeg));
    await tree.gallery.save(Gallery()..cover.set(asset));
    final stored = await packed(asset.sha256, AssetForm.lepton);
    expect(stored.file.lengthSync(), lessThan(jpeg.length));
    expect(File(p.join(assets(), asset.sha256)).existsSync(), isFalse);
    final read = (await museum()).gallery.getSync().cover.value!;
    expect(read.isAvailable, isTrue);
    expect(read.readBytes(), jpeg);
    expect(await streamed(read), jpeg);
  });

  test('keeps a page of HTML by zstd and reads back its very bytes', () async {
    final tree = await museum();
    final page = Uint8List.fromList(
      utf8.encode(
        [
          for (var row = 0; row < 3000; row++)
            '<li class="layer">Layer $row of the launch page</li>',
        ].join('\n'),
      ),
    );
    final asset = OdbAsset.bytes(page, name: 'page.html', type: 'text/html');
    await tree.gallery.save(Gallery()..cover.set(asset));
    final stored = await packed(asset.sha256, AssetForm.zstd);
    expect(stored.file.lengthSync() * 10, lessThan(page.length));
    final read = (await museum()).gallery.getSync().cover.value!;
    expect(read.readBytes(), page);
    expect(await streamed(read), page);
  });

  test(
    'holds a PNG as its canonical form, the same pixels, kept as WebP',
    () async {
      final tree = await museum();
      final source = picture(320, 200);
      final png = img.encodePng(source);
      final asset = OdbAsset.bytes(png, name: 'hero.png', type: 'image/png');
      expect(asset.sha256, isNot(sha256Of(png)));
      final canonical = asset.readBytes();
      expect(sha256Of(canonical), asset.sha256);
      expect(canonical.length, asset.size);
      expect(img.decodePng(canonical)!.getBytes(), source.getBytes());
      await tree.gallery.save(Gallery()..cover.set(asset));
      final stored = await packed(asset.sha256, AssetForm.webpPng);
      expect(stored.file.lengthSync(), lessThan(canonical.length));
      final read = (await museum()).gallery.getSync().cover.value!;
      expect(read.readBytes(), canonical);
      expect(await streamed(read), canonical);
    },
  );

  test('gives one asset to a PNG and to its canonical form', () {
    final png = img.encodePng(picture(64, 48));
    final first = OdbAsset.bytes(png, name: 'a.png');
    final second = OdbAsset.bytes(first.readBytes(), name: 'a.png');
    expect(second.sha256, first.sha256);
    expect(second.readBytes(), first.readBytes());
  });

  test('keeps a PNG of sixteen bits as it is', () {
    final deep = img.Image(width: 8, height: 8, format: img.Format.uint16);
    final png = img.encodePng(deep);
    final asset = OdbAsset.bytes(png, name: 'deep.png');
    expect(asset.sha256, sha256Of(png));
    expect(asset.readBytes(), png);
  });

  test('leaves a file that does not compress as it is', () async {
    final tree = await museum();
    var state = 0x9e3779b9;
    final noise = Uint8List.fromList([
      for (var i = 0; i < 200000; i++)
        (state = (state * 1103515245 + 12345) & 0x7fffffff) >> 16 & 0xff,
    ]);
    final asset = OdbAsset.bytes(noise, name: 'noise.bin');
    await tree.gallery.save(Gallery()..cover.set(asset));
    await Future<void>.delayed(const Duration(seconds: 1));
    expect(StoredAsset.find(assets(), asset.sha256)?.form, AssetForm.raw);
  });

  Future<File> previewed(String sha256) async {
    final preview = previewFile(assets(), sha256);
    final deadline = DateTime.now().add(const Duration(seconds: 60));
    while (!preview.existsSync()) {
      if (DateTime.now().isAfter(deadline)) fail('$sha256 got no preview');
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    return preview;
  }

  test('gives a picture a preview of 512 pixels once saved', () async {
    final tree = await museum();
    final jpeg = img.encodeJpg(picture(1600, 900));
    final asset = OdbAsset.bytes(jpeg, name: 'wide.jpg', type: 'image/jpeg');
    expect(asset.readPreview(), isNull);
    await tree.gallery.save(Gallery()..cover.set(asset));
    await previewed(asset.sha256);
    await packed(asset.sha256, AssetForm.lepton);
    final read = (await museum()).gallery.getSync().cover.value!;
    final preview = img.decodeWebP(read.readPreview()!)!;
    expect([preview.width, preview.height], [512, 288]);
    expect(read.readPreview()!.length, lessThan(jpeg.length));
  });

  test('gives no preview to a file that is no picture', () async {
    final tree = await museum();
    final page = Uint8List.fromList(
      utf8.encode('<p>${'Launch ' * 4000}</p>'),
    );
    final asset = OdbAsset.bytes(page, name: 'page.html', type: 'text/html');
    await tree.gallery.save(Gallery()..cover.set(asset));
    await packed(asset.sha256, AssetForm.zstd);
    expect(previewFile(assets(), asset.sha256).existsSync(), isFalse);
    expect(
      (await museum()).gallery.getSync().cover.value!.readPreview(),
      isNull,
    );
  });

  test('refuses a packed form whose bytes stand for another file', () async {
    final store = AssetStore(assets());
    final jpeg = img.encodeJpg(picture(32, 32));
    final sha256 = sha256Of(jpeg);
    final forged = Uint8List.fromList(utf8.encode('not a lepton file at all'));
    expect(
      await store.take(
        AssetChunk(
          sha256: sha256,
          at: 0,
          size: forged.length,
          bytes: forged,
          form: AssetForm.lepton,
        ),
      ),
      isNull,
    );
    expect(store.holds(sha256), isFalse);
  });
}
