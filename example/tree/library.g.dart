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

// GENERATED CODE - DO NOT MODIFY BY HAND
import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';

import '../models/book.dart';
import '../models/bookstore.dart';
import '../models/card.dart';
import '../models/loan.dart';
import '../models/settings.dart';
import '../models/shelf.dart';
import 'library.dart';
import 'member.dart';
import 'shelves.dart';

final OdbModelType<Bookstore> _$BookstoreType = OdbModelType(
  'Bookstore',
  create: Bookstore.new,
  fields: () => [
    OdbValueField<Bookstore, String>(
      'name',
      holderOf: (Bookstore model) => model.name,
      codec: const OdbStringCodec(),
      isAttribute: true,
      isRequired: false,
    ),
    OdbModelListField<Bookstore, Book>(
      'books',
      holderOf: (Bookstore model) => model.books,
      entryName: 'book',
      kind: $BookOdb.odbType,
    ),
  ],
  rootName: 'bookstore',
);
Bookstore readBookstore(XmlElement element) => readXmlModel(_$BookstoreType, element: element);

extension $BookstoreOdb on Bookstore {
  static OdbModelType<Bookstore> get odbType => _$BookstoreType;
  XmlElement toXml() => writeXmlModel(_$BookstoreType, model: this);
}

final class BookstoreOf {
  const BookstoreOf({this.name, this.books = const []});
  final String? name;
  final List<BookOf> books;
  Bookstore toModel() => Bookstore()
    ..name.set(name)
    ..books.setModels([for (final entry in books) entry.toModel()]);
}

extension $BookstoreOfField on ObjectOdb<Bookstore> {
  void set(BookstoreOf entry) => setModel(entry.toModel());
}

extension $BookstoreOfOptional on OptionalObjectOdb<Bookstore> {
  void set(BookstoreOf? entry) => setModel(entry?.toModel());
}

extension $BookstoreOfList on ListOdb<Bookstore> {
  void add(BookstoreOf entry) => addModel(entry.toModel());
  void addAll(Iterable<BookstoreOf> entries) => addAllModels([for (final entry in entries) entry.toModel()]);
  void insert(int index, {required BookstoreOf entry}) => insertModel(index, model: entry.toModel());
  void set(Iterable<BookstoreOf> entries) => setModels([for (final entry in entries) entry.toModel()]);
}

extension $BookstoreOfMap<K> on MapOdb<K, Bookstore> {
  void set(Map<K, BookstoreOf> entries) => setModels({
    for (final entry in entries.entries) entry.key: entry.value.toModel(),
  });
}

extension $BookstoreOfMapEntry<K> on MapOdbEntry<K, Bookstore> {
  void set(BookstoreOf entry) => setModel(entry.toModel());
}

final class $BookstoreFields<R extends Object> {
  const $BookstoreFields(this._path);
  final OdbPath<R, Bookstore> _path;
  OdbStringColumn<R> get name => OdbStringColumn<R>(
    _path.field('name', holderOf: (Bookstore model) => model.name),
  );
}

extension $BookstoreQueries on FilesOdb<Bookstore> {
  OdbQuery<Bookstore, $BookstoreFields<Bookstore>> get query => queryWith($BookstoreFields(OdbPath.of<Bookstore>()));
  OdbQuery<Bookstore, $BookstoreFields<Bookstore>> where(
    OdbCondition<Bookstore> Function($BookstoreFields<Bookstore> fields) condition,
  ) => query.where(condition);
  OdbQuery<Bookstore, $BookstoreFields<Bookstore>> orderBy(
    OdbOrder<Bookstore> Function($BookstoreFields<Bookstore> fields) order,
  ) => query.orderBy(order);
}

final OdbModelType<Book> _$BookType = OdbModelType(
  'Book',
  create: Book.new,
  fields: () => [
    OdbObjectField<Book, Title>(
      'title',
      holderOf: (Book model) => model.title,
      kind: $TitleOdb.odbType,
    ),
    OdbValueField<Book, String>(
      'author',
      holderOf: (Book model) => model.author,
      codec: const OdbStringCodec(),
    ),
  ],
  rootName: 'book',
);
Book readBook(XmlElement element) => readXmlModel(_$BookType, element: element);

extension $BookOdb on Book {
  static OdbModelType<Book> get odbType => _$BookType;
  XmlElement toXml() => writeXmlModel(_$BookType, model: this);
}

final class BookOf {
  const BookOf({required this.title, required this.author});
  final TitleOf title;
  final String author;
  Book toModel() => Book()
    ..title.setModel(title.toModel())
    ..author.set(author);
}

extension $BookOfField on ObjectOdb<Book> {
  void set(BookOf entry) => setModel(entry.toModel());
}

extension $BookOfOptional on OptionalObjectOdb<Book> {
  void set(BookOf? entry) => setModel(entry?.toModel());
}

