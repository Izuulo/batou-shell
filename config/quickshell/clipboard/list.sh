#!/bin/sh
# Clipboard history for the Quickshell panel. One line per entry:
#   T<TAB>id<TAB>preview            text
#   I<TAB>id<TAB>file<TAB>info      image, decoded once into the cache
cache="${XDG_CACHE_HOME:-$HOME/.cache}/quickshell/clipboard"
mkdir -p "$cache"
tab=$(printf '\t')
cliphist list -preview-width 400 2>/dev/null | head -n 200 | while IFS= read -r line; do
  id=${line%%"$tab"*}
  rest=${line#*"$tab"}
  case "$rest" in
    "[[ binary data "*)
      ext=$(printf '%s' "$rest" | sed -n 's/^\[\[ binary data [^ ]* [^ ]* \([a-z0-9]*\).*/\1/p')
      case "$ext" in png|jpeg|jpg|gif|webp|bmp|svg) ;; *) continue ;; esac
      f="$cache/$id.$ext"
      [ -s "$f" ] || printf '%s\t\n' "$id" | cliphist decode > "$f" 2>/dev/null
      info=$(printf '%s' "$rest" | sed 's/^\[\[ binary data //; s/ \]\]$//')
      printf 'I\t%s\t%s\t%s\n' "$id" "$f" "$info" ;;
    *) printf 'T\t%s\t%s\n' "$id" "$rest" ;;
  esac
done
# Drop cached images whose entries are gone.
ids=$(cliphist list 2>/dev/null | cut -f1)
ls "$cache" 2>/dev/null | while IFS= read -r f; do
  printf '%s\n' "$ids" | grep -qx "${f%%.*}" || rm -f "$cache/$f"
done
