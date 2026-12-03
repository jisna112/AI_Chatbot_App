enum AiErrorType {
  missingApiKey,
  unauthorized,
  rateLimited,
  network,
  timeout,
  badRequest,
  server,
  emptyResponse,
  unknown,
}

class AiServiceException implements Exception {
  const AiServiceException({
    required this.type,
    required this.userMessage,
    this.statusCode,
    this.technicalDetails,
  });

  final AiErrorType type;
  final String userMessage;
  final int? statusCode;
  final String? technicalDetails;

  @override
  String toString() {
    final code = statusCode != null ? ' (HTTP $statusCode)' : '';
    final details = technicalDetails != null ? ': $technicalDetails' : '';
    return 'AiServiceException[$type$code]: $userMessage$details';
  }
}
