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

import 'package:code_assets/code_assets.dart';
import 'package:fiber_opaldb_dart/src/hook/engine.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../../tool/src/library_format.dart';
import '../../../tool/src/prebuilt_check.dart';

void main() {
  final packageRoot = Directory.current.uri;

  test('every committed library is intact and matches the sources of fiber_opaldb_core beside', () {
    // Arrange
    final beside = Directory(p.join(p.dirname(packageRoot.toFilePath()), 'fiber_opaldb_core'));
    final core = beside.existsSync() ? beside.uri : null;

    // Act
    final states = prebuiltStates(packageRoot: packageRoot, core: core);

    // Assert
    expect(states, isNotEmpty);
    for (final state in states) {
      expect(state.isIntact, isTrue, reason: '${state.target} is damaged');
      expect(
        state.isFresh,
        isTrue,
        reason: '${state.target} was built from other sources: run `dart run tool/deliver.dart` in fiber_opaldb_core',
      );
      expect(state.flaws, isEmpty, reason: '${state.target}: ${state.flaws}');
    }
  });

  test('a library of Android is aligned on 16 KB pages, alone', () {
    for (final name in ['android-arm64', 'android-arm', 'android-x64']) {
      final target = EngineTarget.parse(name);
      final directory = target.prebuiltDirectory(packageRoot);
      if (PrebuiltManifest.read(directory) == null) continue;
      final elf = ElfLibrary.read(
        File.fromUri(directory.resolve(target.libraryFileName)),
      );
      expect(elf.loadAlignments, isNotEmpty);
      expect(elf.loadAlignments, everyElement(greaterThanOrEqualTo(16384)));
      expect(elf.needed, unorderedEquals(['libc.so', 'libdl.so', 'libm.so']));
    }
  });

  test('a library of iOS is built for an iPhone or the simulator', () {
    for (final target in [
      for (final target in EngineTarget.mobile)
        if (target.os == OS.iOS) target,
    ]) {
      final directory = target.prebuiltDirectory(packageRoot);
      if (PrebuiltManifest.read(directory) == null) continue;
      final machO = MachOLibrary.read(
        File.fromUri(directory.resolve(target.libraryFileName)),
      );
      expect(machO.installName, '@rpath/libopaldb.dylib');
      expect(
        machO.platform,
        target.isSimulator ? MachOLibrary.iOSSimulator : MachOLibrary.iOS,
      );
      expect(machO.minimumVersion, prebuiltIOSVersion);
    }
  });

  test('finds the flaws of a library', () {
    final root = Directory.systemTemp.createTempSync('opaldb_flaws');
    addTearDown(() => root.deleteSync(recursive: true));
    final android = EngineTarget.parse('android-arm64');
    final source = File.fromUri(
      android.prebuiltDirectory(packageRoot).resolve(android.libraryFileName),
    );
    if (source.existsSync()) {
      final bytes = source.readAsBytesSync();
      final data = ByteData.sublistView(bytes);
      final headers = data.getUint64(0x20, Endian.little);
      var load = headers;
      while (data.getUint32(load, Endian.little) != 1) {
        load += data.getUint16(0x36, Endian.little);
      }
      data.setUint64(load + 48, 4096, Endian.little);
      final damaged = File(p.join(root.path, 'libopaldb.so'))..writeAsBytesSync(bytes);
      expect(
        libraryFlaws(target: android, library: damaged),
        contains('a segment is aligned on 4096 bytes, not 16384'),
      );
    }
    final device = EngineTarget.parse('ios-arm64');
    final simulator = EngineTarget.parse('ios-arm64-simulator');
    final library = File.fromUri(
      simulator.prebuiltDirectory(packageRoot).resolve('libopaldb.dylib'),
    );
    if (library.existsSync()) {
      expect(
        libraryFlaws(target: device, library: library),
        ['it is built for the platform 7, not 2'],
      );
    }
    final text = File(p.join(root.path, 'text'))..writeAsStringSync('text');
    expect(libraryFlaws(target: device, library: text), [
      startsWith('it cannot be read'),
    ]);
  });

  test('a change of a source changes the digest of the sources', () {
    final workspace = Directory.systemTemp.createTempSync('opaldb_sources');
    addTearDown(() => workspace.deleteSync(recursive: true));
    for (final name in ['Cargo.toml', 'Cargo.lock', 'rust-toolchain.toml']) {
      File(p.join(workspace.path, name)).writeAsStringSync(name);
    }
    final source = File(p.join(workspace.path, 'core', 'src', 'lib.rs'))
      ..createSync(recursive: true)
      ..writeAsStringSync('fn a() {}\n');
    File(p.join(workspace.path, 'core', 'Cargo.toml')).writeAsStringSync('');
    final test = File(p.join(workspace.path, 'core', 'tests', 'a.rs'))
      ..createSync(recursive: true)
      ..writeAsStringSync('');
    final digest = sourcesDigest(workspace.uri);
    test.writeAsStringSync('fn b() {}\n');
    expect(sourcesDigest(workspace.uri), digest);
    source.writeAsStringSync('fn a() {}\r\n');
    expect(sourcesDigest(workspace.uri), digest);
    source.writeAsStringSync('fn b() {}\n');
    expect(sourcesDigest(workspace.uri), isNot(digest));
  });

  test('names the targets without a library', () {
    final root = Directory.systemTemp.createTempSync('opaldb_missing');
    addTearDown(() => root.deleteSync(recursive: true));
    expect(missingTargets(root.uri), EngineTarget.all);
    expect(missingTargets(packageRoot), isEmpty);
  });
}
