#!/usr/bin/env bash
# Install a built plugin without changing panel placement, preferences or journal data.
set -euo pipefail
cd -- "$(dirname -- "$0")"
id=mtx.battery-usage
plugins="${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/plugins"
target="$plugins/$id"
if [[ -L "$target" || -e "$target/.git" || ( -e "$target" && ! -f "$target/manifest.json" ) ]]; then
  echo "Refusing to replace a linked, Git-managed or unrecognized plugin." >&2
  exit 1
fi
if [[ -d "$target" ]] && [[ $(jq -r '.id' "$target/manifest.json") != "$id" ]]; then
  echo "Another plugin owns the target directory." >&2
  exit 1
fi
test -x ./battery-journal
state="${XDG_STATE_HOME:-$HOME/.local/state}"
mkdir -p "$plugins" "$state"
stage=$(mktemp -d "$state/battery-draw-backup.XXXXXXXX")
mkdir "$stage/$id"
install -m 644 -- *.qml *.js manifest.json LICENSE LICENSE-OMARCHY "$stage/$id/"
install -m 755 -- battery-journal charge_limit.sh "$stage/$id/"
cp -R i18n "$stage/$id/"
omarchy plugin validate "$stage/$id"
XDG_STATE_HOME="$stage" "$stage/$id/battery-journal" report >/dev/null
if [[ -e "$target" ]]; then
  mv -T --exchange --no-copy "$stage/$id" "$target"
  printf 'Previous plugin saved at %s\n' "$(realpath "$stage/$id")"
else
  mv -T "$stage/$id" "$target"
  rmdir "$stage"
  printf 'Run omarchy-shell shell rescanPlugins, then omarchy plugin enable %s\n' "$id"
fi
