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

def gallery():
    """Two pictures: a portrait drawn from shapes, and a page of text."""
    from PIL import ImageDraw, ImageFont
    face = Image.new('RGB', (1200, 1600), '#7FB7E6'); d = ImageDraw.Draw(face)
    d.rectangle((0, 1100, 1200, 1600), fill='#5E8C4A')
    d.ellipse((350, 400, 850, 1000), fill='#F2C9A0'); d.ellipse((470, 620, 540, 700), fill='#222'); d.ellipse((660, 620, 730, 700), fill='#222')
    d.arc((480, 700, 720, 880), 20, 160, fill='#A33', width=18); d.pieslice((330, 330, 870, 830), 180, 360, fill='#4A2F1B')
    face.save('face.jpg', quality=90)
    page = Image.new('RGB', (1600, 1200), 'white'); d = ImageDraw.Draw(page)
    f = [x for x in subprocess.run(['fc-list', ':', 'file'], capture_output=True, text=True).stdout.split('\n') if 'DejaVuSans.ttf' in x or 'LiberationSans-Regular' in x]
    font = ImageFont.truetype(f[0].split(':')[0], 84) if f else ImageFont.load_default(84)
    d.text((120, 200), 'Travellers who borrow\nwords rarely hesitate.\nIt is a generous habit.', fill='black', font=font, spacing=50)
    page.save('page.jpg', quality=90)
    for n in ('face', 'page'):
        adb('push', n + '.jpg', '/sdcard/Pictures/' + n + '.jpg')
        print(sh(f'content call --uri content://media --method scan_file --arg /sdcard/Pictures/{n}.jpg')); time.sleep(3)
def choose(index):
    """The system's own page of pictures, newest first."""
    tap('เลือกจากคลังรูป', 6); shot('picker')
    items = [(b, t) for t, i, b, c in nodes() if 'icon_thumbnail' in i]
    print('pictures', items[:6])
    if not items: print([x[:3] for x in nodes() if x[0] or x[1]][:60]); return False
    b = items[index][0]
    sh(f'input tap {(b[0]+b[2])//2} {(b[1]+b[3])//2}'); time.sleep(5)
    for t in ('เพิ่ม', 'เสร็จ', 'Done', 'Add'):
        if find('=' + t): tap('=' + t, 5)
    return True
def launch():
    sh(f'monkey -p {APP} -c android.intent.category.LAUNCHER 1'); time.sleep(6); dump(); time.sleep(1)
def profile():
    launch(); time.sleep(12)
    tap('=ฉัน', 3); shot('me')
    sh('input tap 193 472'); time.sleep(3); shot('sheet')
    if not choose(-1): return
    shot('crop')
    sh('input swipe 540 1000 540 1200 400'); time.sleep(2); shot('crop-moved')
    tap('ใช้รูปนี้', 4); shot('me-with-picture')
    sh('am force-stop ' + APP); launch(); tap('=ฉัน', 3); shot('me-after-restart')
def camera():
    sh('input tap 193 472'); time.sleep(3); shot('sheet-with-remove'); tap('ถ่ายรูป', 10); shot('camera')
    print([x[:3] for x in nodes() if x[1]][:40])
    for t in ('ถัดไป', 'NEXT', 'Next', 'ขณะใช้แอป', 'While using'):
        if find(t): tap(t, 4)
    if not tap('shutter_button', 6): return
    shot('camera-taken'); print([x[:3] for x in nodes() if x[1]][:40])
    if not tap('done_button', 6): return
    shot('camera-crop'); tap('ใช้รูปนี้', 4); shot('me-with-photo')
def scan():
    tap('=ค้นหา', 3); tap('สแกนคำ', 3)
    if not choose(0): return
    time.sleep(6); shot('scan'); print(''.join(l + '\n' for l in adb('logcat', '-d', t=60).splitlines() if re.search(r'Scan error|I flutter|mlkit|MLKit|TextRecog|DynamiteModule|ocr', l))[-6000:]); print([x[0] for x in nodes() if x[0]][:40])
def remind():
    launch(); tap('=ฉัน', 3)
    b = find('เตือนให้ทบทวน'); sh(f'input tap 927 {(b[1]+b[3])//2}'); time.sleep(4); shot('remind-on')
    print(sh(f'dumpsys alarm | grep -B1 -A3 {APP} | grep -iE "RTC|when" | head -20'))
    sh('input keyevent 3'); tomorrow = datetime.date.fromisoformat(sh('date +%F')) + datetime.timedelta(1)
    sh(f'date {tomorrow:%m%d}2030{tomorrow:%Y}.00'); time.sleep(40)
    print(sh(f'dumpsys notification --noredact | grep -E "NotificationRecord|android.title|android.text=" | grep -A2 {APP} | head'))
    sh('cmd statusbar expand-notifications'); time.sleep(3); shot('reminder'); sh('cmd statusbar collapse')
def info():
    print(sh(f'dumpsys package {APP} | grep -E "versionName|versionCode|installerPackageName|initiatingPackage|lastUpdateTime|primaryCpuAbi"'), flush=True)
def texts():
    print([x[0] for x in nodes() if x[0]][8:60], flush=True)
def watch(rounds, every=8):
    """Presses what Android asks, and tells what is on the screen."""
    seen = None
    for i in range(rounds):
        x = nodes(); t = [y[0] for y in x if y[0]][5:]
        if t != seen:
            seen = t; shot(f'watch-{i}'); print(i, t[:30], flush=True)
        for w in ('=อัปเดต', '=ติดตั้ง', '=Update', '=Install'):
            if 'dictionary' not in (top() or '') and find(w):
                print('press', w); tap(w, 3); break
        time.sleep(every)
