"""Kullanım koşulları TASLAĞINI uygulamaya gömülü Dart sabitine dönüştürür (T-1, 2026-11-30).

Kaynak (tek doğru kaynak): docs/legal/terms/kullanim-kosullari.{tr,en}.txt
Çıktı: app/lib/features/auth/terms_texts_draft.dart  (LF satır sonu)
Birebirlik testi: app/test/terms_acceptance_test.dart
Kullanım (proje kökünden): python -I scripts/build_terms_dart.py
"""
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TERMS = ROOT / "docs/legal/terms"
OUT = ROOT / "app/lib/features/auth/terms_texts_draft.dart"


SUPPORT_EMAIL = re.search(r"const kSupportEmail = '([^']+)';",
                          (ROOT / "app/lib/core/legal_config.dart").read_text(encoding="utf-8")).group(1)


def load(lang: str) -> str:
    text = (TERMS / f"kullanim-kosullari.{lang}.txt").read_bytes().decode("utf-8").replace("\r\n", "\n").rstrip()
    # Ham (r''') Dart dizgesi: üçlü tırnak bulunmamalı.
    assert "'''" not in text, lang
    # Metindeki her e-posta adresi merkezi destek adresi olmalı (tek kaynak: legal_config.dart).
    emails = set(re.findall(r"[\w.+-]+@[\w-]+(?:\.[\w-]+)+", text))
    assert emails <= {SUPPORT_EMAIL}, (lang, emails)
    return text


HEADER = """// ÜRETİLMİŞ DOSYA — elle düzenlemeyin. Kaynak: docs/legal/terms/kullanim-kosullari.{tr,en}.txt
// Yeniden üretmek: python -I scripts/build_terms_dart.py · Birebirlik: app/test/terms_acceptance_test.dart
//
// TASLAK — HUKUKÇU ONAYI YOK, YÜRÜRLÜKTE DEĞİL. Yalnızca `activeTermsVersion` (legal_versions.dart) dolu olduğunda
// kayıt ekranında gösterilir; bugün null olduğundan gerçek kullanıcılara GÖSTERİLMEZ ve kabulü istenmez.
// Metin uygulamaya gömülüdür → çevrimdışı okunabilir.
"""

body = HEADER + f"\nconst termsDraftTextTr = r'''\n{load('tr')}\n''';\n\nconst termsDraftTextEn = r'''\n{load('en')}\n''';\n"
OUT.write_bytes(body.encode("utf-8"))
print("ok:", OUT.relative_to(ROOT).as_posix())
