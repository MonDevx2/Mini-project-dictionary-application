#!/usr/bin/env bash
# Makes the key that signs the app and puts it in the secrets of this GitHub
# repository, so that every release installs over the one before. Meant for
# GitHub Codespaces, where a phone is enough. Run it once:
#
#     bash tool/make_signing_key.sh
#
# The key also ends up in signing-key-backup.txt, to be downloaded and kept.
# Nothing else gets to see it. If that file is there already, its key is used.
set -euo pipefail
cd "$(dirname "$0")/.."
umask 077
BACKUP=signing-key-backup.txt
# Named in every command below: in a fork, gh takes the original for it.
REPO=$(git remote get-url origin | sed -E 's#(\.git)?/?$##; s#^.*github\.com[:/]##')

echo "ขั้นที่ 1 จาก 2: ให้ GitHub ยืนยันว่าเป็นคุณ"
# The token that comes with a codespace may not change secrets.
unset GITHUB_TOKEN GH_TOKEN
if ! gh auth status --hostname github.com >/dev/null 2>&1; then
  echo "จะมีรหัส 8 ตัวขึ้นมา คัดลอกไว้ กด Enter แล้ววางรหัสในหน้า GitHub ที่เปิดขึ้น"
  gh auth login --hostname github.com --git-protocol https --web
fi
forget() { gh auth logout --hostname github.com >/dev/null 2>&1 || true; }

names() { gh secret list --app actions --repo "$REPO" | cut -f1; }
if ! FOUND=$(names); then
  forget
  echo "บัญชีที่เข้าอยู่ใส่กุญแจใน $REPO ไม่ได้ รันคำสั่งใหม่ แล้วเข้าด้วยบัญชี ${REPO%%/*}"
  exit 1
fi
# With another key, no phone that has the app could update it any more.
if [[ $(grep -cE '^ANDROID_KEYSTORE_(BASE64|PASSWORD)$' <<< "$FOUND") == 2 ]]; then
  forget
  echo "$REPO มีกุญแจอยู่แล้ว ไม่ต้องทำอะไรเพิ่ม"
  exit 0
fi

echo "ขั้นที่ 2 จาก 2: ใส่กุญแจใน $REPO"
if [[ ! -e $BACKUP ]]; then
  WORK=$(mktemp -d)
  trap 'rm -rf "$WORK"' EXIT
  PASSWORD=$(openssl rand -hex 24)
  export PASSWORD
  openssl req -x509 -newkey rsa:4096 -sha256 -days 10000 -nodes \
    -subj "/CN=Dictionary" -keyout "$WORK/key.pem" -out "$WORK/cert.pem" 2>/dev/null
  openssl pkcs12 -export -name dictionary -passout env:PASSWORD \
    -inkey "$WORK/key.pem" -in "$WORK/cert.pem" -out "$WORK/dictionary.p12"
  # The backup comes first: a key that only GitHub has cannot be read back.
  cat > "$BACKUP" <<END
กุญแจเซ็นแอป Dictionary เก็บไว้ส่วนตัว อย่าส่งให้ใครและอย่าใส่ใน repo

ANDROID_KEYSTORE_PASSWORD
$PASSWORD

ANDROID_KEYSTORE_BASE64
$(base64 < "$WORK/dictionary.p12" | tr -d '\n')
END
fi
for NAME in ANDROID_KEYSTORE_BASE64 ANDROID_KEYSTORE_PASSWORD; do
  VALUE=$(grep -xA1 "$NAME" "$BACKUP" | tail -n 1 || true)
  if [[ -z $VALUE || $VALUE == "$NAME" ]]; then
    echo "ไฟล์ $BACKUP ไม่ครบ ลบไฟล์นี้แล้วรันคำสั่งใหม่"
    exit 1
  fi
  printf %s "$VALUE" | gh secret set "$NAME" --app actions --repo "$REPO"
done
FOUND=$(names)
forget
if [[ $(grep -cE '^ANDROID_KEYSTORE_(BASE64|PASSWORD)$' <<< "$FOUND") != 2 ]]; then
  echo "GitHub ยังไม่เห็นกุญแจใน $REPO รันคำสั่งใหม่อีกครั้ง"
  exit 1
fi

echo
echo "เสร็จแล้ว ตรวจแล้วว่ากุญแจอยู่ใน $REPO"
echo "ถ้ายังไม่ได้เก็บสำรอง: ในรายชื่อไฟล์ กดค้างที่ $BACKUP แล้วเลือก Download"
