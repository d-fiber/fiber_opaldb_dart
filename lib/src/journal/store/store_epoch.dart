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

part of 'node_store.dart';

/// How a store keeps the journals of its author safe from git: the epoch
/// it writes ([WriterEpoch]), and the files git reads beside them.
extension _StoreEpochs on NodeStore {
  /// Makes sure the journal this writer appends to is the one its epoch
  /// last wrote ([NodeStore.ensureEpoch]).
  ///
  /// It first checks that the lock held is still the one every other
  /// holder takes ([WriteLock.keepHeld]): every write and every compaction
  /// comes through here, and reads the journals again right after, so that
  /// a lock file `git clean -fdx` removed while it was held is locked again,
  /// or the write refused, before anything is written.
  void _ensureEpoch() {
    WriteLock.keepHeld();
    final author = this.author;
    if (author == null) return;
    _writeGitFiles();
    final String fingerprint;
    final File file;
    switch (_medium) {
      case _TreeFileMedium(:final place):
        fingerprint = place.fingerprint();
        file = place.epochFile(section: section, author: author);
      case _FolderMedium():
        fingerprint = WriterEpoch.fingerprintOf(folder);
        file = NodeStore._epochFileOf(folder: folder, author: author);
    }
    final held = WriterEpoch.read(file);
    if (held != null) clock.observe(held.clock);
    final epoch = held != null && held.fingerprint == fingerprint && (isFile || held.isOn(journals))
        ? held
        : (WriterEpoch.fresh(fingerprint: fingerprint, clock: clock.latest)..write(file));
    if (epoch.id != replica) _switchTo(epoch.id);
    _epoch = epoch;
  }

  /// Notes in the epoch of this writer that its journal now stands
  /// [length] bytes long, ending with [end]; does nothing without an
  /// [NodeStore.author].
  void _noteEpoch({required int length, required Uint8List end}) {
    final author = this.author;
    final epoch = _epoch;
    if (author == null || epoch == null) return;
    switch (_medium) {
      case _TreeFileMedium(:final place):
        _epoch = epoch.after(generation: 0, length: 0, end: Uint8List(0), clock: clock.latest)
          ..write(place.epochFile(section: section, author: author));
      case _FolderMedium():
        _epoch = epoch.after(
          generation: _generation ?? journals.latestGeneration(),
          length: length,
          end: end,
          clock: clock.latest,
        )..write(NodeStore._epochFileOf(folder: folder, author: author));
    }
  }

  /// Makes [id] the epoch this store writes and stamps with: its journal
  /// is read by the next refresh like any other.
  void _switchTo(String id) {
    _replica = id;
    clock.replica = id;
    journals.replica = id;
    _knowledge.replica = id;
    _generation = null;
    _compactedSize = 0;
  }

  /// Writes the `.gitignore` and the `.gitattributes` of `.nodes` and of
  /// `.assets`, unless the folder holds them already: git then leaves out
  /// the files a write keeps only for a moment and the previews each clone
  /// makes again, and never merges, diffs or converts the ends of the lines
  /// of a journal, which only grows, or of a file of `.assets`, which never
  /// changes. The files of the developer, such as a `.gitignore` above the
  /// tree, stay as they are.
  ///
  /// They come with the first write of the tree, those of `.assets` too,
  /// so that a clone that pulls the tree before it writes never makes them
  /// on its own: git refuses to pull a file over one it does not track,
  /// even of the same bytes. Every write checks them again, so that one
  /// removed by hand, by a checkout or by a tool comes back at the next
  /// write; one in place costs a `stat`.
  ///
  /// A tree file gets the line of the `.gitattributes` of its folder that
  /// lets git merge it instead ([TreeFilePlace.ensureGitAttributes]).
  void _writeGitFiles() {
    switch (_medium) {
      case _TreeFileMedium(:final place):
        place.ensureGitAttributes();
      case _FolderMedium():
        for (final MapEntry(key: path, value: text) in NodeStore.gitFiles.entries) {
          writeFileOnce(File(p.join(folder, path)), text: text);
        }
    }
  }
}
