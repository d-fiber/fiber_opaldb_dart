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
import 'package:opaldb/opaldb.dart';

import 'edges.dart';

final OdbModelType<Words> _$WordsType = OdbModelType(
  'Words',
  Words.new,
  () => [
    OdbValueField<Words, String>(
      'id',
      (Words model) => model.id,
      const OdbStringCodec(),
      isAttribute: true,
      isRequired: false,
    ),
    OdbValueField<Words, int>(
      'revision',
      (Words model) => model.revision,
      const OdbIntCodec(),
      isAttribute: true,
      isRequired: false,
    ),
    OdbValueField<Words, String>(
      'required',
      (Words model) => model.required,
      const OdbStringCodec(),
      isRequired: false,
    ),
    OdbValueField<Words, String>(
      'get',
      (Words model) => model.get,
      const OdbStringCodec(),
      isRequired: false,
    ),
    OdbValueField<Words, int>(
      'set',
      (Words model) => model.set,
      const OdbIntCodec(),
      isAttribute: true,
      isRequired: false,
    ),
    OdbValueListField<Words, String>(
      'late',
      (Words model) => model.late,
      'late',
      const OdbStringCodec(),
    ),
    OdbValueMapField<Words, String, int>(
      'factory',
      (Words model) => model.factory,
      const OdbStringCodec(),
      const OdbIntCodec(),
    ),
    OdbValueField<Words, String>(
      'model',
      (Words model) => model.model,
      const OdbStringCodec(),
      isRequired: false,
    ),
    OdbValueField<Words, String>(
      'element',
      (Words model) => model.element,
      const OdbStringCodec(),
      isRequired: false,
    ),
    OdbModelListField<Words, Leaf>(
      'entry',
      (Words model) => model.entry,
      'leaf',
      $LeafOdb.odbType,
    ),
    OdbModelMapField<Words, String, Leaf>(
      'entries',
      (Words model) => model.entries,
      const OdbStringCodec(),
      $LeafOdb.odbType,
    ),
    OdbValueListField<Words, int>(
      's',
      (Words model) => model.s,
      's',
      const OdbIntCodec(),
    ),
  ],
  rootName: 'words',
);
Words readWords(XmlElement element) => readXmlModel(_$WordsType, element);

extension $WordsOdb on Words {
  static OdbModelType<Words> get odbType => _$WordsType;
  XmlElement toXml() => writeXmlModel(_$WordsType, this);
}

final class WordsOf {
  const WordsOf({
    this.id,
    this.revision,
    this.required,
    this.get,
    this.set,
    this.late = const [],
    this.factory = const {},
    this.model,
    this.element,
    this.entry = const [],
    this.entries = const {},
    this.s = const [],
  });
  final String? id;
  final int? revision;
  final String? required;
  final String? get;
  final int? set;
  final List<String> late;
  final Map<String, int> factory;
  final String? model;
  final String? element;
  final List<LeafOf> entry;
  final Map<String, LeafOf> entries;
  final List<int> s;
  Words toModel() => Words()
    ..id.set(id)
    ..revision.set(revision)
    ..required.set(required)
    ..get.set(get)
    ..set.set(set)
    ..late.setModels(late)
    ..factory.setModels(factory)
    ..model.set(model)
    ..element.set(element)
    ..entry.setModels([for (final entry in entry) entry.toModel()])
    ..entries.setModels({
      for (final entry in entries.entries) entry.key: entry.value.toModel(),
    })
    ..s.setModels(s);
}

extension $WordsOfField on ObjectOdb<Words> {
  void set(WordsOf entry) => setModel(entry.toModel());
}

extension $WordsOfOptional on OptionalObjectOdb<Words> {
  void set(WordsOf? entry) => setModel(entry?.toModel());
}

extension $WordsOfList on ListOdb<Words> {
  void add(WordsOf entry) => addModel(entry.toModel());
  void addAll(Iterable<WordsOf> entries) => addAllModels([for (final entry in entries) entry.toModel()]);
  void insert(int index, WordsOf entry) => insertModel(index, entry.toModel());
  void set(Iterable<WordsOf> entries) => setModels([for (final entry in entries) entry.toModel()]);
}

