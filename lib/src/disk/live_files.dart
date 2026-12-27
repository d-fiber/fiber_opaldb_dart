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
import 'dart:io';

import 'package:rxdart/rxdart.dart';

/// What a set of files was on disk at one moment: the date and the size of
/// each, or that none of them was there.
///
/// Two equal stamps mean nothing moved between them, so a reader keeps what
/// it read and a writer knows nobody wrote since its read. A writer that
/// changes a file within the same microsecond and to the same size goes
/// unseen, which the date of a file system can not tell apart.
extension type const FileStamp._(String _text) implements Object {
  /// The stamp of files that are not there.
  static const missing = FileStamp._('');

  /// The stamp of [files], each one present or not.
  factory FileStamp.of(Iterable<File> files) {
    final parts = [
      for (final file in files)
        if (file.statSync() case final stat when stat.type != FileSystemEntityType.notFound)
          '${file.path}:${stat.modified.microsecondsSinceEpoch}:${stat.size}',
    ];
    return parts.isEmpty ? missing : FileStamp._(parts.join('\n'));
  }

  /// The stamp of the entries [names] of a folder, which moves when one is
  /// added or removed, not when a file inside one changes.
  factory FileStamp.ofNames(Iterable<String> names) => names.isEmpty ? missing : FileStamp._(names.join('\n'));
}

/// One live value shared by every listener of a stream that follows files.
///
/// A `BehaviorSubject` keeps the stamp of the files the listeners were last
/// told, so a listener gets a value as soon as it listens, then one each time
/// [stamp] changes, compared every [period] while one listens at least. The
/// subject holds the stamp and not the value: each listener, and each call
/// of [value], gets a value built for it, which matters for a model changed
/// in place, since two listeners never change the same instance.
///
/// A value that fails to build comes as an error, once until the files move
/// again, and the stream goes on.
///
/// ```dart
/// final live = LiveFiles(stamp: () => FileStamp.of([file]), build: file.readAsStringSync);
/// live.stream.listen(print); // the text now, then at each change
/// live.value; // the text now
/// ```
final class LiveFiles<T> {
  /// Whether the live value compares nothing now, or `null` for one never
  /// paused.
  final bool Function()? _isPaused;

  /// How often the files are compared while the stream has listeners.
  static const Duration period = Duration(milliseconds: 250);

  /// The stamp of the files followed.
  final FileStamp Function() stamp;

  /// Builds a value from the files as they are now.
  final T Function() build;

  /// The stamp the listeners were last told, which starts the timer of the
  /// comparisons with the first listener and stops it with the last.
  late final _seen = BehaviorSubject<FileStamp>(
    sync: true,
    onListen: () => _timer ??= Timer.periodic(period, (_) => compare()),
    onCancel: () {
      _timer?.cancel();
      _timer = null;
    },
  );

  /// The timer of the comparisons, running while there are listeners.
  Timer? _timer;

  /// What a use of the live value throws once [dispose] ran, `null` before.
  Error Function()? _refusal;

  /// A live value that compares [stamp] and builds each value by [build], and
  /// compares nothing while `isPaused` says so: the tree pauses its live values
  /// while the body of a transaction runs, so that no listener sees the
  /// transaction before it is written.
  LiveFiles({required this.stamp, required this.build, this._isPaused});

  /// Whether [dispose] ran.
  bool get isDisposed => _refusal != null;

  /// A value built from the files as they are now, of its own.
  ///
  /// Throws what [build] throws, and the error [dispose] was given once it
  /// ran.
  T get value {
    _refuseClosed();
    return build();
  }

  /// The values, one at listening, then one at each change of the files.
  ///
  /// The stamp is compared before each listener listens, so the first value
  /// it gets is the files as they are, never as a listener long gone saw
  /// them. The stream ends once the live value is disposed; asked for after, it
  /// throws the error [dispose] was given, and a stream taken before and
  /// listened to after gives that error.
  Stream<T> get stream {
    _refuseClosed();
    return Rx.defer(() {
      if (_refusal case final refusal?) return Stream<T>.error(refusal());
      _tellWhenMoved();
      return _seen.stream.map((_) => build());
    }, reusable: true);
  }

  /// Tells every listener when the files moved since the last time, which a
  /// writer calls after it wrote so that its change comes without waiting.
  void compare() {
    if (_isPaused?.call() ?? false) return;
    if (_refusal == null && _seen.hasListener) _tellWhenMoved();
  }

  /// Stops the comparisons and ends the stream of every listener, so that
  /// nothing of the live value runs or holds the files any more; each later use
  /// throws what [refusal] builds.
  ///
  /// A live value disposed already stays as it is.
  void dispose(Error Function() refusal) {
    if (_refusal != null) return;
    _refusal = refusal;
    _timer?.cancel();
    _timer = null;
    unawaited(_seen.close());
  }

  /// Throws what [dispose] was given once it ran.
  void _refuseClosed() {
    if (_refusal case final refusal?) throw refusal();
  }

  /// Gives the subject the stamp now when it differs from the last one.
  void _tellWhenMoved() {
    final now = stamp();
    if (_seen.valueOrNull != now) _seen.add(now);
  }
}
