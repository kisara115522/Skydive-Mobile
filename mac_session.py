"""Read the current macOS console state. Never request a password or start a login server."""
from ctypes import CDLL, c_void_p, c_char_p, c_uint32, c_bool
from functools import lru_cache
import subprocess
import sys


class Console:
    def __init__(self):
        cg = CDLL("/System/Library/Frameworks/CoreGraphics.framework/CoreGraphics")
        cf = CDLL("/System/Library/Frameworks/CoreFoundation.framework/CoreFoundation")
        self.session = cg.CGSessionCopyCurrentDictionary
        self.session.restype = c_void_p
        self.session.argtypes = []
        self.value = cf.CFDictionaryGetValue
        self.value.argtypes = [c_void_p, c_void_p]
        self.value.restype = c_void_p
        self.equal = cf.CFEqual
        self.equal.argtypes = [c_void_p, c_void_p]
        self.equal.restype = c_bool
        self.release = cf.CFRelease
        self.release.argtypes = [c_void_p]
        self.release.restype = None
        make = cf.CFStringCreateWithCString
        make.argtypes = [c_void_p, c_char_p, c_uint32]
        make.restype = c_void_p
        # Process-lifetime constant keys. A missing lock flag is normal when unlocked.
        self.lock = make(None, b"CGSSessionScreenIsLocked", 0x08000100)
        self.console = make(None, b"kCGSSessionOnConsoleKey", 0x08000100)
        self.logged_in = make(None, b"kCGSessionLoginDoneKey", 0x08000100)
        self.yes = c_void_p.in_dll(cf, "kCFBooleanTrue")
        self.no = c_void_p.in_dll(cf, "kCFBooleanFalse")

    def locked(self):
        session = self.session()
        if not session:
            return True
        try:
            lock = self.value(session, self.lock)
            if lock and not self.equal(lock, self.no):
                return True
            for key in (self.console, self.logged_in):
                value = self.value(session, key)
                if not value or not self.equal(value, self.yes):
                    return True
            return False
        finally:
            self.release(session)


@lru_cache(maxsize=1)
def _console():
    return Console()


def is_locked():
    if sys.platform != "darwin":
        return True
    try:
        return _console().locked()
    except (AttributeError, OSError):
        return True


def sharing_enabled():
    # The presence of the local Apple service is a setup hint, not proof that
    # a given account can authenticate or that the tailnet permits the connection.
    try:
        result = subprocess.run(
            ["/bin/launchctl", "print", "system/com.apple.screensharing"],
            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=1, check=False)
        return result.returncode == 0
    except (OSError, subprocess.TimeoutExpired):
        return False
