import { FieldValue } from 'firebase-admin/firestore';
import { AVATAR_IDS, DISPLAY_NAME_MAX, EXPLICIT_CONSENT_VERSION, USERNAME_REGEX } from '../config';
import { auth, col, db, userRef, userSub } from '../lib/firebase';
import { bool, obj, requireAuth, str } from '../lib/http';
import { registrationCallable, rightsCallable, termsPendingFor, userCallable } from '../lib/access';
import { parseLegalLanguage } from '../lib/legal';
import {
  effectiveLegalRegistry,
  legalEventDoc,
  legalEventsRef,
  legalStatus,
  legalUpdate,
  registrationLegal,
  stateSnapshotDoc,
} from '../lib/legalVersions';
import { notificationRef } from '../lib/notifications';
import { effectiveStreak } from '../lib/rules';
import { emptyCounters, UserTx } from '../lib/userTx';
import { appError } from '../lib/errors';
import { scrubUserDuels } from '../lib/accountDeletion';
import { redactAuditForDeletedUser } from '../lib/auditRedaction';
import { recordDestruction } from '../lib/destruction';
import { isInappropriateName } from '../lib/nameFilter';
import { reconcileStoredDuel } from './duels';

function normalizeUsername(v: unknown): string {
  const u = str(v, 'Kullanıcı adı', 3, 20).toLowerCase();
  if (!USERNAME_REGEX.test(u))
    throw appError('invalid-argument', 'usernameFormat');
  return u;
}

/**
 * Avatar kimliği doğrulaması (DECISIONS.md D-31). `undefined` döner: alan hiç gönderilmemiş
 * (ör. kayıt sırasında seçim atlanmış, ya da updateProfile'da bu alan değiştirilmiyor).
 * `null` döner: kullanıcı bilinçli olarak avatarını kaldırdı (boş gönderildi).
 * Aksi hâlde 20 izinli değerden biri olmalı; değilse `invalid-argument`.
 */
function parseAvatarId(v: unknown): string | null | undefined {
  if (v === undefined) return undefined;
  if (v === null || v === '') return null;
  if (typeof v !== 'string' || !AVATAR_IDS.includes(v)) throw appError('invalid-argument', 'invalidAvatar');
  return v;
}

/** Kullanıcı adı müsait mi? (Kayıt formunda anlık kontrol için.) */
export const checkUsername = registrationCallable(async (req) => {
  requireAuth(req);
  const username = normalizeUsername(obj(req.data).username);
  if (isInappropriateName(username)) throw appError('invalid-argument', 'usernameInappropriate');
  const snap = await col.usernames().doc(username).get();
  return { available: !snap.exists };
});

/**
 * Firebase Auth ile hesap oluşturulduktan sonra profil kaydını tamamlar.
 * KVKK aydınlatma metninin okunduğu (zorunlu) ve açık rıza (isteğe bağlı) AYRI kaydedilir; kullanım koşulları yalnızca
 * bir sürüm YÜRÜRLÜKTEYSE istenir (bugün değil — lib/legalVersions.ts). Her kayıt `legalEvents` geçmişine de eklenir.
 */
