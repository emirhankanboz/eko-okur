/**
 * Kararlı test kullanıcı adları (2026-11-30). Eskiden ad, taban-36 zaman damgasından üretiliyordu; bazı saatlerde ortaya çıkan
 * harf dizileri GERÇEK uygunsuz ad filtresine takılıyor ve testler rastgele `usernameInappropriate` ile düşüyordu.
 *
 * Şimdi: saatten BAĞIMSIZ kriptografik rastgele aday → uygulamanın GERÇEK kuralları (`USERNAME_REGEX`, `isInappropriateName`)
 * ile denetlenir; takılan aday atlanıp yenisi üretilir. Filtre değiştirilmez/gevşetilmez/atlanmaz. Süreç içinde verilen adlar
 * tekrar verilmez; süreçler arası (paralel koşu) çakışma olasılığı 2^-64 düzeyindedir ve sunucu yine `usernameTaken` ile korur.
 * Bu modülün yan etkisi yoktur (emulator ortam denetimi helpers.ts'tedir) → birim testte doğrudan sınanır.
 */
import { randomBytes } from 'node:crypto';
import { USERNAME_REGEX } from '../../src/config';
import { isInappropriateName } from '../../src/lib/nameFilter';

const issued = new Set<string>();

export function safeTestUsername(prefix = 't_', random: () => string = () => randomBytes(8).toString('hex')): string {
  for (let i = 0; i < 1000; i++) {
    const candidate = `${prefix}${random()}`.slice(0, 20);
    if (!USERNAME_REGEX.test(candidate) || isInappropriateName(candidate) || issued.has(candidate)) continue;
    issued.add(candidate);
    return candidate;
  }
  throw new Error('Geçerli test kullanıcı adı üretilemedi (1000 deneme).');
}
