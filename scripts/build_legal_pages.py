"""Gizlilik politikası (/gizlilik) ve hesap silme (/hesap-silme) web sayfalarını üretir (2026-11-28).

TEK KAYNAK: gizlilik metni, uygulamadaki v2 KVKK aydınlatma TASLAĞINDAN (`app/lib/features/auth/legal_texts_draft.dart`,
`kvkkNoticeDraftTr` / `kvkkNoticeDraftEn`) birebir alınır; böylece web sayfası ile uygulama taslağı birbirinden kopamaz.
Taslak etkin değildir; sayfalar da TASLAKTIR (üstte görünür uyarı). Bilinmeyen bilgiler köşeli parantezli yer tutucu
olarak kalır (UYDURULMAZ). Çıktı `admin/web/` altına yazılır: Flutter web derlemesi bu klasörü `admin/build/web`'e
kopyalar ve mevcut Hosting yapılandırması (firebase.json) değişmeden `/gizlilik/` ve `/hesap-silme/` adreslerinde sunar
(var olan dosyalar yönlendirme kuralından önce gelir; yönetici paneli etkilenmez). Harici betik/yazı tipi yoktur.

Kullanım (proje kökünden): python -I scripts/build_legal_pages.py
"""
import html
import re
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
DRAFT = (ROOT / "app/lib/features/auth/legal_texts_draft.dart").read_text(encoding="utf-8")
OUT = ROOT / "admin/web"
# Destek e-postası TEK KAYNAKTAN (app/lib/core/legal_config.dart `kSupportEmail`) okunur; burada adres yazılmaz.
SUPPORT_EMAIL = re.search(r"const kSupportEmail = '([^']+)';",
                          (ROOT / "app/lib/core/legal_config.dart").read_text(encoding="utf-8")).group(1)
SUPPORT_TR = SUPPORT_EN = SUPPORT_EMAIL


def dart_const(name: str) -> str:
    m = re.search(name + r" = '''\n(.*?)'''", DRAFT, re.S)
    assert m, name
    # Dart dizge ara değeri: `$kSupportEmail` → merkezi destek adresi.
    return m.group(1).strip().replace("$kSupportEmail", SUPPORT_EMAIL)


def esc(s: str) -> str:
    out = html.escape(s)
    # Yer tutucuları ve hukukçu işaretini görünür kıl
    return re.sub(r"\[([^\]]+)\]", r'<mark class="ph">[\1]</mark>', out)


def notice_html(text: str) -> str:
    lines = [l for l in text.split("\n")]
    parts, bullets = [], []

    def flush():
        if bullets:
            parts.append("<ul>" + "".join(f"<li>{esc(b)}</li>" for b in bullets) + "</ul>")
            bullets.clear()

    for i, l in enumerate(lines):
        s = l.strip()
        if not s:
            flush()
            continue
        if i == 0:
            parts.append(f"<h2>{esc(s)}</h2>")
        elif s.startswith("• "):
            bullets.append(s[2:])
        elif re.match(r"^\d+\. ", s):
            flush()
            parts.append(f"<h3>{esc(s)}</h3>")
        else:
            flush()
            parts.append(f"<p>{esc(s)}</p>")
    flush()
    return "\n".join(parts)


