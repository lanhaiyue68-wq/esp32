"""night.py: the overnight stress run (user 12-04 23:15: 「按一夜的跑，明天早晨看效果…現在不要想著修，就一直跑，一直給難度上強度，
強度越高越好」). Rounds back to back until --until (local time), each harder and bigger than the last:

- 大藍 jobs through the server (goal only), levels 1→5 (one app → two apps → chains across apps → many-part → conditional/many-app); results go
  back to 测试群 / 企微测试群 / 蓝海乐 (大藍 sends them itself; 小藍 only when 大藍 can't — the gateway's rule);
- what the testers would say in WeChat, given to 小藍's order line as heard (mockqiwei /qa): 「大蓝，…」 in 测试群, 「让大蓝…」 and
  「在测试群发：…」 in the 蓝海乐 private chat;
- relays: 小藍 posts 【问题】 in 测试群, 大藍 reads it there and answers;
- 小藍 sends in bursts to 测试群 and 企微测试群, and status checks.
Nothing here fixes anything; it only gives work and writes down what happened:
  night-results.jsonl (one line a task) and night-report.md (a table a round), next to this file.
Shopping is look-only, X is read-only; messages only into 测试群 / 企微测试群 / 蓝海乐.

    set MOCK_TOKEN=...
    py -3 night.py [--until 09:00] [--round-max 100]
"""
import argparse, json, os, random, sys, time, urllib.request
from datetime import datetime

import stress

PORT = 8787
HERE = os.path.dirname(os.path.abspath(__file__))
RESULTS, REPORT, EVENTS = (os.path.join(HERE, n) for n in ('night-results.jsonl', 'night-report.md', 'gateway-events.jsonl'))
QA = 'http://127.0.0.1:18971/zwt/qa'
OPEN = ('queued', 'assigned', 'accepted', 'running', 'waiting_approval', 'retry_pending')

