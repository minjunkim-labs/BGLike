#!/usr/bin/env bash
set -euo pipefail
source scripts/godot_environment.sh

if [ -z "${GODOT_TEMPLATES_SHA256:-}" ]; then
  echo 'GODOT_TEMPLATES_SHA256 is not set.' >&2
  exit 1
fi

case "$(uname -s)" in
  Linux) templates_base="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates" ;;
  Darwin) templates_base="$HOME/Library/Application Support/Godot/export_templates" ;;
  *) echo 'Supported template platforms: Linux and macOS.' >&2; exit 1 ;;
esac

templates_dir="${GODOT_TEMPLATES_DIR:-$templates_base/${GODOT_VERSION}.stable}"
mkdir -p "$GODOT_DIR" "$templates_dir"

templates_archive="${GODOT_TEMPLATES_ARCHIVE:-$GODOT_DIR/export_templates.tpz}"
templates_archive_source=restored

verify_templates_archive() {
  if command -v sha256sum >/dev/null 2>&1; then
    printf '%s  %s\n' "$GODOT_TEMPLATES_SHA256" "$templates_archive" | sha256sum -c -
  else
    printf '%s  %s\n' "$GODOT_TEMPLATES_SHA256" "$templates_archive" | shasum -a 256 -c -
  fi
}

if [ ! -f "$templates_archive" ]; then
  templates_archive_source=downloaded
elif ! verify_templates_archive; then
  templates_archive_source=recovered
  printf 'Cached export templates archive failed verification; downloading the official archive again.\n'
  rm -f "$templates_archive"
fi

if [ -n "${GITHUB_OUTPUT:-}" ]; then
  printf 'archive-source=%s\ntemplates-dir=%s\n' "$templates_archive_source" "$templates_dir" >> "$GITHUB_OUTPUT"
fi

if [ ! -f "$templates_archive" ]; then
  curl -fL --retry 3 --connect-timeout 15 --max-time 600 -o "$templates_archive" \
    "https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}-stable/Godot_v${GODOT_VERSION}-stable_export_templates.tpz"
fi

verify_templates_archive

tmp_extract=$(mktemp -d)
trap 'rm -rf "$tmp_extract"' EXIT
unzip -oq "$templates_archive" -d "$tmp_extract"
if [ ! -d "$tmp_extract/templates" ]; then
  echo 'Expected templates/ directory inside export templates archive.' >&2
  exit 1
fi
cp -R "$tmp_extract/templates/." "$templates_dir/"
