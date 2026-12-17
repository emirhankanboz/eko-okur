import { after, before, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'fs';
import { resolve } from 'path';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
  RulesTestEnvironment,
} from '@firebase/rules-unit-testing';
import { collection, deleteDoc, deleteField, doc, getDoc, getDocs, query, setDoc, updateDoc, where } from 'firebase/firestore';

let env: RulesTestEnvironment;

/** Canlı geliştirme oturumunun bilinen kimliği — bkz. `helpers.ts` üst açıklaması. Bu dosya da
 * AYNI fail-closed politikasını izler: varsayılan/canlı porta veya proje kimliğine ASLA
 * geri dönmez; `FIRESTORE_EMULATOR_HOST`/`TEST_PROJECT_ID` eksikse ya da canlı oturuma işaret
 * ediyorsa test başlamadan açık bir hatayla durur. */
const LIVE_PROJECT_ID = 'demo-eko-okur';
const LIVE_FIRESTORE_PORTS = new Set(['8080']);

before(async () => {
  const projectId = process.env.TEST_PROJECT_ID;
  if (!projectId) throw new Error('GÜVENLİ OLMAYAN TEST ÇALIŞTIRMASI ENGELLENDİ: "TEST_PROJECT_ID" ayarlanmamış.');
  if (projectId === LIVE_PROJECT_ID) {
    throw new Error(`GÜVENLİ OLMAYAN TEST ÇALIŞTIRMASI ENGELLENDİ: TEST_PROJECT_ID canlı oturumla ("${LIVE_PROJECT_ID}") aynı olamaz.`);
  }
  if (!projectId.startsWith('demo-')) {
    throw new Error(`GÜVENLİ OLMAYAN TEST ÇALIŞTIRMASI ENGELLENDİ: TEST_PROJECT_ID "demo-" önekiyle başlamalı (gerçek Firebase projesi olamaz): "${projectId}".`);
  }
  const hostPort = process.env.FIRESTORE_EMULATOR_HOST;
  if (!hostPort) throw new Error('GÜVENLİ OLMAYAN TEST ÇALIŞTIRMASI ENGELLENDİ: "FIRESTORE_EMULATOR_HOST" ayarlanmamış.');
  const [host, port] = hostPort.split(':');
  if (!host || !port) throw new Error(`GÜVENLİ OLMAYAN TEST ÇALIŞTIRMASI ENGELLENDİ: "FIRESTORE_EMULATOR_HOST" geçersiz: "${hostPort}".`);
  if (LIVE_FIRESTORE_PORTS.has(port)) {
    throw new Error(`GÜVENLİ OLMAYAN TEST ÇALIŞTIRMASI ENGELLENDİ: FIRESTORE_EMULATOR_HOST canlı oturumun portuna (${port}) işaret ediyor.`);
  }
  env = await initializeTestEnvironment({
    projectId,
    firestore: {
      rules: readFileSync(resolve(__dirname, '../../../../firestore.rules'), 'utf8'),
      host,
      port: Number(port),
    },
  });
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    // N-3 (2026-11-30, kural etkin): yönetici = token talebi + sunucu kontrollü adminRoles belgesi (gerçek akıştaki gibi).
    await setDoc(doc(db, 'adminRoles/admin1'), { uid: 'admin1', grantedBy: 'test' });
    await setDoc(doc(db, 'users/alice'), { username: 'alice', spendableXp: 100, totalXp: 100 });
    await setDoc(doc(db, 'users/bob'), { username: 'bob', spendableXp: 0, totalXp: 0 });
    await setDoc(doc(db, 'publicProfiles/alice'), { username: 'alice', totalXp: 100 });
    await setDoc(doc(db, 'quizQuestions/q1'), { text: 'Soru?', options: ['a', 'b', 'c', 'd'], correctIndex: 1, category: 'general', published: true });
    // 2026-11-27: ödüller iki dilli (kurallar içerik düzenlemesinde İngilizceyi zorunlu tutar)
    await setDoc(doc(db, 'rewards/bag'), {
      name: 'Çanta', description: 'Bez çanta.', name_en: 'Bag', description_en: 'Cloth bag.',
      priceXp: 5000, active: true, stock: 3,
    });
    await setDoc(doc(db, 'rewardClaims/c1'), { uid: 'alice', status: 'pending' });
    await setDoc(doc(db, 'users/alice/requests/r1'), { result: {} });
    await setDoc(doc(db, 'users/alice/books/b1'), { title: 'Kitap', author: 'Yazar', pages: 120, xpAwarded: 40 });
    await setDoc(doc(db, 'users/alice/bookKeys/k1'), { bookId: 'b1' });
    await setDoc(doc(db, 'adminNotifications/c1'), { claimId: 'c1', claimStatus: 'pending', readBy: {} });
    await setDoc(doc(db, 'users/alice/duels/d1'), { opponentUid: 'bob', overallStatus: 'open' });
    await setDoc(doc(db, 'duelSessions/d1'), { uidA: 'alice', uidB: 'bob', status: 'open' });
    await setDoc(doc(db, 'duelLocks/alice_bob'), { activeDuelId: 'd1' });
  });
});

