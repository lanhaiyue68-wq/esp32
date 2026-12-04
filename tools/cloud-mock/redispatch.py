"""Give again the queries a stopped round left (round5-left.json: instruction + reply_to), and wait for them."""
import json, sys, time
import stress
sys.stdout.reconfigure(encoding='utf-8')
left = json.load(open(sys.argv[1], encoding='utf-8'))
ids = []
for x in left:
    ids.append(stress.add(8787, 'phone_task', {'instruction': x['instruction']}, 'any', x.get('reply_to')))
    time.sleep(2)
print(time.strftime('%H:%M:%S'), 'given', len(ids), flush=True)
ts = stress.wait_all(8787, ids, int(sys.argv[2]) if len(sys.argv) > 2 else 7200)
for x, i in zip(left, ids):
    t = ts[i]
    print(t['status'], round((t.get('done_t') or 0) - (t.get('assigned_t') or 0)), 's |', x['reply_to']['chat'], '|',
          x['instruction'][:30], '→', str((t.get('result') or {}).get('answer') or '')[:70], flush=True)
