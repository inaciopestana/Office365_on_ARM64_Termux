#!/bin/bash
# Test only: which versions of Office (Current Channel) have the ARM64 layer. Only asks for the headers of the files, downloads nothing
B=http://officecdn.microsoft.com/pr/492350f6-3a01-4f97-b9c0-c7c6ddf67d60/Office/Data
echo "@@ files"
h() { curl -sI --max-time 20 "$1" | tr -d '\r' | awk 'NR==1{c=$2} tolower($1)=="content-length:"{l=$2} tolower($1)=="last-modified:"{m=$3" "$4" "$5} END{printf "%s %s bytes, %s", c, l, m}'; }
for v in "2104 13929.20296" "2104 13929.20372" "2104 13929.20386" "2105 14026.20246" "2105 14026.20270" "2105 14026.20308" "2106 14131.20278" "2106 14131.20320" "2106 14131.20332" "2107 14228.20204" "2107 14228.20226" "2107 14228.20250" "2108 14326.20238" "2108 14326.20348" "2108 14326.20404" "2109 14430.20234" "2109 14430.20270" "2110 14527.20226" "2110 14527.20234" "2110 14527.20276"; do
  set -- $v; echo "$1 (16.0.$2): x64 layer $(h $B/16.0.$2/stream.x64.x-none.dat) | ARM64 layer $(h $B/16.0.$2/stream.x64.x-none.arm64x.dat)"
done
