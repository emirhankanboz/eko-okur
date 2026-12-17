/**
 * N-3 (2026-11-28) — yetkisi kaldırılan yöneticinin ESKİ token'la doğrudan Firestore erişimi. YALNIZCA izole emulator.
 *
 * Aday kural `firestore.n3-candidate.rules` (aktif `firestore.rules` DEĞİŞMEDİ):
 *   isAdmin() = token.admin == true && exists(adminRoles/{uid})
 * Bölüm A: kural birim senaryoları (rules-unit-testing, AYRI proje kimliği → diğer testlerin kurallarını etkilemez).
 * Bölüm B: uçtan uca — gerçek Auth token'ları + adminSetRole + client Firestore; aday kural izole test projesine
 *          geçici olarak yüklenir ve dosya sonunda AKTİF kurala geri döndürülür.
 */
import { after, before, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { assertFails, assertSucceeds, initializeTestEnvironment, RulesTestEnvironment } from '@firebase/rules-unit-testing';
import {
  addDoc, collection, connectFirestoreEmulator, deleteDoc, doc, getDoc, getDocs, getFirestore, limit, orderBy, query,
  runTransaction, serverTimestamp, setDoc, terminate, updateDoc, where, type Firestore,
} from 'firebase/firestore';
import { adminAuth, adminDb, createTestUser, expectCallError, makeAdmin, PROJECT_ID, TestUser } from './helpers';
import { inspectAdminRoles, reconcileAdminRoles, setAdminRole } from '../../src/lib/adminRoles';

const ROOT = resolve(__dirname, '../../../..');
const CANDIDATE = readFileSync(resolve(ROOT, 'firestore.n3-candidate.rules'), 'utf8');
const ACTIVE = readFileSync(resolve(ROOT, 'firestore.rules'), 'utf8');
const [FS_HOST, FS_PORT] = (process.env.FIRESTORE_EMULATOR_HOST ?? '').split(':');

const question = (text: string) => ({
  text, options: ['a', 'b', 'c', 'd'], text_en: text + ' en', options_en: ['a', 'b', 'c', 'd'],
  correctIndex: 1, category: 'general', published: true,
});
const reward = { name: 'Çanta', description: 'Bez çanta.', name_en: 'Bag', description_en: 'Cloth bag.', priceXp: 5000, active: true, stock: 3 };

// ---------------------------------------------------------------------------------------------------------------
describe('N-3 aday kural — senaryolar (rules-unit-testing, ayrı proje)', () => {
  let env: RulesTestEnvironment;
  const projectId = `${PROJECT_ID}-n3rules`;
  before(async () => {
    assert.ok(projectId.startsWith('demo-') && FS_PORT && FS_PORT !== '8080', 'yalnızca izole emulator');
    env = await initializeTestEnvironment({ projectId, firestore: { rules: CANDIDATE, host: FS_HOST, port: Number(FS_PORT) } });
    await env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      await setDoc(doc(db, 'adminRoles/admin1'), { uid: 'admin1' });
      await setDoc(doc(db, 'adminRoles/staleNoClaim'), { uid: 'staleNoClaim' });
      await setDoc(doc(db, 'users/alice'), { username: 'alice', totalXp: 100, spendableXp: 100 });
      await setDoc(doc(db, 'users/alice/books/b1'), { title: 'Kitap' });
      await setDoc(doc(db, 'users/alice/ledger/l1'), { delta: 10 });
      await setDoc(doc(db, 'publicProfiles/alice'), { username: 'alice', totalXp: 100 });
      await setDoc(doc(db, 'quizQuestions/q1'), question('Soru bir?'));
      await setDoc(doc(db, 'rewards/bag'), reward);
      await setDoc(doc(db, 'rewardClaims/c1'), { uid: 'alice', status: 'pending', createdAt: 1 });
      await setDoc(doc(db, 'adminNotifications/c1'), { claimId: 'c1', at: 1 });
      await setDoc(doc(db, 'adminAudit/a1'), { action: 'x', at: 1 });
      await setDoc(doc(db, 'config/emissionFactors'), { walk: 0 });
    });
  });
  after(async () => {
    await env?.cleanup();
  });

  const as = (uid: string, admin?: boolean) => env.authenticatedContext(uid, admin === undefined ? {} : { admin }).firestore();
  const validAdmin = () => as('admin1', true);

  /** Panelin doğrudan Firestore'a yaptığı TÜM işlemler (admin/lib/pages). */
  async function panelOps(db: ReturnType<typeof validAdmin>, expectOk: boolean) {
    const chk = expectOk ? assertSucceeds : assertFails;
    await chk(getDocs(query(collection(db, 'rewardClaims'), where('status', '==', 'pending'), orderBy('createdAt', 'desc'))));
    await chk(getDoc(doc(db, 'rewardClaims/c1')));
    await chk(getDocs(query(collection(db, 'adminNotifications'), orderBy('at', 'desc'), limit(100))));
    await chk(getDocs(query(collection(db, 'quizQuestions'), where('category', '==', 'general'))));
    await chk(updateDoc(doc(db, 'quizQuestions/q1'), { published: false }));
    await chk(addDoc(collection(db, 'quizQuestions'), question('Yeni soru?')));
    await chk(updateDoc(doc(db, 'rewards/bag'), { active: false, updatedAt: serverTimestamp() }));
    await chk(runTransaction(db, async (tx) => {
      const s = await tx.get(doc(db, 'rewards/bag'));
      tx.update(s.ref, { ...reward, stock: 4, updatedAt: serverTimestamp() });
    }));
    await assertSucceeds(getDoc(doc(db, 'config/emissionFactors'))); // config okuması her oturum açmış kullanıcıya açık
    await chk(setDoc(doc(db, 'config/emissionFactors'), { walk: 0 }, { merge: true }));
    await chk(getDocs(query(collection(db, 'adminAudit'), orderBy('at', 'desc'), limit(50))));
    await chk(getDoc(doc(db, 'users/alice')));
    await chk(getDocs(collection(db, 'users/alice/books')));
    await chk(getDocs(collection(db, 'users/alice/ledger')));
  }

  test('geçerli yönetici (token + adminRoles): panelin tüm doğrudan Firestore işlemleri çalışır', async () => {
    await panelOps(validAdmin(), true);
    await assertSucceeds(deleteDoc(doc(validAdmin(), 'quizQuestions/q1')));
    await env.withSecurityRulesDisabled((ctx) => setDoc(doc(ctx.firestore(), 'quizQuestions/q1'), question('Soru bir?')));
  });

  test('yetkisi kaldırılmış yönetici / eski token (token admin=true, adminRoles YOK): tüm ayrıcalıklı işlemler reddedilir', async () => {
    await panelOps(as('revoked', true), false);
    await assertFails(deleteDoc(doc(as('revoked', true), 'quizQuestions/q1')));
  });

  test('adminRoles belgesi eksik (geçiş yapılmamış yönetici) → yönetici sayılmaz', async () => {
    await assertFails(getDocs(collection(as('neverMigrated', true), 'adminAudit')));
  });

  test('bayat belge + claim yok (token admin=false/eksik) → yönetici sayılmaz', async () => {
    await assertFails(getDocs(collection(as('staleNoClaim'), 'adminAudit')));
    await assertFails(getDocs(collection(as('staleNoClaim', false), 'rewardClaims')));
  });

  test('yeniden yetkilendirme: belge sunucuda yeniden oluşunca erişim döner', async () => {
    await assertFails(getDocs(collection(as('regranted', true), 'adminAudit')));
    await env.withSecurityRulesDisabled((ctx) => setDoc(doc(ctx.firestore(), 'adminRoles/regranted'), { uid: 'regranted' }));
    await assertSucceeds(getDocs(collection(as('regranted', true), 'adminAudit')));
  });

  test('adminRoles istemciden oluşturulamaz/değiştirilemez/silinemez (normal kullanıcı, eski yönetici, geçerli yönetici); liste kapalı', async () => {
    for (const [uid, admin] of [['alice', undefined], ['revoked', true], ['admin1', true]] as const) {
      const db = as(uid, admin);
      await assertFails(setDoc(doc(db, `adminRoles/${uid}`), { uid }));
      await assertFails(setDoc(doc(db, 'adminRoles/someoneElse'), { uid: 'someoneElse' }));
      await assertFails(getDocs(collection(db, 'adminRoles')));
    }
    await assertFails(updateDoc(doc(validAdmin(), 'adminRoles/admin1'), { uid: 'x' }));
    await assertFails(deleteDoc(doc(validAdmin(), 'adminRoles/admin1')));
    await assertFails(deleteDoc(doc(validAdmin(), 'adminRoles/staleNoClaim')));
    // Kendi kaydını okuyabilir (panel durumu), başkasınınkini okuyamaz; anonim okuyamaz.
    await assertSucceeds(getDoc(doc(validAdmin(), 'adminRoles/admin1')));
    await assertSucceeds(getDoc(doc(as('alice'), 'adminRoles/alice')));
    await assertFails(getDoc(doc(as('alice'), 'adminRoles/admin1')));
    await assertFails(getDoc(doc(env.unauthenticatedContext().firestore(), 'adminRoles/admin1')));
  });

  test('normal kullanıcı hakları DEĞİŞMEDİ (aktif kuralla aynı)', async () => {
    const a = as('alice');
    await assertSucceeds(getDoc(doc(a, 'users/alice')));
    await assertSucceeds(getDocs(collection(a, 'users/alice/books')));
    await assertSucceeds(getDocs(collection(a, 'users/alice/ledger')));
    await assertSucceeds(getDoc(doc(a, 'publicProfiles/alice')));
    await assertSucceeds(getDocs(collection(a, 'rewards')));
    await assertSucceeds(getDoc(doc(a, 'config/emissionFactors')));
    await assertSucceeds(getDoc(doc(a, 'rewardClaims/c1')));
    await assertFails(getDoc(doc(as('bob'), 'users/alice')));
    await assertFails(getDoc(doc(as('bob'), 'rewardClaims/c1')));
    await assertFails(getDocs(collection(a, 'quizQuestions')));
    await assertFails(getDocs(collection(a, 'adminAudit')));
    await assertFails(setDoc(doc(a, 'users/alice'), { spendableXp: 999999 }));
    // Kullanıcı token'ında kendine admin yazamaz; yazsa bile (sahte token) belge olmadan yönetici sayılmaz.
    await assertFails(getDocs(collection(as('alice', true), 'adminAudit')));
  });

  test('anonim erişim', async () => {
    const anon = env.unauthenticatedContext().firestore();
    await assertFails(getDoc(doc(anon, 'users/alice')));
    await assertFails(getDoc(doc(anon, 'publicProfiles/alice')));
    await assertFails(getDocs(collection(anon, 'rewards')));
    await assertFails(getDocs(collection(anon, 'adminAudit')));
  });

  test('N-3 ETKİN (2026-11-30): aktif firestore.rules, aday kuralla kod olarak BİREBİR aynı (yalnızca yorumlar farklı)', () => {
    const code = (s: string) => s
      .replace(/\r\n/g, '\n')
      .replace(/\/\/[^\n]*/g, '')
      .replace(/\s+/g, ' ');
    // KAPALI TEST (2026-12-04): aktif kurala ayrıca closedTestOk kapısı eklendi (closed-test-rules.test.ts sınar). N-3
    // bölümü dışında tek fark bu kapı olmalı: kapı çıkarıldığında aday kuralla birebir aynı.
    const withoutClosedTestGate = (s: string) => code(s)
      .replace(/ function closedTestOk\(\) \{ return request\.auth\.token\.tester == true \|\| request\.auth\.token\.admin == true \|\| !exists\(\/databases\/\$\(database\)\/documents\/system\/closedTest\); \}/, '')
      .replace('request.auth != null && closedTestOk();', 'request.auth != null;');
    assert.match(code(ACTIVE), /function signedIn\(\) \{ return request\.auth != null && closedTestOk\(\); \}/);
    assert.equal(withoutClosedTestGate(ACTIVE), code(CANDIDATE));
    assert.match(ACTIVE, /exists\(\/databases\/\$\(database\)\/documents\/adminRoles\/\$\(request\.auth\.uid\)\)/);
  });
});

