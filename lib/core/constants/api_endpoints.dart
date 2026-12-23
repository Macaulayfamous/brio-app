class ApiEndpoints {
  ApiEndpoints._();

  static const String baseUrl =
      'https://k39ngrpn2e.execute-api.us-east-1.amazonaws.com';

  static String _path(String value) => Uri.encodeComponent(value.trim());

  static const signupStart = '$baseUrl/signup/start';
  static const signupVerify = '$baseUrl/signup/verify';
  static const signinStart = '$baseUrl/signin/start';
  static const signinVerify = '$baseUrl/signin/verify';

  /// UAT V3-005: refresh token -> new tokens (keeps people signed in).
  static const authRefresh = '$baseUrl/auth/refresh';

  /// UAT V3-002: organizer-issued awards on a profile.
  static String profileTrophies(String userId) =>
      '$baseUrl/social/profiles/${_path(userId)}/trophies';

  /// The event organizer withdraws an award (kept for audit).
  static String revokeAchievement(String eventId, String achievementId) =>
      '$baseUrl/events/${_path(eventId)}/achievements/${_path(achievementId)}';

  /// UAT V3-005: the signed-in person's own profile header.
  static const profileCoverUploadUrl = '$baseUrl/social/profile-cover/upload-url';
  static const profileCover = '$baseUrl/social/profile-cover';
  // PR-UAT-V4-005: personal profile picture (separate from the header).
  static const profilePhotoUploadUrl = '$baseUrl/social/profile-photo/upload-url';
  static const profilePhoto = '$baseUrl/social/profile-photo';

  /// EVT-UAT-002: files a boxer uploads for a registration.
  static String registrationDocuments(String eventId, String registrationId) =>
      '$baseUrl/events/${_path(eventId)}/registrations/${_path(registrationId)}/documents';
  static String registrationDocumentUploadUrl(
    String eventId,
    String registrationId,
  ) =>
      '$baseUrl/events/${_path(eventId)}/registrations/${_path(registrationId)}/documents/upload-url';
  static String registrationDocument(
    String eventId,
    String registrationId,
    String submissionId,
  ) =>
      '$baseUrl/events/${_path(eventId)}/registrations/${_path(registrationId)}/documents/${_path(submissionId)}';

  static const createBoxerProfile = '$baseUrl/boxers/profile';
  static const getBoxerProfile = '$baseUrl/boxers/me';
  static const boxerUploadUrl = '$baseUrl/boxers/upload-url';
  static const exploreOpponents = '$baseUrl/boxers/opponents';
  static const boxerSparringSettings = '$baseUrl/boxers/sparring-settings';

  static const createTrainerProfile = '$baseUrl/trainers/profile';
  static const getTrainerProfile = '$baseUrl/trainers/profile';
  static const exploreTrainers = '$baseUrl/trainers/explore';
  static const connectedBoxers = '$baseUrl/trainers/my-boxers';
  static const pendingMatchApprovals = '$baseUrl/trainers/match-approvals';
  static const respondToMatchApproval =
      '$baseUrl/trainers/match-approvals/respond';
  // BR-UAT-V6-004: trainer decisions on event registrations.
  static const registrationApprovals =
      '$baseUrl/trainers/registration-approvals';
  static const respondToRegistrationApproval =
      '$baseUrl/trainers/registration-approvals/respond';
  static const pendingEventMatchApprovals =
      '$baseUrl/trainers/event-match-approvals';

  static String respondToEventMatchApproval(String id) =>
      '$baseUrl/trainers/event-match-approvals/'
      '${_path(id)}/respond';

  static const createOrganizerProfile = '$baseUrl/organizers/profile';
  static const getOrganizerProfile = '$baseUrl/organizers/profile';

  static const matchRequests = '$baseUrl/match-requests';
  static const respondToMatchRequest = '$baseUrl/match-requests/respond';
  static const reviseMatchRequest = '$baseUrl/match-requests/revise';
  static const cancelMatchRequest = '$baseUrl/match-requests/cancel';

  static const trainerRelationships = '$baseUrl/trainer-relationships';
  static const respondToTrainerRelationship =
      '$baseUrl/trainer-relationships/respond';
  static const cancelTrainerRelationship =
      '$baseUrl/trainer-relationships/cancel';
  static const disconnectTrainerRelationship =
      '$baseUrl/trainer-relationships/disconnect';

  static const events = '$baseUrl/events';
  static const createEvent = '$baseUrl/events';
  static const myEvents = '$baseUrl/events/mine';
  static const exploreEvents = '$baseUrl/events/explore';

  static String event(String id) => '$baseUrl/events/${_path(id)}';

  static String updateEvent(String id) => event(id);

  static String publishEvent(String id) => '${event(id)}/publish';

  static String cancelEvent(String id) => '${event(id)}/cancel';

  static String closeEventRegistration(String id) =>
      '${event(id)}/close-registration';

  static String startEvent(String id) => '${event(id)}/start';

  static String completeEvent(String id) => '${event(id)}/complete';

  static const myEventRegistrations = '$baseUrl/events/registrations/mine';

  static String registerForEvent(String id) => '${event(id)}/register';

  static String withdrawEventRegistration(String id) => '${event(id)}/withdraw';

  static String eventRegistrations(String id) => '${event(id)}/registrations';

  static String guardianCompliance(String eventId, String registrationId) =>
      '${event(eventId)}/registrations/${_path(registrationId)}/guardian';

  static String guardianUploadUrl(String eventId, String registrationId) =>
      '${guardianCompliance(eventId, registrationId)}/upload-url';

  static String attachGuardianId(String eventId, String registrationId) =>
      '${event(eventId)}/registrations/${_path(registrationId)}/guardian-id';

  static String reviewGuardianId(String eventId, String registrationId) =>
      '${guardianCompliance(eventId, registrationId)}/review';

  static String respondToEventRegistration(String eventId, String boxerId) =>
      '${eventRegistrations(eventId)}/'
      '${_path(boxerId)}/respond';

  static const myEventMatches = '$baseUrl/events/matches/mine';

  static const boxerMatchHistory = '$baseUrl/events/matches/history';

  static String eventMatches(String id) => '${event(id)}/matches';

  static String generateEventMatchSuggestions(String id) =>
      '${eventMatches(id)}/generate';

  static String eventMatch(String eventId, String matchId) =>
      '${eventMatches(eventId)}/${_path(matchId)}';

  static String respondToEventMatchSuggestion(String eventId, String matchId) =>
      '${eventMatch(eventId, matchId)}/respond';

  static String reviseEventMatch(String eventId, String matchId) =>
      '${eventMatch(eventId, matchId)}/revise';

  static String scheduleEventMatch(String eventId, String matchId) =>
      '${eventMatch(eventId, matchId)}/schedule';

  static String reorderFightCard(String eventId, String matchId) =>
      '${eventMatch(eventId, matchId)}/reorder';

  static String removeEventMatch(String eventId, String matchId) =>
      '${eventMatch(eventId, matchId)}/remove';

  static String recordEventMatchResult(String eventId, String matchId) =>
      '${eventMatch(eventId, matchId)}/result';

  static String eventWeighIns(String id) => '${event(id)}/weigh-ins';

  static String saveEventWeighIn(
    String eventId,
    String matchId,
    String boxerId,
  ) =>
      '${eventMatch(eventId, matchId)}/weigh-ins/'
      '${_path(boxerId)}';

  static String liveRing(String eventId, String ring) =>
      '${event(eventId)}/rings/${_path(ring)}';

  static String controlVirtualBell(String eventId, String ring) =>
      '${liveRing(eventId, ring)}/control';

  static const displaySessions = '$baseUrl/display-sessions';

  static String displaySession(String id) => '$displaySessions/${_path(id)}';

  static String pairDisplaySession(String id) => '${displaySession(id)}/pair';

  // Verified Digital Achievements (BRIO-ACH-001)

  static const String myAchievements = '$baseUrl/achievements/mine';

  static String achievement(String achievementId) =>
      '$baseUrl/achievements/${_path(achievementId)}';

  static String eventAchievements(String eventId) =>
      '${event(eventId)}/achievements';

  // Real Award Photo Upload

  static String achievementUploadUrl(String achievementId) =>
      '${achievement(achievementId)}/upload-url';

  static String attachAchievementPhoto(String achievementId) =>
      '${achievement(achievementId)}/photo';

  // Stripe event-registration payments
  static const String myPayments = '$baseUrl/payments/mine';

  static String registrationCheckout(String eventId) =>
      '${event(eventId)}/registration-checkout';

  static String payment(String paymentId) =>
      '$baseUrl/payments/${_path(paymentId)}';

  static String cancelPayment(String paymentId) =>
      '${payment(paymentId)}/cancel';

  static String eventPayments(String eventId) => '${event(eventId)}/payments';

  // Safety, blocking and moderation
  static const safetyReports = '$baseUrl/safety/reports';
  static const blockedUsers = '$baseUrl/safety/blocks';

  static String userBlock(String userId) => '$blockedUsers/${_path(userId)}';

  static String userBlockStatus(String userId) => '${userBlock(userId)}/status';

  static const moderationReports = '$baseUrl/moderation/reports';

  static String moderationReport(String reportId) =>
      '$moderationReports/${_path(reportId)}';

  static const notifications = '$baseUrl/notifications';
  static const readAllNotifications = '$notifications/read-all';
  static String readNotification(String notificationKey) =>
      '$notifications/${_path(notificationKey)}/read';
}
