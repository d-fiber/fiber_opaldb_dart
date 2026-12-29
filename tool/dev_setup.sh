#!/usr/bin/env bash
set -euo pipefail

root="${1:-$(pwd)}"
mkdir -p "$root"
cd "$root"

for entry in fiber_opaldb_dart:dart fiber_opaldb_core:core; do
  repository="${entry%%:*}"
  folder="${entry#*:}"
  if [[ -d "$folder/.git" ]]; then
    echo "$repository is there already: git -C $folder pull"
  else
    git clone "https://github.com/d-fiber/$repository.git" "$folder"
  fi
done

(cd dart && dart pub get)

cat <<'TEXT'
The two repositories lie side by side: fiber_opaldb_dart in dart and fiber_opaldb_core in core.

  cd dart && dart test                                     the API on the engine written in Dart, the hook and the delivered libraries
  cd dart && OPALDB_ENGINE=native dart test -P native      every test of the API on the native engine
  cd core && cargo test --workspace                        the engine

To try a change of the engine before a delivery, add to dart/pubspec.yaml, without committing it:

  hooks:
    user_defines:
      fiber_opaldb_dart:
        source_build: true
        core_path: ../core
TEXT