extension $WordsOfMap<K> on MapOdb<K, Words> {
  void set(Map<K, WordsOf> entries) => setModels({
    for (final entry in entries.entries) entry.key: entry.value.toModel(),
  });
}

extension $WordsOfMapEntry<K> on MapOdbEntry<K, Words> {
  void set(WordsOf entry) => setModel(entry.toModel());
}

final class $WordsFields<R extends Object> {
  const $WordsFields(this._path);
  final OdbPath<R, Words> _path;
  OdbStringColumn<R> get id => OdbStringColumn<R>(
    _path.field('id', holderOf: (Words model) => model.id),
  );
  OdbSortedColumn<R, int> get revision => OdbSortedColumn<R, int>(
    _path.field('revision', holderOf: (Words model) => model.revision),
    compare: Comparable.compare,
  );
  OdbStringColumn<R> get required => OdbStringColumn<R>(
    _path.field('required', holderOf: (Words model) => model.required),
  );
  OdbStringColumn<R> get get => OdbStringColumn<R>(
    _path.field('get', holderOf: (Words model) => model.get),
  );
  OdbSortedColumn<R, int> get set => OdbSortedColumn<R, int>(
    _path.field('set', holderOf: (Words model) => model.set),
    compare: Comparable.compare,
  );
  OdbListColumn<R, String> get late => OdbListColumn(_path.list('late', holderOf: (Words model) => model.late));
  OdbStringColumn<R> get model => OdbStringColumn<R>(
    _path.field('model', holderOf: (Words model) => model.model),
  );
  OdbStringColumn<R> get element => OdbStringColumn<R>(
    _path.field('element', holderOf: (Words model) => model.element),
  );
  OdbListColumn<R, int> get s => OdbListColumn(_path.list('s', holderOf: (Words model) => model.s));
}

extension $WordsQueries on FilesOdb<Words> {
  OdbQuery<Words, $WordsFields<Words>> get query => queryWith($WordsFields(OdbPath.of<Words>()));
  OdbQuery<Words, $WordsFields<Words>> where(
    OdbCondition<Words> Function($WordsFields<Words> fields) condition,
  ) => query.where(condition);
  OdbQuery<Words, $WordsFields<Words>> orderBy(
    OdbOrder<Words> Function($WordsFields<Words> fields) order,
  ) => query.orderBy(order);
}

final OdbModelType<Leaf> _$LeafType = OdbModelType(
  'Leaf',
  Leaf.new,
  () => [
    OdbValueField<Leaf, String>(
      'text',
      (Leaf model) => model.text,
      const OdbStringCodec(),
      isRequired: false,
    ),
  ],
  rootName: 'leaf',
);
Leaf readLeaf(XmlElement element) => readXmlModel(_$LeafType, element);

extension $LeafOdb on Leaf {
  static OdbModelType<Leaf> get odbType => _$LeafType;
  XmlElement toXml() => writeXmlModel(_$LeafType, this);
}

final class LeafOf {
  const LeafOf({this.text});
  final String? text;
  Leaf toModel() => Leaf()..text.set(text);
}

extension $LeafOfField on ObjectOdb<Leaf> {
  void set(LeafOf entry) => setModel(entry.toModel());
}

extension $LeafOfOptional on OptionalObjectOdb<Leaf> {
  void set(LeafOf? entry) => setModel(entry?.toModel());
}

extension $LeafOfList on ListOdb<Leaf> {
  void add(LeafOf entry) => addModel(entry.toModel());
  void addAll(Iterable<LeafOf> entries) => addAllModels([for (final entry in entries) entry.toModel()]);
  void insert(int index, LeafOf entry) => insertModel(index, entry.toModel());
  void set(Iterable<LeafOf> entries) => setModels([for (final entry in entries) entry.toModel()]);
}

extension $LeafOfMap<K> on MapOdb<K, Leaf> {
  void set(Map<K, LeafOf> entries) => setModels({
    for (final entry in entries.entries) entry.key: entry.value.toModel(),
  });
}

