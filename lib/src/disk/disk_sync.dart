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
import 'dart:ffi';
import 'dart:io';

/// Forces files and folders to the disk, further than `dart:io` can.
///
/// A journal survives a power cut only once its bytes and its name are on
/// the disk. `RandomAccessFile.flush` calls `fsync`, which on macOS leaves
/// the bytes in the cache of the drive, where a power cut loses them:
/// macOS asks for `fcntl(F_FULLFSYNC)` to empty that cache, as SQLite does
/// with its `fullfsync` setting. And the name of a file created or renamed
/// lives in its folder, which `dart:io` cannot open (`Is a directory`), so
/// a new generation of a journal could vanish whole after a crash although
/// its bytes were on the disk. This calls the C library the program already
/// holds, by `dart:ffi`: `open`, `fsync`, `fcntl` and `close`, on macOS,
/// iOS, Linux and Android. Windows flushes a file by `FlushFileBuffers`,
/// what `dart:io` already calls, and has no folder to force.
///
/// A system where the C library cannot be reached falls back to
/// `RandomAccessFile.flush` for a file and to nothing for a folder; each
/// call says whether it forced what it was given.
///
/// ```dart
/// DiskSync.file(journal);          // its bytes, past the cache of the drive
/// DiskSync.folder(journal.parent); // its name in its folder
/// ```
abstract final class DiskSync {
  /// Forces the bytes of [file] to the disk, past the cache of the drive on
  /// macOS and iOS; whether the C library did, `false` when only
  /// `RandomAccessFile.flush` could.
  static bool file(File file) {
    final calls = _calls;
    if (calls != null) {
      final fd = calls.openPath(file.path);
      if (fd >= 0) {
        try {
          if (_isApple && calls.fcntl(fd, _fullSync) == 0) return true;
          if (calls.fsync(fd) == 0) return true;
        } finally {
          calls.close(fd);
        }
      }
    }
    final opened = file.openSync(mode: FileMode.append);
    try {
      opened.flushSync();
    } finally {
      opened.closeSync();
    }
    return false;
  }

  /// Forces the names [folder] holds to the disk, those of files created,
  /// renamed or removed in it; whether it did, `false` on Windows and where
  /// the C library cannot be reached.
  static bool folder(Directory folder) {
    final calls = _calls;
    if (calls == null) return false;
    final fd = calls.openPath(folder.path);
    if (fd < 0) return false;
    try {
      return calls.fsync(fd) == 0;
    } finally {
      calls.close(fd);
    }
  }

  /// The command of `fcntl` that empties the cache of the drive on macOS
  /// and iOS.
  static const _fullSync = 51;

  /// Whether the system is macOS or iOS, where [_fullSync] exists.
  static final _isApple = Platform.isMacOS || Platform.isIOS;

  /// The functions of the C library, or `null` on Windows and where they
  /// cannot be found.
  static final _calls = _CLibrary.find();
}

/// The functions of the C library that [DiskSync] calls.
final class _CLibrary {
  /// The library of the program, whose functions are given.
  _CLibrary(
    this._open, {
    required this.fsync,
    required this.fcntl,
    required this.close,
    required Pointer<Uint8> Function(int) malloc,
    required void Function(Pointer<Uint8>) free,
  }) : _malloc = malloc,
       _free = free;

  /// The functions of the C library of this program, or `null` on Windows
  /// and where one is missing.
  static _CLibrary? find() {
    if (Platform.isWindows) return null;
    try {
      final library = DynamicLibrary.process();
      return _CLibrary(
        library.lookupFunction<Int32 Function(Pointer<Uint8>, Int32), int Function(Pointer<Uint8>, int)>('open'),
        fsync: library.lookupFunction<Int32 Function(Int32), int Function(int)>(
          'fsync',
        ),
        fcntl: library.lookupFunction<Int32 Function(Int32, Int32), int Function(int, int)>(
          'fcntl',
        ),
        close: library.lookupFunction<Int32 Function(Int32), int Function(int)>(
          'close',
        ),
        malloc: library.lookupFunction<Pointer<Uint8> Function(IntPtr), Pointer<Uint8> Function(int)>('malloc'),
        free: library.lookupFunction<Void Function(Pointer<Uint8>), void Function(Pointer<Uint8>)>('free'),
      );
    } on Object {
      return null;
    }
  }

  /// `open(path, flags)`, without the mode only a creation reads.
  final int Function(Pointer<Uint8> path, int flags) _open;

  /// `fsync(fd)`.
  final int Function(int fd) fsync;

  /// `fcntl(fd, command)`, without the argument [DiskSync] never passes.
  final int Function(int fd, int command) fcntl;

  /// `close(fd)`.
  final int Function(int fd) close;

  /// `malloc(size)`.
  final Pointer<Uint8> Function(int size) _malloc;

  /// `free(pointer)`.
  final void Function(Pointer<Uint8> pointer) _free;

  /// Opens [path] to read, a file or a folder, and gives its descriptor, or
  /// a negative number when it does not open.
  int openPath(String path) {
    final bytes = utf8.encode(path);
    final pointer = _malloc(bytes.length + 1);
    if (pointer.address == 0) return -1;
    try {
      pointer.asTypedList(bytes.length + 1)
        ..setAll(0, bytes)
        ..[bytes.length] = 0;
      return _open(pointer, 0);
    } finally {
      _free(pointer);
    }
  }
}