export const completeRegistration = registrationCallable(async (req) => {
  const uid = requireAuth(req);
  const d = obj(req.data);
  const username = normalizeUsername(d.username);
  const displayName = str(d.displayName, 'Görünen ad', 2, DISPLAY_NAME_MAX);
  // Aydınlatma bildirimi zorunlu; açık rıza isteğe bağlı; koşullar yalnızca yürürlükteyse (registrationLegal doğrular).
  const legal = registrationLegal(d, await effectiveLegalRegistry(), FieldValue.serverTimestamp());
  const userRole = str(d.userRole ?? 'general', 'Kullanıcı rolü', 3, 20);
  if (!['bookworm', 'student', 'nature', 'general'].includes(userRole))
    throw appError('invalid-argument', 'invalidUserRole');
  const avatarId = parseAvatarId(d.avatarId) ?? null; // kayıtta seçilmemişse null (varsayılan simge)
  // Uygunsuz ad filtresi (2026-11-28; yerel liste, lib/nameFilter.ts)
  if (isInappropriateName(username)) throw appError('invalid-argument', 'usernameInappropriate');
  if (isInappropriateName(displayName)) throw appError('invalid-argument', 'displayNameInappropriate');
  // Silinmiş (Auth hesabı kaldırılmış) bir kullanıcının hâlâ geçerli kimlik belirteciyle profilini yeniden
  // oluşturması engellenir.
  if (!(await auth.getUser(uid).catch(() => null))) throw appError('failed-precondition', 'profileNotFound');

  return db.runTransaction(async (tx) => {
    const uRef = userRef(uid);
    const nameRef = col.usernames().doc(username);
    const [u, n] = await tx.getAll(uRef, nameRef);
    if (u.exists) {
      if (u.data()!.username === username) return { ok: true, alreadyRegistered: true };
      throw appError('already-exists', 'profileExists');
    }
    if (n.exists) throw appError('already-exists', 'usernameTaken');
    const ts = FieldValue.serverTimestamp();
    tx.set(nameRef, { uid, createdAt: ts });
    tx.set(uRef, {
      username,
      displayName,
      userRole,
      avatarId,
      spendableXp: 0,
      totalXp: 0,
      counters: emptyCounters(),
      co2eKgTotal: 0,
      streak: { current: 0, best: 0, lastDayKey: null },
      badges: [],
      // Dil alanları yalnızca istemci bildirdiyse (onay anındaki dil); yoksa hiç yazılmaz.
      consents: legal.consents,
      createdAt: ts,
    });
    // Ekleme-yalnızca hukuki geçmiş (aynı transaction: profil ↔ geçmiş tutarlı).
    for (const e of legal.events) tx.create(legalEventsRef(uid).doc(), legalEventDoc(e, ts));
    tx.set(col.publicProfiles().doc(uid), {
      username,
      usernameLower: username,
      displayName,
      avatarId,
      totalXp: 0,
      weeklyXp: 0,
      weekKey: '',
      badges: [],
      streak: 0,
      // Zaman alanı YOK (2026-11-27 veri azaltma): herkese açık profil her girişli kullanıcıya okunur; kayıt
      // tarihi yalnızca özel `users/{uid}.createdAt`'te tutulur. İzinli alanlar: lib/publicProfile.ts.
    });
    return { ok: true, alreadyRegistered: false };
  });
});

/**
 * Görünen ad, kullanıcı adı, rol ve/veya avatar değişikliği. Yalnızca GÖNDERİLEN alanlar
 * güncellenir (`{merge: true}`); XP, rozet, arkadaşlık vb. diğer kullanıcı verileri bu
 * fonksiyonla asla değişmez — DECISIONS.md D-31.
 */
export const updateProfile = userCallable(async (req) => {
  const uid = requireAuth(req);
  const d = obj(req.data);
  const displayName = d.displayName !== undefined ? str(d.displayName, 'Görünen ad', 2, DISPLAY_NAME_MAX) : undefined;
  const newUsername = d.username !== undefined ? normalizeUsername(d.username) : undefined;
  const userRole = d.userRole !== undefined ? str(d.userRole, 'Kullanıcı rolü', 3, 20) : undefined;
  if (userRole !== undefined && !['bookworm', 'student', 'nature', 'general'].includes(userRole))
    throw appError('invalid-argument', 'invalidUserRole');
  const avatarId = parseAvatarId(d.avatarId);

  return db.runTransaction(async (tx) => {
    const uSnap = await tx.get(userRef(uid));
    if (!uSnap.exists || uSnap.data()!.accountDeletion) throw appError('failed-precondition', 'profileNotFound');
    const oldUsername = uSnap.data()!.username as string;
    const changeName = newUsername !== undefined && newUsername !== oldUsername;
    // Uygunsuz ad filtresi yalnızca DEĞİŞEN ada uygulanır: mevcut hesaplar başka bir alanı (ör. avatar) güncellerken
    // engellenmez ve otomatik değiştirilmez (2026-11-28).
    if (changeName && isInappropriateName(newUsername!)) throw appError('invalid-argument', 'usernameInappropriate');
    if (displayName !== undefined && displayName !== uSnap.data()!.displayName && isInappropriateName(displayName))
      throw appError('invalid-argument', 'displayNameInappropriate');
    if (changeName) {
      const taken = await tx.get(col.usernames().doc(newUsername!));
      if (taken.exists) throw appError('already-exists', 'usernameTaken');
    }
    const userPatch: Record<string, unknown> = { updatedAt: FieldValue.serverTimestamp() };
    const pubPatch: Record<string, unknown> = {};
    if (userRole !== undefined) userPatch.userRole = userRole;
    if (displayName !== undefined) {
      userPatch.displayName = displayName;
      pubPatch.displayName = displayName;
    }
    if (avatarId !== undefined) {
      // null: kullanıcı avatarını kaldırdı (varsayılan baş harf simgesine döner).
      userPatch.avatarId = avatarId;
      pubPatch.avatarId = avatarId;
    }
    if (changeName) {
      tx.delete(col.usernames().doc(oldUsername));
      tx.set(col.usernames().doc(newUsername!), { uid, createdAt: FieldValue.serverTimestamp() });
      userPatch.username = newUsername;
      pubPatch.username = newUsername;
      pubPatch.usernameLower = newUsername;
    }
    tx.set(userRef(uid), userPatch, { merge: true });
    if (Object.keys(pubPatch).length) tx.set(col.publicProfiles().doc(uid), pubPatch, { merge: true });
    return { ok: true };
  });
});

