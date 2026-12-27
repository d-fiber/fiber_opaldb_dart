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
// ignore_for_file: type=lint
import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';

import 'matrix.dart';

final OdbModelType<Values> _$ValuesType = OdbModelType(
  className: 'Values',
  create: Values.new,
  fields: () => [
    OdbValueField<Values, int>(
      name: 'revision',
      holderOf: (model) => model.revision,
      codec: const OdbIntCodec(),
      isAttribute: true,
    ),
    OdbValueField<Values, String>(
      name: 'text',
      holderOf: (model) => model.text,
      codec: const OdbStringCodec(),
      isAttribute: true,
    ),
    OdbValueField<Values, int>(
      name: 'whole',
      holderOf: (model) => model.whole,
      codec: const OdbIntCodec(),
      isAttribute: true,
    ),
    OdbValueField<Values, double>(
      name: 'fraction',
      holderOf: (model) => model.fraction,
      codec: const OdbDoubleCodec(),
      isAttribute: true,
    ),
    OdbValueField<Values, num>(
      name: 'number',
      holderOf: (model) => model.number,
      codec: const OdbNumCodec(),
      isAttribute: true,
    ),
    OdbValueField<Values, bool>(
      name: 'flag',
      holderOf: (model) => model.flag,
      codec: const OdbBoolCodec(),
      isAttribute: true,
    ),
    OdbValueField<Values, BigInt>(
      name: 'big',
      holderOf: (model) => model.big,
      codec: const OdbBigIntCodec(),
      isAttribute: true,
    ),
    OdbValueField<Values, DateTime>(
      name: 'moment',
      holderOf: (model) => model.moment,
      codec: const OdbDateTimeCodec(),
      isAttribute: true,
    ),
    OdbValueField<Values, Uri>(
      name: 'link',
      holderOf: (model) => model.link,
      codec: const OdbUriCodec(),
      isAttribute: true,
    ),
    OdbValueField<Values, Shade>(
      name: 'shade',
      holderOf: (model) => model.shade,
      codec: const OdbEnumCodec<Shade>(values: Shade.values),
      isAttribute: true,
    ),
    OdbValueField<Values, String>(
      name: 'maybeText',
      holderOf: (model) => model.maybeText,
      codec: const OdbStringCodec(),
      isAttribute: true,
      isRequired: false,
    ),
    OdbValueField<Values, int>(
      name: 'maybeWhole',
      holderOf: (model) => model.maybeWhole,
      codec: const OdbIntCodec(),
      isAttribute: true,
      isRequired: false,
    ),
    OdbValueField<Values, Shade>(
      name: 'maybeShade',
      holderOf: (model) => model.maybeShade,
      codec: const OdbEnumCodec<Shade>(values: Shade.values),
      isAttribute: true,
      isRequired: false,
    ),
  ],
  rootName: 'values',
);
Values readValues(XmlElement element) => readXmlModel(type: _$ValuesType, element: element);

extension $ValuesOdb on Values {
  static OdbModelType<Values> get odbType => _$ValuesType;
  XmlElement toXml() => writeXmlModel(_$ValuesType, model: this);
}

final class ValuesOf {
  const ValuesOf({
    required this.revision,
    required this.text,
    required this.whole,
    required this.fraction,
    required this.number,
    required this.flag,
    required this.big,
    required this.moment,
    required this.link,
    required this.shade,
    this.maybeText,
    this.maybeWhole,
    this.maybeShade,
  });
  final int revision;
  final String text;
  final int whole;
  final double fraction;
  final num number;
  final bool flag;
  final BigInt big;
  final DateTime moment;
  final Uri link;
  final Shade shade;
  final String? maybeText;
  final int? maybeWhole;
  final Shade? maybeShade;
  Values toModel() => Values()
    ..revision.set(revision)
    ..text.set(text)
    ..whole.set(whole)
    ..fraction.set(fraction)
    ..number.set(number)
    ..flag.set(flag)
    ..big.set(big)
    ..moment.set(moment)
    ..link.set(link)
    ..shade.set(shade)
    ..maybeText.set(maybeText)
    ..maybeWhole.set(maybeWhole)
    ..maybeShade.set(maybeShade);
}

extension $ValuesOfField on ObjectOdb<Values> {
  void set(ValuesOf entry) => setModel(entry.toModel());
}

extension $ValuesOfOptional on OptionalObjectOdb<Values> {
  void set(ValuesOf? entry) => setModel(entry?.toModel());
}

extension $ValuesOfList on ListOdb<Values> {
  void add(ValuesOf entry) => addModel(entry.toModel());
  void append(List<ValuesOf> entries) => appendModels([for (final entry in entries) entry.toModel()]);
  void insert({required int index, required ValuesOf entry}) => insertModel(index, model: entry.toModel());
  void set(Iterable<ValuesOf> entries) => setModels([for (final entry in entries) entry.toModel()]);
}

extension $ValuesOfMap<K> on MapOdb<K, Values> {
  void set(Map<K, ValuesOf> entries) => setModels({
    for (final entry in entries.entries) entry.key: entry.value.toModel(),
  });
}

extension $ValuesOfMapEntry<K> on MapOdbEntry<K, Values> {
  void set(ValuesOf entry) => setModel(entry.toModel());
}