extension $LeafOfMapEntry<K> on MapOdbEntry<K, Leaf> {
  void set(LeafOf entry) => setModel(entry.toModel());
}

final class $LeafFields<R extends Object> {
  const $LeafFields(this._path);
  final OdbPath<R, Leaf> _path;
  OdbStringColumn<R> get text => OdbStringColumn<R>(
    _path.field('text', holderOf: (Leaf model) => model.text),
  );
}

extension $LeafQueries on FilesOdb<Leaf> {
  OdbQuery<Leaf, $LeafFields<Leaf>> get query => queryWith($LeafFields(OdbPath.of<Leaf>()));
  OdbQuery<Leaf, $LeafFields<Leaf>> where(
    OdbCondition<Leaf> Function($LeafFields<Leaf> fields) condition,
  ) => query.where(condition);
  OdbQuery<Leaf, $LeafFields<Leaf>> orderBy(
    OdbOrder<Leaf> Function($LeafFields<Leaf> fields) order,
  ) => query.orderBy(order);
}

final OdbModelType<Node> _$NodeType = OdbModelType(
  'Node',
  Node.new,
  () => [
    OdbValueField<Node, String>(
      'name',
      (Node model) => model.name,
      const OdbStringCodec(),
      isAttribute: true,
      isRequired: false,
    ),
    OdbModelListField<Node, Node>(
      'nodes',
      (Node model) => model.nodes,
      'node',
      $NodeOdb.odbType,
    ),
    OdbModelMapField<Node, String, Node>(
      'named',
      (Node model) => model.named,
      const OdbStringCodec(),
      $NodeOdb.odbType,
    ),
  ],
  rootName: 'node',
);
Node readNode(XmlElement element) => readXmlModel(_$NodeType, element);

extension $NodeOdb on Node {
  static OdbModelType<Node> get odbType => _$NodeType;
  XmlElement toXml() => writeXmlModel(_$NodeType, this);
}

final class NodeOf {
  const NodeOf({this.name, this.nodes = const [], this.named = const {}});
  final String? name;
  final List<NodeOf> nodes;
  final Map<String, NodeOf> named;
  Node toModel() => Node()
    ..name.set(name)
    ..nodes.setModels([for (final entry in nodes) entry.toModel()])
    ..named.setModels({
      for (final entry in named.entries) entry.key: entry.value.toModel(),
    });
}

extension $NodeOfField on ObjectOdb<Node> {
  void set(NodeOf entry) => setModel(entry.toModel());
}

extension $NodeOfOptional on OptionalObjectOdb<Node> {
  void set(NodeOf? entry) => setModel(entry?.toModel());
}

extension $NodeOfList on ListOdb<Node> {
  void add(NodeOf entry) => addModel(entry.toModel());
  void addAll(Iterable<NodeOf> entries) => addAllModels([for (final entry in entries) entry.toModel()]);
  void insert(int index, NodeOf entry) => insertModel(index, entry.toModel());
  void set(Iterable<NodeOf> entries) => setModels([for (final entry in entries) entry.toModel()]);
}

extension $NodeOfMap<K> on MapOdb<K, Node> {
  void set(Map<K, NodeOf> entries) => setModels({
    for (final entry in entries.entries) entry.key: entry.value.toModel(),
  });
}

extension $NodeOfMapEntry<K> on MapOdbEntry<K, Node> {
  void set(NodeOf entry) => setModel(entry.toModel());
}

final class $NodeFields<R extends Object> {
  const $NodeFields(this._path);
  final OdbPath<R, Node> _path;
  OdbStringColumn<R> get name => OdbStringColumn<R>(
    _path.field('name', holderOf: (Node model) => model.name),
  );
}

extension $NodeQueries on FilesOdb<Node> {
  OdbQuery<Node, $NodeFields<Node>> get query => queryWith($NodeFields(OdbPath.of<Node>()));
  OdbQuery<Node, $NodeFields<Node>> where(
    OdbCondition<Node> Function($NodeFields<Node> fields) condition,
  ) => query.where(condition);
  OdbQuery<Node, $NodeFields<Node>> orderBy(
    OdbOrder<Node> Function($NodeFields<Node> fields) order,
  ) => query.orderBy(order);
}

