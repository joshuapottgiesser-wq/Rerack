#!/bin/sh
# Schreibt den aktuellen Zeitpunkt als Code-Stand in GymApp/App/BuildInfo.swift.
# Vor jedem Commit aufrufen:  sh scripts/stamp-build.sh
set -e
root=$(git rev-parse --show-toplevel)
file="$root/GymApp/App/BuildInfo.swift"
stamp=$(TZ=Europe/Berlin date '+%d.%m.%Y, %H:%M')
sed -i.bak "s|static let stamp = \".*\"|static let stamp = \"$stamp\"|" "$file"
rm -f "$file.bak"
echo "Code-Stand: $stamp"
