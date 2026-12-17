/**
 * Kitap onay sistemi + kullanıcı silmesinde XP geri alma (2026-11-28) — YALNIZCA izole emulator.
 */
import { after, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { collection, connectFirestoreEmulator, doc, Firestore, getDoc, getDocs, getFirestore, terminate, updateDoc } from 'firebase/firestore';
import { addApprovedBook, adminDb, bookApprover, createTestUser, expectCallError, rid, TestUser, userDoc } from './helpers';
import { bookKey } from '../../src/lib/rules';
import { periods, weekKey } from '../../src/lib/time';

const clients: Firestore[] = [];
const cdb = (u: TestUser) => {
  const [host, port] = process.env.FIRESTORE_EMULATOR_HOST!.split(':');
  const db = getFirestore(u.app);
  connectFirestoreEmulator(db, host, Number(port));
  clients.push(db);
  return db;
};
after(async () => {
  for (const db of clients) await terminate(db);
});

const review = 'Bu kitap çevre bilinci ve okuma alışkanlığı hakkında çok şey öğretti, herkese tavsiye ederim.';
const submit = (u: TestUser, title: string, pages = 120, author = 'Onay Yazar', extra: Record<string, unknown> = {}) =>
  u.call<any>('addBook', { requestId: rid(), title, author, pages, review, ...extra });
const approve = async (u: TestUser, bookId: string) =>
  (await bookApprover()).call<any>('adminReviewBook', { uid: u.uid, bookId, decision: 'approve' });
const reject = async (u: TestUser, bookId: string, reason = 'Kitap bilgileri doğrulanamadı') =>
  (await bookApprover()).call<any>('adminReviewBook', { uid: u.uid, bookId, decision: 'reject', reason });
const book = async (u: TestUser, id: string) => (await adminDb.doc(`users/${u.uid}/books/${id}`).get()).data()!;
const ledgerOf = async (u: TestUser) => (await adminDb.collection(`users/${u.uid}/ledger`).get()).docs.map((d) => d.data());
const profile = async (u: TestUser) => (await adminDb.doc(`publicProfiles/${u.uid}`).get()).data()!;
const audits = async (action: string, uid: string) =>
  (await adminDb.collection('adminAudit').where('action', '==', action).where('target', '==', uid).get()).docs.map((d) => d.data());

/** Bekleyen gönderimi geçmiş bir güne taşır (izole test verisi; gerçek kullanıcı tarih gönderemez). */
async function backdate(u: TestUser, id: string, day: string) {
  const wk = periods(new Date(`${day}T12:00:00+03:00`)).weekKey;
  await adminDb.doc(`users/${u.uid}/books/${id}`).update({ dayKey: day, weekKey: wk });
  return wk;
}

describe('Gönderim (onay bekliyor)', () => {
  test('XP, istatistik, görev, rozet, sıralama DEĞİŞMEZ; tarih sunucuda belirlenir; istemci tarih/durum gönderemez', async () => {
    const u = await createTestUser();
    const before = await userDoc(u.uid);
    const profBefore = await profile(u);
    const r = await submit(u, 'Bekleyen Kitap', 250, 'Onay Yazar', { dayKey: '2020-01-01', status: 'approved', xpAwarded: 999 });
    assert.equal(r.status, 'pending');
    assert.equal(r.xpAwarded, 0);
    assert.equal(r.baseXp, 60);
    const b = await book(u, r.bookId);
    assert.equal(b.status, 'pending');
    assert.equal(b.xpAwarded, 0);
    assert.equal(b.dayKey, periods(new Date()).dayKey, 'gönderim günü sunucu saatinden (Türkiye)');
    assert.ok(b.submittedAt);
    assert.equal(b.username, u.username);
    const afterDoc = await userDoc(u.uid);
    assert.equal(afterDoc.totalXp, before.totalXp);
    assert.equal(afterDoc.spendableXp, before.spendableXp);
    assert.deepEqual(afterDoc.counters, before.counters);
    assert.deepEqual(afterDoc.badges, before.badges);
    assert.notDeepEqual(afterDoc.bookStats, { active: 1, activeEligible: 1 });
    assert.deepEqual(await profile(u), profBefore);
    assert.equal((await ledgerOf(u)).length, 0);
    const week = (await adminDb.doc(`users/${u.uid}/periods/w_${weekKey(new Date())}`).get()).data();
    assert.ok(!week || !week.eligibleBooks, 'görev ilerlemesi yok');
  });

  test('zorunlu alanlar: boş, yalnızca boşluk/noktalama ad veya yazar ve geçersiz sayfa reddedilir', async () => {
    const u = await createTestUser();
    for (const [title, author, pages] of [
      ['', 'Yazar', 100], ['   ', 'Yazar', 100], ['Kitap', '', 100], ['Kitap', '   ', 100], ['...', 'Yazar', 100],
      ['Kitap', '— !', 100], ['Kitap', 'Yazar', 0], ['Kitap', 'Yazar', 5001],
    ] as const) {
      await expectCallError(u.call('addBook', { requestId: rid(), title, author, pages, review }), 'invalid-argument');
    }
    await expectCallError(u.call('addBook', { requestId: rid(), title: 'Kitap', pages: 100, review }), 'invalid-argument');
    assert.equal((await adminDb.collection(`users/${u.uid}/books`).get()).size, 0);
  });

  test('kullanıcı başkasının kitap taleplerini okuyamaz; kendi talebinin durumunu/XP\'sini yazamaz; rezervasyonları göremez', async () => {
    const u = await createTestUser();
    const other = await createTestUser();
    const r = await submit(u, 'Gizli Talep');
    await assert.rejects(getDoc(doc(cdb(other), `users/${u.uid}/books/${r.bookId}`)));
    await assert.rejects(getDocs(collection(cdb(other), `users/${u.uid}/books`)));
    const own = cdb(u);
    assert.equal((await getDoc(doc(own, `users/${u.uid}/books/${r.bookId}`))).data()!.status, 'pending');
    await assert.rejects(updateDoc(doc(own, `users/${u.uid}/books/${r.bookId}`), { status: 'approved' }));
    await assert.rejects(updateDoc(doc(own, `users/${u.uid}/books/${r.bookId}`), { xpAwarded: 500 }));
    await assert.rejects(getDocs(collection(own, `users/${u.uid}/bookPending`)));
    await expectCallError(other.call('cancelBookSubmission', { bookId: r.bookId }), 'not-found');
    await expectCallError(u.call('updateBook', { bookId: r.bookId, title: 'X', author: 'Y', pages: 4000, review }), 'failed-precondition');
    assert.equal((await book(u, r.bookId)).pages, 120);
  });
});

describe('Yetki', () => {
  test('yönetici olmayan kitap onaylayamaz, reddedemez, listeleyemez, sayamaz', async () => {
    const u = await createTestUser();
    const r = await submit(u, 'Yetki Kitabı');
    for (const caller of [u, await createTestUser()]) {
      await expectCallError(caller.call('adminReviewBook', { uid: u.uid, bookId: r.bookId, decision: 'approve' }), 'permission-denied');
      await expectCallError(caller.call('adminReviewBook', { uid: u.uid, bookId: r.bookId, decision: 'reject', reason: 'Neden' }), 'permission-denied');
      await expectCallError(caller.call('adminListBookSubmissions', { status: 'pending' }), 'permission-denied');
      await expectCallError(caller.call('adminBookSubmissionCount'), 'permission-denied');
    }
    assert.equal((await book(u, r.bookId)).status, 'pending');
    assert.equal((await userDoc(u.uid)).totalXp, 0);
  });
});

describe('Onay ve ret', () => {
  test('onay mevcut kuralları uygular (XP, istatistik, sayaç, görev, sıralama); liste/sayaç/denetim; çift onay XP vermez', async () => {
    const u = await createTestUser();
    const a = await submit(u, 'Onay Kitabı A', 250);
    const b = await submit(u, 'Onay Kitabı B', 120);
    const admin = await bookApprover();
    const pend = (await admin.call<any>('adminListBookSubmissions', { status: 'pending' })).items;
    const mine = pend.filter((x: any) => x.uid === u.uid);
    assert.deepEqual(mine.map((x: any) => x.title).sort(), ['Onay Kitabı A', 'Onay Kitabı B']);
    assert.equal(mine.find((x: any) => x.bookId === a.bookId).baseXp, 60);
    assert.equal(mine[0].username, u.username);
    assert.ok((await admin.call<any>('adminBookSubmissionCount')).pending >= 2);

    const [r1, r2] = await Promise.all([approve(u, a.bookId), approve(u, a.bookId)]);
    assert.deepEqual([r1.alreadyDecided, r2.alreadyDecided].sort(), [false, true], 'eşzamanlı çift onay: tek uygulama');
    assert.equal((await userDoc(u.uid)).totalXp, 60);
    const rb = await approve(u, b.bookId);
    assert.equal(rb.xpAwarded, 40);
    const d = await userDoc(u.uid);
    assert.equal(d.totalXp, 60 + 40 + 30, '100 kitap XP + haftalık 2 kitap görevi');
    assert.equal(d.spendableXp, d.totalXp);
    assert.deepEqual(d.bookStats, { active: 2, activeEligible: 2 });
    assert.equal(d.counters.books, 2);
    assert.equal(d.counters.eligibleBooks, 2);
    const p = await profile(u);
    assert.equal(p.totalXp, d.totalXp);
    assert.equal(p.weeklyXp, d.totalXp);
    assert.equal(p.weekKey, weekKey(new Date()));
    assert.equal((await ledgerOf(u)).filter((e) => e.category === 'book').length, 2);
    const ba = await book(u, a.bookId);
    assert.equal(ba.status, 'approved');
    assert.equal(ba.xpAwarded, 60);
    assert.equal(ba.decisionSeen, false);
    assert.equal((await audits('approve_book', u.uid)).length, 2);
    assert.equal((await approve(u, a.bookId)).alreadyDecided, true);
    assert.equal((await userDoc(u.uid)).totalXp, d.totalXp);
    await expectCallError(reject(u, a.bookId), 'failed-precondition');
    const approvedList = (await admin.call<any>('adminListBookSubmissions', { status: 'approved' })).items;
    assert.ok(approvedList.some((x: any) => x.bookId === a.bookId && x.xpAwarded === 60));
  });

  test('ret gerekçesi zorunlu; XP yok; gerekçe kullanıcıya görünür; düzeltilip yeniden gönderilebilir', async () => {
    const u = await createTestUser();
    const r = await submit(u, 'Ret Kitabı');
    const admin = await bookApprover();
    await expectCallError(admin.call('adminReviewBook', { uid: u.uid, bookId: r.bookId, decision: 'reject' }), 'invalid-argument');
    await expectCallError(admin.call('adminReviewBook', { uid: u.uid, bookId: r.bookId, decision: 'reject', reason: 'x' }), 'invalid-argument');
    await expectCallError(admin.call('adminReviewBook', { uid: u.uid, bookId: r.bookId, decision: 'maybe' }), 'invalid-argument');
    await reject(u, r.bookId, 'Sayfa sayısı hatalı görünüyor');
    const b = (await getDoc(doc(cdb(u), `users/${u.uid}/books/${r.bookId}`))).data()!;
    assert.equal(b.status, 'rejected');
    assert.equal(b.rejectReason, 'Sayfa sayısı hatalı görünüyor');
    assert.equal(b.decisionSeen, false);
    assert.equal((await userDoc(u.uid)).totalXp, 0);
    assert.equal((await audits('reject_book', u.uid))[0].reason, 'Sayfa sayısı hatalı görünüyor');
    await expectCallError(approve(u, r.bookId), 'failed-precondition');
    assert.equal((await reject(u, r.bookId)).alreadyDecided, true);
    // Düzeltilip yeniden gönderilir → onaylanınca XP kazanılır
    const again = await submit(u, 'Ret Kitabı', 250);
    assert.equal(again.duplicate, false);
    assert.equal((await approve(u, again.bookId)).xpAwarded, 60);
    // Görüldü işareti yalnızca kendi kitaplarında
    await createTestUser().then((o) => o.call('markBookDecisionsSeen', { bookIds: [r.bookId] }));
    assert.equal((await book(u, r.bookId)).decisionSeen, false);
    assert.equal((await u.call<any>('markBookDecisionsSeen', { bookIds: [r.bookId, again.bookId] })).updated, 2);
    assert.equal((await book(u, r.bookId)).decisionSeen, true);
  });

  test('iptal ücretsizdir; eşzamanlı onay ve iptalde veri tutarlı kalır; iptal edilen yeniden gönderilebilir', async () => {
    for (let i = 0; i < 3; i++) {
      const u = await createTestUser();
      const r = await submit(u, `Yarış Kitabı ${i}`, 250);
      const [ap, ca] = await Promise.allSettled([approve(u, r.bookId), u.call<any>('cancelBookSubmission', { bookId: r.bookId })]);
      const b = await book(u, r.bookId);
      const d = await userDoc(u.uid);
      if (b.status === 'approved') {
        assert.equal(ap.status, 'fulfilled');
        assert.equal(ca.status, 'rejected');
        assert.equal(d.totalXp, 60);
        assert.deepEqual(d.bookStats, { active: 1, activeEligible: 1 });
      } else {
        assert.equal(b.status, 'cancelled');
        assert.equal(ca.status, 'fulfilled');
        assert.equal(ap.status, 'rejected');
        assert.equal(d.totalXp, 0);
        assert.equal((await ledgerOf(u)).length, 0);
        const again = await submit(u, `Yarış Kitabı ${i}`, 250);
        assert.equal(again.duplicate, false, 'iptal edilen talep yeniden gönderilebilir');
      }
    }
    const u = await createTestUser();
    const r = await submit(u, 'İptal Kitabı');
    assert.equal((await u.call<any>('cancelBookSubmission', { bookId: r.bookId })).alreadyCancelled, false);
    assert.equal((await u.call<any>('cancelBookSubmission', { bookId: r.bookId })).alreadyCancelled, true);
    await expectCallError(approve(u, r.bookId), 'failed-precondition');
  });
});

describe('Aynı kitabın tekrar eklenmesi', () => {
  test('aynı kitabın ikinci bekleyen talebi (yazım oyunlarıyla da) oluşmaz; eşzamanlı gönderimde tek talep', async () => {
    const u = await createTestUser();
    await submit(u, 'Suç ve Ceza', 300, 'Fyodor Dostoyevski');
    for (const [t, a] of [['SUÇ VE CEZA', 'fyodor dostoyevski'], ['S.u.ç  ve-Ceza', 'Fyodor Dostoyevski'], ['Suc ve Ceza', 'Fyodor​Dostoyevski']]) {
      await expectCallError(submit(u, t, 999, a), 'already-exists');
    }
    const v = await createTestUser();
    const res = await Promise.allSettled([submit(v, 'Eşzamanlı Kitap'), submit(v, 'EŞZAMANLI KİTAP'), submit(v, 'Eszamanli Kitap')]);
    assert.equal(res.filter((x) => x.status === 'fulfilled').length, 1);
    const pending = (await adminDb.collection(`users/${v.uid}/books`).get()).docs.filter((d) => d.data().status === 'pending');
    assert.equal(pending.length, 1);
  });

  test('onaylı kitap yeniden eklenirse XP yok; silip yeniden eklemek ve sayfa değiştirmek XP kazandırmaz', async () => {
    const u = await createTestUser();
    const a = await addApprovedBook(u, { requestId: rid(), title: 'Tutunamayanlar', author: 'Oğuz Atay', pages: 250, review });
    assert.equal(a.xpAwarded, 60);
    // 2026-11-28 D10 (BİLİNÇLİ DEĞİŞİKLİK): onaylı kitap AKTİFKEN aynı kitap (farklı yazım/sayfa) gönderilemez.
    await expectCallError(submit(u, 'TUTUNAMAYANLAR', 700, 'Oguz Atay'), 'already-exists');
    const del = await u.call<any>('deleteBook', { bookId: a.bookId });
    assert.equal(del.xpRevoke.revokedTotal, 60);
    const re = await addApprovedBook(u, { requestId: rid(), title: 'T.u.t.u.n.a.m.a.y.a.n.l.a.r', author: 'OĞUZ ATAY', pages: 40, review });
    assert.equal(re.duplicate, true);
    assert.equal(re.xpAwarded, 0);
    assert.equal((await userDoc(u.uid)).totalXp, 0);
  });

  test('eski kayıtlar: v2 anahtarı olmayan onaylı kitap da eşleşir; yazarsız eski kayıt yalnızca uyarı (otomatik birleştirilmez)', async () => {
    const u = await createTestUser();
    // Onay sisteminden önceki kayıtlar (izole test verisi): status/key2 yok; biri yazarsız.
    // 2026-11-28 D10: aktif kitabın ikinci kopyası artık engellendiği için eski kayıt SİLİNMİŞ olarak kurulur (silinmiş
    // kitabın yeniden eklenmesi yinelenen/0 XP olarak sürer; v2 anahtarı olmayan eski kayıtla eşleşme aynen doğrulanır).
    await adminDb.doc(`users/${u.uid}/books/legacy1`).set({ title: 'Eski Kitap', author: 'Eski Yazar', pages: 200, deleted: true, xpAwarded: 60, key: bookKey('Eski Kitap', 'Eski Yazar') });
    await adminDb.doc(`users/${u.uid}/bookKeys/${bookKey('Eski Kitap', 'Eski Yazar')}`).set({ bookId: 'legacy1', source: 'add', xpAwarded: true });
    await adminDb.doc(`users/${u.uid}/books/legacy2`).set({ title: 'Yazarsız Kitap', pages: 200, deleted: false, xpAwarded: 60 });
    const manip = await submit(u, 'E.s.k.i  KİTAP', 200, 'eski-yazar');
    assert.equal(manip.duplicate, true, 'v1 anahtarı farklı ama sadeleştirilmiş ad+yazar aynı');
    const amb = await submit(u, 'Yazarsız Kitap', 200, 'Gerçek Yazar');
    assert.equal(amb.duplicate, false);
    assert.equal(amb.possibleDuplicate, true);
    const listed = (await (await bookApprover()).call<any>('adminListBookSubmissions', { status: 'pending' })).items.find((x: any) => x.bookId === amb.bookId);
    assert.equal(listed.possibleDuplicate, true);
    assert.equal((await approve(u, amb.bookId)).xpAwarded, 60, 'yönetici onaylarsa XP verilir (otomatik yinelenen sayılmaz)');
    const legacy2 = await book(u, 'legacy2');
    assert.equal(legacy2.author, undefined, 'eski kayda sahte yazar yazılmaz');
    assert.equal(legacy2.status, undefined, 'eski kayıt yeniden onaya gönderilmez');
  });
});

describe('Günlük ve haftalık XP — gönderim tarihi esas', () => {
  test('farklı günlerde gönderilip aynı gün onaylanan kitaplar kendi günlerinin sınırına; onay sırası toplamı değiştirmez', async () => {
    const totals: number[][] = [];
    for (const order of [[0, 1, 2], [2, 1, 0]]) {
      const u = await createTestUser();
      const ids = [
        (await submit(u, 'Gün Bir A', 250)).bookId,
        (await submit(u, 'Gün Bir B', 250)).bookId,
        (await submit(u, 'Gün İki A', 250)).bookId,
      ];
      const w1 = await backdate(u, ids[0], '2026-01-05');
      await backdate(u, ids[1], '2026-01-05');
      const w2 = await backdate(u, ids[2], '2026-01-06');
      assert.equal(w1, w2);
      const profBefore = await profile(u);
      for (const i of order) await approve(u, ids[i]);
      const day1 = (await adminDb.doc(`users/${u.uid}/periods/d_2026-01-05`).get()).data()!;
      const day2 = (await adminDb.doc(`users/${u.uid}/periods/d_2026-01-06`).get()).data()!;
      assert.equal(day1.xp.book, 100, 'aynı gün: 60 + 40 (sınır)');
      assert.equal(day2.xp.book, 60, 'ayrı günün kendi sınırı');
      const week = (await adminDb.doc(`users/${u.uid}/periods/w_${w1}`).get()).data()!;
      assert.equal(week.xp, 160 + 30, 'kitapların haftasına işlendi (+ o haftanın 2 kitap görevi)');
      assert.equal(week.eligibleBooks, 3);
      const today = (await adminDb.doc(`users/${u.uid}/periods/d_${periods(new Date()).dayKey}`).get()).data();
      assert.ok(!today?.xp?.book, 'onay gününün sınırı kullanılmaz');
      const p = await profile(u);
      assert.equal(p.weeklyXp ?? 0, profBefore.weeklyXp ?? 0, 'geçmiş hafta güncel haftanın sıralamasını etkilemez');
      assert.equal(p.weekKey ?? '', profBefore.weekKey ?? '');
      const d = await userDoc(u.uid);
      assert.equal(d.totalXp, 190);
      assert.equal(p.totalXp, 190, 'genel sıralama güncellenir');
      totals.push([day1.xp.book, day2.xp.book, d.totalXp]);
    }
    assert.deepEqual(totals[0], totals[1], 'onay sırası günlük/haftalık toplamları değiştirmez');
  });

  test('gönderim günü bugünse onay bugünün sınırını ve güncel haftalık sıralamayı kullanır; kitap sınırı diğer kaynaklardan ayrı', async () => {
    const u = await createTestUser();
    await u.call('logEcoActivity', { requestId: rid(), type: 'walk', distanceKm: 3 });
    const r = await addApprovedBook(u, { requestId: rid(), title: 'Bugün Kitabı', author: 'Y', pages: 250, review });
    assert.equal(r.xpAwarded, 60);
    const day = (await adminDb.doc(`users/${u.uid}/periods/d_${periods(new Date()).dayKey}`).get()).data()!;
    assert.equal(day.xp.book, 60);
    assert.equal(day.xp.eco, 10);
    const p = await profile(u);
    assert.equal(p.weekKey, weekKey(new Date()));
    assert.equal(p.weeklyXp, 70 + (day.xp.quest ?? 0));
  });
});

describe('Kullanıcının kendi kitabını silmesi (XP geri alınır)', () => {
  test('yetersiz bakiye: silinmez, bakiye/gerekli/eksik döner; yeterli bakiye: XP ve sıralama düşer; 0 XP doğrudan silinir', async () => {
    const u = await createTestUser();
    const a = await addApprovedBook(u, { requestId: rid(), title: 'Silinecek Kitap', author: 'Y', pages: 250, review });
    const z = await addApprovedBook(u, { requestId: rid(), title: 'Kısa Kitap', author: 'Y', pages: 20, review });
    assert.equal(z.xpAwarded, 0);
    await adminDb.doc(`users/${u.uid}`).update({ spendableXp: 25 }); // XP harcanmış gibi (izole veri)
    const pv = await u.call<any>('previewDeleteBook', { bookId: a.bookId });
    assert.deepEqual([pv.earned, pv.spendableXp, pv.missing, pv.canDelete], [60, 25, 35, false]);
    try {
      await u.call('deleteBook', { bookId: a.bookId });
      assert.fail('silinmemeliydi');
    } catch (e: any) {
      assert.equal(e.code, 'functions/failed-precondition');
      assert.equal(e.details.reason, 'bookDeleteInsufficientXp');
      assert.deepEqual([e.details.balance, e.details.required, e.details.missing], [25, 60, 35]);
    }
    assert.equal((await book(u, a.bookId)).deleted, false);
    assert.equal((await userDoc(u.uid)).spendableXp, 25);
    const zd = await u.call<any>('deleteBook', { bookId: z.bookId });
    assert.equal(zd.deleted, true);
    assert.equal(zd.xpRevoke.earned, 0);

    await adminDb.doc(`users/${u.uid}`).update({ spendableXp: 60 });
    const before = await userDoc(u.uid);
    const profBefore = await profile(u);
    const res = await Promise.all([u.call<any>('deleteBook', { bookId: a.bookId }), u.call<any>('deleteBook', { bookId: a.bookId })]);
    assert.deepEqual(res.map((x) => x.alreadyDeleted).sort(), [false, true], 'eşzamanlı çift silme: tek düşüm');
    const d = await userDoc(u.uid);
    assert.equal(d.spendableXp, 0, 'bakiye negatif değil');
    assert.equal(d.totalXp, before.totalXp - 60);
    assert.deepEqual(d.badges, before.badges);
    assert.deepEqual(d.counters, before.counters);
    const p = await profile(u);
    assert.equal(p.totalXp, profBefore.totalXp - 60);
    assert.equal(p.weeklyXp, profBefore.weeklyXp - 60);
    const rev = (await ledgerOf(u)).filter((e) => e.reason === 'revoke:user');
    assert.equal(rev.length, 1);
    assert.equal(rev[0].amount, -60);
  });

  test('bekleyen talep silinemez (iptal edilir); reddedilen talep XP etkisi olmadan listeden kaldırılır', async () => {
    const u = await createTestUser();
    const p = await submit(u, 'Bekleyen Silme');
    await expectCallError(u.call('deleteBook', { bookId: p.bookId }), 'failed-precondition');
    const r = await submit(u, 'Reddedilen Silme');
    await reject(u, r.bookId);
    const del = await u.call<any>('deleteBook', { bookId: r.bookId });
    assert.equal(del.deleted, true);
    assert.equal((await userDoc(u.uid)).totalXp, 0);
    const admin = await bookApprover();
    await expectCallError(admin.call('adminDeleteBook', { uid: u.uid, bookId: p.bookId, reason: 'Sahte kitap' }), 'failed-precondition');
    await expectCallError(
      admin.call('adminDeleteBook', { uid: u.uid, bookId: p.bookId, reason: 'Sahte kitap', revokeXp: true }),
      'failed-precondition',
    );
  });
});

describe('Hesap silme', () => {
  test('bekleyen kitap talepleri ve rezervasyonlar güvenle temizlenir; silinen hesabın talebi onaylanamaz', async () => {
    const u = await createTestUser();
    const r1 = await submit(u, 'Silinecek Talep 1');
    await submit(u, 'Silinecek Talep 2');
    await u.call('deleteAccount');
    assert.equal((await adminDb.collection(`users/${u.uid}/books`).get()).size, 0);
    assert.equal((await adminDb.collection(`users/${u.uid}/bookPending`).get()).size, 0);
    const pend = (await (await bookApprover()).call<any>('adminListBookSubmissions', { status: 'pending' })).items;
    assert.ok(!pend.some((x: any) => x.uid === u.uid));
    await expectCallError(approve(u, r1.bookId), 'not-found');
  });
});