/**
 * Açık rızanın verilmesi / geri alınması. KVKK aydınlatma kaydına (sürüm, tarih, dil) DOKUNULMAZ.
 * `explicitConsentLanguage`: bu kararın verildiği andaki metin dili; gönderilmezse (eski istemci) önceki
 * kararın dili bu yeni karara yanlışlıkla bağlanmasın diye alan SİLİNİR. Dil değişimi tek başına bu
 * fonksiyonu çağırmaz (istemci yalnızca anahtar değiştirildiğinde çağırır).
 * Yalnızca var olan ve silinmekte olmayan profil güncellenir (silinen kullanıcının kaydı yeniden oluşmaz).
 */
export const updateConsent = rightsCallable(async (req) => {
  const uid = requireAuth(req);
  const d = obj(req.data);
  const explicitConsent = bool(d.explicitConsent, 'Açık rıza');
  const explicitConsentLanguage = parseLegalLanguage(d.explicitConsentLanguage);
  // K4: temel hak — koşulları kabul etmemiş kullanıcı rızasını GERİ ÇEKEBİLİR; yeni rıza vermek normal işlemdir.
  if (explicitConsent && (await termsPendingFor(uid))) throw appError('failed-precondition', 'termsRequired', undefined, { termsRequired: true });
  await db.runTransaction(async (tx) => {
    const u = await tx.get(userRef(uid));
    if (!u.exists || u.data()!.accountDeletion) throw appError('failed-precondition', 'profileNotFound');
    const ts = FieldValue.serverTimestamp();
    // T-2: önceki durum geçmişe birebir kopyalanır (ezilmez), sonra karar olayı eklenir.
    const snap = stateSnapshotDoc(u.data()!.consents, 'explicit_consent_change', ts);
    if (snap) tx.create(legalEventsRef(uid).doc(), snap);
    tx.create(
      legalEventsRef(uid).doc(),
      legalEventDoc(
        {
          type: explicitConsent ? 'consent_given' : 'consent_withdrawn',
          document: 'explicitConsent',
          version: EXPLICIT_CONSENT_VERSION,
          language: explicitConsentLanguage,
          source: 'profile',
        },
        ts,
      ),
    );
    tx.update(userRef(uid), {
      'consents.explicitConsent': explicitConsent,
      'consents.explicitConsentVersion': EXPLICIT_CONSENT_VERSION,
      'consents.explicitConsentAt': ts,
      'consents.explicitConsentLanguage': explicitConsentLanguage ?? FieldValue.delete(),
      // Geri alma tarihi ayrıca tutulur; yeniden rıza verilince önceki geri alma tarihi geçmişte (snapshot) kalır.
      'consents.explicitConsentWithdrawnAt': explicitConsent ? FieldValue.delete() : ts,
    });
  });
  return { ok: true };
});

/**
 * T-2: yeni bir aydınlatma metni / koşul sürümü yürürlüğe girdiğinde yeniden bilgilendirme ve koşul kabulü. Yalnızca
 * YÜRÜRLÜKTEKİ sürüm kabul edilir; önceki durum geçmişe kopyalanır. Açık rıza bu yoldan verilmez (`updateConsent`).
 * Bugün bekleyen işlem yoktur (tüm hesaplar `2026-11-v1`, koşullar yürürlükte değil) → istemci bu çağrıyı yapmaz.
 */
