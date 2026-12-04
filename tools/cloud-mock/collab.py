"""collab.py: 大藍 and 小藍 hand work to each other through the server (Duet 05, user 12-04 "讓他倆相互搭配合，越難越好").

For each question: 小藍 posts 【问题k】<question> into a WeChat group; once it is there, 大藍 is given "read what 【问题k】 asks
in that group and find the answer", its result going back into the same group (by 大藍 itself when it is a member, else
by 小藍, the server's usual rule). The next question is posted without waiting for 大藍, so the jobs overlap.

  py -3 collab.py [--port 8787] [--chat 测试群] [--gap 60] [--timeout 5400]
"""
import argparse
import sys
import time

import stress

QUESTIONS = [
    '首尔明天最低气温几度？',
    '京东上「Switch 2」搜出来第一个商品多少钱？只看不买',
    'X上OpenAI官方账号最新一条推文是什么时候发的？',
    '小红书搜「弘大咖啡」，第一篇笔记有多少收藏？',
    'App Store里「抖音」的评分是多少？',
    '大蓝这台iPhone现在电量多少？',
    '淘宝搜「韩国面膜」，第一个商品的店铺叫什么？只看不买',
    '抖音搜「明洞」，第一个视频有多少点赞？',
]


def main():
    sys.stdout.reconfigure(encoding='utf-8')
    p = argparse.ArgumentParser()
    p.add_argument('--port', type=int, default=8787)
    p.add_argument('--chat', default='测试群')
    p.add_argument('--gap', type=int, default=60, help='seconds between questions')
    p.add_argument('--timeout', type=int, default=5400)
    a = p.parse_args()
    stamp = time.strftime('%H%M')
    asks, jobs = [], []
    for k, q in enumerate(QUESTIONS, 1):
        tag = f'【问题{stamp}-{k}】'
        ask = stress.add(a.port, 'wechat_send', {'app': 'wechat', 'chat': a.chat, 'text': tag + q}, 'ipad_xiaolan_01')
        asks.append(ask)
        t = stress.wait_all(a.port, [ask], 300)[ask]
        print(f'{time.strftime("%H:%M:%S")} 小藍 asked {tag}: {t["status"]}', flush=True)
        if t['status'] == 'succeeded':
            goal = f'看微信「{a.chat}」里{tag}问的是什么，查出答案'
            jobs.append((tag, stress.add(a.port, 'phone_task', {'instruction': goal}, 'any',
                                         {'app': 'wechat', 'chat': a.chat})))
        time.sleep(a.gap)
    ts = stress.wait_all(a.port, [j for _, j in jobs], a.timeout)
    ok = 0
    for tag, j in jobs:
        t = ts[j]
        ok += t['status'] == 'succeeded'
        run = round((t.get('done_t') or 0) - (t.get('assigned_t') or 0))
        print(f"{tag} {t['status']} {run}s | {((t.get('result') or {}).get('answer') or '')[:90]}")
    print(f'asked {len(jobs)}/{len(QUESTIONS)}, answered {ok}/{len(jobs)}')


if __name__ == '__main__':
    main()