final class $ValuesFields<R extends Object> {
  const $ValuesFields(this._path);
  final OdbPath<R, Values> _path;
  OdbSortedColumn<R, int> get revision => OdbSortedColumn<R, int>(
    _path.field('revision', holderOf: (model) => model.revision),
    compare: Comparable.compare,
  );
  OdbStringColumn<R> get text => OdbStringColumn<R>(_path.field('text', holderOf: (model) => model.text));
  OdbSortedColumn<R, int> get whole => OdbSortedColumn<R, int>(
    _path.field('whole', holderOf: (model) => model.whole),
    compare: Comparable.compare,
  );
  OdbSortedColumn<R, double> get fraction => OdbSortedColumn<R, double>(
    _path.field('fraction', holderOf: (model) => model.fraction),
    compare: Comparable.compare,
  );
  OdbSortedColumn<R, num> get number => OdbSortedColumn<R, num>(
    _path.field('number', holderOf: (model) => model.number),
    compare: Comparable.compare,
  );
  OdbBoolColumn<R> get flag => OdbBoolColumn<R>(_path.field('flag', holderOf: (model) => model.flag));
  OdbSortedColumn<R, BigInt> get big => OdbSortedColumn<R, BigInt>(
    _path.field('big', holderOf: (model) => model.big),
    compare: Comparable.compare,
  );
  OdbSortedColumn<R, DateTime> get moment => OdbSortedColumn<R, DateTime>(
    _path.field('moment', holderOf: (model) => model.moment),
    compare: Comparable.compare,
  );
  OdbColumn<R, Uri> get link => OdbColumn<R, Uri>(_path.field('link', holderOf: (model) => model.link));
  OdbEnumColumn<R, Shade> get shade => OdbEnumColumn<R, Shade>(
    _path.field('shade', holderOf: (model) => model.shade),
  );
  OdbStringColumn<R> get maybeText => OdbStringColumn<R>(
    _path.field('maybeText', holderOf: (model) => model.maybeText),
  );
  OdbSortedColumn<R, int> get maybeWhole => OdbSortedColumn<R, int>(
    _path.field('maybeWhole', holderOf: (model) => model.maybeWhole),
    compare: Comparable.compare,
  );
  OdbEnumColumn<R, Shade> get maybeShade => OdbEnumColumn<R, Shade>(
    _path.field('maybeShade', holderOf: (model) => model.maybeShade),
  );
}

extension $ValuesQueries on FilesOdb<Values> {
  OdbQuery<Values, $ValuesFields<Values>> get query => queryWith($ValuesFields(OdbPath.of<Values>()));
  OdbQuery<Values, $ValuesFields<Values>> where(
    OdbCondition<Values> Function($ValuesFields<Values> fields) condition,
  ) => query.where(condition);
  OdbQuery<Values, $ValuesFields<Values>> orderBy(
    OdbOrder<Values> Function($ValuesFields<Values> fields) order,
  ) => query.orderBy(order);
}

final OdbModelType<Shapes> _$ShapesType = OdbModelType(
  className: 'Shapes',
  create: Shapes.new,
  fields: () => [
    OdbValueField<Shapes, String>(
      name: 'title',
      holderOf: (model) => model.title,
      codec: const OdbStringCodec(),
    ),
    OdbValueField<Shapes, OdbAsset>(
      name: 'cover',
      holderOf: (model) => model.cover,
      codec: const OdbAssetCodec(),
      isRequired: false,
    ),
    OdbValueListField<Shapes, OdbAsset>(
      name: 'scans',
      holderOf: (model) => model.scans,
      entryName: 'scan',
      codec: const OdbAssetCodec(),
    ),
    OdbValueField<Shapes, String>(
      name: 'subtitle',
      holderOf: (model) => model.subtitle,
      codec: const OdbStringCodec(),
      isRequired: false,
    ),
    OdbObjectField<Shapes, Amount>(
      name: 'price',
      holderOf: (model) => model.price,
      kind: $AmountOdb.odbType,
    ),
    OdbObjectField<Shapes, Amount>(
      name: 'backup',
      holderOf: (model) => model.backup,
      kind: $AmountOdb.odbType,
      isRequired: false,
    ),
    OdbObjectField<Shapes, Code>(
      name: 'code',
      holderOf: (model) => model.code,
      kind: OdbHandModel<Code>(
        fromXml: Code.fromXml,
        toXml: (model) => model.toXml(),
      ),
    ),
    OdbObjectField<Shapes, Values>(
      name: 'values',
      holderOf: (model) => model.values,
      kind: $ValuesOdb.odbType,
      isRequired: false,
    ),
    OdbValueListField<Shapes, String>(
      name: 'tags',
      holderOf: (model) => model.tags,
      entryName: 'tag',
      codec: const OdbStringCodec(),
    ),
    OdbValueListField<Shapes, Shade>(
      name: 'boxes',
      holderOf: (model) => model.boxes,
      entryName: 'box',
      codec: const OdbEnumCodec<Shade>(values: Shade.values),
    ),
    OdbModelListField<Shapes, Amount>(
      name: 'prices',
      holderOf: (model) => model.prices,
      entryName: 'amount',
      kind: $AmountOdb.odbType,
    ),
    OdbModelListField<Shapes, Note>(
      name: 'notes',
      holderOf: (model) => model.notes,
      entryName: 'note',
      kind: $NoteOdb.odbType,
    ),
    OdbObjectField<Shapes, Badge>(
      name: 'badge',
      holderOf: (model) => model.badge,
      kind: $BadgeOdb.odbType,
      isRequired: false,
    ),
    OdbObjectField<Shapes, Section>(
      name: 'outline',
      holderOf: (model) => model.outline,
      kind: $SectionOdb.odbType,
      isRequired: false,
    ),
    OdbValueMapField<Shapes, String, int>(
      name: 'scores',
      holderOf: (model) => model.scores,
      keyCodec: const OdbStringCodec(),
      codec: const OdbIntCodec(),
    ),
    OdbValueMapField<Shapes, Shade, DateTime>(
      name: 'opened',
      holderOf: (model) => model.opened,
      keyCodec: const OdbEnumCodec<Shade>(values: Shade.values),
      codec: const OdbDateTimeCodec(),
    ),
    OdbModelMapField<Shapes, int, Amount>(
      name: 'rates',
      holderOf: (model) => model.rates,
      keyCodec: const OdbIntCodec(),
      kind: $AmountOdb.odbType,
    ),
    OdbObjectField<Shapes, Chapter>(
      name: 'contents',
      holderOf: (model) => model.contents,
      kind: $ChapterOdb.odbType,
      isRequired: false,
    ),
  ],
  rootName: 'shapes',
);
Shapes readShapes(XmlElement element) => readXmlModel(type: _$ShapesType, element: element);

