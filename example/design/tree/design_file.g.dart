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
  'Document',
  Document.new,
  () => [
    OdbValueField<Document, String>(
      'name',
      (Document model) => model.name,
      const OdbStringCodec(),
      isAttribute: true,
    ),
    OdbValueField<Document, DateTime>(
      'createdAt',
      (Document model) => model.createdAt,
      const OdbDateTimeCodec(),
      isAttribute: true,
    ),
    OdbValueListField<Document, String>(
      'pages',
      (Document model) => model.pages,
      'page',
      const OdbStringCodec(),
    ),
  ],
  rootName: 'document',
);
Document readDocument(XmlElement element) =>
    readXmlModel(_$DocumentType, element);

extension $DocumentOdb on Document {
  static OdbModelType<Document> get odbType => _$DocumentType;
  XmlElement toXml() => writeXmlModel(_$DocumentType, this);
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
  void addAll(Iterable<DocumentOf> entries) =>
      addAllModels([for (final entry in entries) entry.toModel()]);
  void insert(int index, DocumentOf entry) =>
      insertModel(index, entry.toModel());
  void set(Iterable<DocumentOf> entries) =>
      setModels([for (final entry in entries) entry.toModel()]);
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
  OdbStringColumn<R> get name => OdbStringColumn<R>(
    _path.field('name', holderOf: (Document model) => model.name),
  );
  OdbSortedColumn<R, DateTime> get createdAt => OdbSortedColumn<R, DateTime>(
    _path.field('createdAt', holderOf: (Document model) => model.createdAt),
    compare: Comparable.compare,
  );
  OdbListColumn<R, String> get pages => OdbListColumn(
    _path.list('pages', holderOf: (Document model) => model.pages),
  );
}

extension $DocumentQueries on FilesOdb<Document> {
  OdbQuery<Document, $DocumentFields<Document>> get query =>
      queryWith($DocumentFields(OdbPath.of<Document>()));
  OdbQuery<Document, $DocumentFields<Document>> where(
    OdbCondition<Document> Function($DocumentFields<Document> fields) condition,
  ) => query.where(condition);
  OdbQuery<Document, $DocumentFields<Document>> orderBy(
    OdbOrder<Document> Function($DocumentFields<Document> fields) order,
  ) => query.orderBy(order);
}

final OdbModelType<Sharing> _$SharingType = OdbModelType(
  'Sharing',
  Sharing.new,
  () => [
    OdbValueField<Sharing, String>(
      'link',
      (Sharing model) => model.link,
      const OdbStringCodec(),
      isSealed: true,
      isRequired: false,
    ),
    OdbValueMapField<Sharing, String, Role>(
      'roles',
      (Sharing model) => model.roles,
      const OdbStringCodec(),
      const OdbEnumCodec<Role>(Role.values),
    ),
  ],
  rootName: 'sharing',
  holdsSealed: true,
);
Sharing readSharing(XmlElement element) => readXmlModel(_$SharingType, element);

extension $SharingOdb on Sharing {
  static OdbModelType<Sharing> get odbType => _$SharingType;
  XmlElement toXml() => writeXmlModel(_$SharingType, this);
  List<OdbSealedPlace> sealedPlaces([String path = 'sharing']) =>
      xmlSealedPlaces(_$SharingType, this, path);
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
  void addAll(Iterable<SharingOf> entries) =>
      addAllModels([for (final entry in entries) entry.toModel()]);
  void insert(int index, SharingOf entry) =>
      insertModel(index, entry.toModel());
  void set(Iterable<SharingOf> entries) =>
      setModels([for (final entry in entries) entry.toModel()]);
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
  OdbStringColumn<R> get link => OdbStringColumn<R>(
    _path.field('link', holderOf: (Sharing model) => model.link),
  );
}

extension $SharingQueries on FilesOdb<Sharing> {
  OdbQuery<Sharing, $SharingFields<Sharing>> get query =>
      queryWith($SharingFields(OdbPath.of<Sharing>()));
  OdbQuery<Sharing, $SharingFields<Sharing>> where(
    OdbCondition<Sharing> Function($SharingFields<Sharing> fields) condition,
  ) => query.where(condition);
  OdbQuery<Sharing, $SharingFields<Sharing>> orderBy(
    OdbOrder<Sharing> Function($SharingFields<Sharing> fields) order,
  ) => query.orderBy(order);
}

final OdbModelType<Styles> _$StylesType = OdbModelType(
  'Styles',
  Styles.new,
  () => [
    OdbModelMapField<Styles, String, ColorStyle>(
      'colors',
      (Styles model) => model.colors,
      const OdbStringCodec(),
      $ColorStyleOdb.odbType,
    ),
    OdbModelMapField<Styles, String, TextStyle>(
      'texts',
      (Styles model) => model.texts,
      const OdbStringCodec(),
      $TextStyleOdb.odbType,
    ),
  ],
  rootName: 'styles',
);
Styles readStyles(XmlElement element) => readXmlModel(_$StylesType, element);

extension $StylesOdb on Styles {
  static OdbModelType<Styles> get odbType => _$StylesType;
  XmlElement toXml() => writeXmlModel(_$StylesType, this);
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
  void addAll(Iterable<StylesOf> entries) =>
      addAllModels([for (final entry in entries) entry.toModel()]);
  void insert(int index, StylesOf entry) => insertModel(index, entry.toModel());
  void set(Iterable<StylesOf> entries) =>
      setModels([for (final entry in entries) entry.toModel()]);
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
  OdbQuery<Styles, $StylesFields<Styles>> get query =>
      queryWith($StylesFields(OdbPath.of<Styles>()));
  OdbQuery<Styles, $StylesFields<Styles>> where(
    OdbCondition<Styles> Function($StylesFields<Styles> fields) condition,
  ) => query.where(condition);
  OdbQuery<Styles, $StylesFields<Styles>> orderBy(
    OdbOrder<Styles> Function($StylesFields<Styles> fields) order,
  ) => query.orderBy(order);
}

final OdbModelType<ColorStyle> _$ColorStyleType = OdbModelType(
  'ColorStyle',
  ColorStyle.new,
  () => [
    OdbValueField<ColorStyle, String>(
      'name',
      (ColorStyle model) => model.name,
      const OdbStringCodec(),
      isAttribute: true,
    ),
    OdbValueField<ColorStyle, String>(
      'hex',
      (ColorStyle model) => model.hex,
      const OdbStringCodec(),
      isAttribute: true,
    ),
  ],
  rootName: 'colorStyle',
);
ColorStyle readColorStyle(XmlElement element) =>
    readXmlModel(_$ColorStyleType, element);

