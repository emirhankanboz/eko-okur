// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get languagePickerTooltip => 'Language';

  @override
  String languagePickerSemantics(String language) {
    return 'Language: $language. Tap to change.';
  }

  @override
  String homeGreeting(String name) {
    return 'Welcome, $name';
  }

  @override
  String get homeGreetingAnonymous => 'Welcome';

  @override
  String get homeProfileSemantics => 'Profile';

  @override
  String get themeSwitchToLight => 'Switch to light theme';

  @override
  String get themeSwitchToDark => 'Switch to dark theme';

  @override
  String get authLoginSubtitle => 'Read, protect nature, earn XP.';

  @override
  String get authEmailLabel => 'Email';

  @override
  String get authPasswordLabel => 'Password';

  @override
  String get authPasswordRequired => 'Password is required';

  @override
  String get authRememberMe => 'Remember me';

  @override
  String get authForgotPassword => 'Forgot password?';

  @override
  String get authLoginButton => 'Log in';

  @override
  String get authGoToRegister => 'Don\'t have an account? Sign up';

  @override
  String get registerTitle => 'Sign up';

  @override
  String get registerSubtitle =>
      'Read books, take steps for nature and collect rewards.';

  @override
  String get commonConfirm => 'Confirm';

  @override
  String get commonCancel => 'Cancel';

  @override
  String get commonSave => 'Save';

  @override
  String get commonClose => 'Close';

  @override
  String commonXp(String xp) {
    return '$xp XP';
  }

  @override
  String rewardQuestCompleted(String xp) {
    return 'Quest completed: +$xp XP';
  }

  @override
  String rewardNewBadge(String title) {
    return 'New badge: $title 🏅';
  }

  @override
  String get errorNetwork =>
      'Connection error. Please check your internet connection and try again.';

  @override
  String get errorServerUnreachable =>
      'Couldn\'t reach the server. Please try again.';

  @override
  String get errorSessionExpired =>
      'Your session has expired. Please log in again.';

  @override
  String get errorUnexpected => 'An unexpected error occurred.';

  @override
  String get authErrorInvalidEmail => 'Invalid email address.';

  @override
  String get authErrorUserDisabled => 'This account has been disabled.';

  @override
  String get authErrorWrongCredentials => 'Incorrect email or password.';

  @override
  String get authErrorEmailInUse =>
      'An account with this email address already exists.';

  @override
  String get authErrorWeakPassword =>
      'That password is too weak. Use at least 8 characters, including letters and digits.';

  @override
  String get authErrorTooManyRequests =>
      'Too many attempts. Please wait a moment and try again.';

  @override
  String get authErrorNoInternet => 'No internet connection.';

  @override
  String get authErrorRecentLogin =>
      'For your security, please enter your password again.';

  @override
  String get authErrorGeneric => 'Authentication error.';

  @override
  String get validationEmailRequired => 'Email is required';

  @override
  String get validationEmailInvalid => 'Enter a valid email address';

  @override
  String get validationPasswordTooShort =>
      'Password must be at least 8 characters';

  @override
  String get validationPasswordLettersDigits =>
      'Password must contain both letters and numbers';

  @override
  String get validationUsernameFormat =>
      '3–20 characters: lowercase letters, numbers and _';

  @override
  String validationRequired(String label) {
    return '$label is required';
  }

  @override
  String validationMinLength(String label, int min) {
    return '$label must be at least $min characters';
  }

  @override
  String validationMaxLength(String label, int max) {
    return '$label can be at most $max characters';
  }

  @override
  String validationNotNumber(String label) {
    return '$label must be a number';
  }

  @override
  String validationRange(String label, int min, int max) {
    return '$label must be between $min and $max';
  }

  @override
  String get questDailyOpen => 'First visit of the day';

  @override
  String get questDailyQuiz => 'Complete a quiz';

  @override
  String get questDailyEco => 'Log an eco activity';

  @override
  String get questWeeklyBooks => 'Finish two eligible books';

  @override
  String get questWeeklyActiveDays => 'Use the app on five different days';

  @override
  String get questWeeklyEco => 'Complete three eco activities';

  @override
  String get ecoWalk => 'Walking instead of driving';

  @override
  String get ecoBike => 'Cycling instead of driving';

  @override
  String get ecoTransit => 'Public transport instead of driving';

  @override
  String get ecoRecycle => 'Recycling';

  @override
  String get ecoWater => 'Saving water';

  @override
  String get ecoElectricity => 'Saving electricity';

  @override
  String get ecoNoBag => 'Avoiding single-use bags';

  @override
  String get transitBus => 'Bus';

  @override
  String get transitMetro => 'Metro';

  @override
  String get transitTram => 'Tram';

  @override
  String get quizCategoryEnvironment => 'Environment and Sustainability';

  @override
  String get quizCategoryLiterature => 'Books and Literature';

  @override
  String get quizCategoryGeneral => 'General Knowledge';

  @override
  String get badgeBookwormTitle => 'Bookworm';

  @override
  String get badgeBookwormDescription => 'Finish 10 eligible books';

  @override
  String get badgeNatureFriendTitle => 'Friend of Nature';

  @override
  String get badgeNatureFriendDescription => 'Log 20 eco activities';

  @override
  String get badgeQuizMasterTitle => 'Quiz Master';

  @override
  String get badgeQuizMasterDescription => 'Give 100 correct answers';

  @override
  String get badgeRecycleHeroTitle => 'Recycling Hero';

  @override
  String get badgeRecycleHeroDescription =>
      'Score 500 points in total in Waste Hunter';

  @override
  String get badgeSteadyReaderTitle => 'Steady Reader';

  @override
  String get badgeSteadyReaderDescription => 'A 7-day login streak';

  @override
  String get claimStatusPending => 'Pending';

  @override
  String get claimStatusCompleted => 'Completed';

  @override
  String get claimStatusRejected => 'Rejected';

  @override
  String get claimStatusCancelled => 'Cancelled';

  @override
  String get roleBookworm => 'Bookworm';

  @override
  String get roleStudent => 'Student';

  @override
  String get roleNature => 'Nature Lover';

  @override
  String get roleGeneral => 'General User';

  @override
  String get profileUsernameLabel => 'Username';

  @override
  String get profileUsernameHelper => 'Your friends will find you by this name';

  @override
  String get profileDisplayNameLabel => 'Display name';

  @override
  String get consentKvkkCheckbox =>
      'I have read the KVKK Privacy Notice (required)';

  @override
  String get consentTermsCheckbox =>
      'I have read and accept the Terms of Use (required)';

  @override
  String get legalTermsTitle => 'Terms of Use';

  @override
  String get registerTermsRequired =>
      'You must accept the Terms of Use to continue.';

  @override
  String get consentReadText => 'Read the text';

  @override
  String get legalNoticeTitle => 'Privacy Notice';

  @override
  String get consentExplicitCheckbox =>
      'I give explicit consent to receive informational emails (optional)';

  @override
  String get legalConsentTitle => 'Explicit Consent Text';

  @override
  String get avatarChoiceTitle => 'Choose your avatar';

  @override
  String get avatarChoiceOptional => 'Optional · tap to choose an avatar';

  @override
  String get avatarChoiceTapToChange => 'Tap to change';

  @override
  String get avatarPickerSubtitle =>
      'Choose an avatar to represent you. You can skip this step if you like.';

  @override
  String get registerKvkkRequired =>
      'To continue, please confirm that you have read the privacy notice.';

  @override
  String get registerPasswordRepeat => 'Confirm password';

  @override
  String get registerPasswordMismatch => 'Passwords do not match';

  @override
  String get authShowPassword => 'Show password';

  @override
  String get authHidePassword => 'Hide password';

  @override
  String get profileRoleLabel => 'User role';

  @override
  String get profileRoleHelper => 'This choice does not grant admin rights.';

  @override
  String get registerCreateAccount => 'Create account';

  @override
  String get completeProfileKvkkRequired =>
      'Please confirm that you have read the privacy notice.';

  @override
  String get completeProfileTitle => 'Complete your profile';

  @override
  String get commonSignOutShort => 'Log out';

  @override
  String get completeProfileIntro =>
      'Choose a username to start using Eko Okur.';

  @override
  String get completeProfileStart => 'Get started';

  @override
  String get forgotPasswordSent =>
      'If an account is registered to this address, a password reset link has been sent.';

  @override
  String get forgotPasswordTitle => 'Reset password';

  @override
  String get forgotPasswordIntro =>
      'Enter the email address registered to your account and we\'ll send you a link to reset your password.';

  @override
  String get forgotPasswordSend => 'Send link';

  @override
  String get navHome => 'Home';

  @override
  String get navBooks => 'Books';

  @override
  String get navGame => 'Games';

  @override
  String get navMarket => 'Market';

  @override
  String get profileTitle => 'Profile';

  @override
  String get profileEditTooltip => 'Edit profile';

  @override
  String get profileTotalXp => 'Total XP';

  @override
  String get profileBestStreak => 'Best streak';

  @override
  String commonDaysCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String get profileBooksStat => 'Books';

  @override
  String get profileSectionAccount => 'My account';

  @override
  String get badgesTitle => 'Badges';

  @override
  String profileBadgesSubtitle(int earned, int total) {
    return '$earned/$total earned · share';
  }

  @override
  String get friendsTitle => 'Friends';

  @override
  String get profilePendingRequest => 'You have a pending request';

  @override
  String get ledgerTitle => 'XP history';

  @override
  String get profileSectionAppearance => 'Appearance';

  @override
  String get profileSectionPrivacy => 'Privacy and security';

  @override
  String get privacyTitle => 'KVKK and explicit consent';

  @override
  String get profileChangePassword => 'Change password';

  @override
  String profilePasswordLinkSent(String email) {
    return 'A password change link has been sent to $email.';
  }

  @override
  String get profileSignOut => 'Log out';

  @override
  String get profileSignOutConfirm => 'Log out of your account?';

  @override
  String get profileDeleteAccount => 'Delete my account';

  @override
  String get deleteAccountTitle => 'Delete account';

  @override
  String get deleteAccountBody =>
      'This can\'t be undone. Your profile, books, activities, XP and friendships will be deleted, and any pending reward claims will be cancelled. Enter your password to confirm.';

  @override
  String get deleteAccountConfirm => 'Delete permanently';

  @override
  String get deleteAccountDone =>
      'Your account has been deleted. Thank you for using Eko Okur 🌱';

  @override
  String get verifyEmailTitle => 'Your email address isn\'t verified';

  @override
  String get verifyEmailBody =>
      'To claim Market rewards, tap the verification link in your email.';

  @override
  String get verifyEmailSent => 'Verification email sent.';

  @override
  String get verifyEmailResend => 'Resend';

  @override
  String get verifyEmailNotYet => 'It doesn\'t look verified yet.';

  @override
  String get verifyEmailDone => 'I\'ve verified it';

  @override
  String get ledgerCategoryBook => 'Book';

  @override
  String get ledgerCategoryEco => 'Eco activity';

  @override
  String get ledgerCategoryQuiz => 'Quiz';

  @override
  String get gameWasteHunterName => 'Waste Hunter';

  @override
  String get ledgerCategoryQuest => 'Quest reward';

  @override
  String get ledgerRefund => 'Reward refund';

  @override
  String get ledgerBookRevoked => 'Book XP revoked';

  @override
  String get ledgerEmpty => 'No XP activity yet';

  @override
  String get legalInfoTitle => 'Legal information and support';

  @override
  String get legalInfoNotice => 'Privacy Notice (KVKK)';

  @override
  String get legalInfoPrivacyPolicy => 'Privacy policy';

  @override
  String get legalInfoTerms => 'Terms of use';

  @override
  String get legalInfoDeletion => 'Account deletion';

  @override
  String get legalInfoSupport => 'Support and contact';

  @override
  String get legalInfoAppeal => 'Appeals';

  @override
  String get legalInfoOfflineHint => 'Readable in the app, even offline';

  @override
  String get legalInfoNotPublished => 'Not yet published';

  @override
  String get legalInfoTermsNotActive => 'Not yet in force';

  @override
  String get legalInfoSupportMissing =>
      'Support contact details have not been published yet';

  @override
  String get legalInfoOpensExternally => 'Opens in your browser';

  @override
  String get legalInfoLinkFailed =>
      'The link could not be opened. Please try again later.';

  @override
  String get legalInfoDeletionBody =>
      '• You can permanently delete your account in the app via Profile > Delete my account.\n• Deletion is permanent and cannot be undone; a deleted account, its XP, books and badges cannot be restored.\n• Your pending reward requests are cancelled.\n• Some limited records may be kept in de-identified form because of legal obligations; details are explained in the privacy policy.';

  @override
  String legalInfoAppealBody(int days, int businessDays) {
    return '• If you think an administrator action (e.g. deleting a book or rejecting a reward request) was a mistake, you can appeal through the support channel within $days days of the action.\n• We aim to reply to appeals within $businessDays business days.\n• These periods do not limit your other statutory rights.\n• A deleted account cannot be restored even as a result of an appeal.';
  }

  @override
  String get legalInfoAppealSupportPending =>
      '• Support contact details will appear on this screen once they are published.';

  @override
  String get legalUpdateTitle => 'Our legal texts have been updated';

  @override
  String get legalUpdateIntro =>
      'A new version of the texts below has come into force. Only the texts that changed are shown; each is a separate step.';

  @override
  String legalUpdateNoticeBody(String version) {
    return 'The privacy notice about how your personal data is processed has been updated (version $version). This is information, not consent.';
  }

  @override
  String get legalUpdateNoticeCheckbox =>
      'I have read the updated privacy notice';

  @override
  String legalUpdateTermsBody(String version) {
    return 'The terms of use have been updated (version $version).';
  }

  @override
  String legalUpdateConsentBody(String version) {
    return 'The explicit consent text has been updated (version $version). Your earlier consent does not cover the new text; giving it again is optional.';
  }

  @override
  String get legalUpdateConsentOptional =>
      'Optional — you can keep using the app without it.';

  @override
  String get legalUpdateContinue => 'Continue';

  @override
  String get legalUpdateLater => 'Later';

  @override
  String get legalUpdateFailed => 'Could not be saved, please try again.';

  @override
  String get legalUpdateRights =>
      'You can always withdraw your explicit consent and delete your account in Profile > Privacy and security.';

  @override
  String legalInfoAppealSupportContact(String email) {
    return '• Support and appeals address: $email';
  }

  @override
  String get privacyReadNotice => 'Read the KVKK Privacy Notice';

  @override
  String get privacyConsentToggle =>
      'Explicit consent for informational emails';

  @override
  String get privacyFooter =>
      'Eko Okur does not collect your location or send it to our servers; the “Libraries near me” option opens Google Maps externally. You can permanently delete your account via Profile > Delete my account.';

  @override
  String get themeSystem => 'System';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get avatarUpdated => 'Your avatar has been updated';

  @override
  String get profileUpdated => 'Profile updated';

  @override
  String get editProfileTitle => 'Edit profile';

  @override
  String get questsTitle => 'Quests';

  @override
  String get librariesTitle => 'Libraries';

  @override
  String get leaderboardTitle => 'Leaderboard';

  @override
  String get homeTodayQuests => 'Today\'s quests';

  @override
  String get commonSeeAll => 'See all';

  @override
  String get homeWeeklyLeaders => 'This week\'s leaders';

  @override
  String get homeXpBalance => 'Your XP balance';

  @override
  String homeStreakDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count-day streak',
      one: '1-day streak',
    );
    return '$_temp0';
  }

  @override
  String get homeStartStreak => 'Start a streak';

  @override
  String homeTotalEarned(String xp) {
    return '$xp XP earned in total · First visit of the day +5 XP';
  }

  @override
  String get homeExploreRewards => 'Explore rewards';

  @override
  String get homeWeeklyEmptyTitle => 'Nobody has earned XP this week yet';

  @override
  String get homeWeeklyEmptySubtitle => 'Be the first!';

  @override
  String get booksTitle => 'My books';

  @override
  String get booksFinishedBook => 'Book I\'ve finished';

  @override
  String booksXpInfo(int minPages) {
    return '30–99 pages: 20 XP · 100–199 pages: 40 XP · 200+ pages: 60 XP. Daily book XP limit: 100. Books shorter than $minPages pages don\'t count towards quests and badges.';
  }

  @override
  String get booksLibrarySection => 'My library';

  @override
  String booksCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count books',
      one: '1 book',
    );
    return '$_temp0';
  }

  @override
  String get booksEmptyTitle => 'You haven\'t added any books yet';

  @override
  String get booksEmptySubtitle =>
      'Add a book you\'ve finished to start earning XP.';

  @override
  String get booksAddFirst => 'Add your first book';

  @override
  String get booksStatTotal => 'Total books';

  @override
  String get booksStatEligible => 'Eligible books';

  @override
  String get booksDeleteTitle => 'Delete book';

  @override
  String get commonDelete => 'Delete';

  @override
  String get booksDeleted => 'Book deleted.';

  @override
  String booksAuthorPages(String author, int pages) {
    String _temp0 = intl.Intl.pluralLogic(
      pages,
      locale: localeName,
      other: '$pages pages',
      one: '1 page',
    );
    return '$author · $_temp0';
  }

  @override
  String get commonEdit => 'Edit';

  @override
  String get booksDuplicatePill => 'Added before · no XP';

  @override
  String get booksActionsTooltip => 'Book actions';

  @override
  String get bookUpdated => 'Book updated. Your XP hasn\'t changed.';

  @override
  String get bookEditTitle => 'Edit book';

  @override
  String get bookEditNote =>
      'Editing doesn\'t earn XP; any XP you\'ve already earned is kept.';

  @override
  String get bookAddNote =>
      'Only add books you\'ve finished. Your book is added to your reading record and earns XP after an admin approves it.';

  @override
  String get bookTitleLabel => 'Book title';

  @override
  String get bookAuthorLabel => 'Author';

  @override
  String get bookPagesLabel => 'Total number of pages';

  @override
  String get bookPagesEditHelper =>
      'Changing the page count doesn\'t affect XP';

  @override
  String bookPagesXpHelper(int xp) {
    return 'Earns up to $xp XP once approved';
  }

  @override
  String get bookPagesValidationLabel => 'Page count';

  @override
  String get bookReviewLabel => 'Your review';

  @override
  String bookReviewMinHelper(int min, int left) {
    return 'At least $min characters ($left to go)';
  }

  @override
  String get bookReviewGreat => 'Great!';

  @override
  String get bookReviewValidationLabel => 'Review';

  @override
  String get bookSaveChanges => 'Save changes';

  @override
  String get bookAddButton => 'Add book';

  @override
  String get ecoScreenTitle => 'My eco impact';

  @override
  String get ecoTabToday => 'Today';

  @override
  String get ecoTabHistory => 'History';

  @override
  String get ecoLogSection => 'Log an activity';

  @override
  String ecoLogSubtitle(int done, int total) {
    return 'Once per type each day · $done/$total done today';
  }

  @override
  String get ecoDailyCapNote =>
      'Daily eco XP limit: 100. Only log activities you\'ve actually done.';

  @override
  String get ecoEstimatedContribution => 'Your estimated contribution';

  @override
  String get ecoCo2Saved => 'CO₂e saved';

  @override
  String get ecoActivitiesMetric => 'eco activities';

  @override
  String get ecoHowCalculated => 'How is this calculated?';

  @override
  String get ecoMethodTitle => 'Calculation method';

  @override
  String ecoMethodBody(
      String car, String bus, String metro, String tram, String source) {
    return 'Saving = (average car emissions − emissions of the chosen transport) × distance.\n\nFactors used (kg CO₂e / km): car $car, bus $bus, metro $metro, tram $tram, walking/cycling 0.\n\nSource: $source\n\nThese figures are ESTIMATES based on average factors, not real measurements. No carbon value is shown for recycling, saving water or saving electricity because a reliable personal estimate can\'t be made.';
  }

  @override
  String get commonOk => 'OK';

  @override
  String get ecoDoneToday => 'Done today';

  @override
  String ecoLogResultWithCo2(int xp, String co2) {
    return '+$xp XP · an estimated $co2 kg CO₂e saved';
  }

  @override
  String get ecoDistance => 'Distance';

  @override
  String get ecoTransitType => 'Type of public transport';

  @override
  String get ecoConfirmQuestion =>
      'Can you confirm you actually did this activity today?';

  @override
  String ecoSaveWithXp(int xp) {
    return 'Save · +$xp XP';
  }

  @override
  String get ecoHistoryEmptyTitle => 'You haven\'t logged any activities yet';

  @override
  String get ecoHistoryEmptySubtitle =>
      'You can log your first eco activity from the Today tab.';

  @override
  String get questsIntro =>
      'Quests are tracked automatically. Daily quests reset at midnight and weekly quests at midnight on Monday (Turkey time). Quest XP doesn\'t count towards the daily category limits.';

  @override
  String get questsDaily => 'Daily';

  @override
  String get questsWeekly => 'Weekly';

  @override
  String get questsDailyCaps => 'Today\'s XP limits';

  @override
  String get capEco => 'Eco';

  @override
  String get capQuiz => 'Quiz';

  @override
  String get capGame => 'Game';

  @override
  String get badgesCollection => 'Your badge collection';

  @override
  String get badgesIntro =>
      'Badges don\'t award XP; valid activities still count towards your progress even when your daily XP limit is full. You can share a badge you\'ve earned with a share card.';

  @override
  String get badgeEarned => 'Earned';

  @override
  String get commonShare => 'Share';

  @override
  String get badgeProgressLabel => 'Progress';

  @override
  String get badgeLockedHint =>
      'Your share card will be ready here once you\'ve earned this badge.';

  @override
  String get badgeShareCardTitle => 'Your share card';

  @override
  String get shareOrSavePng => 'Share or save as PNG';

  @override
  String get badgeNoDateNote =>
      'This badge was earned before earning dates were recorded, so no date is shown on the card.';

  @override
  String get libraryMapsQuery => 'libraries near me';

  @override
  String get libraryMapsOpenError => 'Couldn\'t open Google Maps.';

  @override
  String get libraryNearbyTitle => 'Libraries near me';

  @override
  String get libraryNearbySubtitle =>
      'Discover libraries in your area with Google Maps.';

  @override
  String get libraryFindButton => 'Find libraries on Google Maps';

  @override
  String get libraryInfo =>
      'Google Maps opens in the Maps app if it\'s installed, or in your browser otherwise, and shows libraries nearby. You can check addresses, opening hours and directions directly in Google Maps. Eko Okur doesn\'t ask for location permission for this search and doesn\'t store any location data.';

  @override
  String get marketTabRewards => 'Rewards';

  @override
  String get marketTabOrders => 'My orders';

  @override
  String get marketVerifyEmailBanner =>
      'To claim rewards, you need to verify your email address (Profile tab).';

  @override
  String get marketRewardsSubtitle =>
      'XP is deducted when you claim; if the claim is rejected, it\'s refunded automatically.';

  @override
  String get marketNoRewards => 'No rewards are available right now';

  @override
  String get marketSpendableBalance => 'Spendable balance';

  @override
  String marketTotalEarned(String xp) {
    return 'Total earned: $xp XP · Spending doesn\'t affect your ranking';
  }

  @override
  String get marketRewardFallbackName => 'Reward';

  @override
  String marketRedeemConfirm(String xp) {
    return '$xp XP will be deducted from your balance straight away and your order will be created as \"Pending\". If the claim is rejected, the XP will be refunded automatically.';
  }

  @override
  String get marketBagDeliveryNote =>
      'We\'ll contact you at your account\'s email address to arrange delivery.';

  @override
  String get marketClaimButton => 'Claim';

  @override
  String get marketOrderReceived => 'Your order has been received!';

  @override
  String marketRemainingBalance(String xp) {
    return 'Remaining balance: $xp XP.';
  }

  @override
  String get marketTrackOrders => 'You can track it under \"My orders\".';

  @override
  String get marketClaimSuccessTitle => 'Your request has been received!';

  @override
  String get marketClaimSuccessBody =>
      'We will contact you by email within 1–3 working days. Please check your inbox and spam folder during this time.';

  @override
  String get marketVerifyEmailFirst => 'Verify your email first';

  @override
  String get marketOutOfStock => 'Out of stock';

  @override
  String marketStock(String count) {
    return 'In stock: $count';
  }

  @override
  String marketXpNeeded(String xp) {
    return 'You need $xp more XP';
  }

  @override
  String get marketNotEnoughXp => 'Not enough XP';

  @override
  String get marketNoOrdersTitle => 'You don\'t have any orders yet';

  @override
  String get marketNoOrdersSubtitle =>
      'You can claim a reward with your XP from the Rewards tab.';

  @override
  String get claimStatusAwaiting => 'Pending';

  @override
  String get claimRefunded => 'The XP has been refunded to your balance.';

  @override
  String get claimRejectedNote => 'Claim rejected.';

  @override
  String get claimUnderReview =>
      'Your claim is being reviewed by an administrator.';

  @override
  String claimAdminNote(String note) {
    return 'Administrator\'s note: $note';
  }

  @override
  String get claimShareMine => 'Share my claim';

  @override
  String get claimShareContribution => 'Share my contribution';

  @override
  String get gameArenaTitle => 'Game area';

  @override
  String get quizTitle => 'Quiz';

  @override
  String get gameWasteIntro =>
      'For 60 seconds, drag the falling waste into the right recycling bin. Each correct item is worth +5 points. Your points turn into XP (up to 40 XP per game; daily game XP limit: 100).';

  @override
  String get gameStart => 'Start game';

  @override
  String get quizIntro =>
      'Each quiz has 10 questions. Each correct answer is worth +5 XP. Daily quiz XP limit: 100. Completing a quiz also completes the daily quest (+10 XP).';

  @override
  String get gameTooFast => 'Too fast! ✋';

  @override
  String gameWrongBin(String item) {
    return '$item → wrong bin ❌';
  }

  @override
  String get gameLeaveTitle => 'Leave the game?';

  @override
  String get gameLeaveBody =>
      'If you leave mid-game, your points and XP won\'t be saved.';

  @override
  String get gameLeaveConfirm => 'Leave';

  @override
  String get commonPleaseWait => 'Please wait...';

  @override
  String get gameEnded => 'Game ended.';

  @override
  String get commonGoBack => 'Go back';

  @override
  String unitSeconds(String value) {
    return '$value s';
  }

  @override
  String gameScore(int points) {
    return 'Score: $points';
  }

  @override
  String get gameDragHint => 'Drag the waste into the right bin!';

  @override
  String get gameNotVerifiedTitle => 'The game couldn\'t be verified';

  @override
  String get gameOverTitle => 'Game over!';

  @override
  String get gameRejectedBody =>
      'The game data failed server verification (a timing or movement mismatch). No XP was awarded for this game.';

  @override
  String get gameCorrectWaste => 'Correct items';

  @override
  String get gameWrongWaste => 'Wrong items';

  @override
  String get gameScoreLabel => 'Game score';

  @override
  String get gameXpEarned => 'XP earned';

  @override
  String get gameCapReached =>
      'You\'ve reached the daily game XP limit; your points still counted towards your badge progress.';

  @override
  String get gamePlayAgain => 'Play again';

  @override
  String get gameBackToArena => 'Back to the game area';

  @override
  String get wasteItemPetBottle => 'PET bottle';

  @override
  String get wasteItemCan => 'Tin can';

  @override
  String get wasteItemYogurtCup => 'Yoghurt pot';

  @override
  String get wasteItemDetergent => 'Detergent bottle';

  @override
  String get wasteItemNewspaper => 'Newspaper';

  @override
  String get wasteItemCardboard => 'Cardboard box';

  @override
  String get wasteItemNotebook => 'Notebook';

  @override
  String get wasteItemPaperBag => 'Paper bag';

  @override
  String get wasteItemGlassBottle => 'Glass bottle';

  @override
  String get wasteItemJar => 'Jar';

  @override
  String get wasteItemPerfume => 'Perfume bottle';

  @override
  String get wasteItemApple => 'Apple peel';

  @override
  String get wasteItemBanana => 'Banana skin';

  @override
  String get wasteItemLeaf => 'Dry leaf';

  @override
  String get wasteItemEggShell => 'Eggshell';

  @override
  String get wasteItemBread => 'Stale bread';

  @override
  String get binPlastic => 'Plastic\nMetal';

  @override
  String get binPaper => 'Paper';

  @override
  String get binGlass => 'Glass';

  @override
  String get binOrganic => 'Organic';

  @override
  String get quizExpired =>
      'The quiz time limit (30 min) has run out. Please start a new quiz.';

  @override
  String get quizStartFailed => 'Couldn\'t start the quiz';

  @override
  String quizQuestionProgress(int current, int total) {
    return 'Question $current/$total';
  }

  @override
  String get quizXpPerCorrect => '+5 XP per correct answer';

  @override
  String get commonBack => 'Back';

  @override
  String get quizSubmitting => 'Submitting...';

  @override
  String get quizFinish => 'Finish';

  @override
  String get quizNext => 'Next';

  @override
  String quizCorrectCount(String correct, String total) {
    return '$correct/$total correct';
  }

  @override
  String get quizCapReached => 'You\'ve reached the daily quiz XP limit.';

  @override
  String get quizAnswerKey => 'Answer key';

  @override
  String quizCorrectAnswer(String answer) {
    return 'Correct answer: $answer';
  }

  @override
  String quizYourAnswer(String answer) {
    return 'Your answer: $answer';
  }

  @override
  String get quizNew => 'New quiz';

  @override
  String get friendsTabMine => 'My friends';

  @override
  String get friendsTabRequests => 'Requests';

  @override
  String friendsTabRequestsCount(int count) {
    return 'Requests ($count)';
  }

  @override
  String get friendsTabSearch => 'Search';

  @override
  String get friendsTabDuels => 'Duels';

  @override
  String get friendsEmptyTitle => 'You don\'t have any friends yet';

  @override
  String get friendsEmptySubtitle =>
      'Add friends by username from the \"Search\" tab.';

  @override
  String get friendRemoveTitle => 'Remove friend';

  @override
  String friendRemoveBody(String username) {
    return 'Remove @$username from your friends list?';
  }

  @override
  String get friendRemoveConfirm => 'Remove';

  @override
  String get friendRemoved => 'Removed from your friends';

  @override
  String get friendsIncoming => 'Incoming requests';

  @override
  String get friendsNoPending => 'No pending requests.';

  @override
  String get friendReject => 'Decline';

  @override
  String get friendAccept => 'Accept';

  @override
  String get friendRequestRejected => 'Request declined';

  @override
  String get friendNowFriends => 'You\'re now friends! 🎉';

  @override
  String get friendsOutgoing => 'Sent requests';

  @override
  String friendOutgoingPending(String username) {
    return '@$username · pending';
  }

  @override
  String get friendRequestWithdrawn => 'Request withdrawn';

  @override
  String get friendWithdraw => 'Withdraw';

  @override
  String get friendSearchLabel => 'Search by username';

  @override
  String get friendRequestSent => 'Request sent';

  @override
  String get friendAdd => 'Add';

  @override
  String get friendNotFound => 'No users found';

  @override
  String get leaderboardScreenTitle => 'Leaderboard';

  @override
  String leaderYouSuffix(String name) {
    return '$name (you)';
  }

  @override
  String get leaderShareTooltip => 'Share your ranking';

  @override
  String leaderShareNotTop3(int rank) {
    return 'Rankings have changed: you are now in position $rank. Share cards are only created for the top 3.';
  }

  @override
  String get leaderShareVerifyFailed =>
      'Your current position could not be verified right now. Please try again shortly.';

  @override
  String get leaderScopeEveryone => 'Everyone';

  @override
  String get leaderAllTime => 'All time';

  @override
  String leaderWeeklyNote(String week) {
    return 'XP earned this week ($week). Resets at midnight on Monday.';
  }

  @override
  String get leaderAllTimeNote =>
      'Total XP earned. Market spending doesn\'t affect the rankings.';

  @override
  String get leaderEmpty => 'No rankings yet';

  @override
  String get leaderFriendsEmptySubtitle =>
      'You can add friends by username from the Friends screen.';

  @override
  String get duelFilterActive => 'Active';

  @override
  String get duelFilterCompleted => 'Completed';

  @override
  String get duelFilterCancelled => 'Cancelled';

  @override
  String get duelFilterExpired => 'Expired';

  @override
  String get duelStatWins => 'Wins';

  @override
  String get duelStatLosses => 'Losses';

  @override
  String get duelStatDraws => 'Draws';

  @override
  String get duelStartNew => 'Start a new duel';

  @override
  String get duelEmptyActiveTitle => 'You don\'t have any active duels yet';

  @override
  String get duelEmptyActiveSubtitle => 'Invite a friend to a quiz.';

  @override
  String get duelEmptyCompleted => 'No completed duels';

  @override
  String get duelEmptyCancelled => 'No cancelled duels';

  @override
  String get duelEmptyExpired => 'No expired duels';

  @override
  String get duelYouWon => 'You won';

  @override
  String get duelYouLost => 'You lost';

  @override
  String get duelDraw => 'Draw';

  @override
  String get duelExpired => 'Expired';

  @override
  String get duelWaitingOpponent => 'Waiting for opponent';

  @override
  String get duelInProgress => 'In progress';

  @override
  String get duelAwaitingReply => 'Awaiting reply';

  @override
  String get duelYourTurn => 'Your turn';

  @override
  String get duelCancelAction => 'Cancel duel';

  @override
  String get duelCancelTitle => 'Cancel this duel?';

  @override
  String get duelCancelBody => 'Withdraw this duel invitation?';

  @override
  String get duelCancelled => 'Duel cancelled';

  @override
  String get duelCannotCancel =>
      'It can\'t be cancelled because your opponent has already started';

  @override
  String get duelSyncing => 'Syncing your progress...';

  @override
  String get duelTitle => 'Duel';

  @override
  String get duelOpenFailed => 'Couldn\'t open the duel';

  @override
  String duelLateJoinWarning(int seconds) {
    return 'The duel\'s 24-hour window is about to close: you have only $seconds s instead of the usual 150 s.';
  }

  @override
  String get duelRetry => 'Try again';

  @override
  String get duelOpponentFallback => 'Opponent';

  @override
  String get deletedUserName => 'Deleted user';

  @override
  String get duelExpiredTitle => 'The duel\'s 24-hour window has expired';

  @override
  String get duelExpiredSubtitle =>
      'This duel wasn\'t decided and hasn\'t been added to your stats.';

  @override
  String duelMyScoreCorrect(int score) {
    return '$score/10 correct';
  }

  @override
  String duelWaitingResult(String name) {
    return 'The result will appear here once $name finishes.';
  }

  @override
  String get duelContinueTitle => 'Continue the duel';

  @override
  String get duelStartTitle => 'Start the duel';

  @override
  String get duelContinueButton => 'Continue';

  @override
  String get duelResultWin => 'You won! 🎉';

  @override
  String get duelYouLabel => 'You';

  @override
  String get duelNewTitle => 'New duel';

  @override
  String get duelPickFriend => 'Choose a friend';

  @override
  String get duelNoFriendsTitle =>
      'You need a friend before you can send a duel';

  @override
  String get duelNoFriendsSubtitle =>
      'Add friends by username from the My friends tab.';

  @override
  String get duelPickCategory => 'Choose a category';

  @override
  String get duelPickCategorySubtitle =>
      'You\'ll both answer the same 10 questions.';

  @override
  String get duelSend => 'Send duel';

  @override
  String duelSendTo(String name) {
    return 'Send a duel to $name';
  }

  @override
  String get shareEyebrowNewBadge => 'NEW BADGE';

  @override
  String shareBadgeHeadline(String badge) {
    return 'I earned the $badge badge!';
  }

  @override
  String get shareBadgeMsgBookworm =>
      'I\'ve finished ten eligible books. Every page a new world, every book a new step.';

  @override
  String get shareBadgeMsgNatureFriend =>
      'With twenty eco activities, I\'ve taken small but real steps for nature.';

  @override
  String get shareBadgeMsgQuizMaster =>
      'I\'ve reached a hundred correct answers in quizzes.';

  @override
  String get shareBadgeMsgRecycleHero =>
      'I\'ve reached 500 points in Waste Hunter by sorting waste correctly.';

  @override
  String get shareBadgeMsgSteadyReader =>
      'I\'ve kept up my reading habit seven days in a row.';

  @override
  String shareBadgeText(String badge, String emoji) {
    return 'I earned the \"$badge\" badge on Eko Okur! $emoji #EkoOkur';
  }

  @override
  String get shareRewardStatusPending => 'I\'ve made my reward claim';

  @override
  String get shareRewardPendingTree =>
      'I\'ve taken the first step towards giving nature a new sapling!';

  @override
  String get shareRewardPendingBag =>
      'I\'ve taken the first step towards saying no to plastic!';

  @override
  String get shareRewardPendingPet =>
      'I\'ve taken the first step for our four-legged street friends!';

  @override
  String get shareRewardPendingOther =>
      'I\'ve taken the first step for the environment!';

  @override
  String shareRewardMessagePending(String reward) {
    return 'I\'ve used the XP I earned by reading and through eco activities to claim the \"$reward\" reward. My claim is being reviewed.';
  }

  @override
  String get shareRewardStatusCompleted => 'I\'ve contributed to a reward';

  @override
  String get shareRewardCompletedTree => 'I\'ve helped a sapling get planted!';

  @override
  String get shareRewardCompletedBag => 'I chose a cloth bag over plastic!';

  @override
  String get shareRewardCompletedPet =>
      'I\'ve contributed food for our four-legged street friends!';

  @override
  String get shareRewardCompletedOther =>
      'I\'ve contributed to a good-deed reward!';

  @override
  String shareRewardMessageCompleted(String reward) {
    return 'I\'ve contributed to the \"$reward\" reward with the XP I earned on Eko Okur. Reading is good for nature too.';
  }

  @override
  String get shareEyebrowRewardClaim => 'REWARD CLAIM';

  @override
  String get shareEyebrowContribution => 'CONTRIBUTION';

  @override
  String shareRewardTextPending(String headline, String reward) {
    return '$headline I\'ve claimed the \"$reward\" reward. #EkoOkur';
  }

  @override
  String get shareLeaderHeadline1 => 'I\'m at the top of the leaderboard!';

  @override
  String get shareLeaderHeadline2 => 'I\'m 2nd on the leaderboard!';

  @override
  String get shareLeaderHeadline3 => 'I\'m 3rd on the leaderboard!';

  @override
  String shareLeaderMessage(String period, String scope, String xp, int rank) {
    return 'I\'m number $rank in the $period · $scope rankings on Eko Okur with $xp XP. Reading and doing good for nature, together!';
  }

  @override
  String shareLeaderStatus(int rank) {
    return 'RANK $rank';
  }

  @override
  String shareLeaderText(
      String headline, String period, String scope, int rank) {
    return '$headline I\'m number $rank in the Eko Okur $period · $scope rankings! #EkoOkur';
  }

  @override
  String get shareSheetTitle => 'Share card';

  @override
  String get shareSheetHintWeb =>
      'If your browser supports it, the share menu opens; otherwise the image is downloaded.';

  @override
  String get shareSheetHintDevice =>
      'The image is created on your device. You can share it on Instagram, WhatsApp and other apps.';

  @override
  String get shareSavePng => 'Save PNG';

  @override
  String get shareDone => 'Shared. Thank you!';

  @override
  String get shareUnsupportedDownloaded =>
      'Sharing isn\'t supported; the image was downloaded.';

  @override
  String get shareImageFailed => 'Couldn\'t prepare the image.';

  @override
  String get shareGalleryPermissionDenied =>
      'Permission to save to your gallery wasn\'t granted. You can allow it in Settings.';

  @override
  String get shareSavedToGallery => 'Image saved to your gallery.';

  @override
  String get shareSaveFailed => 'Unable to save the image. Please try again.';

  @override
  String sharePngDownloaded(String fileName) {
    return 'PNG downloaded ($fileName).';
  }

  @override
  String get srvErrUnauthenticated => 'You need to sign in to do this.';

  @override
  String get srvErrClosedTestOnly =>
      'Eko Okur is currently in a closed test. This account is not registered as a test participant.';

  @override
  String get authErrorSignupClosed =>
      'New sign-ups are currently closed. Eko Okur is in a closed test.';

  @override
  String get srvErrInvalidRequest => 'Invalid request.';

  @override
  String get srvErrInvalidRequestId => 'Invalid request ID.';

  @override
  String get srvErrRequestIdConflict =>
      'This request ID has already been used for another action. Please try again.';

  @override
  String srvErrFieldRequired(String field) {
    return '$field is required.';
  }

  @override
  String srvErrFieldTooShort(String field, int min) {
    return '$field must be at least $min characters.';
  }

  @override
  String srvErrFieldTooLong(String field, int max) {
    return '$field can be at most $max characters.';
  }

  @override
  String srvErrFieldNotInteger(String field) {
    return '$field must be a whole number.';
  }

  @override
  String srvErrFieldNotNumber(String field) {
    return '$field must be a number.';
  }

  @override
  String srvErrFieldOutOfRange(String field, int min, int max) {
    return '$field must be between $min and $max.';
  }

  @override
  String srvErrFieldInvalid(String field) {
    return '$field is invalid.';
  }

  @override
  String get srvErrUsernameFormat =>
      'Usernames must be 3–20 characters long and can only contain lowercase letters, numbers and _.';

  @override
  String get srvErrInvalidAvatar => 'Invalid avatar.';

  @override
  String get srvErrConsentRequired =>
      'You must confirm that you have read the KVKK Privacy Notice.';

  @override
  String get srvErrTermsRequired =>
      'You must accept the Terms of Use to continue.';

  @override
  String get srvErrLegalVersionOutdated =>
      'Our legal texts have been updated. Please refresh the app, read the current texts and try again.';

  @override
  String get srvErrInvalidUserRole => 'Invalid user role.';

  @override
  String get srvErrProfileExists => 'Your profile has already been created.';

  @override
  String get srvErrUsernameTaken => 'This username is already taken.';

  @override
  String get srvErrProfileNotFound => 'Profile not found.';

  @override
  String get srvErrProfileIncomplete =>
      'Profile not found. Please complete your registration.';

  @override
  String get srvErrReauthRequired =>
      'For your security, please re-enter your password and try again.';

  @override
  String get srvErrInsufficientXp => 'You don\'t have enough XP.';

  @override
  String srvErrDailyBookLimit(int limit) {
    String _temp0 = intl.Intl.pluralLogic(
      limit,
      locale: localeName,
      other: 'You can add at most $limit books per day.',
      one: 'You can add at most 1 book per day.',
    );
    return '$_temp0';
  }

  @override
  String get srvErrInvalidBookId => 'Invalid book ID.';

  @override
  String get srvErrBookNotFound => 'Book not found.';

  @override
  String get srvErrEcoAlreadyLoggedToday =>
      'You\'ve already logged this activity today. You can log it again tomorrow.';

  @override
  String get srvErrFriendUserNotFound =>
      'No user was found with this username.';

  @override
  String get srvErrFriendSelf =>
      'You can\'t send a friend request to yourself.';

  @override
  String get srvErrFriendAlready => 'You\'re already friends.';

  @override
  String get srvErrFriendRequestAlreadySent =>
      'You\'ve already sent this user a request.';

  @override
  String get srvErrFriendTooManyPending =>
      'You have too many pending requests.';

  @override
  String get srvErrFriendRequestNotFound => 'Request not found.';

  @override
  String get srvErrFriendCannotRespond => 'You can\'t respond to this request.';

  @override
  String get srvErrFriendRequestAnswered =>
      'This request has already been answered.';

  @override
  String get srvErrFriendLimitReached => 'You\'ve reached the friend limit.';

  @override
  String get srvErrDuelNotFound => 'Duel not found.';

  @override
  String get srvErrDuelSelf => 'You can\'t challenge yourself to a duel.';

  @override
  String get srvErrDuelFriendsOnly =>
      'You can only challenge your friends to a duel.';

  @override
  String get srvErrDuelNotEnoughQuestions =>
      'There aren\'t enough questions in this category for a duel yet. Please try again later.';

  @override
  String get srvErrDuelAlreadyOpen =>
      'You already have an open duel with this friend.';

  @override
  String get srvErrDuelNotYours => 'This duel isn\'t yours.';

  @override
  String get srvErrQuizNotEnoughQuestions =>
      'There aren\'t enough questions in this category yet. Please try again later.';

  @override
  String get srvErrQuizInvalidAnswers => 'Invalid answer list.';

  @override
  String get srvErrQuizSessionNotFound => 'Quiz session not found.';

  @override
  String get srvErrQuizSessionClosed => 'This quiz session has closed.';

  @override
  String get srvErrGameInvalidData => 'Invalid game data.';

  @override
  String get srvErrGameSessionNotFound => 'Game session not found.';

  @override
  String get srvErrEmailNotVerified =>
      'Please verify your email address before claiming a reward.';

  @override
  String get srvErrRewardUnavailable =>
      'This reward isn\'t available at the moment.';

  @override
  String get srvErrRewardInvalidPrice => 'Invalid reward price.';

  @override
  String get srvErrRewardOutOfStock => 'This reward is out of stock.';

  @override
  String srvErrAccountTooNew(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Your account must be at least $days days old to claim a reward.',
      one: 'Your account must be at least 1 day old to claim a reward.',
    );
    return '$_temp0';
  }

  @override
  String get srvErrClaimsPending =>
      'You can\'t create a new claim until your pending claims are resolved.';

  @override
  String get srvErrClaimAlreadyPending =>
      'You already have a pending claim for this reward.';

  @override
  String get srvFieldConsent => 'Explicit consent';

  @override
  String get srvFieldFriend => 'Friend';

  @override
  String get srvFieldNotification => 'Notification';

  @override
  String get srvFieldAnswer => 'Answer';

  @override
  String get srvFieldReview => 'Review';

  @override
  String get srvFieldStatus => 'Status';

  @override
  String get srvFieldDuel => 'Duel';

  @override
  String get srvFieldAccessReason => 'Access reason';

  @override
  String get srvFieldActivityType => 'Activity type';

  @override
  String get srvFieldDisplayName => 'Display name';

  @override
  String get srvFieldProof => 'Proof';

  @override
  String get srvFieldCategory => 'Category';

  @override
  String get srvFieldBookTitle => 'Book title';

  @override
  String get srvFieldUser => 'User';

  @override
  String get srvFieldUsername => 'Username';

  @override
  String get srvFieldUserRole => 'User role';

  @override
  String get srvFieldTextLanguage => 'Text language';

  @override
  String get srvFieldDistanceKm => 'Distance (km)';

  @override
  String get srvFieldNote => 'Note';

  @override
  String get srvFieldRead => 'Read';

  @override
  String get srvFieldSession => 'Session';

  @override
  String get srvFieldPageSize => 'Page size';

  @override
  String get srvFieldPageCount => 'Page count';

  @override
  String get srvFieldQuestionIndex => 'Question number';

  @override
  String get srvFieldClaim => 'Claim';

  @override
  String get srvFieldTransitMode => 'Type of public transport';

  @override
  String get srvFieldReply => 'Reply';

  @override
  String get srvFieldAuthorName => 'Author name';

  @override
  String get srvFieldPermission => 'Permission';

  @override
  String get srvFieldReward => 'Reward';

  @override
  String get srvFieldRequest => 'Request';

  @override
  String get errorPermissionDenied =>
      'You don\'t have permission to view this content or do this.';

  @override
  String get errorTooManyRequests =>
      'There are too many requests right now. Please wait a moment and try again.';

  @override
  String get errorLoadFailed =>
      'This content couldn\'t be loaded right now. Please try again later.';

  @override
  String get srvErrUsernameInappropriate =>
      'This username isn\'t allowed. Please choose a different username.';

  @override
  String get srvErrDisplayNameInappropriate =>
      'This display name isn\'t allowed. Please choose a different name.';

  @override
  String get srvErrSocialBlocked =>
      'You can\'t interact with this user at the moment.';

  @override
  String get srvErrBlockSelf => 'You can\'t block yourself.';

  @override
  String get srvErrReportSelf => 'You can\'t report yourself.';

  @override
  String get srvErrReportLimit =>
      'You\'ve sent too many reports today. Please try again later.';

  @override
  String get userActionsReport => 'Report';

  @override
  String get userActionsBlock => 'Block';

  @override
  String get userActionsUnblock => 'Unblock';

  @override
  String get reportTitle => 'Report user';

  @override
  String get reportReasonInappropriateName =>
      'Inappropriate username or display name';

  @override
  String get reportReasonHarassment => 'Harassing or offensive behaviour';

  @override
  String get reportReasonCheating => 'Cheating or abuse';

  @override
  String get reportReasonOther => 'Other';

  @override
  String get reportNoteLabel => 'Details (optional)';

  @override
  String get reportPrivacyNote =>
      'Your report is confidential; your identity isn\'t shared with the reported user.';

  @override
  String get reportSend => 'Submit';

  @override
  String get reportSent =>
      'Thanks, we\'ve received your report and will review it.';

  @override
  String get reportAlready =>
      'You already have a report under review for this user.';

  @override
  String blockConfirmTitle(String name) {
    return 'Block $name?';
  }

  @override
  String get blockConfirmBody =>
      'Your friendship will be removed, and pending requests and duel invitations that haven\'t started will be cancelled. Neither of you will be able to send the other friend requests or duel invitations. Duels that have already started will finish as normal. You can unblock them under Profile > Blocked users.';

  @override
  String blockDone(String name) {
    return '$name has been blocked.';
  }

  @override
  String get unblockDone => 'Unblocked.';

  @override
  String get blockedUsersTitle => 'Blocked users';

  @override
  String get blockedUsersEmpty => 'You haven\'t blocked anyone.';

  @override
  String get bookSubmitted =>
      'Your book has been sent for admin approval. You\'ll earn XP once it\'s approved.';

  @override
  String get bookSubmittedDuplicate =>
      'Your book has been sent for approval. As you\'ve added this book before, it won\'t earn XP even if approved.';

  @override
  String bookTextInvalid(String field) {
    return '$field must contain letters or numbers.';
  }

  @override
  String get booksStatusPending => 'Awaiting approval';

  @override
  String get booksStatusRejected => 'Rejected';

  @override
  String get booksStatusCancelled => 'Cancelled';

  @override
  String get booksPendingXp => 'XP after approval';

  @override
  String booksRejectReason(String reason) {
    return 'Reason for rejection: $reason';
  }

  @override
  String get booksCancelAction => 'Cancel request';

  @override
  String booksCancelBody(String title) {
    return 'Your approval request for \"$title\" will be cancelled. You can send it again later if you like.';
  }

  @override
  String get booksCancelled => 'Request cancelled.';

  @override
  String get booksResubmitAction => 'Edit and resubmit';

  @override
  String get booksRemoveAction => 'Remove from list';

  @override
  String get booksRemoved => 'Removed from your list.';

  @override
  String booksDeleteBodyXp(String title, int xp, int balance) {
    return '\"$title\" will be removed from your list and the $xp XP you earned from it will be taken back (your spendable balance: $balance XP). Your badges and completed quests will be kept. You won\'t earn XP again if you add this book again.';
  }

  @override
  String booksDeleteBodyNoXp(String title) {
    return '\"$title\" will be removed from your list. This book didn\'t earn any XP, so your balance won\'t change.';
  }

  @override
  String get booksDeleteBlockedTitle => 'This book can\'t be deleted';

  @override
  String booksDeleteBlockedBody(int balance, int required, int missing) {
    return 'Deleting this book means taking back the XP you earned from it, but your spendable balance is too low.\nCurrent balance: $balance XP\nXP required: $required XP\nXP missing: $missing XP';
  }

  @override
  String booksDeletedXp(int xp) {
    return 'Book deleted; $xp XP taken back.';
  }

  @override
  String get booksDecisionsTitle => 'Book request results';

  @override
  String booksDecisionApproved(String title, int xp) {
    return '\"$title\" approved · +$xp XP';
  }

  @override
  String booksDecisionRejected(String title, String reason) {
    return '\"$title\" rejected: $reason';
  }

  @override
  String booksAdminDeleted(String title, String date) {
    return '\"$title\" was deleted by an administrator on $date.';
  }

  @override
  String booksAdminDeletedNoDate(String title) {
    return '\"$title\" was deleted by an administrator.';
  }

  @override
  String booksAdminDeletedReason(String reason) {
    return 'Reason: $reason';
  }

  @override
  String booksAdminDeletedXp(int total, int spendable) {
    return '$total XP was deducted from your total XP and $spendable XP from your spendable XP.';
  }

  @override
  String get booksAdminDeletedNoXp => 'Your XP did not change.';

  @override
  String get booksAdminDeletedAppeal =>
      'If you think this was a mistake, you can appeal through support within 30 days.';

  @override
  String get booksDecisionsDismiss => 'Got it';

  @override
  String get srvErrBookAlreadyPending =>
      'You already have a request awaiting approval for this book.';

  @override
  String get srvErrBookPendingReview =>
      'This book is awaiting admin approval, so this can\'t be done yet.';

  @override
  String get srvErrBookSubmissionClosed =>
      'This book request is no longer pending.';

  @override
  String get srvErrBookDeleteInsufficientXp =>
      'You don\'t have enough XP to delete this book.';

  @override
  String get srvErrTooManyStarts =>
      'You\'re starting new games too quickly. Please wait a moment and try again.';

  @override
  String get srvErrBookAlreadyInList =>
      'This book is already in your book list.';

  @override
  String get termsGateTitle => 'The terms of use have been updated';

  @override
  String get termsGateBody =>
      'To keep using the app, you need to read and accept the new terms of use. Without accepting, you can still delete your account, read the legal texts, contact us for support and appeals and withdraw your explicit consent.';

  @override
  String get termsGateNotNow => 'Not now';

  @override
  String get rightsTitle => 'Your basic rights';

  @override
  String get rightsIntro =>
      'You cannot use the app\'s normal features without accepting the new terms of use. The options below are always available.';

  @override
  String get rightsAcceptTerms => 'Read and accept the terms';

  @override
  String get rightsLegalInfo => 'Legal texts, support and appeals';

  @override
  String get rightsConsent => 'KVKK and explicit consent (withdraw consent)';

  @override
  String get termsAcceptOffline =>
      'An internet connection is needed to record your acceptance. You can read the texts offline; please try again when you are connected.';

  @override
  String get termsAppOutdated =>
      'This version of the app is out of date. Please update the app to accept the new terms.';

  @override
  String termsUpcomingNotice(String version, String date) {
    return 'A new version of the terms of use ($version) will come into force on $date.';
  }

  @override
  String get bookRejectCodeFakeRecord => 'Fake or untrue record';

  @override
  String get bookRejectCodeDuplicateRecord => 'Duplicate record';

  @override
  String get bookRejectCodeInvalidInfo =>
      'Incorrect or incomplete book information';

  @override
  String get bookRejectCodeInappropriateContent => 'Inappropriate content';

  @override
  String get bookRejectCodeOther => 'Did not meet the rules';
}
