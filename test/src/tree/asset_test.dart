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
import 'dart:math';
import 'dart:typed_data';

import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../builder/models/gallery_tree.dart';
import '../support/test_engine.dart';
import '../support/waiting.dart';

Uint8List bytesOf(String text) => Uint8List.fromList(utf8.encode(text));

void main() {
  useTestEngine();
  late Directory folder;

  setUp(() => folder = Directory.systemTemp.createTempSync('opaldb_asset'));
  tearDown(() => removeFolder(folder));

  Future<Museum> museum() async {
    final tree = await Museum.initialize(path: folder.path);
    addTearDown(tree.dispose);
    return tree;
  }

  List<String> assetsIn(Directory folder) {
    final assets = Directory(p.join(folder.path, '.assets'));
    if (!assets.existsSync()) return const [];
    return [
      for (final file in assets.listSync().whereType<File>())
        if (!p.basename(file.path).startsWith('.')) p.basename(file.path),
    ]..sort();
  }

  String journals() => Directory(
    p.join(folder.path, '.nodes'),
  ).listSync().whereType<File>().map((file) => latin1.decode(file.readAsBytesSync())).toList().join();

  test('keeps the bytes of each file once, apart from the journals', () async {
    final tree = await museum();
    final picture = File(
      p.join(folder.parent.path, '${p.basename(folder.path)}.png'),
    )..writeAsBytesSync(bytesOf('a scanned page'));
    addTearDown(picture.deleteSync);
    final cover = OdbAsset.bytes(
      bytes: bytesOf('the cover picture'),
      name: 'cover.png',
      type: 'image/png',
    );
    await tree.gallery.save(
      Gallery()
        ..cover.set(cover)
        ..scans.append([OdbAsset.file(file: picture), cover]),
    );
    await tree.flush();
    expect(
      assetsIn(folder),
      [
        OdbAsset.file(file: picture).sha256,
        cover.sha256,
      ]..sort(),
    );
    expect(journals(), isNot(contains('the cover picture')));
    final read = (await museum()).gallery.getSync();
    expect(read.cover.value, cover);
    expect(utf8.decode(read.cover.value!.readBytes()), 'the cover picture');
    expect(read.scans.first.name, p.basename(picture.path));
    expect(utf8.decode(read.scans.first.readBytes()), 'a scanned page');
    expect(read.scans.last.isAvailable, isTrue);
  });

  test('writes nothing new for a save that keeps the same files', () async {
    final tree = await museum();
    await tree.gallery.save(
      Gallery()..cover.set(OdbAsset.bytes(bytes: bytesOf('one'), name: 'one.bin')),
    );
    await tree.flush();
    final files = File(
      p.join(folder.path, '.assets', assetsIn(folder).single),
    ).lastModifiedSync();
    await tree.gallery.update((gallery) => gallery.title.set('Uptown'));
    await tree.flush();
    expect(assetsIn(folder), hasLength(1));
    expect(
      File(
        p.join(folder.path, '.assets', assetsIn(folder).single),
      ).lastModifiedSync(),
      files,
    );
  });

  test('exports a file as the attributes of its element', () async {
    final tree = await museum();
    final cover = OdbAsset.bytes(
      bytes: bytesOf('x'),
      name: 'a b.png',
      type: 'image/png',
    );
    await tree.gallery.save(Gallery()..cover.set(cover));
    final path = p.join(folder.path, 'export.xml');
    await tree.gallery.exportXml(path: path);
    expect(
      File(path).readAsStringSync(),
      contains(
        '<cover name="a b.png" type="image/png" size="1" '
        'sha256="${cover.sha256}"/>',
      ),
    );
    expect(
      readGallery(
        XmlDocument.parse(File(path).readAsStringSync()).rootElement,
      ).cover.value,
      cover,
    );
    expect(
      File(
        p.join(folder.path, 'assets', cover.sha256, 'a b.png'),
      ).readAsBytesSync(),
      bytesOf('x'),
    );
  });

  test('exports the bytes of each file a tree names under assets', () async {
    final tree = await museum();
    final page = OdbAsset.bytes(
      bytes: bytesOf('<p>${'launch ' * 2000}</p>'),
      name: 'page.html',
      type: 'text/html',
    );
    final scan = OdbAsset.bytes(bytes: bytesOf('a scan'), name: 'scan.txt');
    await tree.gallery.save(
      Gallery()
        ..cover.set(page)
        ..scans.append([scan, page]),
    );
    final export = p.join(folder.parent.path, '${p.basename(folder.path)}.out');
    addTearDown(() => removeFolder(Directory(export)));
    await tree.exportXml(path: export);
    final assets = Directory(p.join(export, 'assets'));
    expect(
      assets
          .listSync(recursive: true)
          .whereType<File>()
          .map((file) => p.relative(file.path, from: assets.path))
          .toList()
        ..sort(),
      [
        p.join(page.sha256, 'page.html'),
        p.join(scan.sha256, 'scan.txt'),
      ]..sort(),
    );
    expect(
      File(p.join(assets.path, page.sha256, 'page.html')).readAsBytesSync(),
      page.readBytes(),
    );
  });

  test('refuses a file that changed since its asset was made', () async {
    final tree = await museum();
    final picture = File(
      p.join(folder.parent.path, '${p.basename(folder.path)}.bin'),
    )..writeAsStringSync('before');
    addTearDown(picture.deleteSync);
    final asset = OdbAsset.file(file: picture);
    picture.writeAsStringSync('after, longer');
    await expectLater(
      tree.gallery.save(Gallery()..cover.set(asset)),
      throwsStateError,
    );
    expect(assetsIn(folder), isEmpty);
    expect(tree.gallery.getSync().cover.value, isNull);
  });

  test('copies a file larger than a chunk and streams it back', () async {
    final tree = await museum();
    // Four bits of noise per byte: it packs about two to one on every
    // engine, far under the most ratio a pack may reach. A pattern that
    // repeats packs past that ratio with zstd, and the native engine then
    // keeps the file raw.
    final random = Random(7);
    final content = Uint8List(5 * (1 << 20) + 123);
    for (var i = 0; i < content.length; i++) {
      content[i] = random.nextInt(16);
    }
    final video = File(
      p.join(folder.parent.path, '${p.basename(folder.path)}.mp4'),
    )..writeAsBytesSync(content);
    addTearDown(video.deleteSync);
    final asset = OdbAsset.file(file: video, type: 'video/mp4');
    expect(asset.size, content.length);
    await tree.gallery.save(Gallery()..cover.set(asset));
    await tree.flush();
    expect(assetsIn(folder), ['${asset.sha256}.zst']);
    final read = (await museum()).gallery.getSync().cover.value!;
    final streamed = await read.openRead().fold<List<int>>(
      [],
      (all, chunk) => all..addAll(chunk),
    );
    expect(streamed, content);
    expect(read.readBytes(), content);
  });

  test('refuses a file changed in place, its size kept', () async {
    final tree = await museum();
    final content = Uint8List(3 * (1 << 20));
    final picture = File(
      p.join(folder.parent.path, '${p.basename(folder.path)}.raw'),
    )..writeAsBytesSync(content);
    addTearDown(picture.deleteSync);
    final asset = OdbAsset.file(file: picture);
    content[2 * (1 << 20) + 5] = 1;
    picture.writeAsBytesSync(content);
    await expectLater(
      tree.gallery.save(Gallery()..cover.set(asset)),
      throwsStateError,
    );
    expect(assetsIn(folder), isEmpty);
  });

  test('tells a file whose bytes have not arrived yet', () async {
    final tree = await museum();
    await tree.gallery.save(
      Gallery()..cover.set(OdbAsset.bytes(bytes: bytesOf('far'), name: 'far.bin')),
    );
    await tree.dispose();
    Directory(p.join(folder.path, '.assets')).deleteSync(recursive: true);
    final cover = (await museum()).gallery.getSync().cover.value!;
    expect(cover.isAvailable, isFalse);
    expect(cover.readBytes, throwsStateError);
  });

  test('reads back the text form of an asset and refuses others', () {
    final asset = OdbAsset.bytes(
      bytes: bytesOf('z'),
      name: 'a b%.txt',
      type: 'text/plain',
    );
    expect(
      const OdbAssetCodec().parse(const OdbAssetCodec().format(asset)),
      asset,
    );
    expect(() => const OdbAssetCodec().parse('nope'), throwsFormatException);
    expect(
      () => OdbAsset(sha256: 'x', size: 1, name: 'n'),
      throwsArgumentError,
    );
  });
}
