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

import '../../disk/live_files.dart';
import 'odb_live.dart';

/// Whether a folder exists: [value] now, and [stream] as it changes.
///
/// ```dart
/// library.isExists.value; // false
/// library.isExists.stream.listen(print); // false, then true once created
/// ```
final class OdbExists implements OdbLive<bool> {
  /// The folder followed.
  final String folder;

  /// Asks whether [folder] exists now.
  final bool Function() _check;

  /// The live value behind [stream].
  late final _liveValue = LiveFiles<bool>(
    stamp: () => FileStamp.ofNames([if (_isOnDisk) folder]),
    build: () => _isOnDisk,
  );

  /// What [value] throws once [dispose] ran, `null` before.
  Error Function()? _refusal;

  /// Whether [folder] exists, or the file at [folder] when [isFile].
  OdbExists({required this.folder, bool isFile = false})
    : _check = isFile ? (() => File(folder).existsSync()) : (() => Directory(folder).existsSync());

  /// Whether [folder] exists, as `check` says, for a folder of a tree file,
  /// which exists while a document lies in it.
  OdbExists.of({required this.folder, required this._check});

  /// Whether the folder exists now.
  ///
  /// Throws the error [dispose] was given once it ran.
  @override
  bool get value {
    if (_refusal case final refusal?) throw refusal();
    return _isOnDisk;
  }

  /// Whether the folder exists now, asked of the disk.
  bool get _isOnDisk => _check();

  /// Whether the folder exists: once as soon as a listener listens, then at
  /// each change, compared every 250 ms while one listens, until the tree
  /// is disposed.
  @override
  Stream<bool> get stream => _liveValue.stream;

  /// Tells the listeners of [stream] at once when the folder appeared or
  /// went, which a create calls after it made the folder.
  void compare() => _liveValue.compare();

  /// Ends [stream] and makes every later use throw what [refusal] builds,
  /// which the tree calls once it is disposed.
  void dispose(Error Function() refusal) {
    _refusal ??= refusal;
    _liveValue.dispose(refusal);
  }
}
