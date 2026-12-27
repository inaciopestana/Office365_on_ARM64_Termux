#!/bin/bash
# Test only: what the crash guard wrote down in the old rehearsals
apt-get -y -qq install python3 >/dev/null 2>&1; echo "@@ files"
for a in 17720393496 17723445702 17721924148; do echo "== artifact $a"; curl -sSL -H "Authorization: Bearer $GH_TOKEN" -o $a.zip https://api.github.com/repos/$GITHUB_REPOSITORY/actions/artifacts/$a/zip; mkdir -p x$a; python3 -I -m zipfile -e $a.zip x$a; find x$a -type f | head -60; grep -rhaE "(guard2108|protecao2108): (repair|reparo)" x$a | cut -c1-330 | head -30; done
exit 0