extension $BookOfList on ListOdb<Book> {
  void add(BookOf entry) => addModel(entry.toModel());
  void addAll(Iterable<BookOf> entries) => addAllModels([for (final entry in entries) entry.toModel()]);
  void insert(int index, {required BookOf entry}) => insertModel(index, model: entry.toModel());
  void set(Iterable<BookOf> entries) => setModels([for (final entry in entries) entry.toModel()]);
}

extension $BookOfMap<K> on MapOdb<K, Book> {
  void set(Map<K, BookOf> entries) => setModels({
    for (final entry in entries.entries) entry.key: entry.value.toModel(),
  });
}

extension $BookOfMapEntry<K> on MapOdbEntry<K, Book> {
  void set(BookOf entry) => setModel(entry.toModel());
}

final class $BookFields<R extends Object> {
  const $BookFields(this._path);
  final OdbPath<R, Book> _path;
  $TitleFields<R> get title => $TitleFields(_path.field('title', holderOf: (Book model) => model.title));
  OdbStringColumn<R> get author => OdbStringColumn<R>(
    _path.field('author', holderOf: (Book model) => model.author),
  );
}

extension $BookQueries on FilesOdb<Book> {
  OdbQuery<Book, $BookFields<Book>> get query => queryWith($BookFields(OdbPath.of<Book>()));
  OdbQuery<Book, $BookFields<Book>> where(
    OdbCondition<Book> Function($BookFields<Book> fields) condition,
  ) => query.where(condition);
  OdbQuery<Book, $BookFields<Book>> orderBy(
    OdbOrder<Book> Function($BookFields<Book> fields) order,
  ) => query.orderBy(order);
}

final OdbModelType<Title> _$TitleType = OdbModelType(
  'Title',
  create: Title.new,
  fields: () => [
    OdbValueField<Title, String>(
      'style',
      holderOf: (Title model) => model.style,
      codec: const OdbStringCodec(),
      isAttribute: true,
      isRequired: false,
    ),
    OdbValueField<Title, String>(
      'coco',
      holderOf: (Title model) => model.coco,
      codec: const OdbStringCodec(),
      isAttribute: true,
      isRequired: false,
    ),
    OdbValueField<Title, String>(
      'text',
      holderOf: (Title model) => model.text,
      codec: const OdbStringCodec(),
    ),
  ],
  rootName: 'title',
);
Title readTitle(XmlElement element) => readXmlModel(_$TitleType, element: element);

extension $TitleOdb on Title {
  static OdbModelType<Title> get odbType => _$TitleType;
  XmlElement toXml() => writeXmlModel(_$TitleType, model: this);
}

final class TitleOf {
  const TitleOf({required this.text, this.style, this.coco});
  final String? style;
  final String? coco;
  final String text;
  Title toModel() => Title()
    ..style.set(style)
    ..coco.set(coco)
    ..text.set(text);
}

extension $TitleOfField on ObjectOdb<Title> {
  void set(TitleOf entry) => setModel(entry.toModel());
}

extension $TitleOfOptional on OptionalObjectOdb<Title> {
  void set(TitleOf? entry) => setModel(entry?.toModel());
}

extension $TitleOfList on ListOdb<Title> {
  void add(TitleOf entry) => addModel(entry.toModel());
  void addAll(Iterable<TitleOf> entries) => addAllModels([for (final entry in entries) entry.toModel()]);
  void insert(int index, {required TitleOf entry}) => insertModel(index, model: entry.toModel());
  void set(Iterable<TitleOf> entries) => setModels([for (final entry in entries) entry.toModel()]);
}

extension $TitleOfMap<K> on MapOdb<K, Title> {
  void set(Map<K, TitleOf> entries) => setModels({
    for (final entry in entries.entries) entry.key: entry.value.toModel(),
  });
}

extension $TitleOfMapEntry<K> on MapOdbEntry<K, Title> {
  void set(TitleOf entry) => setModel(entry.toModel());
}

final class $TitleFields<R extends Object> {
  const $TitleFields(this._path);
  final OdbPath<R, Title> _path;
  OdbStringColumn<R> get style => OdbStringColumn<R>(
    _path.field('style', holderOf: (Title model) => model.style),
  );
  OdbStringColumn<R> get coco => OdbStringColumn<R>(
    _path.field('coco', holderOf: (Title model) => model.coco),
  );
  OdbStringColumn<R> get text => OdbStringColumn<R>(
    _path.field('text', holderOf: (Title model) => model.text),
  );
}

extension $TitleQueries on FilesOdb<Title> {
  OdbQuery<Title, $TitleFields<Title>> get query => queryWith($TitleFields(OdbPath.of<Title>()));
  OdbQuery<Title, $TitleFields<Title>> where(
    OdbCondition<Title> Function($TitleFields<Title> fields) condition,
  ) => query.where(condition);
  OdbQuery<Title, $TitleFields<Title>> orderBy(
    OdbOrder<Title> Function($TitleFields<Title> fields) order,
  ) => query.orderBy(order);
}

