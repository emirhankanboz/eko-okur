# Eko Okur — Ürün Şartnamesi

Tüm sayısal kurallar sunucuda `functions/src/config.ts` dosyasındadır; uygulamadaki
`app/lib/core/constants.dart` yalnızca gösterim içindir.

## Genel
- Uygulama adı: **Eko Okur** · Flutter paketi `eko_okur` · Android kimliği `com.ekookur.eko_okur`
- Dil: Türkçe · Tema: açık ve koyu tema (DECISIONS.md D-24). Açık: sıcak beyaz `#F7F5F0` zemin, beyaz yüzey,
  antrasit `#1D2321` metin, zümrüt `#1E7A57`. Koyu: kömür `#111413` zemin, `#1A1E1C` yüzey, `#4DBB8A` zümrüt.
  Anlamsal vurgular: amber (XP/ödül), mercan (seri), mavi (bilgi/çevre verisi). Tercih kalıcı; ilk açılışta sistem teması.
- Alt navigasyon (5 sekme): Ana Sayfa · Kitaplar · Oyun · Market · Profil
- Ana sayfa üstü: avatar, "Hoş geldin, Ad", kullanıcının seçtiği rol, güneş/ay tema butonu; XP, Çevre Etkim,
  görev ve haftalık sıralama özetleri. Çevre faaliyetleri + karbon tek **Çevre Etkim** ekranında.
- Dönemler `Europe/Istanbul` saatine göre: gün gece yarısı, hafta pazartesi gece yarısı (ISO hafta).

## Kullanıcı
- E-posta/şifre kayıt, giriş/çıkış, şifre sıfırlama, e-posta doğrulama
- Benzersiz kullanıcı adı (3–20, `a-z 0-9 _`), görünen ad, profil düzenleme
- KVKK aydınlatma onayı (zorunlu) ve açık rıza (isteğe bağlı) ayrı kaydedilir, sürümlüdür
- Hesap silme (son 5 dk içinde yeniden kimlik doğrulama gerekir)
- Roller: kullanıcı, yönetici (`admin` custom claim)

## XP
- **Harcanabilir XP**: markette azalır, reddedilen talepte iade edilir.
- **Toplam kazanılmış XP**: yalnızca artar; tüm zamanlar sıralaması.
- **Haftalık XP**: o ISO haftasında kazanılan toplam; haftalık sıralama.
- Her XP hareketi `users/{uid}/ledger` kaydı oluşturur. XP yalnızca Cloud Functions ile değişir.
- Tekrar gönderim koruması: istemci her işlem için `requestId` üretir; aynı istek tekrar gelirse
  kayıtlı sonuç döner. Oturum tabanlı işlemlerde (yarışma, oyun) oturum durumu korur.

### Günlük kategori sınırları
| Kategori | Sınır |
|---|---|
| Kitap | 100 |
| Çevre | 100 (fiilen en çok 55) |
| Yarışma | 100 |
| Oyun | 100 |
| Görev | sınırsız (görev başına dönemde 1 kez) |

## Kitaplar
- Form: kitap adı, yazar, toplam sayfa (1–5000), değerlendirme (50–2000 karakter)
- XP: 0–29 → 0 · 30–99 → 20 · 100–199 → 40 · 200+ → 60
- Aynı kitap+yazar (büyük/küçük harf, Türkçe karakter, boşluk duyarsız) ikinci kez XP vermez,
  görev/rozete sayılmaz; kayıt yine eklenir.
- Sınır doluysa kitap eklenir, XP verilmez. <30 sayfa görev ve Kitap Kurdu'na sayılmaz.
- Suistimal sınırı: günde en fazla 10 kitap kaydı (silmek bu sayacı azaltmaz).
- Kullanıcı kendi kitabının adını, yazarını, sayfa sayısını ve değerlendirmesini düzenleyebilir
  (aynı doğrulama kuralları). Düzenleme XP vermez/almaz, görev ve rozet ilerlemesini değiştirmez.
- Kullanıcı kendi kitabını onay penceresiyle silebilir (soft delete; listede görünmez).
  Kazanılmış XP, rozet ve görev ilerlemesi korunur; aynı kitap yeniden eklenirse XP verilmez.
- "Toplam kitap" = silinmemiş kitaplar; "Uygun kitap" = silinmemiş ve ≥30 sayfa (düzenlemede yeniden hesaplanır).
  Rozet/görev ilerlemesi (tarihsel) bunlardan ayrıdır ve azalmaz (D-21).

## Görevler
| Tür | Görev | XP |
|---|---|---|
| Günlük | Günün ilk açılışı | 5 |
| Günlük | Bir bilgi yarışması tamamla | 10 |
| Günlük | Bir çevre faaliyeti kaydet | 10 |
| Haftalık | 2 uygun kitap bitir | 30 |
| Haftalık | 5 farklı gün uygulamayı kullan | 20 |
| Haftalık | 3 çevre faaliyeti | 25 |

