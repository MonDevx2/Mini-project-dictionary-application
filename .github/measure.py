import base64, io, json, os, re, subprocess, time, datetime, sys
A = os.environ['ANDROID_HOME'] + '/platform-tools/adb'
APP = 'com.mondevx2.dictionary'
def adb(*a, t=60, ok=True):
    r = subprocess.run([A, *a], capture_output=True, text=True, timeout=t)
    if r.returncode and not ok: raise SystemExit(f'{a}: {r.stdout} {r.stderr}')
    return (r.stdout + r.stderr).strip()
def sh(c, **k): return adb('shell', c, **k)
n = 0
def shot(name):
    global n; n += 1
    with open(f'shots/{n:02}-{name}.png', 'wb') as f:
        subprocess.run([A, 'exec-out', 'screencap', '-p'], stdout=f, timeout=60)
    im = Image.open(f.name).convert('RGB'); im = im.resize((432, im.height * 432 // im.width), Image.LANCZOS)
    b = io.BytesIO(); im.save(b, 'JPEG', quality=72)
    print('PICTURE', os.path.basename(f.name), base64.b64encode(b.getvalue()).decode())
    print('shot', name, '| top:', top(), flush=True)
def top():
    m = re.search(r'topResumedActivity=\S+ \S+ (\S+)', sh('dumpsys activity activities'))
    return m and m[1]
def dump():
    for _ in range(3):
        sh('uiautomator dump --windows /sdcard/u.xml')
        x = sh('cat /sdcard/u.xml')
        if '<node' in x: return x
        time.sleep(2)
    return ''
def nodes(x=None):
    out = []
    for m in re.finditer(r'<node [^>]*>', x or dump()):
        g = dict(re.findall(r'([\w-]+)="([^"]*)"', m[0]))
        b = list(map(int, re.findall(r'\d+', g.get('bounds', '0 0 0 0'))))[:4]
        out.append((g.get('text', '') or g.get('content-desc', ''), g.get('resource-id', ''), b, g.get('class', '')))
    return out
def find(text, x=None):
    for t, i, b, c in nodes(x):
        if (t == text[1:] if text[0] == '=' else text in t) or (i and i.endswith(text)): return b
def tap(text, wait=3, must=True):
    b = find(text)
    if not b:
        print('NOT FOUND', text, [t for t, i, _, c in nodes() if t or i][:60], flush=True)
        shot('missing')
        return False
    sh(f'input tap {(b[0]+b[2])//2} {(b[1]+b[3])//2}'); time.sleep(wait); return True
def step(name, f):
    print('==', name, flush=True)
    try: f()
    except Exception as e: print('FAILED', name, repr(e), flush=True)

adb('wait-for-device', t=300)
for _ in range(120):
    if sh('getprop sys.boot_completed') == '1': break
    time.sleep(3)
time.sleep(15)
adb('root'); time.sleep(5); adb('wait-for-device', t=60)
sh('wm size 540x1200; wm density 210')
sh('settings put global auto_time 0')
sh('settings put system screen_off_timeout 1800000'); sh('svc power stayon true'); sh('input keyevent 82')
print(sh('getprop persist.sys.locale'), sh('date'))

import glob
print(sh('cat /proc/cpuinfo | grep -E "model name" | sort | uniq -c'), sh('free -m | head -2'))
def seed(bench):
    xml = '<?xml version="1.0" encoding="utf-8" standalone="yes" ?><map><string name="flutter.ui_language">th</string>' + ('<long name="flutter.bench" value="1" />' if bench else '') + '</map>'
    open('p.xml', 'w').write(xml); adb('push', 'p.xml', '/data/local/tmp/p.xml'); sh('chmod 644 /data/local/tmp/p.xml')
    home = f'/data/data/{APP}'
    sh(f'mkdir -p {home}/shared_prefs && cp /data/local/tmp/p.xml {home}/shared_prefs/FlutterSharedPreferences.xml && chown -R $(stat -c %u:%g {home}) {home}/shared_prefs && restorecon -R {home}/shared_prefs')
def start():
    sh('am force-stop ' + APP); time.sleep(3); adb('logcat', '-c')
    r = sh(f'am start -W -n {APP}/.MainActivity'); time.sleep(7)
    total = re.search(r'TotalTime: (\d+)', r); drawn = re.search(r'Fully drawn ' + APP + r'\S*: \+(\S+)', adb('logcat', '-d', '-s', 'ActivityTaskManager:I', t=60))
    return int(total[1]) if total else None, drawn and drawn[1]
def trace(app):
    sh('am force-stop ' + app); time.sleep(3)
    sh(f'atrace --async_start -c -b 32768 -a {app} am wm view dalvik res')
    t0 = float(sh('cat /proc/uptime').split()[0])
    print(sh(f'am start -W -n {app}/.MainActivity --ez trace-systrace true').replace('\n', ' ')[-160:]); time.sleep(3)
    sh('atrace --async_stop > /data/local/tmp/t.txt', t=120); adb('pull', '/data/local/tmp/t.txt', 't.txt', t=120)
    stacks = {}; out = []; pid = None; names = {}
    lines = open('t.txt', errors='replace').read().splitlines()
    procs = {}
    for l in lines:
        m = re.match(r'\s*(.+?)-(\d+)\s+\(\s*([\d-]+)\).*?\s([\d.]+): tracing_mark_write: (\w)(?:\|(\d+)(?:\|(.*))?)?', l)
        if not m: continue
        name, tid, tg, at, kind, p, what = m.groups(); at = float(at)
        if kind == 'B':
            stacks.setdefault(tid, []).append((at, what or '', name, p))
        elif kind == 'E' and stacks.get(tid):
            s = stacks[tid].pop()
            out.append((s[0], at, len(stacks[tid]), tid, s[2], s[3], s[1]))
    apps = [p for *_, p, w in out if 'handleBindApplication' in w or 'bindApplication' in w]
    pid = apps[-1] if apps else None
    first = min((o[0] for o in out if o[5] == pid), default=0)
    print('process', pid, 'first mark', round(first, 3), 'asked at', t0, 'marks', len(out))
    for o in sorted(o for o in out if o[5] == pid and o[1] - o[0] > 0.02 and o[2] < 7)[:140]:
        print(f'{(o[0]-first)*1000:7.0f} {(o[1]-o[0])*1000:6.0f} ms {o[4][:14]:14} ' + '  ' * o[2] + o[6][:90])
apks = sorted(glob.glob('bench*.apk'))
if os.environ['ROUND'] == '2': apks.reverse()
if os.path.exists('hello.apk'):
    print('##### hello'); print(adb('install', '-r', 'hello.apk', t=240))
    for _ in range(4):
        sh('am force-stop com.example.hello'); time.sleep(3); print(re.findall(r'TotalTime: \d+', sh('am start -W -n com.example.hello/.MainActivity'))); time.sleep(4)
    step('trace', lambda: trace('com.example.hello'))
for apk in apks:
    print(f'##### {apk}', flush=True)
    adb('uninstall', APP); print(adb('install', '-r', '-g', apk, t=240))
    seed(False)
    print('first start (total, fully drawn):', start(), flush=True)
starts = {a: [] for a in apks}
for _ in range(3):
    for apk in apks:
        adb('install', '-r', '-g', apk, t=240)
        for _ in range(2): starts[apk].append(start()[0])
print('later starts', starts, flush=True)
print('installed', sh('du -sk /data/app/*/' + APP + '*'), {a: os.path.getsize(a) for a in apks})
for apk in apks:
    print(f'##### bench {apk}', flush=True)
    adb('uninstall', APP); adb('install', '-r', '-g', apk, t=240)
    seed(False); start(); step('trace', lambda: trace(APP))
    seed(True); sh('am force-stop ' + APP); time.sleep(3); adb('logcat', '-c')
    log = open('flutter.log', 'w+'); p = subprocess.Popen([A, 'logcat', '-v', 'epoch', '-s', 'flutter:V'], stdout=log)
    sh(f'am start -n {APP}/.MainActivity')
    for _ in range(80):
        time.sleep(5); text = open('flutter.log', errors='replace').read()
        if 'BENCH DONE' in text: break
    p.kill()
    for l in text.splitlines():
        if 'BENCH' in l or 'rror' in l: print(l.split('flutter :')[-1].strip().replace('BENCH ', ''))
    sys.stdout.flush()