final OdbModelType<Extremes> _$ExtremesType = OdbModelType(
  'Extremes',
  Extremes.new,
  () => [
    OdbValueField<Extremes, String>(
      'text',
      (Extremes model) => model.text,
      const OdbStringCodec(),
      isRequired: false,
    ),
    OdbValueField<Extremes, String>(
      'label',
      (Extremes model) => model.label,
      const OdbStringCodec(),
      isAttribute: true,
      isRequired: false,
    ),
    OdbValueField<Extremes, int>(
      'whole',
      (Extremes model) => model.whole,
      const OdbIntCodec(),
      isRequired: false,
    ),
    OdbValueField<Extremes, int>(
      'count',
      (Extremes model) => model.count,
      const OdbIntCodec(),
      isAttribute: true,
      isRequired: false,
    ),
    OdbValueField<Extremes, double>(
      'real',
      (Extremes model) => model.real,
      const OdbDoubleCodec(),
      isRequired: false,
    ),
    OdbValueField<Extremes, double>(
      'ratio',
      (Extremes model) => model.ratio,
      const OdbDoubleCodec(),
      isAttribute: true,
      isRequired: false,
    ),
    OdbValueField<Extremes, num>(
      'number',
      (Extremes model) => model.number,
      const OdbNumCodec(),
      isRequired: false,
    ),
    OdbValueField<Extremes, BigInt>(
      'big',
      (Extremes model) => model.big,
      const OdbBigIntCodec(),
      isRequired: false,
    ),
    OdbValueField<Extremes, DateTime>(
      'moment',
      (Extremes model) => model.moment,
      const OdbDateTimeCodec(),
      isRequired: false,
    ),
    OdbValueField<Extremes, DateTime>(
      'since',
      (Extremes model) => model.since,
      const OdbDateTimeCodec(),
      isAttribute: true,
      isRequired: false,
    ),
    OdbValueField<Extremes, Uri>(
      'link',
      (Extremes model) => model.link,
      const OdbUriCodec(),
      isAttribute: true,
      isRequired: false,
    ),
    OdbValueField<Extremes, Phase>(
      'phase',
      (Extremes model) => model.phase,
      const OdbEnumCodec<Phase>(Phase.values),
      isAttribute: true,
      isRequired: false,
    ),
    OdbValueListField<Extremes, String>(
      'texts',
      (Extremes model) => model.texts,
      'text',
      const OdbStringCodec(),
    ),
    OdbValueListField<Extremes, double>(
      'reals',
      (Extremes model) => model.reals,
      'real',
      const OdbDoubleCodec(),
    ),
    OdbValueMapField<Extremes, String, String>(
      'byText',
      (Extremes model) => model.byText,
      const OdbStringCodec(),
      const OdbStringCodec(),
    ),
    OdbValueMapField<Extremes, double, String>(
      'byReal',
      (Extremes model) => model.byReal,
      const OdbDoubleCodec(),
      const OdbStringCodec(),
    ),
    OdbValueMapField<Extremes, int, String>(
      'byWhole',
      (Extremes model) => model.byWhole,
      const OdbIntCodec(),
      const OdbStringCodec(),
    ),
    OdbValueMapField<Extremes, DateTime, String>(
      'byMoment',
      (Extremes model) => model.byMoment,
      const OdbDateTimeCodec(),
      const OdbStringCodec(),
    ),
    OdbValueMapField<Extremes, Phase, Phase>(
      'byPhase',
      (Extremes model) => model.byPhase,
      const OdbEnumCodec<Phase>(Phase.values),
      const OdbEnumCodec<Phase>(Phase.values),
    ),
    OdbValueField<Extremes, String>(
      'secret',
      (Extremes model) => model.secret,
      const OdbStringCodec(),
      isSealed: true,
      isRequired: false,
    ),
  ],
  rootName: 'extremes',
  holdsSealed: true,
);
Extremes readExtremes(XmlElement element) => readXmlModel(_$ExtremesType, element);