export const acknowledgeLegalUpdate = rightsCallable(async (req) => {
  const uid = requireAuth(req);
  const d = obj(req.data);
  const reg = await effectiveLegalRegistry();
  return db.runTransaction(async (tx) => {
    const u = await tx.get(userRef(uid));
    if (!u.exists || u.data()!.accountDeletion) throw appError('failed-precondition', 'profileNotFound');
    const ts = FieldValue.serverTimestamp();
    const { patch, event } = legalUpdate(d, reg, ts);
    const before = legalStatus(u.data()!.consents, reg);
    // Zaten güncel → tekrar istek yeni olay üretmez (idempotent).
    if (!before.required.some((r) => r.document === event.document)) return { ok: true, alreadyCurrent: true };
    const snap = stateSnapshotDoc(u.data()!.consents, 'legal_update', ts);
    if (snap) tx.create(legalEventsRef(uid).doc(), snap);
    tx.create(legalEventsRef(uid).doc(), legalEventDoc(event, ts));
    tx.update(userRef(uid), patch);
    return { ok: true, alreadyCurrent: false };
  });
});

/**
 * Uygulama her açıldığında çağrılır. Günün ilk çağrısında:
 * günlük açılış görevi (+5), seri, haftalık aktif gün sayacı güncellenir.
 * Aynı gün tekrar çağrıldığında XP vermez (idempotent).
 */
export const dailyCheckIn = userCallable(async (req) => {
  const uid = requireAuth(req);
  return db.runTransaction(async (tx) => {
    const ctx = await new UserTx(tx, uid).load();
    const first = ctx.markOpened();
    if (first) {
      ctx.settleQuests();
      ctx.refreshBadges();
      ctx.commit();
    }
    return {
      firstOpenToday: first,
      dayKey: ctx.p.dayKey,
      weekKey: ctx.p.weekKey,
      streak: effectiveStreak(ctx.user.streak, ctx.p.dayKey),
      ...ctx.summary(),
    };
  });
});

/**
 * Hesap silme. Son 5 dakika içinde yeniden kimlik doğrulama gerektirir. TEKRAR DENENEBİLİR: her adım
 * idempotenttir; yarıda kalan bir silme aynı çağrıyla tamamlanır.
 * 0) İşaretleme (tek transaction): `users/{uid}.accountDeletion` yazılır; herkese açık profil ve kullanıcı adı
 *    rezervasyonu (yalnızca hâlâ bu kullanıcıya aitse) silinir. Bundan sonra yeni düello, arkadaşlık, XP/profil
 *    yazımı bu kullanıcı için OLUŞAMAZ (ilgili işlemler bu belgeleri kendi transaction'larında okur).
 * 1) Bekleyen ödül talepleri iptal edilir, stok geri verilir; tamamlanmış/red talepler ve yönetici bildirimleri
 *    muhasebe için kişisel veriden arındırılarak saklanır.
 * 2) Düellolar: rakibin geçmişi/sonuçları/XP'si korunarak kimlikten arındırılır (accountDeletion.ts).
 * 3) Arkadaşlıklar, istekler, yarışma/oyun oturumları, profil ve tüm alt koleksiyonlar silinir.
 * 4) Firebase Auth hesabı silinir (zaten silinmişse hata verilmez).
 */
export const deleteAccount = rightsCallable(async (req) => {
  const uid = requireAuth(req);
  const authTime = Number(req.auth!.token.auth_time ?? 0) * 1000;
  if (Date.now() - authTime > 5 * 60 * 1000)
    throw appError('failed-precondition', 'reauthRequired', undefined, { reauth: true });
  await deleteUserData(uid, 'user');
  return { ok: true };
});

/**
 * Hesap silmenin TEK ortak sunucu altyapısı (2026-11-28): kullanıcının kendi silmesi (`deleteAccount`) ve yönetici
 * silmesi (`adminDeleteUser`) aynı adımları kullanır — iki ayrı silme mekanizması YOKTUR. Her adım idempotent'tir;
 * yarıda kalan silme aynı çağrıyla güvenle tamamlanır. [by] yalnızca otomatik iptal edilen talebin notunu belirler.
 * Teslim kanıtı dosyaları ve yönetici denetim kayıtları mevcut saklama yaklaşımıyla KORUNUR (silinmez).
 */
