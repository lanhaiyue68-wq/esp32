"""A local gateway for 大藍 (the iPhone, the agent's free tasks) and 小藍 (the iPad, its fixed kinds) together — the same
API as mock_cloud.py and docs/cloud-bridge-protocol.md, with dispatch rules (user 12-04: 「照你的建議開始做…多做幾個任務…
壓力測試」; docs/collab-ipad-pilot-2026-12-03.md):

- a task named for a device goes to that device only;
- a task for "any": to 大藍 (the primary) when it is online, idle and can do it; else to a device that can (小藍); else it waits;
- a device is online while it beat in the last 30 s; busy while it says so, or runs or holds a task of ours;
- 大藍's older builds take only the agent's free tasks: a wechat_send given to it goes as a sentence for the agent.

Python standard library only. Events printed and appended to gateway-events.jsonl.

    set MOCK_TOKEN=<a long random string>
    py -3 tools/cloud-mock/gateway.py --port 8787
    py -3 tools/cloud-mock/gateway.py --add wechat_send --param app=wechat --param chat=测试群 --param text=你好 [--target any]
    py -3 tools/cloud-mock/gateway.py --add phone_task --param instruction="打开天气，告诉我现在的气温" --target home_iphone_01
    py -3 tools/cloud-mock/gateway.py --devices | --stats | --show <id> | --cancel <id> | --approve <id>
"""
import argparse, hashlib, json, os, re, sys, threading, time, uuid, urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

TOKEN = os.environ.get('MOCK_TOKEN', '')
HERE = os.path.dirname(os.path.abspath(__file__))
LOG = os.environ.get('GATEWAY_LOG') or os.path.join(HERE, 'gateway-events.jsonl')
PRIMARY = os.environ.get('GATEWAY_PRIMARY', 'home_iphone_01')
ONLINE_S = 30
LOST_S = 20  # a task given out this long ago and not in the device's beat any more
OPEN = ('assigned', 'accepted', 'running', 'waiting_approval')
lock = threading.Lock()
tasks, queue, devices = {}, [], {}


def stamp():
    return time.strftime('%Y-%m-%dT%H:%M:%SZ', time.gmtime())


def log(kind, data):
    line = {'at': stamp(), 'kind': kind, **{k: v for k, v in data.items() if k != 'screenshot_jpeg_base64'}}
    print(json.dumps(line, ensure_ascii=False), flush=True)
    with open(LOG, 'a', encoding='utf-8') as f:
        f.write(json.dumps(line, ensure_ascii=False) + '\n')


def kinds_of(d):
    return devices.get(d, {}).get('kinds') or ['phone_task']


def can_do(d, kind):
    return kind in kinds_of(d)  # Duet 发布会 05: WeChat is 小藍's; 大藍 takes what it declares


def online(d):
    return d in devices and time.time() - devices[d]['seen_t'] <= ONLINE_S


def busy(d):
    dev = devices.get(d, {})
    if (dev.get('capabilities') or {}).get('agent') == 'busy' or dev.get('running_task_id'):
        return True
    return any(t.get('assigned_to') == d and t['status'] in OPEN for t in tasks.values())


def for_device(task, d):
    """The task as the device gets it."""
    return {'task_id': task['task_id'], 'type': task['type'], 'input': task['input'],
            'requires_approval_before_external_action': task['requires_approval_before_external_action'],
            'idempotency_key': task['idempotency_key']}


def pick(d):
    """The first queued task for device d under the rules, or None."""
    if busy(d):
        return None
    for tid in list(queue):
        t = tasks[tid]
        if d in t.get('declined_by', []) or not can_do(d, t['type']):
            continue
        if t['target_device'] == d:
            return tid
        if t['target_device'] != 'any':
            continue
        if d == PRIMARY:
            return tid
        if online(PRIMARY) and not busy(PRIMARY) and can_do(PRIMARY, t['type']):
            continue  # 大藍 is free for it: left for 大藍
        return tid
    return None


NAMES = {'home_iphone_01': '大蓝', 'ipad_xiaolan_01': '小蓝'}
TRUST_FIRST, PINNED = set(), {}  # --trust-first-key home_iphone_01: its own key, pinned on its first beat
REPLY = {}  # --reply-to wechat:蓝海乐 → {'app': 'wechat', 'chat': '蓝海乐'}: a query's result back to the owner's WeChat