EXTRA = {
    "tr": [
        ("Çocukların kişisel verileri [TASLAK — hukukçu onayı gerekli]",
         ["Eko Okur her yaştan kullanıcıya açık olacak şekilde tasarlanmıştır ve şu an uygulamada yaş sınırı veya yaş doğrulama yoktur.",
          "Uygulama yaş, doğum tarihi veya yaş aralığı istemez; bu nedenle çocuk kullanıcıları otomatik olarak tespit edemez.",
          "Çocuklar dahil tüm kullanıcılar için: gerçek ad kullanmak zorunlu değildir (gerçek ad veya takma ad serbestçe seçilebilir; kullanıcı adı ve görünen ad diğer kullanıcılara görünür), profil görseli olarak yalnızca hazır avatarlar kullanılır, telefon numarası ve konum verisi toplanmaz, özel mesajlaşma, reklam, analiz ve uygulama içi satın alma yoktur. Arkadaşlık, düello ve sıralama özellikleri; şikâyet, engelleme ve uygunsuz ad filtresiyle birlikte sunulur.",
          "Fiziksel ödüller için gönderilen e-postada, 18 yaşından küçük kullanıcıların teslimat işlemlerini velileriyle birlikte yürütmeleri gerektiği belirtilir; gerektiğinde veliyle iletişim kurulur. Bu bilgilendirme tek başına veli onayı yerine geçmez.",
          "Reşit olmayan kullanıcıların kişisel verilerinin işlenmesinde veli/vasi onayı, velinin kimliğinin ve çocukla bağının doğrulanması ve çocuklara yönelik aydınlatma yöntemi: [hukukçu kararı].",
          "Uygulama mağazalarının çocuklara yönelik kuralları (Google Play Aileler politikası, App Store çocuk kategorisi ve yaş derecelendirmesi) ayrıca değerlendirilecektir."]),
        ("Hesabınızı silme",
         ["Hesabınızı uygulamada Profil > Gizlilik ve Güvenlik > Hesabımı sil adımıyla kalıcı olarak silebilirsiniz. Uygulamaya erişemiyorsanız hesap silme sayfasındaki adımları izleyin: /hesap-silme"]),
        ("Kullanım koşulları",
         ["Uygulamanın kullanım kuralları ayrı bir metinde yer alır (bu gizlilik politikasının parçası değildir): /kullanim-kosullari"]),
        ("Metnin dili",
         ["Bu metin Türkçe ve İngilizce olarak sunulur. İki metin arasında anlam farklılığı olması hâlinde, emredici hukuk kuralları ve kullanıcıların yasal hakları saklı kalmak üzere Türkçe metin esas alınır: [hukukçu değerlendirmesi]."]),
        ("Bu politikadaki değişiklikler",
         ["Bu metin TASLAKTIR ve henüz yürürlükte değildir. Yürürlüğe girdiğinde sürüm ve tarih bilgisi burada belirtilecektir: [sürüm ve yürürlük tarihi]."]),
    ],
    "en": [
        ("Children's personal data [DRAFT — legal review required]",
         ["Eko Okur is designed to be open to users of all ages, and the app currently has no age limit or age verification.",
          "The app does not ask for an age, date of birth or age range; it therefore cannot automatically identify child users.",
          "For all users, including children: using a real name is not required (a real name or a nickname can be chosen freely; the username and display name are visible to other users), only built-in avatars are used as profile images, no phone number or location data is collected, and there is no private messaging, advertising, analytics or in-app purchase. Friendship, duel and leaderboard features are provided together with reporting, blocking and an inappropriate-name filter.",
          "The email sent about a physical reward states that users under 18 must handle the delivery together with their parent or guardian; where necessary, the parent or guardian is contacted. This notice alone does not replace parental consent.",
          "Parental/guardian consent, verification of the parent's identity and relationship with the child, and the method of informing children when processing the personal data of minors: [legal decision].",
          "App store rules for children (Google Play Families policy, App Store Kids category and age rating) will be assessed separately."]),
        ("Deleting your account",
         ["You can permanently delete your account in the app under Profile > Privacy and security > Delete my account. If you can't access the app, follow the steps on the account deletion page: /hesap-silme"]),
        ("Terms of use",
         ["The rules for using the app are set out in a separate text (it is not part of this privacy policy): /kullanim-kosullari"]),
        ("Language of this text",
         ["This text is provided in Turkish and English. In the event of a difference in meaning between the two texts, the Turkish text prevails, without prejudice to mandatory rules of law and users' statutory rights: [legal review]."]),
        ("Changes to this policy",
         ["This text is a DRAFT and is not yet in force. When it comes into force, the version and date will be shown here: [version and effective date]."]),
    ],
}

