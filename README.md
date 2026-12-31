# Mini Project Dictionary Application

แอปพจนานุกรมอังกฤษ ↔ ไทย สำหรับ Android และ iOS เขียนด้วย Flutter ใช้ฐานข้อมูล LEXiTRON แบบออฟไลน์ พร้อมเกมฝึกคำศัพท์

[![Flutter](https://img.shields.io/badge/Flutter-3.24%2B-02569B?logo=flutter&logoColor=white)](pubspec.yaml)
[![Dart](https://img.shields.io/badge/Dart-3-0175C2?logo=dart&logoColor=white)](pubspec.yaml)
[![SQLite](https://img.shields.io/badge/SQLite-LEXiTRON-003B57?logo=sqlite&logoColor=white)](assets/db)
[![Release](https://img.shields.io/badge/Release-GitHub%20Actions-2088FF?logo=githubactions&logoColor=white)](.github/workflows/release-apk.yml)
[![Version](https://img.shields.io/badge/Version-2.1.0-0f2d5c)](pubspec.yaml)
[![License](https://img.shields.io/badge/License-MIT-blue)](LICENSE)

[ภาพรวม](#ภาพรวม) · [ฟีเจอร์](#ฟีเจอร์หลัก) · [เริ่มต้นใช้งาน](#เริ่มต้นใช้งาน) · [การตั้งค่า](#การตั้งค่า) · [ทดสอบ](#การทดสอบและ-build) · [เอกสาร](#เอกสารประกอบ)

---

## ภาพรวม

แอปนี้ใช้คำศัพท์จาก LEXiTRON ซึ่งมีคำภาษาอังกฤษมากกว่า 83,000 คำ และคำภาษาไทยมากกว่า 40,000 คำ ข้อมูลทั้งหมดอยู่ในไฟล์ SQLite ที่มากับแอป จึงใช้งานได้โดยไม่ต้องต่ออินเทอร์เน็ต

นอกจากค้นหาคำศัพท์แล้ว ผู้ใช้ฟังเสียงอ่าน บันทึกคำที่สนใจ และทบทวนผ่านเกมได้ แอปเริ่มทำในปี 2020 และปรับใหม่ทั้งหมดในเวอร์ชัน 2

## ภาพตัวอย่าง

| หน้าแรก | ค้นหา | รายละเอียดคำ | คำที่บันทึก (Dark) |
| :---: | :---: | :---: | :---: |
| ![Home](screenshot/v2/light_home.png) | ![Search](screenshot/v2/light_search.png) | ![Detail](screenshot/v2/light_detail_th.png) | ![Saved](screenshot/v2/dark_saved.png) |

| ศูนย์รวมเกม | Word Rain | Spell It | สรุปผลเกม |
| :---: | :---: | :---: | :---: |
| ![Games](screenshot/v2/games_hub.png) | ![Word Rain](screenshot/v2/game_word_rain.png) | ![Spell](screenshot/v2/game_spell.png) | ![Game over](screenshot/v2/game_over.png) |

## ฟีเจอร์หลัก

**ค้นหาและอ่านคำศัพท์**
- ผลลัพธ์ขึ้นทันทีขณะพิมพ์ แยกภาษาอังกฤษกับไทยให้อัตโนมัติ และไฮไลต์ส่วนที่ตรงกัน
- หน้ารายละเอียดแสดงทุกความหมาย จัดกลุ่มตามชนิดของคำ มีคำจำกัดความ ประโยคตัวอย่าง ลักษณนาม คำพ้องและคำตรงข้าม
- แตะคำพ้อง คำตรงข้าม หรือคำที่เกี่ยวข้องเพื่อเปิดคำนั้นต่อได้
- คำศัพท์ประจำวัน และสุ่มคำ
- อ่านออกเสียง (Text-to-Speech) ทั้งคำหลัก ความหมาย และประโยคตัวอย่าง ปรับความเร็วได้
- คัดลอกหรือแชร์คำพร้อมความหมาย

**บันทึกและทบทวน**
- คำที่บันทึกและประวัติการค้นหา กรองและเรียง A–Z ได้ ปัดเพื่อลบและกดย้อนกลับได้
- เกม Word Rain: ความหมายภาษาไทยตกลงมาเป็นฟอง ให้แตะฟองที่ตรงกับคำภาษาอังกฤษก่อนถึงพื้น มีชีวิต คอมโบ และเลเวลที่เร็วขึ้น
- เกม Spell It: เรียงตัวอักษรให้เป็นคำภาษาอังกฤษจากความหมายภาษาไทยภายใน 60 วินาที มีตัวช่วย สลับตัวอักษร และข้ามคำ
- แบบทดสอบปรนัย 10 ข้อ
- เกมจะสุ่มคำที่ผู้ใช้บันทึกไว้มาผสม และสรุปคำที่ตอบผิดตอนจบ
- ระบบ XP เลเวล และสถิติการเข้าใช้ต่อเนื่องรายวัน

**การแสดงผล**
- ธีมสว่าง มืด หรือตามระบบ, สีหลัก 6 สี และปรับขนาดตัวอักษรได้
- หน้าจอภาษาไทยและอังกฤษ
- ใช้ได้ทั้ง Android และ iOS

## เทคโนโลยีที่ใช้

| ส่วน | เทคโนโลยี |
| :--- | :--- |
| Framework | Flutter 3 (Material 3), Dart 3 แบบ null-safe |
| State | `ChangeNotifier` + `InheritedNotifier` (ไม่ใช้แพ็กเกจเสริม) |
| ฐานข้อมูล | SQLite (`sqflite`), พจนานุกรม LEXiTRON |
| เก็บค่าตั้งค่า | `shared_preferences` |
| เสียงอ่าน | `flutter_tts` |
| แชร์ | `share_plus` |
| ฟอนต์ | LINE Seed Sans TH (SIL OFL 1.1) |
| CI/CD | GitHub Actions (build APK และ IPA) |

## โครงสร้างโปรเจค

```text
Mini-project-dictionary-application/
├── lib/
│   ├── main.dart
│   ├── core/
│   │   ├── app_state.dart       # การตั้งค่า คำที่บันทึก และประวัติ
│   │   ├── strings.dart         # ข้อความหน้าจอภาษาไทยและอังกฤษ
│   │   ├── theme.dart           # ธีม Material 3
│   │   └── tts.dart             # บริการอ่านออกเสียง
│   ├── data/
│   │   ├── dictionary_db.dart   # ค้นหา เปิดคำ และสุ่มคำจาก SQLite
│   │   └── models.dart          # WordEntry, Sense, WordHit
│   ├── games/                   # ศูนย์รวมเกม, Word Rain, Spell It, เอฟเฟกต์, หน้าสรุปผล
│   ├── screens/                 # แถบนำทาง, ค้นหา, รายละเอียดคำ, รายการคำ, แบบทดสอบ, ตั้งค่า
│   └── widgets/common.dart
├── assets/
│   ├── db/lexitron.sqlite       # ฐานข้อมูลคำศัพท์
│   └── fonts/LINESeedSansTH/
├── screenshot/v2/               # ภาพหน้าจอเวอร์ชัน 2
├── docs/                        # เอกสาร PDF
├── android/ · ios/
└── pubspec.yaml
```

## เริ่มต้นใช้งาน

### สิ่งที่ต้องมี
- Flutter 3.24 ขึ้นไป (CI ใช้ 3.50.4)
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
| รีเซ็ตข้อมูล | ล้างคำที่บันทึกและประวัติ |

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

**Build และ Release อัตโนมัติ** (ดู `.github/workflows/release-apk.yml`)

- **merge หรือ push เข้า `master`**: GitHub Actions จะ build APK และ IPA แล้วอ่านเวอร์ชันจาก `version:` ใน `pubspec.yaml` ถ้ายังไม่มี tag `v<เวอร์ชัน>` จะสร้าง tag และ GitHub Release พร้อมไฟล์ให้อัตโนมัติ
- ถ้าเวอร์ชันนั้นมี Release อยู่แล้ว จะ build อย่างเดียว ไม่สร้าง Release ซ้ำ ดังนั้นก่อน merge งานที่ต้องการออกเวอร์ชันใหม่ ให้เพิ่มเลขเวอร์ชันก่อน เช่น `2.1.0+4` → `2.2.0+5`
- push tag `v*` เองก็ยังใช้ได้ ส่วน push เข้า branch `claude/**` จะ build อย่างเดียว เก็บไฟล์ไว้เป็น artifact

- Release จะเผยแพร่ทันทีที่ build Android ผ่าน ถ้า build iOS ล้มเหลว ให้กด re-run job นั้นในแท็บ Actions แล้ว IPA จะถูกเพิ่มเข้า Release เดิม
- APK เซ็นด้วย debug key ต้องเปลี่ยนเป็น keystore ของตัวเองก่อนขึ้น Google Play
- IPA ไม่ได้เซ็น ติดตั้งบน iPhone ตรง ๆ ไม่ได้ ต้องเซ็นด้วย Apple ID (เช่น Sideloadly หรือ AltStore) หรือ build จาก Xcode ด้วยบัญชี Apple Developer

## เอกสารประกอบ

| เอกสาร | Markdown | PDF |
| :--- | :--- | :--- |
| ภาพรวมโปรเจค | [README.md](README.md) | [Dictionary-App-README-TH.pdf](docs/Dictionary-App-README-TH.pdf) |

## ประวัติเวอร์ชัน

เวอร์ชันปัจจุบัน: **2.1.0+4**

| เวอร์ชัน | การเปลี่ยนแปลงหลัก |
| :--- | :--- |
| v2.1.0 | แท็บเกม (Word Rain, Spell It), XP เลเวลและสถิติรายวัน, Floating Pill Navbar, เปลี่ยนฟอนต์เป็น LINE Seed Sans TH, เพิ่มโปรเจค iOS และ build IPA ใน CI, ปรับแอนิเมชันทั้งแอป |
| v2.0.0 | ออกแบบใหม่ด้วย Material 3 และ Dark mode, ย้ายไป Flutter 3 / Dart 3, แสดงทุกความหมายของคำ, แก้การค้นหาให้ค้นจากต้นคำและแสดงได้ 30 รายการ, เพิ่ม index ฐานข้อมูล, คำศัพท์ประจำวัน, แบบทดสอบ, ตั้งค่าธีมและเสียง, ตัด GetX และแพ็กเกจที่ไม่จำเป็น, workflow build APK |
| v1.1.0 | เปลี่ยนปุ่มที่เลิกใช้แล้วเป็น `TextButton` / `ElevatedButton`, ปรับชื่อคลาส, เพิ่มปุ่มล้างช่องค้นหา, ปรับหน้าว่างและการปัดลบ |
| v1.0.0 | เวอร์ชันแรก |

## โปรเจคที่เกี่ยวข้อง

- [MonDevx](https://github.com/MonDevx2/MonDevx): หน้าโปรไฟล์และรวมผลงานของผู้พัฒนา

## สัญญาอนุญาต

โค้ดเผยแพร่ภายใต้ [MIT License](LICENSE) © 2020 peemapod neamkur ข้อมูลคำศัพท์มาจาก LEXiTRON ฟอนต์ LINE Seed Sans TH เป็นลิขสิทธิ์ของ LINE Corporation ภายใต้ SIL Open Font License 1.1