extension $ColorStyleOdb on ColorStyle {
  static OdbModelType<ColorStyle> get odbType => _$ColorStyleType;
  XmlElement toXml() => writeXmlModel(_$ColorStyleType, this);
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
  void addAll(Iterable<ColorStyleOf> entries) =>
      addAllModels([for (final entry in entries) entry.toModel()]);
  void insert(int index, ColorStyleOf entry) =>
      insertModel(index, entry.toModel());
  void set(Iterable<ColorStyleOf> entries) =>
      setModels([for (final entry in entries) entry.toModel()]);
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
  OdbStringColumn<R> get name => OdbStringColumn<R>(
    _path.field('name', holderOf: (ColorStyle model) => model.name),
  );
  OdbStringColumn<R> get hex => OdbStringColumn<R>(
    _path.field('hex', holderOf: (ColorStyle model) => model.hex),
  );
}

extension $ColorStyleQueries on FilesOdb<ColorStyle> {
  OdbQuery<ColorStyle, $ColorStyleFields<ColorStyle>> get query =>
      queryWith($ColorStyleFields(OdbPath.of<ColorStyle>()));
  OdbQuery<ColorStyle, $ColorStyleFields<ColorStyle>> where(
    OdbCondition<ColorStyle> Function($ColorStyleFields<ColorStyle> fields)
    condition,
  ) => query.where(condition);
  OdbQuery<ColorStyle, $ColorStyleFields<ColorStyle>> orderBy(
    OdbOrder<ColorStyle> Function($ColorStyleFields<ColorStyle> fields) order,
  ) => query.orderBy(order);
}

final OdbModelType<TextStyle> _$TextStyleType = OdbModelType(
  'TextStyle',
  TextStyle.new,
  () => [
    OdbValueField<TextStyle, String>(
      'name',
      (TextStyle model) => model.name,
      const OdbStringCodec(),
      isAttribute: true,
    ),
    OdbValueField<TextStyle, String>(
      'fontFamily',
      (TextStyle model) => model.fontFamily,
      const OdbStringCodec(),
      isAttribute: true,
    ),
    OdbValueField<TextStyle, double>(
      'fontSize',
      (TextStyle model) => model.fontSize,
      const OdbDoubleCodec(),
      isAttribute: true,
    ),
    OdbValueField<TextStyle, int>(
      'fontWeight',
      (TextStyle model) => model.fontWeight,
      const OdbIntCodec(),
      isAttribute: true,
    ),
    OdbValueField<TextStyle, double>(
      'lineHeight',
      (TextStyle model) => model.lineHeight,
      const OdbDoubleCodec(),
      isAttribute: true,
      isRequired: false,
    ),
  ],
  rootName: 'textStyle',
);
TextStyle readTextStyle(XmlElement element) =>
    readXmlModel(_$TextStyleType, element);

extension $TextStyleOdb on TextStyle {
  static OdbModelType<TextStyle> get odbType => _$TextStyleType;
  XmlElement toXml() => writeXmlModel(_$TextStyleType, this);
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
  void addAll(Iterable<TextStyleOf> entries) =>
      addAllModels([for (final entry in entries) entry.toModel()]);
  void insert(int index, TextStyleOf entry) =>
      insertModel(index, entry.toModel());
  void set(Iterable<TextStyleOf> entries) =>
      setModels([for (final entry in entries) entry.toModel()]);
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
  OdbStringColumn<R> get name => OdbStringColumn<R>(
    _path.field('name', holderOf: (TextStyle model) => model.name),
  );
  OdbStringColumn<R> get fontFamily => OdbStringColumn<R>(
    _path.field('fontFamily', holderOf: (TextStyle model) => model.fontFamily),
  );
  OdbSortedColumn<R, double> get fontSize => OdbSortedColumn<R, double>(
    _path.field('fontSize', holderOf: (TextStyle model) => model.fontSize),
    compare: Comparable.compare,
  );
  OdbSortedColumn<R, int> get fontWeight => OdbSortedColumn<R, int>(
    _path.field('fontWeight', holderOf: (TextStyle model) => model.fontWeight),
    compare: Comparable.compare,
  );
  OdbSortedColumn<R, double> get lineHeight => OdbSortedColumn<R, double>(
    _path.field('lineHeight', holderOf: (TextStyle model) => model.lineHeight),
    compare: Comparable.compare,
  );
}

extension $TextStyleQueries on FilesOdb<TextStyle> {
  OdbQuery<TextStyle, $TextStyleFields<TextStyle>> get query =>
      queryWith($TextStyleFields(OdbPath.of<TextStyle>()));
  OdbQuery<TextStyle, $TextStyleFields<TextStyle>> where(
    OdbCondition<TextStyle> Function($TextStyleFields<TextStyle> fields)
    condition,
  ) => query.where(condition);
  OdbQuery<TextStyle, $TextStyleFields<TextStyle>> orderBy(
    OdbOrder<TextStyle> Function($TextStyleFields<TextStyle> fields) order,
  ) => query.orderBy(order);
}

final OdbModelType<Component> _$ComponentType = OdbModelType(
  'Component',
  Component.new,
  () => [
    OdbValueField<Component, String>(
      'name',
      (Component model) => model.name,
      const OdbStringCodec(),
      isAttribute: true,
    ),
    OdbValueField<Component, String>(
      'description',
      (Component model) => model.description,
      const OdbStringCodec(),
      isRequired: false,
    ),
    OdbObjectField<Component, Layer>(
      'root',
      (Component model) => model.root,
      $LayerOdb.odbType,
    ),
  ],
  rootName: 'component',
);
Component readComponent(XmlElement element) =>
    readXmlModel(_$ComponentType, element);

extension $ComponentOdb on Component {
  static OdbModelType<Component> get odbType => _$ComponentType;
  XmlElement toXml() => writeXmlModel(_$ComponentType, this);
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
  void addAll(Iterable<ComponentOf> entries) =>
      addAllModels([for (final entry in entries) entry.toModel()]);
  void insert(int index, ComponentOf entry) =>
      insertModel(index, entry.toModel());
  void set(Iterable<ComponentOf> entries) =>
      setModels([for (final entry in entries) entry.toModel()]);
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
  OdbStringColumn<R> get name => OdbStringColumn<R>(
    _path.field('name', holderOf: (Component model) => model.name),
  );
  OdbStringColumn<R> get description => OdbStringColumn<R>(
    _path.field(
      'description',
      holderOf: (Component model) => model.description,
    ),
  );
  $LayerFields<R> get root => $LayerFields(
    _path.field('root', holderOf: (Component model) => model.root),
  );
}

extension $ComponentQueries on FilesOdb<Component> {
  OdbQuery<Component, $ComponentFields<Component>> get query =>
      queryWith($ComponentFields(OdbPath.of<Component>()));
  OdbQuery<Component, $ComponentFields<Component>> where(
    OdbCondition<Component> Function($ComponentFields<Component> fields)
    condition,
  ) => query.where(condition);
  OdbQuery<Component, $ComponentFields<Component>> orderBy(
    OdbOrder<Component> Function($ComponentFields<Component> fields) order,
  ) => query.orderBy(order);
}

