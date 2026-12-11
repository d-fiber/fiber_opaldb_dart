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

import 'dart:convert';
import 'dart:typed_data';

import 'package:opaldb/src/identity/odb_stamp.dart';
import 'package:opaldb/src/journal/asset_store.dart';
import 'package:opaldb/src/media/asset_form.dart';
import 'package:opaldb/src/xml/reading.dart';

/// A line of the meeting of two sides over a channel, as opposed to a line
/// of an operation: a JSON array of a kind, `#have` or `#need`, and what it
/// carries.
///
/// Each kind is a class of this family, which reads its line and writes it
/// back, so that a side answers a line by a `switch` the compiler checks:
/// a kind added here is a case every side must answer, never a text a
/// side forgot.
///
/// ```dart
/// switch (MeetingLine.parse(text)) {
///   case HaveLine(:final known): ...
///   case NeedLine(:final assets): ...
///   case null: // an operation
/// }
/// HaveLine({'a': stamp}).text; // '["#have",{"a":"1000:0:a"}]'
/// ```
sealed class MeetingLine {
  /// A line of the meeting.
  const MeetingLine();

  /// The line of the meeting [text] holds, or `null` for a line of an
  /// operation, which starts otherwise.
  ///
  /// Throws an [OdbReadError] for a line that starts as one of the meeting
  /// but reads as no kind of this family.
  static MeetingLine? parse(String text) {
    if (!text.startsWith('["#')) return null;
    final Object? parts;
    try {
      parts = jsonDecode(text);
    } on FormatException {
      throw _refused;
    }
    if (parts case [final String kind, final Object? body]) {
      return switch (kind) {
        HaveLine.tag => HaveLine(_knownOf(body)),
        WritersLine.tag => WritersLine(_writersOf(body)),
        DoneLine.tag => DoneLine(_knownOf(body)),
        AbsorbedLine.tag => AbsorbedLine.of(body),
        ChallengeLine.tag when body is String => ChallengeLine(body),
        ProofLine.tag => ProofLine.of(body),
        NeedLine.tag => NeedLine.of(body),
        AssetLine.tag => AssetLine.of(body),
        PreviewNeedLine.tag => PreviewNeedLine.of(body),
        PreviewLine.tag => PreviewLine.of(body),
        HoldsLine.tag => HoldsLine.of(body),
        HeldLine.tag => HeldLine.of(body),
        GapLine.tag => const GapLine(),
        _ => throw _refused,
      };
    }
    throw _refused;
  }

  /// The error of a line that reads as no line.
  static final _refused = OdbReadError('a line received is no operation.');

  /// The kind of this line, the first entry of its array, the `tag` of its
  /// class.
  String get kind;

  /// What this line carries, the second entry of its array, as JSON holds
  /// it.
  Object? get body;

  /// The text of this line, which [parse] reads back.
  String get text => jsonEncode([kind, body]);
}

/// What a side knows of each writer, sent first: the other answers with
/// the operations it lacks.
final class HaveLine extends MeetingLine {
  /// The line of [known].
  const HaveLine(this.known);

  /// The kind of this line, the first entry of its array.
  static const tag = '#have';

  /// The latest stamp this side holds of each writer.
  final Map<String, OdbStamp> known;

  @override
  String get kind => tag;

  @override
  Object? get body => _textsOf(known);
}

/// The writers a side knows of, with what each knew when it last
/// compacted, which decides when a removal is forgotten.
final class WritersLine extends MeetingLine {
  /// The line of [writers].
  const WritersLine(this.writers);

  /// The kind of this line, the first entry of its array.
  static const tag = '#writers';

  /// What each writer knew when it last compacted.
  final Map<String, Map<String, OdbStamp>> writers;

  @override
  String get kind => tag;

  @override
  Object? get body => {
    for (final MapEntry(:key, :value) in writers.entries) key: _textsOf(value),
  };
}

/// What a side knows once the other took every line sent before this one.
final class DoneLine extends MeetingLine {
  /// The line of [known].
  const DoneLine(this.known);

  /// The kind of this line, the first entry of its array.
  static const tag = '#done';

  /// The latest stamp the sending side holds of each writer.
  final Map<String, OdbStamp> known;

  @override
  String get kind => tag;

  @override
  Object? get body => _textsOf(known);
}

/// The news, for a side away so long it may lack a removal the other side
/// forgot, that it must read the files of [paths] again without what the
/// other side [known], then take them whole.
final class AbsorbedLine extends MeetingLine {
  /// The line of [known] and [paths].
  const AbsorbedLine(this.known, this.paths);

