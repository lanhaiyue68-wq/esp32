import time
from lib import *
m = marks()
F = "http://192.168.3.79:{}/files/EchoTest218.pdf"
order(WK, {"type": 218, "titleList": ["蓝海乐"], "fileUrl": F.format(WK), "fileType": "file"}); time.sleep(4)
order(WK, {"type": 203, "titleList": ["蓝海乐"], "receivedContent": "Echo214测Q1：企微引用用这句"}); time.sleep(4)
order(WK, {"type": 204, "titleList": ["蓝海乐"], "originalContent": "Echo214测Q1：企微引用用这句", "receivedContent": "Echo214测Q2引用第1则的回复"}); time.sleep(2)
frame("q_wk.jpg"); time.sleep(3)
order(WX, {"type": 203, "titleList": ["蓝海乐"], "receivedContent": "Echo214测Q3：微信引用用这句"}); time.sleep(4)
order(WX, {"type": 204, "titleList": ["蓝海乐"], "originalContent": "Echo214测Q3：微信引用用这句", "receivedContent": "Echo214测Q4引用第3则的回复"}); time.sleep(2)
frame("q_wx.jpg"); time.sleep(3)
order(WX, {"type": 218, "titleList": ["蓝海乐"], "fileUrl": F.format(WX), "fileType": "file"}); time.sleep(20)
for r in reports(m): print("REPORT", r)
