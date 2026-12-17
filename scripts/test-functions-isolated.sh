#!/usr/bin/env bash
# Functions: lint + ayrı klasöre derleme + birim testleri + İZOLE emulator entegrasyon testleri (Git Bash ile çalışır).
#
#   bash scripts/test-functions-isolated.sh
#
# İZOLASYON (2026-11-27 olayından sonra kalıcı hale getirildi, PROJECT_HANDOFF.md §0.3.13):
#  - Ayrı proje kimliği `demo-eko-okur-isolated-test` ve ayrı portlar (18080/19099/15001/19199/14400/...); canlı oturum
#    portlarına (8080/9099/5001/9199/4400) bağlanmaz. Test yardımcıları canlı portlara işaret eden ortamda çalışmayı reddeder.
#  - Emulator'lar KENDİNE AİT bir TEMP/TMP/TMPDIR klasörüyle çalışır. Storage emulator'ı dosya içeriklerini
#    `<TEMP>\firebase\storage\blobs` altında tutar ve KAPANIRKEN bu klasörü tamamen siler; hub bulucu dosyası ve Java
#    (Firestore) geçici dosyaları da TEMP altındadır. Ortak TEMP kullanıldığında izole emulator'ın kapanışı ÇALIŞAN canlı
#    emulator'ın Storage dosyalarını silmişti (2026-11-27 19:59) → bu nedenle ayrı TEMP zorunludur.
#  - Çalıştırmadan önce ve sonra canlı Storage geçici klasörü (`<gerçek TEMP>\firebase\storage\blobs`) karşılaştırılır;
#    herhangi bir fark veya izole TEMP'in canlı TEMP ile aynı olması durumunda HATA verilir.
#  - `functions/lib`, `emulator-data` ve canlı emulator'a DOKUNMAZ; yalnızca kendi oluşturduğu klasörü siler.
#  - node_modules, PowerShell junction'ı ile bağlanır ve içeriğine dokunmadan kaldırılır.
set -u
PROJ="$(cd "$(dirname "$0")/.." && pwd)"
REAL_TEMP_W="$(powershell -NoProfile -Command '[System.IO.Path]::GetTempPath().TrimEnd([char]92)' | tr -d '\r')"
REAL_TEMP="$(cygpath -u "$REAL_TEMP_W")"
S="${REAL_TEMP:?}/eko-okur-itest-$$-$(date +%s)"
ISO_TMP="$S/tmp"
LOG_OUT="${ITEST_LOG:-$REAL_TEMP/eko-okur-itest-last.log}"
LIVE_BLOBS="$REAL_TEMP/firebase/storage/blobs"

live_blobs_state() {
  if [ -d "$LIVE_BLOBS" ]; then
    (cd "$LIVE_BLOBS" && find . -type f -printf '%p %s %T@\n' 2>/dev/null | sort | sha256sum | cut -d' ' -f1; find . -type f | wc -l)
  else
    echo "absent"
  fi
}

cd "$PROJ/functions" || exit 1
echo "== lint"; npm run lint >/dev/null 2>&1 && echo "lint OK" || { echo "LINT FAILED"; npm run lint 2>&1 | tail -20; exit 1; }
mkdir -p "$S/fn" "$ISO_TMP" || exit 1
npx tsc -p tsconfig.json --outDir "$S/fn/lib" && echo "build OK" || { echo "BUILD FAILED"; rm -rf -- "${S:?}"; exit 1; }
cp package.json "$S/fn/" && cp "${RULES_FILE:-../firestore.rules}" "$S/firestore.rules" && cp ../firestore.indexes.json ../storage.rules ../firestore.n3-candidate.rules ../firestore.terms-candidate.rules "$S/" \
  && echo "rules: ${RULES_FILE:-../firestore.rules} + ../storage.rules"
