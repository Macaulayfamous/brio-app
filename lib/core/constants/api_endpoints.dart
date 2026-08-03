class ApiEndpoints {
  ApiEndpoints._();

  static const String baseUrl =
      'https://k39ngrpn2e.execute-api.us-east-1.amazonaws.com';

  /*
   * Authentication
   */

  static const String signupStart =
      '$baseUrl/signup/start';

  static const String signupVerify =
      '$baseUrl/signup/verify';

  static const String signinStart =
      '$baseUrl/signin/start';

  static const String signinVerify =
      '$baseUrl/signin/verify';

  /*
   * Boxer
   */

  static const String createBoxerProfile =
      '$baseUrl/boxers/profile';

  static const String getBoxerProfile =
      '$baseUrl/boxers/me';

  static const String boxerUploadUrl =
      '$baseUrl/boxers/upload-url';

  static const String exploreOpponents =
      '$baseUrl/boxers/opponents';

  /*
   * Trainer
   */

  static const String createTrainerProfile =
      '$baseUrl/trainers/profile';

  static const String getTrainerProfile =
      '$baseUrl/trainers/profile';

  static const String exploreTrainers =
      '$baseUrl/trainers/explore';

  /*
   * Matchmaking
   */

  static const String matchRequests =
      '$baseUrl/match-requests';

  static const String respondToMatchRequest =
      '$baseUrl/match-requests/respond';

  /*
   * Trainer relationships
   */

  static const String trainerRelationships =
      '$baseUrl/trainer-relationships';

  static const String respondToTrainerRelationship =
      '$baseUrl/trainer-relationships/respond';
}