CSS = """
:root{--bg:#f7f5f0;--card:#fff;--text:#1d2321;--muted:#5e6864;--brand:#1e7a57;--hero:#07140f;--border:#e7e2d8;--warn:#fcebd3;--warnText:#7a4a06}
@media (prefers-color-scheme:dark){:root{--bg:#0d1512;--card:#141d19;--text:#ecefed;--muted:#a3aca8;--brand:#4dbb8a;--border:#2d3330;--warn:#3a2a10;--warnText:#f3c77b}}
*{box-sizing:border-box}html{-webkit-text-size-adjust:100%}
body{margin:0;background:var(--bg);color:var(--text);font:16px/1.6 -apple-system,BlinkMacSystemFont,"Segoe UI",Roboto,Arial,sans-serif}
header{background:var(--hero);color:#fff;padding:20px 16px;text-align:center}
header img{width:88px;height:auto;display:block;margin:0 auto 6px}
header h1{font-size:1.35rem;margin:0}
.lang{display:flex;gap:8px;justify-content:center;margin-top:12px}
.lang a{color:#fff;border:1px solid #ffffff55;border-radius:999px;padding:4px 14px;text-decoration:none;font-weight:600;font-size:.9rem}
.lang a[aria-current="true"]{background:#ffffff26}
main{max-width:760px;margin:0 auto;padding:16px}
.card{background:var(--card);border:1px solid var(--border);border-radius:16px;padding:18px 18px 8px;margin:14px 0}
.draft{background:var(--warn);color:var(--warnText);border-radius:12px;padding:12px 14px;font-weight:600}
h2{font-size:1.15rem;margin:.2rem 0 .8rem}h3{font-size:1.02rem;margin:1.2rem 0 .4rem;color:var(--brand)}
ul{padding-left:1.2rem}li{margin:.35rem 0}p,li{overflow-wrap:anywhere}
mark.ph{background:transparent;color:var(--brand);font-weight:700}
ol li{margin:.5rem 0}a{color:var(--brand)}
footer{max-width:760px;margin:0 auto;padding:8px 16px 32px;color:var(--muted);font-size:.85rem}
[hidden]{display:none!important}
"""

JS = """
(function(){var q=new URLSearchParams(location.search).get('lang');var l=(q==='en'||(!q&&location.hash==='#en'))?'en':'tr';
document.documentElement.lang=l;document.querySelectorAll('[data-lang]').forEach(function(e){e.hidden=e.getAttribute('data-lang')!==l});
document.querySelectorAll('.lang a').forEach(function(a){a.setAttribute('aria-current',a.getAttribute('href').indexOf(l)>-1?'true':'false')});
document.title=document.querySelector('[data-title-'+l+']').getAttribute('data-title-'+l);})();
"""


LEGAL_TS = (ROOT / "functions/src/lib/legalVersions.ts").read_text(encoding="utf-8")
CONFIG_TS = (ROOT / "functions/src/config.ts").read_text(encoding="utf-8")


def _ts(pattern: str, src: str = LEGAL_TS):
    m = re.search(pattern, src)
    return m.group(1) if m else None


# T-9 (2026-11-30): sürüm bilgisi MERKEZİ yapılandırmadan (functions/src/lib/legalVersions.ts) okunur; burada sürüm yazılmaz.
PAGE_DOC = {"gizlilik": "kvkkNotice", "hesap-silme": "kvkkNotice", "kullanim-kosullari": "terms"}
DRAFT_VERSION = {"kvkkNotice": _ts(r"NOTICE_DRAFT_VERSION = '([^']+)'"), "terms": _ts(r"TERMS_DRAFT_VERSION = '([^']+)'")}
ACTIVE = {
    "kvkkNotice": (_ts(r"KVKK_NOTICE_VERSION = '([^']+)'", CONFIG_TS),
                   _ts(r"kvkkNotice: \{ version: KVKK_NOTICE_VERSION, effectiveDate: '([^']+)' \}")),
    "terms": (None if "\n  terms: null," in LEGAL_TS else _ts(r"\n  terms: \{ version: '([^']+)'"),
              _ts(r"\n  terms: \{ version: '[^']+', effectiveDate: '([^']+)' \}")),
}