// ---------------------------------------------------------------------------------------------------------------
describe('N-3 uçtan uca — gerçek token + adminSetRole + aday kural (izole proje)', () => {
  let env: RulesTestEnvironment;
  before(async () => {
    assert.ok(PROJECT_ID.startsWith('demo-') && FS_PORT !== '8080');
    env = await initializeTestEnvironment({ projectId: PROJECT_ID, firestore: { rules: CANDIDATE, host: FS_HOST, port: Number(FS_PORT) } });
  });
  const openDbs = new Set<Firestore>();
  after(async () => {
    // İstemci Firestore bağlantıları kapatılır (açık kalırsa test süreci sonlanmaz).
    await Promise.all([...openDbs].map((d) => terminate(d).catch(() => undefined)));
    // Aktif kuralı geri yükle (sonraki test dosyaları aktif kuralla çalışır). Veri SİLİNMEZ.
    await env?.cleanup();
    const restore = await initializeTestEnvironment({ projectId: PROJECT_ID, firestore: { rules: ACTIVE, host: FS_HOST, port: Number(FS_PORT) } });
    await restore.cleanup();
  });

  const clientDb = (u: TestUser) => {
    const db = getFirestore(u.app);
    openDbs.add(db);
    try {
      connectFirestoreEmulator(db, FS_HOST, Number(FS_PORT));
    } catch {
      /* zaten bağlı */
    }
    return db;
  };

  test('adminSetRole: verme claim + belge yazar; kaldırma belgeyi siler, ESKİ token Firestore\'da ve Functions\'ta reddedilir; yeniden verme çalışır', async () => {
    const a = await createTestUser();
    await makeAdmin(a);
    await setAdminRole({ db: adminDb, auth: adminAuth }, a.uid, true, 'test'); // ilk yönetici (betik yolu)
    const b = await createTestUser();
    await a.call('adminSetRole', { uid: b.uid, admin: true });
    assert.equal((await adminAuth.getUser(b.uid)).customClaims?.admin, true);
    assert.equal((await adminDb.doc(`adminRoles/${b.uid}`).get()).exists, true);
    await b.refreshToken();
    await assertSucceeds(getDocs(query(collection(clientDb(b), 'adminAudit'), limit(1))));
    await assertSucceeds(getDocs(query(collection(clientDb(b), 'rewardClaims'), where('status', '==', 'pending'))));

    await a.call('adminSetRole', { uid: b.uid, admin: false });
    // b token'ını YENİLEMEDİ: ID token hâlâ admin=true taşır.
    assert.equal((await adminDb.doc(`adminRoles/${b.uid}`).get()).exists, false);
    await assertFails(getDocs(query(collection(clientDb(b), 'adminAudit'), limit(1))));
    await assertFails(getDocs(query(collection(clientDb(b), 'rewardClaims'), where('status', '==', 'pending'))));
    await assertFails(setDoc(doc(clientDb(b), 'config/emissionFactors'), { walk: 0 }, { merge: true }));
    await expectCallError(b.call('adminStats'), 'permission-denied');
    // Kendi verisi hâlâ okunur (normal kullanıcı hakları korunur).
    await assertSucceeds(getDoc(doc(clientDb(b), `users/${b.uid}`)));
    // Eski token'la kendine belge yazamaz.
    await assertFails(setDoc(doc(clientDb(b), `adminRoles/${b.uid}`), { uid: b.uid }));

    // Kaldırmada yenileme token'ları iptal edilir (tokensValidAfterTime). Not: Auth EMULATOR iptal edilen yenileme token'ını
    // reddetmez (gerçek Firebase reddeder) → burada yalnızca iptal kaydı doğrulanır; asıl koruma belge + requireAdmin (yukarıda).
    assert.ok((await adminAuth.getUser(b.uid)).tokensValidAfterTime, "yenileme token'ları iptal edildi");
    // Yeniden yetki: belge sunucuda yeniden oluşur; yeni token ile doğrudan Firestore erişimi döner.
    await a.call('adminSetRole', { uid: b.uid, admin: true });
    assert.equal((await adminDb.doc(`adminRoles/${b.uid}`).get()).exists, true);
    await b.refreshToken().catch(() => undefined);
    await assertSucceeds(getDocs(query(collection(clientDb(b), 'adminAudit'), limit(1))));

    // Mevcut tek yöneticinin kilitlenmesi: kendi yetkisini kaldıramaz; belge ve claim değişmez.
    await expectCallError(a.call('adminSetRole', { uid: a.uid, admin: false }), 'failed-precondition');
    assert.equal((await adminDb.doc(`adminRoles/${a.uid}`).get()).exists, true);
    assert.equal((await adminAuth.getUser(a.uid)).customClaims?.admin, true);
    await assertSucceeds(getDocs(query(collection(clientDb(a), 'adminAudit'), limit(1))));
  });

  test('normal kullanıcı adminSetRole çağıramaz; adminRoles oluşmaz', async () => {
    const n = await createTestUser();
    await expectCallError(n.call('adminSetRole', { uid: n.uid, admin: true }), 'permission-denied');
    assert.equal((await adminDb.doc(`adminRoles/${n.uid}`).get()).exists, false);
    await assertFails(getDocs(collection(clientDb(n), 'adminAudit')));
  });

  test('geçiş/eşitleme: eksik belge (claim var) ve bayat belge (claim yok) raporlanır; reconcile düzeltir; tekrar çalıştırma değişiklik yapmaz; claim\'lere dokunmaz', async () => {
    const legacy = await createTestUser(); // aday kural öncesi yönetici: yalnızca claim
    // Eski usul (N-3 öncesi) yönetici: YALNIZCA claim, adminRoles belgesi yok.
    await adminAuth.setCustomUserClaims(legacy.uid, { admin: true });
    await legacy.refreshToken();
    await assertFails(getDocs(collection(clientDb(legacy), 'adminAudit')));
    const stale = await createTestUser();
    await adminDb.doc(`adminRoles/${stale.uid}`).set({ uid: stale.uid });
    const deps = { db: adminDb, auth: adminAuth };
    const before = await inspectAdminRoles(deps);
    assert.ok(before.missingDoc.includes(legacy.uid));
    assert.ok(before.staleDoc.includes(stale.uid));
    await reconcileAdminRoles(deps, 'test');
    const after1 = await inspectAdminRoles(deps);
    assert.deepEqual([after1.missingDoc.length, after1.staleDoc.length], [0, 0]);
    assert.ok(after1.ok.includes(legacy.uid));
    await assertSucceeds(getDocs(query(collection(clientDb(legacy), 'adminAudit'), limit(1))));
    const docsBefore = (await adminDb.collection('adminRoles').get()).docs.map((d) => d.updateTime.toMillis()).sort();
    await reconcileAdminRoles(deps, 'test');
    const docsAfter = (await adminDb.collection('adminRoles').get()).docs.map((d) => d.updateTime.toMillis()).sort();
    assert.deepEqual(docsAfter, docsBefore, 'ikinci çalıştırma yazma yapmaz');
    assert.notEqual((await adminAuth.getUser(stale.uid)).customClaims?.admin, true, 'claim verilmedi');
  });

  test('yarış: eşzamanlı verme + kaldırma sonunda "belge var + claim yok" yöneticilik vermez', async () => {
    const a = await createTestUser();
    await makeAdmin(a);
    await setAdminRole({ db: adminDb, auth: adminAuth }, a.uid, true, 'test');
    const t = await createTestUser();
    for (let i = 0; i < 3; i++) {
      await Promise.allSettled([a.call('adminSetRole', { uid: t.uid, admin: true }), a.call('adminSetRole', { uid: t.uid, admin: false })]);
      const claim = (await adminAuth.getUser(t.uid)).customClaims?.admin === true;
      const docExists = (await adminDb.doc(`adminRoles/${t.uid}`).get()).exists;
      // Kural İKİSİNİ de istediği için tek başına biri erişim vermez; tutarsızlık eşitleme ile raporlanır.
      if (claim !== docExists) {
        const rep = await inspectAdminRoles({ db: adminDb, auth: adminAuth });
        assert.ok(rep.missingDoc.includes(t.uid) || rep.staleDoc.includes(t.uid));
      }
      if (!claim) {
        await t.refreshToken().catch(() => undefined);
        await assertFails(getDocs(collection(clientDb(t), 'adminAudit')));
      }
    }
  });

  test('hesap silme adminRoles aynasını da siler (idempotent)', async () => {
    const u = await createTestUser();
    await adminDb.doc(`adminRoles/${u.uid}`).set({ uid: u.uid }); // bayat kayıt senaryosu
    await u.call('deleteAccount', { confirm: true }).catch(() => undefined);
    // deleteAccount yeniden kimlik doğrulama isteyebilir; ortak altyapıyı doğrudan çağıran yönetici yolu:
    const a = await createTestUser();
    await makeAdmin(a);
    if ((await adminDb.doc(`users/${u.uid}`).get()).exists) {
      await a.call('adminDeleteUser', { uid: u.uid, reason: 'test silme', confirmUsername: u.username });
    }
    assert.equal((await adminDb.doc(`adminRoles/${u.uid}`).get()).exists, false);
  });
});
