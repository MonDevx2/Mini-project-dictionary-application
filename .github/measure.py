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
sh('settings put global window_animation_scale 0; settings put global transition_animation_scale 0')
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
apks = sorted(glob.glob('bench*.apk'))
for round in range(2):
    for apk in apks:
        print(f'##### {apk} round {round}', flush=True)
        adb('uninstall', APP); print(adb('install', '-r', '-g', apk, t=240))
        seed(False)
        print('first start (total, fully drawn):', start())
        print('later starts:', [start() for _ in range(6)], flush=True)
        seed(True); sh('am force-stop ' + APP); time.sleep(3); adb('logcat', '-c')
        log = open('flutter.log', 'w+'); p = subprocess.Popen([A, 'logcat', '-v', 'epoch', '-s', 'flutter:V'], stdout=log)
        sh(f'am start -n {APP}/.MainActivity')
        for _ in range(100):
            time.sleep(5); text = open('flutter.log', errors='replace').read()
            if 'BENCH DONE' in text: break
        p.kill()
        for l in text.splitlines():
            if 'BENCH' in l or 'rror' in l: print(l.split('flutter :')[-1].strip().replace('BENCH ', ''))
        sys.stdout.flush()
