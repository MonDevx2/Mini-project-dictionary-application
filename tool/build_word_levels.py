#!/usr/bin/env python3
"""Builds the word lists the games use, from LEXiTRON and wordfreq.

LEXiTRON has no frequency data, so picking game words straight from it brings
up words hardly anyone meets (felspar, hemostatic) and rare senses of common
ones (cut = จ้วงแทง). This script ranks words with wordfreq, puts them in three
levels and picks the most typical Thai meaning for each.

    pip download wordfreq==3.1.1 --no-deps && unzip wordfreq-*.whl -d wf
    pip install msgpack
    python3 tool/build_word_levels.py wf/wordfreq/data/large_en.msgpack.gz

Writes assets/words/words.tsv        word, level, part of speech, meaning
                                 (level 0: only used to rank search results)
       assets/words/constellations.tsv  word, level, meaning, synonyms, antonyms
"""
import collections
import gzip
import re
import sqlite3
import sys
from pathlib import Path

import msgpack

ROOT = Path(__file__).resolve().parent.parent
POS = {'N', 'ADJ', 'VT', 'VI', 'V', 'ADV'}
# Zipf frequency (log10 of uses per billion words) where each level starts.
LEVELS = [(1, 4.6), (2, 3.75), (3, 2.9)]
# Any sense that mentions one of these keeps the word out of the games.
SENSITIVE = ('เพศ', 'หยาบ', 'ต้องห้าม', 'ข่มขืน', 'โสเภณี', 'อนาจาร', 'ลามก',
             'ฆ่าตัวตาย', 'กะหรี่', 'อุจจาระ', 'ปัสสาวะ', 'ขี้', 'ตด', 'เหยียด',
             'กาม', 'ยาเสพ', 'โสมม', 'ก้น', 'หน้าอก', 'นม', 'ร่าน', 'ชู้')
