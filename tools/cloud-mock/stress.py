"""Many tasks through gateway.py, and checks on where each went (user 12-04: 「多做幾個任務…壓力測試」).

    sim   — fake 大藍 and 小藍 (threads) against a running gateway: the dispatch rules without the phones
    load  — tasks for the real devices: a mix of status / settings / messages, bursts, named and "any"; waits, then
            tells per device how many, how long, which failed

    set MOCK_TOKEN=...
    py -3 tools/cloud-mock/stress.py sim
    py -3 tools/cloud-mock/stress.py load --n 20 --chat 测试群 --wework-chat 企微测试群 [--burst 5] [--timeout 900]

Messages go only to the chats given (user rule: 只在 测试群、蓝海乐、企微测试群 操作).
"""
import argparse, json, os, random, sys, threading, time, urllib.request

TOKEN = os.environ.get('MOCK_TOKEN', '')
DONE = ('succeeded', 'failed', 'cancelled')


def call(port, method, path, body=None):
    req = urllib.request.Request(f'http://127.0.0.1:{port}{path}', method=method,
                                 data=json.dumps(body).encode('utf-8') if body is not None else None,
                                 headers={'Authorization': f'Bearer {TOKEN}', 'Content-Type': 'application/json'})
    with urllib.request.urlopen(req, timeout=10) as r:
        return json.loads(r.read() or b'{}')


def add(port, kind, inp, target='any', reply_to=None):
    body = {'type': kind, 'input': inp, 'target_device': target, 'requires_approval_before_external_action': False}
    if reply_to:
        body['reply_to'] = reply_to  # the chat the result goes back to (大藍 there itself when it is in it, else 小藍)
    return call(port, 'POST', '/api/v1/tasks', body)['task_id']


def wait_all(port, ids, timeout):
    end = time.time() + timeout
    while time.time() < end:
        ts = {t['task_id']: t for t in call(port, 'GET', '/api/v1/tasks')['tasks']}
        if all(ts[i]['status'] in DONE for i in ids):
            return ts
        time.sleep(2)
    return {t['task_id']: t for t in call(port, 'GET', '/api/v1/tasks')['tasks']}


class FakeDevice(threading.Thread):
    """Beats every `beat` s; takes what the gateway gives; refuses kinds it lacks the way the app does."""

    def __init__(self, port, name, kinds, run_s, beat=0.3):
        super().__init__(daemon=True)
        self.port, self.name, self.kinds, self.run_s, self.beat = port, name, kinds, run_s, beat
        self.agent_busy, self.offline, self.stop, self.forget = False, False, False, False
        self.groups = set()  # the chats its WeChat is in (a reply asked of it elsewhere: 找不到)
        self.on_screen = None  # a chat title it wrongly sits in when it asks to send
        self.fail_after_send = False  # sends once approved, then its run ends failed (its finishing check)
        self.current, self.got = None, []

    def event(self, tid, status, **extra):
        call(self.port, 'POST', f'/api/v1/tasks/{tid}/events', {'device_id': self.name, 'status': status, **extra})

    def run(self):
        while not self.stop:
            time.sleep(self.beat)
            if self.offline:
                continue
            busy = self.agent_busy or self.current is not None
            r = call(self.port, 'POST', f'/api/v1/devices/{self.name}/heartbeat',
                     {'device_id': self.name, 'kinds': self.kinds, 'running_task_id': self.current,
                      'capabilities': {'agent': 'busy' if busy else 'idle'}})
            t = r.get('task')
            if not t or self.forget:
                continue
            if t['type'] not in self.kinds:
                self.event(t['task_id'], 'retry_pending', error_code='kind_unsupported')
                continue
            self.got.append((t['task_id'], t['type'], t['input']))
            self.current = t['task_id']
            self.event(t['task_id'], 'accepted')
            self.event(t['task_id'], 'running')
            threading.Timer(self.run_s, self.finish, [t['task_id'], t['input'].get('instruction', ''),
                                                      t.get('requires_approval_before_external_action', False)]).start()

    def finish(self, tid, instruction='', ask=False):
        answer, status = f'{self.name} did it', 'succeeded'
        if '进入「' in instruction:
            chat = instruction.split('进入「', 1)[1].split('」', 1)[0]
            words = instruction.split('不要改：', 1)[-1]
            if chat not in self.groups:
                answer = f'找不到「{chat}」'
            elif ask:  # asks before it sends, as CloudBridge.approve: the words and the chat on its screen
                self.event(tid, 'waiting_approval', approval_request={'action': 'send_message', 'text': words,
                                                                      'destination': self.on_screen or f'{chat}(5)'})
                ok = call(self.port, 'GET', f'/api/v1/tasks/{tid}').get('approval') == 'approved'
                answer, status = ('已发送', 'succeeded') if ok else ('没有发送：这条消息未获批准', 'cancelled')
                if ok and self.fail_after_send:
                    answer, status = '失败：说了 3 次做完但没做到', 'failed'
            else:
                answer = '已发送'
        self.event(tid, status, result={'answer': answer})
        self.current = None