final OdbModelType<Settings> _$SettingsType = OdbModelType(
  'Settings',
  create: Settings.new,
  fields: () => [
    OdbValueField<Settings, bool>(
      'lends',
      holderOf: (Settings model) => model.lends,
      codec: const OdbBoolCodec(),
      isAttribute: true,
      isRequired: false,
    ),
  ],
  rootName: 'settings',
);
Settings readSettings(XmlElement element) => readXmlModel(_$SettingsType, element: element);

extension $SettingsOdb on Settings {
  static OdbModelType<Settings> get odbType => _$SettingsType;
  XmlElement toXml() => writeXmlModel(_$SettingsType, model: this);
}

final class SettingsOf {
  const SettingsOf({this.lends});
  final bool? lends;
  Settings toModel() => Settings()..lends.set(lends);
}

extension $SettingsOfField on ObjectOdb<Settings> {
  void set(SettingsOf entry) => setModel(entry.toModel());
}

extension $SettingsOfOptional on OptionalObjectOdb<Settings> {
  void set(SettingsOf? entry) => setModel(entry?.toModel());
}

extension $SettingsOfList on ListOdb<Settings> {
  void add(SettingsOf entry) => addModel(entry.toModel());
  void addAll(Iterable<SettingsOf> entries) => addAllModels([for (final entry in entries) entry.toModel()]);
  void insert(int index, {required SettingsOf entry}) => insertModel(index, model: entry.toModel());
  void set(Iterable<SettingsOf> entries) => setModels([for (final entry in entries) entry.toModel()]);
}

extension $SettingsOfMap<K> on MapOdb<K, Settings> {
  void set(Map<K, SettingsOf> entries) => setModels({
    for (final entry in entries.entries) entry.key: entry.value.toModel(),
  });
}

extension $SettingsOfMapEntry<K> on MapOdbEntry<K, Settings> {
  void set(SettingsOf entry) => setModel(entry.toModel());
}

final class $SettingsFields<R extends Object> {
  const $SettingsFields(this._path);
  final OdbPath<R, Settings> _path;
  OdbBoolColumn<R> get lends => OdbBoolColumn<R>(
    _path.field('lends', holderOf: (Settings model) => model.lends),
  );
}

extension $SettingsQueries on FilesOdb<Settings> {
  OdbQuery<Settings, $SettingsFields<Settings>> get query => queryWith($SettingsFields(OdbPath.of<Settings>()));
  OdbQuery<Settings, $SettingsFields<Settings>> where(
    OdbCondition<Settings> Function($SettingsFields<Settings> fields) condition,
  ) => query.where(condition);
  OdbQuery<Settings, $SettingsFields<Settings>> orderBy(
    OdbOrder<Settings> Function($SettingsFields<Settings> fields) order,
  ) => query.orderBy(order);
}

final OdbModelType<Loan> _$LoanType = OdbModelType(
  'Loan',
  create: Loan.new,
  fields: () => [
    OdbValueField<Loan, DateTime>(
      'until',
      holderOf: (Loan model) => model.until,
      codec: const OdbDateTimeCodec(),
      isAttribute: true,
      isRequired: false,
    ),
    OdbObjectField<Loan, Book>(
      'book',
      holderOf: (Loan model) => model.book,
      kind: $BookOdb.odbType,
      isSealed: true,
    ),
  ],
  rootName: 'loan',
  holdsSealed: true,
);
Loan readLoan(XmlElement element) => readXmlModel(_$LoanType, element: element);

extension $LoanOdb on Loan {
  static OdbModelType<Loan> get odbType => _$LoanType;
  XmlElement toXml() => writeXmlModel(_$LoanType, model: this);
  List<OdbSealedPlace> sealedPlaces([String path = 'loan']) => xmlSealedPlaces(_$LoanType, model: this, path: path);
}

final class LoanOf {
  const LoanOf({required this.book, this.until});
  final DateTime? until;
  final BookOf book;
  Loan toModel() => Loan()
    ..until.set(until)
    ..book.setModel(book.toModel());
}

extension $LoanOfField on ObjectOdb<Loan> {
  void set(LoanOf entry) => setModel(entry.toModel());
}

extension $LoanOfOptional on OptionalObjectOdb<Loan> {
  void set(LoanOf? entry) => setModel(entry?.toModel());
}

extension $LoanOfList on ListOdb<Loan> {
  void add(LoanOf entry) => addModel(entry.toModel());
  void addAll(Iterable<LoanOf> entries) => addAllModels([for (final entry in entries) entry.toModel()]);
  void insert(int index, {required LoanOf entry}) => insertModel(index, model: entry.toModel());
  void set(Iterable<LoanOf> entries) => setModels([for (final entry in entries) entry.toModel()]);
}

extension $LoanOfMap<K> on MapOdb<K, Loan> {
  void set(Map<K, LoanOf> entries) => setModels({
    for (final entry in entries.entries) entry.key: entry.value.toModel(),
  });
}

