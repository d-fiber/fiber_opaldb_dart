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

import 'package:build/build.dart';
import 'package:build_test/build_test.dart';
import 'package:fiber_opaldb_dart/builder.dart';
import 'package:logging/logging.dart';
import 'package:test/test.dart';

import '../support/test_engine.dart';

const otherLibrary = '''
import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';

class Page {
  Page();
  factory Page.fromXml(XmlElement element) => throw 0;
  XmlElement toXml() => throw 0;
}

abstract interface class Open {
  FileOdb<Page> get page;
}

abstract final class Closed {
  FileOdb<Page> get page;
}
''';

final class BuildResult {
  final List<String> errors;
  final String part;

  const BuildResult({required this.errors, required this.part});
}

final class BuildOutputs {
  final List<String> errors;
  final TestReaderWriter readerWriter;

  const BuildOutputs({required this.errors, required this.readerWriter});

  String of(String asset) {
    final id = AssetId.parse(asset);
    return readerWriter.testing.exists(id) ? readerWriter.testing.readString(id) : '';
  }
}

String treeLibrary({required String name, required String declarations}) =>
    '''
import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';

import '$name.g.dart';
import 'other.dart';

export '$name.g.dart';

$declarations
''';

Future<BuildOutputs> generate(Map<String, String> sources) async {
  final errors = <String>[];
  final readerWriter = TestReaderWriter(rootPackage: 'probe');
  await readerWriter.testing.loadIsolateSources();
  await testBuilder(
    opaldb(BuilderOptions.empty),
    {'probe|lib/other.dart': otherLibrary, ...sources},
    rootPackage: 'probe',
    readerWriter: readerWriter,
    flattenOutput: true,
    onLog: (log) {
      if (log.level >= Level.SEVERE) errors.add(log.message);
    },
  );
  return BuildOutputs(errors: errors, readerWriter: readerWriter);
}

Future<BuildResult> build(String declarations) async {
  final outputs = await generate({
    'probe|lib/model.dart': treeLibrary(name: 'model', declarations: declarations),
  });
  return BuildResult(errors: outputs.errors, part: outputs.of('probe|lib/model.g.dart'));
}

const shopLibrary = '''
import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';

class Shop {
  final name = StringOdb().attribute();
  final books = ListOdb<Book>();
}

class Book {
  final title = StringOdb();
}
''';

String deskTree({required String name, required String member}) =>
    '''
import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';

import 'desk.dart';
import '$name.g.dart';

export '$name.g.dart';

@OpalDB()
abstract interface class ${name.toUpperCase()} {
  static const initialize = \$${name.toUpperCase()}.initialize;
  $member
}
''';

String shopTree(String name) =>
    '''
import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';

import 'shop.dart';
import '$name.g.dart';

export '$name.g.dart';

@OpalDB()
abstract interface class ${name.toUpperCase()} {
  static const initialize = \$${name.toUpperCase()}.initialize;
  FileOdb<Shop> get shop;
}
''';

String squeezed(String source) =>
    source.replaceAll(RegExp(r'\s+'), '').replaceAllMapped(RegExp(r',([})\]])'), (match) => match[1]!);

Matcher holds(String source) => predicate<String>(
  (part) => squeezed(part).contains(squeezed(source)),
  'holds $source',
);

Future<List<String>> errorsOf(String declarations) async => (await build(declarations)).errors;

Future<void> expectRefusal({required String declarations, required String sentence}) async {
  final errors = await errorsOf(declarations);
  expect(errors, isNotEmpty, reason: 'nothing refused $declarations');
  expect(errors.join('\n'), contains(sentence));
}

