# Minimal stand-in for bottles.backend.logger (GPL-3.0-only, see ../../COPYING.md).
import sys


class Logger:
    def _write(self, level, message):
        print(f"[{level}] {message}", file=sys.stderr, flush=True)

    def debug(self, message, **_kwargs):
        pass

    def info(self, message, **_kwargs):
        self._write("info", message)

    def warning(self, message, **_kwargs):
        self._write("warning", message)

    def error(self, message, **_kwargs):
        self._write("error", message)

    critical = error