extension $ExtremesOdb on Extremes {
  static OdbModelType<Extremes> get odbType => _$ExtremesType;
  XmlElement toXml() => writeXmlModel(_$ExtremesType, this);
  List<OdbSealedPlace> sealedPlaces([String path = 'extremes']) => xmlSealedPlaces(_$ExtremesType, this, path);
}

final class ExtremesOf {
  const ExtremesOf({
    this.text,
    this.label,
    this.whole,
    this.count,
    this.real,
    this.ratio,
    this.number,
    this.big,
    this.moment,
    this.since,
    this.link,
    this.phase,
    this.texts = const [],
    this.reals = const [],
    this.byText = const {},
    this.byReal = const {},
    this.byWhole = const {},
    this.byMoment = const {},
    this.byPhase = const {},
    this.secret,
  });
  final String? text;
  final String? label;
  final int? whole;
  final int? count;
  final double? real;
  final double? ratio;
  final num? number;
  final BigInt? big;
  final DateTime? moment;
  final DateTime? since;
  final Uri? link;
  final Phase? phase;
  final List<String> texts;
  final List<double> reals;
  final Map<String, String> byText;
  final Map<double, String> byReal;
  final Map<int, String> byWhole;
  final Map<DateTime, String> byMoment;
  final Map<Phase, Phase> byPhase;
  final String? secret;
  Extremes toModel() => Extremes()
    ..text.set(text)
    ..label.set(label)
    ..whole.set(whole)
    ..count.set(count)
    ..real.set(real)
    ..ratio.set(ratio)
    ..number.set(number)
    ..big.set(big)
    ..moment.set(moment)
    ..since.set(since)
    ..link.set(link)
    ..phase.set(phase)
    ..texts.setModels(texts)
    ..reals.setModels(reals)
    ..byText.setModels(byText)
    ..byReal.setModels(byReal)
    ..byWhole.setModels(byWhole)
    ..byMoment.setModels(byMoment)
    ..byPhase.setModels(byPhase)
    ..secret.set(secret);
}

extension $ExtremesOfField on ObjectOdb<Extremes> {
  void set(ExtremesOf entry) => setModel(entry.toModel());
}

extension $ExtremesOfOptional on OptionalObjectOdb<Extremes> {
  void set(ExtremesOf? entry) => setModel(entry?.toModel());
}

extension $ExtremesOfList on ListOdb<Extremes> {
  void add(ExtremesOf entry) => addModel(entry.toModel());
  void addAll(Iterable<ExtremesOf> entries) => addAllModels([for (final entry in entries) entry.toModel()]);
  void insert(int index, ExtremesOf entry) => insertModel(index, entry.toModel());
  void set(Iterable<ExtremesOf> entries) => setModels([for (final entry in entries) entry.toModel()]);
}

extension $ExtremesOfMap<K> on MapOdb<K, Extremes> {
  void set(Map<K, ExtremesOf> entries) => setModels({
    for (final entry in entries.entries) entry.key: entry.value.toModel(),
  });
}

extension $ExtremesOfMapEntry<K> on MapOdbEntry<K, Extremes> {
  void set(ExtremesOf entry) => setModel(entry.toModel());
}

