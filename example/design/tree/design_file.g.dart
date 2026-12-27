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

import '../models/canvas.dart';
import '../models/comment.dart';
import '../models/component.dart';
import '../models/document.dart';
import '../models/layer.dart';
import '../models/sharing.dart';
import '../models/styles.dart';
import 'design_file.dart';
import 'design_system.dart';
import 'page.dart';

final OdbModelType<Document> _$DocumentType = OdbModelType(
  className: 'Document',
  create: Document.new,
  fields: () => [
    OdbValueField<Document, String>(
      name: 'name',
      holderOf: (model) => model.name,
      codec: const OdbStringCodec(),
      isAttribute: true,
    ),
    OdbValueField<Document, DateTime>(
      name: 'createdAt',
      holderOf: (model) => model.createdAt,
      codec: const OdbDateTimeCodec(),
      isAttribute: true,
    ),
    OdbValueListField<Document, String>(
      name: 'pages',
      holderOf: (model) => model.pages,
      entryName: 'page',
      codec: const OdbStringCodec(),
    ),
  ],
  rootName: 'document',
);
Document readDocument(XmlElement element) => readXmlModel(type: _$DocumentType, element: element);

extension $DocumentOdb on Document {
  static OdbModelType<Document> get odbType => _$DocumentType;
  XmlElement toXml() => writeXmlModel(_$DocumentType, model: this);
}

final class DocumentOf {
  const DocumentOf({
    required this.name,
    required this.createdAt,
    this.pages = const [],
  });
  final String name;
  final DateTime createdAt;
  final List<String> pages;
  Document toModel() => Document()
    ..name.set(name)
    ..createdAt.set(createdAt)
    ..pages.setModels(pages);
}

extension $DocumentOfField on ObjectOdb<Document> {
  void set(DocumentOf entry) => setModel(entry.toModel());
}

extension $DocumentOfOptional on OptionalObjectOdb<Document> {
  void set(DocumentOf? entry) => setModel(entry?.toModel());
}

extension $DocumentOfList on ListOdb<Document> {
  void add(DocumentOf entry) => addModel(entry.toModel());
  void append(List<DocumentOf> entries) => appendModels([for (final entry in entries) entry.toModel()]);
  void insert({required int index, required DocumentOf entry}) => insertModel(index, model: entry.toModel());
  void set(Iterable<DocumentOf> entries) => setModels([for (final entry in entries) entry.toModel()]);
}

extension $DocumentOfMap<K> on MapOdb<K, Document> {
  void set(Map<K, DocumentOf> entries) => setModels({
    for (final entry in entries.entries) entry.key: entry.value.toModel(),
  });
}

extension $DocumentOfMapEntry<K> on MapOdbEntry<K, Document> {
  void set(DocumentOf entry) => setModel(entry.toModel());
}

final class $DocumentFields<R extends Object> {
  const $DocumentFields(this._path);
  final OdbPath<R, Document> _path;
  OdbStringColumn<R> get name => OdbStringColumn<R>(_path.field('name', holderOf: (model) => model.name));
  OdbSortedColumn<R, DateTime> get createdAt => OdbSortedColumn<R, DateTime>(
    _path.field('createdAt', holderOf: (model) => model.createdAt),
    compare: Comparable.compare,
  );
  OdbListColumn<R, String> get pages => OdbListColumn(_path.list('pages', holderOf: (model) => model.pages));
}

extension $DocumentQueries on FilesOdb<Document> {
  OdbQuery<Document, $DocumentFields<Document>> get query => queryWith($DocumentFields(OdbPath.of<Document>()));
  OdbQuery<Document, $DocumentFields<Document>> where(
    OdbCondition<Document> Function($DocumentFields<Document> fields) condition,
  ) => query.where(condition);
  OdbQuery<Document, $DocumentFields<Document>> orderBy(
    OdbOrder<Document> Function($DocumentFields<Document> fields) order,
  ) => query.orderBy(order);
}

final OdbModelType<Sharing> _$SharingType = OdbModelType(
  className: 'Sharing',
  create: Sharing.new,
  fields: () => [
    OdbValueField<Sharing, String>(
      name: 'link',
      holderOf: (model) => model.link,
      codec: const OdbStringCodec(),
      isSealed: true,
      isRequired: false,
    ),
    OdbValueMapField<Sharing, String, Role>(
      name: 'roles',
      holderOf: (model) => model.roles,
      keyCodec: const OdbStringCodec(),
      codec: const OdbEnumCodec<Role>(values: Role.values),
    ),
  ],
  rootName: 'sharing',
  isHoldingSealed: true,
);
Sharing readSharing(XmlElement element) => readXmlModel(type: _$SharingType, element: element);

extension $SharingOdb on Sharing {
  static OdbModelType<Sharing> get odbType => _$SharingType;
  XmlElement toXml() => writeXmlModel(_$SharingType, model: this);
  List<OdbSealedPlace> sealedPlaces([String path = 'sharing']) =>
      xmlSealedPlaces(_$SharingType, model: this, path: path);
}

final class SharingOf {
  const SharingOf({this.link, this.roles = const {}});
  final String? link;
  final Map<String, Role> roles;
  Sharing toModel() => Sharing()
    ..link.set(link)
    ..roles.setModels(roles);
}

extension $SharingOfField on ObjectOdb<Sharing> {
  void set(SharingOf entry) => setModel(entry.toModel());
}

extension $SharingOfOptional on OptionalObjectOdb<Sharing> {
  void set(SharingOf? entry) => setModel(entry?.toModel());
}

extension $SharingOfList on ListOdb<Sharing> {
  void add(SharingOf entry) => addModel(entry.toModel());
  void append(List<SharingOf> entries) => appendModels([for (final entry in entries) entry.toModel()]);
  void insert({required int index, required SharingOf entry}) => insertModel(index, model: entry.toModel());
  void set(Iterable<SharingOf> entries) => setModels([for (final entry in entries) entry.toModel()]);
}

extension $SharingOfMap<K> on MapOdb<K, Sharing> {
  void set(Map<K, SharingOf> entries) => setModels({
    for (final entry in entries.entries) entry.key: entry.value.toModel(),
  });
}

extension $SharingOfMapEntry<K> on MapOdbEntry<K, Sharing> {
  void set(SharingOf entry) => setModel(entry.toModel());
}

final class $SharingFields<R extends Object> {
  const $SharingFields(this._path);
  final OdbPath<R, Sharing> _path;
  OdbStringColumn<R> get link => OdbStringColumn<R>(_path.field('link', holderOf: (model) => model.link));
}

extension $SharingQueries on FilesOdb<Sharing> {
  OdbQuery<Sharing, $SharingFields<Sharing>> get query => queryWith($SharingFields(OdbPath.of<Sharing>()));
  OdbQuery<Sharing, $SharingFields<Sharing>> where(
    OdbCondition<Sharing> Function($SharingFields<Sharing> fields) condition,
  ) => query.where(condition);
  OdbQuery<Sharing, $SharingFields<Sharing>> orderBy(
    OdbOrder<Sharing> Function($SharingFields<Sharing> fields) order,
  ) => query.orderBy(order);
}

final OdbModelType<Styles> _$StylesType = OdbModelType(
  className: 'Styles',
  create: Styles.new,
  fields: () => [
    OdbModelMapField<Styles, String, ColorStyle>(
      name: 'colors',
      holderOf: (model) => model.colors,
      keyCodec: const OdbStringCodec(),
      kind: $ColorStyleOdb.odbType,
    ),
    OdbModelMapField<Styles, String, TextStyle>(
      name: 'texts',
      holderOf: (model) => model.texts,
      keyCodec: const OdbStringCodec(),
      kind: $TextStyleOdb.odbType,
    ),
  ],
  rootName: 'styles',
);
Styles readStyles(XmlElement element) => readXmlModel(type: _$StylesType, element: element);

extension $StylesOdb on Styles {
  static OdbModelType<Styles> get odbType => _$StylesType;
  XmlElement toXml() => writeXmlModel(_$StylesType, model: this);
}

final class StylesOf {
  const StylesOf({this.colors = const {}, this.texts = const {}});
  final Map<String, ColorStyleOf> colors;
  final Map<String, TextStyleOf> texts;
  Styles toModel() => Styles()
    ..colors.setModels({
      for (final entry in colors.entries) entry.key: entry.value.toModel(),
    })
    ..texts.setModels({
      for (final entry in texts.entries) entry.key: entry.value.toModel(),
    });
}

extension $StylesOfField on ObjectOdb<Styles> {
  void set(StylesOf entry) => setModel(entry.toModel());
}

extension $StylesOfOptional on OptionalObjectOdb<Styles> {
  void set(StylesOf? entry) => setModel(entry?.toModel());
}

extension $StylesOfList on ListOdb<Styles> {
  void add(StylesOf entry) => addModel(entry.toModel());
  void append(List<StylesOf> entries) => appendModels([for (final entry in entries) entry.toModel()]);
  void insert({required int index, required StylesOf entry}) => insertModel(index, model: entry.toModel());
  void set(Iterable<StylesOf> entries) => setModels([for (final entry in entries) entry.toModel()]);
}

extension $StylesOfMap<K> on MapOdb<K, Styles> {
  void set(Map<K, StylesOf> entries) => setModels({
    for (final entry in entries.entries) entry.key: entry.value.toModel(),
  });
}

extension $StylesOfMapEntry<K> on MapOdbEntry<K, Styles> {
  void set(StylesOf entry) => setModel(entry.toModel());
}

final class $StylesFields<R extends Object> {
  const $StylesFields(OdbPath<R, Styles> _);
}

extension $StylesQueries on FilesOdb<Styles> {
  OdbQuery<Styles, $StylesFields<Styles>> get query => queryWith($StylesFields(OdbPath.of<Styles>()));
  OdbQuery<Styles, $StylesFields<Styles>> where(
    OdbCondition<Styles> Function($StylesFields<Styles> fields) condition,
  ) => query.where(condition);
  OdbQuery<Styles, $StylesFields<Styles>> orderBy(
    OdbOrder<Styles> Function($StylesFields<Styles> fields) order,
  ) => query.orderBy(order);
}

