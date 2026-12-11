#!/usr/bin/env bash
# Builds dist/cad-sim-copilot.zip with the skill folder at the top level,
# ready to upload in Claude (Customize > Skills > Upload a skill).
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
mkdir -p "$root/dist"
rm -f "$root/dist/cad-sim-copilot.zip"
cd "$root/skills"
zip -r "$root/dist/cad-sim-copilot.zip" cad-sim-copilot
echo "Created $root/dist/cad-sim-copilot.zip"