def page_meta(slug: str):
    """(sürüm, durum, yürürlük tarihi) — taslak kaynakta tarih YOK (uydurulmaz)."""
    source = _ts(r"'?" + re.escape(slug) + r"'?: '(draft|active)'")
    assert source in ("draft", "active"), slug
    doc = PAGE_DOC[slug]
    if source == "draft":
        assert DRAFT_VERSION[doc], doc
        return DRAFT_VERSION[doc], "draft", ""
    version, effective = ACTIVE[doc]
    assert version and effective, f"{slug}: yürürlükteki sürüm/tarih yok — 'active' kaynak seçilemez"
    return version, "active", effective


def page(title_tr: str, title_en: str, body_tr: str, body_en: str, slug: str) -> str:
    version, status, effective = page_meta(slug)
    v = html.escape(version)
    return f"""<!doctype html>
<html lang="tr">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<meta name="robots" content="noindex">
<meta name="eko-legal-document" content="{PAGE_DOC[slug]}">
<meta name="eko-legal-version" content="{v}">
<meta name="eko-legal-status" content="{status}">
<meta name="eko-legal-effective-date" content="{html.escape(effective)}">
<title>{html.escape(title_tr)}</title>
<style>{CSS}</style>
</head>
<body>
<span hidden data-title-tr="{html.escape(title_tr)}" data-title-en="{html.escape(title_en)}"></span>
<header>
  <img src="/legal-assets/eko-okur-logo.png" alt="Eko Okur" width="88" height="96">
  <h1><span data-lang="tr">{html.escape(title_tr)}</span><span data-lang="en" hidden>{html.escape(title_en)}</span></h1>
  <nav class="lang" aria-label="Dil / Language"><a href="?lang=tr" lang="tr">Türkçe</a><a href="?lang=en" lang="en">English</a></nav>
</header>
<main>
<div data-lang="tr" data-legal-version="{v}">{body_tr}</div>
<div data-lang="en" data-legal-version="{v}" hidden>{body_en}</div>
</main>
<footer><span data-lang="tr">Eko Okur · Bu sayfa giriş yapmadan görüntülenebilir.</span><span data-lang="en" hidden>Eko Okur · This page can be viewed without signing in.</span></footer>
<script>{JS}</script>
</body>
</html>
"""


def privacy(lang: str) -> str:
    notice = dart_const("kvkkNoticeDraftTr" if lang == "tr" else "kvkkNoticeDraftEn")
    warn = ("TASLAK — henüz yürürlükte değildir; hukukçu onayı ve köşeli parantezli bilgilerin tamamlanması gerekir."
            if lang == "tr" else
            "DRAFT — not yet in force; requires legal review and completion of the information in square brackets.")
    extra = "".join(
        f'<div class="card"><h3>{esc(h)}</h3>' + "".join(f"<p>{esc(p)}</p>" for p in ps) + "</div>" for h, ps in EXTRA[lang]
    )
    return f'<p class="draft">{esc(warn)}</p><div class="card">{notice_html(notice)}</div>{extra}'


