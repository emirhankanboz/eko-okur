/// KVKK metinleri. ÖNEMLİ: Bu metinler şablondur; yayından önce köşeli parantezli
/// alanlar doldurulmalı ve bir hukukçu tarafından gözden geçirilmelidir.
/// Aydınlatma (bilgilendirme) ile açık rıza (isteğe bağlı onay) bilinçli olarak ayrıdır.
const kvkkNoticeVersion = '2026-11-v1';

const kvkkNoticeText = '''
KİŞİSEL VERİLERİN KORUNMASI HAKKINDA AYDINLATMA METNİ

Veri sorumlusu: [Veri sorumlusunun adı/unvanı ve adresi]
İletişim: [iletisim@ornek.com]

6698 sayılı Kişisel Verilerin Korunması Kanunu ("KVKK") kapsamında, Eko Okur uygulamasını kullanırken işlenen kişisel verileriniz hakkında sizi bilgilendirmek isteriz.

1. İşlenen veriler
• Kimlik/iletişim: e-posta adresi, kullanıcı adı, görünen ad.
• Uygulama kullanımı: eklediğiniz kitaplar ve değerlendirmeler, çevre faaliyetleri ve girdiğiniz mesafeler, yarışma ve oyun sonuçları, XP hareketleri, rozetler, giriş serisi, arkadaş listeniz ve ödül talepleriniz.
• Konum: Kütüphane haritasında yalnızca cihazınızda kullanılır, sunucularımızda saklanmaz. Yakındaki kütüphaneleri bulmak için yaklaşık (yaklaşık 1 km'ye yuvarlanmış) konumunuz OpenStreetMap tabanlı Overpass servisine gönderilir.

2. İşleme amaçları
Hesabınızın oluşturulması ve yönetimi, XP/görev/rozet sisteminin işletilmesi, liderlik tablosu ve arkadaşlık özelliklerinin sunulması, ödül taleplerinin yerine getirilmesi (bez çanta teslimatı için e-posta ile iletişim dahil), güvenliğin sağlanması ve kötüye kullanımın önlenmesi.

3. Hukuki sebepler
KVKK m.5/2-c (sözleşmenin kurulması/ifası), m.5/2-ç (hukuki yükümlülük) ve m.5/2-f (meşru menfaat; ör. hile ve suistimalin önlenmesi).

4. Aktarım
Veriler, altyapı hizmeti alınan Google LLC'nin Firebase hizmetleri (Avrupa Birliği bölgesindeki sunucular) aracılığıyla saklanır. Yurt dışına aktarım KVKK m.9 kapsamındaki güvencelere uygun olarak yapılır: [standart sözleşme bilgisi]. Kullanıcı adınız, görünen adınız, XP ve rozetleriniz diğer kullanıcılara liderlik tablosu ve arkadaş aramasında gösterilir.

5. Saklama süresi
Hesabınızı sildiğinizde profiliniz, kitaplarınız, faaliyetleriniz ve arkadaşlıklarınız silinir. Tamamlanmış ödül kayıtları, kimliğinizle ilişkisi kaldırılarak muhasebe/denetim amacıyla [süre] saklanabilir.

6. Haklarınız (KVKK m.11)
Verilerinizin işlenip işlenmediğini öğrenme, bilgi talep etme, düzeltilmesini veya silinmesini isteme, itiraz etme ve zararın giderilmesini talep etme haklarına sahipsiniz. Başvurularınızı [iletisim@ornek.com] adresine iletebilirsiniz.
''';

const explicitConsentText = '''
AÇIK RIZA (İSTEĞE BAĞLI)

Eko Okur'un yeni ödüller, etkinlikler ve çevre kampanyaları hakkında bana e-posta ile bilgilendirme göndermesi amacıyla e-posta adresimin işlenmesine açık rıza veriyorum.

Bu onay isteğe bağlıdır; vermemeniz uygulamayı kullanmanızı etkilemez. Onayınızı istediğiniz zaman Profil > Gizlilik bölümünden geri alabilirsiniz.
''';
