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

import 'package:meta/meta.dart';

/// How a tree waits for the file of a SHA-256, completing once the file
/// is in its `.assets` folder.
@internal
typedef AssetFetcher = Future<void> Function(String sha256);

/// The fetchers of the trees open in this isolate, by the folder of their
/// `.assets`, the latest open first: two trees of one folder, a tree read
/// again in a test for instance, fetch for each other.
final _fetchers = <String, List<AssetFetcher>>{};

/// Makes [fetcher] fetch the files of [folder], a folder of `.assets`.
@internal
void registerFetcher({required String folder, required AssetFetcher fetcher}) =>
    (_fetchers[folder] ??= []).insert(0, fetcher);

/// Asks every tree open on [folder] to fetch the file [sha256], and
/// completes once one of them holds it.
///
/// An asset read from a tree knows the folder of its `.assets` and not
/// the tree, which this registry finds for it.
///
/// Throws a [StateError] when no tree of this isolate is open on [folder].
@internal
Future<void> fetchAsset({required String folder, required String sha256}) {
  final fetchers = _fetchers[folder];
  if (fetchers == null || fetchers.isEmpty) {
    return Future.error(
      StateError('No tree is open on $folder to fetch $sha256 for.'),
    );
  }
  return Future.any(fetchers.map((fetcher) => fetcher(sha256)).toList());
}
