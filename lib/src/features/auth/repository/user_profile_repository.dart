import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:veil/app/services/supabase_services/supabase_service.dart';

part 'user_profile_repository.g.dart';

@riverpod
UserProfileRepository userProfileRepository(Ref ref) {
  return UserProfileRepository(client: SupabaseService.client);
}

class UserProfileRepository {
  UserProfileRepository({SupabaseClient? client}) : _client = client;

  static const _table = 'user_profiles';

  final SupabaseClient? _client;

  Future<bool> isPremium({required String userId}) async {
    final client = _client;
    if (client == null || userId.isEmpty) return false;

    final row = await client
        .from(_table)
        .select('is_premium')
        .eq('user_id', userId)
        .maybeSingle();
    return row?['is_premium'] == true;
  }

  /// Grants premium to another registered user by email.
  /// Returns 'granted', 'already_premium', 'not_found', or 'self'.
  Future<String> grantPremiumByEmail(String email) async {
    final client = _client;
    if (client == null) throw StateError('Supabase unavailable');
    final result = await client.rpc(
      'grant_premium_by_email',
      params: {'target_email': email.trim()},
    );
    return result?.toString() ?? 'not_found';
  }
}
