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
import 'dart:isolate';

import 'package:meta/meta.dart';

import '../../disk/live_files.dart';

/// The watch of the folders of journals of this program, which tells each
/// tree that follows one when another program wrote in it.
///
/// A program that writes the same folder on the same disk, or git that
/// pulls, checks out or resets it, tells nothing: without a watch the model stays on what it read,
/// and in a tree that does not merge its writers its next save is refused.
/// The writes themselves are the signal: each save appends to a journal
/// of `.nodes/`, so the watch listens to that folder through the watch of
/// the system (FSEvents, inotify, ReadDirectoryChangesW), and the tree
/// then reads the journals again and refreshes its live models, which
/// costs a comparison of their stamps when nothing it holds changed.
///
/// One isolate watches every folder of the program, as one thread of Realm
/// listens to the commits of every file it opened: the events of the
/// system then never wait behind the work of the program, and the port
/// that brings them back does not keep the program alive, so a program
/// that ends while trees are watched ends. A folder the system cannot
/// watch, or whose watch fails, is compared every [LiveFiles.period]
/// instead; one that does not exist yet, or no longer does, is checked
/// every two seconds until it does. A folder the system watches is
/// compared all the same every two seconds, since the system drops events
/// under load. A folder removed while it is read reads as missing, and the
/// isolate outlives an error, so that removing one tree never ends the
/// watch of the others.
///
/// ```dart
/// JournalChanges.follow('/home/ada/my.library/.nodes', moved: () => refreshAll());
/// ```
abstract final class JournalChanges {
  /// What each tree that follows a folder does once a journal of it
  /// changed, by the path of the folder.
  static final _followers = <String, List<void Function()>>{};

  /// The port the watching isolate takes folders on, once it started, or
  /// `null` when it could not start, a program then left without a watch.
  static Future<SendPort?>? _commands;

  /// Whether a folder followed from now on is watched by the system when it
  /// can, `true`; a test sets it to `false` to run the comparison of stamps
  /// a system without a watch falls back to.
  @visibleForTesting
  static bool isBySystem = true;

  /// Whether the watch of a folder followed from now on drops every event
  /// of the system, `false`; a test sets it to `true` to see the comparison
  /// of [_FolderChanges.backstop] catch what a dropped event missed.
  @visibleForTesting
  static bool isDroppingEvents = false;

  /// Makes [moved] run each time a journal in the folder at [path]
  /// changes, a write of this program included, once the events of one
  /// burst of writes arrived, and once as soon as the watch is in place:
  /// a write made before, whose event the watch could not see, is then
  /// read all the same.
  static void follow(String path, {required void Function() moved}) {
    final followers = _followers[path];
    if (followers != null) {
      followers.add(moved);
      Timer.run(moved);
      return;
    }
    _followers[path] = [moved];
    unawaited(
      _follow(_Folder(path: path, isBySystem: isBySystem, isDroppingEvents: isDroppingEvents)),
    );
  }

  /// Stops [moved] from running at the changes of the folder at [path],
  /// which a tree calls once it is disposed, and stops the watch of the folder
  /// once nothing follows it any more: the system's watch, its comparisons
  /// and the timers of a folder that went, so that a program that opens and
  /// disposes of trees holds the watch of none it disposed of.
  ///
  /// A [moved] that does not follow the folder changes nothing.
  static void unfollow({required String path, required void Function() moved}) {
    final followers = _followers[path];
    if (followers == null || !followers.remove(moved)) return;
    if (followers.isNotEmpty) return;
    _followers.remove(path);
    unawaited(_send(_Unfollow(path)));
  }

  /// The number of folders followed now, which a test reads to see that a
  /// closed tree follows none.
  @visibleForTesting
  static int get followed => _followers.length;

  /// Asks the watching isolate, started first, to watch [folder].
  static Future<void> _follow(_Folder folder) => _send(folder);

  /// Sends [command] to the watching isolate, started first, after every
  /// command sent before it.
  static Future<void> _send(Object command) async {
    final commands = await (_commands ??= _start());
    commands?.send(command);
  }

  /// Starts the watching isolate, and gives the port it takes folders on,
  /// or `null` when it could not start.
  static Future<SendPort?> _start() async {
    final ready = Completer<SendPort?>();
    void received(Object? message) {
      if (message is SendPort) {
        ready.complete(message);
      } else if (message is String) {
        for (final moved in [...?_followers[message]]) {
          moved();
        }
      }
    }

    final events = RawReceivePort()
      ..keepIsolateAlive = false
      ..handler = received;
    try {
      await Isolate.spawn(
        _followJournals,
        events.sendPort,
        errorsAreFatal: false,
      );
    } on Object {
      events.close();
      return null;
    }
    return ready.future;
  }
}

/// The body of the watching isolate: takes each folder to watch on the
/// port it sends to [events] first, and sends back to [events] the path of
/// a folder each time a journal in it changed, once per burst of events.
///
/// It also sends the path of each folder once its watch started: the
/// watch takes the stamp of the folder as it is then, so a write made
/// between [JournalChanges.follow] and that moment, which starting the
/// isolate may stretch to seconds on a loaded machine, would show in no
/// event and in no comparison; the follower reads its journals again and
/// finds it.
void _followJournals(SendPort events) {
  final commands = RawReceivePort();
  final pending = <String>{};
  void moved(String path) {
    if (!pending.add(path)) return;
    Timer.run(() {
      pending.remove(path);
      events.send(path);
    });
  }

  final folders = <String, _FolderChanges>{};
  void received(Object? command) {
    if (command is _Folder) {
      folders.remove(command.path)?.stop();
      folders[command.path] = _FolderChanges(
        path: command.path,
        moved: moved,
        isBySystem: command.isBySystem,
        isDroppingEvents: command.isDroppingEvents,
      )..start();
      moved(command.path);
    } else if (command is _Unfollow) {
      folders.remove(command.path)?.stop();
    }
  }

  commands.handler = received;
  events.send(commands.sendPort);
}

