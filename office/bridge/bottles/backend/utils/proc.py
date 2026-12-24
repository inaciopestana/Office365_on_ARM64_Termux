# Minimal stand-in for bottles.backend.utils.proc (GPL-3.0-only, see ../../../COPYING.md).
import os


class Proc:
    def __init__(self, pid):
        self.pid = pid

    def get_env(self):
        try:
            with open(f"/proc/{self.pid}/environ", "rb") as f:
                return f.read().decode("utf-8", "surrogateescape")
        except OSError:
            return ""


class ProcUtils:
    @staticmethod
    def get_procs():
        return [Proc(pid) for pid in os.listdir("/proc") if pid.isdigit()]
