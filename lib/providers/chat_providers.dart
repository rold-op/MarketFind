import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/chat_models.dart';
import '../repositories/chat_repository.dart';
import 'app_providers.dart';

final chatRepositoryProvider = Provider<ChatRepository>((ref) {
  return ChatRepository(ref.watch(supabaseClientProvider));
});

/// Conversations for the signed-in shopper or merchant.
final chatConversationsProvider = FutureProvider.autoDispose
    .family<List<ChatConversation>, bool>((ref, isMerchant) {
  ref.watch(authStateProvider);
  return ref
      .watch(chatRepositoryProvider)
      .fetchConversations(isMerchant: isMerchant);
});

/// Total unread message count for the Chat bottom-nav badge.
final chatUnreadCountProvider =
    Provider.autoDispose.family<int, bool>((ref, isMerchant) {
  final convsAsync = ref.watch(chatConversationsProvider(isMerchant));
  final convs = convsAsync.valueOrNull ?? const <ChatConversation>[];
  int total = 0;
  for (final c in convs) {
    total += c.unreadCountFor(isMerchant: isMerchant);
  }
  return total;
});

/// Messages inside a single conversation room.
final chatMessagesProvider = FutureProvider.autoDispose
    .family<List<ChatMessage>, String>((ref, conversationId) {
  return ref.watch(chatRepositoryProvider).fetchMessages(conversationId);
});

/// Keeps chat conversations and active rooms synced in real time via Supabase
/// Postgres Changes whenever messages are inserted or updated.
final chatRealtimeListenerProvider = Provider.autoDispose<void>((ref) {
  final client = ref.watch(supabaseClientProvider);
  final userId = client.auth.currentUser?.id;
  if (userId == null || userId.isEmpty) return;

  RealtimeChannel? channel;
  try {
    channel = client
        .channel('marketfind-chat-$userId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'chat_conversations',
          callback: (_) {
            ref.invalidate(chatConversationsProvider(false));
            ref.invalidate(chatConversationsProvider(true));
          },
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'chat_messages',
          callback: (payload) {
            final convId =
                payload.newRecord['conversation_id']?.toString().trim() ?? '';
            if (convId.isNotEmpty) {
              ref.invalidate(chatMessagesProvider(convId));
            }
            ref.invalidate(chatConversationsProvider(false));
            ref.invalidate(chatConversationsProvider(true));
          },
        )
        .subscribe();
  } catch (_) {
    // Gracefully ignore when realtime/chat tables aren't provisioned yet
  }

  ref.onDispose(() {
    if (channel != null) {
      try {
        client.removeChannel(channel);
      } catch (_) {}
    }
  });
});
