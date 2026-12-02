"""217, 12-02: text orders of kinds not tried before — long, with line breaks, emoji, an address, signs — one at a time."""
import sys, time
sys.path.insert(0, ".")
import lib
lib.OUT = lib.OUT.replace("t214.jsonl", "t217text.jsonl")
print(lib.usb("watch", "on")); time.sleep(4)
long = "Echo217长文：" + "这是一段比较长的测试文字，用来确认长内容能不能完整发出去，中间有逗号、句号。" * 6 + "结尾标记ZZ9"
kinds = [("长文", long), ("换行", "Echo217换行一\n第二行内容\n第三行结束"), ("表情", "Echo217表情😀👍🎉收到了"),
         ("网址", "Echo217网址 https://example.com/a?b=1&c=2 看一下"), ("符号", "Echo217符号：￥1,299.50（含税）#订单A-01 @张三 100%")]
for name, text in kinds:
    for port in (lib.WX, lib.WK):
        r = lib.order(port, {"type": 203, "titleList": ["蓝海乐"], "receivedContent": text}, wait=150)
        time.sleep(2)
print(lib.usb("watch", "off"))