MEMBERS_FILE = os.environ.get('GATEWAY_MEMBERS') or os.path.join(HERE, 'gateway-members.json')  # which chats each device's WeChat is in, as learned
try:
    MEMBERS = json.load(open(MEMBERS_FILE, encoding='utf-8'))
except Exception:
    MEMBERS = {}
MISSES = {}  # replies 大藍 did not get into a chat in a row, by device|app|chat
NOT_THERE = ('找不到', '没有找到', '没找到', '搜索不到', '不存在', '没有这个', '不在这个群', '没有加入')


def member(d, app, chat):
    return MEMBERS.get(f'{d}|{app}|{chat}')  # True / False / None (not known yet)


def learn(d, app, chat, yes):
    MEMBERS[f'{d}|{app}|{chat}'] = yes
    with open(MEMBERS_FILE, 'w', encoding='utf-8') as f:
        json.dump(MEMBERS, f, ensure_ascii=False, indent=1)
    log('member', {'device_id': d, 'app': app, 'chat': chat, 'in': yes})


def new_task(tid, kind, inp, target, **extra):
    tasks[tid] = {'task_id': tid, 'type': kind, 'input': inp, 'target_device': target,
                  'requires_approval_before_external_action': False, 'idempotency_key': tid, 'status': 'queued',
                  'approval': 'none', 'created_at': stamp(), 'created_t': time.time(), 'events': [], 'declined_by': [], **extra}
    return tasks[tid]


def by_xiaolan(rid, where, text, of):
    new_task(rid, 'wechat_send', {**where, 'text': text}, 'ipad_xiaolan_01', reply_of=of)
    queue.append(rid)
    log('reply_home', {'task_id': rid, 'of': of, 'by': '小蓝', 'chat': where.get('chat'), 'text': text[:80]})


def reply_home(t, d):
    """Duet 发布会 02: 结果回你的微信. Where: the task's own reply_to (the chat it came from), else --reply-to.
    Who (user 12-04: 「大藍如果在對應群里面就大藍來回…不在再由小藍來回」): a result of 大藍's goes back from 大藍's own
    WeChat when it is in that chat (or not known yet: it tries, and says if the chat is not there), as its next job;
    else, or when it could not, from 小藍."""
    # a status goes back only when its task says where (12-04: every any-status to 蓝海乐 was 7 messages in a round)
    where = t.get('reply_to') or (REPLY if t['type'] == 'phone_task' else None)
    if not where or t['type'] not in ('phone_task', 'device_status') or t.get('replied') or t.get('reply_of'):
        return
    t['replied'] = True
    what = t['input'].get('instruction') or ('设备状态' if t['type'] == 'device_status' else t['type'])
    ans = str((t.get('result') or {}).get('answer') or ('没有结果' if t['status'] != 'succeeded' else '完成'))
    # one line, no emoji: typed on a phone, and a new line would be Enter (sent half)
    text = f"【{NAMES.get(d, d)}】{what} → {ans if t['status'] == 'succeeded' or ans.startswith('失败') else '失败：' + ans}".replace(chr(10), ' ')[:300]
    app, chat = where.get('app', 'wechat'), where.get('chat', '')
    if d == PRIMARY and app == 'wechat' and member(d, app, chat) is not False and online(d):
        rid = 'reply-' + t['task_id']
        say = (f'打开微信，进入「{chat}」聊天（在微信首页的聊天列表或搜索里找）。找不到这个聊天就停下，回答“找不到「{chat}」”，不要发给别人。'
               f'找到后在输入框输入下面这句话并发送，原文照发、不要改：{text}')
        # the send waits for approval: the server lets it go only into that chat with those words (check_send)
        new_task(rid, 'phone_task', {'instruction': say}, d, reply_of=t['task_id'], reply_where=where, reply_text=text,
                 requires_approval_before_external_action=True)
        queue.insert(0, rid)  # 大藍's next job: the reply to what it just found
        log('reply_home', {'task_id': rid, 'of': t['task_id'], 'by': '大蓝', 'chat': chat, 'text': text[:80]})
        return
    by_xiaolan('reply-' + t['task_id'], where, text, t['task_id'])


