/**
 * KAPALI TEST (Aşama 3, 2026-12-04): Firestore kurallarındaki `closedTestOk` kapısı. `system/closedTest` belgesi
 * VARKEN yalnızca `tester`/`admin` talepli hesaplar veri okuyabilir; belge YOKKEN davranış eskisiyle aynıdır (emulator).
 * İzole emulator'da çalışır (firestore-rules.test.ts ile aynı fail-closed proje/port politikası); belge test sonunda silinir.
 */
import { after, before, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'fs';
import { resolve } from 'path';
import { assertFails, assertSucceeds, initializeTestEnvironment, RulesTestEnvironment } from '@firebase/rules-unit-testing';
import { collection, deleteDoc, doc, getDoc, getDocs, setDoc } from 'firebase/firestore';
import { adminAuth, adminDb, createTestUser, makeAdmin } from './helpers';
import { CLOSED_TEST_FLAG_PATH, closedTestFlagExists, enableClosedTestFlag, listTesters, setTester, testerClaims } from '../../src/lib/closedTest';

let env: RulesTestEnvironment;
const FLAG = 'system/closedTest';

before(async () => {
  const projectId = process.env.TEST_PROJECT_ID;
  if (!projectId || projectId === 'demo-eko-okur' || !projectId.startsWith('demo-')) {
    throw new Error(`GÜVENLİ OLMAYAN TEST ÇALIŞTIRMASI ENGELLENDİ: TEST_PROJECT_ID geçersiz: "${projectId}".`);
  }
  const hostPort = process.env.FIRESTORE_EMULATOR_HOST ?? '';
  const [host, port] = hostPort.split(':');
  if (!host || !port || port === '8080') throw new Error(`GÜVENLİ OLMAYAN TEST ÇALIŞTIRMASI ENGELLENDİ: FIRESTORE_EMULATOR_HOST "${hostPort}".`);
  // AYRI proje kimliği: kapı belgesi diğer test dosyalarının kurallarını etkilemez.
  env = await initializeTestEnvironment({
    projectId: `${projectId}-ctrules`,
    firestore: { rules: readFileSync(resolve(__dirname, '../../../../firestore.rules'), 'utf8'), host, port: Number(port) },
  });
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, 'adminRoles/ctAdmin'), { uid: 'ctAdmin', grantedBy: 'test' });
    await setDoc(doc(db, 'users/ctUser'), { username: 'ctuser', totalXp: 1 });
    await setDoc(doc(db, 'users/ctTester'), { username: 'cttester', totalXp: 1 });
    await setDoc(doc(db, 'users/ctTester/books/b1'), { title: 'K', author: 'Y', pages: 50 });
    await setDoc(doc(db, 'publicProfiles/ctTester'), { username: 'cttester', totalXp: 1 });
    await setDoc(doc(db, 'config/ctConfig'), { v: 1 });
  });
});

async function setFlag(on: boolean) {
  await env.withSecurityRulesDisabled(async (ctx) => {
    const ref = doc(ctx.firestore(), FLAG);
    if (on) await setDoc(ref, { enabled: true, since: 'test' });
    else await deleteDoc(ref);
  });
}

after(async () => {
  await setFlag(false).catch(() => undefined); // sonraki test dosyaları etkilenmesin
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    for (const p of ['adminRoles/ctAdmin', 'users/ctUser', 'users/ctTester/books/b1', 'users/ctTester', 'publicProfiles/ctTester', 'config/ctConfig']) {
      await deleteDoc(doc(db, p));
    }
  }).catch(() => undefined);
  await env?.cleanup();
});

const plain = () => env.authenticatedContext('ctUser').firestore();
const tester = () => env.authenticatedContext('ctTester', { tester: true }).firestore();
const admin = () => env.authenticatedContext('ctAdmin', { admin: true }).firestore();
const anon = () => env.unauthenticatedContext().firestore();

