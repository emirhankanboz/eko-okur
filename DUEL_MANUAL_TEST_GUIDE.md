# Düello Sistemi — Manuel Test Rehberi (Firebase Emulator)

Bu rehber, Arkadaşlar Arası Düello Sistemi'ni Firebase Emulator üzerinde İKİ ayrı kullanıcı
hesabıyla adım adım denemeniz içindir. Her adımda hangi ekranda olmanız gerektiği, neye
tıklayacağınız ve görmeniz gereken sonuç açıkça belirtilmiştir.

## Hazırlık

1. Emulator'ı başlatın (proje kökünden):
   ```bash
   npm --prefix functions run serve
   ```
2. Uygulamayı (Flutter) emulator'a bağlı şekilde çalıştırın — normal geliştirme komutunuzla
   (`flutter run`) iki farklı oturum açabileceğiniz şekilde: en pratik yöntem, **web**'de iki
   farklı tarayıcı profili/penceresi (biri normal, biri gizli/incognito) ile aynı anda iki
   hesap açık tutmaktır. İki fiziksel cihaz veya iki simülatör de kullanılabilir.
3. İki yeni test hesabı oluşturun (kayıt ekranından), örneğin **Ayşe** ve **Mehmet**.
   Her ikisi için de bir kullanıcı adı ve görünen ad belirleyin.

## 1. Arkadaş olun

1. **Ayşe** hesabında: Alt menüden **Profil** → **Arkadaşlar** satırına dokunun.
2. **Ara** sekmesine geçin, Mehmet'in kullanıcı adını yazın, listede çıkınca **Ekle**'ye basın.
   → "İstek gönderildi" mesajı görmelisiniz.
3. **Mehmet** hesabında: Profil ikonunun üzerinde küçük kırmızı bir nokta görmelisiniz (bekleyen
   istek bildirimi). Profil → Arkadaşlar → **İstekler** sekmesine girin, Ayşe'nin isteğini
   görün ve ✓ (Kabul et) butonuna basın. → "Artık arkadaşsınız!" mesajı.
4. Her iki hesapta da **Arkadaşlarım** sekmesinde birbirinizi görmelisiniz.

## 2. Düello daveti gönderin

1. **Ayşe** hesabında: Arkadaşlar ekranında **Düellolar** sekmesine geçin.
   → Üstte "Galibiyet / Mağlubiyet / Beraberlik" kutucuklarının hepsi **0** olmalı.
   → Altta "Henüz aktif düellon yok" mesajı.
2. **Yeni Düello Başlat** butonuna basın.
3. Açılan ekranda Mehmet'i listeden seçin (üzerine dokunun, yeşil bir onay işareti çıkar).
4. Bir kategori seçin, örneğin **"Genel Kültür"** çipine dokunun.
5. **"Mehmet'e Düello Gönder"** butonuna basın.
   → **Beklenen sonuç:** Hata almamalısınız (eğer o kategoride hiç soru yoksa — admin panelden
   en az 10 soru eklenmiş olduğundan emin olun — anlaşılır bir Türkçe hata mesajı görürsünüz,
   örn. *"Bu kategoride düello için henüz yeterli soru yok."*). Başarılı olursa doğrudan düello
   oynama ekranına geçersiniz.
6. **Bu ekranda henüz soruları cevaplamayın**, sol üstteki geri tuşuyla çıkın.

## 3. Bildirim kontrolü (Mehmet'te)

1. **Mehmet** hesabında, herhangi bir ekrandayken (düello ekranında olmanıza gerek yok):
   → Alt menüdeki **Profil** ikonunun üzerinde kırmızı bir nokta görmelisiniz.
2. Profil → Arkadaşlar → **Düellolar** sekmesine girin.
   → Sekme başlığının yanında da kırmızı bir nokta olmalı.
   → Listede "Aktif" filtresinde Ayşe'den gelen bir kart görünmeli, durumu **"Seni bekliyor"**.
   → Bu kartın yanında Mehmet için bir **iptal butonu GÖRÜNMEMELİ** (çünkü daveti Ayşe gönderdi).

## 4. Her iki oyuncu farklı zamanlarda başlasın

1. **Mehmet** hesabında: Düello kartına dokunun. → Soru 1/10 ekranı açılır, sağ üstte
   **150 sn**'den geri sayan bir sayaç görünmeli.
2. Mehmet 10 soruyu cevaplasın: her soruda bir şıkka dokunun — şık seçilince kısa bir yüklenme
   dönsün, ardından otomatik olarak sonraki soruya geçilsin (buna "Sonraki" gibi bir buton
   basmanız GEREKMEZ, tıkladığınız an kaydolur).
3. 10. soruyu cevapladıktan sonra: **"Rakip bekleniyor"** ekranına geçmeli, kendi doğru
   sayınızı ("X/10 doğru") görmelisiniz. **Ayşe'nin skoru hiçbir yerde görünmemeli.**
