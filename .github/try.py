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

def select():
    sh('echo "chrome --disable-fre --no-default-browser-check --no-first-run" > /data/local/tmp/chrome-command-line; chmod 644 /data/local/tmp/chrome-command-line')
    sh('am set-debug-app --persistent com.android.chrome')
    sh('am start -n com.android.chrome/com.google.android.apps.chrome.Main -a android.intent.action.VIEW -d https://example.com'); time.sleep(15)
    shot('chrome')
    for t in ('ใช้โดยไม่มีบัญชี', 'Use without an account', 'ไม่ ขอบคุณ', 'No thanks', 'รับทราบ', 'Got it'):
        if find(t): tap(t, 4)
    b = None
    for t, i, c, _ in nodes():
        if 'domain' in t.lower() and 'documentation' in t.lower() or 'illustrative' in t: b = c
    print('text', b)
    if not b: print([x[:2] for x in nodes() if x[0]][:60]); b = [60, 700, 1000, 800]
    x, y = (b[0] + b[2]) // 2, b[1] + 25
    sh(f'input swipe {x} {y} {x} {y} 900'); time.sleep(4); shot('chrome-selected')
    if not find('แปลด้วย Dictionary'):
        for more in ('ตัวเลือกเพิ่มเติม', 'More options'):
            if find(more): tap(more, 3); shot('chrome-more'); break
    if tap('แปลด้วย Dictionary', 7): shot('from-chrome')
    sh('input keyevent 4'); time.sleep(3); shot('back-in-chrome')
sh(f'monkey -p {APP} -c android.intent.category.LAUNCHER 1'); time.sleep(20)
step('select a word in Chrome', select)

def share():
    text = 'Researchers found that people who borrow words rarely hesitate. It is a generous habit, she said. เราไปเดินเล่นที่สวนกันเถอะ https://example.com/page'
    sh(f"am start -a android.intent.action.SEND -t text/plain --es android.intent.extra.TEXT '{text}' -n {APP}/.LookUpActivity"); time.sleep(6); shot('shared')
    b = find('borrow'); print('borrow at', b)
    tap('rarely', 3); shot('shared-tapped')
    sh("am start -a android.intent.action.SEND -t text/plain --es android.intent.extra.TEXT 'A second text.' -n " + APP + '/.LookUpActivity'); time.sleep(4); shot('shared-second')
    sh('input keyevent 4'); time.sleep(3); shot('back-from-shared')
    sh("am start -a android.intent.action.SEND -t text/plain --es android.intent.extra.TEXT '   ' -n " + APP + '/.LookUpActivity'); time.sleep(3); shot('shared-nothing')

def widget():
    sh(f'monkey -p {APP} -c android.intent.category.LAUNCHER 1'); time.sleep(5)
    dump(); time.sleep(1)
    tap('=ฉัน', 3); shot('me')
    for _ in range(4):
        if find('วิดเจ็ตคำวันนี้'): break
        sh('input swipe 500 1700 500 1100 300'); time.sleep(2)
    if not tap('วิดเจ็ตคำวันนี้', 4): return
    shot('pin')
    for t in ('เพิ่มโดยอัตโนมัติ', 'เพิ่มลงในหน้าจอหลัก', 'เพิ่มอัตโนมัติ', 'Add automatically', 'Add to home screen'):
        if find(t): tap(t, 4); break
    else: print([x[:2] for x in nodes()])
    sh('input keyevent 3'); time.sleep(4); shot('widget')
    print(sh('dumpsys appwidget | grep -A3 ' + APP + ' | head -40'))
step('put the widget on the home screen', widget)

def taps():
    b = find('widget_word')
    print('word', b, [t for t, i, _, c in nodes() if 'widget_' in i])
    tap('widget_word', 6); shot('widget-word-tapped')
    sh('input keyevent 4'); time.sleep(3); shot('widget-back')
    if not find('widget_due'): sh('input swipe 900 1200 100 1200 200'); time.sleep(2)
    tap('widget_due', 6); shot('widget-due-tapped')
    sh('input keyevent 4'); time.sleep(3); shot('widget-due-back')
step('tap it', taps)

def midnight():
    sh('input keyevent 3'); time.sleep(2)
    if not find('widget_word'): sh('input swipe 900 1200 100 1200 200'); time.sleep(2)
    sh(f'am kill {APP}'); time.sleep(1); print('running:', sh('pidof ' + APP))
    now = datetime.datetime.strptime(sh('date "+%F %T"'), '%Y-%m-%d %H:%M:%S')
    before = [t for t, i, _, c in nodes() if 'widget_' in i]; print(before)
    print(sh('dumpsys alarm | grep -B2 -A8 WordWidget | head -40')); print(sh('am get-standby-bucket ' + APP))
    for days in (1, 2, 3, 45):
        d = now.replace(hour=0, minute=20) + datetime.timedelta(days=days)
        sh(f'date {d:%m%d%H%M%Y}.00'); sh('am broadcast -a android.intent.action.TIME_SET'); 
        for wait in range(40):
            time.sleep(5); now_there = [t for t, i, _, c in nodes() if 'widget_' in i]
            if now_there != before: break
        before = now_there; print('after', wait * 6, 's'); shot(f'widget-day-{days}')
        print(days, sh('date'), [t for t, i, _, c in nodes() if 'widget_' in i])
step('the next days', midnight)

def game():
    sh(f'monkey -p {APP} -c android.intent.category.LAUNCHER 1'); time.sleep(6)
    tap('=เกม', 4); shot('games')
    for _ in range(5):
        if find('เติมคำในประโยค'): break
        sh('input swipe 500 1700 500 1000 300'); time.sleep(2)
    tap('เติมคำในประโยค', 6); shot('fill')

log = adb('logcat', '-d', t=120)
open('shots/logcat.txt', 'w').write(log)
bad = [l for l in log.splitlines() if re.search(r'FATAL EXCEPTION|E/flutter| E AndroidRuntime|(Outside|Widget|Look-up|Reminders) error', l)]
print('\n'.join(bad[:80]) or 'no crash, no error')
