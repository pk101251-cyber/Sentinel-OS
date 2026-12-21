#!/usr/bin/env python3
"""Authenticate a user against a PAM service with a given password (no tty needed).

usage: pam_auth.py <service> <user> <password>
exit:  0 = authenticated, 1 = denied, 2 = error

Test helper only. Passing a password on the command line is acceptable here because the
tests use a throw-away account.
"""
import ctypes
import ctypes.util
import sys
from ctypes import POINTER, Structure, byref, c_char_p, c_int, c_size_t, c_void_p, cast, sizeof

libpam = ctypes.CDLL(ctypes.util.find_library("pam"))
libc = ctypes.CDLL(ctypes.util.find_library("c"))

PAM_PROMPT_ECHO_OFF = 1
PAM_PROMPT_ECHO_ON = 2


class PamMessage(Structure):
    _fields_ = [("msg_style", c_int), ("msg", c_char_p)]


class PamResponse(Structure):
    _fields_ = [("resp", c_void_p), ("resp_retcode", c_int)]


CONV_FUNC = ctypes.CFUNCTYPE(
    c_int, c_int, POINTER(POINTER(PamMessage)), POINTER(POINTER(PamResponse)), c_void_p
)


class PamConv(Structure):
    _fields_ = [("conv", CONV_FUNC), ("appdata_ptr", c_void_p)]


libc.calloc.restype = c_void_p
libc.calloc.argtypes = [c_size_t, c_size_t]
libc.strdup.restype = c_void_p
libc.strdup.argtypes = [c_char_p]
libpam.pam_start.argtypes = [c_char_p, c_char_p, POINTER(PamConv), POINTER(c_void_p)]
libpam.pam_authenticate.argtypes = [c_void_p, c_int]
libpam.pam_end.argtypes = [c_void_p, c_int]


def main() -> int:
    if len(sys.argv) != 4:
        print(__doc__, file=sys.stderr)
        return 2
    service, user, password = (a.encode() for a in sys.argv[1:4])

    def conv(n_messages, messages, responses, _appdata):
        array = libc.calloc(n_messages, sizeof(PamResponse))
        responses[0] = cast(array, POINTER(PamResponse))
        for i in range(n_messages):
            if messages[i].contents.msg_style in (PAM_PROMPT_ECHO_OFF, PAM_PROMPT_ECHO_ON):
                responses[0][i].resp = libc.strdup(password)
        return 0

    conv_ref = CONV_FUNC(conv)  # keep a reference so it is not garbage collected
    handle = c_void_p()
    pam_conv = PamConv(conv_ref, None)
    rc = libpam.pam_start(service, user, byref(pam_conv), byref(handle))
    if rc != 0:
        return 2
    rc = libpam.pam_authenticate(handle, 0)
    libpam.pam_end(handle, rc)
    return 0 if rc == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
