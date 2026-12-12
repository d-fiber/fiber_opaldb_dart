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

import 'matrix.dart';

final OdbModelType<Values> _$ValuesType = OdbModelType(
  'Values',
  Values.new,
  () => [
    OdbValueField<Values, int>(
      'revision',
      (Values model) => model.revision,
      const OdbIntCodec(),
      isAttribute: true,
    ),
    OdbValueField<Values, String>(
      'text',
      (Values model) => model.text,
      const OdbStringCodec(),
      isAttribute: true,
    ),
    OdbValueField<Values, int>(
      'whole',
      (Values model) => model.whole,
      const OdbIntCodec(),
      isAttribute: true,
    ),
    OdbValueField<Values, double>(
      'fraction',
      (Values model) => model.fraction,
      const OdbDoubleCodec(),
      isAttribute: true,
    ),
    OdbValueField<Values, num>(
      'number',
      (Values model) => model.number,
      const OdbNumCodec(),
      isAttribute: true,
    ),
    OdbValueField<Values, bool>(
      'flag',
      (Values model) => model.flag,
      const OdbBoolCodec(),
      isAttribute: true,
    ),
    OdbValueField<Values, BigInt>(
      'big',
      (Values model) => model.big,
      const OdbBigIntCodec(),
      isAttribute: true,
    ),
    OdbValueField<Values, DateTime>(
      'moment',
      (Values model) => model.moment,
      const OdbDateTimeCodec(),
      isAttribute: true,
    ),
    OdbValueField<Values, Uri>(
      'link',
      (Values model) => model.link,
      const OdbUriCodec(),
      isAttribute: true,
    ),
    OdbValueField<Values, Shade>(
      'shade',
      (Values model) => model.shade,
      const OdbEnumCodec<Shade>(Shade.values),
      isAttribute: true,
    ),
    OdbValueField<Values, String>(
      'maybeText',
      (Values model) => model.maybeText,
      const OdbStringCodec(),
      isAttribute: true,
      isRequired: false,
    ),
    OdbValueField<Values, int>(
      'maybeWhole',
      (Values model) => model.maybeWhole,
      const OdbIntCodec(),
      isAttribute: true,
      isRequired: false,
    ),
    OdbValueField<Values, Shade>(
      'maybeShade',
      (Values model) => model.maybeShade,
      const OdbEnumCodec<Shade>(Shade.values),
      isAttribute: true,
      isRequired: false,
    ),
  ],
  rootName: 'values',
);
Values readValues(XmlElement element) => readXmlModel(_$ValuesType, element);

