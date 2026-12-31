#!/bin/bash
# Test only: the mirror with compiled packages, as in docs/07
export DEBIAN_FRONTEND=noninteractive; apt-get -y -qq install --no-install-recommends curl gnupg ca-certificates locales >/dev/null 2>&1; mkdir -p /usr/local/share/tab-chroot
TAB_USER=tab ASSUME_YES=1 KB=br APPS=r bash scripts/chroot/tab-apps apps 2>&1 | grep -E "^==>|WARN"
sed -n '/^options(repos/,/^```/p' docs/07-chrome-and-claude.md | grep -v '^```' > /home/tab/.Rprofile; cat /home/tab/.Rprofile; mkdir -p /home/tab/lib; chown -R tab: /home/tab
cd /home/tab; time sudo -u tab -H Rscript -e 'install.packages("dplyr", lib="~/lib"); .libPaths("~/lib"); print(dplyr::count(data.frame(a=c(1,1,2)), a)); print(R.version$arch); print(getOption("HTTPUserAgent"))' 2>&1 | grep -vE "^trying|downloaded|^=" | tail -40
