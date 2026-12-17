/**
 * Kullanıcıya ait XP / görev / rozet durumunu tek bir Firestore transaction'ı içinde
 * okuyup güncelleyen bağlam. Firestore kuralı gereği TÜM okumalar yazmalardan önce yapılır:
 *   1) const ctx = new UserTx(tx, uid, now); await ctx.load();
 *   2) diğer tx.get(...) okumaları
 *   3) ctx.grant(...), ctx.settleQuests(), ctx.refreshBadges() (yalnızca bellekte)
 *   4) tx.set(...) yazmaları + ctx.commit()
 */
import { FieldValue, Timestamp, Transaction } from 'firebase-admin/firestore';
import { BADGES, BadgeId, CappedCategory, DAILY_CAPS, XpCategory } from '../config';
import { col, userRef, userSub } from './firebase';
import { advanceStreak, applyCap, Counters, earnedBadges, matchCachedRequest, pendingQuestRewards, StoredRequest, StreakState } from './rules';
import { periods, Periods } from './time';
import { appError } from './errors';

export interface UserDoc {
  username: string;
  displayName: string;
  spendableXp: number;
  totalXp: number;
  counters: Counters & { books: number; quizzesCompleted: number; games: number };
  co2eKgTotal: number;
  streak: StreakState;
  badges: BadgeId[];
  /** Rozetin kazanıldığı an (paylaşım kartı için). Bu alan eklenmeden önce kazanılan rozetlerde yoktur. */
  badgeEarnedAt?: Partial<Record<BadgeId, Timestamp>>;
  createdAt?: Timestamp;
  [k: string]: unknown;
}

export interface DailyDoc {
  dayKey: string;
  xp: Record<CappedCategory | 'quest', number>;
  quests: { open?: boolean; quiz?: boolean; eco?: boolean };
  opened: boolean;
  quizCompleted: boolean;
  ecoCount: number;
  ecoTypes: string[];
  bookCount: number;
}

export interface WeeklyDoc {
  weekKey: string;
  xp: number;
  quests: { books?: boolean; activeDays?: boolean; eco?: boolean };
  eligibleBooks: number;
  activeDays: string[];
  ecoCount: number;
}

export interface LedgerEntry {
  amount: number;
  category: XpCategory;
  reason: string;
  sourceId: string | null;
  affectsTotal: boolean;
}

export const emptyCounters = (): UserDoc['counters'] => ({
  eligibleBooks: 0,
  ecoActivities: 0,
  correctAnswers: 0,
  gamePoints: 0,
  books: 0,
  quizzesCompleted: 0,
  games: 0,
});

const emptyDaily = (dayKey: string): DailyDoc => ({
  dayKey,
  xp: { book: 0, eco: 0, quiz: 0, game: 0, quest: 0 },
  quests: {},
  opened: false,
  quizCompleted: false,
  ecoCount: 0,
  ecoTypes: [],
  bookCount: 0,
});

const emptyWeekly = (weekKey: string): WeeklyDoc => ({
  weekKey,
  xp: 0,
  quests: {},
  eligibleBooks: 0,
  activeDays: [],
  ecoCount: 0,
});

export const periodRefs = (uid: string, p: Periods) => ({
  day: userSub(uid, 'periods').doc(`d_${p.dayKey}`),
  week: userSub(uid, 'periods').doc(`w_${p.weekKey}`),
});

/**
 * Profilin var olduğunu ve hesap silme sürecinin başlamadığını doğrular (UserTx.load ile AYNI ölçüt ve aynı
 * yerelleştirilmiş sebep kodları): profil yok → `profileIncomplete`; silme başlamış → `profileNotFound`.
 * Profil belgesi çağıranın transaction'ında okunmuş olmalıdır (silme ile yarış güvenliği).
 */
export function assertActiveProfile(snap: { exists: boolean; data(): Record<string, unknown> | undefined }): void {
  if (!snap.exists) throw appError('failed-precondition', 'profileIncomplete');
  if (snap.data()?.accountDeletion) throw appError('failed-precondition', 'profileNotFound');
}

export class UserTx {
  readonly p: Periods;
  user!: UserDoc;
  day!: DailyDoc;
  week!: WeeklyDoc;
  readonly ledger: LedgerEntry[] = [];
  readonly newBadges: BadgeId[] = [];
  readonly questRewards: { scope: string; id: string; xp: number }[] = [];
  private loaded = false;

  /**
   * [periodDate]: XP'nin işleneceği gün/hafta (varsayılan [now]). Kitap onayında kullanıcının GÖNDERİM günü verilir
   * (günlük sınır ve haftalık XP gönderim gününe/haftasına işlenir, 2026-11-28). Diğer tüm akışlarda [now] ile aynıdır.
   */
  constructor(
    readonly tx: Transaction,
    readonly uid: string,
    readonly now: Date = new Date(),
    periodDate: Date = now,
  ) {
    this.p = periods(periodDate);
  }