RUDE = set('''ass bitch bastard damn nigger negro slut whore nazi porn sexy sex
nude naked rape rapist boob boobs tit tits cock dick prick penis vagina anus
hooker cum fag gay lesbian queer jew oriental cripple retard retarded'''.split())
# Grammar words, names and inflections: poor questions even when common.
SKIP = RUDE | set('''have has been not all can will just about out what when more there how
some also now only after over any then well very where even here too before off
why still never down through last while such both every another own few let each
must ever might though yet per than least within whatever either perhaps maybe
almost sometimes across self along except throughout till thus therefore sub bob
harry frank jack tony ray prime mid twitter august march fell found thought done
gone shot spoke lying feet best better lot set matter quite former rather lower
missing nobody plus awesome pop toward lay please post favorite commission vice
specific particular particularly abuse carter royal golden liberal
moron idiot mistress nerd mutt gee hap thou wont wherein ado naught beau case those missed'''.split())
# Everyday meanings of common words that LEXiTRON lacks or the scoring misses.
MEANING = dict(x.split('=') for x in '''
company=บริษัท house=บ้าน book=หนังสือ fast=เร็ว happy=มีความสุข high=สูง game=เกม
face=ใบหน้า party=งานเลี้ยง free=อิสระ play=เล่น mean=หมายความ support=สนับสนุน
stop=หยุด line=เส้น service=การบริการ open=เปิด health=สุขภาพ local=ท้องถิ่น
court=ศาล level=ระดับ control=ควบคุม guy=ผู้ชาย true=จริง close=ปิด question=คำถาม
light=แสงสว่าง low=ต่ำ police=ตำรวจ age=อายุ development=การพัฒนา form=รูปแบบ
heart=หัวใจ bring=นำมา current=ปัจจุบัน meet=พบ type=ชนิด action=การกระทำ
main=หลัก town=เมือง hold=ถือ include=รวม record=บันทึก film=ภาพยนตร์
learn=เรียนรู้ private=ส่วนตัว player=ผู้เล่น break=แตก perfect=สมบูรณ์ original=ดั้งเดิม
hot=ร้อน role=บทบาท stuff=สิ่งของ fall=ตก match=การแข่งขัน page=หน้า character=ตัวละคร
complete=สมบูรณ์ serious=จริงจัง add=เพิ่ม article=บทความ poor=ยากจน staff=พนักงาน
safe=ปลอดภัย goal=เป้าหมาย deep=ลึก table=โต๊ะ dark=มืด speak=พูด cold=หนาว
weight=น้ำหนัก text=ข้อความ content=เนื้อหา contact=ติดต่อ kid=เด็ก link=เชื่อมโยง
scene=ฉาก subject=หัวข้อ author=ผู้แต่ง fit=พอดี letter=จดหมาย sister=พี่สาวหรือน้องสาว
unit=หน่วย rule=กฎ defense=การป้องกัน address=ที่อยู่ impact=ผลกระทบ
analysis=การวิเคราะห์ direct=โดยตรง marriage=การแต่งงาน notice=สังเกตเห็น teacher=ครู
mission=ภารกิจ channel=ช่องทาง northern=ทางเหนือ screen=จอ traditional=ดั้งเดิม
engine=เครื่องยนต์ solution=วิธีแก้ปัญหา critical=วิกฤต smart=ฉลาด feature=ลักษณะเด่น
hill=เนินเขา apply=สมัคร draw=วาดรูป soul=วิญญาณ bag=กระเป๋า correct=ถูกต้อง
negative=ทางลบ proud=ภูมิใจ labor=แรงงาน labour=แรงงาน length=ความยาว tough=ยาก
alive=มีชีวิต balance=สมดุล vehicle=ยานพาหนะ farm=ฟาร์ม file=แฟ้ม excited=ตื่นเต้น
appreciate=ซาบซึ้ง injury=การบาดเจ็บ medicine=ยา port=ท่าเรือ electric=ไฟฟ้า ill=ป่วย
useful=มีประโยชน์ bear=หมี duty=หน้าที่ remove=เอาออก crowd=ฝูงชน
domestic=ภายในประเทศ planet=ดาวเคราะห์ soft=นุ่ม teach=สอน weak=อ่อนแอ task=งาน
neck=คอ champion=ผู้ชนะเลิศ combination=การรวมกัน bright=สว่าง jail=คุก drunk=เมา
issue=ประเด็น year=ปี state=รัฐ old=แก่ race=การแข่งขัน fire=ไฟ ready=พร้อม wave=คลื่น
strength=ความแข็งแรง cast=โยน central=ตรงกลาง positive=ทางบวก appear=ปรากฏ
effort=ความพยายาม quarter=หนึ่งในสี่ dead=ตาย early=ก่อนเวลา word=คำ easily=อย่างง่ายดาย
sense=ความรู้สึก view=ทิวทัศน์ release=ปล่อย offer=เสนอ mark=เครื่องหมาย loss=การสูญเสีย
history=ประวัติศาสตร์ family=ครอบครัว treatment=การรักษา distance=ระยะทาง cook=ทำอาหาร reality=ความเป็นจริง
water=น้ำ/N music=ดนตรี/N small=เล็ก/ADJ news=ข่าว/N young=อายุน้อย/ADJ hand=มือ/N wrong=ผิด/ADJ
late=สาย/ADJ four=สี่/N five=ห้า/N six=หก/N seven=เจ็ด/N eight=แปด/N ten=สิบ/N twelve=สิบสอง/N
twenty=ยี่สิบ/N thirty=สามสิบ/N zero=ศูนย์/N building=อาคาร/N political=ทางการเมือง/ADJ song=เพลง/N
process=กระบวนการ/N wife=ภรรยา/N site=สถานที่/N project=โครงการ/N couple=คู่/N movie=ภาพยนตร์/N
bank=ธนาคาร/N meeting=การประชุม/N relationship=ความสัมพันธ์/N ground=พื้นดิน/N provide=จัดหา/VT
round=กลม/ADJ evidence=หลักฐาน/N feeling=ความรู้สึก/N management=การจัดการ/N step=ขั้นตอน/N
green=สีเขียว/N blue=สีน้ำเงิน/N yellow=สีเหลือง/N purple=สีม่วง/N amount=จำนวน/N eat=กิน/VT cup=ถ้วย/N
brother=พี่ชายหรือน้องชาย/N economic=ทางเศรษฐกิจ/ADJ amazing=น่าอัศจรรย์/ADJ decision=การตัดสินใจ/N
technology=เทคโนโลยี/N increase=เพิ่มขึ้น/VI foreign=ต่างประเทศ/ADJ election=การเลือกตั้ง/N
career=อาชีพ/N bed=เตียง/N success=ความสำเร็จ/N sleep=นอนหลับ/VI professional=มืออาชีพ/N visit=เยี่ยม/VT
response=การตอบสนอง/N standard=มาตรฐาน/N potential=ศักยภาพ/N ice=น้ำแข็ง/N campaign=การรณรงค์/N
beginning=จุดเริ่มต้น/N interesting=น่าสนใจ/ADJ sale=การขาย/N additional=เพิ่มเติม/ADJ
movement=การเคลื่อนไหว/N manager=ผู้จัดการ/N clean=สะอาด/ADJ income=รายได้/N coach=ผู้ฝึกสอน/N heavy=หนัก/ADJ
opportunity=โอกาส/N successful=ประสบความสำเร็จ/ADJ weekend=วันสุดสัปดาห์/N sweet=หวาน/ADJ luck=โชค/N
skin=ผิวหนัง/N trip=การเดินทาง/N professor=ศาสตราจารย์/N effective=มีประสิทธิภาพ/ADJ explain=อธิบาย/VT
basic=พื้นฐาน/ADJ agreement=ข้อตกลง/N advice=คำแนะนำ/N responsible=รับผิดชอบ/ADJ meaning=ความหมาย/N
activity=กิจกรรม/N queen=ราชินี/N evening=ตอนเย็น/N protection=การป้องกัน/N religious=ทางศาสนา/ADJ
wedding=งานแต่งงาน/N speech=สุนทรพจน์/N bottom=ด้านล่าง/N surface=พื้นผิว/N seat=ที่นั่ง/N animal=สัตว์/N
spread=แพร่กระจาย/VI foundation=รากฐาน/N winner=ผู้ชนะ/N engineering=วิศวกรรม/N healthy=สุขภาพดี/ADJ
television=โทรทัศน์/N improve=ปรับปรุง/VT camp=ค่าย/N marketing=การตลาด/N dinner=อาหารเย็น/N
aware=ตระหนัก/ADJ function=หน้าที่/N birth=การเกิด/N lucky=โชคดี/ADJ apple=แอปเปิล/N horse=ม้า/N
beauty=ความงาม/N conversation=การสนทนา/N busy=ยุ่ง/ADJ slightly=เล็กน้อย/ADV dry=แห้ง/ADJ iron=เหล็ก/N
description=คำอธิบาย/N audience=ผู้ชม/N reaction=ปฏิกิริยา/N willing=เต็มใจ/ADJ emergency=เหตุฉุกเฉิน/N
flat=แบน/ADJ hello=สวัสดี/INT clothes=เสื้อผ้า/N capacity=ความจุ/N cheap=ราคาถูก/ADJ warm=อบอุ่น/ADJ
hundred=หนึ่งร้อย/N thousand=หนึ่งพัน/N discussion=การอภิปราย/N tired=เหนื่อย/ADJ ocean=มหาสมุทร/N
moon=ดวงจันทร์/N communication=การสื่อสาร/N surprised=ประหลาดใจ/ADJ hero=วีรบุรุษ/N sugar=น้ำตาล/N
route=เส้นทาง/N emotional=ทางอารมณ์/ADJ milk=นม/N angry=โกรธ/ADJ hole=รู/N snow=หิมะ/N
confidence=ความมั่นใจ/N equal=เท่ากัน/ADJ pure=บริสุทธิ์/ADJ friendly=เป็นมิตร/ADJ aircraft=เครื่องบิน/N
argument=การโต้เถียง/N slowly=อย่างช้าๆ/ADV chicken=ไก่/N meat=เนื้อสัตว์/N stadium=สนามกีฬา/N
crisis=วิกฤต/N opposite=ตรงข้าม/ADJ tiny=เล็กมาก/ADJ capable=มีความสามารถ/ADJ painting=ภาพวาด/N
statistics=สถิติ/N threat=ภัยคุกคาม/N goods=สินค้า/N creative=สร้างสรรค์/ADJ deserve=สมควรได้รับ/VT
delivery=การจัดส่ง/N bell=ระฆัง/N kiss=จูบ/VT recovery=การฟื้นตัว/N possibility=ความเป็นไปได้/N random=สุ่ม/ADJ
definition=คำจำกัดความ/N tight=แน่น/ADJ cheese=เนยแข็ง/N weekly=รายสัปดาห์/ADJ bottle=ขวด/N
mess=ความยุ่งเหยิง/N detail=รายละเอียด/N tool=เครื่องมือ/N frequently=บ่อยๆ/ADV shame=ความอับอาย/N
dirty=สกปรก/ADJ joy=ความสุข/N maintenance=การบำรุงรักษา/N wet=เปียก/ADJ expansion=การขยายตัว/N
baseball=เบสบอล/N bike=จักรยาน/N broad=กว้าง/ADJ raw=ดิบ/ADJ retirement=การเกษียณ/N anniversary=วันครบรอบ/N
attractive=มีเสน่ห์/ADJ introduction=การแนะนำ/N external=ภายนอก/ADJ therapy=การบำบัด/N fantasy=จินตนาการ/N
tall=สูง/ADJ campus=วิทยาเขต/N comparison=การเปรียบเทียบ/N monthly=รายเดือน/ADJ wheel=ล้อ/N
tradition=ประเพณี/N bread=ขนมปัง/N rough=ขรุขระ/ADJ soccer=ฟุตบอล/N philosophy=ปรัชญา/N universal=สากล/ADJ
inch=นิ้ว/N ignore=เพิกเฉย/VT trick=กลอุบาย/N finger=นิ้วมือ/N impressive=น่าประทับใจ/ADJ technique=เทคนิค/N
complicated=ซับซ้อน/ADJ sensitive=อ่อนไหว/ADJ founder=ผู้ก่อตั้ง/N cloud=เมฆ/N assessment=การประเมิน/N
silence=ความเงียบ/N thick=หนา/ADJ discovery=การค้นพบ/N formal=เป็นทางการ/ADJ acid=กรด/N explanation=คำอธิบาย/N
fiction=นิยาย/N arrival=การมาถึง/N confident=มั่นใจ/ADJ diamond=เพชร/N disappointed=ผิดหวัง/ADJ virus=ไวรัส/N
economics=เศรษฐศาสตร์/N remote=ห่างไกล/ADJ conclusion=ข้อสรุป/N butter=เนย/N nurse=พยาบาล/N
vacation=วันหยุดพักผ่อน/N reduction=การลดลง/N physics=ฟิสิกส์/N passenger=ผู้โดยสาร/N connect=เชื่อมต่อ/VT
resident=ผู้อยู่อาศัย/N efficiency=ประสิทธิภาพ/N introduce=แนะนำ/VT seed=เมล็ด/N hook=ตะขอ/N commerce=การค้า/N
funeral=งานศพ/N destruction=การทำลาย/N glory=ความรุ่งโรจน์/N automatic=อัตโนมัติ/ADJ fate=โชคชะตา/N
achievement=ความสำเร็จ/N wolf=หมาป่า/N chemistry=เคมี/N stretch=ยืด/VT punishment=การลงโทษ/N reader=ผู้อ่าน/N
extend=ขยาย/VT flood=น้ำท่วม/N glasses=แว่นตา/N compensation=ค่าชดเชย/N precious=มีค่า/ADJ
pregnancy=การตั้งครรภ์/N pretend=แสร้งทำ/VT infection=การติดเชื้อ/N participation=การมีส่วนร่วม/N
conservation=การอนุรักษ์/N wooden=ทำด้วยไม้/ADJ registration=การลงทะเบียน/N innovation=นวัตกรรม/N
feedback=ผลตอบรับ/N frozen=แช่แข็ง/ADJ complaint=การร้องเรียน/N documentary=สารคดี/N mouse=หนู/N mouth=ปาก/N
discrimination=การเลือกปฏิบัติ/N arduous=ยากลำบาก/ADJ cooperation=ความร่วมมือ/N fortune=โชคลาภ/N talented=มีพรสวรรค์/ADJ
'''.split())


