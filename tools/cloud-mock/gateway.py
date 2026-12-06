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
# 12-05 night run: 大藍 said 「找不到」 for 测试群／蓝海乐／企微测试群 once each before 23:51 (a Pilot bug: several groups
# named like 测试群) and was never given a report again all night. A 「not there」 is kept this long, then tried again.
NOT_THERE_S = float(os.environ.get('GATEWAY_NOT_THERE_S', 3600))
# 12-05 night run: 小藍 was down from 01:11 (iOS stopped Echo) and 37 reports queued for it, to go out hours late at once.
# A report not given out this long after it was made is dropped (logged), not sent late.
REPLY_TTL_S = float(os.environ.get('GATEWAY_REPLY_TTL_S', 1800))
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
        if t.get('reply_of') and t['status'] == 'queued' and time.time() - t['created_t'] > REPLY_TTL_S:
            t['status'] = 'cancelled'
            queue.remove(tid)
            log('reply_expired', {'task_id': tid, 'of': t['reply_of'], 'chat': t['input'].get('chat'),
                                  'waited_s': round(time.time() - t['created_t'])})
            continue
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
# 12-06 (user: 「貓和老鼠頭像的那個個微的號是改成主人藍海樂」「(哆啦A夢那位) 也叫蓝海乐」「小藍這邊他也是的」): on both
# 大藍's and 小藍's WeChat the owner is the friend under the remark 「主人蓝海乐」, and another friend is named 蓝海乐 itself.
# A WeChat send meant for the owner goes to the remark (only the owner has it); only that chat is approved.
OWNER_NAMES = {'蓝海乐': '主人蓝海乐'}


def on_phone(where):
    """The chat as the devices' WeChat shows it (OWNER_NAMES); WeCom's names as given."""
    if not where or where.get('app', 'wechat') != 'wechat':
        return where
    return {**where, 'chat': OWNER_NAMES.get(where.get('chat'), where.get('chat'))}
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
    """True / False / None (not known yet). A 「not there」 is the time it was said; after NOT_THERE_S it is None again
    (an old plain false, from before 12-05, counts as long ago)."""
    v = MEMBERS.get(f'{d}|{app}|{chat}')
    if v is True or v is None:
        return v
    return False if time.time() - float(v) < NOT_THERE_S else None


def learn(d, app, chat, yes):
    MEMBERS[f'{d}|{app}|{chat}'] = True if yes else round(time.time())
    with open(MEMBERS_FILE, 'w', encoding='utf-8') as f:
        json.dump(MEMBERS, f, ensure_ascii=False, indent=1)
    log('member', {'device_id': d, 'app': app, 'chat': chat, 'in': yes})


def new_task(tid, kind, inp, target, **extra):
    tasks[tid] = {'task_id': tid, 'type': kind, 'input': inp, 'target_device': target,
                  'requires_approval_before_external_action': False, 'idempotency_key': tid, 'status': 'queued',
                  'approval': 'none', 'created_at': stamp(), 'created_t': time.time(), 'events': [], 'declined_by': [], **extra}
    return tasks[tid]


def by_xiaolan(rid, where, text, of):
    where = on_phone(where)  # 12-06
    new_task(rid, 'wechat_send', {**where, 'text': text}, 'ipad_xiaolan_01', reply_of=of)
    queue.append(rid)
    log('reply_home', {'task_id': rid, 'of': of, 'by': '小蓝', 'chat': where.get('chat'), 'text': text[:80]})


SEND_CHATS = ('测试群', '企微测试群', '主人蓝海乐', '蓝海乐')  # 蓝海乐: the owner, sent to 主人蓝海乐
FOR_XIAOLAN = re.compile(r'^(?:大[蓝藍][，,\s]*)?(?:你)?(?:去|帮我)?(?:让|叫|请|喊|找|通知|交给)\s*小[蓝藍]\s*(?:去|帮我|帮忙|给我|来)?\s*[，,:：]?\s*')
SEND_ORDER = re.compile(r'^(?:去|到)?在?\s*(?:(微信|个微|企微|企业微信)(?:的|里|上)?\s*)?[「“"]?([^「」“”"\s]+?)[」”"]?\s*(?:里面|里|上)?\s*'
                        r'(?:发|说)(?:一下|一句|一条|个)?\s*[:：,，]?\s*(.+)$', re.S)