final OdbModelType<ColorStyle> _$ColorStyleType = OdbModelType(
  className: 'ColorStyle',
  create: ColorStyle.new,
  fields: () => [
    OdbValueField<ColorStyle, String>(
      name: 'name',
      holderOf: (model) => model.name,
      codec: const OdbStringCodec(),
      isAttribute: true,
    ),
    OdbValueField<ColorStyle, String>(
      name: 'hex',
      holderOf: (model) => model.hex,
      codec: const OdbStringCodec(),
      isAttribute: true,
    ),
  ],
  rootName: 'colorStyle',
);
ColorStyle readColorStyle(XmlElement element) => readXmlModel(type: _$ColorStyleType, element: element);

extension $ColorStyleOdb on ColorStyle {
  static OdbModelType<ColorStyle> get odbType => _$ColorStyleType;
  XmlElement toXml() => writeXmlModel(_$ColorStyleType, model: this);
}

final class ColorStyleOf {
  const ColorStyleOf({required this.name, required this.hex});
  final String name;
  final String hex;
  ColorStyle toModel() => ColorStyle()
    ..name.set(name)
    ..hex.set(hex);
}

extension $ColorStyleOfField on ObjectOdb<ColorStyle> {
  void set(ColorStyleOf entry) => setModel(entry.toModel());
}

extension $ColorStyleOfOptional on OptionalObjectOdb<ColorStyle> {
  void set(ColorStyleOf? entry) => setModel(entry?.toModel());
}

extension $ColorStyleOfList on ListOdb<ColorStyle> {
  void add(ColorStyleOf entry) => addModel(entry.toModel());
  void append(List<ColorStyleOf> entries) => appendModels([for (final entry in entries) entry.toModel()]);
  void insert({required int index, required ColorStyleOf entry}) => insertModel(index, model: entry.toModel());
  void set(Iterable<ColorStyleOf> entries) => setModels([for (final entry in entries) entry.toModel()]);
}

extension $ColorStyleOfMap<K> on MapOdb<K, ColorStyle> {
  void set(Map<K, ColorStyleOf> entries) => setModels({
    for (final entry in entries.entries) entry.key: entry.value.toModel(),
  });
}

extension $ColorStyleOfMapEntry<K> on MapOdbEntry<K, ColorStyle> {
  void set(ColorStyleOf entry) => setModel(entry.toModel());
}

final class $ColorStyleFields<R extends Object> {
  const $ColorStyleFields(this._path);
  final OdbPath<R, ColorStyle> _path;
  OdbStringColumn<R> get name => OdbStringColumn<R>(_path.field('name', holderOf: (model) => model.name));
  OdbStringColumn<R> get hex => OdbStringColumn<R>(_path.field('hex', holderOf: (model) => model.hex));
}

extension $ColorStyleQueries on FilesOdb<ColorStyle> {
  OdbQuery<ColorStyle, $ColorStyleFields<ColorStyle>> get query =>
      queryWith($ColorStyleFields(OdbPath.of<ColorStyle>()));
  OdbQuery<ColorStyle, $ColorStyleFields<ColorStyle>> where(
    OdbCondition<ColorStyle> Function($ColorStyleFields<ColorStyle> fields) condition,
  ) => query.where(condition);
  OdbQuery<ColorStyle, $ColorStyleFields<ColorStyle>> orderBy(
    OdbOrder<ColorStyle> Function($ColorStyleFields<ColorStyle> fields) order,
  ) => query.orderBy(order);
}

final OdbModelType<TextStyle> _$TextStyleType = OdbModelType(
  className: 'TextStyle',
  create: TextStyle.new,
  fields: () => [
    OdbValueField<TextStyle, String>(
      name: 'name',
      holderOf: (model) => model.name,
      codec: const OdbStringCodec(),
      isAttribute: true,
    ),
    OdbValueField<TextStyle, String>(
      name: 'fontFamily',
      holderOf: (model) => model.fontFamily,
      codec: const OdbStringCodec(),
      isAttribute: true,
    ),
    OdbValueField<TextStyle, double>(
      name: 'fontSize',
      holderOf: (model) => model.fontSize,
      codec: const OdbDoubleCodec(),
      isAttribute: true,
    ),
    OdbValueField<TextStyle, int>(
      name: 'fontWeight',
      holderOf: (model) => model.fontWeight,
      codec: const OdbIntCodec(),
      isAttribute: true,
    ),
    OdbValueField<TextStyle, double>(
      name: 'lineHeight',
      holderOf: (model) => model.lineHeight,
      codec: const OdbDoubleCodec(),
      isAttribute: true,
      isRequired: false,
    ),
  ],
  rootName: 'textStyle',
);
TextStyle readTextStyle(XmlElement element) => readXmlModel(type: _$TextStyleType, element: element);

extension $TextStyleOdb on TextStyle {
  static OdbModelType<TextStyle> get odbType => _$TextStyleType;
  XmlElement toXml() => writeXmlModel(_$TextStyleType, model: this);
}

final class TextStyleOf {
  const TextStyleOf({
    required this.name,
    required this.fontFamily,
    required this.fontSize,
    required this.fontWeight,
    this.lineHeight,
  });
  final String name;
  final String fontFamily;
  final double fontSize;
  final int fontWeight;
  final double? lineHeight;
  TextStyle toModel() => TextStyle()
    ..name.set(name)
    ..fontFamily.set(fontFamily)
    ..fontSize.set(fontSize)
    ..fontWeight.set(fontWeight)
    ..lineHeight.set(lineHeight);
}

extension $TextStyleOfField on ObjectOdb<TextStyle> {
  void set(TextStyleOf entry) => setModel(entry.toModel());
}

extension $TextStyleOfOptional on OptionalObjectOdb<TextStyle> {
  void set(TextStyleOf? entry) => setModel(entry?.toModel());
}

extension $TextStyleOfList on ListOdb<TextStyle> {
  void add(TextStyleOf entry) => addModel(entry.toModel());
  void append(List<TextStyleOf> entries) => appendModels([for (final entry in entries) entry.toModel()]);
  void insert({required int index, required TextStyleOf entry}) => insertModel(index, model: entry.toModel());
  void set(Iterable<TextStyleOf> entries) => setModels([for (final entry in entries) entry.toModel()]);
}

extension $TextStyleOfMap<K> on MapOdb<K, TextStyle> {
  void set(Map<K, TextStyleOf> entries) => setModels({
    for (final entry in entries.entries) entry.key: entry.value.toModel(),
  });
}

extension $TextStyleOfMapEntry<K> on MapOdbEntry<K, TextStyle> {
  void set(TextStyleOf entry) => setModel(entry.toModel());
}

final class $TextStyleFields<R extends Object> {
  const $TextStyleFields(this._path);
  final OdbPath<R, TextStyle> _path;
  OdbStringColumn<R> get name => OdbStringColumn<R>(_path.field('name', holderOf: (model) => model.name));
  OdbStringColumn<R> get fontFamily => OdbStringColumn<R>(
    _path.field('fontFamily', holderOf: (model) => model.fontFamily),
  );
  OdbSortedColumn<R, double> get fontSize => OdbSortedColumn<R, double>(
    _path.field('fontSize', holderOf: (model) => model.fontSize),
    compare: Comparable.compare,
  );
  OdbSortedColumn<R, int> get fontWeight => OdbSortedColumn<R, int>(
    _path.field('fontWeight', holderOf: (model) => model.fontWeight),
    compare: Comparable.compare,
  );
  OdbSortedColumn<R, double> get lineHeight => OdbSortedColumn<R, double>(
    _path.field('lineHeight', holderOf: (model) => model.lineHeight),
    compare: Comparable.compare,
  );
}

extension $TextStyleQueries on FilesOdb<TextStyle> {
  OdbQuery<TextStyle, $TextStyleFields<TextStyle>> get query => queryWith($TextStyleFields(OdbPath.of<TextStyle>()));
  OdbQuery<TextStyle, $TextStyleFields<TextStyle>> where(
    OdbCondition<TextStyle> Function($TextStyleFields<TextStyle> fields) condition,
  ) => query.where(condition);
  OdbQuery<TextStyle, $TextStyleFields<TextStyle>> orderBy(
    OdbOrder<TextStyle> Function($TextStyleFields<TextStyle> fields) order,
  ) => query.orderBy(order);
}

final OdbModelType<Component> _$ComponentType = OdbModelType(
  className: 'Component',
  create: Component.new,
  fields: () => [
    OdbValueField<Component, String>(
      name: 'name',
      holderOf: (model) => model.name,
      codec: const OdbStringCodec(),
      isAttribute: true,
    ),
    OdbValueField<Component, String>(
      name: 'description',
      holderOf: (model) => model.description,
      codec: const OdbStringCodec(),
      isRequired: false,
    ),
    OdbObjectField<Component, Layer>(
      name: 'root',
      holderOf: (model) => model.root,
      kind: $LayerOdb.odbType,
    ),
  ],
  rootName: 'component',
);
Component readComponent(XmlElement element) => readXmlModel(type: _$ComponentType, element: element);

extension $ComponentOdb on Component {
  static OdbModelType<Component> get odbType => _$ComponentType;
  XmlElement toXml() => writeXmlModel(_$ComponentType, model: this);
}

final class ComponentOf {
  const ComponentOf({required this.name, required this.root, this.description});
  final String name;
  final String? description;
  final LayerOf root;
  Component toModel() => Component()
    ..name.set(name)
    ..description.set(description)
    ..root.setModel(root.toModel());
}

extension $ComponentOfField on ObjectOdb<Component> {
  void set(ComponentOf entry) => setModel(entry.toModel());
}

extension $ComponentOfOptional on OptionalObjectOdb<Component> {
  void set(ComponentOf? entry) => setModel(entry?.toModel());
}