extension $LoanOfMapEntry<K> on MapOdbEntry<K, Loan> {
  void set(LoanOf entry) => setModel(entry.toModel());
}

final class $LoanFields<R extends Object> {
  const $LoanFields(this._path);
  final OdbPath<R, Loan> _path;
  OdbSortedColumn<R, DateTime> get until => OdbSortedColumn<R, DateTime>(
    _path.field('until', holderOf: (Loan model) => model.until),
    compare: Comparable.compare,
  );
  $BookFields<R> get book => $BookFields(_path.field('book', holderOf: (Loan model) => model.book));
}

extension $LoanQueries on FilesOdb<Loan> {
  OdbQuery<Loan, $LoanFields<Loan>> get query => queryWith($LoanFields(OdbPath.of<Loan>()));
  OdbQuery<Loan, $LoanFields<Loan>> where(
    OdbCondition<Loan> Function($LoanFields<Loan> fields) condition,
  ) => query.where(condition);
  OdbQuery<Loan, $LoanFields<Loan>> orderBy(
    OdbOrder<Loan> Function($LoanFields<Loan> fields) order,
  ) => query.orderBy(order);
}

final OdbModelType<Shelf> _$ShelfType = OdbModelType(
  'Shelf',
  create: Shelf.new,
  fields: () => [
    OdbValueField<Shelf, String>(
      'label',
      holderOf: (Shelf model) => model.label,
      codec: const OdbStringCodec(),
      isAttribute: true,
    ),
  ],
  rootName: 'shelf',
);
Shelf readShelf(XmlElement element) => readXmlModel(_$ShelfType, element: element);

extension $ShelfOdb on Shelf {
  static OdbModelType<Shelf> get odbType => _$ShelfType;
  XmlElement toXml() => writeXmlModel(_$ShelfType, model: this);
}

final class ShelfOf {
  const ShelfOf({required this.label});
  final String label;
  Shelf toModel() => Shelf()..label.set(label);
}

extension $ShelfOfField on ObjectOdb<Shelf> {
  void set(ShelfOf entry) => setModel(entry.toModel());
}

extension $ShelfOfOptional on OptionalObjectOdb<Shelf> {
  void set(ShelfOf? entry) => setModel(entry?.toModel());
}

extension $ShelfOfList on ListOdb<Shelf> {
  void add(ShelfOf entry) => addModel(entry.toModel());
  void addAll(Iterable<ShelfOf> entries) => addAllModels([for (final entry in entries) entry.toModel()]);
  void insert(int index, {required ShelfOf entry}) => insertModel(index, model: entry.toModel());
  void set(Iterable<ShelfOf> entries) => setModels([for (final entry in entries) entry.toModel()]);
}

extension $ShelfOfMap<K> on MapOdb<K, Shelf> {
  void set(Map<K, ShelfOf> entries) => setModels({
    for (final entry in entries.entries) entry.key: entry.value.toModel(),
  });
}

extension $ShelfOfMapEntry<K> on MapOdbEntry<K, Shelf> {
  void set(ShelfOf entry) => setModel(entry.toModel());
}

final class $ShelfFields<R extends Object> {
  const $ShelfFields(this._path);
  final OdbPath<R, Shelf> _path;
  OdbStringColumn<R> get label => OdbStringColumn<R>(
    _path.field('label', holderOf: (Shelf model) => model.label),
  );
}

extension $ShelfQueries on FilesOdb<Shelf> {
  OdbQuery<Shelf, $ShelfFields<Shelf>> get query => queryWith($ShelfFields(OdbPath.of<Shelf>()));
  OdbQuery<Shelf, $ShelfFields<Shelf>> where(
    OdbCondition<Shelf> Function($ShelfFields<Shelf> fields) condition,
  ) => query.where(condition);
  OdbQuery<Shelf, $ShelfFields<Shelf>> orderBy(
    OdbOrder<Shelf> Function($ShelfFields<Shelf> fields) order,
  ) => query.orderBy(order);
}

final OdbModelType<Card> _$CardType = OdbModelType(
  'Card',
  create: Card.new,
  fields: () => [
    OdbValueField<Card, String>(
      'name',
      holderOf: (Card model) => model.name,
      codec: const OdbStringCodec(),
      isAttribute: true,
    ),
  ],
  rootName: 'card',
);
Card readCard(XmlElement element) => readXmlModel(_$CardType, element: element);

extension $CardOdb on Card {
  static OdbModelType<Card> get odbType => _$CardType;
  XmlElement toXml() => writeXmlModel(_$CardType, model: this);
}

final class CardOf {
  const CardOf({required this.name});
  final String name;
  Card toModel() => Card()..name.set(name);
}

extension $CardOfField on ObjectOdb<Card> {
  void set(CardOf entry) => setModel(entry.toModel());
}

extension $CardOfOptional on OptionalObjectOdb<Card> {
  void set(CardOf? entry) => setModel(entry?.toModel());
}

