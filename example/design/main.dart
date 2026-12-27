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

import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';
import 'package:path/path.dart' as p;

import 'models/canvas.dart';
import 'models/layer.dart';
import 'models/sharing.dart';
import 'tree/design_file.dart';

/// Plays a morning of two designers, Ana and Ray, on one design file, and
/// prints what each of them sees; with `--keep`, the git remote, the
/// clones of both designers and the export stay on disk to be opened.
///
/// ```sh
/// dart run example/design/main.dart --keep
/// ```
Future<void> main(List<String> arguments) => play(say: stdout.writeln, isKept: arguments.contains('--keep'));

/// Plays the morning and hands each line it prints to [say]: Ana creates
/// the file from its descriptions in her clone of a git repository and
/// pushes it, Ray pulls and opens it, both edit the same frame at the same
/// time and merge through git, Ray answers a comment while Ana changes the
/// brand colour, and both end on the same file; the pictures
/// of `example/design/assets/` reach Ray and are listed as each copy keeps
/// them in its `.assets` folder, packed by zstd in the background, the
/// invitation link does not reach him,
/// and the canvas is exported as XML.
///
/// Every folder lives in the temporary folder of the system and is removed
/// at the end, whatever happens, unless [isKept] is set.
Future<void> play({required void Function(String line) say, bool isKept = false}) async {
  final root = Directory.systemTemp.createTempSync('launch.design');
  try {
    final assets = await _assetsFolder();
    final key = OdbKeyPair.generate().privateKey;
    final origin = p.join(root.path, 'origin.git');
    await _git(
      folder: root.path,
      arguments: [
        'init',
        '--quiet',
        '--bare',
        '--initial-branch=main',
        origin,
      ],
    );
    final anaClone = await _clone(origin: origin, folder: p.join(root.path, 'ana'), name: 'ana');
    final rayClone = await _clone(origin: origin, folder: p.join(root.path, 'ray'), name: 'ray');
    final ana = await _open(path: p.join(anaClone, 'launch.design'), privateKey: key);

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
    await _commitAndPush(file: ana, clone: anaClone, message: 'Create the launch site');

    await _pull(rayClone);
    final ray = await _open(path: p.join(rayClone, 'launch.design'));
    final rayHome = ray.page('home').canvas.getSync();
    say('Ray pulls and sees the home page:');
    _outline(rayHome).forEach(say);

    final anaHome = ana.page('home').canvas.getSync();
    _layer(canvas: anaHome, id: '1:1').name.set('Landing / Desktop');
    _layer(canvas: anaHome, id: '1:4').y.set(336);
    _layer(canvas: anaHome, id: '1:1').children.add(
      LayerOf(
        id: '1:6',
        name: 'Logos',
        kind: LayerKind.rectangle,
        x: 96,
        y: 640,
        width: 600,
        height: 48,
        fills: [_picture(assets: assets, name: 'logos.svg')],
      ),
    );
    _layer(canvas: rayHome, id: '1:2').text.value!.characters.set('Ship designs together');
    _layer(canvas: rayHome, id: '1:1').children.add(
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
    await _commitAndPush(file: ana, clone: anaClone, message: 'Rename the frame, add the logos');
    await _commitAndPush(file: ray, clone: rayClone, message: 'Retitle, add a quote');
    await _pull(anaClone);
    await _until(
      () => _same(a: anaHome, b: rayHome) && _layer(canvas: anaHome, id: '1:1').children.length == 6,
    );
    say('Both edit the frame at once, merge through git, and both see:');
    _outline(anaHome).forEach(say);

    ray.page('home').comments.key('c1').getSync()!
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
      'Ray resolves the comment on his branch; Ana sees it resolved yet: '
      '${ana.page('home').comments.key('c1').getSync()!.resolved.value ?? false}',
    );

    await _commitAndPush(file: ana, clone: anaClone, message: 'Change the brand colour');
    await _commitAndPush(file: ray, clone: rayClone, message: 'Resolve the comment');
    await _pull(anaClone);
    final rayStyles = ray.system.styles.getSync();
    final anaThread = ana.page('home').comments.key('c1').getSync()!;
    await _until(
      () => rayStyles.colors.key('brand').value!.hex.value == '#5B3DF5' && (anaThread.resolved.value ?? false),
    );
    say(
      'After the merge, Ray sees the brand colour '
      '${rayStyles.colors.key('brand').value!.hex.value}, and Ana the reply: '
      '"${anaThread.replies.single.text.value}"',
    );

    final rayButton = ray.system.components.key('button').getSync()!.root.value;
    final rayPictures = [
      for (final layer in [
        ..._every(rayHome.layers),
        ..._every([rayButton]),
      ])
        for (final fill in layer.fills)
          if (fill.image.value case final image?) image,
    ];
    await Future.wait(rayPictures.map((picture) => picture.fetch()));
    say('The pictures reach Ray through git, each read from his own clone:');
    for (final picture in rayPictures) {
      say(
        '  ${picture.name}, ${picture.type}, ${picture.readBytes().length} '
        'bytes, ${picture.sha256.substring(0, 12)}',
      );
    }
    for (final copy in [anaClone, rayClone]) {
      say('${p.basename(copy)}/launch.design/.assets on disk:');
      _assetsOn(folder: p.join(copy, 'launch.design'), pictures: rayPictures).forEach(say);
    }

    final rayLink = ray.sharing.getSync()!.link;
    say(
      'Ana reads the invitation link: ${ana.sharing.getSync()!.link.value}; '
      'Ray, without the key, can open it: ${rayLink.isUnsealed}',
    );
    say('Both designers see the same file: ${_same(a: anaHome, b: rayHome)}');

    final export = p.join(root.path, 'export');
    await ana.exportXml(path: export);
    say('--- pages/home/canvas.xml, as Ana exports it');
    say(File(p.join(export, 'pages', 'home', 'canvas.xml')).readAsStringSync());
    if (isKept) {
      say(
        'The folders stay in ${root.path}: origin.git, the clones ana/ and '
        'ray/, and export/',
      );
    }
  } finally {
    if (!isKept) root.deleteSync(recursive: true);
  }
}