  /** İşlenen hafta güncel hafta mı? Değilse herkese açık profildeki haftalık sıralama alanlarına DOKUNULMAZ. */
  get isCurrentWeek(): boolean {
    return this.p.weekKey === periods(this.now).weekKey;
  }

  async load(): Promise<this> {
    const refs = periodRefs(this.uid, this.p);
    const [u, d, w] = await this.tx.getAll(userRef(this.uid), refs.day, refs.week);
    if (!u.exists) throw appError('failed-precondition', 'profileIncomplete');
    const data = u.data() as Partial<UserDoc>;
    // Hesap silme başlamışsa (deleteAccount ilk adımı) XP/profil yazımı yapılmaz: herkese açık profil vb.
    // silinen kullanıcı için yeniden oluşturulamaz.
    if (data.accountDeletion) throw appError('failed-precondition', 'profileNotFound');
    this.user = {
      ...(data as UserDoc),
      spendableXp: data.spendableXp ?? 0,
      totalXp: data.totalXp ?? 0,
      counters: { ...emptyCounters(), ...(data.counters ?? {}) },
      co2eKgTotal: data.co2eKgTotal ?? 0,
      streak: data.streak ?? { current: 0, best: 0, lastDayKey: null },
      badges: data.badges ?? [],
      badgeEarnedAt: { ...(data.badgeEarnedAt ?? {}) },
    };
    const dd = d.exists ? (d.data() as Partial<DailyDoc>) : {};
    const base = emptyDaily(this.p.dayKey);
    this.day = { ...base, ...dd, xp: { ...base.xp, ...(dd.xp ?? {}) }, quests: { ...(dd.quests ?? {}) } };
    const wd = w.exists ? (w.data() as Partial<WeeklyDoc>) : {};
    this.week = { ...emptyWeekly(this.p.weekKey), ...wd, quests: { ...(wd.quests ?? {}) } };
    this.loaded = true;
    return this;
  }

  private ensure() {
    if (!this.loaded) throw new Error('UserTx.load() çağrılmadı');
  }

  /** Kazanılan XP: harcanabilir + toplam + haftalık artar. Sınırlı kategorilerde günlük sınır uygulanır. */
  grant(category: Exclude<XpCategory, 'market'>, requested: number, reason: string, sourceId: string | null = null): number {
    this.ensure();
    let amount = Math.max(0, Math.floor(requested));
    if (category !== 'quest') {
      amount = applyCap(amount, this.day.xp[category], DAILY_CAPS[category]);
    }
    this.day.xp[category] += amount;
    if (amount > 0) {
      this.user.spendableXp += amount;
      this.user.totalXp += amount;
      this.week.xp += amount;
      this.ledger.push({ amount, category, reason, sourceId, affectsTotal: true });
    }
    return amount;
  }

  /** Market harcaması: yalnızca harcanabilir XP azalır; toplam/haftalık XP değişmez. */
  spend(amount: number, reason: string, sourceId: string) {
    this.ensure();
    if (this.user.spendableXp < amount) throw appError('failed-precondition', 'insufficientXp');
    this.user.spendableXp -= amount;
    this.ledger.push({ amount: -amount, category: 'market', reason, sourceId, affectsTotal: false });
  }

  /** Reddedilen talep iadesi: yalnızca harcanabilir XP artar. */
  refund(amount: number, reason: string, sourceId: string) {
    this.ensure();
    this.user.spendableXp += amount;
    this.ledger.push({ amount, category: 'market', reason, sourceId, affectsTotal: false });
  }

  /** Günün ilk açılışı: seri + aktif gün. Aynı gün tekrar çağrılırsa false döner. */
  markOpened(): boolean {
    this.ensure();
    if (this.day.opened) return false;
    this.day.opened = true;
    this.user.streak = advanceStreak(this.user.streak, this.p.dayKey);
    if (!this.week.activeDays.includes(this.p.dayKey)) this.week.activeDays.push(this.p.dayKey);
    return true;
  }

  /** Tamamlanmış görevlerin ödüllerini bir kez verir. */
  settleQuests() {
    this.ensure();
    for (const r of pendingQuestRewards(this.day, this.week)) {
      if (r.scope === 'daily') (this.day.quests as Record<string, boolean>)[r.id] = true;
      else (this.week.quests as Record<string, boolean>)[r.id] = true;
      const granted = this.grant('quest', r.xp, `quest:${r.scope}:${r.id}`, `${r.scope === 'daily' ? this.p.dayKey : this.p.weekKey}:${r.id}`);
      this.questRewards.push({ ...r, xp: granted });
    }
  }

