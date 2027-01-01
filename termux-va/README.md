# Termux:VA 0.1.0

[Termux:VA](https://github.com/lfdevs/termux-va), by lfdevs, lends the video decoder of the chip to programs of the chroot. Here [scrcpy](../docs/14-scrcpy.md) uses it. This is a copy of its own
release, unchanged, so that the installation does not depend on another page being there.

| File | What it is | SHA-256 |
|---|---|---|
| `termux-va_0.1.0_aarch64.deb` | the package for Termux, from the [release 0.1.0](https://github.com/lfdevs/termux-va/releases/tag/0.1.0) | `e278372d65b11337d6b73d8be2399763f7273637c7b12c975a5afac7939626fb` |
| `termux-va_0.1.0_source.tar.gz` | its source: the tag `0.1.0`, commit `6dda441d3ae00ce6eb4522a617d08ebd032d3170`, with the scripts that build the package | `64701a537b311f2966833e303cc9a4816e28597accab44687d6f654d308ed500` |

Licence: GPL-3.0, in the file `LICENSE` of the source.

[`install-termux-va.sh`](../scripts/termux/install-termux-va.sh) installs it, only on devices with an Adreno GPU, and `start` turns it on. The other half, which runs in Ubuntu, is in the
[Mesa](../mesa/README.md) of this repository.
