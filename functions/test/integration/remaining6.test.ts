/**
 * Aşama 2.5 kalan teknik işler (2026-12-03, 4. oturum) — YALNIZCA izole emulator.
 *  - Kitap reddinde yapılandırılmış kategori + isteğe bağlı açıklama.
 *  - Koşul etkinleştirme dry-run'ı (salt okunur).
 *  - Zamanlanmış saklama görevinin gövdesi (yalnızca izole projede çalışır).
 */
import { describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { resolve } from 'node:path';
import { adminDb, createTestUser, expectCallError, makeAdmin, PROJECT_ID, rid, TestUser } from './helpers';
import { planTermsActivation } from '../../scripts/terms-activation-dry-run';
import { runScheduledRetention } from '../../src/lib/scheduledRetention';

const review = 'Bu kitap çevre bilinci ve okuma alışkanlığı hakkında çok şey öğretti, herkese tavsiye ederim.';
const submit = (u: TestUser, title: string) => u.call<any>('addBook', { requestId: rid(), title, author: 'Kalan Yazar', pages: 120, review });
const DAY = 86_400_000;

describe('Kitap reddi — kategori + isteğe bağlı açıklama', () => {
  test('kategori yeterliyse açıklamasız ret; kategori yok veya "other" ise açıklama zorunlu', async () => {
    const admin = await createTestUser();
    await makeAdmin(admin);
    const u = await createTestUser();
    const a = await submit(u, 'Ret Kitabı A');
    const b = await submit(u, 'Ret Kitabı B');
    const c = await submit(u, 'Ret Kitabı C');
    await expectCallError(admin.call('adminReviewBook', { uid: u.uid, bookId: a.bookId, decision: 'reject' }), 'invalid-argument');
    await expectCallError(admin.call('adminReviewBook', { uid: u.uid, bookId: a.bookId, decision: 'reject', reasonCode: 'other' }), 'invalid-argument');
    await expectCallError(admin.call('adminReviewBook', { uid: u.uid, bookId: a.bookId, decision: 'reject', reasonCode: 'uydurma', reason: 'Geçerli' }), 'invalid-argument');
    await admin.call('adminReviewBook', { uid: u.uid, bookId: a.bookId, decision: 'reject', reasonCode: 'duplicateRecord' });
    await admin.call('adminReviewBook', { uid: u.uid, bookId: b.bookId, decision: 'reject', reasonCode: 'other', reason: 'Bilgiler eksik' });
    await admin.call('adminReviewBook', { uid: u.uid, bookId: c.bookId, decision: 'reject', reason: 'Eski panel: yalnızca açıklama' });
    const doc = async (id: string) => (await adminDb.doc(`users/${u.uid}/books/${id}`).get()).data()!;
    const da = await doc(a.bookId);
    assert.equal(da.status, 'rejected');
    assert.equal(da.rejectReason, null);
    assert.equal(da.rejectReasonCode, 'duplicateRecord');
    assert.equal((await doc(b.bookId)).rejectReason, 'Bilgiler eksik');
    const dc = await doc(c.bookId);
    assert.equal(dc.rejectReason, 'Eski panel: yalnızca açıklama');
    assert.ok(!('rejectReasonCode' in dc), 'kategori uydurulmaz');
    const audit = await adminDb.collection('adminAudit').where('action', '==', 'reject_book').where('bookId', '==', a.bookId).get();
    assert.equal(audit.docs[0].data().reasonCode, 'duplicateRecord');
    const list = await admin.call<any>('adminListBookSubmissions', { status: 'rejected' });
    assert.ok(list.items.some((x: any) => x.bookId === a.bookId && x.rejectReasonCode === 'duplicateRecord'));
  });
});

describe('Koşul etkinleştirme dry-run (salt okunur)', () => {
  test('engellenecek kullanıcıları sayar, bekleyen talepleri iptal etmez, hiçbir şey yazmaz; bugün hazır değil', async () => {
    const accepted = await createTestUser();
    await adminDb.doc(`users/${accepted.uid}`).update({ 'consents.termsSeq': 1 });
    await createTestUser();
    const before = (await adminDb.collection('legalState').get()).size;
    const usersBefore = (await adminDb.collection('users').get()).size;
    const r = await planTermsActivation(adminDb, { version: 'kalan-t1', seq: 1, requiredSeq: 1, effectiveDate: null }, resolve(__dirname, '../../../..'));
    assert.deepEqual(r.proposalProblems, []);
    assert.ok(r.users.accepted >= 1);
    assert.ok(r.users.wouldBeBlocked >= 1);
    assert.equal(r.users.total, usersBefore);
    assert.equal(r.legalState.matches, false, 'ayna belgesi yazılmadı');
    assert.deepEqual(r.legalState.expected, { termsVersion: 'kalan-t1', termsSeq: 1, requiredTermsSeq: 1 });
    assert.equal(r.readyForActivation, false, 'sunucu/istemci yapılandırması etkin değil');
    assert.equal((await adminDb.collection('legalState').get()).size, before, 'yazma yok');
    const bad = await planTermsActivation(adminDb, { version: 'x', seq: 1, requiredSeq: 2, effectiveDate: null }, resolve(__dirname, '../../../..'));
    assert.deepEqual(bad.proposalProblems, ['requiredSeq']);
  });
});

describe('Zamanlanmış saklama görevi gövdesi (izole)', () => {
  test('izole projede 1 yılı dolan silinmiş-kullanıcı düello kaydını siler ve aylık raporu üretir; başka projede reddeder', async () => {
    const id = `sched_${Date.now().toString(36)}`;
    await adminDb.doc(`duelSessions/${id}`).set({ uidA: 'deleted_s1', uidB: 'deleted_s2_x', status: 'completed', participantDeleted: true, participantDeletedAtMs: Date.now() - 400 * DAY });
    const r = await runScheduledRetention(Date.now(), PROJECT_ID);
    assert.ok(r.purged.sessions >= 1);
    assert.equal((await adminDb.doc(`duelSessions/${id}`).get()).exists, false);
    assert.ok(r.review.quizSession && r.review.deletedDuelSession && typeof r.review.rewardClaim.needsReview === 'number');
    await assert.rejects(runScheduledRetention(Date.now(), 'demo-eko-okur'));
    await assert.rejects(runScheduledRetention(Date.now(), 'your-firebase-project-id'));
  });
});