extension $ValuesOdb on Values {
  static OdbModelType<Values> get odbType => _$ValuesType;
  XmlElement toXml() => writeXmlModel(_$ValuesType, this);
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
  void addAll(Iterable<ValuesOf> entries) => addAllModels([for (final entry in entries) entry.toModel()]);
  void insert(int index, ValuesOf entry) => insertModel(index, entry.toModel());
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
    _path.field('revision', holderOf: (Values model) => model.revision),
    compare: Comparable.compare,
  );
  OdbStringColumn<R> get text => OdbStringColumn<R>(
    _path.field('text', holderOf: (Values model) => model.text),
  );
  OdbSortedColumn<R, int> get whole => OdbSortedColumn<R, int>(
    _path.field('whole', holderOf: (Values model) => model.whole),
    compare: Comparable.compare,
  );
  OdbSortedColumn<R, double> get fraction => OdbSortedColumn<R, double>(
    _path.field('fraction', holderOf: (Values model) => model.fraction),
    compare: Comparable.compare,
  );
  OdbSortedColumn<R, num> get number => OdbSortedColumn<R, num>(
    _path.field('number', holderOf: (Values model) => model.number),
    compare: Comparable.compare,
  );
  OdbBoolColumn<R> get flag => OdbBoolColumn<R>(
    _path.field('flag', holderOf: (Values model) => model.flag),
  );
  OdbSortedColumn<R, BigInt> get big => OdbSortedColumn<R, BigInt>(
    _path.field('big', holderOf: (Values model) => model.big),
    compare: Comparable.compare,
  );
  OdbSortedColumn<R, DateTime> get moment => OdbSortedColumn<R, DateTime>(
    _path.field('moment', holderOf: (Values model) => model.moment),
    compare: Comparable.compare,
  );
  OdbColumn<R, Uri> get link => OdbColumn<R, Uri>(
    _path.field('link', holderOf: (Values model) => model.link),
  );
  OdbEnumColumn<R, Shade> get shade => OdbEnumColumn<R, Shade>(
    _path.field('shade', holderOf: (Values model) => model.shade),
  );
  OdbStringColumn<R> get maybeText => OdbStringColumn<R>(
    _path.field('maybeText', holderOf: (Values model) => model.maybeText),
  );
  OdbSortedColumn<R, int> get maybeWhole => OdbSortedColumn<R, int>(
    _path.field('maybeWhole', holderOf: (Values model) => model.maybeWhole),
    compare: Comparable.compare,
  );
  OdbEnumColumn<R, Shade> get maybeShade => OdbEnumColumn<R, Shade>(
    _path.field('maybeShade', holderOf: (Values model) => model.maybeShade),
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
  'Shapes',
  Shapes.new,
  () => [
    OdbValueField<Shapes, String>(
      'title',
      (Shapes model) => model.title,
      const OdbStringCodec(),
    ),
    OdbValueField<Shapes, OdbAsset>(
      'cover',
      (Shapes model) => model.cover,
      const OdbAssetCodec(),
      isRequired: false,
    ),
    OdbValueListField<Shapes, OdbAsset>(
      'scans',
      (Shapes model) => model.scans,
      'scan',
      const OdbAssetCodec(),
    ),
    OdbValueField<Shapes, String>(
      'subtitle',
      (Shapes model) => model.subtitle,
      const OdbStringCodec(),
      isRequired: false,
    ),
    OdbObjectField<Shapes, Amount>(
      'price',
      (Shapes model) => model.price,
      $AmountOdb.odbType,
    ),
    OdbObjectField<Shapes, Amount>(
      'backup',
      (Shapes model) => model.backup,
      $AmountOdb.odbType,
      isRequired: false,
    ),
    OdbObjectField<Shapes, Code>(
      'code',
      (Shapes model) => model.code,
      OdbHandModel<Code>(Code.fromXml, (Code model) => model.toXml()),
    ),
    OdbObjectField<Shapes, Values>(
      'values',
      (Shapes model) => model.values,
      $ValuesOdb.odbType,
      isRequired: false,
    ),
    OdbValueListField<Shapes, String>(
      'tags',
      (Shapes model) => model.tags,
      'tag',
      const OdbStringCodec(),
    ),
    OdbValueListField<Shapes, Shade>(
      'boxes',
      (Shapes model) => model.boxes,
      'box',
      const OdbEnumCodec<Shade>(Shade.values),
    ),
    OdbModelListField<Shapes, Amount>(
      'prices',
      (Shapes model) => model.prices,
      'amount',
      $AmountOdb.odbType,
    ),
    OdbModelListField<Shapes, Note>(
      'notes',
      (Shapes model) => model.notes,
      'note',
      $NoteOdb.odbType,
    ),
    OdbObjectField<Shapes, Badge>(
      'badge',
      (Shapes model) => model.badge,
      $BadgeOdb.odbType,
      isRequired: false,
    ),
    OdbObjectField<Shapes, Section>(
      'outline',
      (Shapes model) => model.outline,
      $SectionOdb.odbType,
      isRequired: false,
    ),
    OdbValueMapField<Shapes, String, int>(
      'scores',
      (Shapes model) => model.scores,
      const OdbStringCodec(),
      const OdbIntCodec(),
    ),
    OdbValueMapField<Shapes, Shade, DateTime>(
      'opened',
      (Shapes model) => model.opened,
      const OdbEnumCodec<Shade>(Shade.values),
      const OdbDateTimeCodec(),
    ),
    OdbModelMapField<Shapes, int, Amount>(
      'rates',
      (Shapes model) => model.rates,
      const OdbIntCodec(),
      $AmountOdb.odbType,
    ),
    OdbObjectField<Shapes, Chapter>(
      'contents',
      (Shapes model) => model.contents,
      $ChapterOdb.odbType,
      isRequired: false,
    ),
  ],
  rootName: 'shapes',
);
Shapes readShapes(XmlElement element) => readXmlModel(_$ShapesType, element);