def check_send(t):
    """大藍 asks before it sends (CloudBridge.approve: the words, and the chat title on its screen): a reply of ours goes
    only into the chat it is for, with the words given; anything else is refused (then 小藍 sends it)."""
    req, where, text = t.get('approval_request') or {}, t.get('reply_where'), t.get('reply_text')
    if not where or not text:
        return
    dest = re.sub(r'\s*[(（]\d+[)）]\s*$', '', (req.get('destination') or '').strip())
    ok = req.get('action') == 'send_message' and dest == where.get('chat') and (req.get('text') or '').strip() == text.strip()
    t['approval'] = 'approved' if ok else 'rejected'
    log('send_approved' if ok else 'send_refused', {'task_id': t['task_id'], 'destination': req.get('destination'),
                                                    'chat': where.get('chat'), 'same_words': (req.get('text') or '').strip() == text.strip()})


def reply_done(t, d):
    """大藍's own reply ended: learned whether it is in that chat; when it did not send, 小藍 sends the same words."""
    where, text = t.get('reply_where'), t.get('reply_text')
    if not where or not text:
        return
    ans = str((t.get('result') or {}).get('answer') or '')
    # 12-04 10:48: 大藍 sent it (the server had approved that chat and those words), then its own finishing check refused
    # 「done」 three times (the words named 天气, an app this run never opened) and it ended failed; 小藍 sent it again →
    # twice in 测试群. Approved is taken as sent, whatever the run's end.
    if t.get('approval') == 'approved':
        MISSES.pop(f"{d}|{where.get('app', 'wechat')}|{where.get('chat', '')}", None)
        learn(d, where.get('app', 'wechat'), where.get('chat', ''), True)
        log('reply_sent', {'task_id': t['task_id'], 'by': '大蓝', 'status': t['status']})
        return
    if t['status'] == 'succeeded' and not any(w in ans for w in NOT_THERE):
        learn(d, where.get('app', 'wechat'), where.get('chat', ''), True)
        return
    app, chat = where.get('app', 'wechat'), where.get('chat', '')
    # 12-04 10:52 and 10:58: 大藍 twice did not get a reply into 蓝海乐 (steps ran out; taps that did nothing), never
    # asking to send: two such misses in a row for a chat count as not there, so 大藍's time is not spent on it again
    misses = MISSES[f'{d}|{app}|{chat}'] = MISSES.get(f'{d}|{app}|{chat}', 0) + 1
    if any(w in ans for w in NOT_THERE) or misses >= 2:
        learn(d, app, chat, False)
    by_xiaolan('reply2-' + t['reply_of'], where, text, t['reply_of'])