final OdbModelType<Layer> _$LayerType = OdbModelType(
  'Layer',
  Layer.new,
  () => [
    OdbValueField<Layer, String>(
      'id',
      (Layer model) => model.id,
      const OdbStringCodec(),
      isAttribute: true,
    ),
    OdbValueField<Layer, String>(
      'name',
      (Layer model) => model.name,
      const OdbStringCodec(),
      isAttribute: true,
    ),
    OdbValueField<Layer, LayerKind>(
      'kind',
      (Layer model) => model.kind,
      const OdbEnumCodec<LayerKind>(LayerKind.values),
      isAttribute: true,
    ),
    OdbValueField<Layer, double>(
      'x',
      (Layer model) => model.x,
      const OdbDoubleCodec(),
      isAttribute: true,
    ),
    OdbValueField<Layer, double>(
      'y',
      (Layer model) => model.y,
      const OdbDoubleCodec(),
      isAttribute: true,
    ),
    OdbValueField<Layer, double>(
      'width',
      (Layer model) => model.width,
      const OdbDoubleCodec(),
      isAttribute: true,
    ),
    OdbValueField<Layer, double>(
      'height',
      (Layer model) => model.height,
      const OdbDoubleCodec(),
      isAttribute: true,
    ),
    OdbValueField<Layer, double>(
      'rotation',
      (Layer model) => model.rotation,
      const OdbDoubleCodec(),
      isAttribute: true,
      isRequired: false,
    ),
    OdbValueField<Layer, double>(
      'opacity',
      (Layer model) => model.opacity,
      const OdbDoubleCodec(),
      isAttribute: true,
      isRequired: false,
    ),
    OdbValueField<Layer, bool>(
      'hidden',
      (Layer model) => model.hidden,
      const OdbBoolCodec(),
      isAttribute: true,
      isRequired: false,
    ),
    OdbValueField<Layer, bool>(
      'locked',
      (Layer model) => model.locked,
      const OdbBoolCodec(),
      isAttribute: true,
      isRequired: false,
    ),
    OdbValueField<Layer, String>(
      'component',
      (Layer model) => model.component,
      const OdbStringCodec(),
      isAttribute: true,
      isRequired: false,
    ),
    OdbModelListField<Layer, Fill>(
      'fills',
      (Layer model) => model.fills,
      'fill',
      $FillOdb.odbType,
    ),
    OdbObjectField<Layer, Stroke>(
      'stroke',
      (Layer model) => model.stroke,
      $StrokeOdb.odbType,
      isRequired: false,
    ),
    OdbObjectField<Layer, TextContent>(
      'text',
      (Layer model) => model.text,
      $TextContentOdb.odbType,
      isRequired: false,
    ),
    OdbObjectField<Layer, AutoLayout>(
      'layout',
      (Layer model) => model.layout,
      $AutoLayoutOdb.odbType,
      isRequired: false,
    ),
    OdbModelListField<Layer, Layer>(
      'children',
      (Layer model) => model.children,
      'layer',
      $LayerOdb.odbType,
    ),
  ],
  rootName: 'layer',
);
Layer readLayer(XmlElement element) => readXmlModel(_$LayerType, element);

extension $LayerOdb on Layer {
  static OdbModelType<Layer> get odbType => _$LayerType;
  XmlElement toXml() => writeXmlModel(_$LayerType, this);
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
  void addAll(Iterable<LayerOf> entries) =>
      addAllModels([for (final entry in entries) entry.toModel()]);
  void insert(int index, LayerOf entry) => insertModel(index, entry.toModel());
  void set(Iterable<LayerOf> entries) =>
      setModels([for (final entry in entries) entry.toModel()]);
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
  OdbStringColumn<R> get id => OdbStringColumn<R>(
    _path.field('id', holderOf: (Layer model) => model.id),
  );
  OdbStringColumn<R> get name => OdbStringColumn<R>(
    _path.field('name', holderOf: (Layer model) => model.name),
  );
  OdbEnumColumn<R, LayerKind> get kind => OdbEnumColumn<R, LayerKind>(
    _path.field('kind', holderOf: (Layer model) => model.kind),
  );
  OdbSortedColumn<R, double> get x => OdbSortedColumn<R, double>(
    _path.field('x', holderOf: (Layer model) => model.x),
    compare: Comparable.compare,
  );
  OdbSortedColumn<R, double> get y => OdbSortedColumn<R, double>(
    _path.field('y', holderOf: (Layer model) => model.y),
    compare: Comparable.compare,
  );
  OdbSortedColumn<R, double> get width => OdbSortedColumn<R, double>(
    _path.field('width', holderOf: (Layer model) => model.width),
    compare: Comparable.compare,
  );
  OdbSortedColumn<R, double> get height => OdbSortedColumn<R, double>(
    _path.field('height', holderOf: (Layer model) => model.height),
    compare: Comparable.compare,
  );
  OdbSortedColumn<R, double> get rotation => OdbSortedColumn<R, double>(
    _path.field('rotation', holderOf: (Layer model) => model.rotation),
    compare: Comparable.compare,
  );
  OdbSortedColumn<R, double> get opacity => OdbSortedColumn<R, double>(
    _path.field('opacity', holderOf: (Layer model) => model.opacity),
    compare: Comparable.compare,
  );
  OdbBoolColumn<R> get hidden => OdbBoolColumn<R>(
    _path.field('hidden', holderOf: (Layer model) => model.hidden),
  );
  OdbBoolColumn<R> get locked => OdbBoolColumn<R>(
    _path.field('locked', holderOf: (Layer model) => model.locked),
  );
  OdbStringColumn<R> get component => OdbStringColumn<R>(
    _path.field('component', holderOf: (Layer model) => model.component),
  );
  $StrokeFields<R> get stroke => $StrokeFields(
    _path.field('stroke', holderOf: (Layer model) => model.stroke),
  );
  $TextContentFields<R> get text => $TextContentFields(
    _path.field('text', holderOf: (Layer model) => model.text),
  );
  $AutoLayoutFields<R> get layout => $AutoLayoutFields(
    _path.field('layout', holderOf: (Layer model) => model.layout),
  );
}

extension $LayerQueries on FilesOdb<Layer> {
  OdbQuery<Layer, $LayerFields<Layer>> get query =>
      queryWith($LayerFields(OdbPath.of<Layer>()));
  OdbQuery<Layer, $LayerFields<Layer>> where(
    OdbCondition<Layer> Function($LayerFields<Layer> fields) condition,
  ) => query.where(condition);
  OdbQuery<Layer, $LayerFields<Layer>> orderBy(
    OdbOrder<Layer> Function($LayerFields<Layer> fields) order,
  ) => query.orderBy(order);
}