extension $ShapesOdb on Shapes {
  static OdbModelType<Shapes> get odbType => _$ShapesType;
  XmlElement toXml() => writeXmlModel(_$ShapesType, this);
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
  void addAll(Iterable<ShapesOf> entries) => addAllModels([for (final entry in entries) entry.toModel()]);
  void insert(int index, ShapesOf entry) => insertModel(index, entry.toModel());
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
    _path.field('title', holderOf: (Shapes model) => model.title),
  );
  OdbStringColumn<R> get subtitle => OdbStringColumn<R>(
    _path.field('subtitle', holderOf: (Shapes model) => model.subtitle),
  );
  $AmountFields<R> get price => $AmountFields(
    _path.field('price', holderOf: (Shapes model) => model.price),
  );
  $AmountFields<R> get backup => $AmountFields(
    _path.field('backup', holderOf: (Shapes model) => model.backup),
  );
  $ValuesFields<R> get values => $ValuesFields(
    _path.field('values', holderOf: (Shapes model) => model.values),
  );
  OdbListColumn<R, String> get tags => OdbListColumn(_path.list('tags', holderOf: (Shapes model) => model.tags));
  OdbListColumn<R, Shade> get boxes => OdbListColumn(
    _path.list('boxes', holderOf: (Shapes model) => model.boxes),
  );
  $BadgeFields<R> get badge => $BadgeFields(
    _path.field('badge', holderOf: (Shapes model) => model.badge),
  );
  $SectionFields<R> get outline => $SectionFields(
    _path.field('outline', holderOf: (Shapes model) => model.outline),
  );
  $ChapterFields<R> get contents => $ChapterFields(
    _path.field('contents', holderOf: (Shapes model) => model.contents),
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
  'Amount',
  Amount.new,
  () => [
    OdbValueField<Amount, String>(
      'value',
      (Amount model) => model.value,
      const OdbStringCodec(),
    ),
    OdbValueField<Amount, String>(
      'currency',
      (Amount model) => model.currency,
      const OdbStringCodec(),
      isAttribute: true,
    ),
  ],
  rootName: 'amount',
);
Amount readAmount(XmlElement element) => readXmlModel(_$AmountType, element);

extension $AmountOdb on Amount {
  static OdbModelType<Amount> get odbType => _$AmountType;
  XmlElement toXml() => writeXmlModel(_$AmountType, this);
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
  void addAll(Iterable<AmountOf> entries) => addAllModels([for (final entry in entries) entry.toModel()]);
  void insert(int index, AmountOf entry) => insertModel(index, entry.toModel());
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
    _path.field('value', holderOf: (Amount model) => model.value),
  );
  OdbStringColumn<R> get currency => OdbStringColumn<R>(
    _path.field('currency', holderOf: (Amount model) => model.currency),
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
  'Note',
  Note.new,
  () => [
    OdbValueField<Note, String>(
      'text',
      (Note model) => model.text,
      const OdbStringCodec(),
      isRequired: false,
    ),
  ],
  rootName: 'note',
);
Note readNote(XmlElement element) => readXmlModel(_$NoteType, element);

extension $NoteOdb on Note {
  static OdbModelType<Note> get odbType => _$NoteType;
  XmlElement toXml() => writeXmlModel(_$NoteType, this);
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
  void addAll(Iterable<NoteOf> entries) => addAllModels([for (final entry in entries) entry.toModel()]);
  void insert(int index, NoteOf entry) => insertModel(index, entry.toModel());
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
  OdbStringColumn<R> get text => OdbStringColumn<R>(
    _path.field('text', holderOf: (Note model) => model.text),
  );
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
  'Badge',
  Badge.new,
  () => [
    OdbValueField<Badge, String>(
      'label',
      (Badge model) => model.label,
      const OdbStringCodec(),
      isAttribute: true,
    ),
    OdbValueField<Badge, Shade>(
      'shade',
      (Badge model) => model.shade,
      const OdbEnumCodec<Shade>(Shade.values),
      isAttribute: true,
      isRequired: false,
    ),
  ],
  rootName: 'badge',
);
Badge readBadge(XmlElement element) => readXmlModel(_$BadgeType, element);

extension $BadgeOdb on Badge {
  static OdbModelType<Badge> get odbType => _$BadgeType;
  XmlElement toXml() => writeXmlModel(_$BadgeType, this);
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
  void addAll(Iterable<BadgeOf> entries) => addAllModels([for (final entry in entries) entry.toModel()]);
  void insert(int index, BadgeOf entry) => insertModel(index, entry.toModel());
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
    _path.field('label', holderOf: (Badge model) => model.label),
  );
  OdbEnumColumn<R, Shade> get shade => OdbEnumColumn<R, Shade>(
    _path.field('shade', holderOf: (Badge model) => model.shade),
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
  'Section',
  Section.new,
  () => [
    OdbValueField<Section, String>(
      'title',
      (Section model) => model.title,
      const OdbStringCodec(),
      isAttribute: true,
    ),
    OdbModelListField<Section, Section>(
      'sections',
      (Section model) => model.sections,
      'section',
      $SectionOdb.odbType,
    ),
  ],
  rootName: 'section',
);
Section readSection(XmlElement element) => readXmlModel(_$SectionType, element);

