"""大藍（Pilot）真機基本動作清單：每次編譯前、裝新版後先跑，全過才跑地獄級。

用 USB 測試通道（D:/AIProjects/agent-toolbox/iphone-logs/lan_usb.py）送動作，每步之後讀畫面文字判斷過或不過。
跑法：%APPDATA%/uv/tools/pymobiledevice3/Scripts/python.exe pilot_check.py [--only 名稱片段]
只動：主畫面、App 資料庫、App Store、京東、X、設定、微信搜尋框（打字不送出）。不碰聊天、不發訊息。
"""
import asyncio, sys, json, time, re
sys.path.insert(0, 'D:/AIProjects/agent-toolbox/iphone-logs')
import lan_usb


async def ocr():
    st, p = await lan_usb.call('GET', '/ocr', timeout=30)
    out = []
    for row in json.loads(p.decode('utf-8', 'replace')).get('rows', []):
        for cell in row:
            m = re.match(r'(.*) @([\d.]+),([\d.]+) ', cell)
            if m:
                out.append((m.group(1), float(m.group(2)), float(m.group(3))))
    return out


def home(ws):  # the Home Screen: its 搜尋 pill over the dock
    return any('搜尋' in t and 0.8 < y < 0.88 for t, x, y in ws)


def library(ws):
    return any('資料庫' in t and y < 0.15 for t, x, y in ws) and not any(t == '取消' for t, x, y in ws)


def library_list(ws):
    return any('資料庫' in t and y < 0.15 for t, x, y in ws) and any(t == '取消' for t, x, y in ws)


def has(*keys):
    return lambda ws: any(any(k in t for k in keys) for t, x, y in ws)


def field_is(text):  # the top search box holds exactly `text`
    return lambda ws: any(t.replace(' ', '') == text and y < 0.13 for t, x, y in ws)


G = lambda **kw: ('g', kw)
CHECKS = [
    # name, steps, test
    ('開微信', [G(do='open', app='微信')], has('通讯录', '通訊錄', '发现', '發現', '取消', '微信')),
    ('微信回主畫面', [G(do='home')], home),
    ('開京東', [G(do='open', app='京东')], has('购物车', '首页', '我的', '搜索')),
    ('京東回主畫面', [G(do='home')], home),
    ('開 App Store', [G(do='open', app='App Store')], has('Today', '今日', '遊戲', '游戏', '搜尋', '搜索')),
    ('App Store 回主畫面', [G(do='home')], home),
    ('開 X', [G(do='open', app='X')], has('為你推薦', '为你推荐', 'For you', '正在跟隨', '关注')),
    ('X 回主畫面', [G(do='home')], home),
    ('開設定', [G(do='open', app='设置')], has('設定', '设置', '通用', '一般')),
    ('設定回主畫面', [G(do='home')], home),
    # App 資料庫：往左翻進去，再回主畫面（232：平平往右滑）
    ('翻進 App 資料庫', [G(do='home')] + [G(do='swipe', x1=0.9, y1=0.5, x2=0.1, y2=0.5)] * 6, library),
    ('資料庫格子回主畫面', [G(do='home')], home),
    # 字母清單＋鍵盤：點搜尋框打開，再回主畫面（232：先點取消）
    ('打開字母清單', [G(do='home')] + [G(do='swipe', x1=0.9, y1=0.5, x2=0.1, y2=0.5)] * 6
     + [G(do='tap', x=0.5, y=0.112, aim=True)], library_list),
    ('字母清單回主畫面', [G(do='home')], home),
    # 微信搜尋框留著舊字：點下去再打字，框裡只能剩新字（232：clear）
    ('微信搜尋框清舊字', [G(do='open', app='微信'), G(do='tap', x=0.336, y=0.098, aim=True), G(do='type', text='测试群', clear=True)],
     field_is('测试群')),
    ('最後回主畫面', [G(do='home')], home),
]


async def run(only=None):
    passed = total = 0
    for name, steps, test in CHECKS:
        if only and only not in name:
            continue
        total += 1
        began = time.time()
        reply = ''
        for kind, body in steps:
            st, p = await lan_usb.call('POST', '/gesture', body, timeout=120)
            reply = p.decode('utf-8', 'replace')[:60]
            await asyncio.sleep(0.6)
            if body.get('do') == 'swipe' and library(await ocr()):
                break  # in the App Library: the rest of the page turns are not needed
        await asyncio.sleep(1.2)
        ws = await ocr()
        good = test(ws)
        passed += good
        words = ' '.join(t for t, x, y in ws[:8])[:70]
        print(f"{'PASS' if good else 'FAIL'} {name:<12} {time.time() - began:5.1f}s {reply[:34]} | {words}", flush=True)
    print(f'{passed}/{total} passed')


if __name__ == '__main__':
    only = sys.argv[sys.argv.index('--only') + 1] if '--only' in sys.argv else None
    asyncio.run(run(only))