def deletion(lang: str) -> str:
    if lang == "tr":
        return f"""<p class="draft">TASLAK — yayından önce yasal yanıt süreleri ve saklama süreleri hukukçu onayıyla kesinleşecektir.</p>
<div class="card"><h2>Eko Okur hesabınızı nasıl silersiniz?</h2>
<h3>1. Uygulama içinden (önerilen)</h3>
<ol><li>Eko Okur uygulamasını açın ve giriş yapın.</li><li><b>Profil</b> sekmesine gidin.</li><li><b>Gizlilik ve Güvenlik</b> bölümünde <b>Hesabımı sil</b>'e dokunun.</li>
<li>Güvenliğiniz için şifrenizi girip <b>Kalıcı olarak sil</b>'i onaylayın.</li></ol>
<p>Silme işlemi hemen başlar ve geri alınamaz.</p>
<h3>2. Uygulamaya erişemiyorsanız (e-posta ile talep)</h3>
<p>Hesabınıza kayıtlı e-posta adresinizden {esc(SUPPORT_TR)} adresine "Hesap silme talebi" konulu bir e-posta gönderin ve kullanıcı adınızı yazın.</p>
<p><b>Hesap sahipliğinin doğrulanması:</b> Başkasının hesabının silinmesini önlemek için hesap sahipliğini güvenli şekilde doğrularız. Gönderen adresin eşleşmesi tek başına yeterli sayılmaz: hesaba kayıtlı e-posta adresine ayrı bir doğrulama e-postası göndeririz ve talebin o adresten yanıtlanarak onaylanmasını isteriz; gerekirse ek doğrulama isteyebiliriz. Doğrulanamayan talepte hesap silinmez. Doğrulama sonrasında hesabınız yönetici tarafından, uygulama içi silmeyle aynı işlemle silinir.</p>
<p><b>Süre:</b> Taleplere 3 iş günü içinde ilk yanıtı vermeyi hedefleriz. Bu süre ilk yanıt hedefidir; doğrulama ve silme işlemi ile sağlayıcı yedeklerindeki temizlik daha uzun sürebilir (aşağıya bakın). Yasal başvuru ve yanıt süreleri: {esc('[yasal süreler — hukukçu onayı gerekli]')}. Hesap silme ücretsizdir.</p>
<p><b>Şifrenizi asla paylaşmayın:</b> Hesap silme için şifrenizi veya size gönderilen doğrulama kodlarını hiçbir zaman istemeyiz; e-postanıza bu bilgileri yazmayın. Hesabınıza kayıtlı e-posta adresine artık erişemiyorsanız bize yazın; güvenli alternatif doğrulama yöntemi: {esc('[hukukçu onayı gerekli]')}.</p>
<p><b>Tamamlanma bildirimi:</b> Silme tamamlandığında destek ekibi, talebi gönderdiğiniz e-posta adresine elle bir bilgilendirme yanıtı gönderir (otomatik e-posta sistemi kullanılmaz). Talep doğrulanamazsa da aynı adrese bilgi verilir.</p></div>
<div class="card"><h2>Neler silinir?</h2><ul>
<li>Hesabınız ve giriş bilgileriniz, profiliniz (kullanıcı adı, görünen ad, avatar, rol) ve herkese açık profiliniz.</li>
<li>Kitaplarınız ve değerlendirmeleriniz (onay bekleyen, reddedilen ve iptal edilen kitap talepleriniz dahil), çevre faaliyetleriniz, XP hareketleriniz ve görev kayıtlarınız, rozet ve seri bilgileriniz.</li>
<li>Arkadaşlıklarınız, arkadaşlık istekleriniz, engelleme kayıtlarınız, yarışma ve oyun kayıtlarınız, onay kayıtlarınız.</li>
<li>Bekleyen ödül talepleriniz iptal edilir.</li></ul></div>
<div class="card"><h2>Neler saklanabilir?</h2><ul>
<li>Sona ermiş düellolar rakibinizin geçmişinde "Silinmiş kullanıcı" olarak, hesabınızın silindiği tarihten itibaren en fazla 1 yıl kalır ve sonra kaldırılır (rakibiniz de hesabını silmişse kayıt hemen kaldırılır): adınız, kullanıcı adınız ve avatarınız kaldırılır, kullanıcı kimliğiniz rastgele bir takma kimlikle değiştirilir (puan, süre ve sonuç rakibiniz için korunur; rakibinizin XP, rozet ve istatistikleri değişmez). Bu kayıtlar tamamen anonim değildir; takma kimliklidir. {esc('[TEKNİK UYGULAMA BEKLİYOR]')}</li>
<li>Ödül işlem kayıtları ve teslim kanıtı dosyaları, kimliğinizle ilişkisi kaldırılarak, hukuki saklama yükümlülükleri saklı kalmak üzere talebin sonuçlandığı tarihten itibaren 2 yıl saklanabilir. Teslimat adresi gibi yalnızca teslimat için alınan bilgiler teslimat tamamlandıktan sonra (iptal edilen veya teslim edilemeyen taleplerde talebin kapandığı tarihten itibaren) 30 gün saklanır.</li>
<li>Destek yazışmaları, e-posta ile gelen hesap silme talepleri ve itirazlar: ilgili işlem sonuçlandıktan sonra 1 yıl.</li>
<li>Yönetici işlem kayıtları (hesap silme işleminin kendisi dahil): 1 yıl; bu kayıtlardaki gereksiz doğrudan tanımlayıcılar (ad, kullanıcı adı, e-posta) kaldırılır, işlem tarihi, türü, yapılandırılmış gerekçe kategorisi ve işlemi yapan yönetici korunur; serbest açıklamalar kaldırılır. Kişisel veri imha işlemlerine ait kayıtlar: 3 yıl. Şikâyet kayıtları (oluşturulduğu tarihten itibaren, kimliğinizle ilişkisi kaldırılarak): 1 yıl. Güvenlik kayıtları: 90 gün. Üretim ortamının yedekleri: 30 gün; silinen veriler yedeklerden en geç bu sürenin sonunda kalkar. Devam eden inceleme, itiraz, hukuki uyuşmazlık veya yasal saklama yükümlülüğü varsa gerekli kayıtlar daha uzun saklanabilir. Bu süreler taslaktır ve yayından önce hukukçu onayıyla kesinleşecektir: {esc('[TASLAK — hukukçu onayı gerekli]')}.</li>
</ul><p><b>Silinen hesap geri getirilemez.</b> Ayrıntılar için <a href="/gizlilik/">gizlilik politikası</a> ve <a href="/kullanim-kosullari/">kullanım koşulları</a>.</p></div>"""
    return f"""<p class="draft">DRAFT — the statutory response periods and retention periods will be finalised before release, subject to legal review.</p>
<div class="card"><h2>How to delete your Eko Okur account</h2>
<h3>1. In the app (recommended)</h3>
<ol><li>Open the Eko Okur app and sign in.</li><li>Go to the <b>Profile</b> tab.</li><li>Under <b>Privacy and security</b>, tap <b>Delete my account</b>.</li>
<li>For your security, enter your password and confirm <b>Delete permanently</b>.</li></ol>
<p>Deletion starts immediately and cannot be undone.</p>
<h3>2. If you can't access the app (request by email)</h3>
<p>From the email address registered to your account, send an email with the subject "Account deletion request" to {esc(SUPPORT_EN)} and include your username.</p>
<p><b>Verifying account ownership:</b> to prevent someone else's account from being deleted, we securely verify ownership of the account. A matching sender address alone is not treated as sufficient: we send a separate verification email to the email address registered to the account and ask you to confirm the request by replying from that address; we may ask for additional verification where necessary. If a request cannot be verified, the account is not deleted. After verification, your account is deleted by an administrator using the same process as in-app deletion.</p>
<p><b>Timing:</b> we aim to give a first reply to requests within 3 business days. This is a target for the first reply; verification, deletion and the clean-up of provider backups may take longer (see below). Statutory application and response periods: {esc('[statutory periods — legal review required]')}. Account deletion is free of charge.</p>
<p><b>Never share your password:</b> we will never ask for your password or for verification codes sent to you in order to delete your account; please do not include them in your email. If you no longer have access to the email address registered to your account, write to us; secure alternative verification method: {esc('[legal review required]')}.</p>
<p><b>Completion notice:</b> when the deletion is complete, our support team sends a manual reply to the email address you wrote from (no automated email system is used). If the request cannot be verified, we will let you know at the same address.</p></div>
<div class="card"><h2>What is deleted?</h2><ul>
<li>Your account and sign-in details, your profile (username, display name, avatar, role) and your public profile.</li>
<li>Your books and reviews (including book requests awaiting approval, rejected or cancelled), environmental activities, XP transactions and quest records, badges and streak.</li>
<li>Your friendships, friend requests, blocking records, quiz and game records, and consent records.</li>
<li>Your pending reward claims are cancelled.</li></ul></div>
<div class="card"><h2>What may be retained?</h2><ul>
<li>Duels that have ended remain in your opponent's history as "Deleted user" for at most 1 year from the date your account was deleted, and are then removed (if your opponent has also deleted their account, the record is removed immediately): your name, username and avatar are removed and your user ID is replaced with a random pseudonymous ID (score, time and result are kept for your opponent; your opponent's XP, badges and statistics do not change). These records are pseudonymised, not fully anonymous. {esc('[TECHNICAL IMPLEMENTATION PENDING]')}</li>
<li>Reward transaction records and proof-of-delivery files may be retained for 2 years from the date the claim was concluded, after their link to your identity has been removed, without prejudice to legal retention obligations. Information collected only for delivery, such as a delivery address, is kept for 30 days after the delivery is completed (or, for claims that are cancelled or cannot be delivered, after the claim is closed).</li>
<li>Support correspondence, account deletion requests received by email and appeals: 1 year after the matter concerned is closed.</li>
<li>Administrator action records (including the record of the deletion itself): 1 year; unnecessary direct identifiers (name, username, email) are removed from these records, while the date, type and structured reason category of the action and the administrator who took it are kept; free-text explanations are removed. Records of personal data destruction operations: 3 years. Report records (from the date they are created, with the link to your identity removed): 1 year. Security records: 90 days. Production backups: 30 days; deleted data disappears from backups at the latest at the end of that period. Where a review, appeal, legal dispute or statutory retention obligation applies, the records needed may be kept longer. These periods are drafts and will be finalised before release, subject to legal review: {esc('[DRAFT — legal review required]')}.</li>
</ul><p><b>A deleted account cannot be restored.</b> See the <a href="/gizlilik/?lang=en">privacy policy</a> and the <a href="/kullanim-kosullari/?lang=en">terms of use</a> for details.</p></div>"""


