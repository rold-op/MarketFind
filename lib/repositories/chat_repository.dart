import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import '../core/errors/app_exception.dart';
import '../models/chat_models.dart';

class ChatRepository {
  final SupabaseClient _client;
  static const _uuid = Uuid();

  static const String _localConversationsKey = 'mf_chat_conversations_v1';
  static const String _localMessagesKey = 'mf_chat_messages_v1';

  ChatRepository(this._client);

  String get _currentUserId => _client.auth.currentUser?.id.trim() ?? '';

  String _resolveCurrentUserName() {
    final user = _client.auth.currentUser;
    final meta = user?.userMetadata;
    final fullName = meta?['full_name']?.toString().trim();
    if (fullName != null && fullName.isNotEmpty) return fullName;
    final name = meta?['name']?.toString().trim();
    if (name != null && name.isNotEmpty) return name;
    final email = user?.email?.trim() ?? '';
    if (email.contains('@')) return email.split('@').first;
    return 'MARKETFind Shopper';
  }

  String? _resolveCurrentUserAvatar() {
    final raw =
        _client.auth.currentUser?.userMetadata?['avatar_url']?.toString().trim();
    return (raw != null && raw.isNotEmpty) ? raw : null;
  }

  Future<({String? fullName, String? avatarUrl})> _resolveUserProfile(
    String? userId,
  ) async {
    final uid = userId?.trim() ?? '';
    if (uid.isEmpty) return (fullName: null, avatarUrl: null);

    String? fullName;
    String? avatarUrl;

    if (uid == _currentUserId) {
      fullName = _resolveCurrentUserName();
      avatarUrl = _resolveCurrentUserAvatar();
    }

    try {
      final profileRow = await _client
          .from('profiles')
          .select('full_name, avatar_url')
          .eq('id', uid)
          .maybeSingle();
      if (profileRow != null) {
        final dbName = profileRow['full_name']?.toString().trim();
        if (dbName != null && dbName.isNotEmpty) fullName = dbName;
        final dbAvatar = profileRow['avatar_url']?.toString().trim();
        if (dbAvatar != null && dbAvatar.isNotEmpty) avatarUrl = dbAvatar;
      }
    } catch (_) {}

    // Fallback: look up latest uploaded avatar in Supabase Storage `avatars/<uid>/`
    if (avatarUrl == null || avatarUrl.isEmpty) {
      try {
        final files = await _client.storage.from('avatars').list(path: uid);
        final imageFiles = files
            .where(
              (f) =>
                  f.name.trim().isNotEmpty &&
                  !f.name.startsWith('.') &&
                  f.name.contains('.'),
            )
            .toList()
          ..sort((a, b) => b.name.compareTo(a.name));
        if (imageFiles.isNotEmpty) {
          avatarUrl = _client.storage
              .from('avatars')
              .getPublicUrl('$uid/${imageFiles.first.name}');
        }
      } catch (_) {}
    }

    return (fullName: fullName, avatarUrl: avatarUrl);
  }

  Future<
      ({
        String? merchantUserId,
        String? merchantName,
        String? merchantAvatarUrl,
        String? storeLogoUrl,
      })> _resolveStoreAndMerchantProfile(String storeId) async {
    final cleanStoreId = storeId.trim();
    if (cleanStoreId.isEmpty) {
      return (
        merchantUserId: null,
        merchantName: null,
        merchantAvatarUrl: null,
        storeLogoUrl: null,
      );
    }

    String? merchantUserId;
    String? merchantName;
    String? storeLogoUrl;

    try {
      final row = await _client
          .from('stores')
          .select('logo_url, merchant_id, merchants(user_id, owner_full_name)')
          .eq('id', cleanStoreId)
          .maybeSingle();
      if (row != null) {
        final logo = row['logo_url']?.toString().trim();
        if (logo != null && logo.isNotEmpty) storeLogoUrl = logo;

        final merchant = row['merchants'];
        if (merchant is Map) {
          final uid = merchant['user_id']?.toString().trim();
          if (uid != null && uid.isNotEmpty) merchantUserId = uid;
          final ownerName = merchant['owner_full_name']?.toString().trim();
          if (ownerName != null && ownerName.isNotEmpty) {
            merchantName = ownerName;
          }
        }
        final merchantId = row['merchant_id']?.toString().trim();
        if ((merchantUserId == null || merchantUserId.isEmpty) &&
            merchantId != null &&
            merchantId.isNotEmpty) {
          final mRow = await _client
              .from('merchants')
              .select('user_id, owner_full_name')
              .eq('id', merchantId)
              .maybeSingle();
          final uid = mRow?['user_id']?.toString().trim();
          if (uid != null && uid.isNotEmpty) merchantUserId = uid;
          final ownerName = mRow?['owner_full_name']?.toString().trim();
          if (ownerName != null && ownerName.isNotEmpty) {
            merchantName ??= ownerName;
          }
        }
      }
    } catch (_) {}

    final merchantProfile = await _resolveUserProfile(merchantUserId);
    return (
      merchantUserId: merchantUserId,
      merchantName: merchantProfile.fullName ?? merchantName,
      merchantAvatarUrl: merchantProfile.avatarUrl,
      storeLogoUrl: storeLogoUrl,
    );
  }

