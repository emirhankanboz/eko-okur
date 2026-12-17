import { FieldValue } from 'firebase-admin/firestore';
import {
  DEFAULT_EMISSION_FACTORS,
  ECO_ACTIVITIES,
  ECO_DISTANCE,
  EcoType,
  EmissionFactors,
  TransitMode,
} from '../config';
import { col, db, userSub } from '../lib/firebase';
import { num, obj, oneOf, requestId, requireAuth } from '../lib/http';
import { userCallable } from '../lib/access';
import { estimateCo2eSavedKg } from '../lib/rules';
import { readRequest, saveRequest, UserTx } from '../lib/userTx';
import { appError } from '../lib/errors';

const ECO_TYPES = Object.keys(ECO_ACTIVITIES) as EcoType[];
const TRANSIT: TransitMode[] = ['bus', 'metro', 'tram'];

/**
 * Çevre faaliyeti kaydı.
 * - Her faaliyet türü günde bir kez kaydedilir ve XP kazandırır.
 * - Günlük çevre XP üst sınırı 100 (mevcut faaliyetlerle ulaşılabilir en fazla 55).
 * - Ulaşım faaliyetlerinde 1–30 km mesafe ile TAHMİNİ CO2e tasarrufu hesaplanır.
 */
export const logEcoActivity = userCallable(async (req) => {
  const uid = requireAuth(req);
  const d = obj(req.data);
  const rid = requestId(d.requestId);
  const type = oneOf(d.type, 'Faaliyet türü', ECO_TYPES);
  const def = ECO_ACTIVITIES[type];
  let distanceKm: number | null = null;
  let mode: TransitMode | null = null;
  if (def.transport) {
    distanceKm = Math.round(num(d.distanceKm, 'Mesafe (km)', ECO_DISTANCE.min, ECO_DISTANCE.max) * 10) / 10;
    if (type === 'transit') mode = oneOf(d.transitMode, 'Toplu taşıma türü', TRANSIT);
  }

  return db.runTransaction(async (tx) => {
    const prev = await readRequest(tx, uid, rid, 'eco');
    if (prev) return prev.result;

    const ctx = await new UserTx(tx, uid).load();
    const fSnap = await tx.get(col.config().doc('emissionFactors'));
    const factors: EmissionFactors = { ...DEFAULT_EMISSION_FACTORS, ...(fSnap.exists ? fSnap.data() : {}) };

    if (ctx.day.ecoTypes.includes(type))
      throw appError('already-exists', 'ecoAlreadyLoggedToday');

    const co2eKg = estimateCo2eSavedKg(type, distanceKm, mode, factors);
    const ref = userSub(uid, 'activities').doc();
    const xpAwarded = ctx.grant('eco', def.xp, `eco:${type}`, ref.id);

    ctx.day.ecoTypes.push(type);
    ctx.day.ecoCount += 1;
    ctx.week.ecoCount += 1;
    ctx.user.counters.ecoActivities += 1;
    if (co2eKg) ctx.user.co2eKgTotal = Math.round((ctx.user.co2eKgTotal + co2eKg) * 1000) / 1000;
    ctx.settleQuests();
    ctx.refreshBadges();

    tx.set(ref, {
      type,
      title: def.title,
      distanceKm,
      transitMode: mode,
      co2eKgEstimate: co2eKg,
      factorsVersion: co2eKg != null ? factors.version : null,
      xpAwarded,
      dayKey: ctx.p.dayKey,
      createdAt: FieldValue.serverTimestamp(),
    });
    ctx.commit();
    const result = { activityId: ref.id, xpAwarded, co2eKgEstimate: co2eKg, ...ctx.summary() };
    saveRequest(tx, uid, rid, 'eco', result);
    return result;
  });
});
