# Mini Project Dictionary Application

แอปพจนานุกรมอังกฤษ ↔ ไทย สำหรับ Android และ iOS เขียนด้วย Flutter ใช้ฐานข้อมูล LEXiTRON แบบออฟไลน์ พร้อมระบบทบทวนคำและเกมฝึกคำศัพท์ 5 เกม

[![Flutter](https://img.shields.io/badge/Flutter-3.47%2B-02569B?logo=flutter&logoColor=white)](pubspec.yaml)
[![Dart](https://img.shields.io/badge/Dart-3-0175C2?logo=dart&logoColor=white)](pubspec.yaml)
[![SQLite](https://img.shields.io/badge/SQLite-LEXiTRON-003B57?logo=sqlite&logoColor=white)](assets/db)
[![Release](https://img.shields.io/badge/Release-GitHub%20Actions-2088FF?logo=githubactions&logoColor=white)](.github/workflows/release-apk.yml)
[![Version](https://img.shields.io/badge/Version-3.1.0-171A3D)](pubspec.yaml)
[![License](https://img.shields.io/badge/License-MIT-blue)](LICENSE)

[ภาพรวม](#ภาพรวม) · [ฟีเจอร์](#ฟีเจอร์หลัก) · [เริ่มต้นใช้งาน](#เริ่มต้นใช้งาน) · [การตั้งค่า](#การตั้งค่า) · [ทดสอบ](#การทดสอบและ-build) · [เอกสาร](#เอกสารประกอบ)

---

## ภาพรวม

แอปนี้ใช้คำศัพท์จาก LEXiTRON ซึ่งมีคำภาษาอังกฤษมากกว่า 83,000 คำ และคำภาษาไทยมากกว่า 40,000 คำ ข้อมูลทั้งหมดอยู่ในไฟล์ SQLite ที่มากับแอป จึงใช้งานได้โดยไม่ต้องต่ออินเทอร์เน็ต

คำที่เก็บไว้จะกลายเป็นดาวในหน้าคำของฉัน คำที่จำได้แม่นจะสว่าง ส่วนคำที่ใกล้ลืมจะหรี่ลง แอปจะเตือนให้ทบทวนตามรอบ และคำที่ตอบผิดในเกมจะถูกเก็บเข้ารอบทบทวนให้อัตโนมัติ แอปเริ่มทำในปี 2020 ปรับใหม่ทั้งหมดในเวอร์ชัน 2 และเพิ่มระบบทบทวนในเวอร์ชัน 3

## ภาพตัวอย่าง

| หน้าแรก | ค้นหาแม้พิมพ์ผิด | รายละเอียดคำ | คำของฉัน |
| :---: | :---: | :---: | :---: |
| ![Home](screenshot/v3/home.png) | ![Search](screenshot/v3/search.png) | ![Word](screenshot/v3/word.png) | ![My words](screenshot/v3/my_words.png) |

| ทบทวน | ศูนย์รวมเกม | กลุ่มดาวคำ | ฝนคำศัพท์ |
| :---: | :---: | :---: | :---: |
| ![Review](screenshot/v3/review.png) | ![Games](screenshot/v3/games.png) | ![Constellation](screenshot/v3/game_constellation.png) | ![Word Rain](screenshot/v3/game_word_rain.png) |

| ฟังแล้วพิมพ์ | สะกดคำ | สรุปผลเกม | หน้าแรก (Dark) |
| :---: | :---: | :---: | :---: |
| ![Listen](screenshot/v3/game_listen.png) | ![Spell](screenshot/v3/game_spell.png) | ![Game over](screenshot/v3/game_over.png) | ![Dark home](screenshot/v3/dark_home.png) |

## ฟีเจอร์หลัก

**ค้นหาและอ่านคำศัพท์**
- ผลลัพธ์ขึ้นทันทีขณะพิมพ์ แยกภาษาอังกฤษกับไทยให้อัตโนมัติ และไฮไลต์ส่วนที่ตรงกัน
- พิมพ์ผิดก็หาเจอ เช่น `recieve` เจอ receive และพิมพ์รูปผันก็เจอคำหลัก เช่น `studies` เจอ study
- หน้ารายละเอียดแสดงทุกความหมาย จัดกลุ่มตามชนิดของคำ มีคำจำกัดความ ประโยคตัวอย่าง ลักษณนาม คำพ้องและคำตรงข้าม
- แตะคำพ้อง คำตรงข้าม หรือคำที่เกี่ยวข้องเพื่อเปิดคำนั้นต่อได้
- คำศัพท์ประจำวัน และสุ่มคำ
- อ่านออกเสียง (Text-to-Speech) ทั้งคำหลัก ความหมาย และประโยคตัวอย่าง ปรับความเร็วได้
- คัดลอกหรือแชร์คำพร้อมความหมาย

**เก็บคำและทบทวน**
- คำที่เก็บไว้จะแสดงเป็นดาว ลากเส้นเชื่อมคำที่ความหมายใกล้กัน หรือสลับไปดูเป็นรายการ กรองตามสถานะ ปัดเพื่อลบและกดย้อนกลับได้
- ทบทวนตามรอบ 1, 2, 4, 8, 16, 35, 90 และ 180 วัน จำได้ก็เว้นนานขึ้น ลืมก็เริ่มใหม่พรุ่งนี้
- คำที่ตอบผิดในทุกเกมจะถูกเก็บไว้ทบทวนวันถัดไป และเกมจะหยิบคำที่ถึงรอบมาถามก่อน
- คำที่บันทึกไว้จากเวอร์ชันก่อนยังอยู่ครบ และจะทยอยเข้ารอบทบทวนวันละ 10 คำ
- สำรองคำพร้อมรอบทบทวน XP และสถิติเกมเป็นข้อความ แล้ววางกลับเข้าแอปหลังลงใหม่หรือเปลี่ยนเครื่องได้

**เกม**

| เกม | ฝึกเรื่อง | วิธีเล่น |
| :--- | :--- | :--- |
| กลุ่มดาวคำ | คำพ้อง | แตะคำที่ความหมายใกล้กับคำกลางให้ครบ 3 คำ ถ้าแตะผิดจะบอกว่าคำนั้นแปลว่าอะไร |
| ฝนคำศัพท์ | ความหมาย | แตะคำแปลก่อนตกถึงพื้น ถ้าพลาด ฝนจะหยุดและเฉลย แล้วคำนั้นจะกลับมาอีกครั้งในรอบเดียวกัน |
| ฟังแล้วพิมพ์ | การฟัง | ฟังเสียงแล้วพิมพ์คำที่ได้ยิน กดฟังช้าได้ |
| สะกดคำ | การสะกด | เรียงตัวอักษรให้เป็นคำภายใน 60 วินาที มีตัวช่วย สลับตัวอักษร ฟังเสียง และข้ามคำ |
| ควิซ | ความหมาย | เลือกคำแปลจาก 4 ตัวเลือก 10 ข้อ |

- เลือกระดับคำได้ 3 ระดับ คือ พื้นฐาน ทั่วไป และขั้นสูง รวม 6,766 คำ จัดตามความถี่ที่ใช้จริง
- เป้าหมายวันละ 10 คำ นับรวมทุกเกมและการทบทวน พร้อม XP เลเวล และจำนวนวันที่เล่นติดต่อกัน

**การแสดงผล**
- ธีมสว่าง มืด หรือตามระบบ, สีหลัก 6 สี และปรับขนาดตัวอักษรได้
- หน้าจอภาษาไทยและอังกฤษ
- แต่ละเกมมีฉากและสีของตัวเอง วาดด้วยโค้ดทั้งหมด และหยุดเคลื่อนไหวเมื่อเครื่องตั้งค่าลดการเคลื่อนไหวไว้
- ใช้ได้ทั้ง Android และ iOS

## เทคโนโลยีที่ใช้

| ส่วน | เทคโนโลยี |
| :--- | :--- |
| Framework | Flutter 3 (Material 3), Dart 3 แบบ null-safe |
| State | `ChangeNotifier` + `InheritedNotifier` (ไม่ใช้แพ็กเกจเสริม) |
| ฐานข้อมูล | SQLite (`sqflite`), พจนานุกรม LEXiTRON |
| ระดับคำ | ความถี่จาก wordfreq 3.1.1 สร้างไฟล์ไว้ล่วงหน้าด้วย Python |
| เก็บค่าตั้งค่า | `shared_preferences` |
| เสียงอ่าน | `flutter_tts` |
| แชร์ | `share_plus` |
| ฟอนต์ | LINE Seed Sans TH (SIL OFL 1.1) |
| เทสต์ | `flutter_test` และ `sqflite_common_ffi` ค้นจากฐานข้อมูลจริง |
| CI/CD | GitHub Actions (build APK และ IPA) |

## โครงสร้างโปรเจค

```text
Mini-project-dictionary-application/
├── lib/
│   ├── main.dart
│   ├── core/
│   │   ├── app_state.dart       # การตั้งค่า คำที่เก็บ รอบทบทวน และประวัติ
│   │   ├── backup.dart          # สำรองและกู้คืนคำเป็นข้อความ
│   │   ├── review.dart          # คำนวณรอบทบทวน
│   │   ├── strings.dart         # ข้อความหน้าจอภาษาไทยและอังกฤษ
│   │   ├── theme.dart           # ธีม Material 3
│   │   └── tts.dart             # บริการอ่านออกเสียง
│   ├── data/
│   │   ├── dictionary_db.dart   # ค้นหา เปิดคำ และสุ่มคำจาก SQLite
│   │   ├── spelling.dart        # แก้คำที่พิมพ์ผิดและหารูปคำหลัก
│   │   ├── word_lists.dart      # ระดับคำและกลุ่มคำพ้องสำหรับเกม
│   │   └── models.dart
│   ├── games/                   # ศูนย์รวมเกม, 4 เกม, ตัวเลือกคำ, หน้าสรุปผล
│   │   ├── game_sky.dart        # ท้องฟ้าและฉากของแต่ละเกม
│   │   ├── game_art.dart        # สีประจำเกมและภาพวาด
│   │   ├── game_ui.dart         # ปุ่ม แถบคะแนน และการ์ดเฉลย
│   │   └── game_fx.dart         # เอฟเฟกต์และแอนิเมชัน
│   ├── screens/                 # แถบนำทาง, ค้นหา, รายละเอียดคำ, คำของฉัน, ทบทวน, ควิซ, ประวัติ, ตั้งค่า
│   └── widgets/                 # ชิ้นส่วนที่ใช้ร่วมกัน และฉากกลางคืน (night.dart)
├── assets/
│   ├── db/lexitron.sqlite       # ฐานข้อมูลคำศัพท์
│   ├── words/                   # ระดับคำและกลุ่มคำพ้อง พร้อมที่มา
│   └── fonts/LINESeedSansTH/
├── test/                        # เทสต์ระบบทบทวน การค้นหา เกม หน้าจอ และข้อมูลที่เสียหาย
├── tool/build_word_levels.py    # สร้างไฟล์ใน assets/words
├── screenshot/v3/               # ภาพหน้าจอเวอร์ชัน 3
├── docs/                        # เอกสาร PDF
├── android/ · ios/
└── pubspec.yaml
```

## เริ่มต้นใช้งาน

### สิ่งที่ต้องมี
- Flutter 3.47 ขึ้นไป (CI ใช้ 3.50.4)
- Android SDK สำหรับ Android หรือ macOS กับ Xcode สำหรับ iOS

### ติดตั้งและรัน

```bash
git clone https://github.com/MonDevx2/Mini-project-dictionary-application.git
cd Mini-project-dictionary-application
flutter pub get
flutter run
```

## การตั้งค่า

แอปไม่ต้องใช้ API key หรือไฟล์ `.env` ผู้ใช้ปรับค่าต่อไปนี้ได้จากหน้าตั้งค่าในแอป และค่าจะถูกเก็บไว้ในเครื่องด้วย `shared_preferences`

| การตั้งค่า | ตัวเลือก |
| :--- | :--- |
| ภาษาหน้าจอ | ไทย, อังกฤษ |
| ธีม | สว่าง, มืด, ตามระบบ |
| สีหลัก | 6 สี |
| ขนาดตัวอักษร | ปรับได้ |
| ความเร็วเสียงอ่าน | ปรับได้ |
| บันทึกประวัติการค้นหา | เปิด / ปิด |
| สำรองคำของฉัน / กู้คืนคำ | ส่งข้อความสำรองออกไปเก็บ / วางกลับเข้าแอป โดยไม่ลบคำที่มีอยู่ |
| รีเซ็ตข้อมูล | ล้างคำที่เก็บ รอบทบทวน และประวัติ |

## การทดสอบและ Build

```bash
# ตรวจโค้ดและรันเทสต์
flutter analyze
flutter test

# Android APK → build/app/outputs/flutter-apk/app-release.apk
flutter build apk --release

# iOS (ต้องตั้ง signing team ใน Xcode)
flutter build ios --release
open ios/Runner.xcworkspace
```

เทสต์เปิดฐานข้อมูลจริงบนเครื่อง จึงต้องมี SQLite ในระบบ (macOS มีมาให้แล้ว ส่วน Ubuntu ใช้ `sudo apt install libsqlite3-dev`)

**สร้างไฟล์ระดับคำใหม่** ทำเฉพาะเมื่อต้องการเปลี่ยนระดับหรือคำแปลที่ใช้ในเกม วิธีรันอยู่ต้นไฟล์ `tool/build_word_levels.py`

**Build และ Release อัตโนมัติ** (ดู `.github/workflows/release-apk.yml`)

- **merge หรือ push เข้า `master`**: GitHub Actions จะ build APK และ IPA แล้วอ่านเวอร์ชันจาก `version:` ใน `pubspec.yaml` ถ้ายังไม่มี tag `v<เวอร์ชัน>` จะสร้าง tag และ GitHub Release พร้อมไฟล์ให้อัตโนมัติ
- ถ้าเวอร์ชันนั้นมี Release อยู่แล้ว จะ build อย่างเดียว ไม่สร้าง Release ซ้ำ ดังนั้นก่อน merge งานที่ต้องการออกเวอร์ชันใหม่ ให้เพิ่มเลขเวอร์ชันก่อน เช่น `3.1.0+6` → `3.2.0+7`
- push tag `v*` เองก็ยังใช้ได้ ส่วน push เข้า branch `claude/**` จะ build อย่างเดียว เก็บไฟล์ไว้เป็น artifact

- Release จะเผยแพร่ทันทีที่ build Android ผ่าน ถ้า build iOS ล้มเหลว ให้กด re-run job นั้นในแท็บ Actions แล้ว IPA จะถูกเพิ่มเข้า Release เดิม
- APK ของ Release เซ็นด้วยกุญแจถาวรถ้าใส่ไว้ใน GitHub Secrets ถ้ายังไม่ได้ใส่จะเซ็นด้วยกุญแจชั่วคราวที่สร้างใหม่ทุกครั้ง ติดตั้งได้ตามปกติ แต่เวอร์ชันถัดไปติดตั้งทับไม่ได้ ผู้ใช้ต้องลบแอปก่อน จึงควรสำรองคำไว้ก่อนลบ
- IPA ไม่ได้เซ็น ติดตั้งบน iPhone ตรง ๆ ไม่ได้ ต้องเซ็นด้วย Apple ID (เช่น Sideloadly หรือ AltStore) หรือ build จาก Xcode ด้วยบัญชี Apple Developer

**กุญแจเซ็น APK** (ไม่บังคับ ทำครั้งเดียว)

Android ติดตั้งเวอร์ชันใหม่ทับของเดิมได้ก็ต่อเมื่อเซ็นด้วยกุญแจดอกเดิม ถ้าไฟล์กุญแจหรือรหัสผ่านหาย ผู้ใช้จะต้องลบแอปแล้วลงใหม่ จึงควรสำรองทั้งสองอย่างไว้ และอย่า commit ขึ้น repo

1. สร้างกุญแจในโฟลเดอร์ที่อยู่นอก repo แล้วตั้งรหัสผ่านเมื่อโปรแกรมถาม

   ```bash
   keytool -genkeypair -keystore dictionary.jks -alias dictionary -keyalg RSA -keysize 4096 -validity 10000 -dname "CN=Dictionary"
   ```

   ถ้าไม่พบคำสั่ง `keytool` ให้ใช้ตัวที่อยู่ในโฟลเดอร์เดียวกับ `java` ซึ่ง `flutter doctor -v` แสดงไว้ในหัวข้อ Android toolchain

2. คัดลอกไฟล์กุญแจเป็นข้อความ

   ```bash
   # macOS
   base64 -i dictionary.jks | pbcopy
   ```

   ```powershell
   # Windows PowerShell
   [Convert]::ToBase64String([IO.File]::ReadAllBytes("$PWD\dictionary.jks")) | Set-Clipboard
   ```

3. ใน GitHub เปิด Settings → Secrets and variables → Actions → New repository secret แล้วเพิ่ม 2 ค่า
   - `ANDROID_KEYSTORE_BASE64` คือข้อความจากข้อ 2
   - `ANDROID_KEYSTORE_PASSWORD` คือรหัสผ่านจากข้อ 1

ตั้งแต่ 3.1.0 แอปใช้รหัส `com.mondevx2.dictionary` แทน `com.example.mini_project` ผู้ที่มี 3.0.0 หรือก่อนหน้านั้นจึงได้แอปใหม่แยกอีกแอป คำที่เก็บไว้ไม่ย้ายมาด้วย และลบแอปเดิมได้เอง

## เอกสารประกอบ

| เอกสาร | Markdown | PDF |
| :--- | :--- | :--- |
| ภาพรวมโปรเจค | [README.md](README.md) | [Dictionary-App-README-TH.pdf](docs/Dictionary-App-README-TH.pdf) |

## ประวัติเวอร์ชัน

เวอร์ชันปัจจุบัน: **3.1.0+6**

| เวอร์ชัน | การเปลี่ยนแปลงหลัก |
| :--- | :--- |
| v3.1.0 | ออกแบบหน้าตาเกมใหม่ทั้ง 5 เกม แต่ละเกมมีฉาก สี และแอนิเมชันของตัวเอง, หน้ารวมเกมและหน้าสรุปผลแบบใหม่, ควิซใช้หน้าตาเดียวกับเกมอื่น, หยุดเคลื่อนไหวตามการตั้งค่าของเครื่อง, รหัสแอปใหม่ `com.mondevx2.dictionary` และเซ็น APK ด้วยกุญแจถาวร, สำรองและกู้คืนคำ |
| v3.0.0 | ระบบทบทวนตามรอบ, หน้าคำของฉันแบบดาว, เกมใหม่กลุ่มดาวคำและฟังแล้วพิมพ์, ฝนคำศัพท์หยุดเฉลยเมื่อพลาด, เก็บคำที่ตอบผิดให้อัตโนมัติ, ระดับคำ 3 ระดับ, ค้นหาได้แม้พิมพ์ผิดหรือพิมพ์รูปผัน, ออกแบบหน้าจอใหม่ เมนูล่างเหลือ 4 ปุ่ม, เพิ่มเทสต์ |
| v2.1.0 | แท็บเกม (Word Rain, Spell It), XP เลเวลและสถิติรายวัน, Floating Pill Navbar, เปลี่ยนฟอนต์เป็น LINE Seed Sans TH, เพิ่มโปรเจค iOS และ build IPA ใน CI, ปรับแอนิเมชันทั้งแอป |
| v2.0.0 | ออกแบบใหม่ด้วย Material 3 และ Dark mode, ย้ายไป Flutter 3 / Dart 3, แสดงทุกความหมายของคำ, แก้การค้นหาให้ค้นจากต้นคำและแสดงได้ 30 รายการ, เพิ่ม index ฐานข้อมูล, คำศัพท์ประจำวัน, แบบทดสอบ, ตั้งค่าธีมและเสียง, ตัด GetX และแพ็กเกจที่ไม่จำเป็น, workflow build APK |
| v1.1.0 | เปลี่ยนปุ่มที่เลิกใช้แล้วเป็น `TextButton` / `ElevatedButton`, ปรับชื่อคลาส, เพิ่มปุ่มล้างช่องค้นหา, ปรับหน้าว่างและการปัดลบ |
| v1.0.0 | เวอร์ชันแรก |

## โปรเจคที่เกี่ยวข้อง

- [MonDevx](https://github.com/MonDevx2/MonDevx): หน้าโปรไฟล์และรวมผลงานของผู้พัฒนา

## สัญญาอนุญาต

โค้ดเผยแพร่ภายใต้ [MIT License](LICENSE) © 2020 peemapod neamkur ข้อมูลคำศัพท์มาจาก LEXiTRON ของ NECTEC ระดับคำใน [assets/words](assets/words/LICENSE.md) สร้างจากข้อมูล [wordfreq](https://github.com/rspeer/wordfreq) ภายใต้ CC BY-SA 4.0 ฟอนต์ LINE Seed Sans TH เป็นลิขสิทธิ์ของ LINE Corporation ภายใต้ SIL Open Font License 1.1