powershell -NoProfile -Command "New-Item -ItemType Junction -Path '$(cygpath -w "$S/fn/node_modules")' -Target '$(cygpath -w "$PROJ/functions/node_modules")' | Out-Null" || exit 1
echo "== unit"; node --test "$S/fn/lib/test/unit/"*.test.js 2>&1 | grep -E "^ℹ (tests|pass|fail)|^✖"
cat > "$S/firebase.json" <<'EOF'
{"functions":[{"source":"fn","codebase":"default","runtime":"nodejs22","ignore":["node_modules",".git","test","lib/test","*.log"]}],"firestore":{"rules":"firestore.rules","indexes":"firestore.indexes.json"},"storage":{"rules":"storage.rules"},"emulators":{"auth":{"host":"127.0.0.1","port":19099},"functions":{"host":"127.0.0.1","port":15001},"firestore":{"host":"127.0.0.1","port":18080,"websocketPort":19150},"storage":{"host":"127.0.0.1","port":19199},"hub":{"host":"127.0.0.1","port":14400},"logging":{"host":"127.0.0.1","port":14500},"eventarc":{"host":"127.0.0.1","port":19299},"ui":{"enabled":false},"singleProjectMode":true}}
EOF
ISO_TMP_W="$(cygpath -w "$ISO_TMP")"
if [ "$(cygpath -w "$ISO_TMP" | tr 'A-Z' 'a-z')" = "$(echo "$REAL_TEMP_W" | tr 'A-Z' 'a-z')" ]; then echo "İZOLASYON HATASI: izole TEMP canlı TEMP ile aynı"; exit 1; fi
BEFORE="$(live_blobs_state)"
echo "== integration (isolated; TEMP=$ISO_TMP_W)"
( cd "$S" && TEMP="$ISO_TMP_W" TMP="$ISO_TMP_W" TMPDIR="$ISO_TMP_W" \
  EKO_LIVE_TEMP="$REAL_TEMP_W" TEST_PROJECT_ID=demo-eko-okur-isolated-test TEST_AUTH_EMULATOR_HOST=127.0.0.1:19099 TEST_FUNCTIONS_EMULATOR_HOST=127.0.0.1 TEST_FUNCTIONS_EMULATOR_PORT=15001 \
  firebase emulators:exec --config firebase.json --project demo-eko-okur-isolated-test --only auth,firestore,functions,storage \
  "node --test --test-concurrency=1 fn/lib/test/integration/flows.test.js fn/lib/test/integration/duels.test.js fn/lib/test/integration/firestore-rules.test.js fn/lib/test/integration/closed-test-rules.test.js fn/lib/test/integration/l10n.test.js fn/lib/test/integration/admin-content.test.js fn/lib/test/integration/content-guard.test.js fn/lib/test/integration/account-deletion.test.js fn/lib/test/integration/privacy-hardening.test.js fn/lib/test/integration/proof-tokens.test.js fn/lib/test/integration/reward-email-verification.test.js fn/lib/test/integration/isolation.test.js fn/lib/test/integration/moderation.test.js fn/lib/test/integration/xp-revoke.test.js fn/lib/test/integration/book-approval.test.js fn/lib/test/integration/orphan-duels.test.js fn/lib/test/integration/start-limits.test.js fn/lib/test/integration/hardening.test.js fn/lib/test/integration/admin-roles.test.js fn/lib/test/integration/xp-breakdown.test.js fn/lib/test/integration/ttl.test.js fn/lib/test/integration/legal-versions.test.js fn/lib/test/integration/book-deletion-notice.test.js fn/lib/test/integration/session-expiry.test.js fn/lib/test/integration/prod-settings.test.js fn/lib/test/integration/stage25-tech.test.js fn/lib/test/integration/terms-candidate-rules.test.js fn/lib/test/integration/remaining6.test.js" > itest.log 2>&1; echo "exec exit=$?" )
# D2 (2026-11-30): ÜRETİM EŞDEĞERİ ayarlar — ayrı proje kimliği demo-eko-okur-prodlike-test (test gevşetmeleri YOK).
# Aynı ayrı portlar/TEMP; import/export YOK; yalnızca prod-settings.test.js (diğer projede kendini atlar).
echo "== integration (prodlike: demo-eko-okur-prodlike-test)"
( cd "$S" && TEMP="$ISO_TMP_W" TMP="$ISO_TMP_W" TMPDIR="$ISO_TMP_W" \
  EKO_LIVE_TEMP="$REAL_TEMP_W" TEST_PROJECT_ID=demo-eko-okur-prodlike-test TEST_AUTH_EMULATOR_HOST=127.0.0.1:19099 TEST_FUNCTIONS_EMULATOR_HOST=127.0.0.1 TEST_FUNCTIONS_EMULATOR_PORT=15001 \
  firebase emulators:exec --config firebase.json --project demo-eko-okur-prodlike-test --only auth,firestore,functions,storage \
  "node --test --test-concurrency=1 fn/lib/test/integration/prod-settings.test.js" > itest-prodlike.log 2>&1; echo "prodlike exec exit=$?" )
grep -aE "^ℹ (tests|pass|fail|skipped)|^✖|^not ok" "$S/itest-prodlike.log" | sort -u | head -20 | sed "s/^/  prodlike: /"
cp "$S/itest-prodlike.log" "${LOG_OUT%.log}-prodlike.log" 2>/dev/null
AFTER="$(live_blobs_state)"
grep -aE "^ℹ (tests|pass|fail)|^✖|^not ok" "$S/itest.log" | sort -u | head -20
cp "$S/itest.log" "$LOG_OUT" && echo "log: $(cygpath -w "$LOG_OUT")"
ISOLATION_OK=1
if [ "$BEFORE" != "$AFTER" ]; then echo "İZOLASYON HATASI: canlı Storage geçici klasörü değişti ($BEFORE → $AFTER)"; ISOLATION_OK=0; fi
[ -d "$ISO_TMP/firebase/storage" ] || [ -n "$(ls -A "$ISO_TMP" 2>/dev/null)" ] && echo "izole TEMP kullanıldı: $(ls -A "$ISO_TMP" | tr '\n' ' ')"
[ "$ISOLATION_OK" = 1 ] && echo "canlı Storage geçici klasörü DEĞİŞMEDİ ($AFTER)"
# junction'ı içeriğine DOKUNMADAN kaldır, sonra yalnızca bu çalıştırmanın klasörünü sil
powershell -NoProfile -Command "\$j = Get-Item '$(cygpath -w "$S/fn/node_modules")' -ErrorAction SilentlyContinue; if (\$j -and \$j.LinkType -eq 'Junction') { \$j.Delete() }"
if [ -e "$S/fn/node_modules" ]; then echo "JUNCTION STILL PRESENT - NOT deleting $S"; exit 1; fi
test -f "$PROJ/functions/node_modules/firebase-admin/package.json" && echo "real node_modules intact"
case "$S" in "$REAL_TEMP"/eko-okur-itest-*) rm -rf -- "${S:?}" ;; *) echo "beklenmeyen klasör, silinmedi: $S" ;; esac
[ "$ISOLATION_OK" = 1 ] || exit 2
