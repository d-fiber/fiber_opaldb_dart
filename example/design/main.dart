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

import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:opaldb/opaldb.dart';
import 'package:path/path.dart' as p;

import 'models/canvas.dart';
import 'models/layer.dart';
import 'models/sharing.dart';
import 'tree/design_file.dart';

/// Plays a morning of two designers, Ana and Ray, on one design file, and
/// prints what each of them sees; with `--keep`, the folders of both
/// copies, of the relay and of the export stay on disk to be opened.
///
/// ```sh
/// dart run example/design/main.dart --keep
/// ```
Future<void> main(List<String> arguments) =>
    play(stdout.writeln, keep: arguments.contains('--keep'));

/// Plays the morning and hands each line it prints to [say]: Ana creates
/// the file from its descriptions, Ray joins through a relay and follows
/// the home page by its `stream` until it arrives, since a page read while
/// its file is missing is not live, both edit the
/// same frame at the same time, Ray answers a comment offline while Ana
/// changes the brand colour, and both end on the same file; the pictures
/// of `example/design/assets/` reach Ray and are listed as each copy keeps
/// them in its `.assets` folder, packed by zstd in the background, the
/// invitation link does not reach him,
/// and the canvas is exported as XML.
///
/// Every folder lives in the temporary folder of the system and is removed
/// at the end, whatever happens, unless [keep] is set.
Future<void> play(void Function(String line) say, {bool keep = false}) async {
  final root = Directory.systemTemp.createTempSync('launch.design');
  final connections = <OdbConnection>[];
  try {
    final assets = await _assetsFolder();
    final key = OdbKeyPair.generate().privateKey;
    final relay = OdbRelay(p.join(root.path, 'relay'));
    final ana = await _open(p.join(root.path, 'ana'), privateKey: key);
    final ray = await _open(p.join(root.path, 'ray'));

    await ana.create(
      document: DocumentOf(
        name: 'Launch site',
        createdAt: DateTime.utc(2026, 11, 22, 9),
        pages: const ['home', 'pricing'],
      ),
      system: _designSystem(assets),
      pages: [
        PageOf(
          key: 'home',
          canvas: CanvasOf(
            background: '#F5F5F5',
            layers: [_landing(assets)],
          ),
          comments: [
            CommentsOf(
              key: 'c1',
              value: CommentOf(
                author: 'Ana',
                at: DateTime.utc(2026, 11, 22, 9, 5),
                x: 180,
                y: 120,
                layer: '1:2',
                text: 'Is the title too long on a phone?',
              ),
            ),
          ],
        ),
        const PageOf(
          key: 'pricing',
          canvas: CanvasOf(background: '#F5F5F5'),
        ),
      ],
      sharing: const SharingOf(
        link: 'https://design.example/invite/7f3c9a2e',
        roles: {'Ana': Role.owner, 'Ray': Role.editor},
      ),
    );
    say('Ana creates "${ana.document.getSync().name.value}"');

    connections
      ..add(_plug(ana, relay))
      ..add(_plug(ray, relay));
    final rayHome = await ray
        .page('home')
        .canvas
        .stream
        .firstWhere((canvas) => canvas.layers.isNotEmpty)
        .timeout(const Duration(seconds: 10));
    say('Ray joins and sees the home page:');
    _outline(rayHome).forEach(say);

    final anaHome = ana.page('home').canvas.getSync();
    _layer(anaHome, '1:1').name.set('Landing / Desktop');
    _layer(anaHome, '1:4').y.set(336);
    _layer(anaHome, '1:1').children.add(
      LayerOf(
        id: '1:6',
        name: 'Logos',
        kind: LayerKind.rectangle,
        x: 96,
        y: 640,
        width: 600,
        height: 48,
        fills: [_picture(assets, 'logos.svg')],
      ),
    );
    _layer(rayHome, '1:2').text.value!.characters.set('Ship designs together');
    _layer(rayHome, '1:1').children.add(
      const LayerOf(
        id: '1:7',
        name: 'Quote',
        kind: LayerKind.text,
        x: 96,
        y: 720,
        width: 600,
        height: 48,
        text: TextContentOf(
          characters: '"We shipped the launch in a week."',
          style: 'body',
        ),
      ),
    );
    await _until(
      () =>
          _same(anaHome, rayHome) &&
          _layer(rayHome, '1:1').children.length == 6,
    );
    say('Both edit the frame at once, and both see:');
    _outline(anaHome).forEach(say);

    await connections.removeLast().close();
    ray.page('home').comments['c1'].getSync()!
      ..resolved.set(true)
      ..replies.add(
        ReplyOf(
          author: 'Ray',
          at: DateTime.utc(2026, 11, 22, 10, 40),
          text: 'Shorter now, and it holds on two lines.',
        ),
      );
    final anaStyles = ana.system.styles.getSync();
    anaStyles.colors.key('brand').value!.hex.set('#5B3DF5');
    await Future.wait([ana.flush(), ray.flush()]);
    say(
      'Ray, offline, resolves the comment; Ana sees it resolved yet: '
      '${ana.page('home').comments['c1'].getSync()!.resolved.value ?? false}',
    );

    connections.add(_plug(ray, relay));
    final rayStyles = ray.system.styles.getSync();
    final anaThread = ana.page('home').comments['c1'].getSync()!;
    await _until(
      () =>
          rayStyles.colors.key('brand').value!.hex.value == '#5B3DF5' &&
          (anaThread.resolved.value ?? false),
    );
    say(
      'Back online, Ray sees the brand colour '
      '${rayStyles.colors.key('brand').value!.hex.value}, and Ana the reply: '
      '"${anaThread.replies.single.text.value}"',
    );

    final rayButton = ray.system.components['button'].getSync()!.root.value;
    final rayPictures = [
      for (final layer in [
        ..._every(rayHome.layers),
        ..._every([rayButton]),
      ])
        for (final fill in layer.fills)
          if (fill.image.value case final image?) image,
    ];
    await Future.wait(rayPictures.map((picture) => picture.fetch()));
    say('The pictures reach Ray, each read from his own copy:');
    for (final picture in rayPictures) {
      say(
        '  ${picture.name}, ${picture.type}, ${picture.readBytes().length} '
        'bytes, ${picture.sha256.substring(0, 12)}',
      );
    }
    for (final copy in ['ana', 'ray']) {
      say('$copy/.assets on disk:');
      await _packed(p.join(root.path, copy));
      _assetsOn(p.join(root.path, copy), rayPictures).forEach(say);
    }

    final rayLink = ray.sharing.getSync()!.link;
    say(
      'Ana reads the invitation link: ${ana.sharing.getSync()!.link.value}; '
      'Ray, without the key, can open it: ${rayLink.isOpen}',
    );
    say('Both designers see the same file: ${_same(anaHome, rayHome)}');

    final export = p.join(root.path, 'export');
    await ana.exportXml(path: export);
    say('--- pages/home/canvas.xml, as Ana exports it');
    say(File(p.join(export, 'pages', 'home', 'canvas.xml')).readAsStringSync());
    if (keep) {
      say(
        'The folders stay in ${root.path}: ana/ and ray/, each with its '
        '.assets, relay/ and export/',
      );
    }
  } finally {
    for (final connection in connections) {
      await connection.close();
    }
    if (!keep) root.deleteSync(recursive: true);
  }
}

