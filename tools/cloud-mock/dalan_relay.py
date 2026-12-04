"""大藍 (Pilot on the iPhone) in the local gateway through its USB test channel — its own cloud setting stays on the real
Duet server (user 12-04: 「你現在充當的角色就是伺服器」; Duet-发布会 05: 大藍 主做跨 App, 空闲优先给它).
Beats to gateway.py as home_iphone_01 with what it declares (phone_task, device_status); a phone_task runs as /run,
waited on until the agent stops (limit 420 s, then /stop), its last step told back as the outcome.

    set MOCK_TOKEN=...
    "%APPDATA%\\uv\\tools\\pymobiledevice3\\Scripts\\python.exe" tools/cloud-mock/dalan_relay.py [--gateway 8787]
"""
import argparse, asyncio, json, os, sys, time, urllib.request

sys.path.insert(0, r'D:\AIProjects\agent-toolbox\iphone-logs')
from lan_usb import call  # noqa: E402  (大藍's test channel: picks the iPhone over USB)

TOKEN = os.environ.get('MOCK_TOKEN', '')
LIMIT = 420


def gw(port, method, path, body=None):
    req = urllib.request.Request(f'http://127.0.0.1:{port}{path}', method=method,
                                 data=json.dumps(body, ensure_ascii=False).encode('utf-8') if body is not None else None,
                                 headers={'Authorization': f'Bearer {TOKEN}', 'Content-Type': 'application/json'})
    with urllib.request.urlopen(req, timeout=10) as r:
        return json.loads(r.read() or b'{}')


async def status():
    code, body = await call('GET', '/status', timeout=20)
    return json.loads(body) if code == 200 else {}


class Relay:
    def __init__(self, port, device):
        self.port, self.device, self.current, self.st = port, device, None, {}

    def event(self, tid, st, **extra):
        gw(self.port, 'POST', f'/api/v1/tasks/{tid}/events', {'device_id': self.device, 'status': st, **extra})

    def status_line(self):
        s = self.st
        return '；'.join([f"版本 {s.get('build')}", '开发板' + ('连着' if s.get('board') else '没连'),
                         '屏幕共享' + ('正常' if s.get('watchable') else '没有画面'), '指针' + ('已校准' if s.get('calibrated') else '没校准'),
                         '正在做：' + s['task'] if s.get('running') else '空闲'])

    async def run(self, t):
        tid, kind, inp = t['task_id'], t['type'], t.get('input') or {}
        self.event(tid, 'accepted')
        self.event(tid, 'running')
        if kind == 'device_status':
            return self.event(tid, 'succeeded', result={'answer': self.status_line()})
        code, body = await call('POST', '/run', {'task': inp.get('instruction', ''), 'hints': []}, timeout=20)
        if code != 200:
            return self.event(tid, 'failed', error_code='did_not_start', result={'answer': f'没开始：{body.decode("utf-8", "replace")[:100]}'})
        began = time.time()
        await asyncio.sleep(4)
        timed_out = False
        while True:
            try:
                s = await status()
            except Exception:
                s = {}
            if s and not s.get('running') and not s.get('starting'):
                break
            if time.time() - began > LIMIT:
                timed_out = True
                await call('POST', '/stop', {}, timeout=20)
                await asyncio.sleep(3)
                break
            await asyncio.sleep(4)
        took = round(time.time() - began)
        code, body = await call('GET', '/steps', timeout=30)
        steps = json.loads(body).get('steps', []) if code == 200 else []
        last = steps[-1] if steps else {}
        action, answer = last.get('action'), (last.get('answer') or last.get('reason') or '').strip()
        extra = {'took_s': took, 'steps': len(steps)}
        if timed_out:
            return self.event(tid, 'failed', error_code='timeout', result={'answer': f'{LIMIT} 秒没做完，已停止', **extra})
        if action == 'done' and last.get('approval') != 'rejected':
            return self.event(tid, 'succeeded', result={'answer': answer or '已完成', **extra})
        self.event(tid, 'failed', error_code=action or 'no_steps', result={'answer': answer or f'结束于 {action}', **extra})

    async def work(self, t):
        try:
            await self.run(t)
        except Exception as e:
            try:
                self.event(t['task_id'], 'failed', error_code='relay_error', result={'answer': str(e)[:200]})
            except Exception:
                pass
        finally:
            self.current = None

    async def loop(self):
        while True:
            try:
                self.st = await status()
                busy = self.current is not None or self.st.get('running') or self.st.get('starting')
                ready = self.st.get('board') and self.st.get('watchable') and self.st.get('calibrated')
                kinds = ['device_status'] + (['phone_task'] if ready else [])
                r = gw(self.port, 'POST', f'/api/v1/devices/{self.device}/heartbeat', {
                    'device_id': self.device, 'kinds': kinds, 'running_task_id': self.current,
                    'capabilities': {'agent': 'busy' if busy else 'idle', 'screen_capture': 'available' if self.st.get('watchable') else 'unavailable'}})
                t = r.get('task')
                if t and self.current is None:
                    self.current = t['task_id']
                    asyncio.ensure_future(self.work(t))
            except Exception as e:
                print('beat failed:', str(e)[:120], flush=True)
            await asyncio.sleep(3)


def main():
    sys.stdout.reconfigure(encoding='utf-8')
    p = argparse.ArgumentParser()
    p.add_argument('--gateway', type=int, default=8787)
    p.add_argument('--device', default='home_iphone_01')
    a = p.parse_args()
    if not TOKEN:
        sys.exit('set MOCK_TOKEN first')
    print(f'大藍 relay as {a.device} → gateway {a.gateway}', flush=True)
    asyncio.run(Relay(a.gateway, a.device).loop())


if __name__ == '__main__':
    main()