extension $ShapesOdb on Shapes {
  static OdbModelType<Shapes> get odbType => _$ShapesType;
  XmlElement toXml() => writeXmlModel(_$ShapesType, model: this);
}

final class ShapesOf {
  const ShapesOf({
    required this.title,
    required this.price,
    required this.code,
    this.cover,
    this.scans = const [],
    this.subtitle,
    this.backup,
    this.values,
    this.tags = const [],
    this.boxes = const [],
    this.prices = const [],
    this.notes = const [],
    this.badge,
    this.outline,
    this.scores = const {},
    this.opened = const {},
    this.rates = const {},
    this.contents,
  });
  final String title;
  final OdbAsset? cover;
  final List<OdbAsset> scans;
  final String? subtitle;
  final AmountOf price;
  final AmountOf? backup;
  final Code code;
  final ValuesOf? values;
  final List<String> tags;
  final List<Shade> boxes;
  final List<AmountOf> prices;
  final List<NoteOf> notes;
  final BadgeOf? badge;
  final SectionOf? outline;
  final Map<String, int> scores;
  final Map<Shade, DateTime> opened;
  final Map<int, AmountOf> rates;
  final ChapterOf? contents;
  Shapes toModel() => Shapes()
    ..title.set(title)
    ..cover.set(cover)
    ..scans.setModels(scans)
    ..subtitle.set(subtitle)
    ..price.setModel(price.toModel())
    ..backup.setModel(backup?.toModel())
    ..code.setModel(code)
    ..values.setModel(values?.toModel())
    ..tags.setModels(tags)
    ..boxes.setModels(boxes)
    ..prices.setModels([for (final entry in prices) entry.toModel()])
    ..notes.setModels([for (final entry in notes) entry.toModel()])
    ..badge.setModel(badge?.toModel())
    ..outline.setModel(outline?.toModel())
    ..scores.setModels(scores)
    ..opened.setModels(opened)
    ..rates.setModels({
      for (final entry in rates.entries) entry.key: entry.value.toModel(),
    })
    ..contents.setModel(contents?.toModel());
}

extension $ShapesOfField on ObjectOdb<Shapes> {
  void set(ShapesOf entry) => setModel(entry.toModel());
}

extension $ShapesOfOptional on OptionalObjectOdb<Shapes> {
  void set(ShapesOf? entry) => setModel(entry?.toModel());
}

extension $ShapesOfList on ListOdb<Shapes> {
  void add(ShapesOf entry) => addModel(entry.toModel());
  void append(List<ShapesOf> entries) => appendModels([for (final entry in entries) entry.toModel()]);
  void insert({required int index, required ShapesOf entry}) => insertModel(index, model: entry.toModel());
  void set(Iterable<ShapesOf> entries) => setModels([for (final entry in entries) entry.toModel()]);
}

extension $ShapesOfMap<K> on MapOdb<K, Shapes> {
  void set(Map<K, ShapesOf> entries) => setModels({
    for (final entry in entries.entries) entry.key: entry.value.toModel(),
  });
}

extension $ShapesOfMapEntry<K> on MapOdbEntry<K, Shapes> {
  void set(ShapesOf entry) => setModel(entry.toModel());
}

final class $ShapesFields<R extends Object> {
  const $ShapesFields(this._path);
  final OdbPath<R, Shapes> _path;
  OdbStringColumn<R> get title => OdbStringColumn<R>(
    _path.field('title', holderOf: (model) => model.title),
  );
  OdbStringColumn<R> get subtitle => OdbStringColumn<R>(
    _path.field('subtitle', holderOf: (model) => model.subtitle),
  );
  $AmountFields<R> get price => $AmountFields(_path.field('price', holderOf: (model) => model.price));
  $AmountFields<R> get backup => $AmountFields(_path.field('backup', holderOf: (model) => model.backup));
  $ValuesFields<R> get values => $ValuesFields(_path.field('values', holderOf: (model) => model.values));
  OdbListColumn<R, String> get tags => OdbListColumn(_path.list('tags', holderOf: (model) => model.tags));
  OdbListColumn<R, Shade> get boxes => OdbListColumn(_path.list('boxes', holderOf: (model) => model.boxes));
  $BadgeFields<R> get badge => $BadgeFields(_path.field('badge', holderOf: (model) => model.badge));
  $SectionFields<R> get outline => $SectionFields(
    _path.field('outline', holderOf: (model) => model.outline),
  );
  $ChapterFields<R> get contents => $ChapterFields(
    _path.field('contents', holderOf: (model) => model.contents),
  );
}

extension $ShapesQueries on FilesOdb<Shapes> {
  OdbQuery<Shapes, $ShapesFields<Shapes>> get query => queryWith($ShapesFields(OdbPath.of<Shapes>()));
  OdbQuery<Shapes, $ShapesFields<Shapes>> where(
    OdbCondition<Shapes> Function($ShapesFields<Shapes> fields) condition,
  ) => query.where(condition);
  OdbQuery<Shapes, $ShapesFields<Shapes>> orderBy(
    OdbOrder<Shapes> Function($ShapesFields<Shapes> fields) order,
  ) => query.orderBy(order);
}

final OdbModelType<Amount> _$AmountType = OdbModelType(
  className: 'Amount',
  create: Amount.new,
  fields: () => [
    OdbValueField<Amount, String>(
      name: 'value',
      holderOf: (model) => model.value,
      codec: const OdbStringCodec(),
    ),
    OdbValueField<Amount, String>(
      name: 'currency',
      holderOf: (model) => model.currency,
      codec: const OdbStringCodec(),
      isAttribute: true,
    ),
  ],
  rootName: 'amount',
);
Amount readAmount(XmlElement element) => readXmlModel(type: _$AmountType, element: element);

