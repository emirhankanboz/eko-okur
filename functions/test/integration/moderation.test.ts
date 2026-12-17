/**
 * Yayın öncesi moderasyon (2026-11-28) — YALNIZCA izole emulator.
 * Yönetici kitap silme, yönetici hesap silme (kullanıcı silmesiyle ortak altyapı), şikâyet, engelleme, uygunsuz ad filtresi.
 */
import { after, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { collection, connectFirestoreEmulator, doc, Firestore, getDoc, getDocs, getFirestore, terminate } from 'firebase/firestore';
import { adminAuth, adminDb, addApprovedBook, createTestUser, expectCallError, makeAdmin, rid, TestUser, userDoc } from './helpers';
import { safeTestUsername } from './testNames';
import { pairKey } from '../../src/lib/rules';

const clients: Firestore[] = [];
/** İstemci SDK (kurallara tabi) — izole Firestore emulator'ına bağlanır; açık bağlantılar sonda kapatılır. */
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

async function makeFriends(a: TestUser, b: TestUser) {
  await a.call('sendFriendRequest', { username: b.username });
  const incoming = await adminDb.collection('friendRequests').where('to', '==', b.uid).where('from', '==', a.uid).get();
  await b.call('respondFriendRequest', { requestId: incoming.docs[0].id, accept: true });
}

async function seedQuestions(n = 10) {
  const batch = adminDb.batch();
  for (let i = 0; i < n; i++)
    batch.set(adminDb.collection('quizQuestions').doc(), {
      text: `general Moderasyon Soru ${i}?`, options: ['a', 'b', 'c', 'd'], correctIndex: 0, category: 'general', published: true,
    });
  await batch.commit();
}

async function addBook(u: TestUser, title: string, pages = 120) {
  // 2026-11-28: kitaplar yönetici onayıyla okuma kaydı olur; bu testler ONAYLI kitapla çalışır.
  return addApprovedBook(u, { title, author: 'Yazar Test', pages, review, requestId: rid() });
}

const audits = async (action: string, target: string) =>
  (await adminDb.collection('adminAudit').where('action', '==', action).where('target', '==', target).get()).docs;

describe('Yönetici kitap silme', () => {
  test('yalnızca yönetici; gerekçe zorunlu; kitap kullanıcının listesinden kalkar; XP/rozet/sayaç DEĞİŞMEZ; idempotent', async () => {
    const admin = await createTestUser();
    await makeAdmin(admin);
    const u = await createTestUser();
    const { bookId } = await addBook(u, 'Moderasyon Kitabı 1');
    const before = await userDoc(u.uid);
    const ledgerBefore = (await adminDb.collection(`users/${u.uid}/ledger`).get()).size;

    await expectCallError(u.call('adminDeleteBook', { uid: u.uid, bookId, reason: 'deneme' }), 'permission-denied');
    await expectCallError((await createTestUser()).call('adminDeleteBook', { uid: u.uid, bookId, reason: 'deneme' }), 'permission-denied');
    await expectCallError(admin.call('adminDeleteBook', { uid: u.uid, bookId }), 'invalid-argument');
    await expectCallError(admin.call('adminDeleteBook', { uid: u.uid, bookId, reason: 'x' }), 'invalid-argument');
    assert.equal((await adminDb.doc(`users/${u.uid}/books/${bookId}`).get()).data()!.deleted, false);

    // Eşzamanlı iki yönetici isteği: tek silme, tek denetim kaydı
    const [r1, r2] = await Promise.all([
      admin.call<any>('adminDeleteBook', { uid: u.uid, bookId, reason: 'Sahte kitap kaydı' }),
      admin.call<any>('adminDeleteBook', { uid: u.uid, bookId, reason: 'Sahte kitap kaydı' }),
    ]);
    assert.deepEqual([r1.alreadyDeleted, r2.alreadyDeleted].sort(), [false, true]);
    const book = (await adminDb.doc(`users/${u.uid}/books/${bookId}`).get()).data()!;
    assert.equal(book.deleted, true);
    assert.equal(book.deletedBy, 'admin');
    const after = await userDoc(u.uid);
    assert.equal(after.bookStats.active, before.bookStats.active - 1);
    assert.equal(after.totalXp, before.totalXp, 'kazanılmış XP geri alınmaz');
    assert.equal(after.spendableXp, before.spendableXp);
    assert.deepEqual(after.counters, before.counters, 'tarihsel sayaçlar aynı');
    assert.deepEqual(after.badges, before.badges);
    assert.equal((await adminDb.collection(`users/${u.uid}/ledger`).get()).size, ledgerBefore, 'ledger değişmez');
    const logs = await audits('delete_book', u.uid);
    assert.equal(logs.length, 1);
    assert.equal(logs[0].data().bookId, bookId);
    assert.equal(logs[0].data().reason, 'Sahte kitap kaydı');
    // Kullanıcının kendi silmesi artık değişiklik yapmaz; aynı kitap yeniden eklenirse XP verilmez (mevcut kural)
    const again = await u.call<any>('deleteBook', { bookId });
    assert.equal(again.alreadyDeleted, true);
    assert.equal((await userDoc(u.uid)).bookStats.active, after.bookStats.active);
    const re = await addBook(u, 'Moderasyon Kitabı 1');
    assert.equal(re.xpAwarded, 0);
    await expectCallError(admin.call('adminDeleteBook', { uid: u.uid, bookId: 'yokBoyleKitap1', reason: 'Sahte' }), 'not-found');
  });
});

describe('Yönetici hesap silme (kullanıcı silmesiyle ortak altyapı)', () => {
  test('yetki, kendini/yöneticiyi silme engeli, onay adı; silme tutarlı; tekrar güvenli; kullanıcı silmesi korunur', async () => {
    await seedQuestions();
    const admin = await createTestUser();
    await makeAdmin(admin);
    const otherAdmin = await createTestUser();
    await makeAdmin(otherAdmin);
    const victim = await createTestUser();
    const friend = await createTestUser();
    await makeFriends(victim, friend);
    await friend.call('startDuel', { toUid: victim.uid, category: 'general' });
    await addBook(victim, 'Silinecek Hesap Kitabı');
    const reporter = await createTestUser();
    await reporter.call('reportUser', { uid: victim.uid, reason: 'inappropriateName' });
    await victim.call('reportUser', { uid: reporter.uid, reason: 'other', note: 'deneme' });
    await friend.call('blockUser', { uid: reporter.uid });
    await reporter.call('blockUser', { uid: victim.uid });
    const vName = victim.username;

    await expectCallError(victim.call('adminDeleteUser', { uid: friend.uid, reason: 'Kötüye kullanım', confirmUsername: friend.username }), 'permission-denied');
    await expectCallError(admin.call('adminDeleteUser', { uid: admin.uid, reason: 'Deneme', confirmUsername: admin.username }), 'failed-precondition');
    await expectCallError(admin.call('adminDeleteUser', { uid: otherAdmin.uid, reason: 'Deneme', confirmUsername: otherAdmin.username }), 'failed-precondition');
    await expectCallError(admin.call('adminDeleteUser', { uid: victim.uid, confirmUsername: vName }), 'invalid-argument');
    await expectCallError(admin.call('adminDeleteUser', { uid: victim.uid, reason: 'Kötüye kullanım', confirmUsername: 'yanlis_ad' }), 'invalid-argument');
    assert.ok((await adminDb.doc(`users/${victim.uid}`).get()).exists, 'reddedilen isteklerde hiçbir şey silinmez');
    assert.ok(await adminAuth.getUser(victim.uid));

    const r = await admin.call<any>('adminDeleteUser', { uid: victim.uid, reason: 'Uygunsuz kullanıcı adı', confirmUsername: vName.toUpperCase() });
    assert.equal(r.alreadyDeleted, false);
    await assert.rejects(adminAuth.getUser(victim.uid), 'Auth hesabı silinir');
    assert.equal((await adminDb.doc(`users/${victim.uid}`).get()).exists, false);
    assert.equal((await adminDb.doc(`publicProfiles/${victim.uid}`).get()).exists, false);
    assert.equal((await adminDb.doc(`usernames/${vName}`).get()).exists, false, 'kullanıcı adı serbest kalır');
    assert.equal((await adminDb.doc(`users/${friend.uid}/friends/${victim.uid}`).get()).exists, false);
    const card = (await adminDb.collection(`users/${friend.uid}/duels`).get()).docs[0].data();
    assert.equal(card.opponentDeleted, true);
    assert.equal(card.opponentUid, null);
    // Engel kayıtları iki yönde temizlendi; başkalarının engelleri korunur
    assert.equal((await adminDb.doc(`users/${reporter.uid}/blocks/${victim.uid}`).get()).exists, false);
    assert.ok((await adminDb.doc(`users/${friend.uid}/blocks/${reporter.uid}`).get()).exists);
    // Şikâyetler saklanır ama silinen kullanıcıdan arındırılır (belge kimliği dahil)
    const all = (await adminDb.collection('userReports').get()).docs;
    assert.ok(!all.some((d) => d.id.includes(victim.uid) || JSON.stringify(d.data()).includes(victim.uid)), 'uid hiçbir şikâyette kalmaz');
    const against = all.find((d) => d.data().reporterUid === reporter.uid && d.data().targetDeleted === true)!;
    assert.equal(against.data().status, 'resolved');
    assert.equal(against.data().resolution, 'accountDeleted');
    const by = all.find((d) => d.data().reporterDeleted === true && d.data().targetUid === reporter.uid)!;
    assert.equal(by.data().reporterUsername, null);
    // Denetim: delete_user kaydı + uid içermeyen "konu silindi" notu
    // K10 (2026-12-03): silmeden sonra denetim kaydı REDAKTE edilir — hedef artık silinen uid değil (takma kimlik), serbest
    // gerekçe kaldırılır; yönetici, eylem ve tarih korunur; değişiklik redaksiyon kaydıyla belgelenir.
    assert.equal((await audits('delete_user', victim.uid)).length, 0, 'silinen uid denetim kaydında kalmaz');
    const del = (await adminDb.collection('adminAudit').where('action', '==', 'delete_user').where('adminUid', '==', admin.uid).get()).docs;
    const logs = del.filter((x) => x.data().redacted === true && !JSON.stringify(x.data()).includes(victim.uid));
    assert.equal(logs.length, 1);
    assert.ok(!('reason' in logs[0].data()), 'serbest gerekçe kaldırılır');
    assert.ok(String(logs[0].data().target).startsWith('deleted_'));
    assert.ok((await adminDb.doc(`adminAuditAnnotations/${logs[0].id}`).get()).exists);
    assert.ok((await adminDb.doc(`adminAuditRedactions/${logs[0].id}`).get()).exists);
    // Tekrar çağrı güvenli
    const again = await admin.call<any>('adminDeleteUser', { uid: victim.uid, reason: 'Uygunsuz kullanıcı adı', confirmUsername: vName });
    assert.equal(again.alreadyDeleted, true);
    // K10: tekrar çağrı yeni denetim kaydı ÜRETMEZ (redakte edilmiş tek kayıt kalır).
    assert.equal((await audits('delete_user', victim.uid)).length, 0);
    const delAfter = (await adminDb.collection('adminAudit').where('action', '==', 'delete_user').where('adminUid', '==', admin.uid).get()).docs;
    assert.equal(delAfter.length, del.length, 'tekrar çağrı yeni kayıt eklemez');
  });

  test('kullanıcının kendi hesap silmesi aynı altyapıyla çalışmaya devam eder (engel/şikâyet temizliği dahil)', async () => {
    const u = await createTestUser();
    const v = await createTestUser();
    await u.call('blockUser', { uid: v.uid });
    await v.call('reportUser', { uid: u.uid, reason: 'harassment' });
    await u.call('deleteAccount');
    await assert.rejects(adminAuth.getUser(u.uid));
    assert.equal((await adminDb.doc(`users/${v.uid}/blockedBy/${u.uid}`).get()).exists, false);
    const reps = (await adminDb.collection('userReports').where('reporterUid', '==', v.uid).get()).docs;
    assert.ok(reps.every((d) => d.data().targetUid === null && !d.id.includes(u.uid)));
  });
});

describe('Şikâyet', () => {
  test('kendini şikâyet yok; tekrar eden açık şikâyet tek kayıt; günlük sınır; kimlik şikâyet edilene kapalı', async () => {
    const a = await createTestUser();
    const b = await createTestUser();
    await expectCallError(a.call('reportUser', { uid: a.uid, reason: 'other' }), 'invalid-argument');
    await expectCallError(a.call('reportUser', { uid: b.uid, reason: 'gecersiz' }), 'invalid-argument');
    await expectCallError(a.call('reportUser', { uid: 'yokBoyleKullanici', reason: 'other' }), 'not-found');
    await expectCallError(a.call('reportUser', { uid: b.uid, reason: 'other', note: 'x'.repeat(301) }), 'invalid-argument');
    const results = await Promise.all([1, 2, 3].map(() => a.call<any>('reportUser', { uid: b.uid, reason: 'harassment', note: 'kaba mesaj' })));
    assert.ok(results.some((r) => r.status === 'reported'));
    const mine = await adminDb.collection('userReports').where('reporterUid', '==', a.uid).get();
    assert.equal(mine.size, 1, 'eşzamanlı tekrarlar tek kayıt');
    assert.equal(mine.docs[0].data().targetUsername, b.username);
    assert.equal(mine.docs[0].data().status, 'open');
    // İstemci SDK ile şikâyet ve engel kayıtları okunamaz (şikâyet edilen dahil)
    const db = cdb(b);
    await assert.rejects(getDoc(doc(db, 'userReports', mine.docs[0].id)));
    await assert.rejects(getDocs(collection(db, 'userReports')));
    await assert.rejects(getDoc(doc(db, 'reportLimits', `${a.uid}_x`)));
    // Günlük sınır (10)
    const targets = await Promise.all(Array.from({ length: 10 }, () => createTestUser()));
    let limited = 0;
    for (const t of targets) {
      try {
        await a.call('reportUser', { uid: t.uid, reason: 'other' });
      } catch (e) {
        if ((e as { code?: string }).code === 'functions/resource-exhausted') limited++;
      }
    }
    assert.equal(limited, 1, 'ilki dahil 10 şikâyetten sonrası reddedilir');
  });

  test('yönetici listesi ve sonuçlandırma; yetkisiz erişim yok; sonuçlanan şikâyetten sonra yenisi açılabilir', async () => {
    const admin = await createTestUser();
    await makeAdmin(admin);
    const a = await createTestUser();
    const b = await createTestUser();
    await a.call('reportUser', { uid: b.uid, reason: 'inappropriateName' });
    await expectCallError(a.call('adminListReports', {}), 'permission-denied');
    const list = await admin.call<any>('adminListReports', { status: 'open' });
    const rep = list.reports.find((r: any) => r.targetUid === b.uid && r.reporterUsername === a.username);
    assert.ok(rep);
    assert.equal(rep.targetExists, true);
    await expectCallError(a.call('adminResolveReport', { reportId: rep.id, resolution: 'dismissed' }), 'permission-denied');
    await expectCallError(admin.call('adminResolveReport', { reportId: 'yokBoyleSikayet', resolution: 'dismissed' }), 'not-found');
    await admin.call('adminResolveReport', { reportId: rep.id, resolution: 'actionTaken', note: 'Ad değiştirildi' });
    const resolved = (await adminDb.doc(`userReports/${rep.id}`).get()).data()!;
    assert.equal(resolved.status, 'resolved');
    assert.equal(resolved.resolvedBy, admin.uid);
    assert.equal((await audits('resolve_report', rep.id)).length, 1);
    const again = await a.call<any>('reportUser', { uid: b.uid, reason: 'other' });
    assert.equal(again.status, 'reported');
  });
});

describe('Engelleme', () => {
  test('arkadaşlık + bekleyen istekler kaldırılır; iki yönde yeni istek/kabul/düello engellenir; engel kaldırılabilir', async () => {
    await seedQuestions();
    const a = await createTestUser();
    const b = await createTestUser();
    const c = await createTestUser();
    await makeFriends(a, b);
    await c.call('sendFriendRequest', { username: a.username });
    await expectCallError(a.call('blockUser', { uid: a.uid }), 'invalid-argument');
    await expectCallError(a.call('blockUser', { uid: 'yokBoyleKullanici' }), 'not-found');

    await a.call('blockUser', { uid: b.uid });
    await a.call('blockUser', { uid: b.uid }); // idempotent
    assert.equal((await adminDb.doc(`users/${a.uid}/friends/${b.uid}`).get()).exists, false);
    assert.equal((await adminDb.doc(`users/${b.uid}/friends/${a.uid}`).get()).exists, false);
    await expectCallError(a.call('sendFriendRequest', { username: b.username }), 'failed-precondition');
    await expectCallError(b.call('sendFriendRequest', { username: a.username }), 'failed-precondition');
    await expectCallError(b.call('startDuel', { toUid: a.uid, category: 'general' }), 'failed-precondition');
    // Engelden önce oluşmuş bir istek (yarış) kabul edilemez
    await a.call('blockUser', { uid: c.uid });
    await adminDb.doc(`friendRequests/${c.uid}_${a.uid}`).set({
      from: c.uid, to: a.uid, fromUsername: c.username, fromDisplayName: 'C', toUsername: a.username, toDisplayName: 'A', status: 'pending',
    });
    await expectCallError(a.call('respondFriendRequest', { requestId: `${c.uid}_${a.uid}`, accept: true }), 'failed-precondition');
    assert.equal((await adminDb.doc(`users/${a.uid}/friends/${c.uid}`).get()).exists, false);

    const list = await a.call<any>('listBlockedUsers', {});
    assert.deepEqual(list.users.map((u: any) => u.uid).sort(), [b.uid, c.uid].sort());
    assert.equal(list.users.find((u: any) => u.uid === b.uid).username, b.username);
    // Engel kaydı istemciye kapalı (engellenen dahil)
    await assert.rejects(getDocs(collection(cdb(b), `users/${b.uid}/blockedBy`)));
    await assert.rejects(getDocs(collection(cdb(a), `users/${a.uid}/blocks`)));

    await a.call('unblockUser', { uid: b.uid });
    await a.call('unblockUser', { uid: b.uid });
    assert.equal((await a.call<any>('sendFriendRequest', { username: b.username })).status, 'pending');
    assert.equal((await adminDb.doc(`users/${a.uid}/friends/${b.uid}`).get()).exists, false, 'arkadaşlık otomatik geri gelmez');
  });

  test('başlamamış düello daveti iptal edilir (istatistik yok); başlamış düello DEĞİŞMEZ; tamamlanmış geçmiş korunur', async () => {
    await seedQuestions();
    const a = await createTestUser();
    const b = await createTestUser();
    await makeFriends(a, b);
    const { duelId } = await a.call<any>('startDuel', { toUid: b.uid, category: 'general' });
    const r = await b.call<any>('blockUser', { uid: a.uid });
    assert.equal(r.cancelledDuel, true);
    const s = (await adminDb.doc(`duelSessions/${duelId}`).get()).data()!;
    assert.equal(s.status, 'cancelled');
    assert.equal(s.closedReason, 'blocked');
    assert.equal((await adminDb.doc(`duelLocks/${pairKey(a.uid, b.uid)}`).get()).data()!.activeDuelId, null);
    assert.equal((await adminDb.doc(`users/${a.uid}/duels/${duelId}`).get()).data()!.overallStatus, 'cancelled');
    for (const u of [a, b]) assert.ok(!(await userDoc(u.uid)).duelStats, 'iptal istatistik üretmez');

    const c = await createTestUser();
    const d = await createTestUser();
    await makeFriends(c, d);
    const started = await c.call<any>('startDuel', { toUid: d.uid, category: 'general' });
    await c.call('startDuelLeg', { duelId: started.duelId });
    const r2 = await d.call<any>('blockUser', { uid: c.uid });
    assert.equal(r2.cancelledDuel, false);
    const s2 = (await adminDb.doc(`duelSessions/${started.duelId}`).get()).data()!;
    assert.equal(s2.status, 'open', 'başlamış düello engelleme ile iptal edilmez (sonuç manipülasyonu yok)');
    assert.equal(s2.legs[c.uid].status, 'in_progress');
  });

  test('eşzamanlı engelleme + arkadaşlık isteği tutarlı sonuçlanır', async () => {
    const a = await createTestUser();
    const b = await createTestUser();
    await Promise.allSettled([a.call('blockUser', { uid: b.uid }), b.call('sendFriendRequest', { username: a.username })]);
    assert.ok((await adminDb.doc(`users/${a.uid}/blocks/${b.uid}`).get()).exists);
    assert.equal((await adminDb.doc(`friendRequests/${b.uid}_${a.uid}`).get()).exists, false, 'engel sonrası bekleyen istek kalmaz');
    assert.equal((await adminDb.doc(`users/${a.uid}/friends/${b.uid}`).get()).exists, false);
  });
});

describe('Uygunsuz ad filtresi (sunucu)', () => {
  test('kayıt, kullanıcı adı kontrolü ve ad değişikliği reddedilir; normal adlar kabul; mevcut ad dokunulmaz', async () => {
    const u = await createTestUser({ register: false });
    await expectCallError(u.call('checkUsername', { username: 'ali_sik' }), 'invalid-argument');
    await expectCallError(
      u.call('completeRegistration', { username: 'f_u_c_k_er', displayName: 'Ali', kvkkNoticeAcknowledged: true }),
      'invalid-argument',
    );
    await expectCallError(
      u.call('completeRegistration', { username: safeTestUsername('isik_'), displayName: 'Or0spu Çocuğu', kvkkNoticeAcknowledged: true }),
      'invalid-argument',
    );
    assert.equal((await adminDb.doc(`users/${u.uid}`).get()).exists, false);
    const ok = `isik_${Date.now().toString(36)}`.slice(0, 20);
    assert.equal((await u.call<any>('checkUsername', { username: ok })).available, true);
    await u.call('completeRegistration', { username: ok, displayName: 'Işık Kamil Hancock', kvkkNoticeAcknowledged: true });
    await expectCallError(u.call('updateProfile', { displayName: 'S1kt1r' }), 'invalid-argument');
    await expectCallError(u.call('updateProfile', { username: 'kahpe_42' }), 'invalid-argument');
    // Mevcut (önceden kaydedilmiş) uygunsuz ad: başka alan güncellemesi engellenmez, ad otomatik değişmez
    await adminDb.doc(`users/${u.uid}`).update({ displayName: 'salak' });
    await u.call('updateProfile', { displayName: 'salak', avatarId: 'avatar_02' });
    assert.equal((await userDoc(u.uid)).displayName, 'salak');
    assert.equal((await userDoc(u.uid)).avatarId, 'avatar_02');
  });
});