def handoff_job(text):
    """(type, input) for 小藍 from the owner's 「让小蓝…」 words (as the order lines read them), or None."""
    m = FOR_XIAOLAN.match(text.strip())
    if not m:
        return None
    rest = text.strip()[m.end():].strip()
    o = SEND_ORDER.match(rest)
    # 12-06: 「在企微测试群发」 read 企微 as the app and 测试群 as the chat (WeCom has no 测试群): the two together are the name
    name = (o.group(1) or '') + o.group(2) if o and (o.group(1) or '') + o.group(2) in SEND_CHATS else (o.group(2) if o else '')
    if o and name in SEND_CHATS:
        app = 'wework' if o.group(1) in ('企微', '企业微信') or name == '企微测试群' else 'wechat'
        chat = name if app == 'wework' else OWNER_NAMES.get(name, name)  # 12-06
        return 'wechat_send', {'app': app, 'chat': chat, 'text': o.group(3).strip()}
    if re.search(r'状态|电量|在线|还在吗', rest):
        return 'device_status', {}
    return None


def clip(s, n=500):
    """One line for a chat, at most n characters. 12-05 round 6: a 300-character cut ended 「…未计入正」 in the middle of
    正品; 大藍 sent it, saw its end cut and typed 「品」 alone, which the approval refused, and a reply that had gone out was
    told as not sent. Cut at a sentence's end (else a comma's), and said to be cut."""
    s = s.replace(chr(10), ' ')
    if len(s) <= n:
        return s
    head = s[:n - 4]
    k = max(head.rfind(c) for c in '。；;！？!?')
    if k < n // 2:
        k = max(head.rfind(c) for c in '，,、')
    return (head[:k + 1] if k >= n // 2 else head) + '（后略）'


def reply_home(t, d):
    """Duet 发布会 02: 结果回你的微信. Where: the task's own reply_to (the chat it came from), else --reply-to.
    Who (user 12-04: 「大藍如果在對應群里面就大藍來回…不在再由小藍來回」): a result of 大藍's goes back from 大藍's own
    WeChat when it is in that chat (or not known yet: it tries, and says if the chat is not there), as its next job;
    else, or when it could not, from 小藍."""
    # user 12-04 「我私信發他指令，他也回這個私信回我」: a send someone asked 小藍 for in a chat (mockqiwei's duetHandOff)
    # is told back in that chat, by 小藍
    if t['type'] == 'wechat_send' and t.get('reply_to') and not t.get('reply_of') and not t.get('replied'):
        t['replied'] = True
        inp, ans = t['input'], str((t.get('result') or {}).get('answer') or '')
        said = (f"【小蓝】已在「{inp.get('chat')}」发了：{inp.get('text', '')}" if t['status'] == 'succeeded'
                else f"【小蓝】没在「{inp.get('chat')}」发出去：{ans or '没有结果'}")
        by_xiaolan('reply-' + t['task_id'], t['reply_to'], clip(said), t['task_id'])
        return
    # a status goes back only when its task says where (12-04: every any-status to 蓝海乐 was 7 messages in a round)
    where = t.get('reply_to') or (REPLY if t['type'] == 'phone_task' else None)
    if not where or t['type'] not in ('phone_task', 'device_status') or t.get('replied') or t.get('reply_of'):
        return
    t['replied'] = True
    what = t['input'].get('instruction') or ('设备状态' if t['type'] == 'device_status' else t['type'])
    ans = str((t.get('result') or {}).get('answer') or ('没有结果' if t['status'] != 'succeeded' else '完成'))
    # one line, no emoji: typed on a phone, and a new line would be Enter (sent half)
    text = f"【{NAMES.get(d, d)}】{what} → {ans if t['status'] == 'succeeded' or ans.startswith('失败') else '失败：' + ans}"
    text = clip(text)
    app, chat = where.get('app', 'wechat'), where.get('chat', '')
    # user 12-04 21:40 「大藍做完，讓大藍自己匯報，實在不行的情況下小藍再給他匯報」: 大藍 tries every chat first, a 企微 one
    # too (from its own WeChat, same chat name: a 企微 group with WeChat members shows there); only a chat it said it is
    # not in goes straight to 小藍.
    if d == PRIMARY and member(d, 'wechat', chat) is not False and online(d):
        rid = 'reply-' + t['task_id']
        chat_here = OWNER_NAMES.get(chat, chat)  # 12-06: the name on 大藍's own WeChat (a 企微 group's too)
        # the goal only, not how (user 12-04: the server gives jobs and watches; the phone works out the way itself)
        # 12-05 round 7: twice the words were taken for a job (a failed one finished in 淘宝 for eight minutes, a done one
        # done again); only sending them is this job
        say = (f'在微信「{chat_here}」里发这句话，原文照发：{text}　只发这一句：句子里说的事别的任务已经做过了，不要再去做、不要去查，'
               f'也不要改字。没有这个聊天就回答“找不到「{chat_here}」”，不要发给别人。')
        # the send waits for approval: the server lets it go only into that chat with those words (check_send)
        new_task(rid, 'phone_task', {'instruction': say}, d, reply_of=t['task_id'], reply_where=where, reply_text=text,
                 reply_chat=chat_here, requires_approval_before_external_action=True)
        queue.insert(0, rid)  # 大藍's next job: the reply to what it just found
        log('reply_home', {'task_id': rid, 'of': t['task_id'], 'by': '大蓝', 'chat': chat, 'app': app, 'text': text[:80]})
        return
    by_xiaolan('reply-' + t['task_id'], where, text, t['task_id'])


def check_send(t):
    """大藍 asks before it sends (CloudBridge.approve: the words, and the chat title on its screen): a reply of ours goes
    only into the chat it is for, with the words given; anything else is refused (then 小藍 sends it)."""
    req, where, text = t.get('approval_request') or {}, t.get('reply_where'), t.get('reply_text')
    if not where or not text:
        return
    # 12-05 round 7: 「企微测试群（6人）Q」 — a member count with 人, and WeCom's mark read as a letter after it
    dest = re.sub(r'\s*[(（][^)）]*[)）]\s*[A-Za-z@]{0,2}\s*$', '', (req.get('destination') or '').strip())
    said, want = (req.get('text') or '').strip(), text.strip()
    # the words given, or the same words with a tail cut off (12-04 22:56: 大藍 dropped its own false 「已在测试群中回复」 from
    # the end and was refused): nothing added, at least 60% of them kept
    same = said == want or (len(said) >= 0.6 * len(want) and want.startswith(said))
    # 12-05 20:05: 大藍's WeChat shows the owner's chat under the remark 「主人蓝海乐」 (user: 「改成主人藍海樂」); a person's
    # chat with a remark before its name is that chat, a group's name only whole (测试群 is not 企微测试群)
    chat = t.get('reply_chat') or where.get('chat') or ''  # 12-06: 大藍's own name for it (OWNER_NAMES)
    named = dest == chat or (bool(chat) and not chat.endswith('群') and not dest.endswith('群') and dest.endswith(chat)
                             and len(dest) - len(chat) <= 4)
    ok = req.get('action') == 'send_message' and named and same
    # 12-04 22:32: 大藍 typed 「蓝海乐」 into WeChat's search box and its own check took that for a message about to go
    # (no chat title on a search page); refused, the whole reply ended and 小藍 sent it. The chat's own name typed where
    # no chat is open is the search for it: let it go, not counted as the reply sent.
    if not ok and not dest and (req.get('text') or '').strip() == where.get('chat'):
        t['approval'] = 'approved'
        log('search_approved', {'task_id': t['task_id'], 'chat': where.get('chat')})
        return
    t['sent_ok'] = ok
    t['approval'] = 'approved' if ok else 'rejected'
    log('send_approved' if ok else 'send_refused', {'task_id': t['task_id'], 'destination': req.get('destination'),
                                                    'chat': where.get('chat'), 'same_words': same})


def reply_done(t, d):
    """大藍's own reply ended: learned whether it is in that chat; when it did not send, 小藍 sends the same words."""
    where, text = t.get('reply_where'), t.get('reply_text')
    if not where or not text:
        return
    ans = str((t.get('result') or {}).get('answer') or '')
    # 12-04 10:48: 大藍 sent it (the server had approved that chat and those words), then its own finishing check refused
    # 「done」 three times (the words named 天气, an app this run never opened) and it ended failed; 小藍 sent it again →
    # twice in 测试群. Approved is taken as sent, whatever the run's end.
    chat = where.get('chat', '')
    if t.get('sent_ok'):  # its message itself was approved (a search let through is not)
        MISSES.pop(f'{d}|wechat|{chat}', None)
        learn(d, 'wechat', chat, True)
        log('reply_sent', {'task_id': t['task_id'], 'by': '大蓝', 'status': t['status']})
        return
    if t['status'] == 'succeeded' and not any(w in ans for w in NOT_THERE):
        learn(d, 'wechat', chat, True)
        return
    # it did not send. Only its own 「找不到」 marks a chat as not its (12-04: 蓝海乐 was marked not-there from two missed
    # runs on a weak model, and every later result for 蓝海乐 went to 小藍); a miss only hands this one reply to 小藍.
    MISSES[f'{d}|wechat|{chat}'] = MISSES.get(f'{d}|wechat|{chat}', 0) + 1
    if any(w in ans for w in NOT_THERE):
        # 12-06: if 大藍 was already confirmed in this chat (True), require 2 consecutive 「找不到」 before cooling it down
        # for 1 hour (a single mis-tap into Apple Messages must not kick 大藍 out of 测试群 for an hour).
        if MEMBERS.get(f'{d}|wechat|{chat}') is not True or MISSES.get(f'{d}|wechat|{chat}', 0) >= 2:
            learn(d, 'wechat', chat, False)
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
            # 12-05 list #12 (user 12-04: 「私信大藍『讓小藍…』，小藍做完私信回」): 大藍 hands the owner's words over; 小藍
            # sends into a chat it was told (or tells its status), and says so in the chat the words came from.
            if parts[:3] == ['api', 'v1', 'devices'] and len(parts) == 5 and parts[4] == 'handoff':
                where = body.get('reply_to') or {}
                job = handoff_job(str(body.get('text') or ''))
                if not job or not where.get('chat'):
                    log('handoff_refused', {'from': parts[3], 'text': str(body.get('text') or '')[:80]})
                    return self.reply(422, {'error': '小蓝只能在测试群、企微测试群、主人蓝海乐里发消息，或报告自己的状态'})
                kind, inp = job
                tid = str(uuid.uuid4())
                t = new_task(tid, kind, inp, 'ipad_xiaolan_01', reply_to=where)
                queue.append(tid)
                log('handoff', {'from': parts[3], 'task_id': tid, 'type': kind, 'input': inp, 'reply_to': where})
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
                        # 12-04 21:18: 大藍's result for 测试群 was refused (no chat title), and 小藍's send of it met a
                        # banner and was held back: the result never got there. A result 小藍 did not send goes once more.
                        if (st == 'failed' and t['type'] == 'wechat_send' and t.get('reply_of')
                                and not t['task_id'].startswith('reply3-')):
                            by_xiaolan('reply3-' + t['reply_of'], {k: v for k, v in t['input'].items() if k != 'text'},
                                       t['input'].get('text', ''), t['reply_of'])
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
