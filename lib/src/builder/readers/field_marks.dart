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

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';

/// The marks the initializer of a field of a model calls: `.attribute()`
/// and `.sealed()` (`OdbFieldMarks`), which say how its file writes it, and
/// `.named(...)`, `.renamedFrom(...)` and `.entriesNamed(...)`, which name
/// it in its files.
///
/// A model carries no annotation, so the generator reads how a field is
/// written from the code that declares it: the element of the field gives
/// its type but not its initializer, and the source of its library does.
/// Each library is parsed once per build, its unit kept by the fragment of
/// the library, which a next build makes anew.
///
/// A mark the generator could not see would change nothing in silence, so
/// a field is read only when its initializer builds it by its class, then
/// calls its marks: [built] is `null` for a field built any other way, by a
/// function, a getter or a constructor, which the model reader refuses. A
/// mark that names takes a string literal, the only text the generator
/// reads from the source; [unread] says which mark was given anything else.
///
/// ```dart
/// // final until = DateTimeOdb.optional().attribute();
/// FieldMarks.of(until).isAttribute; // true
/// // final writer = StringOdb().renamedFrom('author');
/// FieldMarks.of(writer).earlierNames; // ['author']
/// // final name = makeName();
/// FieldMarks.of(name).built; // null, and the initializer 'makeName()'
/// ```
final class FieldMarks {
  /// The marks of a field whose source the build cannot read, a field the
  /// language declares itself, taken as built by its class.
  static const _unread = FieldMarks(
    isAttribute: false,
    isSealed: false,
    built: 'its class',
    initializer: null,
  );

  /// Whether the field is written as an attribute (`.attribute()`).
  final bool isAttribute;

  /// Whether the file keeps the value of the field sealed (`.sealed()`).
  final bool isSealed;

  /// The class the initializer builds the field by, `StringOdb` for
  /// `StringOdb.optional().attribute()`, or `null` when the initializer
  /// builds it any other way or the field has none.
  final String? built;

  /// The source of the initializer, `makeName()`, or `null` for a field
  /// without one.
  final String? initializer;

  /// The names `.named(...)` gives, in the order of the source: none, one,
  /// or more, which the model reader refuses.
  final List<String> named;

  /// The names `.renamedFrom(...)` gives, in the order of the source, the
  /// latest first.
  final List<String> earlierNames;

  /// The names `.entriesNamed(...)` gives, in the order of the source.
  final List<String> entriesNamed;

  /// The source of the first mark that names by anything but a string
  /// literal, `.named(prefix + 'x')`, or `null`.
  final String? unread;

  /// The names of the marks, which [_builtBy] steps over to reach the
  /// construction of the field.
  static const _marks = {
    'attribute',
    'sealed',
    ..._namingMarks,
  };

  /// The marks that take a name, a string literal.
  static const _namingMarks = {'named', 'renamedFrom', 'entriesNamed'};

  /// The unit of each library parsed in this build, by its fragment.
  static final _units = Expando<CompilationUnit>('units');

  /// The marks of a field: [isAttribute] and [isSealed], the names
  /// [named], [earlierNames] and [entriesNamed], and how it is [built] from
  /// its [initializer].
  const FieldMarks({
    required this.isAttribute,
    required this.isSealed,
    required this.built,
    required this.initializer,
    this.named = const [],
    this.earlierNames = const [],
    this.entriesNamed = const [],
    this.unread,
  });

  /// The marks the initializer of [field] calls, none for a field whose
  /// source the build cannot read.
  factory FieldMarks.of(FieldElement field) {
    final fragment = field.firstFragment;
    final library = fragment.libraryFragment;
    final offset = fragment.nameOffset;
    if (offset == null) return _unread;
    final unit = _units[library] ??= parseString(
      content: library.source.contents.data,
      throwIfDiagnostics: false,
    ).unit;
    final finder = _DeclarationFinder(offset);
    unit.accept(finder);
    final initializer = finder.found?.initializer;
    final calls = _callsOf(initializer);
    List<String> texts(String mark) => [
      for (final call in calls)
        if (call.name == mark && call.text != null) call.text!,
    ];
    final unread = [
      for (final call in calls)
        if (_namingMarks.contains(call.name) && call.text == null) call,
    ];
    return FieldMarks(
      isAttribute: calls.any((call) => call.name == 'attribute'),
      isSealed: calls.any((call) => call.name == 'sealed'),
      built: _builtBy(initializer),
      initializer: initializer?.toSource(),
      named: texts('named'),
      earlierNames: texts('renamedFrom'),
      entriesNamed: texts('entriesNamed'),
      unread: unread.isEmpty ? null : unread.first.source,
    );
  }