extension $AmountOdb on Amount {
  static OdbModelType<Amount> get odbType => _$AmountType;
  XmlElement toXml() => writeXmlModel(_$AmountType, model: this);
}

final class AmountOf {
  const AmountOf({required this.value, required this.currency});
  final String value;
  final String currency;
  Amount toModel() => Amount()
    ..value.set(value)
    ..currency.set(currency);
}

extension $AmountOfField on ObjectOdb<Amount> {
  void set(AmountOf entry) => setModel(entry.toModel());
}

extension $AmountOfOptional on OptionalObjectOdb<Amount> {
  void set(AmountOf? entry) => setModel(entry?.toModel());
}

extension $AmountOfList on ListOdb<Amount> {
  void add(AmountOf entry) => addModel(entry.toModel());
  void append(List<AmountOf> entries) => appendModels([for (final entry in entries) entry.toModel()]);
  void insert({required int index, required AmountOf entry}) => insertModel(index, model: entry.toModel());
  void set(Iterable<AmountOf> entries) => setModels([for (final entry in entries) entry.toModel()]);
}

extension $AmountOfMap<K> on MapOdb<K, Amount> {
  void set(Map<K, AmountOf> entries) => setModels({
    for (final entry in entries.entries) entry.key: entry.value.toModel(),
  });
}

extension $AmountOfMapEntry<K> on MapOdbEntry<K, Amount> {
  void set(AmountOf entry) => setModel(entry.toModel());
}

final class $AmountFields<R extends Object> {
  const $AmountFields(this._path);
  final OdbPath<R, Amount> _path;
  OdbStringColumn<R> get value => OdbStringColumn<R>(
    _path.field('value', holderOf: (model) => model.value),
  );
  OdbStringColumn<R> get currency => OdbStringColumn<R>(
    _path.field('currency', holderOf: (model) => model.currency),
  );
}

extension $AmountQueries on FilesOdb<Amount> {
  OdbQuery<Amount, $AmountFields<Amount>> get query => queryWith($AmountFields(OdbPath.of<Amount>()));
  OdbQuery<Amount, $AmountFields<Amount>> where(
    OdbCondition<Amount> Function($AmountFields<Amount> fields) condition,
  ) => query.where(condition);
  OdbQuery<Amount, $AmountFields<Amount>> orderBy(
    OdbOrder<Amount> Function($AmountFields<Amount> fields) order,
  ) => query.orderBy(order);
}

final OdbModelType<Note> _$NoteType = OdbModelType(
  className: 'Note',
  create: Note.new,
  fields: () => [
    OdbValueField<Note, String>(
      name: 'text',
      holderOf: (model) => model.text,
      codec: const OdbStringCodec(),
      isRequired: false,
    ),
  ],
  rootName: 'note',
);
Note readNote(XmlElement element) => readXmlModel(type: _$NoteType, element: element);

extension $NoteOdb on Note {
  static OdbModelType<Note> get odbType => _$NoteType;
  XmlElement toXml() => writeXmlModel(_$NoteType, model: this);
}

final class NoteOf {
  const NoteOf({this.text});
  final String? text;
  Note toModel() => Note()..text.set(text);
}

extension $NoteOfField on ObjectOdb<Note> {
  void set(NoteOf entry) => setModel(entry.toModel());
}

extension $NoteOfOptional on OptionalObjectOdb<Note> {
  void set(NoteOf? entry) => setModel(entry?.toModel());
}

extension $NoteOfList on ListOdb<Note> {
  void add(NoteOf entry) => addModel(entry.toModel());
  void append(List<NoteOf> entries) => appendModels([for (final entry in entries) entry.toModel()]);
  void insert({required int index, required NoteOf entry}) => insertModel(index, model: entry.toModel());
  void set(Iterable<NoteOf> entries) => setModels([for (final entry in entries) entry.toModel()]);
}

extension $NoteOfMap<K> on MapOdb<K, Note> {
  void set(Map<K, NoteOf> entries) => setModels({
    for (final entry in entries.entries) entry.key: entry.value.toModel(),
  });
}

extension $NoteOfMapEntry<K> on MapOdbEntry<K, Note> {
  void set(NoteOf entry) => setModel(entry.toModel());
}

final class $NoteFields<R extends Object> {
  const $NoteFields(this._path);
  final OdbPath<R, Note> _path;
  OdbStringColumn<R> get text => OdbStringColumn<R>(_path.field('text', holderOf: (model) => model.text));
}

extension $NoteQueries on FilesOdb<Note> {
  OdbQuery<Note, $NoteFields<Note>> get query => queryWith($NoteFields(OdbPath.of<Note>()));
  OdbQuery<Note, $NoteFields<Note>> where(
    OdbCondition<Note> Function($NoteFields<Note> fields) condition,
  ) => query.where(condition);
  OdbQuery<Note, $NoteFields<Note>> orderBy(
    OdbOrder<Note> Function($NoteFields<Note> fields) order,
  ) => query.orderBy(order);
}

final OdbModelType<Badge> _$BadgeType = OdbModelType(
  className: 'Badge',
  create: Badge.new,
  fields: () => [
    OdbValueField<Badge, String>(
      name: 'label',
      holderOf: (model) => model.label,
      codec: const OdbStringCodec(),
      isAttribute: true,
    ),
    OdbValueField<Badge, Shade>(
      name: 'shade',
      holderOf: (model) => model.shade,
      codec: const OdbEnumCodec<Shade>(values: Shade.values),
      isAttribute: true,
      isRequired: false,
    ),
  ],
  rootName: 'badge',
);
Badge readBadge(XmlElement element) => readXmlModel(type: _$BadgeType, element: element);

extension $BadgeOdb on Badge {
  static OdbModelType<Badge> get odbType => _$BadgeType;
  XmlElement toXml() => writeXmlModel(_$BadgeType, model: this);
}