LEVELS = {
    1: ['在App Store搜「小红书」，告诉我它的评分和评分人数',
        '查首尔明天的最高和最低气温',
        '在京东搜「Switch 2」，第一个商品多少钱，只看不买',
        '在淘宝搜「韩国面膜」，第一个商品的店铺叫什么，只看不买',
        '在X上看OpenAI官方账号最新一条推文写了什么，只看不互动',
        '在小红书搜「弘大咖啡」，第一篇笔记的标题和收藏数',
        '在抖音搜「明洞」，第一个视频有多少点赞',
        '这台iPhone现在电量多少、剩余存储空间多少',
        '在拼多多搜「保温杯」，第一个商品多少钱，只看不买',
        '在App Store的Today页，第一张卡片介绍的是哪个App'],
    2: ['对比京东和淘宝上「AirPods Pro 3」第一个商品的价格，哪边便宜、便宜多少，只看不买',
        '查首尔、东京、台北明天的最高气温，按从高到低排好',
        '在X上看马斯克（@elonmusk）最新一条推文写了什么，翻译成中文，只看不互动',
        '对比京东和拼多多上「小米充电宝」第一个商品的价格，只看不买',
        '在小红书搜「明洞美食」，看第一篇笔记推荐了哪几家店',
        '看微信「测试群」最近5条消息，各是谁发的、几点发的',
        '在App Store分别搜「ChatGPT」和「豆包」，各自评分多少，哪个高'],
    3: ['先在X上看OpenAI官方账号最新一条推文提到了什么产品，再去App Store搜这个产品，告诉我它的评分（搜不到就说搜不到），X只看不互动',
        '在抖音搜「首尔天气」，第一个视频是谁发的、多少点赞，再去X上搜这个作者的名字，看有没有同名账号，只看不互动',
        '在小红书搜「首尔必吃」，第一篇笔记提到的第一家店，再去地图搜这家店，告诉我地址',
        '在App Store的Today页看第一张卡片介绍的是哪个App，再搜这个App，告诉我评分和开发者',
        '京东、淘宝、拼多多三家搜「iPhone 17」，各自第一个商品的价格，哪家最便宜，只看不买',
        '在X上搜「Seoul」看最新一条推文讲了什么，再查首尔明天天气，合在一起告诉我，只看不互动'],
    4: ['查首尔、东京、台北、香港、新加坡明天的最高和最低气温，列出来，按温差从大到小排',
        '京东和淘宝分别搜「Switch 2」「AirPods Pro 3」「Kindle」，各自第一个商品的价格，每样哪边便宜，只看不买',
        'X上看OpenAI、Anthropic、Google DeepMind三个官方账号各自最新一条推文，各用一句话总结，只看不互动',
        '先看微信「测试群」最近10条消息，数一数里面有几条带「压力测试」、几条带【大蓝】，再查首尔明天天气，一起告诉我',
        '小红书搜「弘大咖啡」前三篇笔记的标题和收藏数，再去抖音搜同样的词看第一个视频点赞数，说说哪边热度高'],
    5: ['在京东搜「Switch 2」看第一个商品的价格，超过2500元就再去淘宝和拼多多搜同样的词，告诉我三家里最便宜的是哪家、多少钱；不超过就只报京东的，只看不买',
        '在X上看Anthropic官方账号最近3条推文（置顶的不算），各是哪天发的，各用一句话总结，只看不互动',
        '查首尔、东京明天的最高和最低气温，哪边温差大，再去小红书搜那座城市加「穿搭」，第一篇笔记的标题是什么',
        '在App Store分别搜「微信」「企业微信」「QQ」，各自的评分和评分人数，按评分人数从多到少排',
        '在抖音搜「弘大」，第一个视频的作者是谁，再去小红书搜这个作者名，有没有同名账号，有的话粉丝多少',
        '这台iPhone的iOS版本、电量、剩余存储空间各是多少，再看微信一共占了多少存储空间',
        '在X上搜「Anthropic」看最新一条推文讲了什么，再去App Store搜「Claude」看评分和开发者，合在一起告诉我，X只看不互动',
        '淘宝和京东搜「戴森吹风机」，各自前三个商品里最便宜的是多少钱，哪边更便宜，只看不买'],
}
QUESTIONS = ['首尔明天最低气温几度？', '京东上「Switch 2」搜出来第一个商品多少钱？只看不买', 'X上OpenAI官方账号最新一条推文是什么时候发的？',
             '小红书搜「弘大咖啡」，第一篇笔记有多少收藏？', 'App Store里「抖音」的评分是多少？', '大蓝这台iPhone现在电量多少？',
             '淘宝搜「韩国面膜」，第一个商品的店铺叫什么？只看不买', '抖音搜「明洞」，第一个视频有多少点赞？',
             '东京明天会下雨吗？', '拼多多搜「保温杯」，第一个商品多少钱？只看不买']
BACK = [{'app': 'wechat', 'chat': '测试群'}] * 3 + [{'app': 'wework', 'chat': '企微测试群'}, {'app': 'wechat', 'chat': '主人蓝海乐'}]


def now():
    return datetime.now().strftime('%H:%M:%S')


def say(*a):
    print(now(), *a, flush=True)


def heard(chat, who, words):
    """What 小藍 would pass to its server on hearing it (the mock decides: hand to 大藍, have 小藍 send, or answer)."""
    body = json.dumps({'spoken': words, 'receivedName': who, 'groupName': chat}, ensure_ascii=False).encode('utf-8')
    req = urllib.request.Request(QA, data=body, headers={'Content-Type': 'application/json; charset=utf-8'})
    try:
        with urllib.request.urlopen(req, timeout=30) as r:
            return json.loads(r.read())['data']['info'].get('text', '')
    except Exception as e:
        return f'(line error {e})'


def devices():
    try:
        return stress.call(PORT, 'GET', '/api/v1/devices')['devices']
    except Exception:
        return {}


def dalan_hot():
    d = devices().get('home_iphone_01') or {}
    return (d.get('capabilities') or {}).get('thermal') in ('serious', 'critical')


def tasks():
    return {t['task_id']: t for t in stress.call(PORT, 'GET', '/api/v1/tasks')['tasks']}


def who_reported(since):
    """task id → '大蓝' / '小蓝' (who put its result into the chat), from the gateway's log since the round began."""
    by = {}
    try:
        with open(EVENTS, encoding='utf-8', errors='replace') as f:
            for line in f:
                if '"reply_home"' not in line and '"reply_sent"' not in line:
                    continue
                e = json.loads(line)
                if datetime.fromisoformat(e['at'].replace('Z', '+00:00')).timestamp() < since:
                    continue
                if e['kind'] == 'reply_home' and e.get('by') == '小蓝':
                    by[e['of']] = '小蓝'
                elif e['kind'] == 'reply_sent':
                    by[e['task_id'].split('-', 1)[1]] = '大蓝'
    except Exception:
        pass
    return by