/// A folder the watching isolate is asked to watch.
final class _Folder {
  /// The path of the folder.
  final String path;

  /// Whether the system watches it when it can ([JournalChanges.isBySystem]).
  final bool isBySystem;

  /// Whether its events are dropped ([JournalChanges.isDroppingEvents]).
  final bool isDroppingEvents;

  /// The folder at [path], watched by the system when [isBySystem], whose
  /// events are all dropped when [isDroppingEvents].
  const _Folder({required this.path, required this.isBySystem, required this.isDroppingEvents});
}

/// A folder the watching isolate stops watching, nothing following it any
/// more.
final class _Unfollow {
  /// The path of the folder.
  final String path;

  /// The command to stop watching the folder at [path].
  const _Unfollow(this.path);
}

/// The watch of one folder of journals, by the system when it can, by a
/// comparison of the stamps of its files otherwise.
final class _FolderChanges {
  /// Whether every event of the system is dropped, as a test asks.
  final bool isDroppingEvents;

  /// Whether the system may watch the folder.
  final bool isBySystem;

  /// The path of the folder.
  final String path;

  /// What a change of a journal of the folder calls.
  final void Function(String path) moved;

  /// The folder watched.
  final Directory _folder;

  /// The comparison that runs while the system does not watch the folder,
  /// `null` while it does.
  Timer? _timer;

  /// The stamp of the files of the folder at the last comparison.
  FileStamp _seen = FileStamp.missing;

  /// The events of the system's watch of the folder, `null` while the
  /// system does not watch it.
  StreamSubscription<FileSystemEvent>? _events;

  /// Whether [stop] ran, after which nothing starts again.
  var _isStopped = false;

  /// How often a folder the system watches is compared all the same,
  /// two seconds.
  ///
  /// The watch of the system drops events under load: inotify drops them
  /// once its queue is full, FSEvents when it falls behind, and Windows
  /// when the program reads them too late. Watchman reads the whole tree
  /// again then; here a comparison of the stamps of the journals, a listing
  /// of one folder, catches what a dropped event missed, two seconds late
  /// at most.
  static const backstop = Duration(seconds: 2);

  /// The comparison every [backstop] while the system watches the folder.
  Timer? _backstop;

  /// The watch of the folder at [path], which calls [moved] with it, by
  /// the system only when [isBySystem].
  _FolderChanges({required this.path, required this.moved, required this.isBySystem, required this.isDroppingEvents})
    : _folder = Directory(path);

  /// Stops every part of the watch: the events of the system, the
  /// comparisons and the wait for a folder that went.
  void stop() {
    _isStopped = true;
    unawaited(_events?.cancel());
    _events = null;
    _backstop?.cancel();
    _backstop = null;
    _timer?.cancel();
    _timer = null;
  }

  /// Watches the folder by the system when it exists and the system can,
  /// compares it every [LiveFiles.period] when the system cannot, and waits
  /// for a folder that does not exist, or no longer does, to exist.
  void start() {
    if (_isStopped) return;
    if (!_isBySystem) {
      _compare();
      return;
    }
    if (!_folder.existsSync()) {
      _waitForFolder();
      return;
    }
    _seen = _stampNow();
    _backstop = Timer.periodic(backstop, (_) => _checkStamp());
    _events = _folder.watch().listen(
      (_) {
        if (isDroppingEvents) return;
        _seen = _stampNow();
        moved(path);
      },
      onError: (Object _) => _fallBack(),
      onDone: _fallBack,
      cancelOnError: true,
    );
  }

  /// Checks every [backstop] whether the folder exists again, then tells
  /// [moved] and watches it: a tree removed whole, and made again, is
  /// followed again, while a folder gone costs one check every two
  /// seconds.
  void _waitForFolder() {
    if (_timer != null) return;
    _timer = Timer.periodic(backstop, (timer) {
      if (!_folder.existsSync()) return;
      timer.cancel();
      _timer = null;
      moved(path);
      start();
    });
  }

  /// Tells [moved] when the stamp of the folder moved since it was last
  /// seen.
  void _checkStamp() {
    final now = _stampNow();
    if (now == _seen) return;
    _seen = now;
    moved(path);
  }

  /// Stops the comparison of [backstop] once the watch of the system ended:
  /// compares every [LiveFiles.period] instead when it failed on a folder
  /// still there, and waits for a folder removed meanwhile to exist again.
  void _fallBack() {
    _events = null;
    _backstop?.cancel();
    _backstop = null;
    if (_isStopped) return;
    if (_folder.existsSync()) {
      _compare();
    } else {
      _waitForFolder();
    }
  }

  /// Compares the stamp of the files of the folder every
  /// [LiveFiles.period], for a folder the system does not watch.
  void _compare() {
    if (_timer != null) return;
    _seen = _stampNow();
    _timer = Timer.periodic(LiveFiles.period, (_) => _checkStamp());
  }

  /// Whether the system watches the folder.
  bool get _isBySystem => isBySystem && FileSystemEntity.isWatchSupported;

  /// The stamp of the files of the folder now, [FileStamp.missing] for a
  /// folder that does not exist, one removed while it is listed included:
  /// the program removes a tree whenever it likes, and an error here would
  /// end the watch of every tree of the program.
  FileStamp _stampNow() {
    try {
      return FileStamp.of(_folder.listSync().whereType<File>());
    } on FileSystemException {
      return FileStamp.missing;
    }
  }
}
