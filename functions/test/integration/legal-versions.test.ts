/**
 * T-1 / T-2 (2026-11-30): hukuki sürüm geçmişi (`users/{uid}/legalEvents`), koşulların YÜRÜRLÜKTE OLMAMASI, açık rızanın
 * bağımsızlığı, yeniden bilgilendirme çağrısı ve istemci erişim güvenliği. YALNIZCA izole emulator (helpers.ts fail-closed).
 */
import { describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { addDoc, collection, connectFirestoreEmulator, getDocs, getFirestore, terminate } from 'firebase/firestore';
import { adminDb, createTestUser, expectCallError, TestUser, userDoc } from './helpers';

const register = (u: TestUser, extra: Record<string, unknown> = {}) =>
  u.call('completeRegistration', {
    username: u.username,
    displayName: 'Hukuk Testi',
    kvkkNoticeAcknowledged: true,
    explicitConsent: false,
    ...extra,
  });

async function events(uid: string) {
  const s = await adminDb.collection(`users/${uid}/legalEvents`).get();
  return s.docs.map((d) => d.data()).sort((a, b) => a.at.toMillis() - b.at.toMillis() || String(a.type).localeCompare(String(b.type)));
}

describe('T-1/T-2 — hukuki kayıt geçmişi (izole)', () => {
  test('kayıt: aydınlatma bildirimi olayı yazılır; açık rıza yoksa rıza olayı yok; taslak koşul kabulü KAYDEDİLMEZ', async () => {
    const u = await createTestUser({ register: false });
    await register(u, { kvkkNoticeLanguage: 'tr', termsAccepted: true, termsVersion: '2026-12-draft', termsLanguage: 'tr' });
    const c = (await userDoc(u.uid)).consents;
    assert.ok(!('termsVersion' in c) && !('termsAcceptedAt' in c) && !('termsLanguage' in c));
    const ev = await events(u.uid);
    assert.deepEqual(ev.map((e) => [e.type, e.document, e.version, e.language, e.source]), [
      ['notice_acknowledged', 'kvkkNotice', '2026-11-v1', 'tr', 'registration'],
    ]);
    assert.ok(ev[0].at.isEqual(c.kvkkNoticeAcknowledgedAt), 'olay ve profil aynı sunucu zamanı');
  });

  test('eski istemci sürüm göndermez → kabul; eski sürüm gönderirse reddedilir ve profil OLUŞMAZ', async () => {
    const u = await createTestUser({ register: false });
    await expectCallError(register(u, { kvkkNoticeVersion: '2025-01-v0' }), 'failed-precondition');
    assert.equal((await adminDb.doc(`users/${u.uid}`).get()).exists, false);
    assert.equal((await events(u.uid)).length, 0);
    await register(u, { kvkkNoticeVersion: '2026-11-v1' });
    assert.equal((await events(u.uid)).length, 1);
  });

  test('açık rıza verme/geri alma: önceki durum birebir kopyalanır, geri alma tarihi yazılır, aydınlatma kaydı değişmez', async () => {
    const u = await createTestUser({ register: false });
    await register(u, { explicitConsent: true, kvkkNoticeLanguage: 'en', explicitConsentLanguage: 'en' });
    const c0 = (await userDoc(u.uid)).consents;
    await u.call('updateConsent', { explicitConsent: false, explicitConsentLanguage: 'tr' });
    const c1 = (await userDoc(u.uid)).consents;
    assert.equal(c1.explicitConsent, false);
    assert.ok(c1.explicitConsentWithdrawnAt);
    assert.ok(c1.kvkkNoticeAcknowledgedAt.isEqual(c0.kvkkNoticeAcknowledgedAt));
    assert.equal(c1.kvkkNoticeLanguage, 'en');
    await u.call('updateConsent', { explicitConsent: true, explicitConsentLanguage: 'en' });
    const c2 = (await userDoc(u.uid)).consents;
    assert.ok(!('explicitConsentWithdrawnAt' in c2), 'yeniden rıza: güncel durumda geri alma tarihi yok');
    const ev = await events(u.uid);
    assert.deepEqual(
      ev.filter((e) => e.type !== 'state_snapshot').map((e) => [e.type, e.language]),
      [
        ['consent_given', 'en'],
        ['notice_acknowledged', 'en'],
        ['consent_withdrawn', 'tr'],
        ['consent_given', 'en'],
      ],
    );
    const snaps = ev.filter((e) => e.type === 'state_snapshot');
    assert.equal(snaps.length, 2);
    // Kopya birebir: ilk kopya = kayıttaki durum; ikinci kopya = geri alma sonrası durum (geri alma tarihi dahil).
    assert.deepEqual(JSON.stringify(snaps[0].previous), JSON.stringify(c0));
    assert.ok(snaps[1].previous.explicitConsentWithdrawnAt.isEqual(c1.explicitConsentWithdrawnAt));
  });

  test('dil değişimi tek başına kayıtları değiştirmez (çağrı yok → olay yok); geçersiz dil reddedilir, olay yazılmaz', async () => {
    const u = await createTestUser({ register: false });
    await register(u, { kvkkNoticeLanguage: 'tr' });
    const n = (await events(u.uid)).length;
    await expectCallError(u.call('updateConsent', { explicitConsent: true, explicitConsentLanguage: 'de' }), 'invalid-argument');
    assert.equal((await events(u.uid)).length, n);
  });

  test('yeniden bilgilendirme: güncel kullanıcıda idempotent (olay yok); taslak koşul ve eski sürüm reddedilir', async () => {
    const u = await createTestUser();
    const before = await events(u.uid);
    assert.deepEqual(await u.call('acknowledgeLegalUpdate', { document: 'kvkkNotice', version: '2026-11-v1', language: 'tr' }), {
      ok: true,
      alreadyCurrent: true,
    });
    await expectCallError(u.call('acknowledgeLegalUpdate', { document: 'terms', version: '2026-12-draft' }), 'failed-precondition');
    await expectCallError(u.call('acknowledgeLegalUpdate', { document: 'kvkkNotice', version: '2025-01-v0' }), 'failed-precondition');
    await expectCallError(u.call('acknowledgeLegalUpdate', { document: 'explicitConsent', version: '2026-11-v1' }), 'invalid-argument');
    assert.equal((await events(u.uid)).length, before.length);
  });

  test('istemci legalEvents okuyamaz/yazamaz (sahip dahil); başkasının geçmişine dokunulamaz', async () => {
    const a = await createTestUser();
    const [host, port] = process.env.FIRESTORE_EMULATOR_HOST!.split(':');
    const dbA = getFirestore(a.app);
    connectFirestoreEmulator(dbA, host, Number(port));
    try {
      await assert.rejects(getDocs(collection(dbA, `users/${a.uid}/legalEvents`)));
      await assert.rejects(addDoc(collection(dbA, `users/${a.uid}/legalEvents`), { type: 'terms_accepted', version: 'x' }));
    } finally {
      await terminate(dbA);
    }
    assert.equal((await events(a.uid)).length, 1);
  });
});
