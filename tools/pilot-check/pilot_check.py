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
    ('開微信', [G(do='open', app='微信'), ('wechat_list', {})], has('通讯录', '通訊錄', '发现', '發現', '取消', '微信')),
    ('微信回主畫面', [G(do='home')], home),
    ('開京東', [G(do='open', app='京东')], has('购物车', '首页', '我的', '搜索')),
    ('京東回主畫面', [G(do='home')], home),
    ('開 App Store', [G(do='open', app='App Store')], has('Today', '今日', '遊戲', '游戏', '搜尋', '搜索')),
    ('App Store 回主畫面', [G(do='home')], home),
    ('開 X', [G(do='open', app='X')], has('為你推薦', '为你推荐', 'For you', '正在跟隨', '关注')),
    ('X 回主畫面', [G(do='home')], home),
    ('開設定', [G(do='open', app='设置')], has('設定', '设置', '通用', '一般', '儲存空間', '储存空间')),  # 子頁也算
    ('設定回主畫面', [G(do='home')], home),
    # App 資料庫：往左翻進去，再回主畫面（232：平平往右滑）
    ('翻進 App 資料庫', [G(do='home')] + [G(do='swipe', x1=0.9, y1=0.5, x2=0.1, y2=0.5)] * 6, library),
    ('資料庫格子回主畫面', [G(do='home')], home),
    # 字母清單＋鍵盤：點搜尋框打開，再回主畫面（232：先點取消）
    ('打開字母清單', [G(do='home')] + [G(do='swipe', x1=0.9, y1=0.5, x2=0.1, y2=0.5)] * 6
     + [('open_list', {})], library_list),
    ('字母清單回主畫面', [G(do='home')], home),
    # 微信搜尋框留著舊字：點下去再打字，框裡只能剩新字（232：clear）
    # 先在搜尋框打「蓝海乐」當舊字，再點框中間、打「测试群」（clear）：框裡只能剩「测试群」
    ('微信搜尋框清舊字', [G(do='open', app='微信'), ('wechat_list', {}), ('wechat_search', {}), G(do='type', text='蓝海乐'),
                    G(do='tap', x=0.3, y=0.098, aim=True), G(do='type', text='测试群', clear=True)], field_is('测试群')),
    # 233: left for WeChat's list (its tabs at the bottom), not only 「no 取消」 (03:52 passed with the search still up)
    ('離開微信搜尋', [('wechat_leave_search', {})], lambda ws: any(t in ('通讯录', '通訊錄', '发现', '發現') and y > 0.85 for t, x, y in ws)),
    ('最後回主畫面', [G(do='home')], home),
]


async def tap_word(word, below=1.0, exact=True):
    for t, x, y in await ocr():
        if (t == word if exact else word in t) and y < below:
            return await lan_usb.call('POST', '/gesture', {'do': 'tap', 'x': x, 'y': y, 'aim': True}, timeout=60)
    return 0, b'{"no": "%s"}' % word.encode()


async def special(kind, arg):
    if kind == 'open_list':  # the App Library's field, tapped once no banner hides it (twice at most)
        for _ in range(2):
            ws = await ocr()
            if any(t in ('现在', '現在') and y < 0.15 for t, x, y in ws):
                await asyncio.sleep(4)  # a notification banner over the field: let it go
            await lan_usb.call('POST', '/gesture', {'do': 'tap', 'x': 0.5, 'y': 0.112, 'aim': True}, timeout=60)
            await asyncio.sleep(1)
            if library_list(await ocr()):
                break
        return 200, b'{}'
    if kind == 'wechat_list':  # 233 (12-06): WeChat opened inside a chat (文件传输助手 with an IPA): back to its list by the
        # edge swipe only, nothing in the chat read or touched; its search page (取消 at the top) is left as it is
        for _ in range(2):
            ws = await ocr()
            if any(t in ('通讯录', '通訊錄', '发现', '發現') and y > 0.85 for t, x, y in ws) or any(t == '取消' and y < 0.15 for t, x, y in ws):
                return 200, b'{"list": true}'
            # 233 (03:50: the IPA's preview page took no edge swipe): its 「‹」 under the red time capsule (y 0.09, well
            # below it), as a chat's and its search's
            await lan_usb.call('POST', '/gesture', {'do': 'tap', 'x': 0.06, 'y': 0.095}, timeout=60)
            await asyncio.sleep(1.0)
        return 200, b'{"list": false}'
    if kind == 'wechat_leave_search':  # 233: this WeChat's search has 「‹」 at its left, no 取消 (03:56)
        ws = await ocr()
        if any(t == '取消' and y < 0.15 for t, x, y in ws):
            return await tap_word('取消', below=0.15)
        return await lan_usb.call('POST', '/gesture', {'do': 'tap', 'x': 0.06, 'y': 0.1}, timeout=60)
    if kind == 'wechat_search':  # WeChat's search: from its list, its 搜尋 bar; already there, as it is
        ws = await ocr()
        if any(t == '取消' and y < 0.15 for t, x, y in ws):
            return 200, b'{"already": true}'
        return await tap_word('搜尋', below=0.2, exact=False)
    if kind == 'tap_word':
        return await tap_word(arg['word'], arg.get('below', 1.0))
    return 0, b'{}'


async def run(only=None):
    passed = total = 0
    for name, steps, test in CHECKS:
        if only and only not in name:
            continue
        total += 1
        began = time.time()
        reply = ''
        for kind, body in steps:
            if kind != 'g':
                st, p = await special(kind, body)
                reply = p.decode('utf-8', 'replace')[:60]
                await asyncio.sleep(0.8)
                continue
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
