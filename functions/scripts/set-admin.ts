/**
 * İlk yöneticiyi atar (custom claim: admin=true). Sonraki yöneticiler panelden atanabilir.
 *   npm run admin:emulator -- --email yonetici@ornek.com
 *   npm run admin:live -- --project <firebase-proje-id> --email yonetici@ornek.com
 *   (yetkiyi kaldırmak için --revoke ekleyin)
 * Kullanıcı önce uygulamadan veya panelden normal şekilde kayıt olmalıdır.
 * Yetki değişikliğinden sonra kullanıcının çıkış yapıp yeniden girmesi gerekir.
 * N-3 (2026-11-28): adminRoles/{uid} aynası da yazılır/silinir (aday Firestore kuralı bunu ister).
 */
import { getAuth } from 'firebase-admin/auth';
import { getFirestore } from 'firebase-admin/firestore';
import { setAdminRole } from '../src/lib/adminRoles';
import { argValue, initScriptEnv } from './env';

async function main() {
  const env = initScriptEnv();
  const email = argValue('--email');
  if (!email) throw new Error('--email <adres> gerekli');
  const revoke = process.argv.includes('--revoke');
  const auth = getAuth();
  const user = await auth.getUserByEmail(email);
  // N-3: claim + adminRoles/{uid} aynası birlikte (src/lib/adminRoles.ts); kaldırmada yenileme token'ları da iptal edilir.
  await setAdminRole({ db: getFirestore(), auth }, user.uid, !revoke, 'script');
  console.log(`[${env.mode}] ${email} (${user.uid}) yönetici: ${!revoke}`);
}

main().then(
  () => process.exit(0),
  (e) => {
    console.error(e);
    process.exit(1);
  },
);