final OdbModelType<Fill> _$FillType = OdbModelType(
  'Fill',
  Fill.new,
  () => [
    OdbValueField<Fill, FillKind>(
      'kind',
      (Fill model) => model.kind,
      const OdbEnumCodec<FillKind>(FillKind.values),
      isAttribute: true,
    ),
    OdbValueField<Fill, String>(
      'color',
      (Fill model) => model.color,
      const OdbStringCodec(),
      isAttribute: true,
      isRequired: false,
    ),
    OdbValueField<Fill, String>(
      'style',
      (Fill model) => model.style,
      const OdbStringCodec(),
      isAttribute: true,
      isRequired: false,
    ),
    OdbValueField<Fill, double>(
      'opacity',
      (Fill model) => model.opacity,
      const OdbDoubleCodec(),
      isAttribute: true,
      isRequired: false,
    ),
    OdbValueField<Fill, OdbAsset>(
      'image',
      (Fill model) => model.image,
      const OdbAssetCodec(),
      isRequired: false,
    ),
  ],
  rootName: 'fill',
);
Fill readFill(XmlElement element) => readXmlModel(_$FillType, element);

extension $FillOdb on Fill {
  static OdbModelType<Fill> get odbType => _$FillType;
  XmlElement toXml() => writeXmlModel(_$FillType, this);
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
  void addAll(Iterable<FillOf> entries) =>
      addAllModels([for (final entry in entries) entry.toModel()]);
  void insert(int index, FillOf entry) => insertModel(index, entry.toModel());
  void set(Iterable<FillOf> entries) =>
      setModels([for (final entry in entries) entry.toModel()]);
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
    _path.field('kind', holderOf: (Fill model) => model.kind),
  );
  OdbStringColumn<R> get color => OdbStringColumn<R>(
    _path.field('color', holderOf: (Fill model) => model.color),
  );
  OdbStringColumn<R> get style => OdbStringColumn<R>(
    _path.field('style', holderOf: (Fill model) => model.style),
  );
  OdbSortedColumn<R, double> get opacity => OdbSortedColumn<R, double>(
    _path.field('opacity', holderOf: (Fill model) => model.opacity),
    compare: Comparable.compare,
  );
}

extension $FillQueries on FilesOdb<Fill> {
  OdbQuery<Fill, $FillFields<Fill>> get query =>
      queryWith($FillFields(OdbPath.of<Fill>()));
  OdbQuery<Fill, $FillFields<Fill>> where(
    OdbCondition<Fill> Function($FillFields<Fill> fields) condition,
  ) => query.where(condition);
  OdbQuery<Fill, $FillFields<Fill>> orderBy(
    OdbOrder<Fill> Function($FillFields<Fill> fields) order,
  ) => query.orderBy(order);
}

final OdbModelType<Stroke> _$StrokeType = OdbModelType(
  'Stroke',
  Stroke.new,
  () => [
    OdbValueField<Stroke, String>(
      'color',
      (Stroke model) => model.color,
      const OdbStringCodec(),
      isAttribute: true,
    ),
    OdbValueField<Stroke, double>(
      'weight',
      (Stroke model) => model.weight,
      const OdbDoubleCodec(),
      isAttribute: true,
    ),
  ],
  rootName: 'stroke',
);
Stroke readStroke(XmlElement element) => readXmlModel(_$StrokeType, element);

extension $StrokeOdb on Stroke {
  static OdbModelType<Stroke> get odbType => _$StrokeType;
  XmlElement toXml() => writeXmlModel(_$StrokeType, this);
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
  void addAll(Iterable<StrokeOf> entries) =>
      addAllModels([for (final entry in entries) entry.toModel()]);
  void insert(int index, StrokeOf entry) => insertModel(index, entry.toModel());
  void set(Iterable<StrokeOf> entries) =>
      setModels([for (final entry in entries) entry.toModel()]);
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
    _path.field('color', holderOf: (Stroke model) => model.color),
  );
  OdbSortedColumn<R, double> get weight => OdbSortedColumn<R, double>(
    _path.field('weight', holderOf: (Stroke model) => model.weight),
    compare: Comparable.compare,
  );
}

extension $StrokeQueries on FilesOdb<Stroke> {
  OdbQuery<Stroke, $StrokeFields<Stroke>> get query =>
      queryWith($StrokeFields(OdbPath.of<Stroke>()));
  OdbQuery<Stroke, $StrokeFields<Stroke>> where(
    OdbCondition<Stroke> Function($StrokeFields<Stroke> fields) condition,
  ) => query.where(condition);
  OdbQuery<Stroke, $StrokeFields<Stroke>> orderBy(
    OdbOrder<Stroke> Function($StrokeFields<Stroke> fields) order,
  ) => query.orderBy(order);
}

final OdbModelType<TextContent> _$TextContentType = OdbModelType(
  'TextContent',
  TextContent.new,
  () => [
    OdbValueField<TextContent, String>(
      'characters',
      (TextContent model) => model.characters,
      const OdbStringCodec(),
    ),
    OdbValueField<TextContent, String>(
      'style',
      (TextContent model) => model.style,
      const OdbStringCodec(),
      isAttribute: true,
      isRequired: false,
    ),
    OdbValueField<TextContent, String>(
      'fontFamily',
      (TextContent model) => model.fontFamily,
      const OdbStringCodec(),
      isAttribute: true,
      isRequired: false,
    ),
    OdbValueField<TextContent, double>(
      'fontSize',
      (TextContent model) => model.fontSize,
      const OdbDoubleCodec(),
      isAttribute: true,
      isRequired: false,
    ),
  ],
  rootName: 'textContent',
);
TextContent readTextContent(XmlElement element) =>
    readXmlModel(_$TextContentType, element);

extension $TextContentOdb on TextContent {
  static OdbModelType<TextContent> get odbType => _$TextContentType;
  XmlElement toXml() => writeXmlModel(_$TextContentType, this);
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
  void addAll(Iterable<TextContentOf> entries) =>
      addAllModels([for (final entry in entries) entry.toModel()]);
  void insert(int index, TextContentOf entry) =>
      insertModel(index, entry.toModel());
  void set(Iterable<TextContentOf> entries) =>
      setModels([for (final entry in entries) entry.toModel()]);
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
    _path.field(
      'characters',
      holderOf: (TextContent model) => model.characters,
    ),
  );
  OdbStringColumn<R> get style => OdbStringColumn<R>(
    _path.field('style', holderOf: (TextContent model) => model.style),
  );
  OdbStringColumn<R> get fontFamily => OdbStringColumn<R>(
    _path.field(
      'fontFamily',
      holderOf: (TextContent model) => model.fontFamily,
    ),
  );
  OdbSortedColumn<R, double> get fontSize => OdbSortedColumn<R, double>(
    _path.field('fontSize', holderOf: (TextContent model) => model.fontSize),
    compare: Comparable.compare,
  );
}