TERMS = ROOT / "docs/legal/terms"


def terms(lang: str) -> str:
    """Kullanım koşulları TASLAĞI (2026-11-30, Aşama 2). Kaynak: docs/legal/terms/kullanim-kosullari.<dil>.txt —
    aydınlatma taslağıyla aynı düz metin biçimi (başlık satırı, numaralı bölümler, "• " maddeler)."""
    text = (TERMS / f"kullanim-kosullari.{lang}.txt").read_text(encoding="utf-8").strip()
    warn = ("TASLAK — henüz yürürlükte değildir; uygulamada kabul edilmez. Hukukçu onayı ve köşeli parantezli bilgilerin tamamlanması gerekir."
            if lang == "tr" else
            "DRAFT — not yet in force; not accepted in the app. Requires legal review and completion of the information in square brackets.")
    return f'<p class="draft">{esc(warn)}</p><div class="card">{notice_html(text)}</div>'


(OUT / "gizlilik").mkdir(parents=True, exist_ok=True)
(OUT / "kullanim-kosullari").mkdir(parents=True, exist_ok=True)
(OUT / "kullanim-kosullari/index.html").write_text(
    page("Kullanım Koşulları", "Terms of Use", terms("tr"), terms("en"), "kullanim-kosullari"), encoding="utf-8")
(OUT / "hesap-silme").mkdir(parents=True, exist_ok=True)
(OUT / "legal-assets").mkdir(parents=True, exist_ok=True)
(OUT / "gizlilik/index.html").write_text(
    page("Gizlilik Politikası", "Privacy Policy", privacy("tr"), privacy("en"), "gizlilik"), encoding="utf-8")
(OUT / "hesap-silme/index.html").write_text(
    page("Hesap Silme", "Account Deletion", deletion("tr"), deletion("en"), "hesap-silme"), encoding="utf-8")
src = Image.open(ROOT / "app/assets/branding/eko_okur_logo_transparent.png").convert("RGBA")
logo = src.crop(src.getchannel("A").getbbox())
logo.resize((176, round(176 * logo.height / logo.width)), Image.LANCZOS).save(OUT / "legal-assets/eko-okur-logo.png", optimize=True)
print("ok:", [p.relative_to(ROOT).as_posix() for p in (OUT / "gizlilik/index.html", OUT / "hesap-silme/index.html", OUT / "legal-assets/eko-okur-logo.png")])
