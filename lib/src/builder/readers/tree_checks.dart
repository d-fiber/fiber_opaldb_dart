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

import 'package:analyzer/dart/element/element.dart';
import 'package:source_gen/source_gen.dart';

import '../specs/tree_part.dart';
import 'refusal.dart';

/// Refuses a root that is no abstract class handing out the static
/// `initialize` of its generated class, or that declares a constructor: a
/// tree is built by `initialize`, which gives it its folder and hands it
/// over ready.
void checkRoot(ClassElement element) {
  final name = element.name!;
  if (!element.isAbstract || !_hasInitialize(element) || element.constructors.any((c) => c.isOriginDeclaration)) {
    throw InvalidGenerationSourceError(
      '`$name` is an abstract class built by the static initialize of `\$$name`, '
      'which gives it its folder: declare `static const initialize = \$$name.initialize;` '
      'and no constructor.',
      element: element,
    );
  }
  if (element.isFinal || element.isBase || element.isSealed) {
    throw InvalidGenerationSourceError(
      '`$name` is implemented by `\$$name`, which the generated library '
      'declares: declare it `abstract interface class $name`.',
      element: element,
    );
  }
}

/// Refuses the class of a folder that the generated library can not
/// implement, or that declares a constructor.
void checkFolder(ClassElement element) {
  final name = element.name!;
  if (element.constructors.any(
    (constructor) => constructor.isOriginDeclaration,
  )) {
    throw InvalidGenerationSourceError(
      '`$name` is a folder of the tree, whose class the generator writes: '
      'it declares no constructor, its path comes from the member that '
      'holds it.',
      element: element,
    );
  }
  if (element.isFinal || element.isBase || element.isSealed) {
    throw InvalidGenerationSourceError(
      '`$name` is a folder of the tree, which the generated library '
      'implements: declare it `abstract interface class $name`.',
      element: element,
    );
  }
}

/// Refuses a root that seals and names `crypto.xml` by a member, the file
/// of its public key.
void checkKeyFile({required ClassElement element, required List<TreePart> parts}) {
  final isSealing = parts.any((part) => part.isHoldingSealedFields);
  if (isSealing && parts.any((part) => part.path == 'crypto.xml')) {
    throw InvalidGenerationSourceError(
      '`${element.name}` keeps its public key in crypto.xml, which a member '
      'names too: rename the member.',
      element: element,
    );
  }
}

/// Refuses two parts at one path, a part inside the folder another one
/// owns, and a getter of the extension that a member already takes.
///
/// Two paths are compared without their case: the file systems of macOS
/// and Windows take `Notes.xml` and `notes.xml` for one file, where the
/// two parts would write over each other.
void checkOverlaps({required ClassElement element, required List<TreePart> parts}) {
  final name = element.name!;
  for (var index = 0; index < parts.length; index++) {
    final part = parts[index];
    final path = part.path.toLowerCase();
    final owned = part.ownedFolder?.toLowerCase();
    for (final other in parts.skip(index + 1)) {
      final isClash = path == other.path.toLowerCase() || (owned != null && owned == other.ownedFolder?.toLowerCase());
      if (isClash) {
        throw InvalidGenerationSourceError(
          '`$name.${part.name}` and `$name.${other.name}` both write under '
          '${part.ownedFolder ?? part.path}: rename one of them.',
          element: element,
        );
      }
    }
  }
  final names = parts.map((part) => part.name).toSet();
  for (final part in parts) {
    final taken = part.argumentName;
    final owner = _extensionNames.contains(taken)
        ? 'the extension of the tree'
        : part is FoldersPart && names.contains(taken)
        ? 'another member'
        : null;
    if (owner != null) {
      throw InvalidGenerationSourceError(
        '`$name.${part.name}` takes the name `$taken`, which $owner already '
        'takes: rename it.',
        element: element,
      );
    }
  }
}

/// Refuses [member] of a tree when the generated class could not implement
/// it, a private member of another library, or when its name holds a `$`,
/// which the generated code would read inside the text of its path as the
/// start of an interpolation.
void checkMemberName(ExecutableElement member) {
  final name = member.name!;
  if (name.startsWith('_')) {
    refuse(
      member: member,
      reason:
          'is private, which the generated class, in a library of its own, can '
          'not implement: make it public',
    );
  }
  if (name.contains(r'$')) {
    refuse(member: member, reason: r'holds a `$`, which its path can not hold: rename it');
  }
}

/// Refuses the tree class [element] whose name holds a `$`, which the
/// generated code would read inside its texts as the start of an
/// interpolation.
void checkCodeName(ClassElement element) {
  final name = element.name!;
  if (!name.contains(r'$')) return;
  throw InvalidGenerationSourceError(
    '`$name` holds a `\$`, which the generated code names it by in its '
    'texts: rename the class.',
    element: element,
  );
}

/// The names the extension of a tree and its content take, which no member
/// may take.
const _extensionNames = {
  'layout',
  'create',
  'check',
  'rotateKey',
  'resetKeys',
  'get',
  'getSync',
  'stream',
  'value',
  'readFrom',
  'saveState',
  'flush',
  'transaction',
  'dispose',
  'isDisposed',
  'remove',
  'isExists',
  'initialize',
  'isInitialized',
  'exportXml',
  'treeFiles',
  'treeSealedFiles',
};

/// Whether [element] has an unnamed factory constructor that takes nothing.
bool _hasInitialize(ClassElement element) =>
    element.fields.any((field) => field.isStatic && field.name == 'initialize');