final class BadgeOf {
  const BadgeOf({required this.label, this.shade});
  final String label;
  final Shade? shade;
  Badge toModel() => Badge()
    ..label.set(label)
    ..shade.set(shade);
}

extension $BadgeOfField on ObjectOdb<Badge> {
  void set(BadgeOf entry) => setModel(entry.toModel());
}

extension $BadgeOfOptional on OptionalObjectOdb<Badge> {
  void set(BadgeOf? entry) => setModel(entry?.toModel());
}

extension $BadgeOfList on ListOdb<Badge> {
  void add(BadgeOf entry) => addModel(entry.toModel());
  void append(List<BadgeOf> entries) => appendModels([for (final entry in entries) entry.toModel()]);
  void insert({required int index, required BadgeOf entry}) => insertModel(index, model: entry.toModel());
  void set(Iterable<BadgeOf> entries) => setModels([for (final entry in entries) entry.toModel()]);
}

extension $BadgeOfMap<K> on MapOdb<K, Badge> {
  void set(Map<K, BadgeOf> entries) => setModels({
    for (final entry in entries.entries) entry.key: entry.value.toModel(),
  });
}

extension $BadgeOfMapEntry<K> on MapOdbEntry<K, Badge> {
  void set(BadgeOf entry) => setModel(entry.toModel());
}

final class $BadgeFields<R extends Object> {
  const $BadgeFields(this._path);
  final OdbPath<R, Badge> _path;
  OdbStringColumn<R> get label => OdbStringColumn<R>(
    _path.field('label', holderOf: (model) => model.label),
  );
  OdbEnumColumn<R, Shade> get shade => OdbEnumColumn<R, Shade>(
    _path.field('shade', holderOf: (model) => model.shade),
  );
}

extension $BadgeQueries on FilesOdb<Badge> {
  OdbQuery<Badge, $BadgeFields<Badge>> get query => queryWith($BadgeFields(OdbPath.of<Badge>()));
  OdbQuery<Badge, $BadgeFields<Badge>> where(
    OdbCondition<Badge> Function($BadgeFields<Badge> fields) condition,
  ) => query.where(condition);
  OdbQuery<Badge, $BadgeFields<Badge>> orderBy(
    OdbOrder<Badge> Function($BadgeFields<Badge> fields) order,
  ) => query.orderBy(order);
}

final OdbModelType<Section> _$SectionType = OdbModelType(
  className: 'Section',
  create: Section.new,
  fields: () => [
    OdbValueField<Section, String>(
      name: 'title',
      holderOf: (model) => model.title,
      codec: const OdbStringCodec(),
      isAttribute: true,
    ),
    OdbModelListField<Section, Section>(
      name: 'sections',
      holderOf: (model) => model.sections,
      entryName: 'section',
      kind: $SectionOdb.odbType,
    ),
  ],
  rootName: 'section',
);
Section readSection(XmlElement element) => readXmlModel(type: _$SectionType, element: element);

extension $SectionOdb on Section {
  static OdbModelType<Section> get odbType => _$SectionType;
  XmlElement toXml() => writeXmlModel(_$SectionType, model: this);
}

final class SectionOf {
  const SectionOf({required this.title, this.sections = const []});
  final String title;
  final List<SectionOf> sections;
  Section toModel() => Section()
    ..title.set(title)
    ..sections.setModels([for (final entry in sections) entry.toModel()]);
}

extension $SectionOfField on ObjectOdb<Section> {
  void set(SectionOf entry) => setModel(entry.toModel());
}

extension $SectionOfOptional on OptionalObjectOdb<Section> {
  void set(SectionOf? entry) => setModel(entry?.toModel());
}

extension $SectionOfList on ListOdb<Section> {
  void add(SectionOf entry) => addModel(entry.toModel());
  void append(List<SectionOf> entries) => appendModels([for (final entry in entries) entry.toModel()]);
  void insert({required int index, required SectionOf entry}) => insertModel(index, model: entry.toModel());
  void set(Iterable<SectionOf> entries) => setModels([for (final entry in entries) entry.toModel()]);
}

extension $SectionOfMap<K> on MapOdb<K, Section> {
  void set(Map<K, SectionOf> entries) => setModels({
    for (final entry in entries.entries) entry.key: entry.value.toModel(),
  });
}

extension $SectionOfMapEntry<K> on MapOdbEntry<K, Section> {
  void set(SectionOf entry) => setModel(entry.toModel());
}

final class $SectionFields<R extends Object> {
  const $SectionFields(this._path);
  final OdbPath<R, Section> _path;
  OdbStringColumn<R> get title => OdbStringColumn<R>(
    _path.field('title', holderOf: (model) => model.title),
  );
}

extension $SectionQueries on FilesOdb<Section> {
  OdbQuery<Section, $SectionFields<Section>> get query => queryWith($SectionFields(OdbPath.of<Section>()));
  OdbQuery<Section, $SectionFields<Section>> where(
    OdbCondition<Section> Function($SectionFields<Section> fields) condition,
  ) => query.where(condition);
  OdbQuery<Section, $SectionFields<Section>> orderBy(
    OdbOrder<Section> Function($SectionFields<Section> fields) order,
  ) => query.orderBy(order);
}

final OdbModelType<Chapter> _$ChapterType = OdbModelType(
  className: 'Chapter',
  create: Chapter.new,
  fields: () => [
    OdbValueField<Chapter, String>(
      name: 'title',
      holderOf: (model) => model.title,
      codec: const OdbStringCodec(),
      isAttribute: true,
    ),
    OdbObjectField<Chapter, Amount>(
      name: 'price',
      holderOf: (model) => model.price,
      kind: $AmountOdb.odbType,
      isRequired: false,
    ),
    OdbModelListField<Chapter, Chapter>(
      name: 'chapters',
      holderOf: (model) => model.chapters,
      entryName: 'chapter',
      kind: $ChapterOdb.odbType,
    ),
  ],
  rootName: 'chapter',
);
Chapter readChapter(XmlElement element) => readXmlModel(type: _$ChapterType, element: element);

