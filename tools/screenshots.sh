#!/bin/sh
# Скриншоты окна на выдуманных данных: tools/screenshots.sh <путь к qrcam>
set -eu
tmp=$(mktemp -d)
mkdir -p docs/img
swift tools/demo-scenes.swift "$tmp"
"$1" preview docs/img/codes.png "$tmp/pack.png"
"$1" preview docs/img/wifi.png "$tmp/wifi.png"
rm -r "$tmp"
