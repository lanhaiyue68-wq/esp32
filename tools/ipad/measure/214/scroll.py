import sys, time
from lib import *
m = marks()
order(WX, {"type": 204, "titleList": ["蓝海乐"], "originalContent": "Echo214没有这一句甲乙丙丁", "receivedContent": "Echo214测U1：微信找不到原句也要发出去"}); time.sleep(5)
order(WK, {"type": 204, "titleList": ["蓝海乐"], "originalContent": "Echo214没有这一句甲乙丙丁", "receivedContent": "Echo214测U2：企微找不到原句也要发出去"}); time.sleep(12)
amt = sys.argv[1] if len(sys.argv) > 1 else "-6"
for port, tag in ((WX, "U3"), (WK, "U5")):
    order(port, {"type": 203, "titleList": ["蓝海乐"], "receivedContent": f"Echo214测{tag}：先发一句再往上翻"})
    for _ in range(3): usb("board", f"scroll 0 {amt}")
    frame(f"s_{tag}.jpg")
    order(port, {"type": 203, "titleList": ["蓝海乐"], "receivedContent": f"Echo214测{tag}b：翻上去之后再发一句"})
    frame(f"s_{tag}b.jpg"); time.sleep(12)
for r in reports(m): print("REPORT", r)
