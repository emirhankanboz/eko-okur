# Eko Okur — Teknik Kararlar

### D-01 · Tüm durum değişiklikleri callable Cloud Functions ile
İstemci Firestore'a XP/görev/talep yazamaz. Böylece iş kuralları tek yerde (sunucu) çalışır,
istemci değiştirilse bile XP üretilemez. Bedeli: her işlem bir fonksiyon çağrısıdır (birkaç yüz ms).

### D-02 · `UserTx` transaction bağlamı
Kullanıcı, günlük ve haftalık dönem belgeleri tek transaction'da okunur, değişiklikler bellekte
yapılır, sonda yazılır. Görev ödülleri ve rozetler her XP işleminin sonunda aynı yerde
değerlendirilir. Firestore'un "önce oku, sonra yaz" kuralına uyar ve yarış koşullarını önler.

### D-03 · Dönem anahtarları, zamanlanmış görev yok
Günlük/haftalık durum `periods/d_YYYY-MM-DD` ve `periods/w_YYYY-Www` belgelerinde tutulur.
Yeni gün/hafta yeni belge demektir; sıfırlama için cron gerekmez. Anahtarlar `Intl` ile
`Europe/Istanbul` saatinde, ISO-8601 haftası (pazartesi başlangıç) olarak hesaplanır.