extension $ComponentOfList on ListOdb<Component> {
  void add(ComponentOf entry) => addModel(entry.toModel());
  void append(List<ComponentOf> entries) => appendModels([for (final entry in entries) entry.toModel()]);
  void insert({required int index, required ComponentOf entry}) => insertModel(index, model: entry.toModel());
  void set(Iterable<ComponentOf> entries) => setModels([for (final entry in entries) entry.toModel()]);
}

extension $ComponentOfMap<K> on MapOdb<K, Component> {
  void set(Map<K, ComponentOf> entries) => setModels({
    for (final entry in entries.entries) entry.key: entry.value.toModel(),
  });
}

extension $ComponentOfMapEntry<K> on MapOdbEntry<K, Component> {
  void set(ComponentOf entry) => setModel(entry.toModel());
}

final class $ComponentFields<R extends Object> {
  const $ComponentFields(this._path);
  final OdbPath<R, Component> _path;
  OdbStringColumn<R> get name => OdbStringColumn<R>(_path.field('name', holderOf: (model) => model.name));
  OdbStringColumn<R> get description => OdbStringColumn<R>(
    _path.field('description', holderOf: (model) => model.description),
  );
  $LayerFields<R> get root => $LayerFields(_path.field('root', holderOf: (model) => model.root));
}

extension $ComponentQueries on FilesOdb<Component> {
  OdbQuery<Component, $ComponentFields<Component>> get query => queryWith($ComponentFields(OdbPath.of<Component>()));
  OdbQuery<Component, $ComponentFields<Component>> where(
    OdbCondition<Component> Function($ComponentFields<Component> fields) condition,
  ) => query.where(condition);
  OdbQuery<Component, $ComponentFields<Component>> orderBy(
    OdbOrder<Component> Function($ComponentFields<Component> fields) order,
  ) => query.orderBy(order);
}

final OdbModelType<Layer> _$LayerType = OdbModelType(
  className: 'Layer',
  create: Layer.new,
  fields: () => [
    OdbValueField<Layer, String>(
      name: 'id',
      holderOf: (model) => model.id,
      codec: const OdbStringCodec(),
      isAttribute: true,
    ),
    OdbValueField<Layer, String>(
      name: 'name',
      holderOf: (model) => model.name,
      codec: const OdbStringCodec(),
      isAttribute: true,
    ),
    OdbValueField<Layer, LayerKind>(
      name: 'kind',
      holderOf: (model) => model.kind,
      codec: const OdbEnumCodec<LayerKind>(values: LayerKind.values),
      isAttribute: true,
    ),
    OdbValueField<Layer, double>(
      name: 'x',
      holderOf: (model) => model.x,
      codec: const OdbDoubleCodec(),
      isAttribute: true,
    ),
    OdbValueField<Layer, double>(
      name: 'y',
      holderOf: (model) => model.y,
      codec: const OdbDoubleCodec(),
      isAttribute: true,
    ),
    OdbValueField<Layer, double>(
      name: 'width',
      holderOf: (model) => model.width,
      codec: const OdbDoubleCodec(),
      isAttribute: true,
    ),
    OdbValueField<Layer, double>(
      name: 'height',
      holderOf: (model) => model.height,
      codec: const OdbDoubleCodec(),
      isAttribute: true,
    ),
    OdbValueField<Layer, double>(
      name: 'rotation',
      holderOf: (model) => model.rotation,
      codec: const OdbDoubleCodec(),
      isAttribute: true,
      isRequired: false,
    ),
    OdbValueField<Layer, double>(
      name: 'opacity',
      holderOf: (model) => model.opacity,
      codec: const OdbDoubleCodec(),
      isAttribute: true,
      isRequired: false,
    ),
    OdbValueField<Layer, bool>(
      name: 'hidden',
      holderOf: (model) => model.hidden,
      codec: const OdbBoolCodec(),
      isAttribute: true,
      isRequired: false,
    ),
    OdbValueField<Layer, bool>(
      name: 'locked',
      holderOf: (model) => model.locked,
      codec: const OdbBoolCodec(),
      isAttribute: true,
      isRequired: false,
    ),
    OdbValueField<Layer, String>(
      name: 'component',
      holderOf: (model) => model.component,
      codec: const OdbStringCodec(),
      isAttribute: true,
      isRequired: false,
    ),
    OdbModelListField<Layer, Fill>(
      name: 'fills',
      holderOf: (model) => model.fills,
      entryName: 'fill',
      kind: $FillOdb.odbType,
    ),
    OdbObjectField<Layer, Stroke>(
      name: 'stroke',
      holderOf: (model) => model.stroke,
      kind: $StrokeOdb.odbType,
      isRequired: false,
    ),
    OdbObjectField<Layer, TextContent>(
      name: 'text',
      holderOf: (model) => model.text,
      kind: $TextContentOdb.odbType,
      isRequired: false,
    ),
    OdbObjectField<Layer, AutoLayout>(
      name: 'layout',
      holderOf: (model) => model.layout,
      kind: $AutoLayoutOdb.odbType,
      isRequired: false,
    ),
    OdbModelListField<Layer, Layer>(
      name: 'children',
      holderOf: (model) => model.children,
      entryName: 'layer',
      kind: $LayerOdb.odbType,
    ),
  ],
  rootName: 'layer',
);
Layer readLayer(XmlElement element) => readXmlModel(type: _$LayerType, element: element);

extension $LayerOdb on Layer {
  static OdbModelType<Layer> get odbType => _$LayerType;
  XmlElement toXml() => writeXmlModel(_$LayerType, model: this);
}

final class LayerOf {
  const LayerOf({
    required this.id,
    required this.name,
    required this.kind,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    this.rotation,
    this.opacity,
    this.hidden,
    this.locked,
    this.component,
    this.fills = const [],
    this.stroke,
    this.text,
    this.layout,
    this.children = const [],
  });
  final String id;
  final String name;
  final LayerKind kind;
  final double x;
  final double y;
  final double width;
  final double height;
  final double? rotation;
  final double? opacity;
  final bool? hidden;
  final bool? locked;
  final String? component;
  final List<FillOf> fills;
  final StrokeOf? stroke;
  final TextContentOf? text;
  final AutoLayoutOf? layout;
  final List<LayerOf> children;
  Layer toModel() => Layer()
    ..id.set(id)
    ..name.set(name)
    ..kind.set(kind)
    ..x.set(x)
    ..y.set(y)
    ..width.set(width)
    ..height.set(height)
    ..rotation.set(rotation)
    ..opacity.set(opacity)
    ..hidden.set(hidden)
    ..locked.set(locked)
    ..component.set(component)
    ..fills.setModels([for (final entry in fills) entry.toModel()])
    ..stroke.setModel(stroke?.toModel())
    ..text.setModel(text?.toModel())
    ..layout.setModel(layout?.toModel())
    ..children.setModels([for (final entry in children) entry.toModel()]);
}

extension $LayerOfField on ObjectOdb<Layer> {
  void set(LayerOf entry) => setModel(entry.toModel());
}

extension $LayerOfOptional on OptionalObjectOdb<Layer> {
  void set(LayerOf? entry) => setModel(entry?.toModel());
}

extension $LayerOfList on ListOdb<Layer> {
  void add(LayerOf entry) => addModel(entry.toModel());
  void append(List<LayerOf> entries) => appendModels([for (final entry in entries) entry.toModel()]);
  void insert({required int index, required LayerOf entry}) => insertModel(index, model: entry.toModel());
  void set(Iterable<LayerOf> entries) => setModels([for (final entry in entries) entry.toModel()]);
}

extension $LayerOfMap<K> on MapOdb<K, Layer> {
  void set(Map<K, LayerOf> entries) => setModels({
    for (final entry in entries.entries) entry.key: entry.value.toModel(),
  });
}

extension $LayerOfMapEntry<K> on MapOdbEntry<K, Layer> {
  void set(LayerOf entry) => setModel(entry.toModel());
}

final class $LayerFields<R extends Object> {
  const $LayerFields(this._path);
  final OdbPath<R, Layer> _path;
  OdbStringColumn<R> get id => OdbStringColumn<R>(_path.field('id', holderOf: (model) => model.id));
  OdbStringColumn<R> get name => OdbStringColumn<R>(_path.field('name', holderOf: (model) => model.name));
  OdbEnumColumn<R, LayerKind> get kind => OdbEnumColumn<R, LayerKind>(
    _path.field('kind', holderOf: (model) => model.kind),
  );
  OdbSortedColumn<R, double> get x => OdbSortedColumn<R, double>(
    _path.field('x', holderOf: (model) => model.x),
    compare: Comparable.compare,
  );
  OdbSortedColumn<R, double> get y => OdbSortedColumn<R, double>(
    _path.field('y', holderOf: (model) => model.y),
    compare: Comparable.compare,
  );
  OdbSortedColumn<R, double> get width => OdbSortedColumn<R, double>(
    _path.field('width', holderOf: (model) => model.width),
    compare: Comparable.compare,
  );
  OdbSortedColumn<R, double> get height => OdbSortedColumn<R, double>(
    _path.field('height', holderOf: (model) => model.height),
    compare: Comparable.compare,
  );
  OdbSortedColumn<R, double> get rotation => OdbSortedColumn<R, double>(
    _path.field('rotation', holderOf: (model) => model.rotation),
    compare: Comparable.compare,
  );
  OdbSortedColumn<R, double> get opacity => OdbSortedColumn<R, double>(
    _path.field('opacity', holderOf: (model) => model.opacity),
    compare: Comparable.compare,
  );
  OdbBoolColumn<R> get hidden => OdbBoolColumn<R>(
    _path.field('hidden', holderOf: (model) => model.hidden),
  );
  OdbBoolColumn<R> get locked => OdbBoolColumn<R>(
    _path.field('locked', holderOf: (model) => model.locked),
  );
  OdbStringColumn<R> get component => OdbStringColumn<R>(
    _path.field('component', holderOf: (model) => model.component),
  );
  $StrokeFields<R> get stroke => $StrokeFields(_path.field('stroke', holderOf: (model) => model.stroke));
  $TextContentFields<R> get text => $TextContentFields(_path.field('text', holderOf: (model) => model.text));
  $AutoLayoutFields<R> get layout => $AutoLayoutFields(
    _path.field('layout', holderOf: (model) => model.layout),
  );
}