extension $TextContentQueries on FilesOdb<TextContent> {
  OdbQuery<TextContent, $TextContentFields<TextContent>> get query =>
      queryWith($TextContentFields(OdbPath.of<TextContent>()));
  OdbQuery<TextContent, $TextContentFields<TextContent>> where(
    OdbCondition<TextContent> Function($TextContentFields<TextContent> fields)
    condition,
  ) => query.where(condition);
  OdbQuery<TextContent, $TextContentFields<TextContent>> orderBy(
    OdbOrder<TextContent> Function($TextContentFields<TextContent> fields)
    order,
  ) => query.orderBy(order);
}

final OdbModelType<AutoLayout> _$AutoLayoutType = OdbModelType(
  'AutoLayout',
  AutoLayout.new,
  () => [
    OdbValueField<AutoLayout, LayoutDirection>(
      'direction',
      (AutoLayout model) => model.direction,
      const OdbEnumCodec<LayoutDirection>(LayoutDirection.values),
      isAttribute: true,
    ),
    OdbValueField<AutoLayout, double>(
      'gap',
      (AutoLayout model) => model.gap,
      const OdbDoubleCodec(),
      isAttribute: true,
    ),
    OdbValueField<AutoLayout, double>(
      'padding',
      (AutoLayout model) => model.padding,
      const OdbDoubleCodec(),
      isAttribute: true,
    ),
  ],
  rootName: 'autoLayout',
);
AutoLayout readAutoLayout(XmlElement element) =>
    readXmlModel(_$AutoLayoutType, element);

extension $AutoLayoutOdb on AutoLayout {
  static OdbModelType<AutoLayout> get odbType => _$AutoLayoutType;
  XmlElement toXml() => writeXmlModel(_$AutoLayoutType, this);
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
  void addAll(Iterable<AutoLayoutOf> entries) =>
      addAllModels([for (final entry in entries) entry.toModel()]);
  void insert(int index, AutoLayoutOf entry) =>
      insertModel(index, entry.toModel());
  void set(Iterable<AutoLayoutOf> entries) =>
      setModels([for (final entry in entries) entry.toModel()]);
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
  OdbEnumColumn<R, LayoutDirection> get direction =>
      OdbEnumColumn<R, LayoutDirection>(
        _path.field(
          'direction',
          holderOf: (AutoLayout model) => model.direction,
        ),
      );
  OdbSortedColumn<R, double> get gap => OdbSortedColumn<R, double>(
    _path.field('gap', holderOf: (AutoLayout model) => model.gap),
    compare: Comparable.compare,
  );
  OdbSortedColumn<R, double> get padding => OdbSortedColumn<R, double>(
    _path.field('padding', holderOf: (AutoLayout model) => model.padding),
    compare: Comparable.compare,
  );
}

extension $AutoLayoutQueries on FilesOdb<AutoLayout> {
  OdbQuery<AutoLayout, $AutoLayoutFields<AutoLayout>> get query =>
      queryWith($AutoLayoutFields(OdbPath.of<AutoLayout>()));
  OdbQuery<AutoLayout, $AutoLayoutFields<AutoLayout>> where(
    OdbCondition<AutoLayout> Function($AutoLayoutFields<AutoLayout> fields)
    condition,
  ) => query.where(condition);
  OdbQuery<AutoLayout, $AutoLayoutFields<AutoLayout>> orderBy(
    OdbOrder<AutoLayout> Function($AutoLayoutFields<AutoLayout> fields) order,
  ) => query.orderBy(order);
}

final OdbModelType<Canvas> _$CanvasType = OdbModelType(
  'Canvas',
  Canvas.new,
  () => [
    OdbValueField<Canvas, String>(
      'background',
      (Canvas model) => model.background,
      const OdbStringCodec(),
      isAttribute: true,
    ),
    OdbModelListField<Canvas, Layer>(
      'layers',
      (Canvas model) => model.layers,
      'layer',
      $LayerOdb.odbType,
    ),
  ],
  rootName: 'canvas',
);
Canvas readCanvas(XmlElement element) => readXmlModel(_$CanvasType, element);

extension $CanvasOdb on Canvas {
  static OdbModelType<Canvas> get odbType => _$CanvasType;
  XmlElement toXml() => writeXmlModel(_$CanvasType, this);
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
  void addAll(Iterable<CanvasOf> entries) =>
      addAllModels([for (final entry in entries) entry.toModel()]);
  void insert(int index, CanvasOf entry) => insertModel(index, entry.toModel());
  void set(Iterable<CanvasOf> entries) =>
      setModels([for (final entry in entries) entry.toModel()]);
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
    _path.field('background', holderOf: (Canvas model) => model.background),
  );
}

extension $CanvasQueries on FilesOdb<Canvas> {
  OdbQuery<Canvas, $CanvasFields<Canvas>> get query =>
      queryWith($CanvasFields(OdbPath.of<Canvas>()));
  OdbQuery<Canvas, $CanvasFields<Canvas>> where(
    OdbCondition<Canvas> Function($CanvasFields<Canvas> fields) condition,
  ) => query.where(condition);
  OdbQuery<Canvas, $CanvasFields<Canvas>> orderBy(
    OdbOrder<Canvas> Function($CanvasFields<Canvas> fields) order,
  ) => query.orderBy(order);
}

final OdbModelType<Comment> _$CommentType = OdbModelType(
  'Comment',
  Comment.new,
  () => [
    OdbValueField<Comment, String>(
      'author',
      (Comment model) => model.author,
      const OdbStringCodec(),
      isAttribute: true,
    ),
    OdbValueField<Comment, DateTime>(
      'at',
      (Comment model) => model.at,
      const OdbDateTimeCodec(),
      isAttribute: true,
    ),
    OdbValueField<Comment, double>(
      'x',
      (Comment model) => model.x,
      const OdbDoubleCodec(),
      isAttribute: true,
    ),
    OdbValueField<Comment, double>(
      'y',
      (Comment model) => model.y,
      const OdbDoubleCodec(),
      isAttribute: true,
    ),
    OdbValueField<Comment, String>(
      'layer',
      (Comment model) => model.layer,
      const OdbStringCodec(),
      isAttribute: true,
      isRequired: false,
    ),
    OdbValueField<Comment, bool>(
      'resolved',
      (Comment model) => model.resolved,
      const OdbBoolCodec(),
      isAttribute: true,
      isRequired: false,
    ),
    OdbValueField<Comment, String>(
      'text',
      (Comment model) => model.text,
      const OdbStringCodec(),
    ),
    OdbModelListField<Comment, Reply>(
      'replies',
      (Comment model) => model.replies,
      'reply',
      $ReplyOdb.odbType,
    ),
  ],
  rootName: 'comment',
);
Comment readComment(XmlElement element) => readXmlModel(_$CommentType, element);

