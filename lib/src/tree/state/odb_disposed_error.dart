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

/// The error of a tree used after `dispose`: a read, a write, a stream or a
/// flush of the tree, of one of its files, or of one of its folders.
///
/// A disposed tree has let go of everything it held: the following of its
/// journals, the streams its callers listened to, which ended, and the
/// documents it read. Using it then is a mistake of the program, as using a
/// closed sink is, so it throws this error rather than reading the folder
/// again behind the caller's back. A program that needs the folder again
/// builds a new tree and initializes it.
///
/// ```dart
/// await library.dispose();
/// library.bookstore.getSync(); // throws an OdbDisposedError
/// ```
final class OdbDisposedError extends StateError {
  /// The name of the class of the tree.
  final String tree;

  /// The folder of the tree.
  final String folder;

  /// The error of the tree class [tree], whose folder was [folder].
  OdbDisposedError({required this.tree, required this.folder})
    : super(
        '$tree at $folder is disposed: build a new $tree and initialize it to '
        'use the folder again.',
      );
}
