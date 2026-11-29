import 'package:supabase_flutter/supabase_flutter.dart';

class AppException implements Exception {
  final String userMessage;
  const AppException(this.userMessage);

  factory AppException.fromError(Object error) {
    if (error is AuthException) {
      return AppException(error.message);
    }
    if (error is PostgrestException) {
      return AppException('Database error: ${error.message}');
    }
    return AppException(error.toString());
  }

  Object? get message => null;

  @override
  String toString() => userMessage;
}