### D-04 · Haftalık sıralama `publicProfiles.weekKey + weeklyXp`
Her XP işleminde güncel hafta anahtarı ve o haftanın XP'si herkese açık profile yazılır.
Haftalık sorgu `where(weekKey == bu hafta).orderBy(weeklyXp desc)`; geçen haftadan kalanlar
otomatik olarak dışarıda kalır. Arkadaş sıralaması istemcide (en çok 30'luk `whereIn` parçaları).

### D-05 · Idempotency: istemci `requestId` + `users/{uid}/requests`
Kitap, çevre faaliyeti ve market işlemlerinde aynı `requestId` ikinci kez gelirse ilk sonucun
aynısı döner. Bu kayıtlar `expireAt` alanı taşır; Firestore TTL politikası (konsoldan, ücretsiz)
eklenirse 30 gün sonra kendiliğinden silinir. Yarışma ve oyunda oturum belgesinin durumu
(`active → completed/rejected`) aynı korumayı sağlar.

### D-06 · Yarışma: cevaplar oturumda saklanır
`startQuiz` soruları seçer ve doğru cevap indekslerini sunucudaki `quizSessions` belgesine
kopyalar; istemciye yalnızca metin+seçenek gider. `quizQuestions` normal kullanıcılara kapalıdır.
Tekrar azaltmak için kategori başına son 300 görülen soru tutulur; önce görülmemişler seçilir.

### D-07 · Atık Avcısı puan → XP dönüşümü
- Oyun puanı: doğru atık başına 5 puan (sunucuda yeniden hesaplanır).
- XP = doğru atık sayısı (yani 5 puan = 1 XP), **oyun başına en çok 40 XP**.
- İsabet oranı %60'ın altındaysa XP yarıya iner (rastgele sürüklemeyi caydırır).
- Günlük oyun XP sınırı 100 → günde ~3 iyi oyun.
Gerekçe: 60 sn'de ~66 atık doğar; gerçekçi iyi bir oyun 25–40 doğru atık yapar (25–40 XP),
bu da bir kitabın (20–60 XP) ve bir yarışmanın (≤50 XP) ödülüyle dengelidir.
Oyun puanı (rozet için) XP sınırından bağımsız olarak her geçerli oyunda birikir.

### D-08 · Oyun hile önleme
Atık dizisi ve başlangıç zamanı sunucuda üretilir. Gönderimde: oturum ≥55 sn önce başlamış ve
≤10 dk içinde olmalı; her bırakma 0–60,5 sn aralığında, atığın doğma zamanından sonra, aynı atık
bir kez, iki bırakma arası ≥250 ms olmalı; en geç bırakma zamanı sunucunun geçen süresini aşamaz.
İstemcinin gönderdiği skor yok sayılır. (Tam güvenlik için ileride App Check önerilir.)

### D-09 · Çevre faaliyetleri günde tür başına bir kez
"Her faaliyet türünden günde bir kez XP" kuralı, faaliyet kaydının da günde bir kez yapılmasıyla
uygulanır. Bu, rozet ve haftalık görevin sahte kayıtlarla şişirilmesini engeller. Sonuç olarak
mevcut faaliyetlerle günlük çevre XP'si en çok 55'tir; 100 sınırı kodda yine uygulanır.

### D-10 · Karbon katsayıları yapılandırılabilir ve kaynaklı
Varsayılanlar UK DESNZ 2024 dönüşüm faktörlerinden yaklaşık değerlerdir (araba 0,166; otobüs 0,102;
metro 0,028; tramvay 0,029 kg CO₂e/yolcu-km). `config/emissionFactors` belgesinde kaynak ve
sürümle saklanır, yöneticiden değiştirilebilir; her faaliyete kullanılan sürüm yazılır.
Uygulamada "tahmini" olarak gösterilir. Ulaşım dışı faaliyetler için sayı uydurulmaz.
**Yayından önce güncel tablo ile doğrulanmalıdır.**

### D-11 · Harita: OpenStreetMap + Overpass
Ücretsiz, anahtar gerektirmez. Kullanım politikalarına uyum: tanımlayıcı User-Agent
(`com.ekookur.eko_okur`), istemci önbelleği (15 dk), yalnızca kullanıcı isteğiyle sorgu, ODbL atfı.
Gizlilik: konum ~1 km'ye yuvarlanarak gönderilir, sunucumuzda tutulmaz.
Not: `tile.openstreetmap.org` yoğun ticari kullanım için uygun değildir; kullanıcı sayısı
büyürse ücretli/ücretsiz kotası olan bir karo sağlayıcıya (ör. MapTiler, Stadia) geçilmelidir.

### D-12 · E-posta Firestore'da tutulmaz
E-posta yalnızca Firebase Auth'ta. Yönetici, bez çanta teslimatı için `adminGetUserEmail`
ile gerekçe girerek erişir; her erişim `adminAudit`'e yazılır (veri minimizasyonu, KVKK).

### D-13 · KVKK: aydınlatma ≠ açık rıza
Aydınlatma metninin okunduğu kayıt için zorunlu onaydır (hukuki sebep: sözleşme, meşru menfaat).
Açık rıza yalnızca isteğe bağlı bilgilendirme e-postaları içindir ve profilden geri alınabilir.
Her ikisi sürüm ve zamanla kaydedilir. Metinler şablondur; köşeli parantezli alanlar
doldurulmalı ve yayından önce hukuki inceleme yapılmalıdır. Firebase sunucuları AB'de
olduğundan yurt dışına aktarım (KVKK m.9) için standart sözleşme süreci değerlendirilmelidir.

### D-14 · Market suistimal kontrolleri
Doğrulanmış e-posta, ≥3 günlük hesap, kullanıcı başına ≤2 bekleyen talep, ödül başına ≤1 bekleyen
talep, stok/kapasite. Ret iadesi `refunded` bayrağıyla bir kez yapılır; yalnızca `pending`
talepler sonuçlandırılabilir. Değerler `config.ts` → `MARKET` içinde.

### D-15 · Hesap silme
Son 5 dakikada yeniden giriş zorunlu. Bekleyen talepler iptal edilir ve stok iade edilir;
tüm talepler `uid=null`, `username='silinmiş kullanıcı'` olarak anonimleştirilip muhasebe için
saklanır. Arkadaşlık kayıtları (karşı tarafta da), istekler, oturumlar, profil ve tüm alt
koleksiyonlar (`recursiveDelete`) silinir; en son Auth hesabı silinir.

### D-16 · Durum yönetimi: Provider + StreamBuilder
Kod üretimi (build_runner) gerektirmeyen, başlangıç seviyesinde anlaşılır bir yapı.
Tek global durum `AppSession`; ekranlar Firestore akışlarını doğrudan dinler.

### D-17 · Bölge `europe-west3` (Frankfurt) — 2026-11-16'da güncellendi
İlk karar `europe-west1` idi. Gerçek projenin (`your-firebase-project-id`) Firestore veritabanı zaten
`europe-west3` bölgesinde oluşturulmuştu ve korunuyor (konum sonradan değiştirilemez). Her callable
transaction içinde Firestore'a birden çok kez gidip geldiği için Cloud Functions da ilk deploy'dan
ÖNCE aynı bölgeye (`europe-west3`) taşındı: bölgeler arası gecikme ve trafik ücreti oluşmaz.
Bölge üç yerde tanımlı ve birim testiyle (`functions/test/unit/config-consistency.test.ts`) eşit
tutuluyor: `functions/src/config.ts` `REGION`, `app/lib/core/env.dart` `functionsRegion`,
`admin/lib/core.dart` `region`. Not: `europe-west3` Cloud Run/Functions fiyatlandırmasında
2. kademededir (birim fiyat biraz yüksek; bu ölçekte ihmal edilebilir).

### D-18 · Platform klasörleri script ile üretilir
`android/`, `ios/`, `web/` klasörleri Flutter sürümüne bağlı Gradle/Xcode dosyaları içerir.
Elle yazılmak yerine kullanıcının Flutter sürümüyle `flutter create` ile üretilir ve
`scripts/setup.ps1` gerekli izinleri/ayarları ekler. Bu, sürüm uyumsuzluğu riskini ortadan kaldırır.

### D-19 · Rozet "Paylaş"
Ek paket bağımlılığı olmaması için paylaşım metni panoya kopyalanır. İstenirse `share_plus`
paketiyle sistem paylaşım menüsüne geçilebilir.

### D-20 · Kitap düzenleme/silme ve kalıcı XP geçmişi
- `updateBook` ve `deleteBook` callable fonksiyonları; istemci kitap belgelerine yine yazamaz.
  Yol `users/{auth.uid}/books/{id}` olduğundan başka kullanıcının kitabı bulunamaz (`not-found`).
- **Düzenleme XP'siz:** `xpAwarded`, `eligible`, `duplicate` ilk eklemedeki değerleriyle donar.
  Sayfa sayısını artırmak XP, görev veya rozet ilerlemesi vermez; sayaçlar, dönem belgeleri ve
  ledger'a dokunulmaz. Ad/yazar değişirse yeni anahtar da `bookKeys`'e (`source: 'edit'`,
  `xpAwarded: false`) yazılır; böylece düzenlenmiş adla yeniden ekleyerek XP alınamaz.
  İlk anahtar `originalKey` olarak saklanır.
- **Soft delete:** kitap `deleted: true, deletedAt` ile işaretlenir, listede gösterilmez,
  düzenlenemez. Kazanılmış XP, ledger, rozetler, `counters.eligibleBooks` (rozet ilerlemesi),
  haftalık görev ilerlemesi ve günlük kitap kaydı sayacı (`bookCount`, 10/gün suistimal sınırı)
  değişmez. Yalnızca gösterim sayacı `counters.books` (aktif kitap sayısı) 1 azalır; ikinci
  silme isteği idempotenttir.
- **`bookKeys` kalıcıdır:** silme veya düzenleme bu kayıtları asla kaldırmaz; aynı kitap
  (normalize edilmiş ad+yazar: Türkçe büyük/küçük harf, aksan, noktalama ve boşluk duyarsız)
  yeniden eklenirse `duplicate` olur, XP vermez ve görev/rozete sayılmaz. Bu kayıtlar yalnızca
  hesap silindiğinde (D-15) kaldırılır.
- Gerekçe: rozet ve görevler "kazanılmış" ilerlemeyi gösterir; geri almak, silme sonrası yeniden
  eklemenin artık sayılmaması nedeniyle kalıcı kayba ve tutarsızlığa yol açardı.

### D-21 · Güncel kitaplık ≠ tarihsel başarı ≠ XP kaydı
Önceki sürümde kitap silinince "Toplam kitap" azalıyor, "Uygun kitap" azalmıyordu. Üç kavram ayrıldı:
- **Güncel kitaplık** `users.bookStats {active, activeEligible}`: yalnızca silinmemiş kitaplar;
  `activeEligible` = silinmemiş **ve** ≥30 sayfa. Ekleme/silme/düzenlemede `applyBookChange` ile
  güncellenir; düzenlemede sayfa sayısı 30 eşiğini geçerse uygunluk yeniden hesaplanır.
  Kitaplar ekranındaki "Toplam kitap / Uygun kitap" bu değerlerdir.
- **Tarihsel başarı** `users.counters.books / eligibleBooks`: yalnızca artar; rozet (Kitap Kurdu)
  ve haftalık görev ilerlemesidir. Silme/düzenleme bunları değiştirmez → kazanılmış rozet ve
  tamamlanmış görev geçmişi bozulmaz. Arayüzde "Kitap Kurdu x/10" olarak ayrıca gösterilir.
- **XP kaydı** `bookKeys` + `ledger`: kalıcı (D-20).
Eski hesaplarda `bookStats` yoksa ilk kitap işleminde kullanıcının kitapları transaction içinde
okunup bir kez yeniden hesaplanır; önceki sürümün azalttığı `counters.books` de toplam eklenen
kitap sayısına onarılır. Silinip yeniden eklenen kitap güncel kitaplığa yeniden sayılır ama XP,
görev ve rozet ilerlemesi vermez.

### D-22 · Yönetici Bildirim Merkezi (e-posta yok)
Otomatik e-posta/SMTP/push yerine panelde Firestore tabanlı bildirim merkezi:
- `adminNotifications/{claimId}`: belge kimliği = talep kimliği → bir talep için tek bildirim.
- Bildirim, `redeemReward` transaction'ında talep ile **birlikte** yazılır: biri varsa diğeri de
  vardır. Ek güvence olarak `adminSyncNotifications` (panel açılışında) bekleyen ama bildirimi
  olmayan talepleri onarır (eski kayıtlar dahil); kimlik sabit olduğundan mükerrer üretmez.
- Talep sonuçlandığında (`adminUpdateClaim`) bildirimdeki `claimStatus` aynı transaction'da güncellenir.
- Okundu bilgisi yönetici bazında `readBy.{adminUid}`; yalnızca `adminMarkNotifications`
  (sunucuda `requireAdmin`) yazar. Kurallar: okuma yalnızca `admin` claim'li kullanıcılar, yazma kapalı.
- Hesap silindiğinde bildirimdeki kullanıcı bilgisi de anonimleştirilir.

### D-23 · Paylaşım kartları cihazda üretilir
Rozet ve market kartları ortak `ShareCard` (360×450 mantıksal, 3x → 1080×1350 PNG, 4:5) ile
Flutter içinde çizilir (`RepaintBoundary.toImage`); ücretli görsel API'si yok. Kart, cihaz
temasından bağımsız kendi renk kompozisyonunu kullanır. Paylaşım `share_plus` (Android/iOS yerel
menü; Web'de Web Share API, desteklenmezse indirme), PNG kaydetme `gal` (galeri) / Web'de indirme.
Kazanılmamış rozet ve reddedilen/iptal edilen talep için kart üretilmez; bekleyen fidan talebi
"talep oluşturdum" olarak yazılır, dikilmiş gibi gösterilmez. Rozet kazanılma tarihi bu sürümden
itibaren `users.badgeEarnedAt.{rozet}` alanına yazılır; daha önce kazanılanlarda tarih gösterilmez.
Talep belgesine `rewardIcon` eklendi (karttaki görsel için).

### D-24 · Tasarım sistemi ve açık/koyu tema
- Merkezi `EkoPalette` (açık: sıcak beyaz zemin, antrasit metin, ölçülü zümrüt; koyu: kömür zemin,
  katmanlı yüzeyler) + `AppTheme.build` → `ThemeData`/`ColorScheme`. Renklerin anlamsal görevleri
  var: zümrüt=eylem/başarı, amber=XP/ödül/rozet, mercan=seri, mavi=bilgi/harita/çevre verisi.
- `AppColors` artık etkin paletten okunan getter'lardır; `EkoThemeScope` tema değişince ağacı
  durumu koruyarak yeniden çizer (uygulamayı yeniden başlatmak gerekmez).
- Tercih `shared_preferences` ile kalıcıdır; ilk açılışta sistem teması, elle seçim önceliklidir.
  Ana sayfada güneş/ay butonu, Profil > Görünüm'de Sistem/Açık/Koyu seçimi.
- Yeni bağımlılıklar yalnızca zorunlu olanlar: `shared_preferences` (tema), `share_plus`
  (paylaşım), `gal` (galeriye kaydetme), `web` (Web'de PNG indirme; zaten dolaylı bağımlılıktı).
- Yönetici paneli aynı marka paletini açık temada kullanır (koyu kenar menüsü).

### D-25 · Navigasyon sadeleştirme
Beş sekme korunur. "Çevre Faaliyetlerim", "Karbon Tasarrufum" ve çevresel etki bilgisi tek
**Çevre Etkim** ekranında (Bugün / Geçmiş) toplandı; ana sayfada özet kartı vardır. Ana sayfadaki
ikinci "Arkadaşlar" girişi ve profildeki tekrar eden "Çevre" ve "Liderlik" girişleri kaldırıldı
(Liderlik ana sayfadan, Arkadaşlar profilden erişilir). Harita yerine "Kütüphaneler" keşif ekranı.

### D-26 · En yakın 3 kütüphane
OpenStreetMap Overpass (`amenity=library`; kitapçı/kafe hariç) ile 3 km → 10 km → 25 km
yarıçaplarıyla en az 3 sonuç bulunana kadar (en fazla 3 sorgu) aranır, mesafe cihazda gerçek
konumla hesaplanıp ilk 3 gösterilir; daha azsa yalnızca bulunanlar. Sorguya konum ~1 km'ye
yuvarlanarak gider; Firebase'e kaydedilmez. Konum izni yoksa Nominatim ile elle semt/adres araması
(yalnızca kullanıcı "Ara"ya basınca, ≥1,1 sn aralıkla). Yol tarifi: iOS Apple Haritalar, Android ve
Web Google Haritalar rota bağlantısı (Android'de açılamazsa `geo:`). Atıf ekranda gösterilir.

### D-27 · Tema geçişindeki kasmanın gerçek sebebi ve düzeltmesi
`EkoThemeScope` önceki sürümde `StatefulWidget`'tı: tema her değiştiğinde `Element.visitChildren`
ile TÜM widget ağacını (görünmeyen `IndexedStack` sekmeleri dahil) elle `markNeedsBuild()` yapıyor,
bunu da bir `postFrameCallback` ile **bir frame sonra** tetikliyordu — yani her tema değişimi iki
art arda tam yeniden-çizim geçişine yol açıyordu. Chrome'da hissedilen kasmanın sebebi debug modu
DEĞİL, buydu (gerçek koddan kaynaklanan, gereksiz ve geç tetiklenen bir iş).
Bu hack'in var olma sebebi: `HomeShellState._defaultPages`, `MarketScreen` ve `FriendsScreen`'in
sekme içerikleri (`_Rewards`, `_Search`) `const` olarak tanımlıydı; `IndexedStack`/`TabBarView`
bunları oturum boyunca canlı tuttuğundan, üst widget yeniden derlendiğinde Flutter bu widget'ları
Dart'ın sabit değer eşitliği yüzünden **atlıyor** (rebuild etmiyor) ve yeni temayı hiç görmüyorlardı.
Düzeltme: bu widget'lar artık `const` değil (her çağrıda yeni nesne) — Scaffold/AppBar/
`HomeShellState` zaten `Theme.of(context)`'e bağımlı olduğundan (ör. `colorScheme.outline`),
tema değiştiğinde normal Flutter mekanizmasıyla, TEK bir frame'de, yalnızca gerçekten gereken
widget'lar yeniden derlenir. `EkoThemeScope` artık yalnızca `AppColors.use(...)` çağıran durumsuz
bir widget'tır; elle zorlama kaldırıldı.

### D-28 · Arkadaşlık isteği bildirim noktaları
Bekleyen arkadaşlık isteği olduğunda iki yerde küçük kırmızı bir nokta (`NotificationDot`)
görünür: alt navigasyondaki **Profil** ikonunda ve Profil ekranındaki **Arkadaşlar** satırında
(ayrıca Arkadaşlar ekranının "İstekler" sekmesinde de, mevcut sayı göstergesinin yanında). Hepsi
`Repo.incomingRequests(uid)` akışına bağlıdır; istek kabul/reddedilip bekleyen kalmayınca akış
boşalır ve nokta otomatik kaybolur — ayrı bir "okundu" durumu veya yeni koleksiyon eklenmedi.
`HomeShell`, testlerde Firebase gerektirmeden doğrulanabilmesi için isteğe bağlı bir
`showProfileDot` parametresi alır; verilmezse gerçek oturumdan türetilir.

### D-29 · Kütüphane aramasının gerçek sorunu ve düzeltmesi
"Yakınımdaki Kütüphaneler" test sırasında sonuç bulamıyordu. İncelemede iki gerçek kod hatası
tespit edildi (ağ erişimi, API entegrasyonu ve sorgu biçiminin kendisi DOĞRUYDU):
1. `OverpassService.nearest()`'teki yarıçap artırma döngüsü (3 km → 10 km → 25 km) her denemeyi
   BAĞIMLI ele alıyordu: en küçük yarıçapta tek bir ağ/sunucu hatası (zaman aşımı, 429/504, geçici
   kesinti) oluşursa istisna döngüyü kırıp TÜM aramayı iptal ediyor, daha büyük yarıçaplar hiç
   denenmiyordu.
2. Tek bir genel Overpass sunucusu (`overpass-api.de`) kullanılıyordu; bu ücretsiz topluluk
   sunucusu bazı ağlardan/anlardan (yoğunluk, bakım, bazı IP aralıklarının engellenmesi) erişilemez
   olabiliyor ve alternatif yoktu.
Düzeltme: paylaşılan, birim test edilebilir bir yardımcı (`firstSuccess`) eklendi; hem yarıçap
denemeleri hem de üç genel Overpass sunucusu (`overpass-api.de`, `overpass.kumi.systems`,
`overpass.private.coffee`) arasındaki geçiş artık BAĞIMSIZDIR — bir deneme başarısız olursa
bir sonraki otomatik denenir, yalnızca TÜMÜ başarısız olursa hata yukarı iletilir. Arayüzde hem
hata hem de "sonuç bulunamadı" durumunda son denenen eylemi tekrarlayan bir **"Yeniden Dene"**
düğmesi eklendi. Hâlâ gerçek veri dışı (uydurma) kütüphane üretilmez; servis gerçekten
ulaşılamazsa (sandbox ortamındaki testlerde `overpass-api.de` bazı IP aralıklarını 406 ile
reddettiği gözlemlendi) kullanıcıya anlaşılır hata ve yeniden deneme seçeneği sunulur.

### D-30 · Liderlik tablosu ilk üç için paylaşım kartları
Yalnızca kullanıcının KENDİ gerçek, ekranda hesaplanmış sırası 1-3 ise (`ShareContent.
leaderboardRank`, `rank` dışarıdan uydurulamaz) bir paylaşım kartı üretilir; başka bir kullanıcının
kartı oluşturulmaz. Mevcut paylaşım altyapısı (`ShareCard`/`ShareCardData`/`showSharePreview`)
yeniden kullanıldı; tek yeni kavram `ShareStyle.ornament` (0-1) alanıdır — defne yaprağı
sayısı/boyutu, parıltı şiddeti ve madalyon boyutunu ölçekler. 1. sıra **altın** (`ornament: 1`,
en gösterişli: büyük kupa 🏆, güçlü parıltı, dolu defne çelengi), 2. sıra **gümüş**
(`ornament: 0.55`, orta seviye), 3. sıra **bronz** (`ornament: 0.28`, sade/şık). Kartta gerçek
sıra, dönem (Haftalık/Tüm Zamanlar) ve kapsam (Genel/Arkadaşlar) bilgisi ile Eko Okur markası yer
alır; paylaşma/PNG kaydetme mevcut `ShareService`/`showSharePreview` ile aynıdır.

### D-31 · Avatar sistemi: yerel asset + tek `avatarId` alanı, Storage YOK
Avatar görselleri (`avatar_01`…`avatar_20`) Flutter'ın yerel asset'leridir (`app/assets/avatars/`);
Firebase Storage'a YÜKLENMEZ (maliyet ve basitlik — 500 kullanıcı hedefi). Firestore'da yalnızca
`users.avatarId` (string|null) saklanır; sunucu bunu 20 izinli değerle doğrular
(`functions/src/config.ts` → `AVATAR_IDS`, Flutter'daki `kAvatarIds` ile birebir aynı).
Mevcut kullanıcı modelinde avatarla ilgili bir alan YOKTU; ikinci bir alan açılmadı.
- **Tek ortak bileşen:** `UserAvatar` (`core/widgets.dart`, eskiden `home_screen.dart`'taydı,
  taşındı). Geçersiz/boş/eski-hesap `avatarId` için SESSİZCE baş harf rozetine döner, asla
  çökmez; `avatarId` HER YERDE çağıran tarafından (zaten elde olan bir profil belgesinden)
  verilir — bu bileşen kendi başına yeni bir Firestore okuması yapmaz.
- **Kayıt / profil tamamlama:** `AvatarChoiceField` + `showAvatarPickerSheet` (ortak seçim
  arayüzü). Seçim atlanabilir; `completeRegistration`'a `avatarId` isteğe bağlı parametre
  olarak eklendi (`null` ise varsayılan simge).
- **Profil düzenleme:** Avatarın üzerindeki kalem simgesi aynı seçim arayüzünü açar; Onayla
  DERHAL `updateProfile({avatarId})` ile sunucuya yazılır (ad/kullanıcı adı formundan BAĞIMSIZ,
  kendi yükleme/hata durumuna sahip) — yalnızca `avatarId` alanı değişir, diğer tüm kullanıcı
  verisi (XP, rozet, arkadaşlık, market, okuma geçmişi…) dokunulmadan kalır. İptalde veya
  hatada mevcut avatar korunur.
- **Yayılım (güncel + tarihsel karışmasın diye aynı mekanizma displayName'de zaten vardı):**
  `avatarId`, `publicProfiles`e (liderlik tablosu, arkadaş araması) ve arkadaşlık isteği/`friends`
  alt koleksiyonu belgelerine (`fromAvatarId`/`toAvatarId`/`avatarId`) KAYIT ANINDA kopyalanır —
  `displayName`/`username` için zaten var olan AYNI desen (`friends.ts`), yeni bir mimari değil.
  Bu, her avatar gösteriminde yeni bir Firestore sorgusu açmadan (gerekli veri zaten o ekranın
  mevcut sorgusunda gelir) tüm ekranlarda (ana sayfa, profil, arkadaş listesi/istekleri, liderlik)
  avatarı gösterebilmeyi sağlar. Not: `displayName` gibi, bir arkadaşın SONRADAN değiştirdiği
  avatar, zaten var olan bu aynı snapshot deseni nedeniyle arkadaşın `friends` kaydında hemen
  güncellenmez (yalnızca `publicProfiles` güncellenir) — mevcut mimarinin bilinen/kabul edilmiş
  bir özelliği, bu değişiklikle YENİ bir tutarsızlık eklenmedi.
- **Güvenlik:** `firestore.rules` DEĞİŞTİRİLMEDİ — `users/{uid}` zaten `allow write: if false`
  (tüm yazmalar Cloud Functions üzerinden), bu yüzden avatarId için ayrı bir kural gerekmedi;
  doğrulama (20 izinli değer, yalnızca kendi profilini değiştirme) sunucu fonksiyonundadır.

### D-32 · "Beni Hatırla": tek bayrak + soğuk başlangıç kontrolü, kendi token sistemi YOK
Firebase Authentication Android/iOS'ta oturumu HER ZAMAN kalıcı tutar (native SDK kendi güvenli
deposunda saklar); yalnızca bir onay kutusu eklemek bu yüzden yeterli değildir. Çözüm tek bir
yerel tercih (`shared_preferences` → `eko_remember_me`, varsayılan KAPALI) ve TEK bir kontrol
noktasıdır: `RememberMe.enforceAtColdStart()`, `main()`de `runApp`'tan ÖNCE çalışır — tercih
kapalıysa önceki oturumdan kalan Firebase kullanıcısı burada sessizce `signOut()` edilir, HİÇBİR
ekran hiç çizilmeden. Bu yalnızca `main()` yeniden çalıştığında (uygulama gerçekten kapatılıp
açıldığında) devreye girer; kısa süreli arka plana alma/öne getirme (`didChangeAppLifecycleState`)
`main()`'i tetiklemediğinden bu akışa HİÇ girmez — "kısa süreli arka plana alma otomatik çıkışa
neden olmamalı" gereksinimi böylece karşılanır.
Web'de EK OLARAK Firebase'in kendi `setPersistence` (LOCAL/SESSION) API'si de kullanılır (yalnızca
`kIsWeb`; native'de desteklenmez) — tarayıcı sekmesi kapanınca SESSION kalıcılığı zaten oturumu
temizler; soğuk-başlangıç kontrolü bunun üstüne ikinci, platform-bağımsız bir güvence katmanıdır.
Tercih yalnızca BAŞARILI girişten SONRA kaydedilir (başarısız denemeden sonra yanlışlıkla
"hatırlanmış" oturum oluşmaz) ve her `signOut()`ta sıfırlanır. Şifre/token HİÇBİR ZAMAN
`shared_preferences`e yazılmaz; Firebase'in kendi oturum/token yenileme mekanizmasına
dokunulmaz — yalnızca TEK bir `bool` saklanır.

### D-33 · Açılış animasyonu: tek seferlik, geri dönüşsüz, mevcut yönlendirmenin ÖNÜNE eklendi
`SplashScreen`, `scale: 1.0 → 1.05` (`Curves.easeInOut`, ~2,8 sn, `AnimationController.forward()`
— `repeat()`/`reverse()` ÇAĞRILMAZ, bu yüzden tekrar etmez ve küçülmez) ile yalnızca LOGO
katmanını büyütür; arka plan sabit, markaya özel koyu yeşil bir renktir (açık/koyu tema seçiminden
BAĞIMSIZ — aksi hâlde tema değişince logo varlığıyla arka plan arasında renk/doku uyumsuzluğu
oluşurdu). Mevcut `AuthGate` (giriş/profil tamamlama/ana ekran yönlendirmesi) hiç DEĞİŞTİRİLMEDİ;
yalnızca kendi dosyasına taşındı (`features/auth/auth_gate.dart`) ve `SplashScreen` bunun ÖNÜNE
eklendi — animasyon süresi kadar beklenir, oturum kontrolü (`AppSession.authResolved`) daha uzun
sürerse animasyon 1.05'te sabit kalıp altına küçük bir yükleme göstergesi eklenir, daha kısa
sürerse kullanıcı gereksiz yere bekletilmez (animasyon zaten kısa ve tek seferlidir). `SplashScreen`
kök widget olarak yalnızca BİR KEZ oluşturulduğundan ve `AuthGate`'e `pushReplacement` ile geçildiği
için uygulama içi hiçbir geçiş bu ekranı veya animasyonu yeniden tetiklemez.
Açılış görseli (`eko_okur_splash.png`) figür+arka planı TEK karede içeriyordu; bu görsel KORUNDU,
ayrıca figürü temiz biçimde arka plandan ayıran şeffaf bir ikinci asset (`eko_okur_logo_
transparent.png`) üretildi (yerel bir betikle: arka planın R kanalının konumdan bağımsız hep
çok düşük olması kullanılarak, kenarlarda yumuşak geçişli/feather'lı alfa; sonuç açık/koyu/nötr
zeminler üzerinde görsel olarak doğrulandı — siyah çizgi, beyaz hale veya dikdörtgen sınır yok).