extension $ChapterOdb on Chapter {
  static OdbModelType<Chapter> get odbType => _$ChapterType;
  XmlElement toXml() => writeXmlModel(_$ChapterType, model: this);
}

final class ChapterOf {
  const ChapterOf({required this.title, this.price, this.chapters = const []});
  final String title;
  final AmountOf? price;
  final List<ChapterOf> chapters;
  Chapter toModel() => Chapter()
    ..title.set(title)
    ..price.setModel(price?.toModel())
    ..chapters.setModels([for (final entry in chapters) entry.toModel()]);
}

extension $ChapterOfField on ObjectOdb<Chapter> {
  void set(ChapterOf entry) => setModel(entry.toModel());
}

extension $ChapterOfOptional on OptionalObjectOdb<Chapter> {
  void set(ChapterOf? entry) => setModel(entry?.toModel());
}

extension $ChapterOfList on ListOdb<Chapter> {
  void add(ChapterOf entry) => addModel(entry.toModel());
  void append(List<ChapterOf> entries) => appendModels([for (final entry in entries) entry.toModel()]);
  void insert({required int index, required ChapterOf entry}) => insertModel(index, model: entry.toModel());
  void set(Iterable<ChapterOf> entries) => setModels([for (final entry in entries) entry.toModel()]);
}

extension $ChapterOfMap<K> on MapOdb<K, Chapter> {
  void set(Map<K, ChapterOf> entries) => setModels({
    for (final entry in entries.entries) entry.key: entry.value.toModel(),
  });
}

extension $ChapterOfMapEntry<K> on MapOdbEntry<K, Chapter> {
  void set(ChapterOf entry) => setModel(entry.toModel());
}

final class $ChapterFields<R extends Object> {
  const $ChapterFields(this._path);
  final OdbPath<R, Chapter> _path;
  OdbStringColumn<R> get title => OdbStringColumn<R>(
    _path.field('title', holderOf: (model) => model.title),
  );
  $AmountFields<R> get price => $AmountFields(_path.field('price', holderOf: (model) => model.price));
}

extension $ChapterQueries on FilesOdb<Chapter> {
  OdbQuery<Chapter, $ChapterFields<Chapter>> get query => queryWith($ChapterFields(OdbPath.of<Chapter>()));
  OdbQuery<Chapter, $ChapterFields<Chapter>> where(
    OdbCondition<Chapter> Function($ChapterFields<Chapter> fields) condition,
  ) => query.where(condition);
  OdbQuery<Chapter, $ChapterFields<Chapter>> orderBy(
    OdbOrder<Chapter> Function($ChapterFields<Chapter> fields) order,
  ) => query.orderBy(order);
}

final OdbModelType<Vault> _$VaultType = OdbModelType(
  className: 'Vault',
  create: Vault.new,
  fields: () => [
    OdbModelMapField<Vault, String, Secret>(
      name: 'secrets',
      holderOf: (model) => model.secrets,
      keyCodec: const OdbStringCodec(),
      kind: $SecretOdb.odbType,
    ),
  ],
  rootName: 'vault',
  isHoldingSealed: true,
);
Vault readVault(XmlElement element) => readXmlModel(type: _$VaultType, element: element);

extension $VaultOdb on Vault {
  static OdbModelType<Vault> get odbType => _$VaultType;
  XmlElement toXml() => writeXmlModel(_$VaultType, model: this);
  List<OdbSealedPlace> sealedPlaces([String path = 'vault']) => xmlSealedPlaces(_$VaultType, model: this, path: path);
}

final class VaultOf {
  const VaultOf({this.secrets = const {}});
  final Map<String, SecretOf> secrets;
  Vault toModel() => Vault()
    ..secrets.setModels({
      for (final entry in secrets.entries) entry.key: entry.value.toModel(),
    });
}

extension $VaultOfField on ObjectOdb<Vault> {
  void set(VaultOf entry) => setModel(entry.toModel());
}

extension $VaultOfOptional on OptionalObjectOdb<Vault> {
  void set(VaultOf? entry) => setModel(entry?.toModel());
}

extension $VaultOfList on ListOdb<Vault> {
  void add(VaultOf entry) => addModel(entry.toModel());
  void append(List<VaultOf> entries) => appendModels([for (final entry in entries) entry.toModel()]);
  void insert({required int index, required VaultOf entry}) => insertModel(index, model: entry.toModel());
  void set(Iterable<VaultOf> entries) => setModels([for (final entry in entries) entry.toModel()]);
}

extension $VaultOfMap<K> on MapOdb<K, Vault> {
  void set(Map<K, VaultOf> entries) => setModels({
    for (final entry in entries.entries) entry.key: entry.value.toModel(),
  });
}

extension $VaultOfMapEntry<K> on MapOdbEntry<K, Vault> {
  void set(VaultOf entry) => setModel(entry.toModel());
}

final class $VaultFields<R extends Object> {
  const $VaultFields(OdbPath<R, Vault> _);
}

extension $VaultQueries on FilesOdb<Vault> {
  OdbQuery<Vault, $VaultFields<Vault>> get query => queryWith($VaultFields(OdbPath.of<Vault>()));
  OdbQuery<Vault, $VaultFields<Vault>> where(
    OdbCondition<Vault> Function($VaultFields<Vault> fields) condition,
  ) => query.where(condition);
  OdbQuery<Vault, $VaultFields<Vault>> orderBy(
    OdbOrder<Vault> Function($VaultFields<Vault> fields) order,
  ) => query.orderBy(order);
}

