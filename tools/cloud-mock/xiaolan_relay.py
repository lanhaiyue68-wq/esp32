"""小藍 in the gateway without a new build (user 12-04: 「為什麼還要編譯？咱們不都是調好了嗎？」): 小藍 228 already takes
send orders on its two order lines (the mock tool-box servers on this computer, 18971 個微 /zwt, 18970 企微 /qiwei).
This beats to gateway.py as ipad_xiaolan_01 and hands each task on as one order, one at a time:

- wechat_send {app: wechat|wework, chat, text} → POST /send (type 203) on that line, waits for 小藍's result;
- device_status → both lines online or not (no USB: the server sees only what the lines tell).

    set MOCK_TOKEN=...
    py -3 tools/cloud-mock/xiaolan_relay.py [--gateway 8787] [--device ipad_xiaolan_01]

Messages go only to the chats the tasks name; the stress tool names only the test chats.
"""
import argparse, json, os, sys, threading, time, urllib.request

TOKEN = os.environ.get('MOCK_TOKEN', '')
LINES = {'wechat': 18971, 'wework': 18970}


def http(url, method='GET', body=None, headers=None, timeout=10):
    req = urllib.request.Request(url, method=method, headers={'Content-Type': 'application/json; charset=utf-8', **(headers or {})},
                                 data=json.dumps(body, ensure_ascii=False).encode('utf-8') if body is not None else None)
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return json.loads(r.read() or b'{}')


class Relay:
    def __init__(self, gw, device):
        self.gw, self.device, self.current, self.lock = gw, device, None, threading.Lock()

    def g(self, method, path, body=None):
        return http(f'http://127.0.0.1:{self.gw}{path}', method, body, {'Authorization': f'Bearer {TOKEN}'})

    def event(self, tid, status, **extra):
        self.g('POST', f'/api/v1/tasks/{tid}/events', {'device_id': self.device, 'status': status, **extra})

    def line_online(self, app):
        try:
            return http(f'http://127.0.0.1:{LINES[app]}/status', timeout=3).get('online', False)
        except Exception:
            return False

    def beat(self):
        busy = self.current is not None
        online = {a: self.line_online(a) for a in LINES}
        kinds = ['device_status'] + (['wechat_send'] if any(online.values()) else [])
        return self.g('POST', f'/api/v1/devices/{self.device}/heartbeat', {
            'device_id': self.device, 'kinds': kinds, 'running_task_id': self.current,
            'capabilities': {'agent': 'busy' if busy else 'idle', 'wechat_line': 'available' if online['wechat'] else 'unavailable',
                             'wework_line': 'available' if online['wework'] else 'unavailable'}})

    def status_line(self):
        parts = [f"个微指令线{'在线' if self.line_online('wechat') else '离线'}", f"企微指令线{'在线' if self.line_online('wework') else '离线'}"]
        return '；'.join(parts)

    def run(self, t):
        tid, kind, inp = t['task_id'], t['type'], t.get('input') or {}
        self.event(tid, 'accepted')
        self.event(tid, 'running')
        if kind == 'device_status':
            return self.event(tid, 'succeeded', result={'answer': self.status_line()})
        app = 'wework' if inp.get('app') == 'wework' else 'wechat'
        chat, text = (inp.get('chat') or '').strip(), inp.get('text') or ''
        if not chat or not text:
            return self.event(tid, 'failed', error_code='bad_input', result={'answer': '缺少聊天名称或内容'})
        order = {'type': 203, 'titleList': [chat], 'receivedContent': text, 'messageId': 'cloud-' + tid}
        t0 = time.time()
        try:
            d = http(f'http://127.0.0.1:{LINES[app]}/send?wait=300', 'POST', order, timeout=320)
        except Exception as e:
            return self.event(tid, 'failed', error_code='line_error', result={'answer': f'指令线出错：{e}'})
        r = d.get('result') or {}
        items = r.get('list', [r]) if r else []
        x = next((i for i in items if i.get('type') in (203, 0)), None)
        took = round(time.time() - t0, 1)
        if x and x.get('errorCode') == 0 and not x.get('failList'):
            return self.event(tid, 'succeeded', result={'answer': f'已发送（{took}s）', 'took_s': took})
        why = (x or {}).get('errorReason') or ('5 分钟内没有结果' if not d.get('result') else '小蓝回报失败')
        self.event(tid, 'failed', error_code='not_sent', result={'answer': f'没发出：{why}', 'took_s': took})

    def loop(self):
        while True:
            try:
                reply = self.beat()
                t = reply.get('task')
                if t and self.current is None:
                    if t['type'] not in ('device_status', 'wechat_send'):
                        self.event(t['task_id'], 'retry_pending', error_code='kind_unsupported')
                    else:
                        self.current = t['task_id']
                        threading.Thread(target=self.work, args=(t,), daemon=True).start()
            except Exception as e:
                print('beat failed:', e, flush=True)
            time.sleep(2)

    def work(self, t):
        try:
            self.run(t)
        except Exception as e:
            print('task failed:', e, flush=True)
            try:
                self.event(t['task_id'], 'failed', error_code='relay_error', result={'answer': str(e)})
            except Exception:
                pass
        finally:
            self.current = None


def main():
    sys.stdout.reconfigure(encoding='utf-8')
    p = argparse.ArgumentParser()
    p.add_argument('--gateway', type=int, default=8787)
    p.add_argument('--device', default='ipad_xiaolan_01')
    a = p.parse_args()
    if not TOKEN:
        sys.exit('set MOCK_TOKEN first')
    print(f'小藍 relay as {a.device} → gateway {a.gateway}', flush=True)
    Relay(a.gateway, a.device).loop()


if __name__ == '__main__':
    main()