extension $CommentOdb on Comment {
  static OdbModelType<Comment> get odbType => _$CommentType;
  XmlElement toXml() => writeXmlModel(_$CommentType, this);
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
  void addAll(Iterable<CommentOf> entries) =>
      addAllModels([for (final entry in entries) entry.toModel()]);
  void insert(int index, CommentOf entry) =>
      insertModel(index, entry.toModel());
  void set(Iterable<CommentOf> entries) =>
      setModels([for (final entry in entries) entry.toModel()]);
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
    _path.field('author', holderOf: (Comment model) => model.author),
  );
  OdbSortedColumn<R, DateTime> get at => OdbSortedColumn<R, DateTime>(
    _path.field('at', holderOf: (Comment model) => model.at),
    compare: Comparable.compare,
  );
  OdbSortedColumn<R, double> get x => OdbSortedColumn<R, double>(
    _path.field('x', holderOf: (Comment model) => model.x),
    compare: Comparable.compare,
  );
  OdbSortedColumn<R, double> get y => OdbSortedColumn<R, double>(
    _path.field('y', holderOf: (Comment model) => model.y),
    compare: Comparable.compare,
  );
  OdbStringColumn<R> get layer => OdbStringColumn<R>(
    _path.field('layer', holderOf: (Comment model) => model.layer),
  );
  OdbBoolColumn<R> get resolved => OdbBoolColumn<R>(
    _path.field('resolved', holderOf: (Comment model) => model.resolved),
  );
  OdbStringColumn<R> get text => OdbStringColumn<R>(
    _path.field('text', holderOf: (Comment model) => model.text),
  );
}

extension $CommentQueries on FilesOdb<Comment> {
  OdbQuery<Comment, $CommentFields<Comment>> get query =>
      queryWith($CommentFields(OdbPath.of<Comment>()));
  OdbQuery<Comment, $CommentFields<Comment>> where(
    OdbCondition<Comment> Function($CommentFields<Comment> fields) condition,
  ) => query.where(condition);
  OdbQuery<Comment, $CommentFields<Comment>> orderBy(
    OdbOrder<Comment> Function($CommentFields<Comment> fields) order,
  ) => query.orderBy(order);
}

final OdbModelType<Reply> _$ReplyType = OdbModelType(
  'Reply',
  Reply.new,
  () => [
    OdbValueField<Reply, String>(
      'author',
      (Reply model) => model.author,
      const OdbStringCodec(),
      isAttribute: true,
    ),
    OdbValueField<Reply, DateTime>(
      'at',
      (Reply model) => model.at,
      const OdbDateTimeCodec(),
      isAttribute: true,
    ),
    OdbValueField<Reply, String>(
      'text',
      (Reply model) => model.text,
      const OdbStringCodec(),
    ),
  ],
  rootName: 'reply',
);
Reply readReply(XmlElement element) => readXmlModel(_$ReplyType, element);

extension $ReplyOdb on Reply {
  static OdbModelType<Reply> get odbType => _$ReplyType;
  XmlElement toXml() => writeXmlModel(_$ReplyType, this);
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
  void addAll(Iterable<ReplyOf> entries) =>
      addAllModels([for (final entry in entries) entry.toModel()]);
  void insert(int index, ReplyOf entry) => insertModel(index, entry.toModel());
  void set(Iterable<ReplyOf> entries) =>
      setModels([for (final entry in entries) entry.toModel()]);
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
    _path.field('author', holderOf: (Reply model) => model.author),
  );
  OdbSortedColumn<R, DateTime> get at => OdbSortedColumn<R, DateTime>(
    _path.field('at', holderOf: (Reply model) => model.at),
    compare: Comparable.compare,
  );
  OdbStringColumn<R> get text => OdbStringColumn<R>(
    _path.field('text', holderOf: (Reply model) => model.text),
  );
}

extension $ReplyQueries on FilesOdb<Reply> {
  OdbQuery<Reply, $ReplyFields<Reply>> get query =>
      queryWith($ReplyFields(OdbPath.of<Reply>()));
  OdbQuery<Reply, $ReplyFields<Reply>> where(
    OdbCondition<Reply> Function($ReplyFields<Reply> fields) condition,
  ) => query.where(condition);
  OdbQuery<Reply, $ReplyFields<Reply>> orderBy(
    OdbOrder<Reply> Function($ReplyFields<Reply> fields) order,
  ) => query.orderBy(order);
}

final class $DesignFile implements DesignFile {
  $DesignFile();
  final _slot = OdbTreeSlot('DesignFile');
  OdbTreeRoot get _root => _slot.root;
  String get _folder => _root.folder;
  late final OdbExists _exists = _root.isExists;
  @override
  late final FileOdb<Document> document = FileOdb(
    _folder,
    'document.xml',
    read: readDocument,
    write: (model) => model.toXml(),
    empty: Document.new,
    root: _root,
    codec: OdbFileCodec<Document>($DocumentOdb.odbType),
  );
  @override
  late final DesignSystem system = $DesignSystem(
    _root,
    folderAt(_folder, 'system'),
  );
  @override
  late final FileOdb<Sharing?> sharing = FileOdb(
    _folder,
    'sharing.xml',
    read: readSharing,
    write: (model) => model!.toXml(),
    empty: () => null,
    root: _root,
    sealed: (model) => model?.sealedPlaces() ?? const [],
    codec: OdbFileCodec<Sharing>($SharingOdb.odbType),
  );
  late final FoldersOdb<Page> _pages = FoldersOdb(
    _folder,
    'pages',
    (path) => $Page(_root, path),
    root: _root,
  );
  @override
  Page page(String key) => _pages[key];
  Iterable<FileOdb<Object?>> treeSealedFiles() sync* {
    yield sharing;
  }

  Iterable<FileOdb<Object?>> treeFiles() sync* {
    yield document;
    yield* (system as $DesignSystem).treeFiles();
    yield sharing;
    for (final key in _pages.keys) {
      yield* (_pages[key] as $Page).treeFiles();
    }
  }

  late final _watch = _root.watchOf<DesignFileContent>(
    () => _root.stampOf(_folder),
    _read,
  );
  DesignFileContent _read() {
    final snapshot = OdbSnapshot();
    final content = DesignFileContent.readFrom(this, snapshot);
    snapshot.saveWith(_root.autosave, (write) => content._writeTo(this, write));
    content._live(snapshot.edited);
    return content;
  }
}

