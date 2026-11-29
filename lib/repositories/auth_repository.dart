import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/errors/app_exception.dart';
import '../models/app_enums.dart';

class AuthRepository {
  final SupabaseClient _client;

  AuthRepository(this._client);

  Future<void> signIn({
    required String email,
    required String password,
  }) async {
    try {
      await _client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  Future<void> registerShopper({
    required String fullName,
    required String email,
    required String phone,
    required String password,
  }) async {
    try {
      final trimmedPhone = phone.trim();
      await _client.auth.signUp(
        email: email.trim(),
        password: password,
        data: {
          'full_name': fullName.trim(),
          'phone': trimmedPhone,
          'role': UserRole.shopper.value,
        },
      );
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  Future<void> registerMerchant({
    required String ownerFullName,
    required String businessName,
    required String email,
    required String phone,
    required String password,
  }) async {
    try {
      final trimmedEmail = email.trim();
      final trimmedOwner = ownerFullName.trim();
      final trimmedBusiness = businessName.trim();
      final trimmedPhone = phone.trim();

      final authRes = await _client.auth.signUp(
        email: trimmedEmail,
        password: password,
        data: {
          'full_name': trimmedOwner,
          'phone': trimmedPhone,
          'role': UserRole.merchant.value,
        },
      );

      final user = authRes.user;
      if (user != null) {
        await _client.from('merchants').insert({
          'user_id': user.id,
          'business_name': trimmedBusiness,
          'owner_full_name': trimmedOwner,
          'contact_email': trimmedEmail,
          'contact_phone': trimmedPhone,
        });
      }
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  Future<void> sendPasswordReset(String email) async {
    try {
      await _client.auth.resetPasswordForEmail(email.trim());
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  Future<void> signOut() async {
    try {
      await _client.auth.signOut();
    } catch (e) {
      throw AppException.fromError(e);
    }
  }
}