final class $ExtremesFields<R extends Object> {
  const $ExtremesFields(this._path);
  final OdbPath<R, Extremes> _path;
  OdbStringColumn<R> get text => OdbStringColumn<R>(
    _path.field('text', holderOf: (Extremes model) => model.text),
  );
  OdbStringColumn<R> get label => OdbStringColumn<R>(
    _path.field('label', holderOf: (Extremes model) => model.label),
  );
  OdbSortedColumn<R, int> get whole => OdbSortedColumn<R, int>(
    _path.field('whole', holderOf: (Extremes model) => model.whole),
    compare: Comparable.compare,
  );
  OdbSortedColumn<R, int> get count => OdbSortedColumn<R, int>(
    _path.field('count', holderOf: (Extremes model) => model.count),
    compare: Comparable.compare,
  );
  OdbSortedColumn<R, double> get real => OdbSortedColumn<R, double>(
    _path.field('real', holderOf: (Extremes model) => model.real),
    compare: Comparable.compare,
  );
  OdbSortedColumn<R, double> get ratio => OdbSortedColumn<R, double>(
    _path.field('ratio', holderOf: (Extremes model) => model.ratio),
    compare: Comparable.compare,
  );
  OdbSortedColumn<R, num> get number => OdbSortedColumn<R, num>(
    _path.field('number', holderOf: (Extremes model) => model.number),
    compare: Comparable.compare,
  );
  OdbSortedColumn<R, BigInt> get big => OdbSortedColumn<R, BigInt>(
    _path.field('big', holderOf: (Extremes model) => model.big),
    compare: Comparable.compare,
  );
  OdbSortedColumn<R, DateTime> get moment => OdbSortedColumn<R, DateTime>(
    _path.field('moment', holderOf: (Extremes model) => model.moment),
    compare: Comparable.compare,
  );
  OdbSortedColumn<R, DateTime> get since => OdbSortedColumn<R, DateTime>(
    _path.field('since', holderOf: (Extremes model) => model.since),
    compare: Comparable.compare,
  );
  OdbColumn<R, Uri> get link => OdbColumn<R, Uri>(
    _path.field('link', holderOf: (Extremes model) => model.link),
  );
  OdbEnumColumn<R, Phase> get phase => OdbEnumColumn<R, Phase>(
    _path.field('phase', holderOf: (Extremes model) => model.phase),
  );
  OdbListColumn<R, String> get texts => OdbListColumn(
    _path.list('texts', holderOf: (Extremes model) => model.texts),
  );
  OdbListColumn<R, double> get reals => OdbListColumn(
    _path.list('reals', holderOf: (Extremes model) => model.reals),
  );
  OdbStringColumn<R> get secret => OdbStringColumn<R>(
    _path.field('secret', holderOf: (Extremes model) => model.secret),
  );
}

extension $ExtremesQueries on FilesOdb<Extremes> {
  OdbQuery<Extremes, $ExtremesFields<Extremes>> get query => queryWith($ExtremesFields(OdbPath.of<Extremes>()));
  OdbQuery<Extremes, $ExtremesFields<Extremes>> where(
    OdbCondition<Extremes> Function($ExtremesFields<Extremes> fields) condition,
  ) => query.where(condition);
  OdbQuery<Extremes, $ExtremesFields<Extremes>> orderBy(
    OdbOrder<Extremes> Function($ExtremesFields<Extremes> fields) order,
  ) => query.orderBy(order);
}

final class $Edges implements Edges {
  $Edges();
  final _slot = OdbTreeSlot('Edges');
  OdbTreeRoot get _root => _slot.root;
  String get _folder => _root.folder;
  late final OdbExists _exists = _root.isExists;
  @override
  late final FileOdb<Words> words = FileOdb(
    _folder,
    'words.xml',
    read: readWords,
    write: (model) => model.toXml(),
    empty: Words.new,
    root: _root,
    codec: OdbFileCodec<Words>($WordsOdb.odbType),
  );
  @override
  late final FileOdb<Node?> node = FileOdb(
    _folder,
    'node.xml',
    read: readNode,
    write: (model) => model!.toXml(),
    empty: () => null,
    root: _root,
    codec: OdbFileCodec<Node>($NodeOdb.odbType),
  );
  @override
  late final FileOdb<Extremes> extremes = FileOdb(
    _folder,
    'extremes.xml',
    read: readExtremes,
    write: (model) => model.toXml(),
    empty: Extremes.new,
    root: _root,
    sealed: (model) => model.sealedPlaces(),
    codec: OdbFileCodec<Extremes>($ExtremesOdb.odbType),
  );
  @override
  late final FilesOdb<Extremes> keyed = FilesOdb(
    _folder,
    'keyed/{key}.xml',
    read: readExtremes,
    write: (model) => model.toXml(),
    root: _root,
    sealed: (model) => model.sealedPlaces(),
    codec: OdbFileCodec<Extremes>($ExtremesOdb.odbType),
  );
  Iterable<FileOdb<Object?>> treeSealedFiles() sync* {
    yield extremes;
    for (final key in keyed.keys) {
      yield keyed[key];
    }
  }