extension $LayerQueries on FilesOdb<Layer> {
  OdbQuery<Layer, $LayerFields<Layer>> get query => queryWith($LayerFields(OdbPath.of<Layer>()));
  OdbQuery<Layer, $LayerFields<Layer>> where(
    OdbCondition<Layer> Function($LayerFields<Layer> fields) condition,
  ) => query.where(condition);
  OdbQuery<Layer, $LayerFields<Layer>> orderBy(
    OdbOrder<Layer> Function($LayerFields<Layer> fields) order,
  ) => query.orderBy(order);
}

final OdbModelType<Fill> _$FillType = OdbModelType(
  className: 'Fill',
  create: Fill.new,
  fields: () => [
    OdbValueField<Fill, FillKind>(
      name: 'kind',
      holderOf: (model) => model.kind,
      codec: const OdbEnumCodec<FillKind>(values: FillKind.values),
      isAttribute: true,
    ),
    OdbValueField<Fill, String>(
      name: 'color',
      holderOf: (model) => model.color,
      codec: const OdbStringCodec(),
      isAttribute: true,
      isRequired: false,
    ),
    OdbValueField<Fill, String>(
      name: 'style',
      holderOf: (model) => model.style,
      codec: const OdbStringCodec(),
      isAttribute: true,
      isRequired: false,
    ),
    OdbValueField<Fill, double>(
      name: 'opacity',
      holderOf: (model) => model.opacity,
      codec: const OdbDoubleCodec(),
      isAttribute: true,
      isRequired: false,
    ),
    OdbValueField<Fill, OdbAsset>(
      name: 'image',
      holderOf: (model) => model.image,
      codec: const OdbAssetCodec(),
      isRequired: false,
    ),
  ],
  rootName: 'fill',
);
Fill readFill(XmlElement element) => readXmlModel(type: _$FillType, element: element);

extension $FillOdb on Fill {
  static OdbModelType<Fill> get odbType => _$FillType;
  XmlElement toXml() => writeXmlModel(_$FillType, model: this);
}

final class FillOf {
  const FillOf({
    required this.kind,
    this.color,
    this.style,
    this.opacity,
    this.image,
  });
  final FillKind kind;
  final String? color;
  final String? style;
  final double? opacity;
  final OdbAsset? image;
  Fill toModel() => Fill()
    ..kind.set(kind)
    ..color.set(color)
    ..style.set(style)
    ..opacity.set(opacity)
    ..image.set(image);
}

extension $FillOfField on ObjectOdb<Fill> {
  void set(FillOf entry) => setModel(entry.toModel());
}

extension $FillOfOptional on OptionalObjectOdb<Fill> {
  void set(FillOf? entry) => setModel(entry?.toModel());
}

extension $FillOfList on ListOdb<Fill> {
  void add(FillOf entry) => addModel(entry.toModel());
  void append(List<FillOf> entries) => appendModels([for (final entry in entries) entry.toModel()]);
  void insert({required int index, required FillOf entry}) => insertModel(index, model: entry.toModel());
  void set(Iterable<FillOf> entries) => setModels([for (final entry in entries) entry.toModel()]);
}

extension $FillOfMap<K> on MapOdb<K, Fill> {
  void set(Map<K, FillOf> entries) => setModels({
    for (final entry in entries.entries) entry.key: entry.value.toModel(),
  });
}

extension $FillOfMapEntry<K> on MapOdbEntry<K, Fill> {
  void set(FillOf entry) => setModel(entry.toModel());
}

final class $FillFields<R extends Object> {
  const $FillFields(this._path);
  final OdbPath<R, Fill> _path;
  OdbEnumColumn<R, FillKind> get kind => OdbEnumColumn<R, FillKind>(
    _path.field('kind', holderOf: (model) => model.kind),
  );
  OdbStringColumn<R> get color => OdbStringColumn<R>(
    _path.field('color', holderOf: (model) => model.color),
  );
  OdbStringColumn<R> get style => OdbStringColumn<R>(
    _path.field('style', holderOf: (model) => model.style),
  );
  OdbSortedColumn<R, double> get opacity => OdbSortedColumn<R, double>(
    _path.field('opacity', holderOf: (model) => model.opacity),
    compare: Comparable.compare,
  );
}

extension $FillQueries on FilesOdb<Fill> {
  OdbQuery<Fill, $FillFields<Fill>> get query => queryWith($FillFields(OdbPath.of<Fill>()));
  OdbQuery<Fill, $FillFields<Fill>> where(
    OdbCondition<Fill> Function($FillFields<Fill> fields) condition,
  ) => query.where(condition);
  OdbQuery<Fill, $FillFields<Fill>> orderBy(
    OdbOrder<Fill> Function($FillFields<Fill> fields) order,
  ) => query.orderBy(order);
}

final OdbModelType<Stroke> _$StrokeType = OdbModelType(
  className: 'Stroke',
  create: Stroke.new,
  fields: () => [
    OdbValueField<Stroke, String>(
      name: 'color',
      holderOf: (model) => model.color,
      codec: const OdbStringCodec(),
      isAttribute: true,
    ),
    OdbValueField<Stroke, double>(
      name: 'weight',
      holderOf: (model) => model.weight,
      codec: const OdbDoubleCodec(),
      isAttribute: true,
    ),
  ],
  rootName: 'stroke',
);
Stroke readStroke(XmlElement element) => readXmlModel(type: _$StrokeType, element: element);

extension $StrokeOdb on Stroke {
  static OdbModelType<Stroke> get odbType => _$StrokeType;
  XmlElement toXml() => writeXmlModel(_$StrokeType, model: this);
}

final class StrokeOf {
  const StrokeOf({required this.color, required this.weight});
  final String color;
  final double weight;
  Stroke toModel() => Stroke()
    ..color.set(color)
    ..weight.set(weight);
}

extension $StrokeOfField on ObjectOdb<Stroke> {
  void set(StrokeOf entry) => setModel(entry.toModel());
}

extension $StrokeOfOptional on OptionalObjectOdb<Stroke> {
  void set(StrokeOf? entry) => setModel(entry?.toModel());
}

extension $StrokeOfList on ListOdb<Stroke> {
  void add(StrokeOf entry) => addModel(entry.toModel());
  void append(List<StrokeOf> entries) => appendModels([for (final entry in entries) entry.toModel()]);
  void insert({required int index, required StrokeOf entry}) => insertModel(index, model: entry.toModel());
  void set(Iterable<StrokeOf> entries) => setModels([for (final entry in entries) entry.toModel()]);
}

extension $StrokeOfMap<K> on MapOdb<K, Stroke> {
  void set(Map<K, StrokeOf> entries) => setModels({
    for (final entry in entries.entries) entry.key: entry.value.toModel(),
  });
}

extension $StrokeOfMapEntry<K> on MapOdbEntry<K, Stroke> {
  void set(StrokeOf entry) => setModel(entry.toModel());
}

final class $StrokeFields<R extends Object> {
  const $StrokeFields(this._path);
  final OdbPath<R, Stroke> _path;
  OdbStringColumn<R> get color => OdbStringColumn<R>(
    _path.field('color', holderOf: (model) => model.color),
  );
  OdbSortedColumn<R, double> get weight => OdbSortedColumn<R, double>(
    _path.field('weight', holderOf: (model) => model.weight),
    compare: Comparable.compare,
  );
}

extension $StrokeQueries on FilesOdb<Stroke> {
  OdbQuery<Stroke, $StrokeFields<Stroke>> get query => queryWith($StrokeFields(OdbPath.of<Stroke>()));
  OdbQuery<Stroke, $StrokeFields<Stroke>> where(
    OdbCondition<Stroke> Function($StrokeFields<Stroke> fields) condition,
  ) => query.where(condition);
  OdbQuery<Stroke, $StrokeFields<Stroke>> orderBy(
    OdbOrder<Stroke> Function($StrokeFields<Stroke> fields) order,
  ) => query.orderBy(order);
}

final OdbModelType<TextContent> _$TextContentType = OdbModelType(
  className: 'TextContent',
  create: TextContent.new,
  fields: () => [
    OdbValueField<TextContent, String>(
      name: 'characters',
      holderOf: (model) => model.characters,
      codec: const OdbStringCodec(),
    ),
    OdbValueField<TextContent, String>(
      name: 'style',
      holderOf: (model) => model.style,
      codec: const OdbStringCodec(),
      isAttribute: true,
      isRequired: false,
    ),
    OdbValueField<TextContent, String>(
      name: 'fontFamily',
      holderOf: (model) => model.fontFamily,
      codec: const OdbStringCodec(),
      isAttribute: true,
      isRequired: false,
    ),
    OdbValueField<TextContent, double>(
      name: 'fontSize',
      holderOf: (model) => model.fontSize,
      codec: const OdbDoubleCodec(),
      isAttribute: true,
      isRequired: false,
    ),
  ],
  rootName: 'textContent',
);
TextContent readTextContent(XmlElement element) => readXmlModel(type: _$TextContentType, element: element);

extension $TextContentOdb on TextContent {
  static OdbModelType<TextContent> get odbType => _$TextContentType;
  XmlElement toXml() => writeXmlModel(_$TextContentType, model: this);
}

final class TextContentOf {
  const TextContentOf({
    required this.characters,
    this.style,
    this.fontFamily,
    this.fontSize,
  });
  final String characters;
  final String? style;
  final String? fontFamily;
  final double? fontSize;
  TextContent toModel() => TextContent()
    ..characters.set(characters)
    ..style.set(style)
    ..fontFamily.set(fontFamily)
    ..fontSize.set(fontSize);
}

extension $TextContentOfField on ObjectOdb<TextContent> {
  void set(TextContentOf entry) => setModel(entry.toModel());
}

extension $TextContentOfOptional on OptionalObjectOdb<TextContent> {
  void set(TextContentOf? entry) => setModel(entry?.toModel());
}

