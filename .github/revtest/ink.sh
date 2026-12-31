#!/bin/bash
# Test only: the parts of Inkscape's source that set sizes
export DEBIAN_FRONTEND=noninteractive; sed -i 's/^Types: deb$/Types: deb deb-src/' /etc/apt/sources.list.d/ubuntu.sources; apt-get update -qq; cd /tmp; apt-get -y -qq install dpkg-dev xz-utils >/dev/null 2>&1; apt-get source -qq inkscape >/dev/null 2>&1; cd inkscape-*/ && tar -cJf /tmp/i.tar.xz src/ui src/widgets src/preferences* src/inkscape-application* share/ui share/themes 2>/dev/null; ls -l /tmp/i.tar.xz; echo "@@@ src"; base64 -w 3000 /tmp/i.tar.xz; echo "@@@ end"