  refreshBadges() {
    this.ensure();
    const earned = earnedBadges(this.user.counters, this.user.streak.best);
    for (const b of earned) if (!this.user.badges.includes(b)) {
      this.user.badges.push(b);
      this.newBadges.push(b);
      this.user.badgeEarnedAt = { ...(this.user.badgeEarnedAt ?? {}), [b]: Timestamp.fromDate(this.now) };
    }
  }

  /** Bellekteki değişiklikleri transaction'a yazar. */
  commit() {
    this.ensure();
    const ts = FieldValue.serverTimestamp();
    const refs = periodRefs(this.uid, this.p);
    this.tx.set(
      userRef(this.uid),
      {
        spendableXp: this.user.spendableXp,
        totalXp: this.user.totalXp,
        counters: this.user.counters,
        co2eKgTotal: this.user.co2eKgTotal,
        streak: this.user.streak,
        badges: this.user.badges,
        ...(this.newBadges.length ? { badgeEarnedAt: this.user.badgeEarnedAt } : {}),
        updatedAt: ts,
      },
      { merge: true },
    );
    this.tx.set(refs.day, { ...this.day, updatedAt: ts });
    this.tx.set(refs.week, { ...this.week, updatedAt: ts });
    this.tx.set(
      col.publicProfiles().doc(this.uid),
      {
        totalXp: this.user.totalXp,
        // Geçmiş haftaya işlenen XP (geç onaylanan kitap) güncel haftanın sıralamasını değiştirmez.
        ...(this.isCurrentWeek ? { weekKey: this.p.weekKey, weeklyXp: this.week.xp } : {}),
        badges: this.user.badges,
        streak: this.user.streak.current,
        // streakDay / updatedAt yazılmaz (2026-11-27): son etkinlik zamanını herkese açık yapıyordu; hiçbir sorgu,
        // sıralama, indeks veya istemci kullanmıyordu. Özel kayıtta (users/{uid}.streak, updatedAt) korunur.
      },
      { merge: true },
    );
    for (const e of this.ledger) {
      this.tx.set(userSub(this.uid, 'ledger').doc(), {
        ...e,
        dayKey: this.p.dayKey,
        weekKey: this.p.weekKey,
        createdAt: ts,
      });
    }
  }

  summary() {
    return {
      spendableXp: this.user.spendableXp,
      totalXp: this.user.totalXp,
      questRewards: this.questRewards,
      newBadges: this.newBadges.map((id) => ({ id, title: BADGES[id].title })),
    };
  }
}

// ---------------- Tekrar önleme (idempotency) ----------------
export const requestRef = (uid: string, id: string) => userSub(uid, 'requests').doc(id);

/** İdempotency kaydında saklanan işlem türleri (değerler mevcut kayıtlarla uyumlu kalmalı). */
export type RequestKind = 'addBook' | 'eco' | 'redeem';

/**
 * Önceki istek kaydını transaction içinde okur (TÜM yazmalardan önce çağrılmalı).
 * - Kayıt yoksa `null` döner → işlem normal şekilde yürütülür.
 * - Aynı requestId + aynı işlem türü → `{ result }` (önceki sonuç, tekrar uygulanmaz).
 * - Aynı requestId + FARKLI işlem türü → `invalid-argument` hatası; alakasız önbellekli
 *   sonuç asla döndürülmez ve hiçbir yazma yapılmaz.
 */
export async function readRequest(
  tx: Transaction,
  uid: string,
  id: string,
  kind: RequestKind,
): Promise<{ result: unknown } | null> {
  const snap = await tx.get(requestRef(uid, id));
  if (!snap.exists) return null;
  const m = matchCachedRequest((snap.data() ?? {}) as StoredRequest, kind);
  if (!m.ok) {
    throw appError('invalid-argument', 'requestIdConflict', undefined, { requestIdConflict: true });
  }
  return { result: m.result };
}

/**
 * İstek kaydını yazar. K18 (2026-12-03, kesin karar): tekrar-istek kayıtları HESAP SİLİNENE KADAR saklanır (hesap
 * silmede `recursiveDelete(users/{uid})` ile kalkar); TTL UYGULANMAZ. Önceki sürümün yazdığı yanıltıcı 30 günlük
 * `expireAt` alanı yeni kayıtlara artık YAZILMAZ (hiçbir mekanizma bu alana bağlı değildi; mevcut kayıtlar toplu
 * DEĞİŞTİRİLMEZ). Yalnızca güvenlik/işlem bütünlüğü için gereken alanlar: işlem türü, sonuç, oluşturma zamanı.
 */
export function saveRequest(tx: Transaction, uid: string, id: string, kind: RequestKind, result: unknown) {
  tx.set(requestRef(uid, id), {
    kind,
    result,
    createdAt: FieldValue.serverTimestamp(),
  });
}