class Handler(BaseHTTPRequestHandler):
    def reply(self, code, body):
        data = json.dumps(body, ensure_ascii=False).encode('utf-8')
        self.send_response(code)
        self.send_header('Content-Type', 'application/json; charset=utf-8')
        self.send_header('Content-Length', str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def body(self):
        n = int(self.headers.get('Content-Length') or 0)
        return json.loads(self.rfile.read(n) or b'{}') if n else {}

    def authorized(self):
        auth = self.headers.get('Authorization') or ''
        if TOKEN and auth == f'Bearer {TOKEN}':
            return True
        h = hashlib.sha256(auth.encode()).hexdigest()
        if h in PINNED.values():
            return True
        # a device moved over from another server keeps its own key: the first beat pins it (hashed, in memory only)
        parts = self.path.strip('/').split('/')
        if (self.command == 'POST' and len(parts) == 5 and parts[:3] == ['api', 'v1', 'devices'] and parts[4] == 'heartbeat'
                and parts[3] in TRUST_FIRST and parts[3] not in PINNED and auth.startswith('Bearer ') and len(auth) > 12):
            PINNED[parts[3]] = h
            log('pinned', {'device_id': parts[3]})
            return True
        self.reply(401, {'error': 'unauthorized'})
        return False

    def log_message(self, *args):
        pass

    def do_GET(self):
        if not self.authorized():
            return
        parts = self.path.strip('/').split('/')
        with lock:
            if parts[:3] == ['api', 'v1', 'tasks'] and len(parts) == 4:
                t = tasks.get(parts[3])
                return self.reply(200, t) if t else self.reply(404, {'error': 'no such task'})
            if parts[:3] == ['api', 'v1', 'tasks'] and len(parts) == 3:
                return self.reply(200, {'tasks': list(tasks.values())})
            if parts[:3] == ['api', 'v1', 'devices']:
                return self.reply(200, {'devices': {d: {**v, 'online': online(d), 'busy': busy(d)} for d, v in devices.items()}})
        self.reply(404, {'error': 'no such route'})

    def do_POST(self):
        if not self.authorized():
            return
        parts = self.path.strip('/').split('/')
        body = self.body()
        with lock:
            if parts[:3] == ['api', 'v1', 'knowledge']:
                log('knowledge', {'date': body.get('date'), 'device_id': body.get('device_id'), 'items': len(body.get('items') or [])})
                return self.reply(200, {'ok': True})
            if parts[:3] == ['api', 'v1', 'tasks'] and len(parts) == 3:
                tid = body.get('task_id') or str(uuid.uuid4())
                kind = body.get('type') or 'phone_task'
                t = {'task_id': tid, 'type': kind, 'input': body.get('input', {}), 'target_device': body.get('target_device', 'any'),
                     'requires_approval_before_external_action': body.get('requires_approval_before_external_action', kind == 'phone_task'),
                     'idempotency_key': body.get('idempotency_key', tid), 'status': 'queued', 'approval': 'none',
                     'created_at': stamp(), 'created_t': time.time(), 'events': [], 'declined_by': []}
                if body.get('reply_to'):
                    t['reply_to'] = body['reply_to']  # {'app': 'wechat', 'chat': '测试群'}: the chat the request came from
                tasks[tid] = t
                queue.append(tid)
                log('created', {'task_id': tid, 'type': kind, 'target': t['target_device'], 'input': t['input']})
                return self.reply(201, t)
            if parts[:3] == ['api', 'v1', 'devices'] and len(parts) == 5 and parts[4] == 'heartbeat':
                d = parts[3]
                first = d not in devices or not online(d)
                devices[d] = {**body, 'seen': stamp(), 'seen_t': time.time()}
                if first:
                    log('online', {'device_id': d, 'kinds': kinds_of(d), 'capabilities': body.get('capabilities')})
                # a task the device no longer holds (the reply lost, the app restarted): given again or told as lost,
                # so the device is not taken as busy for ever
                held = body.get('running_task_id')
                for t in tasks.values():
                    if t.get('assigned_to') != d or t['status'] not in OPEN or t['task_id'] == held:
                        continue
                    if time.time() - t.get('assigned_t', 0) < LOST_S:
                        continue
                    if t['status'] == 'assigned':
                        t['status'] = 'queued'
                        t.pop('assigned_to', None)
                        queue.insert(0, t['task_id'])
                        log('requeued', {'task_id': t['task_id'], 'device_id': d})
                    else:
                        t.update(status='failed', done_t=time.time(), result={'answer': '设备不再执行这个任务（重启或断线）'})
                        log('lost', {'task_id': t['task_id'], 'device_id': d})
                reply = {'task': None, 'cancel': [t['task_id'] for t in tasks.values()
                                                  if t['status'] == 'cancelled' and t.get('assigned_to') == d]}
                tid = pick(d)
                if tid:
                    t = tasks[tid]
                    queue.remove(tid)
                    t.update(status='assigned', assigned_to=d, assigned_t=time.time())
                    reply['task'] = for_device(t, d)
                    log('assigned', {'task_id': tid, 'device_id': d, 'type': reply['task']['type'],
                                     'waited_s': round(t['assigned_t'] - t['created_t'], 1)})
                return self.reply(200, reply)
            if parts[:3] == ['api', 'v1', 'tasks'] and len(parts) == 5:
                tid, verb = parts[3], parts[4]
                t = tasks.get(tid)
                if not t:
                    return self.reply(404, {'error': 'no such task'})
                if verb == 'events':
                    st = body.get('status', '')
                    t['events'].append({k: v for k, v in body.items() if k != 'screenshot_jpeg_base64'})
                    if t['status'] != 'cancelled':
                        t['status'] = st or t['status']
                    if 'result' in body:
                        t['result'] = body['result']
                    if st in ('succeeded', 'failed', 'cancelled'):
                        t['done_t'] = time.time()
                        reply_home(t, body.get('device_id'))
                        reply_done(t, body.get('device_id'))
                    if st == 'retry_pending' and t['status'] != 'cancelled':
                        if body.get('error_code') == 'kind_unsupported':
                            t['declined_by'].append(body.get('device_id'))
                        t['status'] = 'queued'
                        t.pop('assigned_to', None)
                        if tid not in queue:
                            queue.insert(0, tid)  # back at the front: it was next
                    if st == 'waiting_approval':
                        t['approval'] = 'pending'
                        t['approval_request'] = body.get('approval_request')
                        check_send(t)
                    log('event', {'task_id': tid, 'device_id': body.get('device_id'), 'status': st,
                                  'error_code': body.get('error_code'), 'answer': (body.get('result') or {}).get('answer')})
                    return self.reply(200, {'ok': True})
                if verb in ('approve', 'reject'):
                    t['approval'] = 'approved' if verb == 'approve' else 'rejected'
                    log(verb, {'task_id': tid})
                    return self.reply(200, t)
                if verb == 'cancel':
                    t['status'] = 'cancelled'
                    if tid in queue:
                        queue.remove(tid)
                    log('cancel', {'task_id': tid})
                    return self.reply(200, t)
        self.reply(404, {'error': 'no such route'})


def call(port, method, path, body=None):
    req = urllib.request.Request(f'http://127.0.0.1:{port}{path}', method=method,
                                 data=json.dumps(body).encode('utf-8') if body is not None else None,
                                 headers={'Authorization': f'Bearer {TOKEN}', 'Content-Type': 'application/json'})
    with urllib.request.urlopen(req, timeout=10) as r:
        return json.loads(r.read() or b'{}')


def stats(port):
    ts = call(port, 'GET', '/api/v1/tasks')['tasks']
    rows, per = [], {}
    for t in sorted(ts, key=lambda t: t['created_t']):
        wait = round(t['assigned_t'] - t['created_t'], 1) if t.get('assigned_t') else None
        run = round(t['done_t'] - t['assigned_t'], 1) if t.get('done_t') and t.get('assigned_t') else None
        ans = (t.get('result') or {}).get('answer', '')
        rows.append(f"{t['created_at'][11:19]} {t['type']:<14} {t['target_device']:<16} → {t.get('assigned_to', '-'):<16} "
                    f"{t['status']:<10} wait {wait}s run {run}s  {str(ans)[:50]}")
        d = per.setdefault(t.get('assigned_to', '(none)'), {'n': 0, 'ok': 0, 'run': []})
        d['n'] += 1
        d['ok'] += t['status'] == 'succeeded'
        if run is not None:
            d['run'].append(run)
    print('\n'.join(rows))
    for d, v in per.items():
        avg = round(sum(v['run']) / len(v['run']), 1) if v['run'] else None
        print(f"{d}: {v['n']} tasks, {v['ok']} succeeded, avg run {avg}s")


def main():
    sys.stdout.reconfigure(encoding='utf-8')
    p = argparse.ArgumentParser()
    p.add_argument('--port', type=int, default=8787)
    p.add_argument('--add')
    p.add_argument('--param', action='append', default=[])
    p.add_argument('--target', default='any')
    p.add_argument('--approval', action='store_true', help='a message waits for approval')
    for v in ('approve', 'reject', 'cancel', 'show'):
        p.add_argument('--' + v)
    p.add_argument('--devices', action='store_true')
    p.add_argument('--stats', action='store_true')
    p.add_argument('--trust-first-key', action='append', default=[], help='a device id whose own key is pinned on its first beat')
    p.add_argument('--reply-to', help='wechat:蓝海乐 or wework:蓝海乐 (where 小藍 sends the results of queries)')
    a = p.parse_args()
    if not TOKEN:
        sys.exit('set MOCK_TOKEN first (the same value goes into the apps)')
    if a.add:
        inp = dict(kv.split('=', 1) for kv in a.param)
        t = call(a.port, 'POST', '/api/v1/tasks', {'type': a.add, 'input': inp, 'target_device': a.target,
                                                   'requires_approval_before_external_action': a.approval})
        print(t['task_id'])
        return
    for v in ('approve', 'reject', 'cancel'):
        if getattr(a, v):
            print(json.dumps(call(a.port, 'POST', f'/api/v1/tasks/{getattr(a, v)}/{v}'), ensure_ascii=False)[:300])
            return
    if a.show:
        print(json.dumps(call(a.port, 'GET', f'/api/v1/tasks/{a.show}'), ensure_ascii=False, indent=1))
        return
    if a.devices:
        print(json.dumps(call(a.port, 'GET', '/api/v1/devices'), ensure_ascii=False, indent=1))
        return
    if a.stats:
        stats(a.port)
        return
    TRUST_FIRST.update(a.trust_first_key)
    if a.reply_to:
        app, chat = a.reply_to.split(':', 1)
        REPLY.update(app=app, chat=chat)
    server = ThreadingHTTPServer(('0.0.0.0', a.port), Handler)
    print(f'gateway on port {a.port}; primary {PRIMARY}; events in {LOG}', flush=True)
    server.serve_forever()


if __name__ == '__main__':
    main()