/// The folder of the pictures of the example, `example/design/assets/` of
/// this package, found from the package itself so that the example runs
/// from any folder, and from its test.
Future<String> _assetsFolder() async {
  final library = await Isolate.resolvePackageUri(
    Uri.parse('package:opaldb/opaldb.dart'),
  );
  final package = p.dirname(p.dirname(library!.toFilePath()));
  return p.join(package, 'example', 'design', 'assets');
}

/// A fill that paints the picture [name] of [assets], an SVG file, whose
/// bytes the first save copies into the `.assets` folder of the tree.
FillOf _picture(String assets, String name) => FillOf(
  kind: FillKind.image,
  image: OdbAsset.file(File(p.join(assets, name)), type: 'image/svg+xml'),
);

/// One line per file of the `.assets` folder of the copy [folder], named
/// by the picture of [pictures] whose bytes it holds.
List<String> _assetsOn(String folder, List<OdbAsset> pictures) {
  final names = {for (final picture in pictures) picture.sha256: picture.name};
  return [
    for (final file in _assetFiles(folder))
      _assetLine(p.basename(file.path), file.lengthSync(), names),
  ];
}

/// The files of the `.assets` folder of the copy [folder], in the order
/// of their names, the hidden ones a packing or a transfer writes left out.
List<File> _assetFiles(String folder) => [
  for (final entity in Directory(p.join(folder, '.assets')).listSync())
    if (entity is File && !p.basename(entity.path).startsWith('.')) entity,
]..sort((a, b) => a.path.compareTo(b.path));