extension $TextContentOfList on ListOdb<TextContent> {
  void add(TextContentOf entry) => addModel(entry.toModel());
  void append(List<TextContentOf> entries) => appendModels([for (final entry in entries) entry.toModel()]);
  void insert({required int index, required TextContentOf entry}) => insertModel(index, model: entry.toModel());
  void set(Iterable<TextContentOf> entries) => setModels([for (final entry in entries) entry.toModel()]);
}

extension $TextContentOfMap<K> on MapOdb<K, TextContent> {
  void set(Map<K, TextContentOf> entries) => setModels({
    for (final entry in entries.entries) entry.key: entry.value.toModel(),
  });
}

extension $TextContentOfMapEntry<K> on MapOdbEntry<K, TextContent> {
  void set(TextContentOf entry) => setModel(entry.toModel());
}

final class $TextContentFields<R extends Object> {
  const $TextContentFields(this._path);
  final OdbPath<R, TextContent> _path;
  OdbStringColumn<R> get characters => OdbStringColumn<R>(
    _path.field('characters', holderOf: (model) => model.characters),
  );
  OdbStringColumn<R> get style => OdbStringColumn<R>(
    _path.field('style', holderOf: (model) => model.style),
  );
  OdbStringColumn<R> get fontFamily => OdbStringColumn<R>(
    _path.field('fontFamily', holderOf: (model) => model.fontFamily),
  );
  OdbSortedColumn<R, double> get fontSize => OdbSortedColumn<R, double>(
    _path.field('fontSize', holderOf: (model) => model.fontSize),
    compare: Comparable.compare,
  );
}

extension $TextContentQueries on FilesOdb<TextContent> {
  OdbQuery<TextContent, $TextContentFields<TextContent>> get query =>
      queryWith($TextContentFields(OdbPath.of<TextContent>()));
  OdbQuery<TextContent, $TextContentFields<TextContent>> where(
    OdbCondition<TextContent> Function($TextContentFields<TextContent> fields) condition,
  ) => query.where(condition);
  OdbQuery<TextContent, $TextContentFields<TextContent>> orderBy(
    OdbOrder<TextContent> Function($TextContentFields<TextContent> fields) order,
  ) => query.orderBy(order);
}

final OdbModelType<AutoLayout> _$AutoLayoutType = OdbModelType(
  className: 'AutoLayout',
  create: AutoLayout.new,
  fields: () => [
    OdbValueField<AutoLayout, LayoutDirection>(
      name: 'direction',
      holderOf: (model) => model.direction,
      codec: const OdbEnumCodec<LayoutDirection>(
        values: LayoutDirection.values,
      ),
      isAttribute: true,
    ),
    OdbValueField<AutoLayout, double>(
      name: 'gap',
      holderOf: (model) => model.gap,
      codec: const OdbDoubleCodec(),
      isAttribute: true,
    ),
    OdbValueField<AutoLayout, double>(
      name: 'padding',
      holderOf: (model) => model.padding,
      codec: const OdbDoubleCodec(),
      isAttribute: true,
    ),
  ],
  rootName: 'autoLayout',
);
AutoLayout readAutoLayout(XmlElement element) => readXmlModel(type: _$AutoLayoutType, element: element);

extension $AutoLayoutOdb on AutoLayout {
  static OdbModelType<AutoLayout> get odbType => _$AutoLayoutType;
  XmlElement toXml() => writeXmlModel(_$AutoLayoutType, model: this);
}

final class AutoLayoutOf {
  const AutoLayoutOf({
    required this.direction,
    required this.gap,
    required this.padding,
  });
  final LayoutDirection direction;
  final double gap;
  final double padding;
  AutoLayout toModel() => AutoLayout()
    ..direction.set(direction)
    ..gap.set(gap)
    ..padding.set(padding);
}

extension $AutoLayoutOfField on ObjectOdb<AutoLayout> {
  void set(AutoLayoutOf entry) => setModel(entry.toModel());
}

extension $AutoLayoutOfOptional on OptionalObjectOdb<AutoLayout> {
  void set(AutoLayoutOf? entry) => setModel(entry?.toModel());
}

extension $AutoLayoutOfList on ListOdb<AutoLayout> {
  void add(AutoLayoutOf entry) => addModel(entry.toModel());
  void append(List<AutoLayoutOf> entries) => appendModels([for (final entry in entries) entry.toModel()]);
  void insert({required int index, required AutoLayoutOf entry}) => insertModel(index, model: entry.toModel());
  void set(Iterable<AutoLayoutOf> entries) => setModels([for (final entry in entries) entry.toModel()]);
}

extension $AutoLayoutOfMap<K> on MapOdb<K, AutoLayout> {
  void set(Map<K, AutoLayoutOf> entries) => setModels({
    for (final entry in entries.entries) entry.key: entry.value.toModel(),
  });
}

extension $AutoLayoutOfMapEntry<K> on MapOdbEntry<K, AutoLayout> {
  void set(AutoLayoutOf entry) => setModel(entry.toModel());
}

final class $AutoLayoutFields<R extends Object> {
  const $AutoLayoutFields(this._path);
  final OdbPath<R, AutoLayout> _path;
  OdbEnumColumn<R, LayoutDirection> get direction => OdbEnumColumn<R, LayoutDirection>(
    _path.field('direction', holderOf: (model) => model.direction),
  );
  OdbSortedColumn<R, double> get gap => OdbSortedColumn<R, double>(
    _path.field('gap', holderOf: (model) => model.gap),
    compare: Comparable.compare,
  );
  OdbSortedColumn<R, double> get padding => OdbSortedColumn<R, double>(
    _path.field('padding', holderOf: (model) => model.padding),
    compare: Comparable.compare,
  );
}

extension $AutoLayoutQueries on FilesOdb<AutoLayout> {
  OdbQuery<AutoLayout, $AutoLayoutFields<AutoLayout>> get query =>
      queryWith($AutoLayoutFields(OdbPath.of<AutoLayout>()));
  OdbQuery<AutoLayout, $AutoLayoutFields<AutoLayout>> where(
    OdbCondition<AutoLayout> Function($AutoLayoutFields<AutoLayout> fields) condition,
  ) => query.where(condition);
  OdbQuery<AutoLayout, $AutoLayoutFields<AutoLayout>> orderBy(
    OdbOrder<AutoLayout> Function($AutoLayoutFields<AutoLayout> fields) order,
  ) => query.orderBy(order);
}

final OdbModelType<Canvas> _$CanvasType = OdbModelType(
  className: 'Canvas',
  create: Canvas.new,
  fields: () => [
    OdbValueField<Canvas, String>(
      name: 'background',
      holderOf: (model) => model.background,
      codec: const OdbStringCodec(),
      isAttribute: true,
    ),
    OdbModelListField<Canvas, Layer>(
      name: 'layers',
      holderOf: (model) => model.layers,
      entryName: 'layer',
      kind: $LayerOdb.odbType,
    ),
  ],
  rootName: 'canvas',
);
Canvas readCanvas(XmlElement element) => readXmlModel(type: _$CanvasType, element: element);

extension $CanvasOdb on Canvas {
  static OdbModelType<Canvas> get odbType => _$CanvasType;
  XmlElement toXml() => writeXmlModel(_$CanvasType, model: this);
}

final class CanvasOf {
  const CanvasOf({required this.background, this.layers = const []});
  final String background;
  final List<LayerOf> layers;
  Canvas toModel() => Canvas()
    ..background.set(background)
    ..layers.setModels([for (final entry in layers) entry.toModel()]);
}

extension $CanvasOfField on ObjectOdb<Canvas> {
  void set(CanvasOf entry) => setModel(entry.toModel());
}

extension $CanvasOfOptional on OptionalObjectOdb<Canvas> {
  void set(CanvasOf? entry) => setModel(entry?.toModel());
}

extension $CanvasOfList on ListOdb<Canvas> {
  void add(CanvasOf entry) => addModel(entry.toModel());
  void append(List<CanvasOf> entries) => appendModels([for (final entry in entries) entry.toModel()]);
  void insert({required int index, required CanvasOf entry}) => insertModel(index, model: entry.toModel());
  void set(Iterable<CanvasOf> entries) => setModels([for (final entry in entries) entry.toModel()]);
}

extension $CanvasOfMap<K> on MapOdb<K, Canvas> {
  void set(Map<K, CanvasOf> entries) => setModels({
    for (final entry in entries.entries) entry.key: entry.value.toModel(),
  });
}

extension $CanvasOfMapEntry<K> on MapOdbEntry<K, Canvas> {
  void set(CanvasOf entry) => setModel(entry.toModel());
}

final class $CanvasFields<R extends Object> {
  const $CanvasFields(this._path);
  final OdbPath<R, Canvas> _path;
  OdbStringColumn<R> get background => OdbStringColumn<R>(
    _path.field('background', holderOf: (model) => model.background),
  );
}

extension $CanvasQueries on FilesOdb<Canvas> {
  OdbQuery<Canvas, $CanvasFields<Canvas>> get query => queryWith($CanvasFields(OdbPath.of<Canvas>()));
  OdbQuery<Canvas, $CanvasFields<Canvas>> where(
    OdbCondition<Canvas> Function($CanvasFields<Canvas> fields) condition,
  ) => query.where(condition);
  OdbQuery<Canvas, $CanvasFields<Canvas>> orderBy(
    OdbOrder<Canvas> Function($CanvasFields<Canvas> fields) order,
  ) => query.orderBy(order);
}

