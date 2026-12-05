"""learnpack.py: keep and carry what 大藍 (Pilot, iPhone) or 小藍 (Echo, iPad) learned, over USB. Nothing is kept on the
computer (user 12-04: "不要放在電腦裡面，要備份到 APP 裡"): backups go into the app's own Documents/學習備份/<time>/
(seen in Files › On My iPhone/iPad › the app), and a move goes straight from one device to the other in memory.

User 12-04: the customer may move to other phones / iPads; what was learned goes along, and a new device at most learns
its own screen. What moves and what does not:

  moves (merged, newest wins)     lessons-v1.json  recipes-v2.json  routes-v1.json  fixed-routes-v1.json  controls-v1.json  experience-v1.json
                                  (routes, controls and experience carry the screen aspect they were learned on and
                                  are used only on a screen within 0.03 of it: on another shape they wait unused)
  stays (the new device learns)   calibration.json (pointer), the Home Screen app places, the paired board, accounts,
                                  keys, 小藍's spots and pointer gain (Preferences/Keychain): backed up, never moved

Usage (pymobiledevice3's python; the app installed and opened once on each device):
  learnpack.py devices
  learnpack.py backup <udid>                        into that app's Documents/學習備份/<time>/ (stores + Preferences)
  learnpack.py backups <udid>                       list them
  learnpack.py move <from_udid> <to_udid>           dry run: what the new device would get
  learnpack.py move <from_udid> <to_udid> --write   swipe the app away on the new device first, reopen it after;
                                                    the new device's own files are backed up in its app first
"""
import asyncio
import json
import sys
import time

STORES = {  # file -> the key one item is known by
    'lessons-v1.json': 'id',
    'recipes-v2.json': 'task',
    'routes-v1.json': 'id',
    'fixed-routes-v1.json': 'id',  # 231: fixed routes (whole ways, followed without the model)
    'controls-v1.json': 'id',
    'experience-v1.json': 'id',
}
BUNDLES = ('com.example.esp32agent', 'com.example.esp32agent.xiaolan.67AUY82AXY')
SUPPORT = '/Library/Application Support/'
PREFS = '/Library/Preferences/'
SHELF = '/Documents/學習備份/'


def merge(mine, theirs, key):
    """Items of both lists by `key`; the one updated last wins. Returns (merged, added, replaced)."""
    out = {str(x.get(key)): x for x in mine if isinstance(x, dict)}
    added = replaced = 0
    for x in theirs:
        if not isinstance(x, dict) or x.get(key) is None:
            continue
        k = str(x[key])
        if k not in out:
            out[k] = x
            added += 1
        elif x.get('updated', 0) > out[k].get('updated', 0):
            out[k] = x
            replaced += 1
    merged = sorted(out.values(), key=lambda x: x.get('updated', 0), reverse=True)
    return merged, added, replaced


async def connect(udid):
    from pymobiledevice3.lockdown import create_using_usbmux
    from pymobiledevice3.services.house_arrest import HouseArrestService
    lockdown = await create_using_usbmux(serial=udid)
    for bundle in BUNDLES:
        try:
            return lockdown, bundle, await HouseArrestService.create(lockdown, bundle, documents_only=False)
        except Exception:
            continue
    raise SystemExit(f'{udid}: neither Pilot nor 小藍 is installed (or it was never opened)')


async def names(afc, folder):
    try:
        return [n for n in await afc.listdir(folder.rstrip('/')) if n not in ('.', '..')]
    except Exception:
        return []


async def read_stores(afc):
    have = set(await names(afc, SUPPORT))
    return {n: json.loads(await afc.get_file_contents(SUPPORT + n) or b'[]') for n in STORES if n in have}


async def shelve(afc, label=''):
    """Every file of Application Support and Preferences into Documents/學習備份/<time><label>/, each read back."""
    folder = SHELF + time.strftime('%Y-%m-%d_%H%M%S') + label + '/'
    await afc.makedirs(folder)
    count = size = 0
    for src in (SUPPORT, PREFS):
        for n in await names(afc, src):
            data = await afc.get_file_contents(src + n)
            await afc.set_file_contents(folder + n, data)
            assert await afc.get_file_contents(folder + n) == data, n
            count += 1
            size += len(data)
    return folder, count, size


async def devices():
    from pymobiledevice3.usbmux import list_devices
    from pymobiledevice3.lockdown import create_using_usbmux
    for d in await list_devices():
        v = (await create_using_usbmux(serial=d.serial)).all_values
        print(d.serial, v.get('DeviceClass'), v.get('ProductType'), v.get('ProductVersion'))


async def backup(udid):
    _, bundle, afc = await connect(udid)
    folder, count, size = await shelve(afc)
    print(f'{bundle}: {count} files, {size // 1024} KB -> {folder} (checked)')


async def backups(udid):
    _, bundle, afc = await connect(udid)
    for b in sorted(await names(afc, SHELF)):
        print(b, len(await names(afc, SHELF + b)), 'files')


async def move(src, dst, write):
    _, b1, a1 = await connect(src)
    _, b2, a2 = await connect(dst)
    if b1 != b2:
        print(f'note: from {b1} to {b2}')
    theirs, mine = await read_stores(a1), await read_stores(a2)
    asp = []
    for afc in (a1, a2):
        try:
            asp.append(json.loads(await afc.get_file_contents(SUPPORT + 'calibration.json')).get('aspect'))
        except Exception:
            asp.append(None)
    if all(asp):
        same = abs(asp[0] - asp[1]) <= 0.03
        print(f'screen aspect {asp[0]:.4f} -> {asp[1]:.4f}: ' + ('same shape, everything applies' if same else
              'another shape: lessons and recipes apply; routes, buttons and feedback wait for a device of the old shape'))
    else:
        print('screen aspect unknown on one side (calibrate the new device once; nothing is lost either way)')
    plan = {}
    for name, key in STORES.items():
        if name in theirs:
            plan[name], added, replaced = merge(mine.get(name, []), theirs[name], key)
            print(f'{name}: new device {len(mine.get(name, []))}, old {len(theirs[name])} -> {len(plan[name])} '
                  f'(+{added} new, {replaced} newer)')
    if not write:
        print('dry run: nothing written (add --write with the app closed on the new device)')
        return
    folder, count, _ = await shelve(a2, '_搬家前')
    print(f'the new device\'s own files: {count} kept in {folder}')
    for name, items in plan.items():
        await a2.set_file_contents(SUPPORT + name, json.dumps(items, ensure_ascii=False).encode('utf-8'))
        assert len(json.loads(await a2.get_file_contents(SUPPORT + name))) == len(items), name
    print('written and read back. Reopen the app on the new device so it reads them.')


def main():
    sys.stdout.reconfigure(encoding='utf-8')
    a = sys.argv[1:]
    if a[:1] == ['devices']:
        asyncio.run(devices())
    elif a[:1] == ['backup'] and len(a) == 2:
        asyncio.run(backup(a[1]))
    elif a[:1] == ['backups'] and len(a) == 2:
        asyncio.run(backups(a[1]))
    elif a[:1] == ['move'] and len(a) in (3, 4):
        asyncio.run(move(a[1], a[2], a[3:] == ['--write']))
    else:
        print(__doc__)


if __name__ == '__main__':
    main()