extension $CardOfList on ListOdb<Card> {
  void add(CardOf entry) => addModel(entry.toModel());
  void addAll(Iterable<CardOf> entries) => addAllModels([for (final entry in entries) entry.toModel()]);
  void insert(int index, {required CardOf entry}) => insertModel(index, model: entry.toModel());
  void set(Iterable<CardOf> entries) => setModels([for (final entry in entries) entry.toModel()]);
}

extension $CardOfMap<K> on MapOdb<K, Card> {
  void set(Map<K, CardOf> entries) => setModels({
    for (final entry in entries.entries) entry.key: entry.value.toModel(),
  });
}

extension $CardOfMapEntry<K> on MapOdbEntry<K, Card> {
  void set(CardOf entry) => setModel(entry.toModel());
}

final class $CardFields<R extends Object> {
  const $CardFields(this._path);
  final OdbPath<R, Card> _path;
  OdbStringColumn<R> get name => OdbStringColumn<R>(
    _path.field('name', holderOf: (Card model) => model.name),
  );
}

extension $CardQueries on FilesOdb<Card> {
  OdbQuery<Card, $CardFields<Card>> get query => queryWith($CardFields(OdbPath.of<Card>()));
  OdbQuery<Card, $CardFields<Card>> where(
    OdbCondition<Card> Function($CardFields<Card> fields) condition,
  ) => query.where(condition);
  OdbQuery<Card, $CardFields<Card>> orderBy(
    OdbOrder<Card> Function($CardFields<Card> fields) order,
  ) => query.orderBy(order);
}

final class $Library implements Library {
  $Library();
  final _slot = OdbTreeSlot('Library');
  OdbTreeRoot get _root => _slot.root;
  String get _folder => _root.folder;
  late final OdbExists _exists = _root.isExists;
  @override
  late final FileOdb<Bookstore> bookstore = FileOdb(
    _folder,
    path: 'bookstore.xml',
    read: readBookstore,
    write: (model) => model.toXml(),
    empty: Bookstore.new,
    root: _root,
    codec: OdbFileCodec<Bookstore>($BookstoreOdb.odbType),
  );
  @override
  late final FileOdb<Settings?> settings = FileOdb(
    _folder,
    path: 'settings.xml',
    read: readSettings,
    write: (model) => model!.toXml(),
    empty: () => null,
    root: _root,
    codec: OdbFileCodec<Settings>($SettingsOdb.odbType),
  );
  @override
  late final Shelves shelves = $Shelves(
    _root,
    folder: folderAt(_folder, path: 'shelves'),
  );
  @override
  late final FilesOdb<Loan> loans = FilesOdb(
    _folder,
    pattern: 'loans/{key}.xml',
    read: readLoan,
    write: (model) => model.toXml(),
    root: _root,
    sealed: (model) => model.sealedPlaces(),
    codec: OdbFileCodec<Loan>($LoanOdb.odbType),
  );
  late final FoldersOdb<Member> _members = FoldersOdb(
    _folder,
    path: 'members',
    at: (path) => $Member(_root, folder: path),
    root: _root,
  );
  @override
  Member member(String key) => _members[key];
  Iterable<FileOdb<Object?>> treeSealedFiles() sync* {
    for (final key in loans.keys) {
      yield loans[key];
    }
    for (final key in _members.keys) {
      yield* (_members[key] as $Member).treeSealedFiles();
    }
  }

  Iterable<FileOdb<Object?>> treeFiles() sync* {
    yield bookstore;
    yield settings;
    yield* (shelves as $Shelves).treeFiles();
    for (final key in loans.keys) {
      yield loans[key];
    }
    for (final key in _members.keys) {
      yield* (_members[key] as $Member).treeFiles();
    }
  }

  late final _watch = _root.watchOf<LibraryContent>(
    () => _root.stampOf(_folder),
    build: _read,
  );
  LibraryContent _read() {
    final snapshot = OdbSnapshot();
    final content = LibraryContent.readFrom(this, snapshot: snapshot);
    snapshot.saveWith(
      _root.autosave,
      collect: (write) => content._writeTo(this, write: write),
    );
    content._live(snapshot.edited);
    return content;
  }
}

