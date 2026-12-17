/// GÜNCELLENMİŞ KVKK METİN TASLAKLARI (v2) — 2026-11-27; Aşama 2 güncellemesi 2026-11-30; Aşama 2.5 toplu revizyonu
/// 2026-12-03 (proje sahibinin onayladığı ürün kararları: bireysel yayıncı / gerçek kişi veri sorumlusu, destek e-postası,
/// Gmail destek yazışmaları, e-posta ile ödül teslimatı ve 30 günlük teslimat verisi süresi, görünen ad politikası,
/// düello geçmişi için en fazla 1 yıl, şikâyetler oluşturmadan itibaren 1 yıl, denetim kayıtlarında kimlik azaltma,
/// KVKK m.11 hakları — ayrıntı docs/legal/README.md ve docs/legal/HUKUKI_KARARLAR_TEKNIK_UYUMLULUK_RAPORU.md).
/// ŞU AN UYGULAMADA GÖSTERİLMEZ.
///
/// Neden ayrı dosya: Mevcut kullanıcıların onay kayıtları `2026-11-v1` sürümüne (legal_texts.dart /
/// legal_texts_en.dart) bağlıdır. İçeriği değişmiş bir metni aynı sürümle göstermek, eski onayları yanlış
/// metinle ilişkilendirir. Bu yüzden güncellenmiş metinler, hukukçu ve veri sorumlusu onayına kadar AYRI taslak
/// olarak tutulur; hiçbir ekran bu dosyayı içe aktarmaz (test/legal_texts_test.dart denetler).
///
/// Etkinleştirme planı (her adım ayrı onayla): (1) hukukçu iki dili birlikte inceler, köşeli parantezli alanları
/// veri sorumlusu doldurur; (2) "[TEKNİK UYGULAMA BEKLİYOR]" işaretli taahhütlerin teknik karşılığı geliştirilip test
/// edilir (işaret kalırsa T-9 yayın kontrolü yer tutucu olarak ENGELLER); (3) yeni sürüm kimliği belirlenir (ör.
/// `2026-12-v2`) ve istemci `kvkkNoticeVersion` ile sunucu `KVKK_NOTICE_VERSION` / `EXPLICIT_CONSENT_VERSION` BİRLİKTE
/// güncellenir; (4) metinler legal_texts.dart / legal_texts_en.dart'a taşınır; (5) mevcut kullanıcılara yeniden
/// aydınlatma (bilgilendirme) ve — hukukçu gerekli görürse — açık rızanın yenilenmesi akışı ayrıca tasarlanır. Eski
/// kayıtlar silinmez ve sürüm/tarih/dil alanları geriye dönük değiştirilmez.
///
/// İçerik kod üzerinden doğrulanan gerçek veri işleme faaliyetlerine dayanır. Bu taslaklar tek başına hukuki uyumluluğu
/// GARANTİ ETMEZ. "[...]" alanları bilinmeyen bilgilerdir; UYDURULMAMIŞTIR. "[TASLAK — hukukçu onayı gerekli]" işaretli
/// bölümler kesinleşmemiştir.
library;

import '../../core/legal_config.dart';

/// Önerilen (henüz ETKİN OLMAYAN) sürüm etiketi. Sunucuya gönderilmez, onay kaydına yazılmaz.
const legalDraftLabel = 'v2-TASLAK (etkin değil)';

