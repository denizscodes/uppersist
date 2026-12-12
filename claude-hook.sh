#!/bin/sh
# Claude Code hook'u: yalnızca oturumun durumunu yazar (mesaj içeriği saklanmaz). Çıktı vermez.
[ -n "$UPPERSIST_ASK" ] && exit 0
dir="$HOME/Library/Application Support/Uppersist/claude"
id=$(/usr/bin/plutil -extract session_id raw -o - - 2>/dev/null | tr -cd 'A-Za-z0-9-')
[ -n "$id" ] || exit 0
mkdir -p "$dir"
if [ "$1" = "end" ]; then rm -f "${dir:?}/${id:?}"; else printf '%s' "$1" > "${dir:?}/${id:?}"; fi
exit 0