## Çevre faaliyetleri
| Faaliyet | XP | Mesafe |
|---|---|---|
| Yürüyüş / Bisiklet / Toplu taşıma (otobüs, metro, tramvay) | 10 | 1–30 km |
| Geri dönüşüm | 10 | – |
| Su / Elektrik tasarrufu, poşet kullanmama | 5 | – |

- Her tür günde 1 kez kaydedilir. Tahmini CO₂e = (araba − seçilen ulaşım) × km, katsayılar
  `config/emissionFactors` (kaynak + sürüm ile). Ulaşım dışı faaliyetler için tahmin gösterilmez.

## Bilgi yarışması
- Kategoriler: Çevre ve sürdürülebilirlik, Kitaplar ve edebiyat, Genel kültür
- 10 soru × 4 seçenek, doğru +5 XP. Günlük sınır 100.
- Doğru cevaplar istemciye gönderilmez; sunucuda puanlanır; oturum 30 dk geçerli, tek kez puanlanır.
- Tekrar azaltma: kullanıcı başına kategori bazlı son 300 görülen soru hatırlanır.

## Atık Avcısı
- 60 sn, sürükle-bırak, 4 kutu (Plastik/Metal, Kâğıt, Cam, Organik), doğru +5 puan, yanlış 0.
- Atık dizisi ve başlangıç zamanı sunucuda; puan sunucuda bırakma olaylarından hesaplanır.
- XP dönüşümü: DECISIONS.md D-07. Günlük oyun XP sınırı 100.

## Arkadaşlık ve liderlik
- Kullanıcı adıyla arama, istek gönder/kabul/ret/geri çek, arkadaştan çıkar.
- Kendine ve yinelenen istek engellenir; karşılıklı istek otomatik kabul edilir.
- Sıralamalar: Arkadaşlar / Genel × Haftalık / Tüm zamanlar. Market harcaması sıralamayı etkilemez.

## Rozetler (XP vermez)
| Rozet | Koşul |
|---|---|
| Kitap Kurdu | 10 uygun kitap |
| Doğa Dostu | 20 çevre faaliyeti |
| Bilgi Ustası | 100 doğru cevap |
| Geri Dönüşüm Kahramanı | 500 toplam oyun puanı |
| İstikrarlı Okur | 7 günlük giriş serisi (en iyi seri) |

Sınır dolsa bile geçerli etkinlikler rozet ilerlemesine sayılır. Bir gün kaçırılırsa seri 1'den başlar.

Kazanılan rozet, rozet detay ekranında paylaşım kartıyla (rozet adı, simge, görünen ad, kazanılma
tarihi, başarı mesajı, Eko Okur markası) önizlenir, paylaşılır veya PNG olarak kaydedilir. Kazanılmamış
rozet paylaşılamaz.

## Kütüphaneler (en yakın 3)
- "Yakınımdaki Kütüphaneler" → konum izni → en yakın 3 gerçek kütüphane (mesafeye göre; daha azsa
  yalnızca bulunanlar) → kart (ad, yaklaşık uzaklık, adres) → "Yol Tarifi Al". İzin yoksa elle semt/adres araması.
- OpenStreetMap karoları + Overpass API (`amenity=library`, 3/10/25 km kademeli). Konum yalnızca istek anında,
  ~1 km'ye yuvarlanarak Overpass'a gönderilir; sunucumuzda saklanmaz. Yol tarifi telefonun harita
  uygulamasıyla. XP verilmez.

## Market
| Ödül | Varsayılan fiyat |
|---|---|
| Bez Çanta | 5.000 XP |
| Fidan Dikme | 10.000 XP |
| Sokak Hayvanlarına Mama | 15.000 XP |

- Talep anında XP düşer, stok azalır, talep oluşur (tek transaction).
- Durumlar: Bekliyor → Tamamlandı / Reddedildi (ret = otomatik XP + stok iadesi, yalnızca bir kez).
- Hesap silinirse bekleyen talepler "İptal" olur.
- Suistimal kontrolleri: doğrulanmış e-posta, ≥3 günlük hesap, en çok 2 bekleyen talep, aynı ödülden 1 bekleyen talep.
- Bez çanta için adres alınmaz; yönetici hesap e-postasından iletişime geçer.
- Sipariş paylaşım kartı: Beklemede → "Ödül talebimi oluşturdum" (fidan dikilmiş gibi gösterilmez),
  Tamamlandı → "Ödüle katkı sağladım", Reddedildi/İptal → paylaşılamaz.
- Her sipariş için yönetici panelinde tek bir bildirim oluşur (e-posta gönderilmez).

## Yönetici paneli
Bildirim Merkezi (zil, okunmamış sayısı, yönetici bazında okundu/okunmadı, sipariş detayına geçiş) ·
özet istatistikler · kullanıcı listesi · gerekçeli ve denetim kayıtlı e-posta erişimi ·
yönetici atama · soru ekle/düzenle/sil/yayınla · ödül fiyat/aktiflik/stok · talepleri
sonuçlandırma, not, kanıt dosyası · emisyon katsayıları · denetim kaydı.