REPLY_ON = True  # the sim's gateway runs with --reply-to


def sim(port):
    dalan = FakeDevice(port, 'home_iphone_01', ['phone_task', 'device_status'], run_s=1.0)
    xiaolan = FakeDevice(port, 'ipad_xiaolan_01', ['device_status', 'watch_settings', 'wechat_send'], run_s=0.5)
    dalan.start(); xiaolan.start()
    time.sleep(1)
    bad, checks = [], []

    def check(name, ok):
        checks.append((name, ok))
        if not ok:
            bad.append(name)

    # 1. 大藍 idle: an "any" query goes to 大藍; an "any" message always to 小藍 (Duet 05: WeChat is 小藍's)
    a = add(port, 'phone_task', {'instruction': '打开天气'})
    m = add(port, 'wechat_send', {'app': 'wechat', 'chat': '测试群', 'text': 'sim1'})
    ts = wait_all(port, [a, m], 20)
    check('idle 大藍 takes an any-query', ts[a].get('assigned_to') == 'home_iphone_01')
    check('an any-message goes to 小藍', ts[m].get('assigned_to') == 'ipad_xiaolan_01')

    # 2. 大藍 busy: the next any-status goes to 小藍; messages one at a time, in order
    dalan.agent_busy = True
    time.sleep(0.8)
    st = add(port, 'device_status', {}, 'any', {'app': 'wechat', 'chat': '蓝海乐'})
    ids = [add(port, 'wechat_send', {'app': 'wechat', 'chat': '测试群', 'text': f'sim2-{i}'}) for i in range(3)]
    ts = wait_all(port, [st] + ids, 30)
    check('busy 大藍: an any-status to 小藍', ts[st].get('assigned_to') == 'ipad_xiaolan_01')
    check('… messages one at a time, in order', [g[0] for g in xiaolan.got if g[0] in ids] == ids)
    check('… the status reported home through 小藍', any(g[0] == 'reply-' + st for g in xiaolan.got) or not REPLY_ON)

    # 3. a phone_task for any while 大藍 busy waits (小藍 can't), then 大藍 takes it when free
    p = add(port, 'phone_task', {'instruction': '打开天气'})
    time.sleep(2)
    t = call(port, 'GET', f'/api/v1/tasks/{p}')
    check('phone_task waits while 大藍 busy', t['status'] == 'queued' and 'ipad_xiaolan_01' not in t.get('declined_by', []))
    dalan.agent_busy = False
    ts = wait_all(port, [p], 20)
    check('… then 大藍 takes it', ts[p].get('assigned_to') == 'home_iphone_01' and ts[p]['status'] == 'succeeded')

    # 4. 大藍 offline: any-messages go to 小藍
    dalan.offline = True
    time.sleep(0.5)
    import gateway  # same folder; ONLINE_S is the gateway process's, so this case waits out its 30 s
    time.sleep(gateway.ONLINE_S + 1)
    ids = [add(port, 'wechat_send', {'app': 'wework', 'chat': '企微测试群', 'text': f'sim4-{i}'}) for i in range(2)]
    ts = wait_all(port, ids, 20)
    check('offline 大藍: messages to 小藍', all(ts[i].get('assigned_to') == 'ipad_xiaolan_01' for i in ids))
    dalan.offline = False
    time.sleep(1)

    # 5. named: a status for 小藍, a phone_task for 大藍; a phone_task named for 小藍 is declined and waits
    s = add(port, 'device_status', {}, 'ipad_xiaolan_01')
    q = add(port, 'phone_task', {'instruction': '打开设置'}, 'home_iphone_01')
    w = add(port, 'phone_task', {'instruction': '打开相册'}, 'ipad_xiaolan_01')
    ts = wait_all(port, [s, q], 20)
    check('named status → 小藍', ts[s].get('assigned_to') == 'ipad_xiaolan_01')
    check('named phone_task → 大藍', ts[q].get('assigned_to') == 'home_iphone_01')
    time.sleep(2)
    check('phone_task named for 小藍 never runs', call(port, 'GET', f'/api/v1/tasks/{w}')['status'] == 'queued')
    call(port, 'POST', f'/api/v1/tasks/{w}/cancel')

    # 6. burst: 30 mixed any-tasks with both free — all done, none twice
    kinds = [('wechat_send', {'app': 'wechat', 'chat': '测试群', 'text': 'burst'}), ('device_status', {}),
             ('phone_task', {'instruction': '打开天气'})]
    ids = [add(port, *random.choice(kinds)) for _ in range(30)]
    ts = wait_all(port, ids, 90)
    check('burst: 30 all succeeded', all(ts[i]['status'] == 'succeeded' for i in ids))
    taken = [g[0] for g in dalan.got + xiaolan.got]
    check('burst: none taken twice', len(taken) == len(set(taken)))
    per = {d: sum(ts[i].get('assigned_to') == d for i in ids) for d in ('home_iphone_01', 'ipad_xiaolan_01')}
    print('burst split', per)
    check('burst: 小藍 got no queries, 大藍 no messages', all((ts[i]['type'] != 'phone_task') if ts[i].get('assigned_to') == 'ipad_xiaolan_01' else (ts[i]['type'] != 'wechat_send') for i in ids))

    # 7. a task given and lost (reply lost / app restarted): given again after LOST_S, done once
    dalan.forget = True
    f = add(port, 'phone_task', {'instruction': '打开天气'}, 'home_iphone_01')
    time.sleep(2)
    dalan.forget = False
    ts = wait_all(port, [f], gateway.LOST_S + 20)
    check('lost task given again and done', ts[f]['status'] == 'succeeded' and [g[0] for g in dalan.got].count(f) == 1)

    # 8. a 大藍 result for a chat its WeChat is in: 大藍 sends it itself, next; none from 小藍
    dalan.groups = {'测试群'}
    q = call(port, 'POST', '/api/v1/tasks', {'type': 'phone_task', 'input': {'instruction': '打开天气'}, 'target_device': 'any',
                                             'reply_to': {'app': 'wechat', 'chat': '测试群'}})['task_id']
    wait_all(port, [q], 20)
    time.sleep(4)
    ts = {t['task_id']: t for t in call(port, 'GET', '/api/v1/tasks')['tasks']}
    check('大藍 in the chat: 大藍 replies', ts.get('reply-' + q, {}).get('assigned_to') == 'home_iphone_01'
          and ts['reply-' + q]['status'] == 'succeeded' and 'reply2-' + q not in ts)

    # 9. a chat 大藍 is not in: it says 找不到, 小藍 sends the same words; the next one goes to 小藍 at once
    q = call(port, 'POST', '/api/v1/tasks', {'type': 'phone_task', 'input': {'instruction': '打开设置'}, 'target_device': 'any',
                                             'reply_to': {'app': 'wechat', 'chat': 'sim-群9'}})['task_id']
    wait_all(port, [q], 20)
    time.sleep(6)
    ts = {t['task_id']: t for t in call(port, 'GET', '/api/v1/tasks')['tasks']}
    check('大藍 not in the chat: 小藍 sends it after', ts.get('reply2-' + q, {}).get('assigned_to') == 'ipad_xiaolan_01'
          and ts['reply2-' + q]['status'] == 'succeeded' and ts['reply2-' + q]['input']['text'] == ts['reply-' + q].get('reply_text'))
    q = call(port, 'POST', '/api/v1/tasks', {'type': 'phone_task', 'input': {'instruction': '打开相册'}, 'target_device': 'any',
                                             'reply_to': {'app': 'wechat', 'chat': 'sim-群9'}})['task_id']
    wait_all(port, [q], 20)
    time.sleep(4)
    ts = {t['task_id']: t for t in call(port, 'GET', '/api/v1/tasks')['tasks']}
    check('… learned: the next reply there goes to 小藍 at once', ts.get('reply-' + q, {}).get('assigned_to') == 'ipad_xiaolan_01')

    # 10. 大藍 asks to send while on another chat: refused, nothing learned, 小藍 sends the words
    dalan.groups, dalan.on_screen = {'测试群', 'sim-群10'}, '蓝海乐'
    q = call(port, 'POST', '/api/v1/tasks', {'type': 'phone_task', 'input': {'instruction': '打开日历'}, 'target_device': 'any',
                                             'reply_to': {'app': 'wechat', 'chat': 'sim-群10'}})['task_id']
    wait_all(port, [q], 20)
    time.sleep(6)
    ts = {t['task_id']: t for t in call(port, 'GET', '/api/v1/tasks')['tasks']}
    check('大藍 on the wrong chat: its send refused', ts.get('reply-' + q, {}).get('approval') == 'rejected')
    check('… and 小藍 sends it', ts.get('reply2-' + q, {}).get('assigned_to') == 'ipad_xiaolan_01' and ts['reply2-' + q]['status'] == 'succeeded')
    dalan.on_screen = None

    # 11. 大藍 sent it (approved) but its run ends failed: taken as sent, 小藍 does not send it again
    dalan.fail_after_send = True
    q = call(port, 'POST', '/api/v1/tasks', {'type': 'phone_task', 'input': {'instruction': '打开地图'}, 'target_device': 'any',
                                             'reply_to': {'app': 'wechat', 'chat': '测试群'}})['task_id']
    wait_all(port, [q], 20)
    time.sleep(5)
    ts = {t['task_id']: t for t in call(port, 'GET', '/api/v1/tasks')['tasks']}
    check('approved then failed: no second send by 小藍', ts.get('reply-' + q, {}).get('approval') == 'approved' and 'reply2-' + q not in ts)
    dalan.fail_after_send = False

    dalan.stop = xiaolan.stop = True
    for name, ok in checks:
        print(('OK  ' if ok else 'BAD ') + name)
    print(f'{len(checks) - len(bad)}/{len(checks)} ok')
    return 1 if bad else 0