const kvkkNoticeDraftTr = '''
KİŞİSEL VERİLERİN KORUNMASI HAKKINDA AYDINLATMA METNİ

Veri sorumlusu: [Veri sorumlusu gerçek kişinin adı soyadı ve resmî adresi — proje sahibi sağlayacak]
İletişim: $kSupportEmail

6698 sayılı Kişisel Verilerin Korunması Kanunu ("KVKK") kapsamında, Eko Okur uygulamasını kullanırken işlenen kişisel verileriniz hakkında sizi bilgilendirmek isteriz. Eko Okur, bireysel olarak yayımlanan bir uygulamadır; veri sorumlusu yukarıda adı belirtilen gerçek kişidir. Bu metin size bilgi vermek içindir; bir onay veya rıza metni değildir.

1. İşlenen kişisel veriler
• Hesap ve profil: e-posta adresi ve doğrulanma durumu, kullanıcı adı, görünen ad, seçtiğiniz avatar (uygulamadaki hazır görsellerden), kullanıcı rolü (Kitap Kurdu, Öğrenci, Doğa Dostu veya Genel Kullanıcı). Kullanıcı adı ve görünen ad olarak gerçek adınızı da bir takma adı da kullanabilirsiniz; ikisi de zorunlu değildir. Şifreniz Firebase Authentication tarafından işlenir; Eko Okur şifrenizi görmez ve saklamaz.
• Okuma kayıtları: eklediğiniz kitaplar (kitap adı, yazar, sayfa sayısı, değerlendirmeniz, gönderim tarihi), her kitabın onay durumu (onay bekliyor, onaylandı, reddedildi veya iptal edildi) ve varsa yöneticinin ret gerekçesi; onaylanan kitaplardan hesaplanan okuma istatistikleri. Kitaptan kazanılan XP, kitap bir yönetici tarafından onaylandıktan sonra verilir; kitabınızı silerseniz o kitaptan kazandığınız XP geri alınır.
• Çevre faaliyetleri: faaliyet türü, girdiğiniz mesafe ve ulaşım türü, hesaplanan tahmini karbon tasarrufu.
• Yarışma, oyun ve düello kayıtları: yarışma cevaplarınız ve sonuçlarınız, daha önce gösterilen soruların kimlikleri, oyun puanlarınız; arkadaş düellolarında rakibiniz, kategori, cevaplarınız, puanınız, süreniz, sonuç ve kazanma/kaybetme/beraberlik sayılarınız.
• XP, görev ve başarılar: XP hareketleri, görev ilerlemesi, rozetler ve kazanılma tarihleri, giriş seriniz.
• Arkadaşlık: gönderdiğiniz ve aldığınız arkadaşlık istekleri ile arkadaş listeniz.
• Market: ödül talepleriniz (ödül, harcanan XP, durum, yönetici notu) ve yöneticinin teslimi belgelemek için yüklediği teslim kanıtı dosyaları. Uygulama teslimat adresi istemez ve teslimat adresi Eko Okur veritabanına kaydedilmez.
• Destek yazışmaları: destek e-posta adresine gönderdiğiniz veya bu adresten size gönderilen e-postalar ve ekleri (e-posta adresiniz, adınız, mesajın içeriği); fiziksel bir ödülün teslimi için e-postayla paylaştığınız teslimat bilgileri (alıcının adı, adresi ve telefonu); hesap silme, itiraz ve KVKK başvurularınız.
• Hukuki kayıtlar: aydınlatma metninin size sunulduğuna ilişkin kayıt, kullanım koşullarını kabul kaydınız ve açık rıza tercihiniz (metin sürümü, tarih ve metnin gösterildiği dil).
• Güvenlik ve moderasyon: diğer kullanıcılar hakkında gönderdiğiniz şikâyetler (neden, isteğe bağlı açıklama, tarih) ve hakkınızda gönderilen şikâyetler (şikâyet anındaki kullanıcı adınız ve görünen adınız dahil), engellediğiniz kullanıcıların listesi, yöneticilerin moderasyon işlemleri (kitap onayı veya reddi, kitap kaydı veya hesap silme, kitaptan kazanılan XP'nin geri alınması) ve gerekçeleri.
• Serbest metin alanları: kitap değerlendirmesi, şikâyet açıklaması ve destek e-postası gibi alanlara kendi yazdığınız her bilgi. Bu alanlara kendinizin veya başkalarının kişisel bilgilerini yazmamanızı öneririz.
• Konum: Eko Okur konum izni istemez, konum verinizi toplamaz ve sunucularına göndermez. "Yakınımdaki kütüphaneler" seçeneği Google Haritalar'ı (yüklüyse uygulamada, değilse tarayıcıda) harici olarak açar; Google Haritalar'ı kullandığınızda Google'ın kendi koşulları geçerlidir.

2. İşleme amaçları
• Hesabınızın oluşturulması, yönetimi ve kimlik doğrulama (e-posta doğrulama ve şifre sıfırlama dahil).
• Okuma günlüğü, çevre faaliyetleri, yarışma, oyun, XP, görev, rozet ve seri özelliklerinin sunulması.
• Liderlik tablosu, arkadaş arama, arkadaşlık ve arkadaş düellosu özelliklerinin sunulması.
• Ödül taleplerinin yerine getirilmesi; bunun için sizinle e-posta ile iletişim kurulması, fiziksel ödülün teslim edilmesi ve teslimin belgelenmesi.
• Destek taleplerinin, e-posta ile gelen hesap silme taleplerinin, yönetici işlemlerine yapılan itirazların ve KVKK başvurularının yanıtlanması.
• Güvenliğin sağlanması, hile ve kötüye kullanımın önlenmesi (eklenen kitapların XP verilmeden önce yönetici tarafından incelenmesi ve aynı kitabın tekrar eklenerek XP kazanılmasının önlenmesi dahil), yönetici erişimlerinin kayıt altına alınması.
• Uygunsuz kullanıcı adı ve içeriğin önlenmesi (kayıt ve ad değişikliğinde yerel bir kelime listesiyle denetim; harici servis kullanılmaz), şikâyetlerin incelenmesi ve kullanıcı engelleme özelliğinin sunulması.
• Aydınlatma, kullanım koşulları kabulü ve açık rıza kayıtlarının tutulması; saklama ve imha yükümlülüklerinin yerine getirilmesi.
• Yalnızca açık rıza vermeniz hâlinde ve ileride gönderime başlanırsa: yeni ödüller, etkinlikler ve çevre kampanyaları hakkında bilgilendirme e-postaları gönderilmesi. Şu anda bu tür toplu e-posta gönderilmemektedir.

3. Toplama yöntemi ve hukuki sebepler [TASLAK — hukukçu onayı gerekli]
Kişisel verileriniz; uygulamaya ve yönetici paneline girdiğiniz bilgilerden, uygulamayı kullanmanız sırasında sunucularda otomatik olarak oluşan kayıtlardan ve destek e-posta adresine gönderdiğiniz e-postalardan elektronik ortamda toplanır.
• Hesap, uygulama özellikleri, sosyal özellikler, ödül talepleri ve ödül teslimatı: KVKK m.5/2-c (sözleşmenin kurulması/ifası).
• Güvenlik, hile ve kötüye kullanımın önlenmesi, şikâyet, engelleme, moderasyon ve destek yazışmaları: KVKK m.5/2-f (meşru menfaat).
• Aydınlatma, koşul kabulü ve açık rıza kayıtları, KVKK başvurularının yanıtlanması ve yasal saklama yükümlülükleri: KVKK m.5/2-ç (hukuki yükümlülük) ve m.5/2-f (meşru menfaat).
• Bilgilendirme e-postaları: açık rızanız (KVKK m.5/1).

4. Diğer kullanıcılara gösterilen bilgiler
• Uygulamaya giriş yapmış tüm kullanıcılar (liderlik tablosu ve arkadaş araması): kullanıcı adınız, görünen adınız, avatarınız, toplam ve haftalık XP'niz, rozetleriniz ve giriş seriniz. Kullanıcı adınız ve görünen adınız gerçek adınızı içeriyorsa gerçek adınız da bu kişilere görünür.
• Arkadaşlık isteği gönderdiğiniz veya aldığınız kişi ve arkadaşlarınız: kullanıcı adınız, görünen adınız ve avatarınız.
• Düello rakipleriniz: kullanıcı adınız, görünen adınız ve avatarınız; düello tamamlandığında puanınız, süreniz ve sonuç.
• E-posta adresiniz, kitaplarınız, değerlendirmeleriniz, çevre faaliyetleriniz, XP hareketleriniz, ödül talepleriniz ve onay kayıtlarınız diğer kullanıcılara gösterilmez.
• Yetkili yönetici: ödül talepleri ve teslim kanıtları, şikâyetler, onay için gönderdiğiniz kitaplar (kullanıcı adınız, kitap adı, yazar, sayfa sayısı, değerlendirmeniz ve gönderim tarihi), destek e-posta kutusundaki yazışmalar ile destek, güvenlik ve moderasyon amacıyla hesap kayıtları. Yöneticinin e-posta adresinizi görüntülemesi ve moderasyon işlemleri gerekçesiyle birlikte kayıt altına alınır. Şu anda tek bir yönetici bulunmaktadır.
• Şikâyet ettiğiniz kullanıcıya kimliğiniz gösterilmez. Engellediğiniz kullanıcıya engellendiği bildirilmez; yalnızca sizinle arkadaşlık veya düello etkileşimi kuramaz.

5. Hizmet sağlayıcılar ve aktarım
Veriler, altyapı hizmeti alınan Google LLC'nin hizmetleri aracılığıyla işlenir: Firebase Authentication (oturum açma, doğrulama ve şifre sıfırlama e-postaları; Google'ın açıklamasına göre bu hizmet yalnızca Amerika Birleşik Devletleri'ndeki veri merkezlerinden çalışır), Cloud Functions (bölge: europe-west3, Frankfurt), Cloud Firestore (veritabanı konumu: [gerçek projede doğrulanacak]), Cloud Storage (teslim kanıtı dosyaları; konum: [doğrulanacak]), Firebase Hosting (yönetici paneli ve hukuki web sayfaları; Google'ın açıklamasına göre küresel bir hizmettir ve herhangi bir Google veri merkezinde işlenebilir) ve destek yazışmaları için Gmail e-posta hizmeti. Bu hizmetlerin tamamı Avrupa'da veya Türkiye'de işlenmez; bu nedenle kişisel verilerinizin bir kısmı (özellikle e-posta adresiniz, giriş bilgileriniz, IP adresiniz ve destek yazışmalarınız) yurt dışına aktarılır. Google, hizmetin güvenliği ve kötüye kullanımın önlenmesi için IP adreslerini kendi belirlediği sürelerle tutar (Google'ın açıklamasına göre Authentication için birkaç hafta, Hosting için birkaç ay). Fiziksel bir ödülün teslimi için yalnızca teslim için gerekli bilgiler (alıcının adı, adresi ve telefonu) teslimatı yapan kargo veya kurye şirketiyle paylaşılabilir: [kargo/teslimat yöntemi — belirlenmedi]. Uygulamada analiz (Analytics), çökme raporlama (Crashlytics) veya reklam hizmeti kullanılmaz; kişisel verileriniz satılmaz. Arayüz yazı tipleri (Inter ve Manrope) uygulamanın içinde yer alır; bunları yüklemek için Google Fonts'a veya başka bir sunucuya bağlantı kurulmaz. Yurt dışına aktarım ve KVKK m.9 kapsamındaki güvenceler: [aktarım mekanizması ve güvenceler — henüz tamamlanmadı].

6. Cihazınızda saklanan bilgiler
"Beni Hatırla", açık/koyu tema ve dil tercihleriniz cihazınızda saklanır. Oturumunuz Firebase Authentication tarafından cihazınızda tutulur; şifreniz cihazda saklanmaz. Mobil uygulamada verilerinizin bir kısmı çevrimdışı kullanım için cihaz önbelleğinde tutulabilir. Paylaşım kartları yalnızca siz istediğinizde cihazınıza kaydedilir veya paylaşılır. Bu bilgiler sunucularımızın kontrolünde değildir; çıkış yaparak, uygulama verilerini temizleyerek veya uygulamayı kaldırarak silebilirsiniz.

7. Saklama süresi ve hesap silme [TASLAK — hukukçu onayı gerekli]
Hesabınız açık olduğu sürece profiliniz, kitap kayıtlarınız ve XP geçmişiniz saklanır; arkadaşlık bilgileri arkadaşlık sona erene veya hesap silinene kadar saklanır. Yarışma ve Atık Avcısı oturum kayıtları tamamlandıktan sonra 30 gün saklanır; kazandığınız XP, XP geçmişinizde kalır. Hesabınızı sildiğinizde hesabınız, profiliniz, kitaplarınız, faaliyetleriniz, XP ve görev kayıtlarınız, arkadaşlıklarınız, arkadaşlık istekleriniz, yarışma ve oyun kayıtlarınız ve onay kayıtlarınız silinir; herkese açık profiliniz kaldırılır. Devam eden düellolarınız iptal edilir. Sona ermiş düellolar rakibinizin geçmişinde; kullanıcı adınız, görünen adınız, avatarınız ve kullanıcı kimliğiniz kaldırılarak "Silinmiş kullanıcı" olarak, hesabınızın silindiği tarihten itibaren en fazla 1 yıl kalır ve sonra kaldırılır [TEKNİK UYGULAMA BEKLİYOR]; rakibiniz de hesabını silmişse ortak düello kaydı hemen kaldırılır; rakibinizin kazandığı XP, rozet, görev ve düello istatistikleri değişmez. Bekleyen ödül talepleriniz iptal edilir. Ödül işlem kayıtları ve teslim kanıtı dosyaları, kimliğinizle ilişkisi kaldırılarak, hukuki saklama yükümlülükleri saklı kalmak üzere talebin sonuçlandığı tarihten itibaren 2 yıl saklanabilir. Teslimat adresi gibi yalnızca teslimat için alınan bilgiler, teslimat tamamlandıktan sonra veya talep iptal edilmiş ya da teslim edilememişse talebin kapandığı tarihten itibaren 30 gün saklanır ve silinir. Destek yazışmaları, hesap silme talepleri ve itirazlar ilgili işlem sonuçlandıktan sonra 1 yıl saklanır. Aynı işlemin ağ hatası nedeniyle tekrar gönderilmesine karşı tutulan teknik tekrar-istek kayıtları hesabınız silinene kadar saklanır. Şikâyet kayıtları oluşturuldukları tarihten itibaren 1 yıl saklanır; hesabınız silindiğinde kimliğinizle ilişkisi kaldırılır. Yönetici işlem kayıtları 1 yıl saklanır; hesabınız silindiğinde bu kayıtlardaki gereksiz doğrudan tanımlayıcılar (ad, kullanıcı adı, e-posta adresi) kaldırılır, işlem tarihi, türü, yapılandırılmış gerekçe kategorisi ve işlemi yapan yönetici bilgisi korunur; kişisel veri içerebilecek serbest açıklamalar kaldırılır. Kişisel verilerin silinmesi, yok edilmesi veya anonim hâle getirilmesi işlemlerine ait kayıtlar 3 yıl saklanır. Devam eden bir inceleme, itiraz veya hukuki uyuşmazlık ya da yasal bir saklama yükümlülüğü varsa gerekli kayıtlar bu süreler dolsa da korunabilir. Sildiğiniz veya bir yöneticinin sildiği kitaplar listenizden ve güncel istatistiklerinizden kaldırılır; XP geçmişinin tutarlılığı ve aynı kitabın tekrar eklenerek XP kazanılmasının önlenmesi için kayıt, hesabınız silinene kadar "silindi" işaretiyle tutulur. Reddedilen veya iptal ettiğiniz kitap talepleri, siz listeden kaldırana veya hesabınız silinene kadar saklanır; hesabınız silindiğinde onay bekleyen talepleriniz de silinir. Yönetici, kötüye kullanım veya uygunsuz içerik gibi durumlarda kitap kayıtlarınızı ya da hesabınızı silebilir; yönetici tarafından hesap silme yukarıdaki kurallarla aynı şekilde uygulanır ve silinen hesap geri getirilemez. Hesabınız silindiğinde engelleme kayıtları silinir. Güvenlik kayıtları (sunucu günlükleri) 90 gün, üretim ortamının yedekleri 30 gün saklanır; silinen veriler yedeklerden en geç bu sürenin sonunda kalkar. Firebase Authentication'daki hesap bilgileriniz, Google'ın açıklamasına göre silmeden sonra en geç 180 gün içinde Google'ın canlı ve yedek sistemlerinden kaldırılır. Saklama süresi dolan ve otomatik olarak silinemeyen kayıtlar her ay kontrol edilir.

8. Haklarınız (KVKK m.11)
KVKK m.11 kapsamında; kişisel verilerinizin işlenip işlenmediğini öğrenme, işlenmişse buna ilişkin bilgi talep etme, işlenme amacını ve amacına uygun kullanılıp kullanılmadığını öğrenme, yurt içinde veya yurt dışında aktarıldığı üçüncü kişileri bilme, eksik veya yanlış işlenmişse düzeltilmesini isteme, KVKK'da öngörülen şartlar çerçevesinde silinmesini veya yok edilmesini isteme, bu düzeltme ve silme işlemlerinin verilerin aktarıldığı üçüncü kişilere bildirilmesini isteme, münhasıran otomatik sistemlerle analiz edilmesi suretiyle aleyhinize bir sonuç ortaya çıkmasına itiraz etme ve kanuna aykırı işleme nedeniyle zarara uğramanız hâlinde zararın giderilmesini talep etme haklarına sahipsiniz. Başvurularınızı $kSupportEmail adresine iletebilirsiniz; başvurunuzun size ait olduğunu doğrulamak için hesabınıza kayıtlı e-posta adresinden yazmanızı ve gerekirse ek doğrulama yapmamızı isteyebiliriz. Şifrenizi veya size gönderilen doğrulama kodlarını hiçbir zaman istemeyiz. Diğer başvuru yöntemleri ve yasal yanıt süresi: [başvuru yöntemi ve kimlik doğrulama — hukukçu onayı gerekli].
''';