final OdbModelType<Comment> _$CommentType = OdbModelType(
  className: 'Comment',
  create: Comment.new,
  fields: () => [
    OdbValueField<Comment, String>(
      name: 'author',
      holderOf: (model) => model.author,
      codec: const OdbStringCodec(),
      isAttribute: true,
    ),
    OdbValueField<Comment, DateTime>(
      name: 'at',
      holderOf: (model) => model.at,
      codec: const OdbDateTimeCodec(),
      isAttribute: true,
    ),
    OdbValueField<Comment, double>(
      name: 'x',
      holderOf: (model) => model.x,
      codec: const OdbDoubleCodec(),
      isAttribute: true,
    ),
    OdbValueField<Comment, double>(
      name: 'y',
      holderOf: (model) => model.y,
      codec: const OdbDoubleCodec(),
      isAttribute: true,
    ),
    OdbValueField<Comment, String>(
      name: 'layer',
      holderOf: (model) => model.layer,
      codec: const OdbStringCodec(),
      isAttribute: true,
      isRequired: false,
    ),
    OdbValueField<Comment, bool>(
      name: 'resolved',
      holderOf: (model) => model.resolved,
      codec: const OdbBoolCodec(),
      isAttribute: true,
      isRequired: false,
    ),
    OdbValueField<Comment, String>(
      name: 'text',
      holderOf: (model) => model.text,
      codec: const OdbStringCodec(),
    ),
    OdbModelListField<Comment, Reply>(
      name: 'replies',
      holderOf: (model) => model.replies,
      entryName: 'reply',
      kind: $ReplyOdb.odbType,
    ),
  ],
  rootName: 'comment',
);
Comment readComment(XmlElement element) => readXmlModel(type: _$CommentType, element: element);

extension $CommentOdb on Comment {
  static OdbModelType<Comment> get odbType => _$CommentType;
  XmlElement toXml() => writeXmlModel(_$CommentType, model: this);
}

final class CommentOf {
  const CommentOf({
    required this.author,
    required this.at,
    required this.x,
    required this.y,
    required this.text,
    this.layer,
    this.resolved,
    this.replies = const [],
  });
  final String author;
  final DateTime at;
  final double x;
  final double y;
  final String? layer;
  final bool? resolved;
  final String text;
  final List<ReplyOf> replies;
  Comment toModel() => Comment()
    ..author.set(author)
    ..at.set(at)
    ..x.set(x)
    ..y.set(y)
    ..layer.set(layer)
    ..resolved.set(resolved)
    ..text.set(text)
    ..replies.setModels([for (final entry in replies) entry.toModel()]);
}

extension $CommentOfField on ObjectOdb<Comment> {
  void set(CommentOf entry) => setModel(entry.toModel());
}

extension $CommentOfOptional on OptionalObjectOdb<Comment> {
  void set(CommentOf? entry) => setModel(entry?.toModel());
}

extension $CommentOfList on ListOdb<Comment> {
  void add(CommentOf entry) => addModel(entry.toModel());
  void append(List<CommentOf> entries) => appendModels([for (final entry in entries) entry.toModel()]);
  void insert({required int index, required CommentOf entry}) => insertModel(index, model: entry.toModel());
  void set(Iterable<CommentOf> entries) => setModels([for (final entry in entries) entry.toModel()]);
}

extension $CommentOfMap<K> on MapOdb<K, Comment> {
  void set(Map<K, CommentOf> entries) => setModels({
    for (final entry in entries.entries) entry.key: entry.value.toModel(),
  });
}

extension $CommentOfMapEntry<K> on MapOdbEntry<K, Comment> {
  void set(CommentOf entry) => setModel(entry.toModel());
}

final class $CommentFields<R extends Object> {
  const $CommentFields(this._path);
  final OdbPath<R, Comment> _path;
  OdbStringColumn<R> get author => OdbStringColumn<R>(
    _path.field('author', holderOf: (model) => model.author),
  );
  OdbSortedColumn<R, DateTime> get at => OdbSortedColumn<R, DateTime>(
    _path.field('at', holderOf: (model) => model.at),
    compare: Comparable.compare,
  );
  OdbSortedColumn<R, double> get x => OdbSortedColumn<R, double>(
    _path.field('x', holderOf: (model) => model.x),
    compare: Comparable.compare,
  );
  OdbSortedColumn<R, double> get y => OdbSortedColumn<R, double>(
    _path.field('y', holderOf: (model) => model.y),
    compare: Comparable.compare,
  );
  OdbStringColumn<R> get layer => OdbStringColumn<R>(
    _path.field('layer', holderOf: (model) => model.layer),
  );
  OdbBoolColumn<R> get resolved => OdbBoolColumn<R>(
    _path.field('resolved', holderOf: (model) => model.resolved),
  );
  OdbStringColumn<R> get text => OdbStringColumn<R>(_path.field('text', holderOf: (model) => model.text));
}

extension $CommentQueries on FilesOdb<Comment> {
  OdbQuery<Comment, $CommentFields<Comment>> get query => queryWith($CommentFields(OdbPath.of<Comment>()));
  OdbQuery<Comment, $CommentFields<Comment>> where(
    OdbCondition<Comment> Function($CommentFields<Comment> fields) condition,
  ) => query.where(condition);
  OdbQuery<Comment, $CommentFields<Comment>> orderBy(
    OdbOrder<Comment> Function($CommentFields<Comment> fields) order,
  ) => query.orderBy(order);
}

final OdbModelType<Reply> _$ReplyType = OdbModelType(
  className: 'Reply',
  create: Reply.new,
  fields: () => [
    OdbValueField<Reply, String>(
      name: 'author',
      holderOf: (model) => model.author,
      codec: const OdbStringCodec(),
      isAttribute: true,
    ),
    OdbValueField<Reply, DateTime>(
      name: 'at',
      holderOf: (model) => model.at,
      codec: const OdbDateTimeCodec(),
      isAttribute: true,
    ),
    OdbValueField<Reply, String>(
      name: 'text',
      holderOf: (model) => model.text,
      codec: const OdbStringCodec(),
    ),
  ],
  rootName: 'reply',
);
Reply readReply(XmlElement element) => readXmlModel(type: _$ReplyType, element: element);

extension $ReplyOdb on Reply {
  static OdbModelType<Reply> get odbType => _$ReplyType;
  XmlElement toXml() => writeXmlModel(_$ReplyType, model: this);
}

final class ReplyOf {
  const ReplyOf({required this.author, required this.at, required this.text});
  final String author;
  final DateTime at;
  final String text;
  Reply toModel() => Reply()
    ..author.set(author)
    ..at.set(at)
    ..text.set(text);
}

extension $ReplyOfField on ObjectOdb<Reply> {
  void set(ReplyOf entry) => setModel(entry.toModel());
}

extension $ReplyOfOptional on OptionalObjectOdb<Reply> {
  void set(ReplyOf? entry) => setModel(entry?.toModel());
}

extension $ReplyOfList on ListOdb<Reply> {
  void add(ReplyOf entry) => addModel(entry.toModel());
  void append(List<ReplyOf> entries) => appendModels([for (final entry in entries) entry.toModel()]);
  void insert({required int index, required ReplyOf entry}) => insertModel(index, model: entry.toModel());
  void set(Iterable<ReplyOf> entries) => setModels([for (final entry in entries) entry.toModel()]);
}

extension $ReplyOfMap<K> on MapOdb<K, Reply> {
  void set(Map<K, ReplyOf> entries) => setModels({
    for (final entry in entries.entries) entry.key: entry.value.toModel(),
  });
}

extension $ReplyOfMapEntry<K> on MapOdbEntry<K, Reply> {
  void set(ReplyOf entry) => setModel(entry.toModel());
}

final class $ReplyFields<R extends Object> {
  const $ReplyFields(this._path);
  final OdbPath<R, Reply> _path;
  OdbStringColumn<R> get author => OdbStringColumn<R>(
    _path.field('author', holderOf: (model) => model.author),
  );
  OdbSortedColumn<R, DateTime> get at => OdbSortedColumn<R, DateTime>(
    _path.field('at', holderOf: (model) => model.at),
    compare: Comparable.compare,
  );
  OdbStringColumn<R> get text => OdbStringColumn<R>(_path.field('text', holderOf: (model) => model.text));
}

extension $ReplyQueries on FilesOdb<Reply> {
  OdbQuery<Reply, $ReplyFields<Reply>> get query => queryWith($ReplyFields(OdbPath.of<Reply>()));
  OdbQuery<Reply, $ReplyFields<Reply>> where(
    OdbCondition<Reply> Function($ReplyFields<Reply> fields) condition,
  ) => query.where(condition);
  OdbQuery<Reply, $ReplyFields<Reply>> orderBy(
    OdbOrder<Reply> Function($ReplyFields<Reply> fields) order,
  ) => query.orderBy(order);
}

final class $DesignFile implements DesignFile {
  $DesignFile._();
  final _slot = OdbTreeSlot('DesignFile');
  OdbTreeRoot get _root => _slot.root;
  String get _place => _root.folder;
  static Future<DesignFile> initialize({
    required String path,
    String? privateKey,
    OdbWriter? writer,
    OdbStorage storage = const OdbStorage.folder(),
    List<OdbMigration<DesignFileContent>> migrations = const [],
  }) async {
    final tree = $DesignFile._();
    await tree._slot.initialize(
      path: path,
      privateKey: privateKey,
      writer: writer,
      storage: storage,
      migrations: migrations,
      readContent: (snapshot) {
        final content = DesignFileContent.readFrom(tree, snapshot: snapshot);
        snapshot.collectWith((write) => content._writeTo(tree, write: write));
        return content;
      },
      sealing: (keys) => OdbTreeCrypto(keys: keys, files: tree.treeSealedFiles),
    );
    return tree;
  }

  late final OdbExists _exists = _root.isExists;
  @override
  late final FileOdb<Document> document = FileOdb(
    folder: _place,
    path: 'document.xml',
    read: readDocument,
    write: (model) => model.toXml(),
    empty: Document.new,
    root: _root,
    codec: OdbFileCodec<Document>($DocumentOdb.odbType),
  );
  @override
  late final DesignSystem system = $DesignSystem(
    _root,
    folder: folderAt(folder: _place, path: 'system'),
  );
  @override
  late final FileOdb<Sharing?> sharing = FileOdb(
    folder: _place,
    path: 'sharing.xml',
    read: readSharing,
    write: (model) => model!.toXml(),
    empty: () => null,
    root: _root,
    sealed: (model) => model?.sealedPlaces() ?? const [],
    codec: OdbFileCodec<Sharing>($SharingOdb.odbType),
  );
  late final FoldersOdb<Page> _pages = FoldersOdb(
    folder: _place,
    path: 'pages',
    at: (path) => $Page(_root, folder: path),
    root: _root,
  );
  @override
  Page page(String key) => _pages.key(key);
  Iterable<FileOdb<Object?>> treeSealedFiles() sync* {
    yield sharing;
  }

