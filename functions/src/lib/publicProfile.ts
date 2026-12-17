/**
 * Herkese açık profil (`publicProfiles/{uid}`) — giriş yapmış HER kullanıcıya belgenin tamamıyla okunur
 * (Firestore kuralları alan bazında okuma kısıtlaması yapamaz). Bu yüzden yalnızca aşağıdaki alanlar yazılır.
 * 2026-11-27: `createdAt`, `updatedAt`, `streakDay` kaldırıldı (kayıt/son etkinlik zamanı); mevcut belgeler için
 * `scripts/privacy-cleanup.ts --task profileFields` (varsayılan dry-run).
 */
export const PUBLIC_PROFILE_FIELDS = [
  'username',
  'usernameLower',
  'displayName',
  'avatarId',
  'totalXp',
  'weeklyXp',
  'weekKey',
  'badges',
  'streak',
] as const;

/** Artık yazılmayan ve mevcut belgelerden kaldırılacak zaman alanları. */
export const REMOVED_PUBLIC_PROFILE_FIELDS = ['createdAt', 'updatedAt', 'streakDay'] as const;
