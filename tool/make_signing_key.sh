#!/usr/bin/env bash
# Makes the key that signs the app and puts it in the secrets of this GitHub
# repository, so that every release installs over the one before. Meant for
# GitHub Codespaces, where a phone is enough. Run it once:
#
#     bash tool/make_signing_key.sh
#
# The key also ends up in signing-key-backup.txt, to be downloaded and kept.
# Nothing else gets to see it.
set -euo pipefail
cd "$(dirname "$0")/.."
umask 077
BACKUP=signing-key-backup.txt

if [[ -e $BACKUP ]]; then
  echo "มีไฟล์ $BACKUP อยู่แล้ว ดาวน์โหลดเก็บไว้ แล้วลบออกก่อนถ้าจะเริ่มใหม่"
  exit 1
fi

echo "ขั้นที่ 1 จาก 2: ให้ GitHub ยืนยันว่าเป็นคุณ"
# The token that comes with a codespace may not change secrets.
unset GITHUB_TOKEN GH_TOKEN
if ! gh auth status --hostname github.com >/dev/null 2>&1; then
  echo "จะมีรหัส 8 ตัวขึ้นมา คัดลอกไว้ กด Enter แล้ววางรหัสในหน้า GitHub ที่เปิดขึ้น"
  gh auth login --hostname github.com --git-protocol https --web
fi

# With another key, no phone that has the app could update it any more.
SECRETS=$(gh secret list --app actions)
if grep -q '^ANDROID_KEYSTORE' <<< "$SECRETS"; then
  echo "repo นี้มีกุญแจอยู่แล้ว ไม่ต้องทำอะไรเพิ่ม"
  exit 1
fi

echo "ขั้นที่ 2 จาก 2: สร้างกุญแจและใส่ใน GitHub"
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
PASSWORD=$(openssl rand -hex 24)
export PASSWORD
openssl req -x509 -newkey rsa:4096 -sha256 -days 10000 -nodes \
  -subj "/CN=Dictionary" -keyout "$WORK/key.pem" -out "$WORK/cert.pem" 2>/dev/null
openssl pkcs12 -export -name dictionary -passout env:PASSWORD \
  -inkey "$WORK/key.pem" -in "$WORK/cert.pem" -out "$WORK/dictionary.p12"
KEYSTORE=$(base64 < "$WORK/dictionary.p12" | tr -d '\n')

# The backup comes first: a key that only GitHub has cannot be read back.
cat > "$BACKUP" <<END
กุญแจเซ็นแอป Dictionary เก็บไว้ส่วนตัว อย่าส่งให้ใครและอย่าใส่ใน repo

ANDROID_KEYSTORE_PASSWORD
$PASSWORD

ANDROID_KEYSTORE_BASE64
$KEYSTORE
END
printf %s "$KEYSTORE" | gh secret set ANDROID_KEYSTORE_BASE64 --app actions
printf %s "$PASSWORD" | gh secret set ANDROID_KEYSTORE_PASSWORD --app actions
gh auth logout --hostname github.com >/dev/null 2>&1 || true

echo
echo "เสร็จแล้ว กุญแจอยู่ใน GitHub"
echo "เหลืออย่างเดียว: ในรายชื่อไฟล์ กดค้างที่ $BACKUP แล้วเลือก Download เพื่อเก็บสำรอง"
