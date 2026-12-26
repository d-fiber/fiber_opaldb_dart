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

import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../builder/models/gallery_tree.dart';
import '../support/git_sandbox.dart';
import '../support/test_engine.dart';

final _random = Random(7);

/// A file of [name] whose bytes no other test file holds, and that does
/// not compress, so that it stays in `.assets` in its plain form.
OdbAsset fileOf(String name) => OdbAsset.bytes(
  Uint8List.fromList([for (var index = 0; index < 4096; index++) _random.nextInt(256)]),
  name: '$name.bin',
);

/// Whether the tree in [folder] holds the file [asset] in `.assets`.
bool holds(String folder, {required OdbAsset asset}) => File(p.join(folder, '.assets', asset.sha256)).existsSync();

void main() {
  useTestEngine();
  late GitSandbox sandbox;
  late final OdbWriter ana;
  late final OdbWriter ray;

  setUpAll(() async {
    ana = await OdbWriter.generate();
    ray = await OdbWriter.generate();
  });

  setUp(() => sandbox = GitSandbox());
  tearDown(() => sandbox.delete());

  Future<Museum> open(GitClone clone, {required OdbWriter writer}) async {
    Directory(clone.tree).createSync(recursive: true);
    final museum = Museum();
    addTearDown(museum.dispose);
    expect(await museum.initialize(path: clone.tree, writer: writer), isTrue);
    return museum;
  }

  Future<void> cover(Museum museum, {required OdbAsset asset}) async {
    await museum.gallery.save(Gallery()..cover.set(asset));
    await museum.flush();
  }

  test('removes a file once no branch names it, and leaves the removal to commit', () async {
    // Arrange
    final a = sandbox.clone('a');
    final museum = await open(a, writer: ana);
    final first = fileOf('first');
    final second = fileOf('second');
    await cover(museum, asset: first);
    a
      ..commitAll('first')
      ..git(['branch', 'kept']);
    await cover(museum, asset: second);
    a.commitAll('second');

    // Act
    final named = await OdbAssets.sweep(a.tree);
    a.git(['branch', '-D', 'kept']);
    final dry = await OdbAssets.sweep(a.tree, isDryRun: true);
    final heldAfterDry = holds(a.tree, asset: first);
    final swept = await OdbAssets.sweep(a.tree);

    // Assert
    expect(named.removed, isEmpty);
    expect(dry.removed, [first.sha256]);
    expect(heldAfterDry, isTrue);
    expect(swept.removed, [first.sha256]);
    expect(holds(a.tree, asset: first), isFalse);
    expect(holds(a.tree, asset: second), isTrue);
    expect(a.git(['status', '--porcelain']), ' D library/.assets/${first.sha256}\n');
  });

  test('keeps a file a remote ref, a tag, a stash or another worktree still names', () async {
    // Arrange
    final a = sandbox.clone('a');
    final museum = await open(a, writer: ana);
    final pushed = fileOf('pushed');
    final tagged = fileOf('tagged');
    final stashed = fileOf('stashed');
    final detached = fileOf('detached');
    final current = fileOf('current');
    await cover(museum, asset: pushed);
    a.sync('pushed');
    await cover(museum, asset: tagged);
    a
      ..commitAll('tagged')
      ..git(['tag', 'v1']);
    await cover(museum, asset: detached);
    a
      ..commitAll('detached')
      ..git(['worktree', 'add', '--quiet', '--detach', p.join(sandbox.root.path, 'side'), 'HEAD']);
    await cover(museum, asset: stashed);
    a
      ..git(['add', 'library/.assets'])
      ..git(['commit', '--quiet', '-m', 'the file alone'])
      ..git(['stash', '--quiet']);
    await cover(museum, asset: current);
    a.commitAll('current');

    // Act
    final kept = await OdbAssets.sweep(a.tree);
    a
      ..git(['push', '--quiet', 'origin', 'HEAD:main'])
      ..git(['tag', '-d', 'v1'])
      ..git(['stash', 'drop', '--quiet'])
      ..git(['worktree', 'remove', '--force', p.join(sandbox.root.path, 'side')]);
    final swept = await OdbAssets.sweep(a.tree);

    // Assert
    expect(kept.removed, isEmpty);
    expect(swept.removed, unorderedEquals([pushed.sha256, tagged.sha256, stashed.sha256, detached.sha256]));
    expect(holds(a.tree, asset: current), isTrue);
  });

  test('keeps a file the last commit does not hold yet, as a save under way writes it', () async {
    // Arrange
    final a = sandbox.clone('a');
    final museum = await open(a, writer: ana);
    final first = fileOf('first');
    await cover(museum, asset: fileOf('committed'));
    a.commitAll('committed');
    first.writeTo(p.join(a.tree, '.assets'));

    // Act
    final sweep = await OdbAssets.sweep(a.tree);

    // Assert
    expect(sweep.removed, isEmpty);
    expect(sweep.kept, [first.sha256]);
    expect(holds(a.tree, asset: first), isTrue);
  });

  test('refuses to sweep while git has a revert under way', () async {
    // Arrange
    final a = sandbox.clone('a');
    final museum = await open(a, writer: ana);
    await cover(museum, asset: fileOf('first'));
    a.commitAll('first');
    await cover(museum, asset: fileOf('second'));
    a
      ..commitAll('second')
      ..git(['revert', '--no-commit', 'HEAD']);

    // Act
    final sweeping = OdbAssets.sweep(a.tree);

    // Assert
    await expectLater(
      sweeping,
      throwsA(isA<OdbSweepRefused>().having((refused) => refused.reason, 'reason', contains('REVERT_HEAD'))),
    );
  });

  test('a file swept while a clone had not pushed comes back from git, by a read or by restore', () async {
    // Arrange
    final a = sandbox.clone('a');
    final b = sandbox.clone('b');
    final first = fileOf('first');
    final ours = await open(a, writer: ana);
    await cover(ours, asset: first);
    a.sync('first');
    b.pull();
    final theirs = await open(b, writer: ray);
    await cover(ours, asset: fileOf('second'));
    a.sync('second');
    await OdbAssets.sweep(a.tree);
    a.sync('sweep');
    await cover(theirs, asset: first);
    await theirs.dispose();
    b
      ..commitAll('first again')
      ..pull()
      ..git(['push', '--quiet', 'origin', 'HEAD:main']);
    final c = sandbox.clone('c');
    final missing = !holds(c.tree, asset: first);
    final late = await open(c, writer: ana);

    // Act
    final bytes = await late.gallery.getSync().cover.value!.read().timeout(const Duration(seconds: 30));
    File(p.join(c.tree, '.assets', first.sha256)).deleteSync();
    final restored = await OdbAssets.restore(c.tree);

    // Assert
    expect(missing, isTrue);
    expect(bytes, first.readBytes());
    expect(restored, [first.sha256]);
    expect(holds(c.tree, asset: first), isTrue);
  });

  test('outside of git, removes a file no document names once it is old enough', () async {
    // Arrange
    final folder = Directory.systemTemp.createTempSync('opaldb_sweep');
    addTearDown(() => folder.deleteSync(recursive: true));
    final tree = p.join(folder.path, 'library');
    Directory(tree).createSync();
    final museum = Museum();
    addTearDown(museum.dispose);
    await museum.initialize(path: tree, writer: ana);
    final old = fileOf('old');
    final recent = fileOf('recent');
    await museum.gallery.save(Gallery()..cover.set(old));
    await museum.gallery.save(Gallery()..cover.set(fileOf('named')));
    await museum.flush();
    recent.writeTo(p.join(tree, '.assets'));
    File(p.join(tree, '.assets', old.sha256)).setLastModifiedSync(DateTime.now().subtract(const Duration(days: 1)));

    // Act
    final sweep = await OdbAssets.sweep(tree);

    // Assert
    expect(sweep.removed, [old.sha256]);
    expect(sweep.kept, [recent.sha256]);
  });
}
