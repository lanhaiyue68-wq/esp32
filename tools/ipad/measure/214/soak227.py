"""Mixed orders on 227 (12-04), by rounds: soak216.py <first round> <last round>. Each order's result goes to t227soak.jsonl."""
import sys, time, os
import lib
from lib import *
lib.OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "t227soak.jsonl")
F = "http://192.168.3.79:{}/files/{}"
a, b = int(sys.argv[1]), int(sys.argv[2])
for k in range(a, b + 1):
    order(WX, {"type": 203, "titleList": ["蓝海乐"], "receivedContent": f"Echo227测{k}甲：微信私聊发字"})
    order(WK, {"type": 203, "titleList": ["蓝海乐"], "receivedContent": f"Echo227测{k}乙：企微私聊发字"})
    order(WX, {"type": 203, "titleList": ["测试群"], "receivedContent": f"Echo227测{k}丙：微信群里发字"})
    order(WK, {"type": 203, "titleList": ["企微测试群"], "receivedContent": f"Echo227测{k}丁：企微群里发字"})
    order(WX, {"type": 204, "titleList": ["蓝海乐"], "originalContent": f"Echo227测{k}甲：微信私聊发字", "receivedContent": f"Echo227测{k}引用回复微信"})
    order(WK, {"type": 204, "titleList": ["蓝海乐"], "originalContent": f"Echo227测{k}乙：企微私聊发字", "receivedContent": f"Echo227测{k}引用回复企微"})
    if k % 2 == 0:
        order(WK, {"type": 218, "titleList": ["蓝海乐"], "fileUrl": F.format(WK, "EchoTest218.pdf"), "fileType": "file"})
        order(WK, {"type": 203, "titleList": ["蓝海乐"], "receivedContent": f"Echo227测{k}戊：企微发完文件接着发字"})
        order(WX, {"type": 218, "titleList": ["蓝海乐"], "fileUrl": F.format(WX, "EchoTest218.pdf"), "fileType": "file"})
        order(WX, {"type": 203, "titleList": ["蓝海乐"], "receivedContent": f"Echo227测{k}己：微信发完文件接着发字"})
    if k % 3 == 0:
        order(WK, {"type": 218, "titleList": ["企微测试群"], "fileUrl": F.format(WK, "EchoTest218.png"), "fileType": "image"})
        order(WX, {"type": 218, "titleList": ["测试群"], "fileUrl": F.format(WX, "EchoTest218.docx"), "fileType": "file"})
    time.sleep(5)
print("ROUNDS", a, b, "DONE")
