/**
 * K4 zorunlu kullanım koşulu kabulü — ETKİNLEŞTİRME DRY-RUN aracı (2026-12-03). YALNIZCA OKUR: bu dosyada yazma/silme kodu
 * YOKTUR (birim test kaynak düzeyinde denetler), `--apply` seçeneği yoktur. Adımlar: docs/legal/KOSUL_KABULU_ETKINLESTIRME_RUNBOOK.md.
 *
 *   npm run build && node lib/scripts/terms-activation-dry-run.js --emulator --version 2027-01-t1 --seq 1 --required 1 [--effective 2027-01-15] [--json]
 *
 * Rapor: önerilen sürüm yapılandırmasının geçerliliği; sunucu (`ACTIVE_LEGAL`) ve istemci (`legal_versions.dart`) aynasının
 * bugünkü değerleri; `legalState/current` belgesinin mevcut/beklenen içeriği; etkinleşince ENGELLENECEK (kabul etmemiş)
 * kullanıcı SAYISI ve bunlardan bekleyen ödül talebi olanların sayısı (talepler iptal EDİLMEZ — yalnızca bilgi); aday kural
 * dosyasının varlığı. Kişisel veri YAZDIRILMAZ (yalnızca sayılar).
 */
import { readFileSync, existsSync } from 'node:fs';
import { resolve } from 'node:path';
import { getFirestore, type Firestore } from 'firebase-admin/firestore';
import { ACTIVE_LEGAL, LegalRegistry, legalStateDoc, TermsVersion, termsAccepted, validateTermsVersion } from '../src/lib/legalVersions';
import { argValue, initScriptEnv } from './env';

export interface TermsActivationReport {
  proposal: TermsVersion;
  proposalProblems: string[];
  serverActiveTerms: TermsVersion | null;
  clientMirror: { activeTermsVersion: string | null; activeTermsSeq: number | null; requiredTermsSeq: number | null } | null;
  legalState: { current: Record<string, unknown> | null; expected: Record<string, unknown>; matches: boolean };
  users: { total: number; accepted: number; wouldBeBlocked: number; blockedWithPendingClaims: number };
  candidateRulesPresent: boolean;
  readyForActivation: boolean;
}

function readClientMirror(root: string): TermsActivationReport['clientMirror'] {
  const p = resolve(root, 'app/lib/features/auth/legal_versions.dart');
  if (!existsSync(p)) return null;
  const s = readFileSync(p, 'utf8');
  const str = (n: string) => {
    const m = s.match(new RegExp(`const String\\? ${n} = (null|'([^']*)');`));
    return m ? (m[1] === 'null' ? null : m[2]) : null;
  };
  const int = (n: string) => {
    const m = s.match(new RegExp(`const int\\? ${n} = (null|\\d+);`));
    return m && m[1] !== 'null' ? Number(m[1]) : null;
  };
  return { activeTermsVersion: str('activeTermsVersion'), activeTermsSeq: int('activeTermsSeq'), requiredTermsSeq: int('requiredTermsSeq') };
}

export async function planTermsActivation(db: Firestore, proposal: TermsVersion, root: string): Promise<TermsActivationReport> {
  const reg: LegalRegistry = { ...ACTIVE_LEGAL, terms: proposal };
  const [users, pending, state] = await Promise.all([
    db.collection('users').get(),
    db.collection('rewardClaims').where('status', '==', 'pending').get(),
    db.collection('legalState').doc('current').get(),
  ]);
  const pendingOwners = new Set(pending.docs.map((d) => d.data().uid).filter((u): u is string => typeof u === 'string'));
  let accepted = 0;
  let blocked = 0;
  let blockedWithPending = 0;
  for (const u of users.docs) {
    if (u.data().accountDeletion) continue;
    if (termsAccepted(u.data().consents, reg)) accepted++;
    else {
      blocked++;
      if (pendingOwners.has(u.id)) blockedWithPending++;
    }
  }
  const expected = legalStateDoc(reg);
  const current = state.exists ? state.data()! : null;
  const matches = !!current && Object.entries(expected).every(([k, v]) => current[k] === v);
  const problems = validateTermsVersion(proposal);
  const client = readClientMirror(root);
  const candidateRulesPresent = existsSync(resolve(root, 'firestore.terms-candidate.rules'));
  const mirrorOk =
    !!client && client.activeTermsVersion === proposal.version && client.activeTermsSeq === proposal.seq && client.requiredTermsSeq === proposal.requiredSeq;
  const serverOk =
    !!ACTIVE_LEGAL.terms && ACTIVE_LEGAL.terms.version === proposal.version && ACTIVE_LEGAL.terms.seq === proposal.seq && ACTIVE_LEGAL.terms.requiredSeq === proposal.requiredSeq;
  return {
    proposal,
    proposalProblems: problems,
    serverActiveTerms: ACTIVE_LEGAL.terms,
    clientMirror: client,
    legalState: { current, expected, matches },
    users: { total: users.size, accepted, wouldBeBlocked: blocked, blockedWithPendingClaims: blockedWithPending },
    candidateRulesPresent,
    readyForActivation: problems.length === 0 && mirrorOk && serverOk && matches && candidateRulesPresent,
  };
}

async function main() {
  const env = initScriptEnv();
  const version = argValue('--version');
  const seq = Number(argValue('--seq'));
  const requiredSeq = Number(argValue('--required'));
  if (!version || !Number.isInteger(seq) || !Number.isInteger(requiredSeq)) throw new Error('Gerekli: --version <kimlik> --seq <tam sayı> --required <tam sayı>');
  const proposal: TermsVersion = { version, seq, requiredSeq, effectiveDate: argValue('--effective') ?? null };
  const r = await planTermsActivation(getFirestore(), proposal, resolve(process.cwd(), '..'));
  if (process.argv.includes('--json')) {
    console.log(JSON.stringify({ mode: env.mode, projectId: env.projectId, dryRun: true, report: r }, null, 2));
    return;
  }
  console.log(`Koşul kabulü ETKİNLEŞTİRME DRY-RUN (${env.mode}: ${env.projectId}) — HİÇBİR ŞEY YAZILMAZ`);
  console.log(`  öneri: ${version} seq=${seq} eşik=${requiredSeq} → sorun: ${r.proposalProblems.join(', ') || 'yok'}`);
  console.log(`  sunucu ACTIVE_LEGAL.terms: ${JSON.stringify(r.serverActiveTerms)} · istemci aynası: ${JSON.stringify(r.clientMirror)}`);
  console.log(`  legalState/current: ${r.legalState.matches ? 'beklenenle aynı' : 'beklenenden farklı/eksik'} (beklenen ${JSON.stringify(r.legalState.expected)})`);
  console.log(`  kullanıcı: toplam ${r.users.total}, kabul etmiş ${r.users.accepted}, ENGELLENECEK ${r.users.wouldBeBlocked} (bekleyen ödül talebi olan ${r.users.blockedWithPendingClaims}; talepler iptal edilmez)`);
  console.log(`  aday kural dosyası: ${r.candidateRulesPresent ? 'var' : 'YOK'} · etkinleştirmeye hazır: ${r.readyForActivation ? 'EVET' : 'HAYIR'}`);
}

if (require.main === module) {
  main().catch((e) => {
    console.error(e);
    process.exit(1);
  });
}
