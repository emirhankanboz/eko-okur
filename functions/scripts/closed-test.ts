/**
 * KAPALI TEST yönetimi (Aşama 3, 2026-12-04). Gerçek projede yalnızca `tester` (veya `admin`) talepli hesaplar uygulamayı
 * kullanabilir (sunucu: src/lib/closedTest.ts; Firestore: firestore.rules → closedTestOk + system/closedTest belgesi).
 *
 *   npm run closed-test:live -- --project your-firebase-project-id --status
 *   npm run closed-test:live -- --project your-firebase-project-id --enable            (kapı belgesini oluşturur; kurallardan ÖNCE)
 *   npm run closed-test:live -- --project your-firebase-project-id --require-enabled   (belge yoksa çıkış kodu 1; dağıtım betiği)
 *   npm run closed-test:live -- --project your-firebase-project-id --add-tester --email kisi@ornek.com
 *   npm run closed-test:live -- --project your-firebase-project-id --remove-tester --email kisi@ornek.com
 *
 * Hesap önce Firebase konsolunda (Authentication → Add user) oluşturulur; herkese açık kayıt kapalıdır. Talep verildikten
 * sonra kişi ilk kez giriş yapar (önceden açıksa çıkış yapıp yeniden girer) ve profilini tamamlar.
 * Kapı belgesini SİLMEK (genel erişim) bilerek bu betikte yoktur: genel yayın ayrı karar ve T-9 normal kontrolünü ister.
 */
import { getAuth } from 'firebase-admin/auth';
import { getFirestore } from 'firebase-admin/firestore';
import { closedTestFlagExists, enableClosedTestFlag, listTesters, setTester } from '../src/lib/closedTest';
import { argValue, initScriptEnv } from './env';

async function main() {
  const env = initScriptEnv();
  const has = (f: string) => process.argv.includes(f);
  const db = getFirestore();
  const auth = getAuth();
  const tag = `[${env.mode}:${env.projectId}]`;

  if (has('--require-enabled')) {
    const ok = await closedTestFlagExists(db);
    console.log(`${tag} kapı belgesi (system/closedTest): ${ok ? 'VAR' : 'YOK'}`);
    if (!ok) process.exit(1);
    return;
  }
  if (has('--enable')) {
    const r = await enableClosedTestFlag(db, 'script');
    console.log(`${tag} kapı belgesi: ${r === 'created' ? 'OLUŞTURULDU' : 'zaten vardı (dokunulmadı)'}`);
    return;
  }
  if (has('--add-tester') || has('--remove-tester')) {
    const email = argValue('--email');
    if (!email) throw new Error('--email <adres> gerekli');
    const on = has('--add-tester');
    const user = await auth.getUserByEmail(email);
    await setTester(auth, user.uid, on);
    console.log(`${tag} ${email} (${user.uid}) test katılımcısı: ${on}${on ? ' — kişi çıkış yapıp yeniden girmeli' : ' — oturumları iptal edildi'}`);
    return;
  }
  if (has('--status')) {
    const flag = await closedTestFlagExists(db);
    const testers = await listTesters(auth);
    console.log(`${tag} kapı belgesi: ${flag ? 'VAR (kapalı test etkin)' : 'YOK'}`);
    console.log(`${tag} test katılımcısı: ${testers.length}`);
    for (const t of testers) console.log(`  - ${t.email ?? '(e-postasız)'} ${t.uid}${t.admin ? ' [yönetici]' : ''}${t.disabled ? ' [devre dışı]' : ''}`);
    return;
  }
  throw new Error('Komut gerekli: --status | --enable | --require-enabled | --add-tester | --remove-tester');
}

main().then(
  () => process.exit(0),
  (e) => {
    console.error(e instanceof Error ? e.message : e);
    process.exit(1);
  },
);