4. Şimdi (birkaç dakika sonra da olabilir) **Ayşe** hesabına geçin, Düellolar sekmesindeki
   aynı kartı açın (artık durumu "Devam ediyor" değil, kartta "Rakip bekleniyor" yerine
   kendi başlangıcını göstermeli — Ayşe henüz başlamadıysa kart "Yanıt bekleniyor" der).
5. Ayşe de kendi 10 sorusunu cevaplasın (farklı şıklar seçerek, bazılarını bilerek yanlış
   işaretleyebilirsiniz ki skor farkı görün).
   → **Önemli kontrol:** Ayşe'ye gelen 10 soru, Mehmet'e gelenle AYNI metin ve AYNI sırada
   olmalı (aynı kategori, aynı 10 soru).

## 5. Sonuç ekranı

1. Ayşe 10. soruyu cevapladığı anda, HEM Ayşe'de HEM Mehmet'in ekranı (eğer o an bekleme
   ekranındaysa) otomatik olarak **sonuç ekranına** geçmeli.
2. Sonuç ekranında görmeniz gerekenler: "Kazandın! 🎉" / "Kaybettin" / "Berabere" başlığı,
   her iki oyuncunun doğru sayısı (X/10) ve tamamlama süresi (sn).
3. Düellolar sekmesine dönüp **"Tamamlanan"** filtresine geçin → bu düello burada görünmeli,
   kartta "Kazandın"/"Kaybettin"/"Berabere" etiketiyle.
4. Üstteki **Galibiyet/Mağlubiyet/Beraberlik** sayılarının ilgili tarafta **1 artmış**
   olduğunu kontrol edin (kazanan tarafta Galibiyet, kaybeden tarafta Mağlubiyet 1 olmalı).

## 6. Uygulamayı kapatıp açma (süre sıfırlanmamalı)

1. Yeni bir düello başlatın (yukarıdaki 2. adım), bir tarafta sadece 2-3 soru cevaplayın,
   sonra uygulamayı tamamen kapatın (web'de sekmeyi kapatıp yeniden açmak yeterli).
2. Yeniden açın, aynı düelloya girin.
   → Kaldığınız sorudan devam etmelisiniz (önceki cevaplarınız kaybolmamış olmalı), sayaç
   **150 sn'den değil, geçen süre kadar azalmış bir değerden** devam etmeli (örn. 30 sn
   geçtiyse ~120 sn civarında başlamalı, yeniden 150'den başlamamalı).

## 7. Bağlantı kesilirse / tekrar deneme

1. Bir soruyu cevaplarken (geliştirici araçlarından) interneti kısa süreliğine kapatıp
   tekrar açabilirsiniz, ya da emulator'ı anlık olarak durdurup başlatabilirsiniz.
2. Hata görünce ekranda bir **"Tekrar Dene"** butonu çıkmalı; bastığınızda aynı cevap
   güvenle tekrar gönderilmeli (skor iki kez sayılmamalı).

## 8. İptal

1. Yeni bir düello daveti gönderin ama kimse başlamasın.
2. Daveti gönderen tarafta (Düellolar listesinde kartın yanındaki ✕ ikonuna basarak) iptal
   edin. → "Düello iptal edildi" mesajı, kart "İptal Edilen" filtresine taşınmalı.
3. Alıcı tarafta artık bu düello "Aktif" listesinde görünmemeli.
4. Daveti alan tarafta bu kartın yanında iptal ikonu **hiç görünmemeli** (yalnızca gönderen
   iptal edebilir).

## 9. 24 saatlik süre (gerçek zamanda test edilemez)

24 saatlik kuralın gerçek zamanda beklenmesi pratik değildir; bu, otomatik testlerle (sunucu
saatini simüle ederek) zaten doğrulanmıştır. Manuel olarak yalnızca şunu gözlemleyebilirsiniz:
bir düello daveti gönderip 150 saniyeden daha az kalan bir an simüle edemeseniz de, normal
akışta "Düellolar" listesindeki tüm kartların doğru sekmede (Aktif/Tamamlanan/İptal/Süresi
Dolan) göründüğünü kontrol edin.

## Genel kontrol listesi

- [ ] İki hesap arkadaş oldu
- [ ] Düello daveti gönderildi, hata yoksa oyun ekranına geçildi
- [ ] Alıcı hem Profil ikonunda hem Düellolar sekmesinde bildirim noktası gördü
- [ ] Her iki oyuncu bağımsız zamanlarda oynayabildi
- [ ] Sorular ve sıraları iki tarafta birebir aynıydı
- [ ] Kendi skor, rakip bitirmeden görünmedi; rakibinki hiç görünmedi
- [ ] Sonuç ekranı doğru kazananı/skorları/süreleri gösterdi
- [ ] Genel istatistik sayıları doğru arttı
- [ ] Uygulama kapatılıp açılınca süre sıfırlanmadı
- [ ] İptal yalnızca gönderen tarafta mümkündü ve doğru çalıştı
- [ ] Mevcut Arkadaşlarım/İstekler/Ara sekmeleri, Market, Quiz hiç bozulmadı