  Iterable<FileOdb<Object?>> treeFiles() sync* {
    yield words;
    yield node;
    yield extremes;
    for (final key in keyed.keys) {
      yield keyed[key];
    }
  }

  late final _watch = _root.watchOf<EdgesContent>(
    () => _root.stampOf(_folder),
    _read,
  );
  EdgesContent _read() {
    final snapshot = OdbSnapshot();
    final content = EdgesContent.readFrom(this, snapshot);
    snapshot.saveWith(_root.autosave, (write) => content._writeTo(this, write));
    content._live(snapshot.edited);
    return content;
  }
}

extension $EdgesTree on Edges {
  EdgesContent getSync() => (this as $Edges)._read();
  Future<EdgesContent> get() async => getSync();
  EdgesContent get value => (this as $Edges)._watch.value;
  Stream<EdgesContent> get stream => (this as $Edges)._watch.stream;
  OdbExists get isExists => (this as $Edges)._exists;
  OdbFlag get isInitialized => (this as $Edges)._slot.isInitialized;
  Stream<OdbSaveState> get saveState => (this as $Edges)._root.autosave.states;
  Future<void> flush() => (this as $Edges)._root.autosave.flush();
  Future<R> transaction<R>(Future<R> Function(Edges tx) body) => (this as $Edges)._root.transaction(() => body(this));
  Future<void> close() => (this as $Edges)._slot.close();
  bool get isClosed => (this as $Edges)._slot.isClosed;
  Future<bool> initialize({
    required String path,
    String? privateKey,
    OdbWriter? writer,
    OdbStorage storage = const OdbStorage.folder(),
    List<OdbMigration<EdgesContent>> migrations = const [],
  }) => (this as $Edges)._slot.initialize(
    path: path,
    privateKey: privateKey,
    writer: writer,
    storage: storage,
    migrations: migrations,
    readContent: (snapshot) {
      final tree = this as $Edges;
      final content = EdgesContent.readFrom(tree, snapshot);
      snapshot.collectWith((write) => content._writeTo(tree, write));
      return content;
    },
    sealing: (keys) => OdbTreeCrypto(keys, (this as $Edges).treeSealedFiles),
  );
  OdbLayout get layout => const OdbLayout([
    OdbLayoutFile('crypto.xml', 'OdbCrypto', isOptional: true),
    OdbLayoutFile('words.xml', 'Words'),
    OdbLayoutFile('node.xml', 'Node', isOptional: true),
    OdbLayoutFile('extremes.xml', 'Extremes'),
    OdbLayoutFile('keyed/{key}.xml', 'Extremes', isOptional: true),
  ]);
  Future<void> rotateKey({required String privateKey}) => OdbTreeCrypto(
    (this as $Edges)._root.crypto,
    (this as $Edges).treeSealedFiles,
  ).rotate(privateKey: privateKey);
  Future<int> resetKeys() => OdbTreeCrypto(
    (this as $Edges)._root.crypto,
    (this as $Edges).treeSealedFiles,
  ).reset();
  Future<void> create({
    required WordsOf words,
    required ExtremesOf extremes,
    NodeOf? node,
    List<KeyedOf> keyed = const [],
  }) => createFiles((this as $Edges)._root, (this as $Edges)._folder, [
    OdbNewFile(this.words, words.toModel()),
    if (node case final node?) OdbNewFile(this.node, node.toModel()),
    OdbNewFile(this.extremes, extremes.toModel()),
    for (final keyedEntry in keyed) OdbNewFile(this.keyed[keyedEntry.key], keyedEntry.value.toModel()),
  ]);
  List<String> check() => [
    for (final path in (this as $Edges)._root.unknownFiles(
      layout,
      (this as $Edges)._folder,
    ))
      '$path is read by no part of the tree.',
  ];
  Future<void> exportXml({required String path}) => exportFiles(
    (this as $Edges).treeFiles(),
    from: (this as $Edges)._root.folder,
    to: path,
  );
}