const explicitConsentDraftTr = '''
AÇIK RIZA (İSTEĞE BAĞLI)

Eko Okur'un yeni ödüller, etkinlikler ve çevre kampanyaları hakkında bana e-posta ile bilgilendirme göndermesi amacıyla e-posta adresimin işlenmesine açık rıza veriyorum.

Bu onay isteğe bağlıdır; vermemeniz uygulamayı kullanmanızı etkilemez. Şu anda bu tür toplu bilgilendirme e-postası gönderilmemektedir; gönderime başlanmadan önce gerekli hukuki ve teknik hazırlıklar tamamlanır. E-posta doğrulama, şifre sıfırlama, ödül teslimatı, destek ve hesap işlemleri için gönderilen gerekli e-postalar bu onaya bağlı değildir. Onayınızı istediğiniz zaman Profil > Gizlilik ve Güvenlik > KVKK ve Açık Rıza bölümünden geri alabilirsiniz.
''';

const kvkkNoticeDraftEn = '''
PRIVACY NOTICE ON THE PROTECTION OF PERSONAL DATA

Data controller: [Full name and official address of the data controller (a natural person) — to be provided by the project owner]
Contact: $kSupportEmail

Under Law No. 6698 on the Protection of Personal Data ("KVKK"), we would like to inform you about your personal data that is processed when you use the Eko Okur app. Eko Okur is published by an individual; the data controller is the natural person named above. This text is provided for your information; it is not a text of approval or consent.

1. Personal data processed
• Account and profile: email address and its verification status, username, display name, the avatar you choose (from the app's built-in images), user role (Bookworm, Student, Nature Lover or General User). You may use your real name or a nickname as your username and display name; neither is required. Your password is processed by Firebase Authentication; Eko Okur does not see or store your password.
• Reading records: the books you add (title, author, number of pages, your review, submission date), each book's approval status (awaiting approval, approved, rejected or cancelled) and, where applicable, the administrator's reason for rejection; the reading statistics calculated from approved books. XP for a book is awarded after an administrator approves it; if you delete a book, the XP you earned from it is taken back.
• Environmental activities: activity type, the distance and mode of transport you enter, and the estimated carbon saving calculated.
• Quiz, game and duel records: your quiz answers and results, the IDs of questions already shown to you, your game scores; in friend duels, your opponent, the category, your answers, score, time, the result and your numbers of wins/losses/draws.
• XP, quests and achievements: XP transactions, quest progress, badges and the dates they were earned, your login streak.
• Friendship: the friend requests you send and receive, and your friends list.
• Market: your reward claims (reward, XP spent, status, administrator's note) and the proof-of-delivery files uploaded by an administrator to document delivery. The app does not ask for a delivery address, and no delivery address is stored in the Eko Okur database.
• Support correspondence: emails and attachments that you send to, or receive from, the support email address (your email address, your name, the content of the message); the delivery details you share by email for the delivery of a physical reward (recipient's name, address and telephone number); your account deletion requests, appeals and KVKK applications.
• Legal records: the record that the privacy notice was presented to you, your acceptance of the terms of use and your explicit consent preference (text version, date and the language in which the text was shown).
• Safety and moderation: reports you submit about other users (reason, optional details, date) and reports submitted about you (including your username and display name at the time of the report), the list of users you have blocked, and administrators' moderation actions (approving or rejecting a book, deleting a book record or an account, taking back XP earned from a book) together with their reasons.
• Free-text fields: any information you write yourself in fields such as book reviews, report details and support emails. We recommend that you do not write your own or other people's personal information in these fields.
• Location: Eko Okur does not ask for location permission, does not collect your location data and does not send it to its servers. The "Libraries near me" option opens Google Maps externally (in the app if installed, otherwise in your browser); when you use Google Maps, Google's own terms apply.

2. Purposes of processing
• Creating and managing your account and authentication (including email verification and password reset).
• Providing the reading log, environmental activities, quiz, game, XP, quest, badge and streak features.
• Providing the leaderboard, friend search, friendship and friend duel features.
• Fulfilling reward claims, including contacting you by email for this purpose, delivering a physical reward and documenting delivery.
• Responding to support requests, account deletion requests received by email, appeals against administrator actions and KVKK applications.
• Ensuring security, preventing cheating and misuse (including administrators reviewing the books you add before any XP is awarded and preventing XP from being earned by adding the same book again), and recording administrator access.
• Preventing inappropriate usernames and content (checked against a local word list at registration and when a name is changed; no external service is used), reviewing reports and providing the user blocking feature.
• Keeping records of the privacy notice, acceptance of the terms of use and explicit consent; fulfilling retention and destruction obligations.
• Only if you give explicit consent, and only if such sending starts in the future: sending information emails about new rewards, events and environmental campaigns. No such bulk emails are being sent at present.

3. Method of collection and legal grounds [DRAFT — legal review required]
Your personal data is collected electronically from the information you enter in the app and the administration panel, from records generated automatically on the servers while you use the app, and from the emails you send to the support email address.
• Account, app features, social features, reward claims and reward delivery: KVKK Article 5(2)(c) (establishment/performance of a contract).
• Security, the prevention of cheating and misuse, reports, blocking, moderation and support correspondence: KVKK Article 5(2)(f) (legitimate interest).
• Records of the privacy notice, acceptance of the terms and explicit consent, responding to KVKK applications and statutory retention obligations: KVKK Article 5(2)(ç) (legal obligation) and Article 5(2)(f) (legitimate interest).
• Information emails: your explicit consent (KVKK Article 5(1)).

4. Information shown to other users
• All signed-in users (leaderboard and friend search): your username, display name, avatar, total and weekly XP, badges and login streak. If your username or display name contains your real name, your real name is also visible to these people.
• People you send a friend request to or receive one from, and your friends: your username, display name and avatar.
• Your duel opponents: your username, display name and avatar; once a duel is completed, your score, time and the result.
• Your email address, books, reviews, environmental activities, XP transactions, reward claims and consent records are not shown to other users.
• The authorised administrator: reward claims and proof-of-delivery files, reports, the books you submit for approval (your username, title, author, number of pages, your review and submission date), correspondence in the support mailbox, and account records for support, security and moderation purposes. An administrator viewing your email address and moderation actions are recorded together with the reason. There is currently a single administrator.
• Your identity is not shown to a user you report. A user you block is not notified that they have been blocked; they simply cannot interact with you through friendship or duels.

5. Service providers and transfer
Data is processed by means of the services of Google LLC, from which infrastructure services are obtained: Firebase Authentication (sign-in, verification and password reset emails; according to Google, this service is run only from data centres in the United States), Cloud Functions (region: europe-west3, Frankfurt), Cloud Firestore (database location: [to be verified in the live project]), Cloud Storage (proof-of-delivery files; location: [to be verified]), Firebase Hosting (administration panel and the legal web pages; according to Google, a global service that may process data in any Google data centre) and the Gmail email service for support correspondence. Not all of these services process data in Europe or in Türkiye; as a result, some of your personal data (in particular your email address, sign-in details, IP address and support correspondence) is transferred abroad. Google keeps IP addresses for periods it determines itself in order to secure the service and prevent misuse (according to Google, a few weeks for Authentication and a few months for Hosting). For the delivery of a physical reward, only the information needed for delivery (recipient's name, address and telephone number) may be shared with the courier or delivery company: [courier/delivery method — not yet decided]. The app does not use analytics (Analytics), crash reporting (Crashlytics) or advertising services; your personal data is not sold. The interface fonts (Inter and Manrope) are bundled with the app; no connection is made to Google Fonts or any other server to load them. Transfers abroad and the safeguards under Article 9 of the KVKK: [transfer mechanism and safeguards — not yet completed].

6. Information stored on your device
Your "Remember me", light/dark theme and language preferences are stored on your device. Your session is kept on your device by Firebase Authentication; your password is not stored on the device. In the mobile app, some of your data may be kept in the device cache for offline use. Share cards are saved to your device or shared only when you choose to do so. This information is not under the control of our servers; you can delete it by signing out, clearing the app's data or uninstalling the app.

7. Retention period and account deletion [DRAFT — legal review required]
While your account is open, your profile, book records and XP history are kept; friendship information is kept until the friendship ends or the account is deleted. Quiz and Waste Hunter session records are kept for 30 days after they are completed; the XP you earned stays in your XP history. When you delete your account, your account, profile, books, activities, XP and quest records, friendships, friend requests, quiz and game records and consent records are deleted; your public profile is removed. Your ongoing duels are cancelled. Duels that have ended remain in your opponent's history as "Deleted user", with your username, display name, avatar and user ID removed, for at most 1 year from the date your account was deleted, and are then removed [TECHNICAL IMPLEMENTATION PENDING]; if your opponent has also deleted their account, the shared duel record is removed immediately; the XP, badges, quests and duel statistics your opponent has earned do not change. Your pending reward claims are cancelled. Reward transaction records and proof-of-delivery files may be retained for 2 years from the date the claim was concluded, after their link to your identity has been removed, without prejudice to legal retention obligations. Information collected only for delivery, such as a delivery address, is kept for 30 days after the delivery is completed or, if the claim was cancelled or could not be delivered, after the claim was closed, and is then deleted. Support correspondence, account deletion requests and appeals are kept for 1 year after the matter concerned is closed. Technical repeat-request records kept to protect against the same operation being sent again after a network error are kept until your account is deleted. Report records are kept for 1 year from the date they are created; when your account is deleted, their link to your identity is removed. Administrator action records are kept for 1 year; when your account is deleted, unnecessary direct identifiers (name, username, email address) are removed from these records, while the date, type and structured reason category of the action and the administrator who took it are kept; free-text explanations that may contain personal data are removed. Records of the deletion, destruction or anonymisation of personal data are kept for 3 years. If a review, appeal or legal dispute is ongoing, or a statutory retention obligation applies, the records needed may be kept even after these periods. Books that you or an administrator delete are removed from your list and your current statistics; to keep your XP history consistent and to prevent XP from being earned by adding the same book again, the record is kept with a "deleted" marker until your account is deleted. Rejected book requests and requests you cancel are kept until you remove them from your list or your account is deleted; when your account is deleted, your requests awaiting approval are also deleted. An administrator may delete your book records or your account in cases such as misuse or inappropriate content; an account deletion by an administrator is carried out under the same rules as above, and a deleted account cannot be restored. When your account is deleted, blocking records are deleted. Security records (server logs) are kept for 90 days and production backups for 30 days; deleted data disappears from backups at the latest at the end of that period. According to Google, your account information in Firebase Authentication is removed from Google's live and backup systems within 180 days of deletion. Records whose retention period has expired and which cannot be deleted automatically are checked every month.

8. Your rights (KVKK Article 11)
Under KVKK Article 11, you have the right to learn whether your personal data is processed, to request information if it has been processed, to learn the purpose of the processing and whether the data is used for that purpose, to know the third parties in Türkiye or abroad to whom it has been transferred, to request its correction if it is incomplete or inaccurate, to request its deletion or destruction under the conditions set out in the KVKK, to request that such correction and deletion be notified to the third parties to whom the data has been transferred, to object to a result to your detriment arising from analysis exclusively by automated systems, and to request compensation if you suffer damage because of unlawful processing. You can send your applications to $kSupportEmail; to verify that an application is yours, we may ask you to write from the email address registered to your account and may carry out additional verification. We will never ask for your password or for verification codes sent to you. Other application methods and the statutory response period: [application method and identity verification — legal review required].
''';

