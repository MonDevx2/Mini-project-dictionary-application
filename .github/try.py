import base64, io, json, os, re, subprocess, time, datetime, sys
from PIL import Image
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
print(adb('install', '-r', 'build/app/outputs/flutter-apk/app-release.apk', t=240))
sh('pm grant ' + APP + ' android.permission.POST_NOTIFICATIONS')
# Two kept words that are due, in the form the shared_preferences plugin uses.
day = (datetime.date.fromisoformat(sh('date +%F')) - datetime.date(1970, 1, 1)).days
esc = lambda s: s.replace('&', '&amp;').replace('"', '&quot;')
words = ['borrow', 'journey', 'generous']
xml = ('<?xml version="1.0" encoding="utf-8" standalone="yes" ?><map>'
  f'<string name="flutter.favorite_list">{esc("VGhpcyBpcyB0aGUgcHJlZml4IGZvciBhIGxpc3Qu!" + json.dumps(words))}</string>'
  f'<string name="flutter.review_cards">{esc(json.dumps({"borrow": [day-1, day-4, 3, 5, 2, 0], "journey": [day, day-3, 3, 5, 2, 0], "generous": [day+1, day-2, 3, 5, 2, 0]}))}</string>'
  '</map>')
open('p.xml', 'w').write(xml)
adb('push', 'p.xml', '/data/local/tmp/p.xml'); sh('chmod 644 /data/local/tmp/p.xml')
home = f'/data/data/{APP}'
print(sh(f'mkdir -p {home}/shared_prefs && cp /data/local/tmp/p.xml {home}/shared_prefs/FlutterSharedPreferences.xml && chown -R $(stat -c %u:%g {home}) {home}/shared_prefs && restorecon -R {home}/shared_prefs; ls -lZ {home}/shared_prefs'))
adb('logcat', '-c')

def cold():
    sh(f'am start -a android.intent.action.PROCESS_TEXT -t text/plain --es android.intent.extra.PROCESS_TEXT hesitated -n {APP}/.LookUpActivity')
    time.sleep(25); shot('cold-word')
    sh('input keyevent 4'); time.sleep(3); shot('back-from-cold-word')

def home():
    sh(f'monkey -p {APP} -c android.intent.category.LAUNCHER 1'); time.sleep(6); shot('app-home')

def hold(x, y, s=1.3):
    sh(f'input motionevent DOWN {x} {y}; sleep {s}; input motionevent UP {x} {y}'); time.sleep(3)
def menu(name):
    """Looks for our entry in the menu over the selected text."""
    shot(name + '-selected')
    if not find('แปลด้วย Dictionary'):
        for t, i, b, c in nodes():
            if t in ('ตัวเลือกเพิ่มเติม', 'More options') and b[1] > 300:
                sh(f'input tap {(b[0]+b[2])//2} {(b[1]+b[3])//2}'); time.sleep(3); shot(name + '-more'); break
        else: print([x[:3] for x in nodes() if x[0]][-40:])
    if tap('แปลด้วย Dictionary', 7):
        shot('from-' + name)
        sh('input keyevent 4'); time.sleep(3); shot('back-in-' + name)
def chrome():
    sh('echo "chrome --disable-fre --no-default-browser-check --no-first-run" > /data/local/tmp/chrome-command-line; chmod 644 /data/local/tmp/chrome-command-line')
    sh('am set-debug-app --persistent com.android.chrome')
    sh('am start -n com.android.chrome/com.google.android.apps.chrome.Main -a android.intent.action.VIEW -d https://example.com'); time.sleep(15)
    if find('ไม่ ขอบคุณ'): tap('ไม่ ขอบคุณ', 4)
    for x, y in ((540, 905), (400, 970), (540, 1400)):
        hold(x, y)
        if find('คัดลอก') or find('แปลด้วย Dictionary'): break
        shot('chrome-nothing')
    menu('chrome')
def settings():
    sh('am start -a android.settings.SETTINGS'); time.sleep(5)
    tap('ค้นหา', 5)
    sh('input text hesitated'); time.sleep(4); shot('settings')
    b = None
    for t, i, c, k in nodes():
        if 'EditText' in k and t: b = c
    print('field', b)
    if b: hold(b[0] + 90, (b[1] + b[3]) // 2); menu('settings')
print(sh('cmd package query-activities --brief -a android.intent.action.PROCESS_TEXT -t text/plain'))
step('select a word in Chrome', chrome)
step('select a word in Settings', settings)

log = adb('logcat', '-d', t=120)
bad = [l for l in log.splitlines() if re.search(r'FATAL EXCEPTION|E/flutter| E AndroidRuntime|(Outside|Widget|Look-up|Reminders) error', l)]
print('\n'.join(bad[:80]) or 'no crash, no error')