  /// The methods [expression] calls one after the other, in the order of
  /// the source: `StringOdb().named('a').attribute()` gives `named` with
  /// `a`, then `attribute`; a cascade gives its sections too.
  static List<_MarkCall> _callsOf(Expression? expression) {
    final calls = <_MarkCall>[];
    var current = expression;
    while (true) {
      switch (current) {
        case MethodInvocation(:final methodName, :final target):
          calls.add(_MarkCall.of(name: methodName.name, invocation: current));
          current = target;
        case CascadeExpression(:final target, :final cascadeSections):
          for (final section in cascadeSections.reversed) {
            if (section case MethodInvocation(:final methodName)) {
              calls.add(_MarkCall.of(name: methodName.name, invocation: section));
            }
          }
          current = target;
        case ParenthesizedExpression(:final expression):
          current = expression;
        default:
          return calls.reversed.toList();
      }
    }
  }
}

/// One method an initializer calls: its [name], and its only argument when
/// it is a string literal.
final class _MarkCall {
  /// The name of the method.
  final String name;

  /// The text of its only argument, a string literal, or `null`.
  final String? text;

  /// The call as the source writes it, `.named(prefix + 'x')`.
  final String source;

  /// The call of [name] with the literal [text], written [source].
  const _MarkCall({required this.name, required this.text, required this.source});

  /// The call [invocation] of the method [name].
  factory _MarkCall.of({required String name, required MethodInvocation invocation}) {
    final arguments = invocation.argumentList.arguments;
    final text = arguments.length == 1
        ? switch (arguments.single) {
            final SimpleStringLiteral literal => literal.value,
            _ => null,
          }
        : null;
    return _MarkCall(name: name, text: text, source: '.$name${invocation.argumentList}');
  }
}

/// The class [expression] builds a field by, its marks and cascades stepped
/// over: `ObjectOdb<Book>()`, `StringOdb.optional()` or a prefixed
/// `opal.StringOdb()` give the name of the class, and a call of a function
/// (`makeName()`), a getter or anything else gives `null`. A class is told
/// from a function by its first letter, upper case, as the language style
/// of every Dart project writes it.
String? _builtBy(Expression? expression) {
  var current = expression;
  while (true) {
    switch (current) {
      case MethodInvocation(:final methodName, :final target?) when FieldMarks._marks.contains(methodName.name):
        current = target;
      case CascadeExpression(:final target):
        current = target;
      case ParenthesizedExpression(:final expression):
        current = expression;
      case MethodInvocation(:final methodName, target: null) when _isClassName(methodName.name):
        return methodName.name;
      case MethodInvocation(
            :final methodName,
            target: SimpleIdentifier(:final name),
          )
          when _isClassName(methodName.name) && !_isClassName(name):
        return methodName.name;
      case MethodInvocation(
            methodName: SimpleIdentifier(name: 'optional'),
            target: final Identifier target,
          )
          when _isClassName(_lastName(target)):
        return _lastName(target);
      case InstanceCreationExpression(:final constructorName):
        return constructorName.type.name.lexeme;
      default:
        return null;
    }
  }
}

/// Whether [name] reads as the name of a class, its first letter upper
/// case.
bool _isClassName(String name) => name.isNotEmpty && name[0].toUpperCase() == name[0] && name[0] != '_';

/// The last name of [identifier], `StringOdb` for `opal.StringOdb`.
String _lastName(Identifier identifier) => switch (identifier) {
  PrefixedIdentifier(:final identifier) => identifier.name,
  SimpleIdentifier(:final name) => name,
};

/// Finds the declaration of a variable whose name starts at [offset].
final class _DeclarationFinder extends RecursiveAstVisitor<void> {
  /// Where the name of the field starts in the source.
  final int offset;

  /// The declaration found, or `null`.
  VariableDeclaration? found;

  /// The finder of the declaration named at [offset].
  _DeclarationFinder(this.offset);

  @override
  void visitVariableDeclaration(VariableDeclaration node) {
    if (node.name.offset == offset) found = node;
  }
}