extension $SectionOdb on Section {
  static OdbModelType<Section> get odbType => _$SectionType;
  XmlElement toXml() => writeXmlModel(_$SectionType, this);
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
  void addAll(Iterable<SectionOf> entries) => addAllModels([for (final entry in entries) entry.toModel()]);
  void insert(int index, SectionOf entry) => insertModel(index, entry.toModel());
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
    _path.field('title', holderOf: (Section model) => model.title),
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
  'Chapter',
  Chapter.new,
  () => [
    OdbValueField<Chapter, String>(
      'title',
      (Chapter model) => model.title,
      const OdbStringCodec(),
      isAttribute: true,
    ),
    OdbObjectField<Chapter, Amount>(
      'price',
      (Chapter model) => model.price,
      $AmountOdb.odbType,
      isRequired: false,
    ),
    OdbModelListField<Chapter, Chapter>(
      'chapters',
      (Chapter model) => model.chapters,
      'chapter',
      $ChapterOdb.odbType,
    ),
  ],
  rootName: 'chapter',
);
Chapter readChapter(XmlElement element) => readXmlModel(_$ChapterType, element);

extension $ChapterOdb on Chapter {
  static OdbModelType<Chapter> get odbType => _$ChapterType;
  XmlElement toXml() => writeXmlModel(_$ChapterType, this);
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
  void addAll(Iterable<ChapterOf> entries) => addAllModels([for (final entry in entries) entry.toModel()]);
  void insert(int index, ChapterOf entry) => insertModel(index, entry.toModel());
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
    _path.field('title', holderOf: (Chapter model) => model.title),
  );
  $AmountFields<R> get price => $AmountFields(
    _path.field('price', holderOf: (Chapter model) => model.price),
  );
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
  'Vault',
  Vault.new,
  () => [
    OdbModelMapField<Vault, String, Secret>(
      'secrets',
      (Vault model) => model.secrets,
      const OdbStringCodec(),
      $SecretOdb.odbType,
    ),
  ],
  rootName: 'vault',
  holdsSealed: true,
);
Vault readVault(XmlElement element) => readXmlModel(_$VaultType, element);

extension $VaultOdb on Vault {
  static OdbModelType<Vault> get odbType => _$VaultType;
  XmlElement toXml() => writeXmlModel(_$VaultType, this);
  List<OdbSealedPlace> sealedPlaces([String path = 'vault']) => xmlSealedPlaces(_$VaultType, this, path);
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
  void addAll(Iterable<VaultOf> entries) => addAllModels([for (final entry in entries) entry.toModel()]);
  void insert(int index, VaultOf entry) => insertModel(index, entry.toModel());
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
  'Secret',
  Secret.new,
  () => [
    OdbValueField<Secret, String>(
      'pin',
      (Secret model) => model.pin,
      const OdbStringCodec(),
      isSealed: true,
    ),
  ],
  rootName: 'secret',
  holdsSealed: true,
);
Secret readSecret(XmlElement element) => readXmlModel(_$SecretType, element);