  /// The line [body] carries.
  ///
  /// Throws an [OdbReadError] for a body that is no such line.
  factory AbsorbedLine.of(Object? body) {
    if (body case {
      'known': final Object? known,
      'paths': final List<Object?> paths,
    } when paths.every((path) => path is String)) {
      return AbsorbedLine(_knownOf(known), {...paths.cast<String>()});
    }
    throw MeetingLine._refused;
  }

  /// The kind of this line, the first entry of its array.
  static const tag = '#absorbed';

  /// What the sending side knew of each writer.
  final Map<String, OdbStamp> known;

  /// The files the receiving side takes whole, by their path.
  final Set<String> paths;

  @override
  String get kind => tag;

  @override
  Object? get body => {
    'known': _textsOf(known),
    'paths': [...paths],
  };
}

/// What a side sends once it saw that the channel lost a line, before it
/// closes the connection (`numberedChannel`): the other side closes its own,
/// so that both meet again from what each really took.
final class GapLine extends MeetingLine {
  /// The line.
  const GapLine();

  /// The kind of this line, the first entry of its array.
  static const tag = '#gap';

  @override
  String get kind => tag;

  @override
  Object? get body => null;
}

/// The text a server asks a writer to sign, to prove it holds the key of
/// its id.
final class ChallengeLine extends MeetingLine {
  /// The line of [challenge].
  const ChallengeLine(this.challenge);

  /// The kind of this line, the first entry of its array.
  static const tag = '#challenge';

  /// The text to sign.
  final String challenge;

  @override
  String get kind => tag;

  @override
  Object? get body => challenge;
}

/// The signature of a challenge by the writer [writer].
final class ProofLine extends MeetingLine {
  /// The line of [writer] and its [proof].
  const ProofLine(this.writer, this.proof);

  /// The line [body] carries.
  ///
  /// Throws an [OdbReadError] for a body that is no such line.
  factory ProofLine.of(Object? body) {
    if (body case {
      'writer': final String writer,
      'proof': final String proof,
    }) {
      return ProofLine(writer, proof);
    }
    throw MeetingLine._refused;
  }

  /// The kind of this line, the first entry of its array.
  static const tag = '#proof';

  /// The id of the writer, its public key.
  final String writer;

  /// The signature of the challenge.
  final String proof;

  @override
  String get kind => tag;

  @override
  Object? get body => {'writer': writer, 'proof': proof};
}

/// The files a side asks the other for, by their SHA-256.
final class NeedLine extends MeetingLine {
  /// The line of [assets].
  const NeedLine(this.assets);

  /// The line [body] carries.
  ///
  /// Throws an [OdbReadError] for a body that is no such line.
  factory NeedLine.of(Object? body) {
    if (body is! List<Object?>) throw MeetingLine._refused;
    return NeedLine({...body.whereType<String>()});
  }

  /// The kind of this line, the first entry of its array.
  static const tag = '#need';

  /// The SHA-256 of each file asked for.
  final Set<String> assets;

  @override
  String get kind => tag;

  @override
  Object? get body => [...assets];
}

/// The pictures whose preview a writer asks a relay for, by their
/// SHA-256, so that a screen shows each picture an operation names before
/// the file itself is fetched.
final class PreviewNeedLine extends MeetingLine {
  /// The line of [assets].
  const PreviewNeedLine(this.assets);

  /// The line [body] carries.
  ///
  /// Throws an [OdbReadError] for a body that is no such line.
  factory PreviewNeedLine.of(Object? body) {
    if (body is! List<Object?>) throw MeetingLine._refused;
    return PreviewNeedLine({...body.whereType<String>()});
  }

  /// The kind of this line, the first entry of its array.
  static const tag = '#needPreview';

  /// The SHA-256 of each picture whose preview is asked for.
  final Set<String> assets;

  @override
  String get kind => tag;

  @override
  Object? get body => [...assets];
}

/// The preview of a picture, sent whole in one line to a side that asked
/// for it: at most `AssetStore.largestPreview` bytes.
final class PreviewLine extends MeetingLine {
  /// The preview [bytes] of the file [sha256].
  const PreviewLine(this.sha256, this.bytes);

  /// The line [body] carries.
  ///
  /// Throws an [OdbReadError] for a body that is no such line.
  factory PreviewLine.of(Object? body) {
    if (body case {'sha256': final String sha256, 'data': final String data}) {
      try {
        return PreviewLine(sha256, base64.decode(data));
      } on FormatException {
        throw MeetingLine._refused;
      }
    }
    throw MeetingLine._refused;
  }

