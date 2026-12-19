import sys, pathlib
from qa_new import l
repo = pathlib.Path(__file__).resolve().parent.parent
check = l.eval("function(s) local f,e=loadstring(s) return f and 'ok' or e end")
for p in sorted(repo.glob('*/*.lua')):
    sys.stderr.write("COMPILE %s %s\n" % (check(p.read_bytes()), p.relative_to(repo)))