/// Clones [origin] into [folder] for the designer [name].
Future<String> _clone({required String origin, required String folder, required String name}) async {
  await _git(folder: p.dirname(folder), arguments: ['clone', '--quiet', origin, folder]);
  await _git(folder: folder, arguments: ['config', 'user.name', name]);
  await _git(folder: folder, arguments: ['config', 'user.email', '$name@example.invalid']);
  await _git(folder: folder, arguments: ['config', 'commit.gpgsign', 'false']);
  await _git(folder: folder, arguments: ['symbolic-ref', 'HEAD', 'refs/heads/main']);
  return folder;
}

/// Writes what [file] holds, commits the clone [clone] with [message],
/// merges what the others pushed meanwhile, and pushes.
Future<void> _commitAndPush({required DesignFile file, required String clone, required String message}) async {
  await file.flush();
  await _git(folder: clone, arguments: ['add', '--all']);
  await _git(folder: clone, arguments: ['commit', '--quiet', '-m', message]);
  await _pull(clone);
  await _git(folder: clone, arguments: ['push', '--quiet', 'origin', 'main']);
}

/// Merges into the clone [clone] what the others pushed, if anything.
Future<void> _pull(String clone) async {
  final branches = await _git(folder: clone, arguments: ['ls-remote', '--heads', 'origin']);
  if (branches.trim().isEmpty) return;
  await _git(folder: clone, arguments: ['pull', '--quiet', '--no-rebase', 'origin', 'main']);
}

/// Runs git with [arguments] in [folder], and gives what it printed.
///
/// Throws a [ProcessException] when git fails.
Future<String> _git({required String folder, required List<String> arguments}) async {
  final result = await Process.run('git', arguments, workingDirectory: folder);
  if (result.exitCode != 0) {
    throw ProcessException(
      'git',
      arguments,
      '${result.stderr}',
      result.exitCode,
    );
  }
  return '${result.stdout}';
}

Future<String> _assetsFolder() async {
  final library = await Isolate.resolvePackageUri(
    Uri.parse('package:fiber_opaldb_dart/fiber_opaldb_dart.dart'),
  );
  final package = p.dirname(p.dirname(library!.toFilePath()));
  return p.join(package, 'example', 'design', 'assets');
}

/// A fill that paints the picture [name] of [assets], an SVG file, whose
/// bytes the first save copies into the `.assets` folder of the tree.
FillOf _picture({required String assets, required String name}) => FillOf(
  kind: FillKind.image,
  image: OdbAsset.file(file: File(p.join(assets, name)), type: 'image/svg+xml'),
);

/// One line per file of the `.assets` folder of the copy [folder], named
/// by the picture of [pictures] whose bytes it holds.
List<String> _assetsOn({required String folder, required List<OdbAsset> pictures}) {
  final names = {for (final picture in pictures) picture.sha256: picture.name};
  return _assetFiles(folder)
      .map((file) => _assetLine(file: p.basename(file.path), size: file.lengthSync(), names: names))
      .toList();
}

/// The files of the `.assets` folder of the copy [folder], in the order
/// of their names, the hidden ones a packing or a transfer writes left out.
List<File> _assetFiles(String folder) => [
  for (final entity in Directory(p.join(folder, '.assets')).listSync())
    if (entity is File && !p.basename(entity.path).startsWith('.')) entity,
]..sort((a, b) => a.path.compareTo(b.path));

/// The line of the file of `.assets` named [file], its SHA-256 then the
/// suffix of its form, [size] bytes long, with the name [names] gives the
/// picture of those bytes.
String _assetLine({required String file, required int size, required Map<String, String> names}) {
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
              fills: [_picture(assets: assets, name: 'arrow.svg')],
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
      fills: [_picture(assets: assets, name: 'hero.svg')],
    ),
  ],
);

/// The design file of a designer whose copy lives at [path], made now,
/// who writes as a writer drawn now and opens the sealed link only with
/// [privateKey].
Future<DesignFile> _open({required String path, String? privateKey}) async {
  Directory(path).createSync();
  final file = await DesignFile.initialize(
    path: path,
    privateKey: privateKey,
    writer: await OdbWriter.generate(),
  );
  return file;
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
bool _same({required Canvas a, required Canvas b}) => _outline(a).join('\n') == _outline(b).join('\n');

/// The layer [id] of [canvas], wherever it is in the tree.
Layer _layer({required Canvas canvas, required String id}) =>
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
  for (final layer in canvas.layers) ..._lines(layer: layer, depth: 1),
];

/// The line of [layer] at [depth], then those of the layers it holds.
Iterable<String> _lines({required Layer layer, required int depth}) sync* {
  final text = layer.text.value?.characters.value;
  yield '${'  ' * depth}${layer.kind.value.name} "${layer.name.value}" at '
      '${layer.x.value.round()},${layer.y.value.round()}'
      '${text == null ? '' : ': $text'}';
  for (final child in layer.children) {
    yield* _lines(layer: child, depth: depth + 1);
  }
}
