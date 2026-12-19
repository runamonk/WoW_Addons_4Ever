from pathlib import Path
import base64,zlib
src=Path(__file__).with_name('qa_test.py').read_text()
exec(src[:src.index('for row')]+"l.execute(b'''"+src[src.index('bit={'):src.index('local q={}')]+"''')")
loader=Path(__file__).with_name('qa_compare.py').read_text()
exec(loader[loader.index("import cbor2"):loader.index("g.Q=")])
l.execute(b'assert(not LibStub and not Questie); db=GetLibQuestieDB(6,"DaylightUIPlugin_Quest");assert(db)')