after(async () => {
  await env?.cleanup();
});

const alice = () => env.authenticatedContext('alice').firestore();
const bob = () => env.authenticatedContext('bob').firestore();
const admin = () => env.authenticatedContext('admin1', { admin: true }).firestore();
const anon = () => env.unauthenticatedContext().firestore();

describe('Firestore güvenlik kuralları', () => {
  test('kullanıcı kendi profilini okur, başkasınınkini okuyamaz', async () => {
    await assertSucceeds(getDoc(doc(alice(), 'users/alice')));
    await assertFails(getDoc(doc(bob(), 'users/alice')));
    await assertSucceeds(getDoc(doc(admin(), 'users/alice')));
  });
  test('istemci XP alanlarını değiştiremez', async () => {
    await assertFails(updateDoc(doc(alice(), 'users/alice'), { spendableXp: 999999 }));
    await assertFails(setDoc(doc(alice(), 'publicProfiles/alice'), { totalXp: 999999 }));
    await assertFails(setDoc(doc(alice(), 'users/alice/books/x'), { title: 'x' }));
  });
  test('yönetici bildirimleri yalnızca yöneticiye okunur; istemciden yazılamaz', async () => {
    await assertSucceeds(getDoc(doc(admin(), 'adminNotifications/c1')));
    await assertSucceeds(getDocs(collection(admin(), 'adminNotifications')));
    await assertFails(getDoc(doc(alice(), 'adminNotifications/c1')));
    await assertFails(getDocs(collection(bob(), 'adminNotifications')));
    await assertFails(getDoc(doc(anon(), 'adminNotifications/c1')));
    // Okundu bilgisi bile doğrudan yazılamaz (adminMarkNotifications sunucuda yetki doğrular)
    await assertFails(updateDoc(doc(admin(), 'adminNotifications/c1'), { 'readBy.admin1': true }));
    await assertFails(setDoc(doc(alice(), 'adminNotifications/fake'), { claimId: 'fake' }));
    await assertFails(deleteDoc(doc(admin(), 'adminNotifications/c1')));
  });
  test('kitaplar yalnızca sahibine okunur; kimse istemciden değiştiremez/silemez', async () => {
    await assertSucceeds(getDoc(doc(alice(), 'users/alice/books/b1')));
    await assertFails(getDoc(doc(bob(), 'users/alice/books/b1')));
    await assertFails(updateDoc(doc(bob(), 'users/alice/books/b1'), { title: 'x' }));
    await assertFails(deleteDoc(doc(bob(), 'users/alice/books/b1')));
    // Sahibi de doğrudan yazamaz: düzenleme/silme yalnızca updateBook/deleteBook ile
    await assertFails(updateDoc(doc(alice(), 'users/alice/books/b1'), { pages: 5000 }));
    await assertFails(deleteDoc(doc(alice(), 'users/alice/books/b1')));
    await assertFails(deleteDoc(doc(alice(), 'users/alice/bookKeys/k1')));
    await assertFails(getDoc(doc(bob(), 'users/alice/bookKeys/k1')));
  });
  test('tekrar önleme kayıtları istemciye kapalı', async () => {
    await assertFails(getDoc(doc(alice(), 'users/alice/requests/r1')));
  });
  test('herkese açık profil yalnızca girişli kullanıcıya açık', async () => {
    await assertSucceeds(getDoc(doc(bob(), 'publicProfiles/alice')));
    await assertFails(getDoc(doc(anon(), 'publicProfiles/alice')));
  });
  test('yarışma soruları (doğru cevaplar) normal kullanıcıya kapalı', async () => {
    await assertFails(getDoc(doc(alice(), 'quizQuestions/q1')));
    await assertSucceeds(getDoc(doc(admin(), 'quizQuestions/q1')));
  });
  test('yalnızca yönetici geçerli soru ekleyebilir', async () => {
    const q = {
      text: 'Yeni soru?', options: ['a', 'b', 'c', 'd'], text_en: 'New question?', options_en: ['a', 'b', 'c', 'd'],
      correctIndex: 0, category: 'general', published: false,
    };
    await assertFails(setDoc(doc(alice(), 'quizQuestions/q2'), q));
    await assertSucceeds(setDoc(doc(admin(), 'quizQuestions/q2'), q));
    await assertFails(setDoc(doc(admin(), 'quizQuestions/q3'), { ...q, options: ['a', 'b'] }));
    // 2026-11-27: İngilizcesiz yeni soru artık reddedilir
    const { text_en: _t, options_en: _o, ...trOnly } = q;
    await assertFails(setDoc(doc(admin(), 'quizQuestions/q4'), trOnly));
  });
  test('ödül fiyatını yalnızca yönetici değiştirebilir', async () => {
    await assertFails(updateDoc(doc(alice(), 'rewards/bag'), { priceXp: 1 }));
    await assertSucceeds(updateDoc(doc(admin(), 'rewards/bag'), { priceXp: 6000 }));
    await assertFails(updateDoc(doc(admin(), 'rewards/bag'), { priceXp: -5 }));
  });
  test('kullanıcı yalnızca kendi ödül taleplerini görür ve değiştiremez', async () => {
    await assertSucceeds(getDocs(query(collection(alice(), 'rewardClaims'), where('uid', '==', 'alice'))));
    await assertFails(getDoc(doc(bob(), 'rewardClaims/c1')));
    await assertFails(updateDoc(doc(alice(), 'rewardClaims/c1'), { status: 'completed' }));
    await assertFails(updateDoc(doc(admin(), 'rewardClaims/c1'), { status: 'completed' }));
  });
  test('düello kartı yalnızca sahibine okunur; istemciden asla yazılamaz', async () => {
    await assertSucceeds(getDoc(doc(alice(), 'users/alice/duels/d1')));
    await assertFails(getDoc(doc(bob(), 'users/alice/duels/d1')));
    await assertFails(setDoc(doc(alice(), 'users/alice/duels/d1'), { overallStatus: 'completed' }));
    await assertFails(updateDoc(doc(alice(), 'users/alice/duels/d1'), { outcome: 'win' }));
  });
  test('düello oturumu ve kilit belgeleri istemciye tamamen kapalı (soru/cevap sızıntısı yok)', async () => {
    await assertFails(getDoc(doc(alice(), 'duelSessions/d1')));
    await assertFails(getDoc(doc(bob(), 'duelSessions/d1')));
    await assertFails(getDoc(doc(admin(), 'duelSessions/d1')));
    await assertFails(setDoc(doc(alice(), 'duelSessions/d1'), { status: 'completed' }));
    await assertFails(getDoc(doc(alice(), 'duelLocks/alice_bob')));
    await assertFails(setDoc(doc(alice(), 'duelLocks/alice_bob'), { activeDuelId: null }));
  });

  // L-Aşama 4: yönetici paneli (admin/lib/pages) soru/ödül düzenlerken update() ile YALNIZCA
  // kendi alanlarını gönderir → geriye uyumlu İngilizce alanlar silinmez; kurallar ek alanları reddetmez.
  test('yönetici paneli düzenlemesi text_en/options_en ve name_en/description_en alanlarını korur', async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      await setDoc(doc(db, 'quizQuestions/qen'), {
        text: "Fransa'nın başkenti neresidir?", options: ['Liyon', 'Nis', 'Paris', 'Lille'], correctIndex: 2,
        category: 'general', published: true, explanation: null,
        text_en: 'What is the capital of France?', options_en: ['Lyon', 'Nice', 'Paris', 'Lille'],
      });
      await setDoc(doc(db, 'rewards/ren'), {
        name: 'Bez Çanta', description: 'Açıklama', priceXp: 5000, active: true, stock: 5,
        name_en: 'Cloth Bag', description_en: 'Description',
      });
    });
    // questions_page.dart ile birebir aynı alan kümesi (serverTimestamp yerine sabit değer)
    await assertSucceeds(updateDoc(doc(admin(), 'quizQuestions/qen'), {
      category: 'general', text: "Fransa'nın başkenti hangi şehirdir?", options: ['Liyon', 'Nis', 'Paris', 'Lille'],
      correctIndex: 2, explanation: null, published: false, updatedAt: new Date(),
    }));
    // rewards_page.dart ile birebir aynı alan kümesi
    await assertSucceeds(updateDoc(doc(admin(), 'rewards/ren'), {
      name: 'Bez Çanta', description: 'Yeni açıklama', priceXp: 5500, stock: 4, active: true, updatedAt: new Date(),
    }));
    await env.withSecurityRulesDisabled(async (ctx) => {
      const q = (await getDoc(doc(ctx.firestore(), 'quizQuestions/qen'))).data()!;
      assert.equal(q.text_en, 'What is the capital of France?');
      assert.deepEqual(q.options_en, ['Lyon', 'Nice', 'Paris', 'Lille']);
      assert.equal(q.published, false);
      const r = (await getDoc(doc(ctx.firestore(), 'rewards/ren'))).data()!;
      assert.equal(r.name_en, 'Cloth Bag');
      assert.equal(r.description_en, 'Description');
      assert.equal(r.priceXp, 5500);
    });
    // Normal kullanıcı İngilizce alanları da yazamaz (kural değişmedi)
    await assertFails(updateDoc(doc(alice(), 'rewards/ren'), { name_en: 'Hacked' }));
    await assertFails(updateDoc(doc(alice(), 'quizQuestions/qen'), { text_en: 'Hacked' }));
    await assertFails(getDoc(doc(alice(), 'quizQuestions/qen')));
  });

  // 2026-11-27: admin paneli iki dilli içerik formları (admin/lib/content_rules.dart questionPayload /
  // rewardCreatePayload / planRewardUpdate ile BİREBİR aynı alan kümeleri).
  const adminQuestion = {
    category: 'general', text: 'Panelden eklenen soru metni?', options: ['Bir', 'İki', 'Üç', 'Dört'],
    text_en: 'Question added from the panel?', options_en: ['One', 'Two', 'Three', 'Four'],
    correctIndex: 3, explanation: null, published: true,
  };
  test('panelden iki dilli soru ve ödül oluşturma yalnızca yöneticiye açık', async () => {
    await assertSucceeds(setDoc(doc(admin(), 'quizQuestions/panel1'), { ...adminQuestion, createdAt: new Date(), updatedAt: new Date() }));
    await assertFails(setDoc(doc(alice(), 'quizQuestions/panel2'), adminQuestion));
    await assertFails(setDoc(doc(anon(), 'quizQuestions/panel3'), adminQuestion));
    await assertFails(updateDoc(doc(alice(), 'quizQuestions/panel1'), { text_en: 'x', options_en: ['a', 'b', 'c', 'd'] }));
    await assertFails(deleteDoc(doc(alice(), 'quizQuestions/panel1')));
    await assertFails(getDoc(doc(alice(), 'quizQuestions/panel1'))); // doğru cevap normal kullanıcıya sızmaz
    const reward = {
      name: 'Kitap Ayracı', description: 'Ahşap ayraç.', name_en: 'Bookmark', description_en: 'A wooden bookmark.',
      priceXp: 3000, stock: 20, icon: null, active: true, order: 4,
    };
    await assertSucceeds(setDoc(doc(admin(), 'rewards/panelR'), { ...reward, createdAt: new Date(), updatedAt: new Date() }));
    await assertFails(setDoc(doc(alice(), 'rewards/panelR2'), reward));
    await assertFails(updateDoc(doc(alice(), 'rewards/panelR'), { stock: 999 }));
    await env.withSecurityRulesDisabled(async (ctx) => {
      const q = (await getDoc(doc(ctx.firestore(), 'quizQuestions/panel1'))).data()!;
      assert.deepEqual(q.options, adminQuestion.options);
      assert.deepEqual(q.options_en, adminQuestion.options_en);
      assert.equal(q.correctIndex, 3);
      const r = (await getDoc(doc(ctx.firestore(), 'rewards/panelR'))).data()!;
      assert.equal(r.name_en, 'Bookmark');
      assert.equal(r.stock, 20);
    });
  });

  test('İngilizcesi eksik eski soru panelden İngilizce eklenerek güncellenir; Türkçe ve indeks aynen kalır', async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), 'quizQuestions/legacyQ'), {
        category: 'environment', text: 'Örnek çevre sorusu?', options: ['Plastik', 'Ağaç', 'Yakıt', 'Cam'],
        correctIndex: 1, explanation: null, published: true,
      });
    });
    await assertSucceeds(updateDoc(doc(admin(), 'quizQuestions/legacyQ'), {
      category: 'environment', text: 'Örnek çevre sorusu?', options: ['Plastik', 'Ağaç', 'Yakıt', 'Cam'],
      text_en: 'Sample environment question?', options_en: ['Plastic', 'Wood', 'Fuel', 'Glass'],
      correctIndex: 1, explanation: null, published: true, updatedAt: new Date(),
    }));
    await env.withSecurityRulesDisabled(async (ctx) => {
      const q = (await getDoc(doc(ctx.firestore(), 'quizQuestions/legacyQ'))).data()!;
      assert.equal(q.text, 'Örnek çevre sorusu?');
      assert.equal(q.correctIndex, 1);
      assert.equal(q.options_en[1], 'Wood');
    });
  });
});

