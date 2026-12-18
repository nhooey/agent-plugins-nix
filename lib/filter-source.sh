#!/usr/bin/env bash
set -euo pipefail

src="$1"
out="$2"
shift 2

mkdir -p "$out"

for rel in "$@"; do
	target="$src/$rel"
	if [ -d "$target" ] && [ ! -L "$target" ]; then
		mkdir -p "$out/$rel"
		chmod u+w "$out/$rel"
		cp -a --no-preserve=ownership -- "$target/." "$out/$rel/"
		chmod -R u+w "$out/$rel"
	elif [ -e "$target" ]; then
		parent=$(dirname -- "$rel")
		mkdir -p "$out/$parent"
		chmod u+w "$out/$parent"
		cp -a --no-preserve=ownership -f -- "$target" "$out/$rel"
		if [ ! -L "$out/$rel" ]; then
			chmod u+w "$out/$rel"
		fi
	fi
done
