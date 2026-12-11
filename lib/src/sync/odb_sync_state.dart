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

/// Where the changes of this writer stand with the server: all received,
/// some not yet, or no connection open.
///
/// A save is on the disk of this writer first (`OdbSaveState`); this state
/// tells the other half, whether a server holds it too, which the server
/// says by telling what it knows of this writer after the lines it took. A
/// screen shows both: "Saved" offline, "Synced" once the server has it.
///
/// ```dart
/// library.syncState.listen((state) => cloud.icon = switch (state) {
///   OdbSynced() => Icons.cloud_done,
///   OdbUnsynced() => Icons.cloud_upload,
///   OdbOffline() => Icons.cloud_off,
/// });
/// ```
sealed class OdbSyncState {
  /// A state.
  const OdbSyncState();
}

/// A server connected holds every change this writer made.
final class OdbSynced extends OdbSyncState {
  /// The state of a writer whose changes a server holds.
  const OdbSynced();
}

/// A server is connected, and some change of this writer is on its way, or
/// not confirmed yet.
final class OdbUnsynced extends OdbSyncState {
  /// The state of a writer with changes a server does not hold yet.
  const OdbUnsynced();
}

/// No connection is open: the changes stay on this writer's disk, and leave
/// at the next connection.
final class OdbOffline extends OdbSyncState {
  /// The state of a writer without any connection.
  const OdbOffline();
}