extension $DesignFileTree on DesignFile {
  FoldersOdb<Page> get pages => (this as $DesignFile)._pages;
  DesignFileContent getSync() => (this as $DesignFile)._read();
  Future<DesignFileContent> get() async => getSync();
  DesignFileContent get value => (this as $DesignFile)._watch.value;
  Stream<DesignFileContent> get stream => (this as $DesignFile)._watch.stream;
  OdbExists get isExists => (this as $DesignFile)._exists;
  OdbFlag get isInitialized => (this as $DesignFile)._slot.isInitialized;
  Stream<OdbSaveState> get saveState =>
      (this as $DesignFile)._root.autosave.states;
  Future<void> flush() => (this as $DesignFile)._root.autosave.flush();
  Future<R> transaction<R>(Future<R> Function(DesignFile tx) body) =>
      (this as $DesignFile)._root.transaction(() => body(this));
  Future<void> close() => (this as $DesignFile)._slot.close();
  bool get isClosed => (this as $DesignFile)._slot.isClosed;
  Future<bool> initialize({
    required String path,
    String? privateKey,
    OdbWriter? writer,
    List<OdbMigration<DesignFileContent>> migrations = const [],
  }) => (this as $DesignFile)._slot.initialize(
    path: path,
    privateKey: privateKey,
    writer: writer,
    migrations: migrations,
    readContent: (snapshot) {
      final tree = this as $DesignFile;
      final content = DesignFileContent.readFrom(tree, snapshot);
      snapshot.collectWith((write) => content._writeTo(tree, write));
      return content;
    },
    sealing: (keys) =>
        OdbTreeCrypto(keys, (this as $DesignFile).treeSealedFiles),
  );
  OdbLayout get layout => const OdbLayout([
    OdbLayoutFile('crypto.xml', 'OdbCrypto', isOptional: true),
    OdbLayoutFile('document.xml', 'Document'),
    OdbLayoutFile('system/styles.xml', 'Styles'),
    OdbLayoutFile('system/components/{key}.xml', 'Component', isOptional: true),
    OdbLayoutFile('sharing.xml', 'Sharing', isOptional: true),
    OdbLayoutFile('pages/{page}/canvas.xml', 'Canvas', isOptional: true),
    OdbLayoutFile(
      'pages/{page}/comments/{key}.xml',
      'Comment',
      isOptional: true,
    ),
  ]);
  Future<void> rotateKey({required String privateKey}) => OdbTreeCrypto(
    (this as $DesignFile)._root.crypto,
    (this as $DesignFile).treeSealedFiles,
  ).rotate(privateKey: privateKey);
  Future<int> resetKeys() => OdbTreeCrypto(
    (this as $DesignFile)._root.crypto,
    (this as $DesignFile).treeSealedFiles,
  ).reset();
  Future<void> create({
    required DocumentOf document,
    required DesignSystemOf system,
    SharingOf? sharing,
    List<PageOf> pages = const [],
  }) =>
      createFiles((this as $DesignFile)._root, (this as $DesignFile)._folder, [
        OdbNewFile(this.document, document.toModel()),
        OdbNewFile(this.system.styles, system.styles.toModel()),
        for (final systemComponentsEntry in system.components)
          OdbNewFile(
            this.system.components[systemComponentsEntry.key],
            systemComponentsEntry.value.toModel(),
          ),
        if (sharing case final sharing?)
          OdbNewFile(this.sharing, sharing.toModel()),
        for (final pagesEntry in pages) ...[
          OdbNewFile(page(pagesEntry.key).canvas, pagesEntry.canvas.toModel()),
          for (final pagesCommentsEntry in pagesEntry.comments)
            OdbNewFile(
              page(pagesEntry.key).comments[pagesCommentsEntry.key],
              pagesCommentsEntry.value.toModel(),
            ),
        ],
      ]);
  List<String> check() => [
    for (final path in layout.unknownFiles((this as $DesignFile)._folder))
      '$path is read by no part of the tree.',
  ];
  Future<void> exportXml({required String path}) => exportFiles(
    (this as $DesignFile).treeFiles(),
    from: (this as $DesignFile)._root.folder,
    to: path,
  );
}

final class DesignFileContent {
  DesignFileContent() {
    registerContent(
      this,
      write: (tree, write) => _writeTo(tree as DesignFile, write),
      live: _live,
    );
  }
  factory DesignFileContent.readFrom(DesignFile tree, OdbSnapshot snapshot) {
    final content = DesignFileContent()
      ..document.setModel(snapshot.read(tree.document))
      ..system = DesignSystemContent.readFrom(tree.system, snapshot)
      ..sharing.setModel(snapshot.read(tree.sharing));
    for (final key in snapshot.keysOf(tree.pages, tree.pages.keys)) {
      content._page.put(key, PageContent.readFrom(tree.page(key), snapshot));
    }
    return content;
  }
  final document = OdbFileContent<Document, DocumentOf>(
    Document(),
    (description) => description.toModel(),
  );
  DesignSystemContent system = DesignSystemContent();
  final sharing = OdbFileContent<Sharing?, SharingOf?>(
    null,
    (description) => description?.toModel(),
  );
  final _page = OdbFolders(PageContent.new);
  PageContent page(String key) => _page(key);
  void remove() => OdbFolders.remove(this);
  void _writeTo(DesignFile tree, OdbTreeWrite write) {
    write
      ..file(tree.document, document.value)
      ..file(tree.sharing, sharing.value);
    writeContent(system, tree.system, write);
    for (final key in write.keys(tree.pages, _page.keys)) {
      if (_page.contentOf(key) case final folder?) {
        writeContent(folder, tree.page(key), write);
      } else {
        write.removed(tree.pages, key);
      }
    }
  }

  void _live(void Function() onEdited) {
    document.onEdited = onEdited;
    liveContent(system, onEdited);
    sharing.onEdited = onEdited;
    _page.live(onEdited, (folder) => liveContent(folder, onEdited));
  }
}

final class $DesignSystem implements DesignSystem {
  $DesignSystem(this._root, this._folder);
  final OdbTreeRoot _root;
  final String _folder;
  late final OdbExists _exists = _root.existsOf(_folder);
  @override
  late final FileOdb<Styles> styles = FileOdb(
    _folder,
    'styles.xml',
    read: readStyles,
    write: (model) => model.toXml(),
    empty: Styles.new,
    root: _root,
    codec: OdbFileCodec<Styles>($StylesOdb.odbType),
  );
  @override
  late final FilesOdb<Component> components = FilesOdb(
    _folder,
    'components/{key}.xml',
    read: readComponent,
    write: (model) => model.toXml(),
    root: _root,
    codec: OdbFileCodec<Component>($ComponentOdb.odbType),
  );
  Iterable<FileOdb<Object?>> treeFiles() sync* {
    yield styles;
    for (final key in components.keys) {
      yield components[key];
    }
  }