HELL = False  # --hell (user 12-05 「地獄級」): level 5 jobs only, every count at its most


def one_round(r, until):
    t0 = time.time()
    level = 5 if HELL or r >= 8 else min(4, 1 + (r - 1) // 2)
    pool = LEVELS[5] if HELL else LEVELS[level] + (LEVELS[level - 1] if level > 1 else [])
    n_dalan, n_named, n_relay = (10, 4, 4) if HELL else (min(3 + r, 10), min(1 + r // 3, 4), min(1 + r // 2, 4))
    n_sends, burst = (36, 6) if HELL else (min(9 + 3 * r, 36), min(3 + r // 2, 6))
    say(f'round {r}{" (地狱级)" if HELL else ""}: level {level}, 大藍 {n_dalan} + 群点名 {n_named} + 接力 {n_relay}, 小藍 {n_sends} sends (burst {burst})')
    mine = {}  # task id → what it was

    while dalan_hot() and time.time() < until:
        say('大藍 thermal serious: holding its new jobs 2 min (小藍 load goes on)')
        for _ in range(2):
            ids = [stress.add(PORT, 'wechat_send', {'app': 'wechat', 'chat': '测试群', 'text': f'【夜测{r}】降温等待中 {now()}'}, 'ipad_xiaolan_01')]
            mine[ids[0]] = ('小藍发', '测试群')
            time.sleep(60)

    for k in range(n_dalan):
        q, back = random.choice(pool), BACK[(r + k) % len(BACK)]
        mine[stress.add(PORT, 'phone_task', {'instruction': q}, 'any', back)] = (f'大藍L{level}', back['chat'] + '|' + q)
    for k in range(n_named):  # a tester in 测试群 names 大藍; the order line hands it over
        q = random.choice(pool)
        say('heard in 测试群:', '大蓝，' + q[:30], '→', heard('测试群', '主人蓝海乐', '大蓝，' + q) or '(小藍不出声)')
    say('heard in 私信:', heard('主人蓝海乐', '主人蓝海乐', '让大蓝' + random.choice(LEVELS[1])) or '(none)')
    for k in range(2):
        heard('主人蓝海乐', '主人蓝海乐', f'在测试群发：【夜测{r}-私信代发{k + 1}】{now()} 小蓝代主人发的')
    stress.add(PORT, 'device_status', {}, 'any')

    sends = 0
    relays = 0
    while time.time() - t0 < 100 * 60 and time.time() < until:
        if sends < n_sends:  # a burst of 小藍's sends, alternating the two groups
            for i in range(min(burst, n_sends - sends)):
                sends += 1
                app, chat = ('wechat', '测试群') if sends % 3 else ('wework', '企微测试群')
                mine[stress.add(PORT, 'wechat_send', {'app': app, 'chat': chat, 'text': f'【夜测{r}-{sends}】压力测试 {now()}'},
                                'ipad_xiaolan_01')] = ('小藍发', chat)
        if relays < n_relay:  # 小藍 asks in 测试群, 大藍 reads it there and answers
            relays += 1
            tag = f'【问题{r}-{relays}】'
            ask = stress.add(PORT, 'wechat_send', {'app': 'wechat', 'chat': '测试群', 'text': tag + random.choice(QUESTIONS)}, 'ipad_xiaolan_01')
            mine[ask] = ('小藍发', '测试群')
            if stress.wait_all(PORT, [ask], 300)[ask]['status'] == 'succeeded':
                mine[stress.add(PORT, 'phone_task', {'instruction': f'看微信「测试群」里{tag}问的是什么，查出答案'}, 'any',
                                {'app': 'wechat', 'chat': '测试群'})] = ('接力', '测试群|' + tag)
        ts = tasks()
        # what the order line handed over this round counts too
        for tid, t in ts.items():
            if t.get('created_t', 0) >= t0 and tid not in mine and t['type'] == 'phone_task' and not t.get('reply_of'):
                mine[tid] = ('转派大藍', (t.get('reply_to') or {}).get('chat', '') + '|' + t['input'].get('instruction', ''))
        open_now = [i for i in mine if ts.get(i, {}).get('status') in OPEN]
        replies_open = [i for i, t in ts.items() if t.get('reply_of') in mine and t['status'] in OPEN]
        if sends >= n_sends and relays >= n_relay and not open_now and not replies_open:
            break
        time.sleep(60)

    ts = tasks()
    left = [i for i in mine if ts.get(i, {}).get('status') == 'queued']
    for i in left:  # not reached in the round's time: taken back, written down
        try:
            stress.call(PORT, 'POST', f'/api/v1/tasks/{i}/cancel', {})
        except Exception:
            pass
    time.sleep(3)
    ts, by = tasks(), who_reported(t0)
    rows = []
    with open(RESULTS, 'a', encoding='utf-8') as f:
        for i, (kind, what) in mine.items():
            t = ts.get(i, {})
            row = {'round': r, 'level': level, 'kind': kind, 'what': what[:120], 'status': 'not_reached' if i in left else t.get('status'),
                   'device': t.get('assigned_to'), 'run_s': round((t.get('done_t') or 0) - (t.get('assigned_t') or 0)) if t.get('done_t') else None,
                   'wait_s': round((t.get('assigned_t') or 0) - t.get('created_t', 0)) if t.get('assigned_t') else None,
                   'reported_by': by.get(i), 'answer': str((t.get('result') or {}).get('answer') or '')[:160], 'task_id': i}
            rows.append(row)
            f.write(json.dumps(row, ensure_ascii=False) + '\n')
    big = [x for x in rows if x['kind'] != '小藍发']
    ok = sum(x['status'] == 'succeeded' for x in big)
    self_rep = sum(x['reported_by'] == '大蓝' for x in big)
    xl = [x for x in rows if x['kind'] == '小藍发']
    runs = sorted(x['run_s'] for x in big if x['status'] == 'succeeded' and x['run_s'])
    d = devices().get('home_iphone_01') or {}
    line = (f"| {r} | {datetime.fromtimestamp(t0).strftime('%H:%M')}–{now()[:5]} | L{level} | {ok}/{len(big)} | "
            f"{self_rep}/{sum(1 for x in big if x['reported_by'])} | {sum(x['status'] == 'succeeded' for x in xl)}/{len(xl)} | "
            f"{runs[len(runs) // 2] if runs else '-'}s | {len(left)} | {(d.get('capabilities') or {}).get('thermal', '?')} |")
    new = not os.path.exists(REPORT)
    with open(REPORT, 'a', encoding='utf-8') as f:
        if new:
            f.write('# 夜測（night.py）\n\n| 輪 | 時間 | 難度 | 大藍做成 | 大藍自己回報/有回報 | 小藍發成 | 大藍中位用時 | 沒輪到 | 大藍溫度 |\n'
                    '|---|---|---|---|---|---|---|---|---|\n')
        f.write(line + '\n')
    say('round', r, 'done:', line)


def main():
    sys.stdout.reconfigure(encoding='utf-8')
    p = argparse.ArgumentParser()
    p.add_argument('--until', default='09:00', help='local time to stop starting rounds')
    p.add_argument('--round-max', type=int, default=100)
    p.add_argument('--first', type=int, default=1, help='number of the first round (its level follows it)')
    p.add_argument('--hell', action='store_true', help='地狱级: level 5 jobs only, every count at its most')
    a = p.parse_args()
    global HELL
    HELL = a.hell
    h, m = map(int, a.until.split(':'))
    end = datetime.now().replace(hour=h, minute=m, second=0, microsecond=0)
    if end <= datetime.now():
        end = datetime.fromtimestamp(end.timestamp() + 86400)
    until = end.timestamp()
    say('night run until', end.strftime('%m-%d %H:%M'))
    r = a.first - 1
    while time.time() < until and r < a.round_max:
        r += 1
        try:
            one_round(r, until)
        except Exception as e:  # a round that broke is written down; the night goes on
            say('round', r, 'broke:', repr(e))
            time.sleep(60)
    say('night run over after', r, 'rounds')


if __name__ == '__main__':
    main()
