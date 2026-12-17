#!/bin/bash
# Normal play and saves. Select High and Native (100%) in G → Settings for the
# tested combination; does not modify your saved graphics preferences for you.
set -eu
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
exec "${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}" --path "$ROOT" -- \
  --graphics-materials-qa --graphics-detail-qa \
  --graphics-waves-qa --graphics-coast-detail-qa \
  --graphics-tree-wind-qa --graphics-tree-atlas-qa --graphics-cab-qa
