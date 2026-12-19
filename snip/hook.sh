#!/bin/sh
# Pi PreToolUse hook wrapper for snip.
#
# The jail wipes ~/.config on every launch, but snip only auto-trusts filter
# files under ~/.config/snip/. Expose the persistent filters in ~/.pi/snip as
# that trusted directory before handing off to snip.
set -eu

filters="$HOME/.pi/snip/filters"
link_dir="$HOME/.config/snip"
link="$link_dir/filters"

mkdir -p "$link_dir"
if [ ! -L "$link" ] || [ "$(readlink "$link")" != "$filters" ]; then
  rm -rf "$link"
  ln -s "$filters" "$link"
fi

exec snip hook pi