  late final _watch = _root.watchOf<DesignSystemContent>(
    () => _root.stampOf(_folder),
    _read,
  );
  DesignSystemContent _read() {
    final snapshot = OdbSnapshot();
    final content = DesignSystemContent.readFrom(this, snapshot);
    snapshot.saveWith(_root.autosave, (write) => content._writeTo(this, write));
    content._live(snapshot.edited);
    return content;
  }
}

extension $DesignSystemTree on DesignSystem {
  DesignSystemContent getSync() => (this as $DesignSystem)._read();
  Future<DesignSystemContent> get() async => getSync();
  DesignSystemContent get value => (this as $DesignSystem)._watch.value;
  Stream<DesignSystemContent> get stream =>
      (this as $DesignSystem)._watch.stream;
  OdbExists get isExists => (this as $DesignSystem)._exists;
  OdbLayout get layout => const OdbLayout([
    OdbLayoutFile('styles.xml', 'Styles'),
    OdbLayoutFile('components/{key}.xml', 'Component', isOptional: true),
  ]);
  Future<void> create({
    required StylesOf styles,
    List<ComponentsOf> components = const [],
  }) => createFiles(
    (this as $DesignSystem)._root,
    (this as $DesignSystem)._folder,
    [
      OdbNewFile(this.styles, styles.toModel()),
      for (final componentsEntry in components)
        OdbNewFile(
          this.components[componentsEntry.key],
          componentsEntry.value.toModel(),
        ),
    ],
  );
  List<String> check() => [
    for (final path in layout.unknownFiles((this as $DesignSystem)._folder))
      '$path is read by no part of the tree.',
  ];
  Future<void> exportXml({required String path}) => exportFiles(
    (this as $DesignSystem).treeFiles(),
    from: (this as $DesignSystem)._root.folder,
    to: path,
  );
}

final class DesignSystemContent {
  DesignSystemContent() {
    registerContent(
      this,
      write: (tree, write) => _writeTo(tree as DesignSystem, write),
      live: _live,
    );
  }
  factory DesignSystemContent.readFrom(
    DesignSystem tree,
    OdbSnapshot snapshot,
  ) {
    final content = DesignSystemContent()
      ..styles.setModel(snapshot.read(tree.styles));
    for (final key in snapshot.keysOf(tree.components, tree.components.keys)) {
      if (snapshot.read(tree.components[key]) case final model?) {
        content._components.put(key, model);
      }
    }
    return content;
  }
  final styles = OdbFileContent<Styles, StylesOf>(
    Styles(),
    (description) => description.toModel(),
  );
  final _components = OdbEntries<Component, ComponentOf>(
    (description) => description.toModel(),
  );
  OdbEntry<Component, ComponentOf> components(String key) => _components(key);
  void remove() => OdbFolders.remove(this);
  void _writeTo(DesignSystem tree, OdbTreeWrite write) {
    write.file(tree.styles, styles.value);
    for (final key in write.keys(tree.components, _components.keys)) {
      write.file(tree.components[key], _components.modelOf(key));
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
  $Page(this._root, this._folder);
  final OdbTreeRoot _root;
  final String _folder;
  late final OdbExists _exists = _root.existsOf(_folder);
  @override
  late final FileOdb<Canvas> canvas = FileOdb(
    _folder,
    'canvas.xml',
    read: readCanvas,
    write: (model) => model.toXml(),
    empty: Canvas.new,
    root: _root,
    codec: OdbFileCodec<Canvas>($CanvasOdb.odbType),
  );
  @override
  late final FilesOdb<Comment> comments = FilesOdb(
    _folder,
    'comments/{key}.xml',
    read: readComment,
    write: (model) => model.toXml(),
    root: _root,
    codec: OdbFileCodec<Comment>($CommentOdb.odbType),
  );
  Iterable<FileOdb<Object?>> treeFiles() sync* {
    yield canvas;
    for (final key in comments.keys) {
      yield comments[key];
    }
  }

  late final _watch = _root.watchOf<PageContent>(
    () => _root.stampOf(_folder),
    _read,
  );
  PageContent _read() {
    final snapshot = OdbSnapshot();
    final content = PageContent.readFrom(this, snapshot);
    snapshot.saveWith(_root.autosave, (write) => content._writeTo(this, write));
    content._live(snapshot.edited);
    return content;
  }
}

extension $PageTree on Page {
  PageContent getSync() => (this as $Page)._read();
  Future<PageContent> get() async => getSync();
  PageContent get value => (this as $Page)._watch.value;
  Stream<PageContent> get stream => (this as $Page)._watch.stream;
  OdbExists get isExists => (this as $Page)._exists;
  OdbLayout get layout => const OdbLayout([
    OdbLayoutFile('canvas.xml', 'Canvas'),
    OdbLayoutFile('comments/{key}.xml', 'Comment', isOptional: true),
  ]);
  Future<void> create({
    required CanvasOf canvas,
    List<CommentsOf> comments = const [],
  }) => createFiles((this as $Page)._root, (this as $Page)._folder, [
    OdbNewFile(this.canvas, canvas.toModel()),
    for (final commentsEntry in comments)
      OdbNewFile(
        this.comments[commentsEntry.key],
        commentsEntry.value.toModel(),
      ),
  ]);
  List<String> check() => [
    for (final path in layout.unknownFiles((this as $Page)._folder))
      '$path is read by no part of the tree.',
  ];
  Future<void> exportXml({required String path}) => exportFiles(
    (this as $Page).treeFiles(),
    from: (this as $Page)._root.folder,
    to: path,
  );
}

final class PageContent {
  PageContent() {
    registerContent(
      this,
      write: (tree, write) => _writeTo(tree as Page, write),
      live: _live,
    );
  }
  factory PageContent.readFrom(Page tree, OdbSnapshot snapshot) {
    final content = PageContent()..canvas.setModel(snapshot.read(tree.canvas));
    for (final key in snapshot.keysOf(tree.comments, tree.comments.keys)) {
      if (snapshot.read(tree.comments[key]) case final model?) {
        content._comments.put(key, model);
      }
    }
    return content;
  }
  final canvas = OdbFileContent<Canvas, CanvasOf>(
    Canvas(),
    (description) => description.toModel(),
  );
  final _comments = OdbEntries<Comment, CommentOf>(
    (description) => description.toModel(),
  );
  OdbEntry<Comment, CommentOf> comments(String key) => _comments(key);
  void remove() => OdbFolders.remove(this);
  void _writeTo(Page tree, OdbTreeWrite write) {
    write.file(tree.canvas, canvas.value);
    for (final key in write.keys(tree.comments, _comments.keys)) {
      write.file(tree.comments[key], _comments.modelOf(key));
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
