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

// coverage:ignore-file

/// The C functions of the write lock of a tree, as `dart:ffi` calls them.
///
/// Each function is the one of the same name in the crate `opaldb-ffi` of
/// `fiber_opaldb_core`, found in the library that the build hook of
/// `fiber_opaldb` hands to the Dart build as the code asset
/// `package:fiber_opaldb/native`; this package holds no library. Taking a lock
/// opens its lock file, so it is no leaf call; giving it back only closes it.
@DefaultAsset('package:fiber_opaldb/native')
library;

import 'dart:ffi';

/// Takes the lock of the lock file [path], made with its folders when
/// missing, when no other holder has it,
/// writes into [held] the number that names it and gives one; gives zero
/// when another holder has it, and a negative code for a failure.
@Native<Int32 Function(Pointer<Char>, Pointer<Uint64>)>(
  symbol: 'opaldb_lock_take',
)
external int opaldbLockTake(Pointer<Char> path, Pointer<Uint64> held);

/// Gives back the lock [held] names, and gives zero, or a negative code for
/// a number the library never gave or took back already.
@Native<Int32 Function(Uint64)>(symbol: 'opaldb_lock_give_back', isLeaf: true)
external int opaldbLockGiveBack(int held);

/// Checks that the lock [held] names is still the lock every other holder
/// takes, before a write: gives one when the path of its file still names
/// the file locked, two when that file was removed while it was held and
/// the file the path names now was locked instead, zero when another
/// holder has that file, and a negative code for a failure.
@Native<Int32 Function(Uint64)>(symbol: 'opaldb_lock_keep')
external int opaldbLockKeep(int held);