  Future<ChatConversation> _enrichConversation(ChatConversation conv) async {
    final results = await Future.wait([
      _resolveUserProfile(conv.shopperId),
      _resolveStoreAndMerchantProfile(conv.storeId),
    ]);

    final shopperProfile =
        results[0] as ({String? fullName, String? avatarUrl});
    final storeProfile = results[1] as ({
      String? merchantUserId,
      String? merchantName,
      String? merchantAvatarUrl,
      String? storeLogoUrl,
    });

    final resolvedMerchantUid =
        storeProfile.merchantUserId ?? conv.merchantUserId;
    String? merchantAvatar =
        storeProfile.merchantAvatarUrl ?? conv.merchantAvatarUrl;
    String? merchantName = storeProfile.merchantName ?? conv.merchantName;

    if ((merchantAvatar == null || merchantAvatar.isEmpty) &&
        resolvedMerchantUid != null &&
        resolvedMerchantUid.isNotEmpty &&
        storeProfile.merchantUserId == null) {
      final fallbackMerchant = await _resolveUserProfile(resolvedMerchantUid);
      merchantAvatar = fallbackMerchant.avatarUrl;
      merchantName ??= fallbackMerchant.fullName;
    }

    return conv.copyWith(
      shopperName: (shopperProfile.fullName != null &&
              shopperProfile.fullName!.isNotEmpty)
          ? shopperProfile.fullName
          : conv.shopperName,
      shopperAvatarUrl: shopperProfile.avatarUrl ?? conv.shopperAvatarUrl,
      merchantUserId: resolvedMerchantUid,
      merchantName: merchantName,
      merchantAvatarUrl: merchantAvatar,
      storeLogoUrl: storeProfile.storeLogoUrl ?? conv.storeLogoUrl,
    );
  }

  Future<List<ChatConversation>> _enrichConversations(
    List<ChatConversation> conversations,
  ) async {
    if (conversations.isEmpty) return conversations;
    return Future.wait(conversations.map(_enrichConversation));
  }

  bool _isMissingChatTableError(Object error) {
    final text = error.toString().toLowerCase();
    return text.contains('chat_conversations') ||
        text.contains('chat_messages') ||
        text.contains('42p01') ||
        text.contains('pgrst205') ||
        text.contains('does not exist') ||
        text.contains('could not find the table');
  }

  Future<Set<String>> _resolveMyStoreIds() async {
    final uid = _currentUserId;
    if (uid.isEmpty) return const <String>{};
    final ids = <String>{};
    try {
      final merchant = await _client
          .from('merchants')
          .select('id')
          .eq('user_id', uid)
          .maybeSingle();
      final merchantId = merchant?['id']?.toString().trim() ?? '';
      if (merchantId.isNotEmpty) {
        final stores = await _client
            .from('stores')
            .select('id')
            .eq('merchant_id', merchantId);
        for (final row in stores) {
          final id = row['id']?.toString().trim() ?? '';
          if (id.isNotEmpty) ids.add(id);
        }
      }
    } catch (_) {}
    return ids;
  }

  // ---------------------------------------------------------------------------
  // Local fallback persistence (SharedPreferences) when Supabase chat tables
  // haven't been created yet.
  // ---------------------------------------------------------------------------

