/// KVKK texts — British English TRANSLATION (L-Aşama 5, 2026-11-27).
///
/// ÖNEMLİ: Bu metinler `legal_texts.dart` içindeki Türkçe kaynak metinlerin hukuki inceleme gerektiren
/// ÇEVİRİ TASLAKLARIDIR. Türkçe metnin anlamı, kapsamı, başlıkları, madde sırası ve paragraf düzeni
/// birebir korunmuştur; madde atlanmamış, özetlenmemiş, yeni taahhüt eklenmemiştir. Köşeli parantezli
/// alanlar Türkçe şablondaki doldurulmamış alanların karşılığıdır (uydurma bilgi YOK). Metin Türkiye
/// Cumhuriyeti mevzuatına (6698 sayılı KVKK) atıf yapar; GDPR metni değildir. Türkçe kaynak
/// değiştiğinde bu çeviri de güncellenmeli (bkz. test/legal_texts_test.dart yapı eşleşmesi).
library;

const kvkkNoticeTextEn = '''
PRIVACY NOTICE ON THE PROTECTION OF PERSONAL DATA

Data controller: [Name/title and address of the data controller]
Contact: [contact@example.com]

Under Law No. 6698 on the Protection of Personal Data ("KVKK"), we would like to inform you about your personal data that is processed when you use the Eko Okur app.

1. Data processed
• Identity/contact: email address, username, display name.
• App usage: the books and reviews you add, environmental activities and the distances you enter, quiz and game results, XP transactions, badges, login streak, your friends list and your reward claims.
• Location: Used only on your device in the library map and not stored on our servers. To find nearby libraries, your approximate location (rounded to approximately 1 km) is sent to the OpenStreetMap-based Overpass service.

2. Purposes of processing
Creating and managing your account, operating the XP/quest/badge system, providing the leaderboard and friendship features, fulfilling reward claims (including contacting you by email for the delivery of the cloth bag), ensuring security and preventing misuse.

3. Legal grounds
KVKK Article 5(2)(c) (establishment/performance of a contract), Article 5(2)(ç) (legal obligation) and Article 5(2)(f) (legitimate interest; e.g. preventing cheating and abuse).

4. Transfer
Data is stored by means of the Firebase services of Google LLC, from which infrastructure services are obtained (servers in the European Union region). Transfers abroad are carried out in accordance with the safeguards under Article 9 of the KVKK: [standard contract information]. Your username, display name, XP and badges are shown to other users on the leaderboard and in friend search.

5. Retention period
When you delete your account, your profile, books, activities and friendships are deleted. Completed reward records may be retained for [period] for accounting/audit purposes, after their link to your identity has been removed.

6. Your rights (KVKK Article 11)
You have the right to learn whether your data is processed, to request information, to request that your data be corrected or deleted, to object, and to request compensation for damage. You can send your requests to [contact@example.com].
''';

const explicitConsentTextEn = '''
EXPLICIT CONSENT (OPTIONAL)

I give my explicit consent to the processing of my email address so that Eko Okur may send me information by email about new rewards, events and environmental campaigns.

This consent is optional; not giving it does not affect your use of the app. You can withdraw your consent at any time in the Profile > Privacy section.
''';