def clean(s):
    return re.sub(r'\s+', ' ', s or '').strip().lstrip('\u0e35\u0e34\u0e31')


def plain(meaning, pos):
    """The sense without its notes: "หัวใจ (อวัยวะ)" is หัวใจ."""
    meaning = clean(re.sub(r'\(.*?\)', ' ', meaning))
    return re.sub('^(ซึ่ง|ที่)(?=.{2})', '', meaning) if pos == 'ADJ' else meaning


def main(freq_file):
    raw = msgpack.unpackb(gzip.open(freq_file).read(), raw=False)
    freq = {}
    for cb, words in enumerate(raw[1:]):
        for w in words:
            freq[w] = 9 - cb / 100

    db = sqlite3.connect(f'file:{ROOT}/assets/db/lexitron.sqlite?mode=ro', uri=True)
    senses = collections.defaultdict(list)
    for w, t, pos, syn, ant in db.execute(
            'SELECT esearch, tentry, ecat, esyn, eant FROM eng2th ORDER BY id'):
        if w and re.fullmatch('[a-z]+', w):
            senses[w].append((plain(clean(t), clean(pos)), clean(pos), syn or '', ant or '', clean(t)))
    # Thai headword -> the English words LEXiTRON gives for it.
    back = collections.defaultdict(collections.Counter)
    for t, e, more in db.execute('SELECT tsearch, eentry, tenglish FROM th2eng'):
        for x in [e, *(more or '').split(';')]:
            if clean(x):
                back[clean(t)][clean(x).lower()] += 1

    def level(w):
        f = freq.get(w, 0)
        return next((n for n, low in LEVELS if f >= low), None)

    def base_form(w):
        """The word [w] is an inflection of, if the dictionary has it."""
        for pattern, repl in [('ies$', 'y'), ('es$', ''), ('s$', ''), ('ied$', 'y'),
                              ('ed$', ''), ('ed$', 'e'), ('ing$', ''), ('ing$', 'e')]:
            b, n = re.subn(pattern, repl, w)
            if n and len(b) > 2:
                if len(b) > 3 and b[-1] == b[-2] and b[:-1] in senses:
                    b = b[:-1]
                if b in senses and freq.get(b, 0) > freq.get(w, 0) - 0.7:
                    return b

    def usable(meaning, pos):
        return (pos in POS and 2 <= len(meaning) <= 22 and
                re.fullmatch('[\u0e00-\u0e7f ]+', meaning) and
                not meaning.startswith('คำ') and 'ของ ' not in meaning and
                'พหูพจน์' not in meaning and 'กริยาช่อง' not in meaning)

    def score(w, i, sense):
        meaning, pos, syn, *_ = sense
        s = 0.0
        if w in back.get(meaning, ()):
            s += 4 if next(iter(back[meaning])) == w else 3
        if meaning in back:
            s += 1.5
        s += bool(syn) + (i == 0) - len(meaning) / 20
        s += sum(o[0] == meaning for o in senses[w]) / 4
        return s

    words, stars = [], []
    for w in sorted(senses, key=lambda w: (-freq.get(w, 0), w)):
        lv = level(w)
        if lv is None or len(w) < 3:
            continue
        sensitive = any(b in s[4] for s in senses[w] for b in SENSITIVE)
        known = w in MEANING
        if not known and (w in SKIP or base_form(w) or sensitive):
            # Level 0: never asked about, but its frequency helps the search.
            if lv < 3 and w not in RUDE:
                words.append((w, 0, '', ''))
            continue
        options = [(score(w, i, s), -i, s) for i, s in enumerate(senses[w]) if usable(s[0], s[1])]
        if known:
            meaning, _, pos = MEANING[w].partition('/')
            words.append((w, lv, pos or max(options)[2][1], meaning))
        else:
            # A Thai phrase that is no headword is a description, not a translation.
            meaning, pos = max(options)[2][:2] if options else ('', '')
            if meaning in back:
                words.append((w, lv, pos, meaning))
            elif lv < 3:
                words.append((w, 0, '', ''))
        if sensitive:
            continue

        def linked(field):
            out = []
            for x in field.split(';'):
                x = clean(x).lower()
                if (x in senses and x != w and x not in SKIP and freq.get(x, 0) >= 2.5
                        and len(x) <= 12 and x not in out):
                    out.append(x)
            return sorted(out, key=lambda x: -freq[x])

        opposite = {x for s in senses[w] for x in linked(s[3])}
        same = {x for s in senses[w] for x in linked(s[2])}
        found = []
        for i, s in enumerate(senses[w]):
            syn = [x for x in linked(s[2]) if x not in opposite]
            ant = [x for x in linked(s[3]) if x not in same]
            if usable(s[0], s[1]) and len(syn) >= 3 and len(w) <= 12:
                found.append((len(ant[:2]) * 2 + score(w, i, s), -i, s[0], syn[:5], ant[:3]))
        if found:
            _, _, meaning, syn, ant = max(found)
            stars.append((w, lv, meaning, ';'.join(syn), ';'.join(ant)))

    out = ROOT / 'assets/words'
    for name, rows in [('words.tsv', words), ('constellations.tsv', stars)]:
        (out / name).write_text(''.join('\t'.join(map(str, r)) + '\n' for r in rows), encoding='utf-8')
        per = collections.Counter(r[1] for r in rows)
        print(name, len(rows), dict(sorted(per.items())), (out / name).stat().st_size, 'bytes')


if __name__ == '__main__':
    main(sys.argv[1])
