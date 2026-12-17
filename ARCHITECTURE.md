# Eko Okur — Mimari

```
 ┌────────────────────┐        ┌────────────────────┐
 │ Flutter app (app/) │        │ Flutter Web (admin)│
 │ Android / iOS / Web│        │  yönetici paneli   │
 └───┬───────────┬────┘        └───┬────────────┬───┘
     │ okuma     │ callable        │ okuma/yazma│ callable
     ▼           ▼                 ▼ (kurallı)  ▼
 ┌─────────┐  ┌──────────────────────────────────────┐
 │Firestore│◄─┤ Cloud Functions (europe-west3, TS)   │
 │  rules  │  │ XP, görev, rozet, yarışma, oyun,     │
 └─────────┘  │ arkadaşlık, market, admin, silme     │
 ┌─────────┐  └──────────────────────────────────────┘
 │  Auth   │  custom claim admin=true
 └─────────┘
 ┌─────────┐  claimProofs/{claimId}/* (yalnızca yönetici)
 │ Storage │
 └─────────┘
 Harita: app ──► tile.openstreetmap.org (karo) + overpass-api.de (kütüphane verisi)
```

## Temel ilke
İstemci **yalnızca okur**. XP, görev, rozet, arkadaşlık, talep gibi durum değiştiren her işlem
callable Cloud Function ile yapılır (Admin SDK kuralları atlar). Firestore kuralları istemcinin
bu koleksiyonlara yazmasını tamamen kapatır. Yönetici yalnızca `quizQuestions`, `rewards` ve
`config` belgelerini doğrudan (kural doğrulamalı) düzenler.

## Klasörler
```
functions/src/
  config.ts            iş kuralları ve sabitler (tek doğruluk kaynağı)
  lib/time.ts          Europe/Istanbul gün/ISO hafta anahtarları
  lib/rules.ts         saf kurallar (sınır, seri, rozet, görev, karbon, oyun puanlama) — birim testli
  lib/userTx.ts        UserTx: transaction içinde XP/görev/rozet bağlamı + idempotency
  lib/http.ts          callable sarmalayıcı, yetki ve doğrulama yardımcıları
  lib/notifications.ts yönetici bildirimi (talep kimliğiyle tek bildirim)
  callable/*.ts        account, books (add/update/delete), eco, quiz, game, friends, market, admin (+ bildirimler)
functions/scripts/     seed (soru/ödül/katsayı), set-admin
functions/test/        unit (node:test), integration (emulator + rules)
app/lib/
  core/                env, firebase_init, theme (EkoPalette, AppTheme, ThemeController), constants, api, periods, widgets
  services/            session (oturum + günlük giriş), repo (Firestore okuma sorguları)
  features/            auth, shell, home, books, quests, eco (Çevre Etkim), game, quiz, social, badges, map (en yakın 3 kütüphane), market, profile, share (paylaşım kartları)
admin/lib/             core, main (giriş + yetki kapısı + bildirim zili), pages/* (notifications: Bildirim Merkezi, claims: sipariş detayı)
```

## Veri modeli (Firestore)
| Yol | İçerik | İstemci erişimi |
|---|---|---|
| `users/{uid}` | username, displayName, userRole, spendableXp, totalXp, counters{books, eligibleBooks, …} (TARİHSEL, yalnızca artar), bookStats{active, activeEligible} (GÜNCEL kitaplık), co2eKgTotal, streak{current,best,lastDayKey}, badges[], badgeEarnedAt{rozet: zaman}, consents{…}, createdAt | sahibi + yönetici okur |
| `users/{uid}/periods/d_YYYY-MM-DD` | xp{book,eco,quiz,game,quest}, quests{open,quiz,eco}, opened, quizCompleted, ecoCount, ecoTypes[], bookCount | sahibi okur |
| `users/{uid}/periods/w_YYYY-Www` | xp, quests{books,activeDays,eco}, eligibleBooks, activeDays[], ecoCount | sahibi okur |
| `users/{uid}/ledger/{id}` | amount, category, reason, sourceId, affectsTotal, dayKey, weekKey | sahibi okur |
| `users/{uid}/books/{id}` · `bookKeys/{key}` | kitap kayıtları (`deleted`, `deletedAt`, `editCount`, `originalKey`) · kalıcı XP/tekrar anahtarı (`source: add/edit`) | sahibi okur; değişiklik yalnızca `addBook/updateBook/deleteBook` |
| `users/{uid}/activities/{id}` | type, distanceKm, transitMode, co2eKgEstimate, factorsVersion, xpAwarded | sahibi okur |
| `users/{uid}/friends/{friendUid}` | username, displayName, since | sahibi okur |
| `users/{uid}/requests/{requestId}` | idempotency sonucu, expireAt (TTL) | kapalı |
| `users/{uid}/quizSeen/{category}` | son görülen soru kimlikleri | kapalı |
| `publicProfiles/{uid}` | username, usernameLower, displayName, totalXp, weekKey, weeklyXp, badges, streak | girişli herkes okur |
| `usernames/{username}` | uid (benzersizlik) | kapalı |
| `friendRequests/{from_to}` | from, to, adlar, status | taraflar okur |
| `quizQuestions/{id}` | text, options[4], correctIndex, category, published, explanation | yalnızca yönetici |
| `quizSessions/{id}` · `gameSessions/{id}` | sunucu oturumları | kapalı |
| `rewards/{id}` | name, description, priceXp, active, stock, icon, order | okur; yönetici yazar |
| `rewardClaims/{id}` | uid, username, rewardId, rewardName, rewardIcon, priceXp, status, refunded, adminNote, proofPath | sahibi + yönetici okur |
| `adminNotifications/{claimId}` | type, claimId, username, rewardName, priceXp, claimStatus, readBy{adminUid: zaman}, createdAt | yalnızca yönetici okur; yazma yalnızca Functions |
| `config/emissionFactors` | katsayılar, kaynak, sürüm | okur; yönetici yazar |
| `adminAudit/{id}` | yönetici işlemleri (e-posta erişimi dahil) | yönetici okur |