final OdbModelType<Secret> _$SecretType = OdbModelType(
  className: 'Secret',
  create: Secret.new,
  fields: () => [
    OdbValueField<Secret, String>(
      name: 'pin',
      holderOf: (model) => model.pin,
      codec: const OdbStringCodec(),
      isSealed: true,
    ),
  ],
  rootName: 'secret',
  isHoldingSealed: true,
);
Secret readSecret(XmlElement element) => readXmlModel(type: _$SecretType, element: element);

extension $SecretOdb on Secret {
  static OdbModelType<Secret> get odbType => _$SecretType;
  XmlElement toXml() => writeXmlModel(_$SecretType, model: this);
  List<OdbSealedPlace> sealedPlaces([String path = 'secret']) => xmlSealedPlaces(_$SecretType, model: this, path: path);
}

final class SecretOf {
  const SecretOf({required this.pin});
  final String pin;
  Secret toModel() => Secret()..pin.set(pin);
}

extension $SecretOfField on ObjectOdb<Secret> {
  void set(SecretOf entry) => setModel(entry.toModel());
}

extension $SecretOfOptional on OptionalObjectOdb<Secret> {
  void set(SecretOf? entry) => setModel(entry?.toModel());
}

extension $SecretOfList on ListOdb<Secret> {
  void add(SecretOf entry) => addModel(entry.toModel());
  void append(List<SecretOf> entries) => appendModels([for (final entry in entries) entry.toModel()]);
  void insert({required int index, required SecretOf entry}) => insertModel(index, model: entry.toModel());
  void set(Iterable<SecretOf> entries) => setModels([for (final entry in entries) entry.toModel()]);
}

extension $SecretOfMap<K> on MapOdb<K, Secret> {
  void set(Map<K, SecretOf> entries) => setModels({
    for (final entry in entries.entries) entry.key: entry.value.toModel(),
  });
}

extension $SecretOfMapEntry<K> on MapOdbEntry<K, Secret> {
  void set(SecretOf entry) => setModel(entry.toModel());
}

final class $SecretFields<R extends Object> {
  const $SecretFields(this._path);
  final OdbPath<R, Secret> _path;
  OdbStringColumn<R> get pin => OdbStringColumn<R>(_path.field('pin', holderOf: (model) => model.pin));
}

extension $SecretQueries on FilesOdb<Secret> {
  OdbQuery<Secret, $SecretFields<Secret>> get query => queryWith($SecretFields(OdbPath.of<Secret>()));
  OdbQuery<Secret, $SecretFields<Secret>> where(
    OdbCondition<Secret> Function($SecretFields<Secret> fields) condition,
  ) => query.where(condition);
  OdbQuery<Secret, $SecretFields<Secret>> orderBy(
    OdbOrder<Secret> Function($SecretFields<Secret> fields) order,
  ) => query.orderBy(order);
}

final class $Matrix implements Matrix {
  $Matrix._();
  final _slot = OdbTreeSlot('Matrix');
  OdbTreeRoot get _root => _slot.root;
  String get _place => _root.folder;
  static Future<Matrix> initialize({
    required String path,
    String? privateKey,
    OdbWriter? writer,
    OdbStorage storage = const OdbStorage.folder(),
    List<OdbMigration<MatrixContent>> migrations = const [],
  }) async {
    final tree = $Matrix._();
    await tree._slot.initialize(
      path: path,
      privateKey: privateKey,
      writer: writer,
      storage: storage,
      migrations: migrations,
      readContent: (snapshot) {
        final content = MatrixContent.readFrom(tree, snapshot: snapshot);
        snapshot.collectWith((write) => content._writeTo(tree, write: write));
        return content;
      },
      sealing: (keys) => OdbTreeCrypto(keys: keys, files: tree.treeSealedFiles),
    );
    return tree;
  }

  late final OdbExists _exists = _root.isExists;
  @override
  late final FileOdb<Values> values = FileOdb(
    folder: _place,
    path: 'values.xml',
    read: readValues,
    write: (model) => model.toXml(),
    empty: Values.new,
    root: _root,
    codec: OdbFileCodec<Values>($ValuesOdb.odbType),
  );
  @override
  late final FileOdb<Shapes> shapes = FileOdb(
    folder: _place,
    path: 'shapes.xml',
    read: readShapes,
    write: (model) => model.toXml(),
    empty: Shapes.new,
    root: _root,
    codec: OdbFileCodec<Shapes>($ShapesOdb.odbType),
  );
  @override
  late final FileOdb<Vault> vault = FileOdb(
    folder: _place,
    path: 'vault.xml',
    read: readVault,
    write: (model) => model.toXml(),
    empty: Vault.new,
    root: _root,
    sealed: (model) => model.sealedPlaces(),
    codec: OdbFileCodec<Vault>($VaultOdb.odbType),
  );
  Iterable<FileOdb<Object?>> treeSealedFiles() sync* {
    yield vault;
  }

  Iterable<FileOdb<Object?>> treeFiles() sync* {
    yield values;
    yield shapes;
    yield vault;
  }

  late final _live = _root.liveOf<MatrixContent>(
    stamp: () => _root.stampOf(_place),
    build: _read,
  );
  MatrixContent _read() {
    final snapshot = OdbSnapshot();
    final content = MatrixContent.readFrom(this, snapshot: snapshot);
    snapshot.saveWith(
      _root.autosave,
      collect: (write) => content._writeTo(this, write: write),
    );
    content._live(snapshot.edited);
    return content;
  }
}