def update():
    info(); launch(); time.sleep(20); shot('first'); texts()
    tap('=ฉัน', 4); shot('me'); texts()
    for _ in range(4): sh('input swipe 540 1900 540 600 300'); time.sleep(2)
    shot('me-end'); texts()
    tap('=อัปเดต', 5); shot('pressed'); texts()
    if find('=ตั้งค่า'):
        tap('=ตั้งค่า', 5); shot('settings'); texts()
        s = [y for y in nodes() if 'Switch' in y[3] or 'switch' in y[1]]
        print(s)
        print('running', sh('pidof ' + APP))
        sh('input tap 970 1043'); time.sleep(4); shot('allowed')
        sh('input keyevent 4'); time.sleep(3); shot('back')
    print('running', sh('pidof ' + APP)); texts()
    if 'dictionary' not in (top() or ''): launch(); shot('opened-again'); texts()
    if not find('=หยุด'):
        for _ in range(5): sh('input swipe 540 1900 540 600 300'); time.sleep(1)
        shot('after-settings'); texts()
        if find('=อัปเดต'): print('PRESS AGAIN'); tap('=อัปเดต', 5); shot('pressed-again'); texts()
    watch(14); info()
    launch(); time.sleep(12); shot('after'); texts(); tap('=ฉัน', 4)
    for _ in range(5): sh('input swipe 540 1900 540 600 300'); time.sleep(1)
    time.sleep(2); shot('me-after'); texts(); info()
    print(sh('logcat -d | grep -iE "PackageInstaller|installd|INSTALL_|flutter " | tail -60'))
def swipe_up(n=1):
    for _ in range(n): sh('input swipe 540 1900 540 600 300'); time.sleep(1)
def smoke():
    info(); print('installed', sh('du -sk /data/app/*/' + APP + '*'), sh(f'ls -la /data/data/{APP}/databases'))
    launch(); time.sleep(5); shot('first')
    sh('input tap 420 400'); time.sleep(2)
    for w in ('beautifull', 'sma'):
        sh('input text ' + w); time.sleep(1.5); shot('search-' + w); texts()
        sh('input keyevent KEYCODE_MOVE_END'); sh('input keyevent ' + ' '.join(['67'] * 12)); time.sleep(1)
    sh('input keyevent 4'); time.sleep(1); sh('input keyevent 4'); launch()
    for t in ('คำของฉัน', 'เกม', 'ฉัน'): tap('=' + t, 3); shot('tab-' + {'คำของฉัน': 'words', 'เกม': 'games', 'ฉัน': 'me'}[t])
    tap('=เกม', 3); tap('ฝนคำศัพท์', 7); shot('rain-1'); time.sleep(2); shot('rain-2')
    sh('input keyevent 3'); time.sleep(4); launch(); shot('rain-back'); time.sleep(6); shot('rain-3'); texts()
    sh('input keyevent 4'); time.sleep(2); shot('after-rain')
def over():
    """3.6.0 with kept words, then 3.7.0 on top of it, as on a phone."""
    db = f'ls -la /data/data/{APP}/databases'
    def look(name):
        info(); launch(); time.sleep(12); shot(name + '-first'); texts()
        sh('input tap 420 400'); time.sleep(2); sh('input text beautifull'); time.sleep(3); shot(name + '-search'); texts()
        sh('input keyevent 4'); time.sleep(1); sh('input keyevent 4'); launch()
        tap('=คำของฉัน', 3); shot(name + '-words'); texts(); tap('=ฉัน', 3); shot(name + '-me'); texts()
        print(name, sh(db), sh('du -sk /data/app/*/' + APP + '*'), sh(f'du -sk /data/data/{APP}'))
    look('old')
    print('over it:', adb('install', '-r', 'new.apk', t=240), flush=True)
    look('new')
    sh('am force-stop ' + APP); launch(); time.sleep(4); shot('new-again'); texts(); print(sh(db))
def widget():
    launch(); tap('=ฉัน', 3)
    if tap('วิดเจ็ตคำวันนี้', 5):
        shot('pin'); print([x[0] for x in nodes() if x[0]][:30])
        for t in ('เพิ่มไปยังหน้าจอหลัก', 'เพิ่ม', 'Add'):
            if find(t): tap(t, 4); break
    sh('input keyevent 3'); time.sleep(4); shot('home-screen')
    print(sh('dumpsys appwidget | grep -iE "dictionary|views=" | head -20'))
    sh(f'cat /data/data/{APP}/shared_prefs/word_widget.xml | cut -c1-300')
part = os.environ['PART']
if part == 'smoke': step('the parts that changed', smoke)
if part.startswith('over'): step('3.7.0 over 3.6.0', over)
if part == 'widget': step('the widget', widget)
if part.startswith('scan'):
    step('pictures', gallery)
    launch(); step('scanning', scan)
print(sh(f'ls -la /data/data/{APP}/databases'))
log = adb('logcat', '-d', t=120)
bad = [l for l in log.splitlines() if re.search(r'FATAL EXCEPTION|E/flutter| E AndroidRuntime|(Outside|Scan|Profile picture|Widget|Look-up|Reminders) error', l)]
print('\n'.join(bad[:80]) or 'no crash, no error')