const explicitConsentDraftEn = '''
EXPLICIT CONSENT (OPTIONAL)

I give my explicit consent to the processing of my email address so that Eko Okur may send me information by email about new rewards, events and environmental campaigns.

This consent is optional; not giving it does not affect your use of the app. No such bulk information emails are being sent at present; the necessary legal and technical preparations will be completed before any sending starts. Email contact that is necessary for email verification, password reset, reward delivery, support and account operations does not depend on this consent. You can withdraw your consent at any time in the Profile > Privacy and security > KVKK and explicit consent section.
''';

/// T-7 (Seçenek C, 2026-11-30; Aşama 2.5 revizyonu 2026-12-03): çocuklara uygun kısa bilgilendirme — TASLAK, HUKUKÇU ONAYI
/// YOK, HİÇBİR EKRANDA KULLANILMAZ. Yaş sorulmaz, doğum tarihi/yaş aralığı toplanmaz, veli onayı mekanizması yoktur.
/// Görünen ad politikası (2026-12-03): gerçek ad da takma ad da serbesttir; aşağıdaki tavsiye bir YASAK değildir.
/// Etkinleştirme ayrı onayla.
const childNoticeDraftTr = 'Eko Okur her yaştan okura açıktır. 18 yaşından küçüksen bu metinleri velinle birlikte okumanı öneririz. '
    'Kullanıcı adın ve görünen adın diğer kullanıcılara görünür; gerçek adını kullanmak zorunda değilsin. Okulunu, adresini veya '
    'telefonunu adlarına, kitap değerlendirmelerine ya da şikâyet açıklamalarına yazmamanı öneririz. Seni rahatsız eden biri olursa '
    'onu engelleyebilir ve şikâyet edebilirsin. Bir ödül kazanırsan teslimat için sana e-posta göndeririz; 18 yaşından küçüksen '
    'teslimat işlemlerini velinle birlikte yürütmelisin.';

const childNoticeDraftEn = 'Eko Okur is open to readers of all ages. If you are under 18, we recommend reading these texts together with your parent or guardian. '
    'Your username and display name are visible to other users; you do not have to use your real name. We recommend that you do not write '
    'your school, address or phone number in your names, book reviews or report details. If someone bothers you, you can block and '
    'report them. If you win a reward, we will email you about delivery; if you are under 18, you should handle the delivery '
    'together with your parent or guardian.';