extension $SecretOdb on Secret {
  static OdbModelType<Secret> get odbType => _$SecretType;
  XmlElement toXml() => writeXmlModel(_$SecretType, this);
  List<OdbSealedPlace> sealedPlaces([String path = 'secret']) => xmlSealedPlaces(_$SecretType, this, path);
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
  void addAll(Iterable<SecretOf> entries) => addAllModels([for (final entry in entries) entry.toModel()]);
  void insert(int index, SecretOf entry) => insertModel(index, entry.toModel());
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
  OdbStringColumn<R> get pin => OdbStringColumn<R>(
    _path.field('pin', holderOf: (Secret model) => model.pin),
  );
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
  $Matrix();
  final _slot = OdbTreeSlot('Matrix');
  OdbTreeRoot get _root => _slot.root;
  String get _folder => _root.folder;
  late final OdbExists _exists = _root.isExists;
  @override
  late final FileOdb<Values> values = FileOdb(
    _folder,
    'values.xml',
    read: readValues,
    write: (model) => model.toXml(),
    empty: Values.new,
    root: _root,
    codec: OdbFileCodec<Values>($ValuesOdb.odbType),
  );
  @override
  late final FileOdb<Shapes> shapes = FileOdb(
    _folder,
    'shapes.xml',
    read: readShapes,
    write: (model) => model.toXml(),
    empty: Shapes.new,
    root: _root,
    codec: OdbFileCodec<Shapes>($ShapesOdb.odbType),
  );
  @override
  late final FileOdb<Vault> vault = FileOdb(
    _folder,
    'vault.xml',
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

  late final _watch = _root.watchOf<MatrixContent>(
    () => _root.stampOf(_folder),
    _read,
  );
  MatrixContent _read() {
    final snapshot = OdbSnapshot();
    final content = MatrixContent.readFrom(this, snapshot);
    snapshot.saveWith(_root.autosave, (write) => content._writeTo(this, write));
    content._live(snapshot.edited);
    return content;
  }
}

extension $MatrixTree on Matrix {
  MatrixContent getSync() => (this as $Matrix)._read();
  Future<MatrixContent> get() async => getSync();
  MatrixContent get value => (this as $Matrix)._watch.value;
  Stream<MatrixContent> get stream => (this as $Matrix)._watch.stream;
  OdbExists get isExists => (this as $Matrix)._exists;
  OdbFlag get isInitialized => (this as $Matrix)._slot.isInitialized;
  Stream<OdbSaveState> get saveState => (this as $Matrix)._root.autosave.states;
  Future<void> flush() => (this as $Matrix)._root.autosave.flush();
  Future<R> transaction<R>(Future<R> Function(Matrix tx) body) => (this as $Matrix)._root.transaction(() => body(this));
  Future<void> close() => (this as $Matrix)._slot.close();
  bool get isClosed => (this as $Matrix)._slot.isClosed;
  Future<bool> initialize({
    required String path,
    String? privateKey,
    OdbWriter? writer,
    OdbStorage storage = const OdbStorage.folder(),
    List<OdbMigration<MatrixContent>> migrations = const [],
  }) => (this as $Matrix)._slot.initialize(
    path: path,
    privateKey: privateKey,
    writer: writer,
    storage: storage,
    migrations: migrations,
    readContent: (snapshot) {
      final tree = this as $Matrix;
      final content = MatrixContent.readFrom(tree, snapshot);
      snapshot.collectWith((write) => content._writeTo(tree, write));
      return content;
    },
    sealing: (keys) => OdbTreeCrypto(keys, (this as $Matrix).treeSealedFiles),
  );
  OdbLayout get layout => const OdbLayout([
    OdbLayoutFile('crypto.xml', 'OdbCrypto', isOptional: true),
    OdbLayoutFile('values.xml', 'Values'),
    OdbLayoutFile('shapes.xml', 'Shapes'),
    OdbLayoutFile('vault.xml', 'Vault'),
  ]);
  Future<void> rotateKey({required String privateKey}) => OdbTreeCrypto(
    (this as $Matrix)._root.crypto,
    (this as $Matrix).treeSealedFiles,
  ).rotate(privateKey: privateKey);
  Future<int> resetKeys() => OdbTreeCrypto(
    (this as $Matrix)._root.crypto,
    (this as $Matrix).treeSealedFiles,
  ).reset();
  Future<void> create({
    required ValuesOf values,
    required ShapesOf shapes,
    required VaultOf vault,
  }) => createFiles((this as $Matrix)._root, (this as $Matrix)._folder, [
    OdbNewFile(this.values, values.toModel()),
    OdbNewFile(this.shapes, shapes.toModel()),
    OdbNewFile(this.vault, vault.toModel()),
  ]);
  List<String> check() => [
    for (final path in (this as $Matrix)._root.unknownFiles(
      layout,
      (this as $Matrix)._folder,
    ))
      '$path is read by no part of the tree.',
  ];
  Future<void> exportXml({required String path}) => exportFiles(
    (this as $Matrix).treeFiles(),
    from: (this as $Matrix)._root.folder,
    to: path,
  );
}

final class MatrixContent {
  MatrixContent() {
    registerContent(
      this,
      write: (tree, write) => _writeTo(tree as Matrix, write),
      live: _live,
    );
  }
  factory MatrixContent.readFrom(Matrix tree, OdbSnapshot snapshot) {
    final content = MatrixContent()
      ..values.setModel(snapshot.read(tree.values))
      ..shapes.setModel(snapshot.read(tree.shapes))
      ..vault.setModel(snapshot.read(tree.vault));
    return content;
  }
  final values = OdbFileContent<Values, ValuesOf>(
    Values(),
    (description) => description.toModel(),
  );
  final shapes = OdbFileContent<Shapes, ShapesOf>(
    Shapes(),
    (description) => description.toModel(),
  );
  final vault = OdbFileContent<Vault, VaultOf>(
    Vault(),
    (description) => description.toModel(),
  );
  void remove() => OdbFolders.remove(this);
  void _writeTo(Matrix tree, OdbTreeWrite write) {
    write
      ..file(tree.values, values.value)
      ..file(tree.shapes, shapes.value)
      ..file(tree.vault, vault.value);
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