extension $LibraryTree on Library {
  FoldersOdb<Member> get members => (this as $Library)._members;
  LibraryContent getSync() => (this as $Library)._read();
  Future<LibraryContent> get() async => getSync();
  LibraryContent get value => (this as $Library)._watch.value;
  Stream<LibraryContent> get stream => (this as $Library)._watch.stream;
  OdbExists get isExists => (this as $Library)._exists;
  OdbFlag get isInitialized => (this as $Library)._slot.isInitialized;
  Stream<OdbSaveState> get saveState => (this as $Library)._root.autosave.states;
  Future<void> flush() => (this as $Library)._root.autosave.flush();
  Future<R> transaction<R>(Future<R> Function(Library tx) body) =>
      (this as $Library)._root.transaction(() => body(this));
  Future<void> close() => (this as $Library)._slot.close();
  bool get isClosed => (this as $Library)._slot.isClosed;
  Future<bool> initialize({
    required String path,
    String? privateKey,
    OdbWriter? writer,
    OdbStorage storage = const OdbStorage.folder(),
    List<OdbMigration<LibraryContent>> migrations = const [],
  }) => (this as $Library)._slot.initialize(
    path: path,
    privateKey: privateKey,
    writer: writer,
    storage: storage,
    migrations: migrations,
    readContent: (snapshot) {
      final tree = this as $Library;
      final content = LibraryContent.readFrom(tree, snapshot: snapshot);
      snapshot.collectWith((write) => content._writeTo(tree, write: write));
      return content;
    },
    sealing: (keys) => OdbTreeCrypto(keys, files: (this as $Library).treeSealedFiles),
  );
  OdbLayout get layout => const OdbLayout([
    OdbLayoutFile('crypto.xml', model: 'OdbCrypto', isOptional: true),
    OdbLayoutFile('bookstore.xml', model: 'Bookstore'),
    OdbLayoutFile('settings.xml', model: 'Settings', isOptional: true),
    OdbLayoutFile('shelves/main.xml', model: 'Shelf'),
    OdbLayoutFile('loans/{key}.xml', model: 'Loan', isOptional: true),
    OdbLayoutFile('members/{member}/card.xml', model: 'Card', isOptional: true),
    OdbLayoutFile(
      'members/{member}/borrowed/{key}.xml',
      model: 'Loan',
      isOptional: true,
    ),
  ]);
  Future<void> rotateKey({required String privateKey}) => OdbTreeCrypto(
    (this as $Library)._root.crypto,
    files: (this as $Library).treeSealedFiles,
  ).rotate(privateKey: privateKey);
  Future<int> resetKeys() => OdbTreeCrypto(
    (this as $Library)._root.crypto,
    files: (this as $Library).treeSealedFiles,
  ).reset();
  Future<void> create({
    required BookstoreOf bookstore,
    required ShelvesOf shelves,
    SettingsOf? settings,
    List<LoansOf> loans = const [],
    List<MemberOf> members = const [],
  }) => createFiles(
    (this as $Library)._root,
    folder: (this as $Library)._folder,
    files: [
      OdbNewFile(this.bookstore, model: bookstore.toModel()),
      if (settings case final settings?) OdbNewFile(this.settings, model: settings.toModel()),
      OdbNewFile(this.shelves.main, model: shelves.main.toModel()),
      for (final loansEntry in loans)
        OdbNewFile(
          this.loans[loansEntry.key],
          model: loansEntry.value.toModel(),
        ),
      for (final membersEntry in members) ...[
        OdbNewFile(
          member(membersEntry.key).card,
          model: membersEntry.card.toModel(),
        ),
        for (final membersBorrowedEntry in membersEntry.borrowed)
          OdbNewFile(
            member(membersEntry.key).borrowed[membersBorrowedEntry.key],
            model: membersBorrowedEntry.value.toModel(),
          ),
      ],
    ],
  );
  List<String> check() => [
    for (final path in (this as $Library)._root.unknownFiles(
      layout,
      path: (this as $Library)._folder,
    ))
      '$path is read by no part of the tree.',
  ];
  Future<void> exportXml({required String path}) => exportFiles(
    (this as $Library).treeFiles(),
    from: (this as $Library)._root.folder,
    to: path,
  );
}

final class LibraryContent {
  LibraryContent() {
    registerContent(
      this,
      write: (tree, write) => _writeTo(tree as Library, write: write),
      live: _live,
    );
  }
  factory LibraryContent.readFrom(
    Library tree, {
    required OdbSnapshot snapshot,
  }) {
    final content = LibraryContent()
      ..bookstore.setModel(snapshot.read(tree.bookstore))
      ..settings.setModel(snapshot.read(tree.settings))
      ..shelves = ShelvesContent.readFrom(tree.shelves, snapshot: snapshot);
    for (final key in snapshot.keysOf(tree.loans, keys: tree.loans.keys)) {
      if (snapshot.read(tree.loans[key]) case final model?) {
        content._loans.put(key, model: model);
      }
    }
    for (final key in snapshot.keysOf(tree.members, keys: tree.members.keys)) {
      content._member.put(
        key,
        content: MemberContent.readFrom(tree.member(key), snapshot: snapshot),
      );
    }
    return content;
  }
  final bookstore = OdbFileContent<Bookstore, BookstoreOf>(
    Bookstore(),
    build: (description) => description.toModel(),
  );
  final settings = OdbFileContent<Settings?, SettingsOf?>(
    null,
    build: (description) => description?.toModel(),
  );
  ShelvesContent shelves = ShelvesContent();
  final _loans = OdbEntries<Loan, LoanOf>(
    (description) => description.toModel(),
  );
  OdbEntry<Loan, LoanOf> loans(String key) => _loans(key);
  final _member = OdbFolders(MemberContent.new);
  MemberContent member(String key) => _member(key);
  void remove() => OdbFolders.remove(this);
  void _writeTo(Library tree, {required OdbTreeWrite write}) {
    write
      ..file(tree.bookstore, model: bookstore.value)
      ..file(tree.settings, model: settings.value);
    writeContent(shelves, tree: tree.shelves, write: write);
    for (final key in write.keys(tree.loans, now: _loans.keys)) {
      write.file(tree.loans[key], model: _loans.modelOf(key));
    }
    for (final key in write.keys(tree.members, now: _member.keys)) {
      if (_member.contentOf(key) case final folder?) {
        writeContent(folder, tree: tree.member(key), write: write);
      } else {
        write.removed(tree.members, key: key);
      }
    }
  }