describe('Kapalı test — Firestore kuralları', () => {
  test('belge YOKKEN davranış değişmez (emulator / genel yayın)', async () => {
    await setFlag(false);
    await assertSucceeds(getDoc(doc(plain(), 'users/ctUser')));
    await assertSucceeds(getDoc(doc(plain(), 'publicProfiles/ctTester')));
    await assertSucceeds(getDoc(doc(plain(), 'config/ctConfig')));
    await assertFails(getDoc(doc(anon(), 'config/ctConfig')));
  });

  test('belge VARKEN talepsiz hesap HİÇBİR uygulama verisine erişemez', async () => {
    await setFlag(true);
    const db = plain();
    await assertFails(getDoc(doc(db, 'users/ctUser')));
    await assertFails(getDoc(doc(db, 'publicProfiles/ctTester')));
    await assertFails(getDocs(collection(db, 'publicProfiles')));
    await assertFails(getDoc(doc(db, 'config/ctConfig')));
    await assertFails(getDocs(collection(db, 'quizQuestions')));
    await assertFails(getDoc(doc(db, 'adminRoles/ctUser')));
    await assertFails(getDoc(doc(anon(), 'config/ctConfig')));
  });

  test('belge VARKEN tester talepli hesap kendi verisine erişir, yetkisi genişlemez', async () => {
    await setFlag(true);
    const db = tester();
    await assertSucceeds(getDoc(doc(db, 'users/ctTester')));
    await assertSucceeds(getDoc(doc(db, 'users/ctTester/books/b1')));
    await assertSucceeds(getDoc(doc(db, 'publicProfiles/ctTester')));
    await assertSucceeds(getDoc(doc(db, 'config/ctConfig')));
    // tester ≠ yönetici; başkasının özel verisi ve yazma yine kapalı
    await assertFails(getDoc(doc(db, 'users/ctUser')));
    await assertFails(setDoc(doc(db, 'config/ctConfig'), { v: 2 }));
    await assertFails(getDocs(collection(db, 'adminAudit')));
  });

  test('belge VARKEN yönetici erişir; kapı belgesi istemciye tamamen kapalı', async () => {
    await setFlag(true);
    await assertSucceeds(getDoc(doc(admin(), 'users/ctUser')));
    await assertSucceeds(getDoc(doc(admin(), 'config/ctConfig')));
    for (const db of [plain(), tester(), admin(), anon()]) {
      await assertFails(getDoc(doc(db, FLAG)));
      await assertFails(setDoc(doc(db, FLAG), { enabled: false }));
      await assertFails(deleteDoc(doc(db, FLAG)));
    }
  });

  test('belge silinince erişim eski hâline döner', async () => {
    await setFlag(false);
    await assertSucceeds(getDoc(doc(plain(), 'users/ctUser')));
    assert.ok(true);
  });
});

describe('Kapalı test — yönetim yardımcıları (izole Auth + Firestore emulator)', () => {
  test('testerClaims mevcut talepleri korur', () => {
    assert.deepEqual(testerClaims({ admin: true }, true), { admin: true, tester: true });
    assert.deepEqual(testerClaims({ admin: true, tester: true }, false), { admin: true });
    assert.deepEqual(testerClaims(undefined, true), { tester: true });
  });

  test('kapı belgesi: oluşturma idempotent, var/yok sorgusu doğru (test sonunda silinir)', async () => {
    try {
      await adminDb.doc(CLOSED_TEST_FLAG_PATH).delete();
      assert.equal(await closedTestFlagExists(adminDb), false);
      assert.equal(await enableClosedTestFlag(adminDb, 'test'), 'created');
      assert.equal(await enableClosedTestFlag(adminDb, 'test'), 'exists');
      assert.equal(await closedTestFlagExists(adminDb), true);
      assert.equal((await adminDb.doc(CLOSED_TEST_FLAG_PATH).get()).data()?.enabled, true);
    } finally {
      await adminDb.doc(CLOSED_TEST_FLAG_PATH).delete(); // diğer test dosyaları etkilenmesin
    }
  });

  test('tester ekle/çıkar: yönetici talebi korunur, çıkarmada oturumlar iptal edilir, listede görünür', async () => {
    const u = await createTestUser();
    const a = await createTestUser();
    await makeAdmin(a);
    await setTester(adminAuth, u.uid, true);
    await setTester(adminAuth, a.uid, true);
    assert.equal((await adminAuth.getUser(u.uid)).customClaims?.tester, true);
    assert.deepEqual((await adminAuth.getUser(a.uid)).customClaims, { admin: true, tester: true });
    const listed = await listTesters(adminAuth);
    assert.ok(listed.some((t) => t.uid === u.uid && !t.admin));
    assert.ok(listed.some((t) => t.uid === a.uid && t.admin));

    const before = (await adminAuth.getUser(a.uid)).tokensValidAfterTime;
    await new Promise((r) => setTimeout(r, 1100));
    await setTester(adminAuth, a.uid, false);
    const after = await adminAuth.getUser(a.uid);
    assert.deepEqual(after.customClaims, { admin: true });
    assert.notEqual(after.tokensValidAfterTime, before);
    assert.ok(!(await listTesters(adminAuth)).some((t) => t.uid === a.uid));
  });
});
