"""Runs the C++ compiler of Compile (tools\\clang\\ahkcc.dll) for fuzz.py: cc.py clang|lld-link args..."""
import ctypes, os, sys
run = ctypes.CDLL(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'tools', 'clang', 'ahkcc.dll')).AhkCC
log = ctypes.create_string_buffer(0x40000)
code = run(''.join(a + '\n' for a in sys.argv[1:]).encode('utf-8'), log, len(log))
sys.stderr.buffer.write(log.value); sys.stderr.flush()
os._exit(code)