def load(port, n, chat, wework_chat, burst, timeout, target, queries=(), query_chats=()):
    """Real devices: n tasks, in bursts of `burst` every 20 s; messages only to the given chats. Each burst also gives
    the next of `queries` (大藍's read-only cross-app jobs, Duet 05) for "any": 大藍 when free, else it waits for 大藍."""
    mix = [('device_status', {})]
    if chat:
        mix.append(('wechat_send', {'app': 'wechat', 'chat': chat}))
    if wework_chat:
        mix.append(('wechat_send', {'app': 'wework', 'chat': wework_chat}))
    ids, k = [], 0
    while k < n:
        for _ in range(min(burst, n - k)):
            kind, inp = random.choice(mix)
            if kind == 'wechat_send':
                inp = {**inp, 'text': f'压测 {time.strftime("%H:%M:%S")} #{k + 1}'}
            ids.append(add(port, kind, inp, target))
            k += 1
        if queries:
            i = k // max(burst, 1) - 1
            q = query_chats[i % len(query_chats)] if query_chats else ''
            back = ({'app': q.split(':', 1)[0], 'chat': q.split(':', 1)[1]} if ':' in q else {'app': 'wechat', 'chat': q}) if q else None
            ids.append(add(port, 'phone_task', {'instruction': queries[i % len(queries)]}, 'any', back))
        print(f'{k}/{n} added', flush=True)
        if k < n:
            time.sleep(20)
    ts = wait_all(port, ids, timeout)
    per = {}
    for i in ids:
        t = ts[i]
        d = per.setdefault((t.get('assigned_to', '(none)'), t['type']), {'n': 0, 'ok': 0, 'run': [], 'bad': []})
        d['n'] += 1
        if t['status'] == 'succeeded':
            d['ok'] += 1
        else:
            d['bad'].append((t['type'], t['status'], (t.get('result') or {}).get('answer')))
        if t.get('done_t') and t.get('assigned_t'):
            d['run'].append(t['done_t'] - t['assigned_t'])
    for d, v in per.items():
        r = sorted(v['run'])
        mid = round(r[len(r) // 2], 1) if r else None
        print(f"{d}: {v['ok']}/{v['n']} succeeded, run median {mid}s max {round(max(r), 1) if r else None}s")
        for b in v['bad']:
            print('   ', b)
    return 0


def main():
    sys.stdout.reconfigure(encoding='utf-8')
    p = argparse.ArgumentParser()
    p.add_argument('mode', choices=['sim', 'load'])
    p.add_argument('--port', type=int, default=8787)
    p.add_argument('--n', type=int, default=20)
    p.add_argument('--burst', type=int, default=5)
    p.add_argument('--chat', default='')
    p.add_argument('--wework-chat', default='')
    p.add_argument('--target', default='any')
    p.add_argument('--timeout', type=int, default=900)
    p.add_argument('--queries', default='', help='大藍 queries separated by ;')
    p.add_argument('--query-chats', default='', help='chats the results of queries go back to, in turn (测试群,蓝海乐)')
    a = p.parse_args()
    if not TOKEN:
        sys.exit('set MOCK_TOKEN first')
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    if a.mode == 'sim':
        return sim(a.port)
    return load(a.port, a.n, a.chat, a.wework_chat, a.burst, a.timeout, a.target, [q for q in a.queries.split(';') if q.strip()],
                [c.strip() for c in a.query_chats.split(',') if c.strip()])


if __name__ == '__main__':
    raise SystemExit(main())