final class EdgesContent {
  EdgesContent() {
    registerContent(
      this,
      write: (tree, write) => _writeTo(tree as Edges, write),
      live: _live,
    );
  }
  factory EdgesContent.readFrom(Edges tree, OdbSnapshot snapshot) {
    final content = EdgesContent()
      ..words.setModel(snapshot.read(tree.words))
      ..node.setModel(snapshot.read(tree.node))
      ..extremes.setModel(snapshot.read(tree.extremes));
    for (final key in snapshot.keysOf(tree.keyed, tree.keyed.keys)) {
      if (snapshot.read(tree.keyed[key]) case final model?) {
        content._keyed.put(key, model);
      }
    }
    return content;
  }
  final words = OdbFileContent<Words, WordsOf>(
    Words(),
    (description) => description.toModel(),
  );
  final node = OdbFileContent<Node?, NodeOf?>(
    null,
    (description) => description?.toModel(),
  );
  final extremes = OdbFileContent<Extremes, ExtremesOf>(
    Extremes(),
    (description) => description.toModel(),
  );
  final _keyed = OdbEntries<Extremes, ExtremesOf>(
    (description) => description.toModel(),
  );
  OdbEntry<Extremes, ExtremesOf> keyed(String key) => _keyed(key);
  void remove() => OdbFolders.remove(this);
  void _writeTo(Edges tree, OdbTreeWrite write) {
    write
      ..file(tree.words, words.value)
      ..file(tree.node, node.value)
      ..file(tree.extremes, extremes.value);
    for (final key in write.keys(tree.keyed, _keyed.keys)) {
      write.file(tree.keyed[key], _keyed.modelOf(key));
    }
  }

  void _live(void Function() onEdited) {
    words.onEdited = onEdited;
    node.onEdited = onEdited;
    extremes.onEdited = onEdited;
    _keyed.onEdited = onEdited;
  }
}

final class KeyedOf {
  const KeyedOf({required this.key, required this.value});
  final String key;
  final ExtremesOf value;
}

const $EdgesSchema =
    '02040a576f7264730a776f7264730c0004696404696401000010726576697369'
    '6f6e107265766973696f6e010100107265717569726564107265717569726564'
    '00000006676574066765740000000673657406736574010102086c617465086c'
    '617465086c61746500040e666163746f72790e666163746f72790001000a6d6f'
    '64656c0a6d6f64656c0000000e656c656d656e740e656c656d656e740000030a'
    '656e7472790a656e747279086c65616604050e656e74726965730e656e747269'
    '657300040202730273027301084e6f6465086e6f64650300086e616d65086e61'
    '6d650100030a6e6f6465730a6e6f646573086e6f646502050a6e616d65640a6e'
    '616d656400021045787472656d65731065787472656d65731400087465787408'
    '746578740000000a6c6162656c0a6c6162656c0100000a77686f6c650a77686f'
    '6c650001000a636f756e740a636f756e74010100087265616c087265616c0002'
    '000a726174696f0a726174696f0102000c6e756d6265720c6e756d6265720003'
    '0006626967066269670005000c6d6f6d656e740c6d6f6d656e740006000a7369'
    '6e63650a73696e6365010600086c696e6b086c696e6b0107000a70686173650a'
    '70686173650108030863616c6d0863616c6d082472617708247261770a696e55'
    '73650a696e557365020a74657874730a7465787473087465787400020a726561'
    '6c730a7265616c73087265616c02040c6279546578740c627954657874000004'
    '0c62795265616c0c62795265616c0200040e627957686f6c650e627957686f6c'
    '650100041062794d6f6d656e741062794d6f6d656e740600040e627950686173'
    '650e6279506861736508030863616c6d0863616c6d082472617708247261770a'
    '696e5573650a696e55736508030863616c6d0863616c6d082472617708247261'
    '770a696e5573650a696e557365000c7365637265740c7365637265740400084c'
    '656166086c6561660100087465787408746578740000';
