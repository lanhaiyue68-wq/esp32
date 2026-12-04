"""223, 12-04: file and picture orders one by one (the ＋ panel's page dragged, the album) — the drags' distances."""
import sys, json
sys.path.insert(0, ".")
import lib
lib.OUT = lib.OUT.replace("t214.jsonl", "t223files.jsonl")
F = "http://192.168.3.79:{}/files/{}"
for port, to, name, kind in [(lib.WX, "蓝海乐", "EchoTest218.pdf", "file"), (lib.WK, "蓝海乐", "EchoTest218.pdf", "file"),
                             (lib.WX, "测试群", "EchoTest218.docx", "file"), (lib.WK, "企微测试群", "EchoTest218.png", "image"),
                             (lib.WX, "蓝海乐", "EchoTest218.png", "image")]:
    try: lib.order(port, {"type": 218, "titleList": [to], "fileUrl": F.format(port, name), "fileType": kind}, wait=240)
    except UnicodeEncodeError: pass
print("DONE")