void main() {
  useTestEngine();
  test(
    'writes a model and a tree it accepts without an error',
    () async => expect(
      await errorsOf(r'''
class Plain {
  Plain();
  final name = StringOdb().attribute();
  final inner = ListOdb<Inner>();
  int ignored = 0;
}

class Inner {
  final text = StringOdb();
}

@OpalDB()
abstract interface class Tree {
  static const initialize = $Tree.initialize;
  FileOdb<Plain> get plain;
  FilesOdb<Plain> get plains;
}
'''),
      isEmpty,
    ),
  );

  test('writes the same library from the same sources, twice', () async {
    final sources = {
      'probe|lib/shop.dart': shopLibrary,
      'probe|lib/a.dart': shopTree('a'),
      'probe|lib/b.dart': shopTree('b'),
    };

    final first = await generate(sources);
    final second = await generate(sources);

    expect(first.errors, isEmpty);
    for (final output in ['probe|lib/a.g.dart', 'probe|lib/b.g.dart']) {
      expect(first.of(output), isNotEmpty);
      expect(second.of(output), first.of(output));
    }
  }, timeout: const Timeout.factor(2));

  group('a model', () {
    test(
      'refuses a nullable field class',
      () => expectRefusal(
        declarations: r'''
class Holder {
  Holder();
  final StringOdb? name = null;
}

@OpalDB()
abstract interface class Probe {
  static const initialize = $Probe.initialize;
  FileOdb<Holder?> get probe;
}
''',
        sentence: '`Holder.name` is a `StringOdb?`, which a read can not fill',
      ),
    );

    test(
      'refuses a value of a type it cannot write',
      () => expectRefusal(
        declarations: r'''
class Holder {
  Holder();
  final when = ValueOdb<Object>();
}

@OpalDB()
abstract interface class Probe {
  static const initialize = $Probe.initialize;
  FileOdb<Holder?> get probe;
}
''',
        sentence: '`Holder.when` holds `Object`, which opaldb writes neither as text nor as a model',
      ),
    );

    test(
      'refuses a model as an attribute',
      () => expectRefusal(
        declarations: r'''
class Point { final x = IntOdb(); }

class Holder {
  Holder();
  final point = ObjectOdb<Point>().attribute();
}

@OpalDB()
abstract interface class Probe {
  static const initialize = $Probe.initialize;
  FileOdb<Holder?> get probe;
}
''',
        sentence: '`Holder.point` is an attribute, written as text',
      ),
    );

    test(
      'refuses a file as an attribute',
      () => expectRefusal(
        declarations: r'''
class Holder {
  Holder();
  final cover = AssetOdb.optional().attribute();
}

@OpalDB()
abstract interface class Probe {
  static const initialize = $Probe.initialize;
  FileOdb<Holder?> get probe;
}
''',
        sentence: '`Holder.cover` holds a file, which is no attribute',
      ),
    );

    test(
      'refuses a sealed file',
      () => expectRefusal(
        declarations: r'''
class Holder {
  Holder();
  final cover = AssetOdb.optional().sealed();
}

@OpalDB()
abstract interface class Probe {
  static const initialize = $Probe.initialize;
  FileOdb<Holder?> get probe;
}
''',
        sentence: '`Holder.cover` holds a file, which is not sealed',
      ),
    );

    test(
      'refuses nullable list entries',
      () => expectRefusal(
        declarations: r'''
class Holder {
  Holder();
  final tags = ListOdb<String?>();
}

@OpalDB()
abstract interface class Probe {
  static const initialize = $Probe.initialize;
  FileOdb<Holder?> get probe;
}
''',
        sentence: '`Holder.tags` holds `String?` entries',
      ),
    );

    test(
      'refuses nullable map values',
      () => expectRefusal(
        declarations: r'''
class Holder {
  Holder();
  final scores = MapOdb<String, int?>();
}

@OpalDB()
abstract interface class Probe {
  static const initialize = $Probe.initialize;
  FileOdb<Holder?> get probe;
}
''',
        sentence: '`Holder.scores` holds `int?` entries',
      ),
    );

    test('refuses a map key that is not written as text', () async {
      await expectRefusal(
        declarations: r'''
class Point {
  final x = IntOdb();
}

class Holder {
  Holder();
  final points = MapOdb<Point, int>();
}

@OpalDB()
abstract interface class Probe {
  static const initialize = $Probe.initialize;
  FileOdb<Holder?> get probe;
}
''',
        sentence: '`Holder.points` is keyed by `Point`: a key is a value written as text',
      );
      await expectRefusal(
        declarations: r'''
class Holder {
  Holder();
  final scores = MapOdb<String?, int>();
}

@OpalDB()
abstract interface class Probe {
  static const initialize = $Probe.initialize;
  FileOdb<Holder?> get probe;
}
''',
        sentence: '`Holder.scores` is keyed by `String?`',
      );
    });

    test(
      'refuses two fields under one name',
      () => expectRefusal(
        declarations: r'''
class Base {
  final name = StringOdb();
}

class Holder extends Base {
  Holder();
  final name = StringOdb();
}

@OpalDB()
abstract interface class Probe {
  static const initialize = $Probe.initialize;
  FileOdb<Holder?> get probe;
}
''',
        sentence: '`Holder.name` and `Holder.name` both write or once wrote the element name',
      ),
    );

    test('refuses a class it could not build', () async {
      await expectRefusal(
        declarations: r'''
class Holder {
  Holder(this.size);
  final int size;
}

@OpalDB()
abstract interface class Probe {
  static const initialize = $Probe.initialize;
  FileOdb<Holder?> get probe;
}
''',
        sentence: '`Holder` is built by its unnamed constructor without arguments',
      );
      await expectRefusal(
        declarations: r'''
class Inner { Inner(this.x); final int x; }

class Holder {
  Holder();
  final inner = ObjectOdb<Inner>();
}

@OpalDB()
abstract interface class Probe {
  static const initialize = $Probe.initialize;
  FileOdb<Holder?> get probe;
}
''',
        sentence: 'declare `Inner()`, or give it `fromXml` and `toXml()` of its own',
      );
    });

    test(
      'refuses a field class nested in a plain class',
      () => expectRefusal(
        declarations: r'''
class Inner {
  final cover = AssetOdb.optional().attribute();
}

class Holder {
  Holder();
  final inner = ObjectOdb<Inner>();
}

@OpalDB()
abstract interface class Probe {
  static const initialize = $Probe.initialize;
  FileOdb<Holder?> get probe;
}
''',
        sentence: '`Inner.cover` holds a file, which is no attribute',
      ),
    );

    test(
      'refuses type parameters',
      () => expectRefusal(
        declarations: r'''
class Holder<T> {
  Holder();
}

@OpalDB()
abstract interface class Probe {
  static const initialize = $Probe.initialize;
  FileOdb<Holder?> get probe;
}
''',
        sentence: '`Probe.probe` gives a FileOdb of `Holder<dynamic>?`, which is no model',
      ),
    );
  });

  group('the names of a model', () {
    test(
      'refuses a field renamed from the name of another field',
      () => expectRefusal(
        declarations: r'''
class Holder {
  final title = StringOdb();
  final name = StringOdb().renamedFrom('title');
}

@OpalDB()
abstract interface class Probe {
  static const initialize = $Probe.initialize;
  FileOdb<Holder?> get probe;
}
''',
        sentence: '`Holder.title` and `Holder.name` both write or once wrote the element title',
      ),
    );

    test(
      'refuses one earlier name for two fields',
      () => expectRefusal(
        declarations: r'''
class Holder {
  final title = StringOdb().renamedFrom('label');
  final name = StringOdb().renamedFrom('label');
}

@OpalDB()
abstract interface class Probe {
  static const initialize = $Probe.initialize;
  FileOdb<Holder?> get probe;
}
''',
        sentence: 'both write or once wrote the element label',
      ),
    );

    test(
      'refuses a field renamed from its own name',
      () => expectRefusal(
        declarations: r'''
class Holder {
  final title = StringOdb().renamedFrom('title');
}

@OpalDB()
abstract interface class Probe {
  static const initialize = $Probe.initialize;
  FileOdb<Holder?> get probe;
}
''',
        sentence: '`Holder.title` is renamed from "title", the name it has now',
      ),
    );

    test(
      'refuses a rename that goes back to an earlier name',
      () => expectRefusal(
        declarations: r'''
class Holder {
  final title = StringOdb().renamedFrom('name').renamedFrom('title');
}

@OpalDB()
abstract interface class Probe {
  static const initialize = $Probe.initialize;
  FileOdb<Holder?> get probe;
}
''',
        sentence: 'the name it has now, which would go round in a circle',
      ),
    );

    test(
      'refuses an earlier name given twice',
      () => expectRefusal(
        declarations: r'''
class Holder {
  final title = StringOdb().renamedFrom('name').renamedFrom('name');
}

@OpalDB()
abstract interface class Probe {
  static const initialize = $Probe.initialize;
  FileOdb<Holder?> get probe;
}
''',
        sentence: 'is renamed from "name" twice',
      ),
    );

    test(
      'refuses a name that is no XML name',
      () => expectRefusal(
        declarations: r'''
class Holder {
  final title = StringOdb().named('my title');
}

@OpalDB()
abstract interface class Probe {
  static const initialize = $Probe.initialize;
  FileOdb<Holder?> get probe;
}
''',
        sentence: '`Holder.title` is named "my title", which is no XML name',
      ),
    );

    test(
      'refuses a name the generator can not read',
      () => expectRefusal(
        declarations: r'''
const prefix = 'a';

class Holder {
  final title = StringOdb().named(prefix);
}

@OpalDB()
abstract interface class Probe {
  static const initialize = $Probe.initialize;
  FileOdb<Holder?> get probe;
}
''',
        sentence: 'whose name the generator can not read',
      ),
    );

    test(
      'refuses two names for one field',
      () => expectRefusal(
        declarations: r'''
class Holder {
  final title = StringOdb().named('a').named('b');
}

@OpalDB()
abstract interface class Probe {
  static const initialize = $Probe.initialize;
  FileOdb<Holder?> get probe;
}
''',
        sentence: 'calls `.named(...)` 2 times',
      ),
    );

    test(
      'refuses two constants of OdbNames',
      () => expectRefusal(
        declarations: r'''
class Holder {
  static const names = OdbNames(named: 'a');
  static const more = OdbNames(named: 'b');
  final title = StringOdb();
}

@OpalDB()
abstract interface class Probe {
  static const initialize = $Probe.initialize;
  FileOdb<Holder?> get probe;
}
''',
        sentence: '`Holder` declares 2 constants of `OdbNames`',
      ),
    );

    test(
      'refuses a class renamed from its own name',
      () => expectRefusal(
        declarations: r'''
class Holder {
  static const names = OdbNames(renamedFrom: ['holder']);
  final title = StringOdb();
}

@OpalDB()
abstract interface class Probe {
  static const initialize = $Probe.initialize;
  FileOdb<Holder?> get probe;
}
''',
        sentence: '`Holder.names` is renamed from "holder", the name it has now',
      ),
    );

    test(
      'refuses two values of an enum under one text',
      () => expectRefusal(
        declarations: r'''
enum Shade {
  light,
  dark;

  static const names = OdbEnumNames<Shade>(named: {Shade.dark: 'light'});
}

class Holder {
  final shade = EnumOdb<Shade>();
}

@OpalDB()
abstract interface class Probe {
  static const initialize = $Probe.initialize;
  FileOdb<Holder?> get probe;
}
''',
        sentence: 'writes `Shade.light` and `Shade.dark` both as "light"',
      ),
    );

    test(
      'refuses an earlier text that a value has now',
      () => expectRefusal(
        declarations: r'''
enum Shade {
  light,
  dark;

  static const names = OdbEnumNames<Shade>(renamedFrom: {'dark': Shade.light});
}

class Holder {
  final shade = EnumOdb<Shade>();
}

@OpalDB()
abstract interface class Probe {
  static const initialize = $Probe.initialize;
  FileOdb<Holder?> get probe;
}
''',
        sentence: 'renames `Shade.light` from "dark", which `Shade.dark` is written as now',
      ),
    );

    test(
      'refuses enum names the generated library can not name',
      () => expectRefusal(
        declarations: r'''
enum Shade {
  light;

  static const _names = OdbEnumNames<Shade>(named: {Shade.light: 'pale'});
}

class Holder {
  final shade = EnumOdb<Shade>();
}

@OpalDB()
abstract interface class Probe {
  static const initialize = $Probe.initialize;
  FileOdb<Holder?> get probe;
}
''',
        sentence: '`Shade._names` is private',
      ),
    );

    test('writes the names it reads into the description', () async {
      final result = await build(r'''
enum Shade {
  gray,
  dark;

  static const names = OdbEnumNames<Shade>(
    named: {Shade.dark: 'black'},
    renamedFrom: {'grey': Shade.gray},
  );
}

class Volume {
  static const names = OdbNames(named: 'book', renamedFrom: ['tome']);
  final writer = StringOdb().renamedFrom('author');
}

class Holder {
  final kind = StringOdb().named('class');
  final status = ListOdb<String>().entriesNamed('status');
  final books = ListOdb<Volume>();
  final shade = EnumOdb<Shade>();
}

@OpalDB()
abstract interface class Probe {
  static const initialize = $Probe.initialize;
  FileOdb<Holder?> get probe;
}
''');

      expect(result.errors, isEmpty);
      final part = result.part.replaceAll(RegExp(r'\s+'), ' ');
      expect(part, contains("xmlName: 'class'"));
      expect(part, contains("holderOf: (model) => model.status, entryName: 'status',"));
      expect(part, contains("holderOf: (model) => model.books, entryName: 'book',"));
      expect(part, contains("rootName: 'book', storedName: 'tome'"));
      expect(part, contains("earlierNames: ['author']"));
      expect(part, contains('names: Shade.names'));
    });
  });

  group('a field built elsewhere than where it is declared', () {
    test(
      'is refused when a function builds it',
      () => expectRefusal(
        declarations: r'''
StringOdb makeName() => StringOdb().attribute();

class Holder {
  Holder();
  final name = makeName();
}

@OpalDB()
abstract interface class Probe {
  static const initialize = $Probe.initialize;
  FileOdb<Holder?> get probe;
}
''',
        sentence: '`Holder.name` is built by `makeName()`, where the generator can not read its marks',
      ),
    );

    test(
      'is refused when a constructor builds it',
      () => expectRefusal(
        declarations: r'''
class Holder {
  Holder() : name = StringOdb();
  final StringOdb name;
}

@OpalDB()
abstract interface class Probe {
  static const initialize = $Probe.initialize;
  FileOdb<Holder?> get probe;
}
''',
        sentence: '`Holder.name` has no initializer, where the generator can not read its marks',
      ),
    );

    test('is read when its class builds it, prefixed or not', () async {
      final BuildResult(:errors, :part) = await build(r'''
class Holder {
  Holder();
  final name = (StringOdb.optional()).attribute();
  final pin = StringOdb().attribute().sealed();
  final shade = EnumOdb.optional<Shade>();
}

enum Shade { light }

@OpalDB()
abstract interface class Probe {
  static const initialize = $Probe.initialize;
  FileOdb<Holder?> get probe;
}
''');
      expect(errors, isEmpty);
      expect(part, holds("'pin', holderOf: (model) => model.pin"));
      expect(part, holds('isAttribute: true, isSealed: true'));
    });
  });

  group('a class two trees reach', () {
    test(
      'is written once, by the first tree, and exported by the other',
      () async {
        final outputs = await generate({
          'probe|lib/shop.dart': shopLibrary,
          'probe|lib/a.dart': shopTree('a'),
          'probe|lib/b.dart': shopTree('b'),
        });
        expect(outputs.errors, isEmpty);
        final first = outputs.of('probe|lib/a.g.dart');
        final second = outputs.of('probe|lib/b.g.dart');
        expect(first, contains(r'final OdbModelType<Shop> _$ShopType'));
        expect(first, contains(r'final OdbModelType<Book> _$BookType'));
        expect(second, isNot(contains('OdbModelType<Shop>')));
        expect(second, isNot(contains('OdbModelType<Book>')));
        expect(second, isNot(contains("import 'package:probe/a.g.dart';")));
        expect(
          second,
          holds(
            r"export 'package:probe/a.g.dart' show $BookFields, $BookOdb, $BookOfField, $BookOfList, "
            r'$BookOfMap, $BookOfMapEntry, $BookOfOptional, $BookQueries, $ShopFields, '
            r'$ShopOdb, $ShopOfField, $ShopOfList, $ShopOfMap, $ShopOfMapEntry, '
            r'$ShopOfOptional, $ShopQueries, BookOf, ShopOf, readBook, readShop;',
          ),
        );
        expect(second, holds(r'OdbFileCodec<Shop>($ShopOdb.odbType)'));
      },
    );

    test('is written by a tree of lib/ before a tree elsewhere', () async {
      final outputs = await generate({
        'probe|lib/shop.dart': shopLibrary,
        'probe|example/a.dart': shopTree('a').replaceAll(
          "import 'shop.dart';",
          "import 'package:probe/shop.dart';",
        ),
        'probe|lib/z.dart': shopTree('z'),
      });
      expect(outputs.errors, isEmpty);
      expect(outputs.of('probe|lib/z.g.dart'), contains('OdbModelType<Shop>'));
      final example = outputs.of('probe|example/a.g.dart');
      expect(example, isNot(contains('OdbModelType<Shop>')));
      expect(example, isNot(contains("import 'package:probe/z.g.dart';")));
      expect(example, contains("export 'package:probe/z.g.dart'"));
    });

    test('is imported by a tree whose library does not export its generated library', () async {
      final outputs = await generate({
        'probe|lib/shop.dart': shopLibrary,
        'probe|lib/a.dart': shopTree('a'),
        'probe|lib/b.dart': shopTree('b').replaceAll("export 'b.g.dart';", ''),
      });
      expect(outputs.errors, isEmpty);
      final second = outputs.of('probe|lib/b.g.dart');
      expect(second, contains("import 'package:probe/a.g.dart';"));
      expect(second, contains("export 'package:probe/a.g.dart'"));
      expect(second, isNot(contains('// ignore:')));
    });

    test('shares the class of a folder both trees hold', () async {
      final outputs = await generate({
        'probe|lib/shop.dart': shopLibrary,
        'probe|lib/desk.dart': '''
import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';

import 'shop.dart';

abstract interface class Desk {
  FileOdb<Shop> get shop;
  FilesOdb<Book> get notes;
}
''',
        'probe|lib/a.dart': deskTree(name: 'a', member: 'Desk desk(String key);'),
        'probe|lib/b.dart': deskTree(name: 'b', member: 'Desk desk(String key);'),
      });
      expect(outputs.errors, isEmpty);
      final first = outputs.of('probe|lib/a.g.dart');
      final second = outputs.of('probe|lib/b.g.dart');
      expect(first, contains(r'final class $Desk implements Desk'));
      expect(second, isNot(contains('implements Desk')));
      expect(second, holds(r'at: (path) => $Desk(_root, folder: path), root: _root)'));
      expect(
        second,
        holds(
          r"export 'package:probe/a.g.dart' show $BookFields, $BookOdb, $BookOfField, $BookOfList, "
          r'$BookOfMap, $BookOfMapEntry, $BookOfOptional, $BookQueries, $Desk, '
          r'$DeskTree, $ShopFields, $ShopOdb, $ShopOfField, $ShopOfList, $ShopOfMap, '
          r'$ShopOfMapEntry, $ShopOfOptional, $ShopQueries, BookOf, DeskContent, '
          'DeskOf, NotesOf, ShopOf, readBook, readShop;',
        ),
      );
    });

    test('refuses a folder held per key by one tree only', () async {
      final outputs = await generate({
        'probe|lib/shop.dart': shopLibrary,
        'probe|lib/desk.dart': '''
import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';

import 'shop.dart';

abstract interface class Desk {
  FileOdb<Shop> get shop;
}
''',
        'probe|lib/a.dart': deskTree(name: 'a', member: 'Desk desk(String key);'),
        'probe|lib/b.dart': deskTree(name: 'b', member: 'Desk get desk;'),
      });
      expect(
        outputs.errors.join('\n'),
        contains(
          '`Desk` is held not per key here and per key by the tree of '
          '`package:probe/a.g.dart`',
        ),
      );
    });

    test('of another package is taken from the tree it imports', () async {
      final outputs = await generate({
        'shared|lib/shop.dart': shopLibrary,
        'shared|lib/a.dart': shopTree('a'),
        'probe|lib/b.dart': shopTree('b').replaceAll("import 'shop.dart';", '''
import 'package:shared/a.dart';
import 'package:shared/shop.dart';'''),
      });
      expect(outputs.errors, isEmpty);
      final second = outputs.of('probe|lib/b.g.dart');
      expect(second, isNot(contains('OdbModelType<Shop>')));
      expect(second, holds("export 'package:shared/a.g.dart'"));
    });
  });

  group('a sealed field', () {
    test(
      'is accepted on a value, a text and a model',
      () async => expect(
        await errorsOf(r'''
class Secret {
  final text = StringOdb();
}

class Holder {
  Holder();
  final token = StringOdb().attribute().sealed();
  final pin = IntOdb.optional().sealed();
  final secret = ObjectOdb<Secret>().sealed();
}

@OpalDB()
abstract interface class Tree {
  static const initialize = $Tree.initialize;
  FileOdb<Holder> get holder;
}
'''),
        isEmpty,
      ),
    );

    test('describes a map of models that hold sealed fields', () async {
      final BuildResult(:errors, :part) = await build(r'''
class Secret {
  final pin = StringOdb().sealed();
}

class Holder {
  Holder();
  final secrets = MapOdb<String, Secret>();
}

@OpalDB()
abstract interface class Probe {
  static const initialize = $Probe.initialize;
  FileOdb<Holder?> get probe;
}
''');
      expect(errors, isEmpty);
      expect(
        part,
        holds(
          "OdbModelMapField<Holder, String, Secret>(name: 'secrets', "
          'holderOf: (model) => model.secrets, keyCodec: const OdbStringCodec(), '
          r'kind: $SecretOdb.odbType)',
        ),
      );
      expect(part, holds("rootName: 'holder', isHoldingSealed: true"));
      expect(
        part,
        holds(
          "OdbValueField<Secret, String>(name: 'pin', holderOf: (model) => model.pin, "
          'codec: const OdbStringCodec(), isSealed: true)',
        ),
      );
    });

    test(
      'refuses a field sealed whole that holds a sealed field',
      () => expectRefusal(
        declarations: r'''
class Secret {
  final pin = StringOdb().sealed();
}

class Holder {
  Holder();
  final secret = ObjectOdb<Secret>().sealed();
}

@OpalDB()
abstract interface class Probe {
  static const initialize = $Probe.initialize;
  FileOdb<Holder?> get probe;
}
''',
        sentence: '`Holder.secret` is sealed whole, and `Secret` holds a field marked `.sealed()` too',
      ),
    );

    test(
      'lets the tree take its folder and keys by initialize',
      () => expectRefusal(
        declarations: r'''
class Holder {
  Holder();
  final token = StringOdb().sealed();
}

@OpalDB()
abstract interface class Tree {
  static const initialize = $Tree.initialize;
  factory Tree(String path) => throw 0;
  FileOdb<Holder> get holder;
}
''',
        sentence: r'`Tree` is an abstract class built by the static initialize of `$Tree`',
      ),
    );
  });

  group('a tree', () {
    const model = r'''
class Leaf {
  Leaf();
}

class Plain {
  Plain(this.x);
  factory Plain.fromXml(XmlElement element) => Plain(1);
  final int x;
  XmlElement toXml() => XmlElement.tag('plain');
}

abstract interface class Branch {
  FileOdb<Leaf> get leaf;
}

abstract interface class Loop {
  Inner get inner;
}

abstract interface class Inner {
  Loop get outer;
}

@OpalDB()
abstract interface class Probe {
  static const initialize = $Probe.initialize;
  FileOdb<Leaf?> get probe;
}
''';

    String tree(String members) =>
        '''
$model
@OpalDB()
abstract interface class Tree {
  static const initialize = \$Tree.initialize;
$members
}
''';

    Future<void> expectTreeRefusal({required String members, required String sentence}) =>
        expectRefusal(declarations: tree(members), sentence: sentence);

    test('accepts every kind of part, each named after its member', () async {
      final BuildResult(:errors, :part) = await build(
        tree('''
  FileOdb<Leaf> get leaf;
  FileOdb<Leaf?> get other;
  Branch get branch;
  FilesOdb<Leaf> get leaves;
  Branch twig(String key);
  Open get open;
'''),
      );
      expect(errors, isEmpty);
      for (final path in [
        "'leaf.xml'",
        "'other.xml'",
        "folderAt(folder: _place, path: 'branch')",
        "'leaves/{key}.xml'",
        "'twigs'",
        "folderAt(folder: _place, path: 'open')",
      ]) {
        expect(part, contains(path), reason: 'no part at $path');
      }
      expect(part, holds(r"$Branch(_root, folder: folderAt(folder: _place, path: 'branch'))"));
      expect(part, contains(r'final class $Open implements Open'));
      expect(
        part,
        holds(
          'LeafOf? other, List<LeavesOf> leaves = const [], '
          'List<BranchOf> twigs = const []})',
        ),
      );
      expect(
        part,
        holds(
          'if (other case final other?) OdbNewFile(node: this.other, model: other.toModel())',
        ),
      );
    });

    test(
      'writes a class that describes each model by named arguments',
      () async {
        final BuildResult(:errors, :part) = await build(r'''
enum Shade { light, dark }

class Shop {
  Shop();
  final name = StringOdb.optional().attribute();
  final books = ListOdb<Book>();
  final shade = EnumOdb<Shade>();
  final hand = ObjectOdb.optional<Hand>();
}

class Book {
  final title = StringOdb();
  final tags = ListOdb<String>();
}

class Hand {
  Hand(this.text);
  factory Hand.fromXml(XmlElement element) => Hand(element.innerText);
  final String text;
  XmlElement toXml() => XmlElement.tag('hand');
}

@OpalDB()
abstract interface class Probe {
  static const initialize = $Probe.initialize;
  FileOdb<Shop?> get probe;
}
''');
        expect(errors, isEmpty);
        expect(
          part,
          holds(
            'final class ShopOf { '
            'const ShopOf({required this.shade, this.name, '
            'this.books = const [], this.hand}); '
            'final String? name; final List<BookOf> books; '
            'final Shade shade; final Hand? hand; '
            'Shop toModel() => Shop()..name.set(name) '
            '..books.setModels([for (final entry in books) entry.toModel()]) '
            '..shade.set(shade)..hand.setModel(hand); }',
          ),
        );
        expect(
          part,
          holds(
            'final class BookOf { '
            'const BookOf({required this.title, this.tags = const []}); '
            'final String title; final List<String> tags; '
            'Book toModel() => Book()..title.set(title)..tags.setModels(tags); }',
          ),
        );
        expect(part, isNot(contains('HandOf')));
      },
    );

    test(
      'refuses a folder class marked OpalDB',
      () => expectRefusal(
        declarations:
            '''
$model
@OpalDB()
abstract interface class Rooted {
  static const initialize = \$Rooted.initialize;
  FileOdb<Leaf> get leaf;
}

@OpalDB()
abstract interface class Tree {
  static const initialize = \$Tree.initialize;
  Rooted get rooted;
}
''',
        sentence: '`Tree.rooted` holds `Rooted`, a folder of the tree, and only the root',
      ),
    );

    test('takes a part per key as a list of entries with their keys', () async {
      final BuildResult(:errors, :part) = await build(
        tree('''
  FileOdb<Leaf> get leaf;
  FilesOdb<Leaf> get leaves;
  Branch twig(String key);
'''),
      );
      expect(errors, isEmpty);
      expect(
        part,
        holds(
          'final class LeavesOf { const LeavesOf({required this.key, '
          'required this.value}); final String key; final LeafOf value; }',
        ),
      );
      expect(
        part,
        holds(
          'final class BranchOf { const BranchOf({required this.key, '
          'required this.leaf}); final String key; final LeafOf leaf; }',
        ),
      );
      expect(
        part,
        holds(
          'for (final leavesEntry in leaves) '
          'OdbNewFile(node: this.leaves.key(leavesEntry.key), model: leavesEntry.value.toModel())',
        ),
      );
      expect(
        part,
        holds(
          'for (final twigsEntry in twigs) ...[OdbNewFile(node: twig(twigsEntry.key).leaf, '
          'model: twigsEntry.leaf.toModel())]',
        ),
      );
    });

    test(
      'refuses an entry class another class takes',
      () => expectRefusal(
        declarations:
            '''
$model
@OpalDB()
abstract interface class Tree {
  static const initialize = \$Tree.initialize;
  FilesOdb<Leaf> get leaf;
}
''',
        sentence: '`Tree.leaf` describes its entries by `LeafOf`, which another class already takes',
      ),
    );

    test(
      'takes an optional folder by its description, written if given',
      () async {
        final BuildResult(:errors, :part) = await build('''
$model
abstract interface class Drawer {
  FileOdb<Leaf?> get note;
}

@OpalDB()
abstract interface class Tree {
  static const initialize = \$Tree.initialize;
  FileOdb<Leaf> get leaf;
  Drawer get drawer;
}
''');
        expect(errors, isEmpty);
        expect(
          part,
          holds(
            'final class DrawerOf { const DrawerOf({this.note}); final LeafOf? note; }',
          ),
        );
        expect(
          part,
          holds(
            'Future<void> create({required LeafOf leaf, DrawerOf? drawer})',
          ),
        );
        expect(
          part,
          holds(
            'if (drawer case final drawer?) ...[if (drawer.note case final '
            'drawerNote?) OdbNewFile(node: this.drawer.note, model: drawerNote.toModel())]',
          ),
        );
      },
    );

    test('writes the class of a folder once for two roots', () async {
      final BuildResult(:errors, :part) = await build('''
$model
@OpalDB()
abstract interface class Tree {
  static const initialize = \$Tree.initialize;
  Branch get branch;
  Branch twig(String key);
}

@OpalDB()
abstract interface class Other {
  static const initialize = \$Other.initialize;
  Branch get branch;
}
''');
      expect(errors, isEmpty);
      expect(r'final class $Branch '.allMatches(part), hasLength(1));
      expect(r'extension $BranchTree '.allMatches(part), hasLength(1));
    });

    test(
      'refuses a folder class with a constructor',
      () => expectRefusal(
        declarations: r'''
@OpalDB()
abstract interface class Tree {
  static const initialize = $Tree.initialize;
  Folder get folder;
}

abstract interface class Folder {
  factory Folder.at(String path) => throw 0;
}
''',
        sentence: '`Folder` is a folder of the tree, whose class the generator writes: it declares no constructor',
      ),
    );

    test(
      'refuses a folder class of another library it can not implement',
      () => expectTreeRefusal(
        members: 'Closed get closed;',
        sentence: 'declare it `abstract interface class Closed`',
      ),
    );

    test(
      'refuses a class without its static initialize',
      () => expectRefusal(
        declarations: r'''
@OpalDB()
abstract interface class Tree {
  factory Tree() = $Tree;
}
''',
        sentence: r'`Tree` is an abstract class built by the static initialize of `$Tree`',
      ),
    );

    test('refuses a member that is no abstract getter or method', () async {
      await expectTreeRefusal(
        members: 'final int size = 0;',
        sentence: '`Tree.size`: a tree declares abstract getters and methods only',
      );
      await expectTreeRefusal(
        members: 'FileOdb<Leaf> get leaf => throw 0;',
        sentence: '`Tree.leaf` is written by the generator: leave it abstract',
      );
      await expectTreeRefusal(
        members: 'Branch twig(int key);',
        sentence: '`Tree.twig` is no folder per key',
      );
      await expectTreeRefusal(
        members: 'void open() {}',
        sentence: '`Tree.open` is no folder per key',
      );
    });

    test('takes folders per key declared by a getter, at the path of the method form', () async {
      // Arrange
      final source = tree('FoldersOdb<Branch> get twigs;');

      // Act
      final BuildResult(:errors, :part) = await build(source);

      // Assert
      expect(errors, isEmpty);
      expect(part, contains("path: 'twigs'"));
      expect(part, holds('@override FoldersOdb<Branch> get twigs => _twigs;'));
      expect(part, isNot(contains('Branch twig(String key)')));
      expect(part, contains("'twigs/{twig}/"));
    });

    test('refuses folders per key by a getter whose name does not end with s, or of no folder', () async {
      await expectTreeRefusal(
        members: 'FoldersOdb<Branch> get grove;',
        sentence: '`Tree.grove` names folders per key without a final `s`',
      );
      await expectTreeRefusal(
        members: 'FoldersOdb<Leaf> get leaves;',
        sentence: '`Tree.leaves` gives folders of `Leaf`: a FoldersOdb holds the abstract class of a folder',
      );
    });

    test('refuses a getter of a type no part has', () async {
      await expectTreeRefusal(
        members: 'String get name;',
        sentence: '`Tree.name` gives a `String`: a getter of a tree gives a FileOdb',
      );
      await expectTreeRefusal(
        members: 'FileOdb<String> get leaf;',
        sentence: '`Tree.leaf` gives a FileOdb of `String`, which is no model',
      );
      await expectTreeRefusal(
        members: 'Stream<Leaf> get leaves;',
        sentence: '`Tree.leaves` gives a `Stream<Leaf>`: a getter of a tree gives a',
      );
    });

    test('refuses a required file of a model it can not build', () async {
      await expectTreeRefusal(
        members: 'FileOdb<Plain> get plain;',
        sentence: 'reads a missing file as `Plain()`, which `Plain` can not build',
      );
      expect(await errorsOf(tree('FileOdb<Plain?> get plain;')), isEmpty);
    });

    test('refuses two parts that write in the same place', () async {
      await expectTreeRefusal(
        members: '''
  Branch get twigs;
  Branch twig(String key);
''',
        sentence: '`Tree.twigs` and `Tree.twig` both write under twigs',
      );
      await expectTreeRefusal(
        members: '''
  FilesOdb<Leaf> get twigs;
  Branch twig(String key);
''',
        sentence: '`Tree.twigs` and `Tree.twig` both write under twigs',
      );
    });

    test('refuses a name another member or the extension takes', () async {
      await expectTreeRefusal(
        members: '''
  FileOdb<Leaf> get twigs;
  Branch twig(String key);
''',
        sentence: '`Tree.twig` takes the name `twigs`, which another member already takes',
      );
      await expectTreeRefusal(
        members: 'FileOdb<Leaf> get layout;',
        sentence: '`Tree.layout` takes the name `layout`, which the extension of the tree',
      );
    });

    test('refuses a tree that holds itself', () async {
      await expectRefusal(
        declarations: r'''
@OpalDB()
abstract interface class Tree {
  static const initialize = $Tree.initialize;
  Tree child(String key);
}
''',
        sentence: '`Tree.child` holds `Tree` again inside itself',
      );
      await expectTreeRefusal(
        members: 'Loop get loop;',
        sentence: '`Inner.outer` holds `Loop` again inside itself',
      );
    });
  });

  group('a name the generated library writes', () {
    String probe({required String declarations, String member = 'FileOdb<Holder> get holder;'}) =>
        '''
$declarations

@OpalDB()
abstract interface class Probe {
  static const initialize = \$Probe.initialize;
  $member
}
''';

    test(
      'refuses a field whose name holds a dollar',
      () => expectRefusal(
        declarations: probe(
          declarations: r'''
class Holder {
  final $code = StringOdb();
}
''',
        ),
        sentence: r'`Holder.$code` holds a `$`, which the name of its XML can not hold',
      ),
    );

    test(
      'refuses a model whose name holds a dollar',
      () => expectRefusal(
        declarations: probe(
          declarations: r'''
class Holder {
  final inner = ObjectOdb<Cash$>();
}

class Cash$ {
  final amount = IntOdb();
}
''',
        ),
        sentence: r'`Cash$` holds a `$`, which the name of its element, `cash$`',
      ),
    );

    test('refuses a field named after a generated member', () async {
      for (final name in ['toModel', 'toXml', 'sealedPlaces']) {
        await expectRefusal(
          declarations: probe(
            declarations:
                '''
class Holder {
  final $name = StringOdb();
}
''',
          ),
          sentence:
              '`Holder.$name` takes the name of `$name`, which the generated code '
              'gives the model or its description',
        );
      }
    });

    test('refuses a private model, enum or class written by hand', () async {
      await expectRefusal(
        declarations: probe(
          declarations: 'class _Hidden {}',
          member: 'FileOdb<_Hidden> get hidden;',
        ),
        sentence: '`_Hidden` is private, which the generated library',
      );
      await expectRefusal(
        declarations: probe(
          declarations: '''
enum _Mood { calm }

class Holder {
  final mood = EnumOdb<_Mood>();
}
''',
        ),
        sentence: '`Holder.mood` holds `_Mood`, which is private',
      );
      await expectRefusal(
        declarations: probe(
          declarations: '''
class _Code {
  _Code();
  factory _Code.fromXml(XmlElement element) => _Code();
  XmlElement toXml() => XmlElement.tag('code');
}

class Holder {
  final codes = MapOdb<String, _Code>();
}
''',
        ),
        sentence: '`Holder.codes` holds `_Code`, which is private',
      );
    });

    test('refuses a private member of a tree or one with a dollar', () async {
      await expectRefusal(
        declarations: probe(declarations: 'class Holder {}', member: 'FileOdb<Holder> get _holder;'),
        sentence: '`Probe._holder` is private, which the generated class',
      );
      await expectRefusal(
        declarations: probe(declarations: 'class Holder {}', member: r'FileOdb<Holder> get $holder;'),
        sentence: r'`Probe.$holder` holds a `$`, which its path can not hold',
      );
    });

    test(
      'refuses a private folder class',
      () => expectRefusal(
        declarations: probe(
          declarations: '''
class Holder {}

abstract interface class _Drawer {
  FileOdb<Holder> get holder;
}
''',
          member: '_Drawer get drawer;',
        ),
        sentence: '`_Drawer` is private',
      ),
    );

    test(
      'refuses a member named after the extension or the class of a tree',
      () async {
        for (final name in [
          'flush',
          'exportXml',
          'treeFiles',
          'treeSealedFiles',
        ]) {
          await expectRefusal(
            declarations: probe(declarations: 'class Holder {}', member: 'FileOdb<Holder> get $name;'),
            sentence:
                '`Probe.$name` takes the name `$name`, which the extension of the '
                'tree already takes',
          );
        }
      },
    );

    test('refuses two parts whose paths differ by their case only', () async {
      await expectRefusal(
        declarations: probe(
          declarations: '''
class Holder {}

abstract interface class Drawer {
  FileOdb<Holder> get holder;
}
''',
          member: '''
  FileOdb<Holder> get notes;
  FileOdb<Holder> get Notes;
''',
        ),
        sentence: '`Probe.notes` and `Probe.Notes` both write under notes.xml',
      );
      await expectRefusal(
        declarations: probe(
          declarations: '''
class Holder {}

abstract interface class Drawer {
  FileOdb<Holder> get holder;
}
''',
          member: '''
  FilesOdb<Holder> get Drawers;
  Drawer drawer(String key);
''',
        ),
        sentence: '`Probe.Drawers` and `Probe.drawer` both write under Drawers',
      );
    });

    test('refuses two classes of one name from two libraries', () async {
      final outputs = await generate({
        'probe|lib/first.dart': '''
import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';

class Item {
  final name = StringOdb();
}
''',
        'probe|lib/second.dart': '''
import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';

enum Item { one }
''',
        'probe|lib/model.dart': r'''
import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';

import 'first.dart' as first;
import 'model.g.dart';
import 'second.dart' as second;

export 'model.g.dart';

class Holder {
  final item = ObjectOdb<first.Item>();
  final kinds = ListOdb<second.Item>();
}

@OpalDB()
abstract interface class Probe {
  static const initialize = $Probe.initialize;
  FileOdb<Holder> get holder;
}
''',
      });
      expect(
        outputs.errors.join('\n'),
        contains(
          '`Item` of `package:probe/second.dart` and `Item` of '
          '`package:probe/first.dart` share a name',
        ),
      );
    });

    test('refuses a class named as a generated class', () async {
      await expectRefusal(
        declarations: probe(
          declarations: '''
class Holder {
  final note = ObjectOdb<HolderOf>();
}

class HolderOf {
  final text = StringOdb();
}
''',
        ),
        sentence:
            '`HolderOf` is the name the generated library gives a class of '
            '`Holder`, which `HolderOf` of `package:probe/model.dart` already '
            'takes',
      );
      await expectRefusal(
        declarations: probe(
          declarations: 'class ProbeContent {}',
          member: 'FileOdb<ProbeContent> get content;',
        ),
        sentence:
            '`ProbeContent` is the name the generated library gives a class of '
            '`Probe`',
      );
    });

    test(
      'writes the fields a mixin declares, before those of the class',
      () async {
        final result = await build(
          probe(
            declarations: '''
mixin Stamped {
  final revision = IntOdb().attribute();
}

class Base {
  final id = StringOdb().attribute();
}

class Holder extends Base with Stamped {
  final name = StringOdb();
}
''',
          ),
        );
        expect(result.errors, isEmpty);
        expect(
          squeezed(result.part).indexOf("'id'"),
          lessThan(squeezed(result.part).indexOf("'revision'")),
        );
        expect(
          squeezed(result.part).indexOf("'revision'"),
          lessThan(squeezed(result.part).indexOf("'name'")),
        );
        expect(
          result.part,
          holds(
            'const HolderOf({required this.id, required this.revision, required this.name});',
          ),
        );
      },
    );

    test('names the entries of a list named s after the list', () async {
      final result = await build(
        probe(
          declarations: '''
class Holder {
  final s = ListOdb<String>();
}
''',
        ),
      );
      expect(result.errors, isEmpty);
      expect(
        result.part,
        holds(
          "OdbValueListField<Holder, String>(name: 's', holderOf: (model) => model.s, "
          "entryName: 's', codec: const OdbStringCodec())",
        ),
      );
    });
  }, timeout: const Timeout.factor(4));
}