  Iterable<FileOdb<Object?>> treeFiles() sync* {
    yield document;
    yield* (system as $DesignSystem).treeFiles();
    yield sharing;
    for (final key in _pages.all.get()) {
      yield* (_pages.key(key) as $Page).treeFiles();
    }
  }

  late final _live = _root.liveOf<DesignFileContent>(
    stamp: () => _root.stampOf(_place),
    build: _read,
  );
  DesignFileContent _read() {
    final snapshot = OdbSnapshot();
    final content = DesignFileContent.readFrom(this, snapshot: snapshot);
    snapshot.saveWith(
      _root.autosave,
      collect: (write) => content._writeTo(this, write: write),
    );
    content._live(snapshot.edited);
    return content;
  }
}

extension $DesignFileTree on DesignFile {
  FoldersOdb<Page> get pages => (this as $DesignFile)._pages;
  DesignFileContent getSync() => (this as $DesignFile)._read();
  Future<DesignFileContent> get() async => getSync();
  DesignFileContent get value => (this as $DesignFile)._live.value;
  Stream<DesignFileContent> get stream => (this as $DesignFile)._live.stream;
  OdbExists get isExists => (this as $DesignFile)._exists;
  Stream<OdbSaveState> get saveState => (this as $DesignFile)._root.autosave.states;
  Future<void> flush() => (this as $DesignFile)._root.autosave.flush();
  Future<R> transaction<R>(Future<R> Function(DesignFile tx) body) =>
      (this as $DesignFile)._root.transaction(() => body(this));
  Future<void> dispose() => (this as $DesignFile)._slot.dispose();
  bool get isDisposed => (this as $DesignFile)._slot.isDisposed;
  OdbLayout get layout => const OdbLayout([
    OdbLayoutFile(path: 'crypto.xml', model: 'OdbCrypto', isOptional: true),
    OdbLayoutFile(path: 'document.xml', model: 'Document'),
    OdbLayoutFile(path: 'system/styles.xml', model: 'Styles'),
    OdbLayoutFile(
      path: 'system/components/{key}.xml',
      model: 'Component',
      isOptional: true,
    ),
    OdbLayoutFile(path: 'sharing.xml', model: 'Sharing', isOptional: true),
    OdbLayoutFile(
      path: 'pages/{page}/canvas.xml',
      model: 'Canvas',
      isOptional: true,
    ),
    OdbLayoutFile(
      path: 'pages/{page}/comments/{key}.xml',
      model: 'Comment',
      isOptional: true,
    ),
  ]);
  Future<void> rotateKey({required String privateKey}) => OdbTreeCrypto(
    keys: (this as $DesignFile)._root.crypto,
    files: (this as $DesignFile).treeSealedFiles,
  ).rotate(privateKey);
  Future<int> resetKeys() => OdbTreeCrypto(
    keys: (this as $DesignFile)._root.crypto,
    files: (this as $DesignFile).treeSealedFiles,
  ).reset();
  Future<void> create({
    required DocumentOf document,
    required DesignSystemOf system,
    SharingOf? sharing,
    List<PageOf> pages = const [],
  }) => createFiles(
    (this as $DesignFile)._root,
    folder: (this as $DesignFile)._place,
    files: [
      OdbNewFile(node: this.document, model: document.toModel()),
      OdbNewFile(node: this.system.styles, model: system.styles.toModel()),
      for (final systemComponentsEntry in system.components)
        OdbNewFile(
          node: this.system.components.key(systemComponentsEntry.key),
          model: systemComponentsEntry.value.toModel(),
        ),
      if (sharing case final sharing?) OdbNewFile(node: this.sharing, model: sharing.toModel()),
      for (final pagesEntry in pages) ...[
        OdbNewFile(
          node: page(pagesEntry.key).canvas,
          model: pagesEntry.canvas.toModel(),
        ),
        for (final pagesCommentsEntry in pagesEntry.comments)
          OdbNewFile(
            node: page(pagesEntry.key).comments.key(pagesCommentsEntry.key),
            model: pagesCommentsEntry.value.toModel(),
          ),
      ],
    ],
  );
  List<String> check() => [
    for (final path in (this as $DesignFile)._root.unknownFiles(
      layout: layout,
      path: (this as $DesignFile)._place,
    ))
      '$path is read by no part of the tree.',
  ];
  Future<void> exportXml({required String path}) => exportFiles(
    files: (this as $DesignFile).treeFiles(),
    from: (this as $DesignFile)._root.folder,
    to: path,
  );
}

final class DesignFileContent {
  DesignFileContent() {
    registerContent(
      content: this,
      write: (tree, write) => _writeTo(tree as DesignFile, write: write),
      live: _live,
    );
  }
  factory DesignFileContent.readFrom(
    DesignFile tree, {
    required OdbSnapshot snapshot,
  }) {
    final content = DesignFileContent()
      ..document.setModel(snapshot.read(tree.document))
      ..system = DesignSystemContent.readFrom(tree.system, snapshot: snapshot)
      ..sharing.setModel(snapshot.read(tree.sharing));
    for (final key in snapshot.keysOf(tree.pages, keys: tree.pages.all.get())) {
      content._page.put(
        key: key,
        content: PageContent.readFrom(tree.page(key), snapshot: snapshot),
      );
    }
    return content;
  }
  final document = OdbFileContent<Document, DocumentOf>(
    value: Document(),
    build: (description) => description.toModel(),
  );
  DesignSystemContent system = DesignSystemContent();
  final sharing = OdbFileContent<Sharing?, SharingOf?>(
    value: null,
    build: (description) => description?.toModel(),
  );
  final _page = OdbFolders(PageContent.new);
  PageContent page(String key) => _page(key);
  void remove() => OdbFolders.remove(this);
  void _writeTo(DesignFile tree, {required OdbTreeWrite write}) {
    write
      ..file(node: tree.document, model: document.value)
      ..file(node: tree.sharing, model: sharing.value);
    writeContent(system, tree: tree.system, write: write);
    for (final key in write.keys(part: tree.pages, now: _page.keys)) {
      if (_page.contentOf(key) case final folder?) {
        writeContent(folder, tree: tree.page(key), write: write);
      } else {
        write.removed(part: tree.pages, key: key);
      }
    }
  }

  void _live(void Function() onEdited) {
    document.onEdited = onEdited;
    liveContent(system, onEdited: onEdited);
    sharing.onEdited = onEdited;
    _page.live(
      onEdited: onEdited,
      own: (folder) => liveContent(folder, onEdited: onEdited),
    );
  }
}

final class $DesignSystem implements DesignSystem {
  $DesignSystem(this._root, {required String folder}) : _place = folder;
  final OdbTreeRoot _root;
  final String _place;
  late final OdbExists _exists = _root.existsOf(_place);
  @override
  late final FileOdb<Styles> styles = FileOdb(
    folder: _place,
    path: 'styles.xml',
    read: readStyles,
    write: (model) => model.toXml(),
    empty: Styles.new,
    root: _root,
    codec: OdbFileCodec<Styles>($StylesOdb.odbType),
  );
  @override
  late final FilesOdb<Component> components = FilesOdb(
    folder: _place,
    pattern: 'components/{key}.xml',
    read: readComponent,
    write: (model) => model.toXml(),
    root: _root,
    codec: OdbFileCodec<Component>($ComponentOdb.odbType),
  );
  Iterable<FileOdb<Object?>> treeFiles() sync* {
    yield styles;
    for (final key in components.all.keys) {
      yield components.key(key);
    }
  }

  late final _live = _root.liveOf<DesignSystemContent>(
    stamp: () => _root.stampOf(_place),
    build: _read,
  );
  DesignSystemContent _read() {
    final snapshot = OdbSnapshot();
    final content = DesignSystemContent.readFrom(this, snapshot: snapshot);
    snapshot.saveWith(
      _root.autosave,
      collect: (write) => content._writeTo(this, write: write),
    );
    content._live(snapshot.edited);
    return content;
  }
}

extension $DesignSystemTree on DesignSystem {
  DesignSystemContent getSync() => (this as $DesignSystem)._read();
  Future<DesignSystemContent> get() async => getSync();
  DesignSystemContent get value => (this as $DesignSystem)._live.value;
  Stream<DesignSystemContent> get stream => (this as $DesignSystem)._live.stream;
  OdbExists get isExists => (this as $DesignSystem)._exists;
  OdbLayout get layout => const OdbLayout([
    OdbLayoutFile(path: 'styles.xml', model: 'Styles'),
    OdbLayoutFile(
      path: 'components/{key}.xml',
      model: 'Component',
      isOptional: true,
    ),
  ]);
  Future<void> create({
    required StylesOf styles,
    List<ComponentsOf> components = const [],
  }) => createFiles(
    (this as $DesignSystem)._root,
    folder: (this as $DesignSystem)._place,
    files: [
      OdbNewFile(node: this.styles, model: styles.toModel()),
      for (final componentsEntry in components)
        OdbNewFile(
          node: this.components.key(componentsEntry.key),
          model: componentsEntry.value.toModel(),
        ),
    ],
  );
  List<String> check() => [
    for (final path in (this as $DesignSystem)._root.unknownFiles(
      layout: layout,
      path: (this as $DesignSystem)._place,
    ))
      '$path is read by no part of the tree.',
  ];
  Future<void> exportXml({required String path}) => exportFiles(
    files: (this as $DesignSystem).treeFiles(),
    from: (this as $DesignSystem)._root.folder,
    to: path,
  );
}

