# Minimal stand-in for bottles.backend.globals (GPL-3.0-only, see ../../COPYING.md).
# The bridge only needs a private folder and to know that it is not running inside cpak.
import os


class Paths:
    xdg_data_home = os.environ.get("XDG_DATA_HOME") or os.path.expanduser("~/.local/share")
    # same folder that Bottles uses, so either callback handler can deliver the answer of a sign-in
    temp = os.path.join(xdg_data_home, "bottles", "temp")


def is_cpak() -> bool:
    return False