export async function deleteUserData(uid: string, by: 'user' | 'admin', adminUid?: string): Promise<void> {
  const actor = by === 'admin' && adminUid ? ({ type: 'admin', adminUid } as const) : ({ type: 'system', process: 'accountDeletion' } as const);
  // 0) İşaretleme
  await db.runTransaction(async (tx) => {
    const u = await tx.get(userRef(uid));
    const username = u.exists ? (u.data()!.username as string | undefined) : undefined;
    const nameSnap = username ? await tx.get(col.usernames().doc(username)) : null;
    if (u.exists && !u.data()!.accountDeletion)
      tx.update(userRef(uid), { accountDeletion: { startedAt: FieldValue.serverTimestamp() } });
    tx.delete(col.publicProfiles().doc(uid));
    if (nameSnap?.exists && nameSnap.data()!.uid === uid) tx.delete(nameSnap.ref);
  });

  // 1) Ödül talepleri
  const claims = await col.rewardClaims().where('uid', '==', uid).get();
  // K10: talep kimlikleri anonimleştirmeden ÖNCE toplanır (denetim kaydı redaksiyonu için; yalnızca bellekte).
  const claimIds = claims.docs.map((c) => c.id);
  for (const c of claims.docs) {
    await db.runTransaction(async (tx) => {
      const snap = await tx.get(c.ref);
      const data = snap.data()!;
      if (data.uid !== uid) return; // eşzamanlı bir silme denemesi zaten işledi
      const notif = await tx.get(notificationRef(c.id));
      const patch: Record<string, unknown> = {
        uid: null,
        username: 'silinmiş kullanıcı',
        userDeleted: true,
        // Saklama değerlendirmesi için silinme tarihi (2026-11-27). Teslim kanıtı dosyası SİLİNMEZ; saklama
        // süresi hukuken belirlenene kadar `proofRetentionReview` ile işaretlenir.
        userDeletedAt: FieldValue.serverTimestamp(),
        ...(data.proofPath ? { proofRetentionReview: 'pendingLegalDecision' } : {}),
        updatedAt: FieldValue.serverTimestamp(),
      };
      if (data.status === 'pending') {
        const rewardRef = col.rewards().doc(data.rewardId);
        const r = await tx.get(rewardRef);
        if (r.exists && typeof r.data()!.stock === 'number') tx.update(rewardRef, { stock: FieldValue.increment(1) });
        patch.status = 'cancelled';
        // Sonuçlanma zamanı (saklama başlangıcı) yalnızca bekleyen → iptal geçişinde yazılır.
        patch.resolvedAt = FieldValue.serverTimestamp();
        patch.adminNote =
          by === 'admin'
            ? 'Hesap yönetici tarafından silindi; talep otomatik iptal edildi.'
            : 'Kullanıcı hesabını sildi; talep otomatik iptal edildi.';
      }
      tx.update(c.ref, patch);
      // Yönetici bildirimi de anonimleştirilir.
      if (notif.exists) {
        tx.update(notif.ref, {
          uid: null,
          username: 'silinmiş kullanıcı',
          body: `@silinmiş kullanıcı · ${data.rewardName} · ${data.priceXp} XP`,
          claimStatus: patch.status ?? data.status,
          updatedAt: FieldValue.serverTimestamp(),
        });
      }
    });
  }

  // 1b) Yönetici erişim kayıtları (adminAudit) DEĞİŞTİRİLMEZ ve SİLİNMEZ (saklama süresi / hukuki dayanak hukukçu
  // kararına bağlı). Kullanıcının silindiği, ayrı ve uid İÇERMEYEN bir notla belirtilir (belge kimliği = kayıt
  // kimliği). create(): not zaten varsa (tekrar deneme) ilk not korunur.
  const audits = await col.adminAudit().where('target', '==', uid).get();
  for (const a of audits.docs) {
    await col
      .adminAuditAnnotations()
      .doc(a.id)
      .create({ auditId: a.id, subjectDeleted: true, at: FieldValue.serverTimestamp() })
      .catch((e: { code?: number }) => {
        if (e?.code !== 6) throw e; // 6 = ALREADY_EXISTS
      });
  }

  // 1b') N-3: varsa yönetici yetkisi aynası (adminRoles/{uid}) da silinir. Yönetici hesapları panelden silinemez;
  // bu yalnızca yöneticinin kendi hesabını silmesi veya bayat kayıt için geçerlidir. İdempotent.
  await db.collection('adminRoles').doc(uid).delete();

  // 1c) Engelleme kayıtları (2026-11-28): iki yönde temizlenir (diğer kullanıcıların listelerinde silinen kişi kalmaz).
  const [myBlocks, blockedBy] = await Promise.all([userSub(uid, 'blocks').get(), userSub(uid, 'blockedBy').get()]);
  if (!myBlocks.empty || !blockedBy.empty) {
    const bw = db.bulkWriter();
    myBlocks.docs.forEach((b) => void bw.delete(userSub(b.id, 'blockedBy').doc(uid)));
    blockedBy.docs.forEach((b) => void bw.delete(userSub(b.id, 'blocks').doc(uid)));
    await bw.close();
  }

  // 1d) Şikâyetler (2026-11-28): moderasyon kaydı olarak SAKLANIR ama silinen kullanıcıdan arındırılır. Belge kimliği
  // (`{şikâyetEden}_{şikâyetEdilen}`) uid içerdiğinden kayıt rastgele kimlikli yeni belgeye taşınır. Silinen kullanıcıya
  // yönelik açık şikâyet "hesap silindi" olarak sonuçlanır. Saklama süresi hukuki karara bağlıdır (değiştirilmedi).
  const [asTarget, asReporter, limits] = await Promise.all([
    col.userReports().where('targetUid', '==', uid).get(),
    col.userReports().where('reporterUid', '==', uid).get(),
    col.reportLimits().where('uid', '==', uid).get(),
  ]);
  // K10: uid içeren eski şikâyet kimlikleri (resolve_report denetim kayıtlarının hedefi) redaksiyon için toplanır.
  const reportIds = [...new Set([...asTarget.docs, ...asReporter.docs].map((r) => r.id))];
  for (const r of [...asTarget.docs, ...asReporter.docs]) {
    await db.runTransaction(async (tx) => {
      const snap = await tx.get(r.ref);
      if (!snap.exists) return; // aynı belge iki listede (kendini şikâyet edemez; yine de güvenli) veya tekrar deneme
      const data = { ...snap.data()! };
      if (data.targetUid === uid) {
        Object.assign(data, { targetUid: null, targetUsername: 'silinmiş kullanıcı', targetDisplayName: null, targetDeleted: true });
        if (data.status === 'open')
          Object.assign(data, { status: 'resolved', resolution: 'accountDeleted', resolvedAt: FieldValue.serverTimestamp() });
      }
      if (data.reporterUid === uid) Object.assign(data, { reporterUid: null, reporterUsername: null, reporterDeleted: true });
      tx.set(col.userReports().doc(), data);
      tx.delete(r.ref);
    });
  }
  if (!limits.empty) {
    const bw = db.bulkWriter();
    limits.docs.forEach((l) => void bw.delete(l.ref));
    await bw.close();
  }

  // 2) Düellolar (rakip kartları + oturumlar kimlikten arındırılır; açık düello iptal; iki taraf da silinmişse kaldırılır)
  const duelResult = await scrubUserDuels(uid, reconcileStoredDuel);
  await recordDestruction({ category: 'deletedUserDuelHistory', method: 'pseudonymisation', count: duelResult.scrubbed - duelResult.removed, actor, result: 'completed' });
  await recordDestruction({ category: 'deletedUserDuelHistory', method: 'deletion', count: duelResult.removed, actor, result: 'completed' });

  // 2b) K10: yönetici denetim kayıtlarında gereksiz kişisel veriler GERÇEKTEN kaldırılır (redaksiyon kaydıyla belgelenir;
  // yasal kilitte ertelenir). 1b'deki notlar önce yazıldığından not → kayıt bağı korunur.
  await redactAuditForDeletedUser({ uid, claimIds, reportIds, actor });

  // 3) Arkadaşlıklar, istekler, oturumlar, profil
  const friends = await userSub(uid, 'friends').get();
  const batch = db.bulkWriter(); // 500 işlem sınırı olmadan toplu silme
  friends.docs.forEach((f) => void batch.delete(userSub(f.id, 'friends').doc(uid)));
  const [reqFrom, reqTo] = await Promise.all([
    col.friendRequests().where('from', '==', uid).get(),
    col.friendRequests().where('to', '==', uid).get(),
  ]);
  [...reqFrom.docs, ...reqTo.docs].forEach((d) => void batch.delete(d.ref));
  const [qs, gs] = await Promise.all([
    col.quizSessions().where('uid', '==', uid).get(),
    col.gameSessions().where('uid', '==', uid).get(),
  ]);
  [...qs.docs, ...gs.docs].forEach((d) => void batch.delete(d.ref));
  void batch.delete(col.publicProfiles().doc(uid));
  await batch.close();
  await db.recursiveDelete(userRef(uid));

  // 4) Kimlik doğrulama hesabı (tekrar denemede zaten silinmiş olabilir)
  await auth.deleteUser(uid).catch((e: { code?: string }) => {
    if (e?.code !== 'auth/user-not-found') throw e;
  });
  await recordDestruction({ category: 'accountData', method: 'deletion', count: 1, actor, result: 'completed' });
}