final class DesignSystemContent {
  DesignSystemContent() {
    registerContent(
      content: this,
      write: (tree, write) => _writeTo(tree as DesignSystem, write: write),
      live: _live,
    );
  }
  factory DesignSystemContent.readFrom(
    DesignSystem tree, {
    required OdbSnapshot snapshot,
  }) {
    final content = DesignSystemContent()..styles.setModel(snapshot.read(tree.styles));
    for (final key in snapshot.keysOf(
      tree.components,
      keys: tree.components.all.keys,
    )) {
      if (snapshot.read(tree.components.key(key)) case final model?) {
        content._components.put(key: key, model: model);
      }
    }
    return content;
  }
  final styles = OdbFileContent<Styles, StylesOf>(
    value: Styles(),
    build: (description) => description.toModel(),
  );
  final _components = OdbEntries<Component, ComponentOf>(
    (description) => description.toModel(),
  );
  OdbEntry<Component, ComponentOf> components(String key) => _components(key);
  void remove() => OdbFolders.remove(this);
  void _writeTo(DesignSystem tree, {required OdbTreeWrite write}) {
    write.file(node: tree.styles, model: styles.value);
    for (final key in write.keys(
      part: tree.components,
      now: _components.keys,
    )) {
      write.file(
        node: tree.components.key(key),
        model: _components.modelOf(key),
      );
    }
  }

  void _live(void Function() onEdited) {
    styles.onEdited = onEdited;
    _components.onEdited = onEdited;
  }
}

final class DesignSystemOf {
  const DesignSystemOf({required this.styles, this.components = const []});
  final StylesOf styles;
  final List<ComponentsOf> components;
}

final class $Page implements Page {
  $Page(this._root, {required String folder}) : _place = folder;
  final OdbTreeRoot _root;
  final String _place;
  late final OdbExists _exists = _root.existsOf(_place);
  @override
  late final FileOdb<Canvas> canvas = FileOdb(
    folder: _place,
    path: 'canvas.xml',
    read: readCanvas,
    write: (model) => model.toXml(),
    empty: Canvas.new,
    root: _root,
    codec: OdbFileCodec<Canvas>($CanvasOdb.odbType),
  );
  @override
  late final FilesOdb<Comment> comments = FilesOdb(
    folder: _place,
    pattern: 'comments/{key}.xml',
    read: readComment,
    write: (model) => model.toXml(),
    root: _root,
    codec: OdbFileCodec<Comment>($CommentOdb.odbType),
  );
  Iterable<FileOdb<Object?>> treeFiles() sync* {
    yield canvas;
    for (final key in comments.all.keys) {
      yield comments.key(key);
    }
  }

  late final _live = _root.liveOf<PageContent>(
    stamp: () => _root.stampOf(_place),
    build: _read,
  );
  PageContent _read() {
    final snapshot = OdbSnapshot();
    final content = PageContent.readFrom(this, snapshot: snapshot);
    snapshot.saveWith(
      _root.autosave,
      collect: (write) => content._writeTo(this, write: write),
    );
    content._live(snapshot.edited);
    return content;
  }
}

extension $PageTree on Page {
  PageContent getSync() => (this as $Page)._read();
  Future<PageContent> get() async => getSync();
  PageContent get value => (this as $Page)._live.value;
  Stream<PageContent> get stream => (this as $Page)._live.stream;
  OdbExists get isExists => (this as $Page)._exists;
  OdbLayout get layout => const OdbLayout([
    OdbLayoutFile(path: 'canvas.xml', model: 'Canvas'),
    OdbLayoutFile(
      path: 'comments/{key}.xml',
      model: 'Comment',
      isOptional: true,
    ),
  ]);
  Future<void> create({
    required CanvasOf canvas,
    List<CommentsOf> comments = const [],
  }) => createFiles(
    (this as $Page)._root,
    folder: (this as $Page)._place,
    files: [
      OdbNewFile(node: this.canvas, model: canvas.toModel()),
      for (final commentsEntry in comments)
        OdbNewFile(
          node: this.comments.key(commentsEntry.key),
          model: commentsEntry.value.toModel(),
        ),
    ],
  );
  List<String> check() => [
    for (final path in (this as $Page)._root.unknownFiles(
      layout: layout,
      path: (this as $Page)._place,
    ))
      '$path is read by no part of the tree.',
  ];
  Future<void> exportXml({required String path}) => exportFiles(
    files: (this as $Page).treeFiles(),
    from: (this as $Page)._root.folder,
    to: path,
  );
}

final class PageContent {
  PageContent() {
    registerContent(
      content: this,
      write: (tree, write) => _writeTo(tree as Page, write: write),
      live: _live,
    );
  }
  factory PageContent.readFrom(Page tree, {required OdbSnapshot snapshot}) {
    final content = PageContent()..canvas.setModel(snapshot.read(tree.canvas));
    for (final key in snapshot.keysOf(
      tree.comments,
      keys: tree.comments.all.keys,
    )) {
      if (snapshot.read(tree.comments.key(key)) case final model?) {
        content._comments.put(key: key, model: model);
      }
    }
    return content;
  }
  final canvas = OdbFileContent<Canvas, CanvasOf>(
    value: Canvas(),
    build: (description) => description.toModel(),
  );
  final _comments = OdbEntries<Comment, CommentOf>(
    (description) => description.toModel(),
  );
  OdbEntry<Comment, CommentOf> comments(String key) => _comments(key);
  void remove() => OdbFolders.remove(this);
  void _writeTo(Page tree, {required OdbTreeWrite write}) {
    write.file(node: tree.canvas, model: canvas.value);
    for (final key in write.keys(part: tree.comments, now: _comments.keys)) {
      write.file(node: tree.comments.key(key), model: _comments.modelOf(key));
    }
  }

  void _live(void Function() onEdited) {
    canvas.onEdited = onEdited;
    _comments.onEdited = onEdited;
  }
}

final class PageOf {
  const PageOf({
    required this.key,
    required this.canvas,
    this.comments = const [],
  });
  final String key;
  final CanvasOf canvas;
  final List<CommentsOf> comments;
}

final class ComponentsOf {
  const ComponentsOf({required this.key, required this.value});
  final String key;
  final ComponentOf value;
}

final class CommentsOf {
  const CommentsOf({required this.key, required this.value});
  final String key;
  final CommentOf value;
}

const $DesignFileSchema =
    '020e10446f63756d656e7410646f63756d656e740300086e616d65086e616d65'
    '03000012637265617465644174126372656174656441740306020a7061676573'
    '0a70616765730870616765000c5374796c65730c7374796c657302050c636f6c'
    '6f72730c636f6c6f72730007050a74657874730a7465787473000812436f6d70'
    '6f6e656e7412636f6d706f6e656e740300086e616d65086e616d650300001664'
    '65736372697074696f6e166465736372697074696f6e00000108726f6f740872'
    '6f6f7402090e53686172696e670e73686172696e670200086c696e6b086c696e'
    '6b0400040a726f6c65730a726f6c65730008030a6f776e65720a6f776e65720c'
    '656469746f720c656469746f720c7669657765720c7669657765720c43616e76'
    '61730c63616e7661730200146261636b67726f756e64146261636b67726f756e'
    '640300030c6c61796572730c6c61796572730a6c61796572090e436f6d6d656e'
    '740e636f6d6d656e7408000c617574686f720c617574686f7203000004617404'
    '617403060002780278030200027902790302000a6c617965720a6c6179657201'
    '0000107265736f6c766564107265736f6c766564010400087465787408746578'
    '740200030e7265706c6965730e7265706c6965730a7265706c790a14436f6c6f'
    '725374796c6514636f6c6f725374796c650200086e616d65086e616d65030000'
    '0668657806686578030012546578745374796c6512746578745374796c650500'
    '086e616d65086e616d6503000014666f6e7446616d696c7914666f6e7446616d'
    '696c7903000010666f6e7453697a6510666f6e7453697a6503020014666f6e74'
    '57656967687414666f6e74576569676874030100146c696e6548656967687414'
    '6c696e6548656967687401020a4c617965720a6c617965721100046964046964'
    '030000086e616d65086e616d65030000086b696e64086b696e640308060a6672'
    '616d650a6672616d650a67726f75700a67726f75701272656374616e676c6512'
    '72656374616e676c650e656c6c697073650e656c6c6970736508746578740874'
    '65787410696e7374616e636510696e7374616e63650002780278030200027902'
    '790302000a77696474680a77696474680302000c6865696768740c6865696768'
    '7403020010726f746174696f6e10726f746174696f6e0102000e6f7061636974'
    '790e6f7061636974790102000c68696464656e0c68696464656e0104000c6c6f'
    '636b65640c6c6f636b656401040012636f6d706f6e656e7412636f6d706f6e65'
    '6e740100030a66696c6c730a66696c6c730866696c6c0b010c7374726f6b650c'
    '7374726f6b65000c0108746578740874657874000d010c6c61796f75740c6c61'
    '796f7574000e03106368696c6472656e106368696c6472656e0a6c6179657209'
    '0a5265706c790a7265706c7903000c617574686f720c617574686f7203000004'
    '61740461740306000874657874087465787402000846696c6c0866696c6c0500'
    '086b696e64086b696e640308020a736f6c69640a736f6c69640a696d6167650a'
    '696d616765000a636f6c6f720a636f6c6f720100000a7374796c650a7374796c'
    '650100000e6f7061636974790e6f7061636974790102000a696d6167650a696d'
    '61676500090c5374726f6b650c7374726f6b6502000a636f6c6f720a636f6c6f'
    '720300000c7765696768740c77656967687403021654657874436f6e74656e74'
    '1674657874436f6e74656e740400146368617261637465727314636861726163'
    '746572730200000a7374796c650a7374796c6501000014666f6e7446616d696c'
    '7914666f6e7446616d696c7901000010666f6e7453697a6510666f6e7453697a'
    '650102144175746f4c61796f7574146175746f4c61796f757403001264697265'
    '6374696f6e12646972656374696f6e03080214686f72697a6f6e74616c14686f'
    '72697a6f6e74616c10766572746963616c10766572746963616c000667617006'
    '6761700302000e70616464696e670e70616464696e670302';