  void _live(void Function() onEdited) {
    bookstore.onEdited = onEdited;
    settings.onEdited = onEdited;
    liveContent(shelves, onEdited: onEdited);
    _loans.onEdited = onEdited;
    _member.live(
      onEdited,
      own: (folder) => liveContent(folder, onEdited: onEdited),
    );
  }
}

final class $Shelves implements Shelves {
  $Shelves(this._root, {required String folder}) : _folder = folder;
  final OdbTreeRoot _root;
  final String _folder;
  late final OdbExists _exists = _root.existsOf(_folder);
  @override
  late final FileOdb<Shelf> main = FileOdb(
    _folder,
    path: 'main.xml',
    read: readShelf,
    write: (model) => model.toXml(),
    empty: Shelf.new,
    root: _root,
    codec: OdbFileCodec<Shelf>($ShelfOdb.odbType),
  );
  Iterable<FileOdb<Object?>> treeFiles() sync* {
    yield main;
  }

  late final _watch = _root.watchOf<ShelvesContent>(
    () => _root.stampOf(_folder),
    build: _read,
  );
  ShelvesContent _read() {
    final snapshot = OdbSnapshot();
    final content = ShelvesContent.readFrom(this, snapshot: snapshot);
    snapshot.saveWith(
      _root.autosave,
      collect: (write) => content._writeTo(this, write: write),
    );
    content._live(snapshot.edited);
    return content;
  }
}

extension $ShelvesTree on Shelves {
  ShelvesContent getSync() => (this as $Shelves)._read();
  Future<ShelvesContent> get() async => getSync();
  ShelvesContent get value => (this as $Shelves)._watch.value;
  Stream<ShelvesContent> get stream => (this as $Shelves)._watch.stream;
  OdbExists get isExists => (this as $Shelves)._exists;
  OdbLayout get layout => const OdbLayout([OdbLayoutFile('main.xml', model: 'Shelf')]);
  Future<void> create({required ShelfOf main}) => createFiles(
    (this as $Shelves)._root,
    folder: (this as $Shelves)._folder,
    files: [OdbNewFile(this.main, model: main.toModel())],
  );
  List<String> check() => [
    for (final path in (this as $Shelves)._root.unknownFiles(
      layout,
      path: (this as $Shelves)._folder,
    ))
      '$path is read by no part of the tree.',
  ];
  Future<void> exportXml({required String path}) => exportFiles(
    (this as $Shelves).treeFiles(),
    from: (this as $Shelves)._root.folder,
    to: path,
  );
}

final class ShelvesContent {
  ShelvesContent() {
    registerContent(
      this,
      write: (tree, write) => _writeTo(tree as Shelves, write: write),
      live: _live,
    );
  }
  factory ShelvesContent.readFrom(
    Shelves tree, {
    required OdbSnapshot snapshot,
  }) {
    final content = ShelvesContent()..main.setModel(snapshot.read(tree.main));
    return content;
  }
  final main = OdbFileContent<Shelf, ShelfOf>(
    Shelf(),
    build: (description) => description.toModel(),
  );
  void remove() => OdbFolders.remove(this);
  void _writeTo(Shelves tree, {required OdbTreeWrite write}) {
    write.file(tree.main, model: main.value);
  }

  // ignore: use_setters_to_change_properties
  void _live(void Function() onEdited) {
    main.onEdited = onEdited;
  }
}

final class ShelvesOf {
  const ShelvesOf({required this.main});
  final ShelfOf main;
}

final class $Member implements Member {
  $Member(this._root, {required String folder}) : _folder = folder;
  final OdbTreeRoot _root;
  final String _folder;
  late final OdbExists _exists = _root.existsOf(_folder);
  @override
  late final FileOdb<Card> card = FileOdb(
    _folder,
    path: 'card.xml',
    read: readCard,
    write: (model) => model.toXml(),
    empty: Card.new,
    root: _root,
    codec: OdbFileCodec<Card>($CardOdb.odbType),
  );
  @override
  late final FilesOdb<Loan> borrowed = FilesOdb(
    _folder,
    pattern: 'borrowed/{key}.xml',
    read: readLoan,
    write: (model) => model.toXml(),
    root: _root,
    sealed: (model) => model.sealedPlaces(),
    codec: OdbFileCodec<Loan>($LoanOdb.odbType),
  );
  Iterable<FileOdb<Object?>> treeSealedFiles() sync* {
    for (final key in borrowed.keys) {
      yield borrowed[key];
    }
  }

