import { initializeApp, getApps } from 'firebase-admin/app';
import { getFirestore } from 'firebase-admin/firestore';
import { getAuth } from 'firebase-admin/auth';
import { getStorage } from 'firebase-admin/storage';

if (getApps().length === 0) initializeApp();

export const db = getFirestore();
// Kilit çakışmasında sunucunun ABORTED yanıtı transaction katmanına ulaşsın (baştan, yeni transaction ile denenir). Bu ayar
// olmadan google-gax okuma akışını KAPANMIŞ transaction kimliğiyle kendisi tekrarlar → INVALID_ARGUMENT → istemciye `internal`.
// İlk Firestore çağrısından ÖNCE, tek kez uygulanmalıdır.
db.settings({ gaxServerStreamingRetries: true });
export const auth = getAuth();
export const storage = () => getStorage();

export const col = {
  users: () => db.collection('users'),
  publicProfiles: () => db.collection('publicProfiles'),
  usernames: () => db.collection('usernames'),
  friendRequests: () => db.collection('friendRequests'),
  quizQuestions: () => db.collection('quizQuestions'),
  quizSessions: () => db.collection('quizSessions'),
  gameSessions: () => db.collection('gameSessions'),
  duelSessions: () => db.collection('duelSessions'),
  duelLocks: () => db.collection('duelLocks'),
  rewards: () => db.collection('rewards'),
  rewardClaims: () => db.collection('rewardClaims'),
  config: () => db.collection('config'),
  adminAudit: () => db.collection('adminAudit'),
  /** Denetim kayıtlarına İLİŞKİN ayrı notlar (belge kimliği = adminAudit kimliği); asıl kayıt değiştirilmez. */
  adminAuditAnnotations: () => db.collection('adminAuditAnnotations'),
  /** Kullanıcı şikâyetleri (2026-11-28): belge kimliği `{şikâyetEden}_{şikâyetEdilen}`; yalnızca sunucu okur/yazar. */
  userReports: () => db.collection('userReports'),
  /** Günlük şikâyet sayacı `{uid}_{gün}` (kötüye kullanım sınırı; `expireAt` TTL için). */
  reportLimits: () => db.collection('reportLimits'),
};

export const userRef = (uid: string) => col.users().doc(uid);
export const userSub = (uid: string, sub: string) => userRef(uid).collection(sub);
