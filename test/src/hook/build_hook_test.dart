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

@Timeout(Duration(minutes: 10))
library;

import 'dart:io';

import 'package:code_assets/code_assets.dart';
import 'package:fiber_opaldb_dart/src/hook/cargo.dart';
import 'package:fiber_opaldb_dart/src/hook/engine.dart';
import 'package:hooks/hooks.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../../hook/build.dart' as build_hook;

void main() {
  final packageRoot = Directory.current.uri;
  final core = Directory(
    Platform.environment['OPALDB_CORE'] ?? besideCore(packageRoot).toFilePath(),
  ).absolute.uri;
  final committed = [
    for (final target in EngineTarget.all)
      if (PrebuiltManifest.read(target.prebuiltDirectory(packageRoot)) != null) target,
  ];

  group('EngineTarget', () {
    test('names a target as the folders of native/prebuilt', () {
      expect(EngineTarget.desktop.map((target) => target.name), [
        'macos-arm64',
        'macos-x64',
        'linux-x64',
        'linux-arm64',
        'windows-x64',
        'windows-arm64',
      ]);
      expect(EngineTarget.mobile.map((target) => target.name), [
        'ios-arm64',
        'ios-arm64-simulator',
        'ios-x64-simulator',
        'android-arm64',
        'android-arm',
        'android-x64',
      ]);
      for (final target in EngineTarget.all) {
        final parsed = EngineTarget.parse(target.name);
        expect(parsed.os, target.os);
        expect(parsed.architecture, target.architecture);
        expect(parsed.isSimulator, target.isSimulator);
      }
    });

    test('refuses a name that is not a target', () {
      for (final name in [
        'macos',
        'macos-',
        'beos-x64',
        'linux-sparc',
        'android-arm64-simulator',
        'ios-simulator',
      ]) {
        expect(() => EngineTarget.parse(name), throwsFormatException);
      }
    });

    test('builds each target with its Rust triple', () {
      expect(EngineTarget.mobile.map((target) => target.rustTriple), [
        'aarch64-apple-ios',
        'aarch64-apple-ios-sim',
        'x86_64-apple-ios',
        'aarch64-linux-android',
        'armv7-linux-androideabi',
        'x86_64-linux-android',
      ]);
      for (final target in [
        const EngineTarget(os: OS.iOS, architecture: Architecture.x64),
        const EngineTarget(os: OS.linux, architecture: Architecture.arm),
        const EngineTarget(
          os: OS.android,
          architecture: Architecture.arm64,
          isSimulator: true,
        ),
      ]) {
        expect(() => target.rustTriple, throwsA(isA<EngineBuildError>()));
      }
    });

    test('picks the simulator from the SDK of an iOS build', () {
      for (final sdk in IOSSdk.values) {
        final target = EngineTarget.of(
          _codeConfig(
            os: OS.iOS,
            architecture: Architecture.arm64,
            iOSSdk: sdk,
          ),
        );
        expect(
          target.name,
          sdk == IOSSdk.iPhoneSimulator ? 'ios-arm64-simulator' : 'ios-arm64',
        );
      }
      final android = EngineTarget.of(
        _codeConfig(os: OS.android, architecture: Architecture.arm),
      );
      expect(android.name, 'android-arm');
    });
  });

  group('prebuiltRefusal', () {
    test('accepts the oldest iOS and Android of a Flutter app', () {
      expect(
        prebuiltRefusal(
          _codeConfig(os: OS.iOS, architecture: Architecture.arm64),
        ),
        isNull,
      );
      expect(
        prebuiltRefusal(
          _codeConfig(os: OS.android, architecture: Architecture.arm64),
        ),
        isNull,
      );
    });

    test('refuses an app that supports an older iOS or Android', () {
      expect(
        prebuiltRefusal(
          _codeConfig(
            os: OS.iOS,
            architecture: Architecture.arm64,
            iOSVersion: 13,
          ),
        ),
        allOf(contains('iOS 13'), contains('iOS 15 and later')),
      );
      expect(
        prebuiltRefusal(
          _codeConfig(
            os: OS.android,
            architecture: Architecture.arm64,
            androidApi: 21,
          ),
        ),
        allOf(contains('API 21'), contains('API 24 and later')),
      );
    });
  });

  group('targetVariables', () {
    test('links Android with the NDK on 16 KB pages', () {
      const toolchain = '/ndk/bin';
      final variables = targetVariables(
        target: EngineTarget.parse('android-arm'),
        androidToolchain: toolchain,
      );
      final clang = p.join(
        toolchain,
        Platform.isWindows ? 'armv7a-linux-androideabi24-clang.cmd' : 'armv7a-linux-androideabi24-clang',
      );
      expect(variables['CARGO_TARGET_ARMV7_LINUX_ANDROIDEABI_LINKER'], clang);
      expect(variables['CC_armv7_linux_androideabi'], clang);
      expect(
        variables['AR_armv7_linux_androideabi'],
        startsWith(p.join(toolchain, 'llvm-ar')),
      );
      expect(
        variables['CARGO_TARGET_ARMV7_LINUX_ANDROIDEABI_RUSTFLAGS'],
        '-C link-arg=-Wl,-z,max-page-size=16384 '
        '-C link-arg=-Wl,-soname,libopaldb.so',
      );
      expect(
        targetVariables(
          target: EngineTarget.parse('android-x64'),
          androidApi: 30,
          androidToolchain: toolchain,
        )['CARGO_TARGET_X86_64_LINUX_ANDROID_LINKER'],
        startsWith(p.join(toolchain, 'x86_64-linux-android30-clang')),
      );
    });

    test(
      'says what to install when the NDK is missing',
      () => expect(
        () => targetVariables(target: EngineTarget.parse('android-arm64')),
        throwsA(
          isA<EngineBuildError>().having(
            (error) => error.message,
            'message',
            contains('Android NDK'),
          ),
        ),
      ),
    );

    test('names a library of Apple by its run path', () {
      expect(
        targetVariables(target: EngineTarget.parse('ios-arm64-simulator')),
        {
          'CARGO_TARGET_AARCH64_APPLE_IOS_SIM_RUSTFLAGS': '-C link-arg=-Wl,-install_name,@rpath/libopaldb.dylib',
          'IPHONEOS_DEPLOYMENT_TARGET': '15.0',
        },
      );
      expect(
        targetVariables(target: EngineTarget.parse('macos-x64')),
        {
          'CARGO_TARGET_X86_64_APPLE_DARWIN_RUSTFLAGS': '-C link-arg=-Wl,-install_name,@rpath/libopaldb.dylib',
        },
      );
      expect(targetVariables(target: EngineTarget.parse('linux-x64')), isEmpty);
    });
  });

  group('besideCore', () {
    late Directory root;
    late Uri native;

    setUp(() {
      root = Directory.systemTemp.createTempSync('opaldb_clones');
      native = (Directory(p.join(root.path, 'native'))..createSync()).uri;
    });
    tearDown(() => root.deleteSync(recursive: true));

    test('takes ../core, the folder the team clones fiber_opaldb_core in', () {
      // Arrange
      Directory(p.join(root.path, 'core')).createSync();
      Directory(p.join(root.path, 'fiber_opaldb_core')).createSync();

      // Act
      final core = besideCore(native);

      // Assert
      expect(core, Directory(p.join(root.path, 'core')).uri);
    });

    test('takes ../fiber_opaldb_core when there is no ../core', () {
      // Arrange
      Directory(p.join(root.path, 'fiber_opaldb_core')).createSync();

      // Act
      final core = besideCore(native);

      // Assert
      expect(core, Directory(p.join(root.path, 'fiber_opaldb_core')).uri);
    });

    test('names ../core when no clone is there', () {
      // Act
      final core = besideCore(native);

      // Assert
      expect(core, Directory(p.join(root.path, 'core')).uri);
    });
  });

  group('findAndroidToolchain', () {
    late Directory root;

    setUp(() => root = Directory.systemTemp.createTempSync('opaldb_ndk'));
    tearDown(() => root.deleteSync(recursive: true));

    String ndk(String path) {
      final bin = Directory(
        p.join(
          root.path,
          path,
          'toolchains',
          'llvm',
          'prebuilt',
          'host',
          'bin',
        ),
      )..createSync(recursive: true);
      return bin.path;
    }

    test('takes the newest NDK of the SDK', () {
      ndk(p.join('sdk', 'ndk', '9.0.1'));
      final newest = ndk(p.join('sdk', 'ndk', '28.2.13676358'));
      ndk(p.join('sdk', 'ndk', '28.0.12433566'));
      expect(
        findAndroidToolchain({'ANDROID_HOME': p.join(root.path, 'sdk')}),
        newest,
      );
    });

    test('takes the NDK named by the environment first', () {
      ndk(p.join('sdk', 'ndk', '29.0.14206865'));
      final named = ndk('ndk');
      expect(
        findAndroidToolchain({
          'ANDROID_NDK_HOME': p.join(root.path, 'ndk'),
          'ANDROID_HOME': p.join(root.path, 'sdk'),
        }),
        named,
      );
    });

    test('finds nothing on a machine without the NDK', () => expect(findAndroidToolchain({'HOME': root.path}), isNull));
  });

  group('the hook', () {
    for (final target in committed) {
      test(
        'hands over the prebuilt library of $target',
        () => testCodeBuildHook(
          mainMethod: build_hook.main,
          targetOS: target.os,
          targetArchitecture: target.architecture,
          targetIOSSdk: target.isSimulator ? IOSSdk.iPhoneSimulator : IOSSdk.iPhoneOS,
          iOSDeploymentVersion: AppleVersion(prebuiltIOSVersion),
          targetAndroidNdkApi: prebuiltAndroidApi,
          check: (_, output) {
            final directory = target.prebuiltDirectory(packageRoot);
            final asset = output.assets.code.single;
            expect(asset.id, 'package:fiber_opaldb_dart/native');
            expect(asset.linkMode, isA<DynamicLoadingBundled>());
            expect(asset.file, directory.resolve(target.libraryFileName));
            expect(output.dependencies, [
              directory.resolve(PrebuiltManifest.fileName),
              directory.resolve(target.libraryFileName),
            ]);
          },
        ),
      );
    }

    test(
      'builds the library from the sources of fiber_opaldb_core when asked to',
      () async {
        final target = EngineTarget(
          os: OS.current,
          architecture: Architecture.current,
        );
        await testCodeBuildHook(
          mainMethod: build_hook.main,
          userDefines: PackageUserDefines(
            workspacePubspec: PackageUserDefinesSource(
              defines: {'source_build': true, 'core_path': core.toFilePath()},
              basePath: packageRoot,
            ),
          ),
          check: (input, output) {
            final asset = output.assets.code.single;
            expect(
              asset.file,
              input.outputDirectoryShared.resolve(
                'cargo/${target.rustTriple}/release/${target.libraryFileName}',
              ),
            );
            expect(File.fromUri(asset.file!).existsSync(), isTrue);
            expect(output.dependencies, contains(core.resolve('ffi/src/lib.rs')));
          },
        );
      },
      skip: findCargo(Platform.environment) == null
          ? 'cargo is not installed here'
          : !Directory.fromUri(core).existsSync()
          ? 'no clone of fiber_opaldb_core at ${core.toFilePath()}'
          : false,
    );

    test(
      'refuses a target it holds no library for, rather than compiling',
      () => expectLater(
        testCodeBuildHook(
          mainMethod: build_hook.main,
          targetOS: OS.linux,
          targetArchitecture: Architecture.riscv64,
          check: (_, _) {},
        ),
        throwsA(anything),
      ),
    );

    test(
      'refuses an app that supports an older iOS than the libraries',
      () => expectLater(
        testCodeBuildHook(
          mainMethod: build_hook.main,
          targetOS: OS.iOS,
          targetArchitecture: Architecture.arm64,
          iOSDeploymentVersion: AppleVersion(prebuiltIOSVersion - 1),
          check: (_, _) {},
        ),
        throwsA(anything),
      ),
    );
  });

  for (final checked in [
    EngineTarget.desktop.first,
    EngineTarget.parse('ios-arm64-simulator'),
    EngineTarget.parse('android-arm'),
  ]) {
    group('verifiedPrebuilt of $checked', () {
      late Directory root;
      late EngineTarget target;
      late File library;

      setUp(() {
        root = Directory.systemTemp.createTempSync('opaldb_prebuilt');
        target = checked;
        final directory = Directory.fromUri(target.prebuiltDirectory(root.uri))..createSync(recursive: true);
        library = File(
          p.join(directory.path, target.libraryFileName),
        )..writeAsBytesSync([for (var index = 0; index < 4096; index++) index]);
        PrebuiltManifest(
          file: target.libraryFileName,
          sha256: fileDigest(library),
          bytes: library.lengthSync(),
          triple: target.rustTriple,
          sources: 'sources',
        ).write(directory.uri);
      });

      tearDown(() => root.deleteSync(recursive: true));

      test('hands over a library that matches its manifest', () {
        final verified = verifiedPrebuilt(
          packageRoot: root.uri,
          target: target,
        );
        expect(verified?.path, library.path);
      });

      test(
        'finds nothing for a target without a manifest',
        () => expect(
          verifiedPrebuilt(
            packageRoot: root.uri,
            target: EngineTarget.parse('ios-arm64'),
          ),
          isNull,
        ),
      );

      test('refuses a library whose bytes changed', () {
        final bytes = library.readAsBytesSync();
        bytes[100] ^= 0xff;
        library.writeAsBytesSync(bytes);
        expect(
          () => verifiedPrebuilt(packageRoot: root.uri, target: target),
          throwsA(
            isA<EngineBuildError>().having(
              (error) => error.message,
              'message',
              allOf(
                contains('does not match its manifest'),
                contains('refuses to load it'),
                contains(fileDigest(library)),
              ),
            ),
          ),
        );
      });

      test('refuses a library cut short', () {
        library.writeAsBytesSync(library.readAsBytesSync().sublist(0, 100));
        expect(
          () => verifiedPrebuilt(packageRoot: root.uri, target: target),
          throwsA(isA<EngineBuildError>()),
        );
      });

      test('says a library named by its manifest is missing', () {
        library.deleteSync();
        expect(
          () => verifiedPrebuilt(packageRoot: root.uri, target: target),
          throwsA(
            isA<EngineBuildError>().having(
              (error) => error.message,
              'message',
              contains('is missing'),
            ),
          ),
        );
      });

      test('says a manifest that cannot be read is broken', () {
        File.fromUri(
          target.prebuiltDirectory(root.uri).resolve(PrebuiltManifest.fileName),
        ).writeAsStringSync('{"file": 3}');
        expect(
          () => verifiedPrebuilt(packageRoot: root.uri, target: target),
          throwsA(
            isA<EngineBuildError>().having(
              (error) => error.message,
              'message',
              contains('cannot be read'),
            ),
          ),
        );
      });
    });
  }

  test(
    'says what to install when cargo is missing',
    () => expectLater(
      buildFromSource(
        workspace: core,
        targetDirectory: Directory.systemTemp.uri.resolve('opaldb_none/'),
        target: EngineTarget.desktop.first,
        reason: 'opaldb has no prebuilt engine for macos-arm64',
        environment: {'PATH': ''},
      ),
      throwsA(
        isA<EngineBuildError>().having(
          (error) => error.message,
          'message',
          allOf(
            startsWith('opaldb has no prebuilt engine for macos-arm64, but '),
            contains('cargo was not found'),
            contains('https://rustup.rs'),
            contains('C compiler'),
          ),
        ),
      ),
    ),
  );
}

