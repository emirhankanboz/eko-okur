/**
 * L-Aşama 4 — sunucu yerelleştirme birim testleri: hata sebep kodları, iki dilli tohum içerik,
 * istemciye giden soru biçimi (doğru cevap sızıntısı yok).
 */
import { describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { readdirSync, readFileSync } from 'fs';
import { join, resolve } from 'path';
import { HttpsError } from 'firebase-functions/v2/https';
import { appError, fieldError, FIELD_KEYS, REASON_IDS, REASONS } from '../../src/lib/errors';
import { DEFAULT_REWARDS, QUIZ_CATEGORIES } from '../../src/config';
import { englishQuestionFields, toPublicQuestion } from '../../src/lib/rules';
import { SEED_QUESTIONS } from '../../scripts/seed-questions';
import { seedQuestionId } from '../../scripts/l10n-content';

// Diğer birim testleri gibi çalışma dizini functions/ kabul edilir (npm run test:unit).
const SRC = resolve(process.cwd(), 'src');
function tsFiles(dir: string): string[] {
  return readdirSync(dir, { withFileTypes: true }).flatMap((e) =>
    e.isDirectory() ? tsFiles(join(dir, e.name)) : e.name.endsWith('.ts') ? [join(dir, e.name)] : [],
  );
}
const sources = tsFiles(SRC).map((f) => ({ f, s: readFileSync(f, 'utf8') }));

describe('Sunucu hata sebep kodları', () => {
  test('errors.ts dışında doğrudan HttpsError üretilmez (her hata bir sebep taşır)', () => {
    const offenders = sources.filter(({ f, s }) => !f.endsWith('errors.ts') && /new HttpsError\(/.test(s)).map(({ f }) => f);
    assert.deepEqual(offenders, []);
  });

  test('kaynakta kullanılan her sebep REASONS listesinde tanımlı', () => {
    const used = new Set<string>();
    for (const { s } of sources) {
      for (const m of s.matchAll(/appError\(\s*'[a-z-]+',\s*'([A-Za-z]+)'/g)) used.add(m[1]);
      for (const m of s.matchAll(/fieldError\('([A-Za-z]+)'/g)) used.add(m[1]);
    }
    assert.ok(used.size >= 50, `beklenenden az sebep bulundu: ${used.size}`);
    for (const r of used) assert.ok(REASON_IDS.includes(r as never), `tanımsız sebep: ${r}`);
  });

  test('doğrulayıcılara verilen her alan etiketinin kararlı bir anahtarı var', () => {
    const labels = new Set<string>();
    for (const { s } of sources) {
      for (const m of s.matchAll(/\b(?:str|int|num|oneOf|bool)\([^,()]+(?:\([^()]*\))?[^,()]*,\s*'([^']+)'/g)) labels.add(m[1]);
    }
    assert.ok(labels.size >= 25, `beklenenden az etiket: ${[...labels].join(', ')}`);
    for (const l of labels) assert.ok(FIELD_KEYS[l], `FIELD_KEYS içinde yok: ${l}`);
    // anahtarlar benzersiz
    assert.equal(new Set(Object.values(FIELD_KEYS)).size, Object.keys(FIELD_KEYS).length);
  });

  test('Türkçe mesajlar önceki sunucu metinleriyle BİREBİR aynı (eski istemciler etkilenmez)', () => {
    const legacy: Record<string, string> = {
      internal: 'Beklenmeyen bir hata oluştu. Lütfen tekrar deneyin.',
      unauthenticated: 'Bu işlem için giriş yapmalısın.',
      adminRequired: 'Yönetici yetkisi gerekli.',
      closedTestOnly: 'Eko Okur şu anda kapalı testte. Bu hesap test katılımcısı olarak tanımlanmamış.', // 2026-12-04 YENİ (kapalı test)
      invalidRequest: 'Geçersiz istek.',
      invalidRequestId: 'Geçersiz istek kimliği.',
      requestIdConflict: 'Bu istek kimliği başka bir işlem için zaten kullanılmış. Lütfen tekrar deneyin.',
      usernameFormat: 'Kullanıcı adı 3–20 karakter; yalnızca küçük harf, rakam ve _ içerebilir.',
      invalidAvatar: 'Geçersiz avatar.',
      consentRequired: 'KVKK aydınlatma metnini okuduğunu onaylamalısın.',
      termsRequired: 'Devam etmek için kullanım koşullarını kabul etmelisin.',
      legalVersionOutdated: 'Hukuki metinler güncellendi. Lütfen uygulamayı yenileyip güncel metinleri okuyarak tekrar dene.',
      invalidUserRole: 'Geçersiz kullanıcı rolü.',
      profileExists: 'Profil zaten oluşturulmuş.',
      usernameTaken: 'Bu kullanıcı adı alınmış.',
      // 2026-11-28 (yeni)
      usernameInappropriate: 'Bu kullanıcı adı uygun değil. Lütfen başka bir kullanıcı adı seç.',
      displayNameInappropriate: 'Bu görünen ad uygun değil. Lütfen başka bir ad seç.',
      profileNotFound: 'Profil bulunamadı.',
      profileIncomplete: 'Profil bulunamadı. Lütfen kaydı tamamla.',
      reauthRequired: 'Güvenlik için şifreni yeniden girip tekrar dene.',
      insufficientXp: 'Yetersiz XP bakiyesi.',
      invalidBookId: 'Geçersiz kitap kimliği.',
      bookNotFound: 'Kitap bulunamadı.',
      // 2026-11-28 (yeni: kitap onay sistemi + kullanıcı silmesinde XP geri alma)
      bookAlreadyPending: 'Bu kitap için zaten onay bekleyen bir talebin var.',
      bookAlreadyInList: 'Bu kitap zaten kitap listende bulunuyor.',
      bookPendingReview: 'Bu kitap yönetici onayı bekliyor; bu işlem şimdilik yapılamaz.',
      bookSubmissionClosed: 'Bu kitap talebi artık beklemede değil.',
      bookDeleteInsufficientXp: 'Bu kitabı silmek için yeterli XP bakiyen yok.',
      tooManyStarts: 'Çok hızlı yeni oyun başlatıyorsun. Lütfen biraz bekleyip tekrar dene.',
      ecoAlreadyLoggedToday: 'Bu faaliyeti bugün zaten kaydettin. Yarın tekrar kaydedebilirsin.',
      friendUserNotFound: 'Bu kullanıcı adıyla bir kullanıcı bulunamadı.',
      friendSelf: 'Kendine arkadaşlık isteği gönderemezsin.',
      friendAlready: 'Zaten arkadaşsınız.',
      friendRequestAlreadySent: 'Bu kullanıcıya zaten istek gönderdin.',
      friendTooManyPending: 'Çok fazla bekleyen isteğin var.',
      friendRequestNotFound: 'İstek bulunamadı.',
      friendCannotRespond: 'Bu isteği yanıtlayamazsın.',
      friendRequestAnswered: 'İstek zaten yanıtlanmış.',
      friendLimitReached: 'Arkadaş sınırına ulaştın.',
      duelNotFound: 'Düello bulunamadı.',
      duelSelf: 'Kendine düello gönderemezsin.',
      duelFriendsOnly: 'Sadece arkadaşlarına düello gönderebilirsin.',
      duelNotEnoughQuestions: 'Bu kategoride düello için henüz yeterli soru yok. Lütfen daha sonra tekrar dene.',
      duelAlreadyOpen: 'Bu arkadaşınla açık bir düellon zaten var.',
      duelNotYours: 'Bu düello sana ait değil.',
      quizNotEnoughQuestions: 'Bu kategoride henüz yeterli soru yok. Lütfen daha sonra tekrar dene.',
      quizInvalidAnswers: 'Cevap listesi geçersiz.',
      quizSessionNotFound: 'Yarışma oturumu bulunamadı.',
      quizSessionClosed: 'Bu yarışma oturumu kapanmış.',
      gameInvalidData: 'Oyun verisi geçersiz.',
      gameSessionNotFound: 'Oyun oturumu bulunamadı.',
      emailNotVerified: 'Ödül talebi için önce e-posta adresini doğrulamalısın.',
      rewardUnavailable: 'Bu ödül şu anda mevcut değil.',
      rewardInvalidPrice: 'Ödül fiyatı geçersiz.',
      rewardOutOfStock: 'Bu ödülün stoğu tükendi.',
      claimsPending: 'Bekleyen talepler sonuçlanmadan yeni talep oluşturamazsın.',
      claimAlreadyPending: 'Bu ödül için zaten bekleyen bir talebin var.',
      // 2026-11-28 (yeni)
      socialBlocked: 'Bu kullanıcıyla şu anda etkileşim kurulamıyor.',
      blockSelf: 'Kendini engelleyemezsin.',
      reportSelf: 'Kendini şikâyet edemezsin.',
      reportLimit: 'Bugün çok fazla şikâyet gönderdin. Lütfen daha sonra tekrar dene.',
      adminUserNotFound: 'Kullanıcı bulunamadı.',
      adminInvalidProofPath: 'Kanıt dosya yolu geçersiz.',
      adminInvalidProofFile: "Kanıt dosyası geçersiz (yalnızca 5 MB'tan küçük JPG, PNG veya PDF).",
      adminClaimNotFound: 'Talep bulunamadı.',
      adminClaimNotPending: 'Yalnızca bekleyen talepler güncellenebilir.',
      adminInvalidNotificationList: 'Bildirim listesi geçersiz.',
      adminSelfRevoke: 'Kendi yönetici yetkini kaldıramazsın.',
      // 2026-11-28 (yeni)
      adminCannotDeleteAdmin: 'Yönetici hesapları panelden silinemez. Önce yönetici yetkisini kaldırın.',
      adminCannotDeleteSelf: 'Kendi hesabını panelden silemezsin.',
      adminReportNotFound: 'Şikâyet bulunamadı.',
      adminBookNotApproved: 'Yalnızca onaylanmış kitaplar bu işlemle silinebilir; bekleyen kitaplar Kitap Onayları bölümünden değerlendirilir.',
    };
    for (const [reason, msg] of Object.entries(legacy)) assert.equal(appError('internal', reason as never).message, msg, reason);
    assert.equal(appError('resource-exhausted', 'dailyBookLimit', { limit: 10 }).message, 'Bir günde en fazla 10 kitap ekleyebilirsin.');
    assert.equal(appError('failed-precondition', 'accountTooNew', { days: 7 }).message, 'Ödül talebi için hesabın en az 7 günlük olmalı.');
    // parametreli olmayan her sebep listede; parametreliler + alan doğrulama ayrıca test edildi
    const covered = new Set([...Object.keys(legacy), 'dailyBookLimit', 'accountTooNew',
      'fieldRequired', 'fieldTooShort', 'fieldTooLong', 'fieldNotInteger', 'fieldNotNumber', 'fieldOutOfRange', 'fieldInvalid']);
    assert.deepEqual(REASON_IDS.filter((r) => !covered.has(r)), []);
  });

  test('alan doğrulama mesajları önceki biçimde; detayda kararlı alan anahtarı ve tipli değerler', () => {
    const cases: [HttpsError, string, Record<string, unknown>][] = [
      [fieldError('fieldRequired', 'Kitap adı'), 'Kitap adı gerekli.', { field: 'bookTitle' }],
      [fieldError('fieldTooShort', 'Kullanıcı adı', { min: 3 }), 'Kullanıcı adı en az 3 karakter olmalı.', { field: 'username', min: 3 }],
      [fieldError('fieldTooLong', 'Not', { max: 500 }), 'Not en fazla 500 karakter olabilir.', { field: 'note', max: 500 }],
      [fieldError('fieldNotInteger', 'Sayfa sayısı'), 'Sayfa sayısı tam sayı olmalı.', { field: 'pageCount' }],
      [fieldError('fieldNotNumber', 'Mesafe (km)'), 'Mesafe (km) sayı olmalı.', { field: 'distanceKm' }],
      [fieldError('fieldOutOfRange', 'Sayfa sayısı', { min: 1, max: 5000 }), 'Sayfa sayısı 1–5000 arasında olmalı.', { field: 'pageCount', min: 1, max: 5000 }],
      [fieldError('fieldInvalid', 'Kategori'), 'Kategori geçersiz.', { field: 'category' }],
    ];
    for (const [e, msg, params] of cases) {
      assert.equal(e.code, 'invalid-argument');
      assert.equal(e.message, msg);
      assert.deepEqual(e.details, { reason: (e.details as { reason: string }).reason, params });
      assert.equal(typeof (e.details as { reason: string }).reason, 'string');
    }
    assert.deepEqual((fieldError('fieldInvalid', 'Bilinmeyen etiket').details as { params: unknown }).params, { field: 'unknown' });
  });

  test('var olan detay anahtarları korunur; kod değişmez', () => {
    const e1 = appError('failed-precondition', 'emailNotVerified', undefined, { emailNotVerified: true });
    assert.equal(e1.code, 'failed-precondition');
    assert.deepEqual(e1.details, { emailNotVerified: true, reason: 'emailNotVerified' });
    const e2 = appError('failed-precondition', 'reauthRequired', undefined, { reauth: true });
    assert.deepEqual(e2.details, { reauth: true, reason: 'reauthRequired' });
    const e3 = appError('invalid-argument', 'requestIdConflict', undefined, { requestIdConflict: true });
    assert.deepEqual(e3.details, { requestIdConflict: true, reason: 'requestIdConflict' });
    const e4 = appError('resource-exhausted', 'dailyBookLimit', { limit: 10 });
    assert.deepEqual(e4.details, { reason: 'dailyBookLimit', params: { limit: 10 } });
    assert.ok(e4 instanceof HttpsError);
  });

  test('her sebep şablonu boş olmayan bir Türkçe mesaj üretir', () => {
    for (const r of REASON_IDS) {
      const m = (REASONS[r] as (p: Record<string, unknown>) => string)({ label: 'Alan', min: 1, max: 2, limit: 3, days: 4 });
      assert.ok(m.length > 3 && !m.includes('undefined'), r);
    }
  });
});

describe('İki dilli tohum içerik', () => {
  test('36 sorunun tamamı eksiksiz İngilizce metne ve 4 İngilizce seçeneğe sahip', () => {
    assert.equal(SEED_QUESTIONS.length, 36);
    for (const q of SEED_QUESTIONS) {
      assert.ok(QUIZ_CATEGORIES.includes(q.category));
      assert.ok(q.text_en.trim().length >= 5, q.text);
      assert.equal(q.options_en.length, 4);
      assert.equal(q.options.length, 4);
      for (const o of q.options_en) assert.ok(o.trim().length > 0);
      assert.equal(new Set(q.options_en).size, 4, `yinelenen İngilizce seçenek: ${q.text_en}`);
      assert.ok(q.correctIndex >= 0 && q.correctIndex <= 3);
      assert.notEqual(q.text_en, q.text);
      assert.ok(!/[ğışĞİŞ]/.test(q.text_en.replace(/"[^"]*"|İstiklal Marşı/g, '')), `Türkçe karakter: ${q.text_en}`);
    }
    assert.deepEqual(
      Object.fromEntries(QUIZ_CATEGORIES.map((c) => [c, SEED_QUESTIONS.filter((q) => q.category === c).length])),
      { environment: 12, literature: 12, general: 12 },
    );
  });

  test('soru kimlikleri yalnızca kategori + Türkçe metinden türetilir (çeviri kimliği değiştirmez)', () => {
    const ids = SEED_QUESTIONS.map((q) => seedQuestionId(q.category, q.text));
    assert.equal(new Set(ids).size, 36);
    assert.ok(ids.every((id) => /^seed_[0-9a-f]{16}$/.test(id)));
    // Bilinen örnek: değişirse kalıcı veriyle eşleşme bozulur
    const first = SEED_QUESTIONS.find((q) => q.text === 'Örnek genel kültür sorusu 1: 1 + 10 kaç eder?')!;
    assert.equal(first.options_en[first.correctIndex], 'Result 11');
  });

  test('varsayılan ödüller iki dilli; kimlik, fiyat ve stok değişmedi', () => {
    assert.deepEqual(
      DEFAULT_REWARDS.map((r) => [r.id, r.priceXp, r.stock, r.order]),
      [['cloth_bag', 5000, 50, 1], ['tree', 10000, 50, 2], ['pet_food', 15000, 50, 3]],
    );
    for (const r of DEFAULT_REWARDS) {
      assert.ok(r.name_en.trim() && r.description_en.trim());
      assert.notEqual(r.name_en, r.name);
    }
  });
});

describe('İstemciye giden soru biçimi', () => {
  const q = {
    text: 'Soru?', options: ['a', 'b', 'c', 'd'], correctIndex: 2, explanation: 'gizli',
    text_en: 'Question?', options_en: ['A', 'B', 'C', 'D'],
  };
  test('İngilizce alanlar yalnızca eksiksizse eklenir', () => {
    assert.deepEqual(englishQuestionFields(q), { text_en: 'Question?', options_en: ['A', 'B', 'C', 'D'] });
    assert.deepEqual(englishQuestionFields({ ...q, text_en: undefined }), {});
    assert.deepEqual(englishQuestionFields({ ...q, text_en: '  ' }), {});
    assert.deepEqual(englishQuestionFields({ ...q, options_en: ['A', 'B', 'C'] }), {});
    assert.deepEqual(englishQuestionFields({ ...q, options_en: ['A', 'B', '', 'D'] }), {});
    assert.deepEqual(englishQuestionFields({ ...q, options_en: 'A,B,C,D' }), {});
    assert.deepEqual(englishQuestionFields({ text: 'Eski', options: ['a', 'b', 'c', 'd'] }), {});
  });
  test('doğru cevap ve açıklama ASLA istemci biçimine girmez (her iki dilde)', () => {
    const pub = toPublicQuestion(q as never) as unknown as Record<string, unknown>;
    assert.deepEqual(Object.keys(pub).sort(), ['options', 'options_en', 'text', 'text_en']);
    const old = toPublicQuestion({ text: 'Eski', options: ['a', 'b', 'c', 'd'], correctIndex: 1 } as never) as unknown as Record<string, unknown>;
    assert.deepEqual(Object.keys(old).sort(), ['options', 'text']);
  });
});
