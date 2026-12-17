/**
 * K4 aday güvenlik kuralı `firestore.terms-candidate.rules` (AKTİF `firestore.rules` DEĞİŞMEDİ) + yeni sunucu
 * koleksiyonlarının istemciye kapalılığı. YALNIZCA izole emulator; rules-unit-testing AYRI proje kimlikleriyle çalışır →
 * diğer testlerin kurallarını etkilemez.
 */
import { after, before, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { assertFails, assertSucceeds, initializeTestEnvironment, RulesTestEnvironment } from '@firebase/rules-unit-testing';
import { collection, doc, getDoc, getDocs, query, setDoc, where } from 'firebase/firestore';
import { PROJECT_ID } from './helpers';

const ROOT = resolve(__dirname, '../../../..');
const CANDIDATE = readFileSync(resolve(ROOT, 'firestore.terms-candidate.rules'), 'utf8');
const ACTIVE = readFileSync(resolve(ROOT, 'firestore.rules'), 'utf8');
const [FS_HOST, FS_PORT] = (process.env.FIRESTORE_EMULATOR_HOST ?? '').split(':');

async function envFor(rules: string, suffix: string): Promise<RulesTestEnvironment> {
  const projectId = `${PROJECT_ID}-${suffix}`;
  assert.ok(projectId.startsWith('demo-') && FS_PORT && FS_PORT !== '8080', 'yalnızca izole emulator');
  const env = await initializeTestEnvironment({ projectId, firestore: { rules, host: FS_HOST, port: Number(FS_PORT) } });
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, 'users/old'), { username: 'old', consents: { kvkkNoticeVersion: '2026-11-v1' } });
    await setDoc(doc(db, 'users/old/books/b1'), { title: 'Kitap' });
    await setDoc(doc(db, 'users/ok'), { username: 'ok', consents: { termsSeq: 2 } });
    await setDoc(doc(db, 'users/admin1'), { username: 'admin1' });
    await setDoc(doc(db, 'adminRoles/admin1'), { uid: 'admin1' });
    await setDoc(doc(db, 'publicProfiles/someone'), { username: 'someone', totalXp: 5 });
    await setDoc(doc(db, 'rewards/bag'), { name: 'Çanta', priceXp: 5, active: true });
    await setDoc(doc(db, 'friendRequests/old_x'), { from: 'old', to: 'x' });
    await setDoc(doc(db, 'friendRequests/ok_x'), { from: 'ok', to: 'x' });
    await setDoc(doc(db, 'rewardClaims/c1'), { uid: 'old', status: 'pending' });
    await setDoc(doc(db, 'config/app'), { a: 1 });
    for (const c of ['adminAuditRedactions/r1', 'destructionLog/d1', 'legalHolds/old', 'legalState/current', '__testOverrides/legal'])
      await setDoc(doc(db, c), { x: 1 });
  });
  return env;
}

describe('K4 aday kural — koşul eşiği tanımlı değilken aktif kuralla aynı', () => {
  let env: RulesTestEnvironment;
  before(async () => {
    env = await envFor(CANDIDATE, 'termsc0');
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), 'legalState/current'), { requiredTermsSeq: null });
    });
  });
  after(async () => env?.cleanup());
  test('eşik null → kabul etmemiş kullanıcı da okur (bugünkü davranış)', async () => {
    const db = env.authenticatedContext('old').firestore();
    await assertSucceeds(getDoc(doc(db, 'publicProfiles/someone')));
    await assertSucceeds(getDoc(doc(db, 'rewards/bag')));
  });
});

describe('K4 aday kural — koşullar yürürlükte (requiredTermsSeq = 2)', () => {
  let env: RulesTestEnvironment;
  before(async () => {
    env = await envFor(CANDIDATE, 'termsc');
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), 'legalState/current'), { requiredTermsSeq: 2, termsSeq: 2, termsVersion: 'x' });
    });
  });
  after(async () => env?.cleanup());

  test('kabul etmemiş kullanıcı: diğer kullanıcı verisi gösteren normal okumalar REDDEDİLİR', async () => {
    const db = env.authenticatedContext('old').firestore();
    await assertFails(getDoc(doc(db, 'publicProfiles/someone')));
    await assertFails(getDocs(collection(db, 'publicProfiles')));
    await assertFails(getDoc(doc(db, 'rewards/bag')));
    await assertFails(getDoc(doc(db, 'friendRequests/old_x')));
  });
  test('kabul etmemiş kullanıcı: kendi verisi, kendi talepleri ve config AÇIK (temel haklar / kapı)', async () => {
    const db = env.authenticatedContext('old').firestore();
    await assertSucceeds(getDoc(doc(db, 'users/old')));
    await assertSucceeds(getDocs(collection(db, 'users/old/books')));
    await assertSucceeds(getDocs(query(collection(db, 'rewardClaims'), where('uid', '==', 'old'))));
    await assertSucceeds(getDoc(doc(db, 'config/app')));
  });
  test('kabul etmiş kullanıcı ve yönetici okur; eski eşik altı sürüm okuyamaz', async () => {
    const ok = env.authenticatedContext('ok').firestore();
    await assertSucceeds(getDoc(doc(ok, 'publicProfiles/someone')));
    await assertSucceeds(getDoc(doc(ok, 'rewards/bag')));
    await assertSucceeds(getDoc(doc(ok, 'friendRequests/ok_x')));
    const adm = env.authenticatedContext('admin1', { admin: true }).firestore();
    await assertSucceeds(getDoc(doc(adm, 'publicProfiles/someone')));
    await assertSucceeds(getDoc(doc(adm, 'rewards/bag')));
  });
  test('istemci yazamaz; kendi consents.termsSeq alanını değiştiremez', async () => {
    const db = env.authenticatedContext('old').firestore();
    await assertFails(setDoc(doc(db, 'users/old'), { consents: { termsSeq: 99 } }, { merge: true }));
    await assertFails(setDoc(doc(db, 'legalState/current'), { requiredTermsSeq: 0 }));
  });
});

for (const [label, rules] of [['aktif kural', ACTIVE], ['aday kural', CANDIDATE]] as const) {
  describe(`Yeni sunucu koleksiyonları istemciye KAPALI — ${label}`, () => {
    let env: RulesTestEnvironment;
    before(async () => {
      env = await envFor(rules, label === 'aktif kural' ? 'srva' : 'srvc');
    });
    after(async () => env?.cleanup());
    test('adminAuditRedactions, destructionLog, legalHolds, legalState, __testOverrides: okuma/yazma red (yönetici dahil)', async () => {
      for (const ctx of [env.authenticatedContext('old'), env.authenticatedContext('admin1', { admin: true }), env.unauthenticatedContext()]) {
        const db = ctx.firestore();
        for (const p of ['adminAuditRedactions/r1', 'destructionLog/d1', 'legalHolds/old', 'legalState/current', '__testOverrides/legal']) {
          await assertFails(getDoc(doc(db, p)));
          await assertFails(setDoc(doc(db, p), { y: 2 }));
        }
      }
    });
  });
}
