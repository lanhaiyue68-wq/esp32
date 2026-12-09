"""draft_order.py <n> <wechat|wecom>: one send order through the live kernel to the test chat of that side; run on the
server from /home/admin/lan-kernel-busyfix (given over ssh's stdin by draft_send.py). Uses verify_orders_live.py's
own call and result line (tag D); no tokens printed."""
import sys

n, which = int(sys.argv[1]), sys.argv[2]
sys.argv = ["verify_orders_live.py", "0", "0", "0"]  # its own run on import: no sends, no pairs, no job
sys.path.insert(0, "/home/admin/lan-kernel-busyfix")
import verify_orders_live as v  # noqa: E402

channel, chat = v.CHATS[0] if which == "wechat" else v.CHATS[1]
tails = ["收到请忽略", "标点，测试：一、二；三！", "各回各的", "紧跟着发"]
v.send(channel, chat, "【稿测%d】%s" % (n, tails[n % 4]), "D")
