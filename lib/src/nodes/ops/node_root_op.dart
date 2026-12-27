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

part of 'node_op.dart';

/// Makes [root], a node created without place, the model of its file, or
/// removes the file for `null`.
final class NodeRootOp extends NodeOp {
  /// The kind of a write of the root.
  static const _code = 5;

  /// The byte of a write that removes the file, which carries nothing more.
  static const _noRoot = 0;

  /// The byte of a write that names a root, its stamp after it.
  static const _aRoot = 1;

  /// The root, or `null` for no file.
  final NodeId? root;

  /// The write of the root of a file.
  const NodeRootOp(super.stamp, {required this.root});

  /// The write of the root [_writeBody] wrote, made at [stamp].
  factory NodeRootOp._readBody({required OdbStamp stamp, required NodeReader input, required NodeWriters writers}) =>
      NodeRootOp(stamp, root: input.byte() == _noRoot ? null : writers.readStamp(input));

  @override
  int get _kind => _code;

  @override
  void _writeBody({required NodeWriter out, required NodeWriters writers}) {
    final root = this.root;
    if (root == null) {
      out.byte(_noRoot);
    } else {
      out.byte(_aRoot);
      writers.writeStamp(out, stamp: root);
    }
  }
}