/// The configuration of a build of code for [os] on [architecture], with
/// [iOSSdk] and the oldest iOS [iOSVersion] for iOS and the oldest Android
/// API level [androidApi] for Android.
CodeConfig _codeConfig({
  required OS os,
  required Architecture architecture,
  IOSSdk iOSSdk = IOSSdk.iPhoneOS,
  int iOSVersion = prebuiltIOSVersion,
  int androidApi = prebuiltAndroidApi,
}) {
  final root = Directory.systemTemp.uri;
  final builder = BuildInputBuilder()
    ..setupShared(
      packageRoot: root,
      packageName: 'fiber_opaldb_dart',
      outputFile: root.resolve('output.json'),
      outputDirectoryShared: root,
    )
    ..setupBuildInput()
    ..config.setupBuild(linkingEnabled: false);
  CodeAssetExtension(
    linkModePreference: LinkModePreference.dynamic,
    targetArchitecture: architecture,
    targetOS: os,
    iOS: os == OS.iOS
        ? IOSCodeConfig(
            targetSdk: iOSSdk,
            deploymentVersion: AppleVersion(iOSVersion),
          )
        : null,
    android: os == OS.android ? AndroidCodeConfig(targetNdkApi: androidApi) : null,
  ).setupBuildInput(builder);
  return builder.build().config.code;
}