  /// The kind of this line, the first entry of its array.
  static const tag = '#preview';

  /// The SHA-256 of the file the preview shows.
  final String sha256;

  /// The bytes of the preview, a WebP.
  final Uint8List bytes;

  @override
  String get kind => tag;

  @override
  Object? get body => {'sha256': sha256, 'data': base64.encode(bytes)};
}

/// The files a writer holds and no relay confirmed it holds, sent at each
/// meeting so that the relay answers by the ones it holds ([HeldLine]),
/// which the writer may forget.
final class HoldsLine extends MeetingLine {
  /// The line of [assets].
  const HoldsLine(this.assets);

  /// The line [body] carries.
  ///
  /// Throws an [OdbReadError] for a body that is no such line.
  factory HoldsLine.of(Object? body) {
    if (body is! List<Object?>) throw MeetingLine._refused;
    return HoldsLine({...body.whereType<String>()});
  }

  /// The kind of this line, the first entry of its array.
  static const tag = '#holds';

  /// The SHA-256 of each file the writer holds.
  final Set<String> assets;

  @override
  String get kind => tag;

  @override
  Object? get body => [...assets];
}

/// The files a relay holds, on its disk, among those a writer told of or
/// sent: the writer may forget them, and fetch them again later.
final class HeldLine extends MeetingLine {
  /// The line of [assets].
  const HeldLine(this.assets);

  /// The line [body] carries.
  ///
  /// Throws an [OdbReadError] for a body that is no such line.
  factory HeldLine.of(Object? body) {
    if (body is! List<Object?>) throw MeetingLine._refused;
    return HeldLine({...body.whereType<String>()});
  }

  /// The kind of this line, the first entry of its array.
  static const tag = '#held';

  /// The SHA-256 of each file the relay holds.
  final Set<String> assets;

  @override
  String get kind => tag;

  @override
  Object? get body => [...assets];
}

/// A chunk of the bytes of a file, sent to a side that asked for it.
final class AssetLine extends MeetingLine {
  /// The line of [chunk].
  const AssetLine(this.chunk);

  /// The line [body] carries.
  ///
  /// Throws an [OdbReadError] for a body that is no such line.
  factory AssetLine.of(Object? body) {
    if (body case {
      'sha256': final String sha256,
      'at': final int at,
      'size': final int size,
      'data': final String data,
    } when at >= 0 && size >= 0) {
      final form = switch (body['form']) {
        null => AssetForm.raw,
        final int code => AssetForm.ofCode(code),
        _ => null,
      };
      if (form == null) throw MeetingLine._refused;
      try {
        return AssetLine(
          AssetChunk(
            sha256: sha256,
            at: at,
            size: size,
            bytes: base64.decode(data),
            form: form,
          ),
        );
      } on FormatException {
        throw MeetingLine._refused;
      }
    }
    throw MeetingLine._refused;
  }

  /// The kind of this line, the first entry of its array.
  static const tag = '#asset';

  /// The chunk.
  final AssetChunk chunk;

  @override
  String get kind => tag;

  @override
  Object? get body => {
    'sha256': chunk.sha256,
    'at': chunk.at,
    'size': chunk.size,
    if (chunk.form != AssetForm.raw) 'form': chunk.form.code,
    'data': base64.encode(chunk.bytes),
  };
}

/// The stamps of [known] as texts.
Map<String, String> _textsOf(Map<String, OdbStamp> known) => {
  for (final MapEntry(:key, :value) in known.entries) key: '$value',
};

/// The stamps of [known], a map of texts a line carried.
///
/// Throws an [OdbReadError] for anything else.
Map<String, OdbStamp> _knownOf(Object? known) {
  if (known is! Map<String, Object?>) throw MeetingLine._refused;
  try {
    return {
      for (final MapEntry(:key, :value) in known.entries)
        key: OdbStamp.parse(value! as String),
    };
  } on Object {
    throw MeetingLine._refused;
  }
}

/// The writers of [writers], a map a line carried.
///
/// Throws an [OdbReadError] for anything else.
Map<String, Map<String, OdbStamp>> _writersOf(Object? writers) {
  if (writers is! Map<String, Object?>) throw MeetingLine._refused;
  return {
    for (final MapEntry(:key, :value) in writers.entries) key: _knownOf(value),
  };
}