## XP akışı (örnek: kitap ekleme)
1. İstemci `addBook({requestId, title, author, pages, review})` çağırır.
2. Transaction: `requests/{requestId}` var mı? → varsa kayıtlı sonucu döndür.
3. `UserTx.load()` kullanıcı + günlük + haftalık belgeleri okur; `bookKeys/{key}` okunur.
4. Bellekte: XP tablosu → `applyCap` (günlük 100) → harcanabilir/toplam/haftalık artar;
   sayaçlar; `settleQuests()` tamamlanmış görevleri bir kez öder; `refreshBadges()`.
5. Yazmalar: kitap, bookKey, kullanıcı, dönem belgeleri, publicProfile, ledger, request kaydı.

Tüm XP işlemleri aynı kalıbı kullanır, bu yüzden tutarlılık tek bir sınıfta (`UserTx`) toplanır.

## Ortamlar
| | Emulator (geliştirme) | Canlı |
|---|---|---|
| Proje | `demo-eko-okur` (gerçek olmayan) | `flutterfire configure` ile seçilen proje |
| Uygulama | `--dart-define=USE_EMULATOR=true` | ek parametre yok |
| Firebase yapılandırması | koddaki demo seçenekleri | `lib/firebase_options.dart` (flutterfire üretir) |
| Veri | `emulator-data/` (git dışı) | Firestore |

## Güvenlik özeti
- Firestore/Storage kuralları (`firestore.rules`, `storage.rules`) + kural testleri
- Yönetici yetkisi: custom claim; arayüz + kurallar + her admin fonksiyonunda `requireAdmin`
- Sunucu tarafı XP; transaction; idempotency; oturum doğrulama (yarışma/oyun)
- Yarışma cevapları istemciye kapalı koleksiyonda; yalnızca gönderimden sonra döner
- Oyun: sunucu zamanlı oturum, en erken/en geç gönderim, atık doğma zamanı, tekrar, insanüstü hız kontrolleri
- Market: e-posta doğrulama, hesap yaşı, bekleyen talep sınırları; iade bir kez (`refunded` bayrağı)
- Hesap silme: yeniden kimlik doğrulama, talepleri iptal/anonimleştirme, tüm alt koleksiyonların silinmesi
- E-posta adresleri Firestore'da tutulmaz; yönetici erişimi gerekçeli ve denetim kayıtlı

## Sipariş → yönetici bildirimi
1. `redeemReward` transaction: bakiye kontrolü → XP düşer → stok azalır → `rewardClaims` (pending)
   → `adminNotifications/{claimId}` → idempotency kaydı. Hepsi ya birlikte yazılır ya hiç.
2. Panel `adminNotifications` koleksiyonunu gerçek zamanlı dinler; zil okunmamış sayısını
   (`readBy` içinde kendi uid'si olmayanlar) gösterir. Panel açılışında `adminSyncNotifications`
   eksik bildirimleri onarır.
3. Bildirime tıklayınca `adminMarkNotifications` ile okundu yapılır ve sipariş detayı açılır;
   `adminUpdateClaim` talep ve bildirim durumunu birlikte günceller (ret → tek seferlik XP/stok iadesi).

## Tema mimarisi (mobil)
`ThemeController` (shared_preferences) → `MaterialApp(theme, darkTheme, themeMode)` →
`EkoThemeScope` etkin paleti `AppColors`'a uygular ve tema değişince ağacı yeniden çizer.
Paylaşım kartları temadan bağımsız kendi renklerini kullanır.