// ============================================================================
// 2026-11-27 — İngilizce içerik zorunluluğu (firestore.rules: hasText, fourOptions, validQuestion,
// publishOnlyChange, validRewardBase, validRewardText)
// ============================================================================
describe('Kurallar: iki dilli içerik zorunluluğu', () => {
  const Q = {
    category: 'general', text: 'Geçerli bir soru metni?', options: ['Bir', 'İki', 'Üç', 'Dört'],
    text_en: 'A valid question text?', options_en: ['One', 'Two', 'Three', 'Four'],
    correctIndex: 1, explanation: null, published: true,
  };
  const R = {
    name: 'Ayraç', description: 'Ahşap ayraç.', name_en: 'Bookmark', description_en: 'A wooden bookmark.',
    priceXp: 3000, stock: 10, icon: 'bag', active: true, order: 5,
  };
  const seed = (path: string, data: Record<string, unknown>) =>
    env.withSecurityRulesDisabled(async (ctx) => { await setDoc(doc(ctx.firestore(), path), data); });
  const read = async (path: string) => {
    let out: Record<string, unknown> | undefined;
    await env.withSecurityRulesDisabled(async (ctx) => { out = (await getDoc(doc(ctx.firestore(), path))).data(); });
    return out!;
  };
  const without = (o: Record<string, unknown>, ...keys: string[]) =>
    Object.fromEntries(Object.entries(o).filter(([k]) => !keys.includes(k)));

  test('soru oluşturma: geçerli iki dilli soru yalnızca yöneticiye', async () => {
    await assertSucceeds(setDoc(doc(admin(), 'quizQuestions/v1'), Q));
    await assertSucceeds(setDoc(doc(admin(), 'quizQuestions/v2'), { ...Q, explanation: 'Kısa açıklama.' }));
    await assertFails(setDoc(doc(alice(), 'quizQuestions/v3'), Q));
    await assertFails(setDoc(doc(anon(), 'quizQuestions/v4'), Q));
  });

  test('soru oluşturma: eksik / geçersiz İngilizce veya Türkçe reddedilir', async () => {
    const bad: Record<string, Record<string, unknown>> = {
      noTextEn: without(Q, 'text_en'),
      noOptionsEn: without(Q, 'options_en'),
      noEnglishAtAll: without(Q, 'text_en', 'options_en'),
      threeOptionsEn: { ...Q, options_en: ['One', 'Two', 'Three'] },
      fiveOptionsEn: { ...Q, options_en: ['1', '2', '3', '4', '5'] },
      emptyOptionEn: { ...Q, options_en: ['One', '', 'Three', 'Four'] },
      blankOptionEn: { ...Q, options_en: ['One', '   ', 'Three', 'Four'] },
      numberOptionEn: { ...Q, options_en: ['One', 2, 'Three', 'Four'] },
      shortTextEn: { ...Q, text_en: 'Why' },
      blankTextEn: { ...Q, text_en: '        ' },
      longTextEn: { ...Q, text_en: 'x'.repeat(501) },
      longOptionEn: { ...Q, options_en: ['One', 'x'.repeat(201), 'Three', 'Four'] },
      textEnNotString: { ...Q, text_en: 12345 },
      emptyOptionTr: { ...Q, options: ['Bir', '', 'Üç', 'Dört'] },
      longTextTr: { ...Q, text: 'x'.repeat(501) },
      badCorrect: { ...Q, correctIndex: 4 },
      badCategory: { ...Q, category: 'sports' },
      longExplanation: { ...Q, explanation: 'x'.repeat(1001) },
      numberExplanation: { ...Q, explanation: 5 },
      publishedNotBool: { ...Q, published: 'yes' },
    };
    for (const [name, data] of Object.entries(bad)) {
      await assertFails(setDoc(doc(admin(), `quizQuestions/bad_${name}`), data));
    }
    // sınır değerleri geçerli
    await assertSucceeds(setDoc(doc(admin(), 'quizQuestions/edge'), {
      ...Q, text_en: 'x'.repeat(500), options_en: ['x'.repeat(200), 'b', 'c', 'd'], explanation: 'x'.repeat(1000),
    }));
    await assertSucceeds(setDoc(doc(admin(), 'quizQuestions/multiline'), {
      ...Q, text: ['Satır bir', 'satır iki?'].join('\n'), text_en: ['Line one', 'line two?'].join('\n'),
    }));
  });

  test('mevcut İngilizce alanlar silinemez, boşaltılamaz, geçersizleştirilemez', async () => {
    await seed('quizQuestions/en1', Q);
    await assertFails(updateDoc(doc(admin(), 'quizQuestions/en1'), { text_en: deleteField() }));
    await assertFails(updateDoc(doc(admin(), 'quizQuestions/en1'), { options_en: deleteField() }));
    await assertFails(updateDoc(doc(admin(), 'quizQuestions/en1'), { text_en: '' }));
    await assertFails(updateDoc(doc(admin(), 'quizQuestions/en1'), { text_en: '     ' }));
    await assertFails(updateDoc(doc(admin(), 'quizQuestions/en1'), { options_en: ['One', '', 'Three', 'Four'] }));
    await assertFails(updateDoc(doc(admin(), 'quizQuestions/en1'), { options_en: ['One', 'Two'] }));
    await assertFails(updateDoc(doc(admin(), 'quizQuestions/en1'), { options_en: null }));
    // Yayında + geçerli içerik düzenlemesi serbest
    await assertSucceeds(updateDoc(doc(admin(), 'quizQuestions/en1'), { published: false }));
    await assertSucceeds(updateDoc(doc(admin(), 'quizQuestions/en1'), { text_en: 'An updated question text?', updatedAt: new Date() }));
    const d = await read('quizQuestions/en1');
    assert.deepEqual(d.options_en, Q.options_en);
    assert.equal(d.correctIndex, 1);
    assert.equal(d.published, false);
  });

  test('İngilizcesiz eski soru: yalnızca Yayında değişir; içerik düzenlemesi çeviriyi zorunlu kılar', async () => {
    await seed('quizQuestions/old1', without(Q, 'text_en', 'options_en'));
    await assertSucceeds(updateDoc(doc(admin(), 'quizQuestions/old1'), { published: false })); // panel liste anahtarı
    await assertFails(updateDoc(doc(admin(), 'quizQuestions/old1'), { published: 'no' }));
    await assertFails(updateDoc(doc(admin(), 'quizQuestions/old1'), { published: true, updatedAt: new Date() }));
    await assertFails(updateDoc(doc(admin(), 'quizQuestions/old1'), { text: 'Değiştirilmiş soru metni?' }));
    await assertFails(updateDoc(doc(admin(), 'quizQuestions/old1'), { explanation: 'Yeni açıklama' }));
    await assertFails(updateDoc(doc(admin(), 'quizQuestions/old1'), { text_en: 'Only the text?' })); // seçenekler eksik
    await assertFails(updateDoc(doc(alice(), 'quizQuestions/old1'), { published: true })); // yetkisiz
    await assertSucceeds(updateDoc(doc(admin(), 'quizQuestions/old1'), {
      text_en: 'A valid question text?', options_en: ['One', 'Two', 'Three', 'Four'], updatedAt: new Date(),
    }));
    const d = await read('quizQuestions/old1');
    assert.equal(d.text, Q.text);
    assert.deepEqual(d.options, Q.options);
    assert.equal(d.correctIndex, 1);
  });

  test('normal kullanıcı soruları ve doğru cevapları okuyamaz (tekil ve liste)', async () => {
    await seed('quizQuestions/secret', Q);
    await assertFails(getDoc(doc(alice(), 'quizQuestions/secret')));
    await assertFails(getDocs(collection(alice(), 'quizQuestions')));
    await assertFails(getDocs(query(collection(alice(), 'quizQuestions'), where('category', '==', 'general'))));
    await assertFails(getDoc(doc(anon(), 'quizQuestions/secret')));
    await assertFails(deleteDoc(doc(alice(), 'quizQuestions/secret')));
    await assertSucceeds(getDoc(doc(admin(), 'quizQuestions/secret')));
  });

  test('ödül oluşturma: iki dil zorunlu; tipler ve uzunluklar doğrulanır', async () => {
    await assertSucceeds(setDoc(doc(admin(), 'rewards/r_ok'), R));
    await assertSucceeds(setDoc(doc(admin(), 'rewards/r_ok2'), { ...R, stock: null, icon: null }));
    await assertFails(setDoc(doc(alice(), 'rewards/r_user'), R));
    await assertFails(setDoc(doc(anon(), 'rewards/r_anon'), R));
    const bad: Record<string, Record<string, unknown>> = {
      noNameEn: without(R, 'name_en'),
      noDescriptionEn: without(R, 'description_en'),
      noDescription: without(R, 'description'),
      emptyNameEn: { ...R, name_en: '' },
      blankDescriptionEn: { ...R, description_en: '   ' },
      longNameEn: { ...R, name_en: 'x'.repeat(81) },
      longDescriptionEn: { ...R, description_en: 'x'.repeat(501) },
      longName: { ...R, name: 'x'.repeat(81) },
      nameEnNotString: { ...R, name_en: 7 },
      zeroPrice: { ...R, priceXp: 0 },
      floatPrice: { ...R, priceXp: 10.5 },
      negativeStock: { ...R, stock: -1 },
      longIcon: { ...R, icon: 'x'.repeat(41) },
      orderNotInt: { ...R, order: 'first' },
      activeNotBool: { ...R, active: 1 },
    };
    for (const [name, data] of Object.entries(bad)) {
      await assertFails(setDoc(doc(admin(), `rewards/bad_${name}`), data));
    }
  });

  test('ödülde İngilizce silinemez/boşaltılamaz; geçerli düzenleme ve stok değişimi serbest', async () => {
    await seed('rewards/r_en', R);
    await assertFails(updateDoc(doc(admin(), 'rewards/r_en'), { name_en: deleteField() }));
    await assertFails(updateDoc(doc(admin(), 'rewards/r_en'), { description_en: '' }));
    await assertFails(updateDoc(doc(admin(), 'rewards/r_en'), { name_en: '  ' }));
    await assertFails(updateDoc(doc(admin(), 'rewards/r_en'), { description: deleteField() }));
    await assertSucceeds(updateDoc(doc(admin(), 'rewards/r_en'), { description_en: 'Updated.', updatedAt: new Date() }));
    await assertSucceeds(updateDoc(doc(admin(), 'rewards/r_en'), { stock: 7 }));
    await assertFails(updateDoc(doc(alice(), 'rewards/r_en'), { stock: 999 }));
    const d = await read('rewards/r_en');
    assert.equal(d.name_en, 'Bookmark');
    assert.equal(d.stock, 7);
    assert.equal(d.priceXp, 3000);
  });

  test('İngilizcesiz eski ödül: yalnızca aktiflik değişir; içerik/fiyat düzenlemesi çeviriyi zorunlu kılar', async () => {
    await seed('rewards/r_old', { name: 'Eski Ödül', description: 'Eski açıklama.', priceXp: 1000, stock: 3, active: true });
    await assertSucceeds(updateDoc(doc(admin(), 'rewards/r_old'), { active: false, updatedAt: new Date() }));
    await assertFails(updateDoc(doc(admin(), 'rewards/r_old'), { priceXp: 1200 }));
    await assertFails(updateDoc(doc(admin(), 'rewards/r_old'), { name: 'Yeni Ad' }));
    await assertSucceeds(updateDoc(doc(admin(), 'rewards/r_old'), {
      name_en: 'Old Reward', description_en: 'Old description.', priceXp: 1200, updatedAt: new Date(),
    }));
    const d = await read('rewards/r_old');
    assert.equal(d.priceXp, 1200);
    assert.equal(d.stock, 3);
  });

  test('kullanıcılar ödülleri görüntülemeye devam eder; anonim göremez; talep istemciden yazılamaz', async () => {
    await seed('rewards/r_view', R);
    await assertSucceeds(getDoc(doc(alice(), 'rewards/r_view')));
    await assertSucceeds(getDocs(query(collection(bob(), 'rewards'), where('active', '==', true))));
    await assertFails(getDoc(doc(anon(), 'rewards/r_view')));
    await assertFails(setDoc(doc(alice(), 'rewardClaims/x'), { uid: 'alice', rewardId: 'r_view', status: 'pending' }));
  });
});