extension $MatrixTree on Matrix {
  MatrixContent getSync() => (this as $Matrix)._read();
  Future<MatrixContent> get() async => getSync();
  MatrixContent get value => (this as $Matrix)._live.value;
  Stream<MatrixContent> get stream => (this as $Matrix)._live.stream;
  OdbExists get isExists => (this as $Matrix)._exists;
  Stream<OdbSaveState> get saveState => (this as $Matrix)._root.autosave.states;
  Future<void> flush() => (this as $Matrix)._root.autosave.flush();
  Future<R> transaction<R>(Future<R> Function(Matrix tx) body) => (this as $Matrix)._root.transaction(() => body(this));
  Future<void> dispose() => (this as $Matrix)._slot.dispose();
  bool get isDisposed => (this as $Matrix)._slot.isDisposed;
  OdbLayout get layout => const OdbLayout([
    OdbLayoutFile(path: 'crypto.xml', model: 'OdbCrypto', isOptional: true),
    OdbLayoutFile(path: 'values.xml', model: 'Values'),
    OdbLayoutFile(path: 'shapes.xml', model: 'Shapes'),
    OdbLayoutFile(path: 'vault.xml', model: 'Vault'),
  ]);
  Future<void> rotateKey({required String privateKey}) => OdbTreeCrypto(
    keys: (this as $Matrix)._root.crypto,
    files: (this as $Matrix).treeSealedFiles,
  ).rotate(privateKey);
  Future<int> resetKeys() => OdbTreeCrypto(
    keys: (this as $Matrix)._root.crypto,
    files: (this as $Matrix).treeSealedFiles,
  ).reset();
  Future<void> create({
    required ValuesOf values,
    required ShapesOf shapes,
    required VaultOf vault,
  }) => createFiles(
    (this as $Matrix)._root,
    folder: (this as $Matrix)._place,
    files: [
      OdbNewFile(node: this.values, model: values.toModel()),
      OdbNewFile(node: this.shapes, model: shapes.toModel()),
      OdbNewFile(node: this.vault, model: vault.toModel()),
    ],
  );
  List<String> check() => [
    for (final path in (this as $Matrix)._root.unknownFiles(
      layout: layout,
      path: (this as $Matrix)._place,
    ))
      '$path is read by no part of the tree.',
  ];
  Future<void> exportXml({required String path}) => exportFiles(
    files: (this as $Matrix).treeFiles(),
    from: (this as $Matrix)._root.folder,
    to: path,
  );
}

final class MatrixContent {
  MatrixContent() {
    registerContent(
      content: this,
      write: (tree, write) => _writeTo(tree as Matrix, write: write),
      live: _live,
    );
  }
  factory MatrixContent.readFrom(Matrix tree, {required OdbSnapshot snapshot}) {
    final content = MatrixContent()
      ..values.setModel(snapshot.read(tree.values))
      ..shapes.setModel(snapshot.read(tree.shapes))
      ..vault.setModel(snapshot.read(tree.vault));
    return content;
  }
  final values = OdbFileContent<Values, ValuesOf>(
    value: Values(),
    build: (description) => description.toModel(),
  );
  final shapes = OdbFileContent<Shapes, ShapesOf>(
    value: Shapes(),
    build: (description) => description.toModel(),
  );
  final vault = OdbFileContent<Vault, VaultOf>(
    value: Vault(),
    build: (description) => description.toModel(),
  );
  void remove() => OdbFolders.remove(this);
  void _writeTo(Matrix tree, {required OdbTreeWrite write}) {
    write
      ..file(node: tree.values, model: values.value)
      ..file(node: tree.shapes, model: shapes.value)
      ..file(node: tree.vault, model: vault.value);
  }

  void _live(void Function() onEdited) {
    values.onEdited = onEdited;
    shapes.onEdited = onEdited;
    vault.onEdited = onEdited;
  }
}

const $MatrixSchema =
    '02090c56616c7565730c76616c7565730d00107265766973696f6e1072657669'
    '73696f6e030100087465787408746578740300000a77686f6c650a77686f6c65'
    '030100106672616374696f6e106672616374696f6e0302000c6e756d6265720c'
    '6e756d62657203030008666c616708666c616703040006626967066269670305'
    '000c6d6f6d656e740c6d6f6d656e74030600086c696e6b086c696e6b0307000a'
    '73686164650a73686164650308020a6c696768740a6c69676874086461726b08'
    '6461726b00126d6179626554657874126d6179626554657874010000146d6179'
    '626557686f6c65146d6179626557686f6c65010100146d617962655368616465'
    '146d6179626553686164650108020a6c696768740a6c69676874086461726b08'
    '6461726b0c5368617065730c73686170657312000a7469746c650a7469746c65'
    '0200000a636f7665720a636f7665720009020a7363616e730a7363616e730873'
    '63616e0900107375627469746c65107375627469746c650000010a7072696365'
    '0a70726963650204010c6261636b75700c6261636b757000040108636f646508'
    '636f64650200010c76616c7565730c76616c7565730001020874616773087461'
    '67730674616700020a626f7865730a626f78657306626f7808020a6c69676874'
    '0a6c69676874086461726b086461726b030c7072696365730c7072696365730c'
    '616d6f756e7404030a6e6f7465730a6e6f746573086e6f746505010a62616467'
    '650a62616467650006010e6f75746c696e650e6f75746c696e650007040c7363'
    '6f7265730c73636f7265730001040c6f70656e65640c6f70656e656408020a6c'
    '696768740a6c69676874086461726b086461726b06050a72617465730a726174'
    '657301040110636f6e74656e747310636f6e74656e747300080a5661756c740a'
    '7661756c7401050e736563726574730e7365637265747300090c416d6f756e74'
    '0c616d6f756e7402000a76616c75650a76616c75650200001063757272656e63'
    '791063757272656e63790300084e6f7465086e6f746501000874657874087465'
    '787400000a42616467650a626164676502000a6c6162656c0a6c6162656c0300'
    '000a73686164650a73686164650108020a6c696768740a6c6967687408646172'
    '6b086461726b0e53656374696f6e0e73656374696f6e02000a7469746c650a74'
    '69746c650300031073656374696f6e731073656374696f6e730e73656374696f'
    '6e070e436861707465720e6368617074657203000a7469746c650a7469746c65'
    '0300010a70726963650a70726963650004031063686170746572731063686170'
    '746572730e63686170746572080c5365637265740c7365637265740100067069'
    '6e0670696e0600';