  Future<List<ChatConversation>> _loadLocalConversations() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_localConversationsKey);
      if (raw == null || raw.trim().isEmpty) return <ChatConversation>[];
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(ChatConversation.fromJson)
          .toList();
    } catch (_) {
      return <ChatConversation>[];
    }
  }

  Future<void> _saveLocalConversations(List<ChatConversation> list) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _localConversationsKey,
        jsonEncode(list.map((c) => c.toJson()).toList()),
      );
    } catch (_) {}
  }

  Future<List<ChatMessage>> _loadLocalMessages() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_localMessagesKey);
      if (raw == null || raw.trim().isEmpty) return <ChatMessage>[];
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(ChatMessage.fromJson)
          .toList();
    } catch (_) {
      return <ChatMessage>[];
    }
  }

  Future<void> _saveLocalMessages(List<ChatMessage> list) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _localMessagesKey,
        jsonEncode(list.map((m) => m.toJson()).toList()),
      );
    } catch (_) {}
  }

  // ---------------------------------------------------------------------------
  // Public API
  // ---------------------------------------------------------------------------

  Future<List<ChatConversation>> fetchConversations({
    required bool isMerchant,
  }) async {
    final uid = _currentUserId;
    if (uid.isEmpty) return const <ChatConversation>[];

    final myStoreIds = isMerchant ? await _resolveMyStoreIds() : const <String>{};

    try {
      List<dynamic> rows;
      if (isMerchant) {
        if (myStoreIds.isNotEmpty) {
          final storeList = myStoreIds.join(',');
          rows = await _client
              .from('chat_conversations')
              .select()
              .or('merchant_user_id.eq.$uid,store_id.in.($storeList)')
              .order('last_message_at', ascending: false);
        } else {
          rows = await _client
              .from('chat_conversations')
              .select()
              .eq('merchant_user_id', uid)
              .order('last_message_at', ascending: false);
        }
      } else {
        rows = await _client
            .from('chat_conversations')
            .select()
            .eq('shopper_id', uid)
            .order('last_message_at', ascending: false);
      }

      final remote = rows
          .whereType<Map<String, dynamic>>()
          .map(ChatConversation.fromJson)
          .toList();

      // Only show conversations that actually have a sent message in inbox
      final visible = remote.where((c) => c.lastMessage.isNotEmpty).toList();
      return await _enrichConversations(visible);
    } catch (e) {
      if (!_isMissingChatTableError(e)) {
        throw AppException.fromError(e);
      }
      final all = await _loadLocalConversations();
      final filtered = all.where((c) {
        if (c.lastMessage.isEmpty) return false;
        if (isMerchant) {
          return c.merchantUserId == uid || myStoreIds.contains(c.storeId);
        }
        return c.shopperId == uid;
      }).toList()
        ..sort((a, b) => b.lastMessageAt.compareTo(a.lastMessageAt));
      return _enrichConversations(filtered);
    }
  }

  Future<ChatConversation?> fetchConversationById(String conversationId) async {
    final cleanId = conversationId.trim();
    if (cleanId.isEmpty) return null;

    try {
      final row = await _client
          .from('chat_conversations')
          .select()
          .eq('id', cleanId)
          .maybeSingle();
      if (row == null) return null;
      return await _enrichConversation(ChatConversation.fromJson(row));
    } catch (e) {
      if (!_isMissingChatTableError(e)) {
        throw AppException.fromError(e);
      }
      final all = await _loadLocalConversations();
      for (final c in all) {
        if (c.id == cleanId) return _enrichConversation(c);
      }
      return null;
    }
  }

  Future<ChatConversation> getOrCreateConversation({
    required String storeId,
    required String storeName,
    String? storeLogoUrl,
    String? productId,
    String? productName,
    String? productImageUrl,
    double? productPrice,
  }) async {
    final uid = _currentUserId;
    if (uid.isEmpty) {
      throw const AppException('Please sign in to chat with this seller.');
    }

    final cleanStoreId = storeId.trim();
    final cleanProductId = productId?.trim();
    final shopperName = _resolveCurrentUserName();
    final shopperAvatarUrl = _resolveCurrentUserAvatar();
    final storeProfile = await _resolveStoreAndMerchantProfile(cleanStoreId);
    final merchantUserId = storeProfile.merchantUserId;
    final resolvedStoreLogo = storeProfile.storeLogoUrl ?? storeLogoUrl?.trim();

    try {
      var query = _client
          .from('chat_conversations')
          .select()
          .eq('shopper_id', uid)
          .eq('store_id', cleanStoreId);

      if (cleanProductId != null && cleanProductId.isNotEmpty) {
        query = query.eq('product_id', cleanProductId);
      }

      final existingRows = await query.limit(1);
      if (existingRows.isNotEmpty) {
        return await _enrichConversation(
          ChatConversation.fromJson(existingRows.first),
        );
      }

      final now = DateTime.now().toUtc().toIso8601String();
      final inserted = await _client
          .from('chat_conversations')
          .insert({
            'shopper_id': uid,
            'shopper_name': shopperName,
            'store_id': cleanStoreId,
            'store_name': storeName.trim().isNotEmpty
                ? storeName.trim()
                : 'Local Store',
            'store_logo_url': resolvedStoreLogo,
            'merchant_user_id': merchantUserId,
            'product_id':
                (cleanProductId != null && cleanProductId.isNotEmpty)
                    ? cleanProductId
                    : null,
            'product_name': productName?.trim(),
            'product_image_url': productImageUrl?.trim(),
            'product_price': productPrice,
            'last_message': '',
            'last_message_at': now,
            'shopper_unread_count': 0,
            'merchant_unread_count': 0,
          })
          .select()
          .single();

      return await _enrichConversation(ChatConversation.fromJson(inserted));
    } catch (e) {
      if (!_isMissingChatTableError(e)) {
        throw AppException.fromError(e);
      }

      final all = await _loadLocalConversations();
      for (final c in all) {
        final sameProduct = (cleanProductId == null || cleanProductId.isEmpty)
            ? true
            : c.productId == cleanProductId;
        if (c.shopperId == uid && c.storeId == cleanStoreId && sameProduct) {
          return _enrichConversation(c);
        }
      }

      final now = DateTime.now();
      final created = ChatConversation(
        id: _uuid.v4(),
        shopperId: uid,
        shopperName: shopperName,
        shopperAvatarUrl: shopperAvatarUrl,
        storeId: cleanStoreId,
        storeName:
            storeName.trim().isNotEmpty ? storeName.trim() : 'Local Store',
        storeLogoUrl: resolvedStoreLogo,
        merchantUserId: merchantUserId,
        merchantName: storeProfile.merchantName,
        merchantAvatarUrl: storeProfile.merchantAvatarUrl,
        productId: (cleanProductId != null && cleanProductId.isNotEmpty)
            ? cleanProductId
            : null,
        productName: productName?.trim(),
        productImageUrl: productImageUrl?.trim(),
        productPrice: productPrice,
        lastMessage: '',
        lastMessageAt: now,
        shopperUnreadCount: 0,
        merchantUnreadCount: 0,
        createdAt: now,
      );
      await _saveLocalConversations([created, ...all]);
      return _enrichConversation(created);
    }
  }

  Future<List<ChatMessage>> fetchMessages(String conversationId) async {
    final cleanId = conversationId.trim();
    if (cleanId.isEmpty) return const <ChatMessage>[];

    try {
      final rows = await _client
          .from('chat_messages')
          .select()
          .eq('conversation_id', cleanId)
          .order('created_at', ascending: true);

      return rows
          .whereType<Map<String, dynamic>>()
          .map(ChatMessage.fromJson)
          .toList();
    } catch (e) {
      if (!_isMissingChatTableError(e)) {
        throw AppException.fromError(e);
      }
      final all = await _loadLocalMessages();
      return all.where((m) => m.conversationId == cleanId).toList()
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    }
  }

  Future<ChatMessage> sendMessage({
    required ChatConversation conversation,
    required String body,
    required bool isMerchant,
  }) async {
    final uid = _currentUserId;
    final cleanBody = body.trim();
    if (uid.isEmpty) {
      throw const AppException('Please sign in to send messages.');
    }
    if (cleanBody.isEmpty) {
      throw const AppException('Message cannot be empty.');
    }

    final senderRole = isMerchant ? 'merchant' : 'shopper';
    final now = DateTime.now();

    try {
      final inserted = await _client
          .from('chat_messages')
          .insert({
            'conversation_id': conversation.id,
            'sender_id': uid,
            'sender_role': senderRole,
            'body': cleanBody,
            'is_read': false,
          })
          .select()
          .single();

      // Fetch latest unread counters so increments stay accurate
      int nextShopperUnread = conversation.shopperUnreadCount;
      int nextMerchantUnread = conversation.merchantUnreadCount;
      try {
        final fresh = await _client
            .from('chat_conversations')
            .select('shopper_unread_count, merchant_unread_count')
            .eq('id', conversation.id)
            .maybeSingle();
        if (fresh != null) {
          nextShopperUnread =
              (fresh['shopper_unread_count'] as num?)?.toInt() ??
                  nextShopperUnread;
          nextMerchantUnread =
              (fresh['merchant_unread_count'] as num?)?.toInt() ??
                  nextMerchantUnread;
        }
      } catch (_) {}

      if (isMerchant) {
        nextShopperUnread += 1;
        nextMerchantUnread = 0;
      } else {
        nextMerchantUnread += 1;
        nextShopperUnread = 0;
      }

      await _client.from('chat_conversations').update({
        'last_message': cleanBody,
        'last_message_sender_id': uid,
        'last_message_at': now.toUtc().toIso8601String(),
        'shopper_unread_count': nextShopperUnread,
        'merchant_unread_count': nextMerchantUnread,
      }).eq('id', conversation.id);

      return ChatMessage.fromJson(inserted);
    } catch (e) {
      if (!_isMissingChatTableError(e)) {
        throw AppException.fromError(e);
      }

      final message = ChatMessage(
        id: _uuid.v4(),
        conversationId: conversation.id,
        senderId: uid,
        senderRole: senderRole,
        body: cleanBody,
        isRead: false,
        createdAt: now,
      );

      final allMessages = await _loadLocalMessages();
      await _saveLocalMessages([...allMessages, message]);

      final allConvs = await _loadLocalConversations();
      bool found = false;
      final updatedConvs = allConvs.map((c) {
        if (c.id != conversation.id) return c;
        found = true;
        return c.copyWith(
          lastMessage: cleanBody,
          lastMessageSenderId: uid,
          lastMessageAt: now,
          shopperUnreadCount: isMerchant ? c.shopperUnreadCount + 1 : 0,
          merchantUnreadCount: isMerchant ? 0 : c.merchantUnreadCount + 1,
        );
      }).toList();

      if (!found) {
        updatedConvs.insert(
          0,
          conversation.copyWith(
            lastMessage: cleanBody,
            lastMessageSenderId: uid,
            lastMessageAt: now,
            shopperUnreadCount: isMerchant ? 1 : 0,
            merchantUnreadCount: isMerchant ? 0 : 1,
          ),
        );
      }

      await _saveLocalConversations(updatedConvs);
      return message;
    }
  }

  Future<void> markConversationRead({
    required String conversationId,
    required bool isMerchant,
  }) async {
    final cleanId = conversationId.trim();
    final uid = _currentUserId;
    if (cleanId.isEmpty || uid.isEmpty) return;

    try {
      await _client.from('chat_conversations').update({
        if (isMerchant) 'merchant_unread_count': 0 else 'shopper_unread_count': 0,
      }).eq('id', cleanId);

      await _client
          .from('chat_messages')
          .update({'is_read': true})
          .eq('conversation_id', cleanId)
          .neq('sender_id', uid);
    } catch (e) {
      if (!_isMissingChatTableError(e)) return;

      final allConvs = await _loadLocalConversations();
      final updatedConvs = allConvs.map((c) {
        if (c.id != cleanId) return c;
        return c.copyWith(
          merchantUnreadCount: isMerchant ? 0 : c.merchantUnreadCount,
          shopperUnreadCount: isMerchant ? c.shopperUnreadCount : 0,
        );
      }).toList();
      await _saveLocalConversations(updatedConvs);

      final allMessages = await _loadLocalMessages();
      final updatedMessages = allMessages.map((m) {
        if (m.conversationId == cleanId && m.senderId != uid) {
          return m.copyWith(isRead: true);
        }
        return m;
      }).toList();
      await _saveLocalMessages(updatedMessages);
    }
  }
}