/// Waits, five seconds at most, until every file of the `.assets` folder
/// of the copy [folder] is kept in a packed form, its name ending in the
/// suffix of the form, which the tree writes in the background after a
/// save or a transfer; a file that does not compress stays plain, and the
/// wait then ends at the deadline.
Future<void> _packed(String folder) async {
  final deadline = DateTime.now().add(const Duration(seconds: 5));
  while (_assetFiles(
        folder,
      ).any((file) => !p.basename(file.path).contains('.')) &&
      DateTime.now().isBefore(deadline)) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

/// The line of the file of `.assets` named [file], its SHA-256 then the
/// suffix of its form, [size] bytes long, with the name [names] gives the
/// picture of those bytes.
String _assetLine(String file, int size, Map<String, String> names) {
  final sha256 = file.split('.').first;
  final form = file.substring(sha256.length);
  return '  ${sha256.substring(0, 12)}... kept '
      '${form.isEmpty ? 'plain' : 'as ${form.substring(1)}'}, $size bytes, '
      '${names[sha256] ?? 'named by no picture'}';
}

/// The colours, the text styles and the button of the design system, whose
/// arrow is the picture `arrow.svg` of [assets].
DesignSystemOf _designSystem(String assets) => DesignSystemOf(
  styles: const StylesOf(
    colors: {
      'brand': ColorStyleOf(name: 'Brand/Primary', hex: '#7B61FF'),
      'surface': ColorStyleOf(name: 'Surface', hex: '#FFFFFF'),
      'ink': ColorStyleOf(name: 'Ink', hex: '#1E1E1E'),
    },
    texts: {
      'display': TextStyleOf(
        name: 'Heading/Display',
        fontFamily: 'Inter',
        fontSize: 72,
        fontWeight: 700,
        lineHeight: 88,
      ),
      'body': TextStyleOf(
        name: 'Body',
        fontFamily: 'Inter',
        fontSize: 20,
        fontWeight: 400,
      ),
    },
  ),
  components: [
    ComponentsOf(
      key: 'button',
      value: ComponentOf(
        name: 'Button/Primary',
        description: 'The main call to action of a page.',
        root: LayerOf(
          id: 'c:1',
          name: 'Button',
          kind: LayerKind.frame,
          x: 0,
          y: 0,
          width: 184,
          height: 56,
          fills: [const FillOf(kind: FillKind.solid, style: 'brand')],
          layout: const AutoLayoutOf(
            direction: LayoutDirection.horizontal,
            gap: 8,
            padding: 16,
          ),
          children: [
            const LayerOf(
              id: 'c:2',
              name: 'Label',
              kind: LayerKind.text,
              x: 16,
              y: 16,
              width: 152,
              height: 24,
              text: TextContentOf(
                characters: 'Get started',
                style: 'body',
              ),
            ),
            LayerOf(
              id: 'c:3',
              name: 'Arrow',
              kind: LayerKind.rectangle,
              x: 144,
              y: 16,
              width: 24,
              height: 24,
              fills: [_picture(assets, 'arrow.svg')],
            ),
          ],
        ),
      ),
    ),
  ],
);

/// The landing frame of the home page: a title, a subtitle, an instance of
/// the button and the hero picture `hero.svg` of [assets].
LayerOf _landing(String assets) => LayerOf(
  id: '1:1',
  name: 'Landing',
  kind: LayerKind.frame,
  x: 0,
  y: 0,
  width: 1440,
  height: 900,
  fills: const [FillOf(kind: FillKind.solid, style: 'surface')],
  layout: const AutoLayoutOf(
    direction: LayoutDirection.vertical,
    gap: 32,
    padding: 96,
  ),
  children: [
    const LayerOf(
      id: '1:2',
      name: 'Title',
      kind: LayerKind.text,
      x: 96,
      y: 96,
      width: 960,
      height: 88,
      text: TextContentOf(characters: 'Ship designs faster', style: 'display'),
    ),
    const LayerOf(
      id: '1:3',
      name: 'Subtitle',
      kind: LayerKind.text,
      x: 96,
      y: 216,
      width: 720,
      height: 56,
      text: TextContentOf(
        characters: 'One file, every designer, live.',
        style: 'body',
      ),
    ),
    const LayerOf(
      id: '1:4',
      name: 'Get started',
      kind: LayerKind.instance,
      component: 'button',
      x: 96,
      y: 304,
      width: 184,
      height: 56,
    ),
    LayerOf(
      id: '1:5',
      name: 'Hero',
      kind: LayerKind.rectangle,
      x: 760,
      y: 96,
      width: 584,
      height: 708,
      fills: [_picture(assets, 'hero.svg')],
    ),
  ],
);

/// The design file of a designer whose copy lives at [path], made now,
/// who writes as a writer drawn now and opens the sealed link only with
/// [privateKey].
Future<DesignFile> _open(String path, {String? privateKey}) async {
  Directory(path).createSync();
  final file = DesignFile();
  await file.initialize(
    path: path,
    privateKey: privateKey,
    writer: await OdbWriter.generate(),
  );
  return file;
}

/// Connects [file] to [relay] through a pair of streams in memory, where
/// a real tool would use a web socket.
OdbConnection _plug(DesignFile file, OdbRelay relay) {
  final toRelay = StreamController<String>();
  final toFile = StreamController<String>();
  relay.connect(OdbChannel(send: toFile.add, receive: toRelay.stream));
  return file.sync.connect(
    OdbChannel(send: toRelay.add, receive: toFile.stream),
  );
}

/// Waits until [condition] holds, looking every ten milliseconds, and
/// throws a [TimeoutException] after ten seconds.
Future<void> _until(bool Function() condition) async {
  final deadline = DateTime.now().add(const Duration(seconds: 10));
  while (!condition()) {
    if (DateTime.now().isAfter(deadline)) {
      throw TimeoutException('the designers did not meet');
    }
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

/// Whether [a] and [b] show the same layers, at the same places, with the
/// same names and texts.
bool _same(Canvas a, Canvas b) =>
    _outline(a).join('\n') == _outline(b).join('\n');

/// The layer [id] of [canvas], wherever it is in the tree.
Layer _layer(Canvas canvas, String id) =>
    _every(canvas.layers).firstWhere((layer) => layer.id.value == id);

/// Every layer of [layers] and every layer they hold, parents first.
Iterable<Layer> _every(Iterable<Layer> layers) sync* {
  for (final layer in layers) {
    yield layer;
    yield* _every(layer.children);
  }
}

/// The layers of [canvas] as the layers panel lists them, one line each,
/// indented by depth.
List<String> _outline(Canvas canvas) => [
  for (final layer in canvas.layers) ..._lines(layer, 1),
];

/// The line of [layer] at [depth], then those of the layers it holds.
Iterable<String> _lines(Layer layer, int depth) sync* {
  final text = layer.text.value?.characters.value;
  yield '${'  ' * depth}${layer.kind.value.name} "${layer.name.value}" at '
      '${layer.x.value.round()},${layer.y.value.round()}'
      '${text == null ? '' : ': $text'}';
  for (final child in layer.children) {
    yield* _lines(child, depth + 1);
  }
}
