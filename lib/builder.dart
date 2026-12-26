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

/// The build_runner builder of opaldb, which `build.yaml` names.
///
/// A package that depends on `fiber_opaldb_dart` gets it without declaring
/// anything: it applies to the libraries of every dependent package, and
/// writes `<library>.g.dart` beside each library that holds an `@OpalDB`
/// tree, a library of its own that the library of the tree imports and
/// exports.
///
/// The option `library` is the library the generated code imports the API
/// of opaldb from, `package:fiber_opaldb_dart/fiber_opaldb_dart.dart` by
/// default: a package that exports this API, and whose dependents depend
/// on it alone, names its own library there. The option `header` is the comment the generated file starts with, the
/// license of a project that has one, on its first line: the output is
/// formatted without the `// dart format width=80` line `source_gen` puts
/// first by default, which a check of the license header would refuse.
///
/// ```sh
/// dart run build_runner build
/// ```
library;

import 'package:build/build.dart';
import 'package:dart_style/dart_style.dart';
import 'package:source_gen/source_gen.dart';

import 'src/builder/generator/opaldb_generator.dart';
import 'src/builder/support/opaldb_library.dart';

/// The builder `build.yaml` creates, which writes [OpaldbGenerator]'s
/// library under the header the option `header` gives.
Builder opaldb(BuilderOptions options) => LibraryBuilder(
  OpaldbGenerator(
    library: switch (options.config['library']) {
      final String library => library,
      _ => defaultOpaldbLibrary,
    },
  ),
  header: switch (options.config['header']) {
    final String header => '$header\n\n$_generatedHeader',
    _ => _generatedHeader,
  },
  writeDescriptions: false,
  formatOutput: (code, version) => DartFormatter(languageVersion: version).format(code),
);

/// The lines every generated library starts with, after the license of the
/// option `header`: the mark of generated code, and the one directive that
/// leaves the lints of the project out of it.
const _generatedHeader = '// GENERATED CODE - DO NOT MODIFY BY HAND\n// ignore_for_file: type=lint';
