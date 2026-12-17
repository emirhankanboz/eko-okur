/**
 * Eko Okur Cloud Functions giriş noktası.
 * XP değiştiren HER işlem burada tanımlı callable fonksiyonlar üzerinden yapılır;
 * istemcinin XP alanlarına doğrudan yazması Firestore kurallarıyla engellenmiştir.
 */
export {
  checkUsername,
  completeRegistration,
  updateProfile,
  updateConsent,
  acknowledgeLegalUpdate,
  dailyCheckIn,
  deleteAccount,
} from './callable/account';
export { addBook, updateBook, deleteBook, previewDeleteBook, cancelBookSubmission, markBookDecisionsSeen } from './callable/books';
export { logEcoActivity } from './callable/eco';
export { startQuiz, submitQuiz } from './callable/quiz';
export { startGame, submitGame } from './callable/game';
export { sendFriendRequest, respondFriendRequest, cancelFriendRequest, removeFriend } from './callable/friends';
export { startDuel, cancelDuel, startDuelLeg, submitDuelAnswer, syncMyDuels } from './callable/duels';
export { redeemReward } from './callable/market';
export { blockUser, unblockUser, listBlockedUsers, reportUser } from './callable/social';
export {
  adminStats,
  adminListUsers,
  adminGetUserEmail,
  adminUpdateClaim,
  adminRecordOrphanProof,
  adminUploadClaimProof,
  adminGetClaimProof,
  adminSetRole,
  adminBootstrap,
  adminMarkNotifications,
  adminSyncNotifications,
  adminDeleteBook,
  adminBookXpPreview,
  adminListBookSubmissions,
  adminBookSubmissionCount,
  adminReviewBook,
  adminDeleteUser,
  adminListReports,
  adminResolveReport,
  adminXpBreakdown,
} from './callable/admin';