  Iterable<FileOdb<Object?>> treeFiles() sync* {
    yield card;
    for (final key in borrowed.keys) {
      yield borrowed[key];
    }
  }

  late final _watch = _root.watchOf<MemberContent>(
    () => _root.stampOf(_folder),
    build: _read,
  );
  MemberContent _read() {
    final snapshot = OdbSnapshot();
    final content = MemberContent.readFrom(this, snapshot: snapshot);
    snapshot.saveWith(
      _root.autosave,
      collect: (write) => content._writeTo(this, write: write),
    );
    content._live(snapshot.edited);
    return content;
  }
}

extension $MemberTree on Member {
  MemberContent getSync() => (this as $Member)._read();
  Future<MemberContent> get() async => getSync();
  MemberContent get value => (this as $Member)._watch.value;
  Stream<MemberContent> get stream => (this as $Member)._watch.stream;
  OdbExists get isExists => (this as $Member)._exists;
  OdbLayout get layout => const OdbLayout([
    OdbLayoutFile('card.xml', model: 'Card'),
    OdbLayoutFile('borrowed/{key}.xml', model: 'Loan', isOptional: true),
  ]);
  Future<void> create({
    required CardOf card,
    List<BorrowedOf> borrowed = const [],
  }) => createFiles(
    (this as $Member)._root,
    folder: (this as $Member)._folder,
    files: [
      OdbNewFile(this.card, model: card.toModel()),
      for (final borrowedEntry in borrowed)
        OdbNewFile(
          this.borrowed[borrowedEntry.key],
          model: borrowedEntry.value.toModel(),
        ),
    ],
  );
  List<String> check() => [
    for (final path in (this as $Member)._root.unknownFiles(
      layout,
      path: (this as $Member)._folder,
    ))
      '$path is read by no part of the tree.',
  ];
  Future<void> exportXml({required String path}) => exportFiles(
    (this as $Member).treeFiles(),
    from: (this as $Member)._root.folder,
    to: path,
  );
}

final class MemberContent {
  MemberContent() {
    registerContent(
      this,
      write: (tree, write) => _writeTo(tree as Member, write: write),
      live: _live,
    );
  }
  factory MemberContent.readFrom(Member tree, {required OdbSnapshot snapshot}) {
    final content = MemberContent()..card.setModel(snapshot.read(tree.card));
    for (final key in snapshot.keysOf(
      tree.borrowed,
      keys: tree.borrowed.keys,
    )) {
      if (snapshot.read(tree.borrowed[key]) case final model?) {
        content._borrowed.put(key, model: model);
      }
    }
    return content;
  }
  final card = OdbFileContent<Card, CardOf>(
    Card(),
    build: (description) => description.toModel(),
  );
  final _borrowed = OdbEntries<Loan, LoanOf>(
    (description) => description.toModel(),
  );
  OdbEntry<Loan, LoanOf> borrowed(String key) => _borrowed(key);
  void remove() => OdbFolders.remove(this);
  void _writeTo(Member tree, {required OdbTreeWrite write}) {
    write.file(tree.card, model: card.value);
    for (final key in write.keys(tree.borrowed, now: _borrowed.keys)) {
      write.file(tree.borrowed[key], model: _borrowed.modelOf(key));
    }
  }

  void _live(void Function() onEdited) {
    card.onEdited = onEdited;
    _borrowed.onEdited = onEdited;
  }
}

final class MemberOf {
  const MemberOf({
    required this.key,
    required this.card,
    this.borrowed = const [],
  });
  final String key;
  final CardOf card;
  final List<BorrowedOf> borrowed;
}

final class LoansOf {
  const LoansOf({required this.key, required this.value});
  final String key;
  final LoanOf value;
}

final class BorrowedOf {
  const BorrowedOf({required this.key, required this.value});
  final String key;
  final LoanOf value;
}

const $LibrarySchema =
    '020712426f6f6b73746f726512626f6f6b73746f72650200086e616d65086e61'
    '6d650100030a626f6f6b730a626f6f6b7308626f6f6b061053657474696e6773'
    '1073657474696e677301000a6c656e64730a6c656e647301040a5368656c660a'
    '7368656c6601000a6c6162656c0a6c6162656c0300084c6f616e086c6f616e02'
    '000a756e74696c0a756e74696c01060108626f6f6b08626f6f6b060608436172'
    '6408636172640100086e616d65086e616d65030008426f6f6b08626f6f6b0201'
    '0a7469746c650a7469746c650207000c617574686f720c617574686f7202000a'
    '5469746c650a7469746c6503000a7374796c650a7374796c6501000008636f63'
    '6f08636f636f010000087465787408746578740200';
