import sys, time
sys.path.insert(0, ".")
import lib
lib.OUT = lib.OUT.replace("t214.jsonl", "t217more.jsonl")
print(lib.usb("status")[:160])
for i in range(2):
    lib.order(lib.WX, {"type": 218, "titleList": ["蓝海乐"], "fileUrl": f"http://192.168.3.79:{lib.WX}/files/EchoTest_photo.jpg", "fileType": "image"})
    time.sleep(3)
