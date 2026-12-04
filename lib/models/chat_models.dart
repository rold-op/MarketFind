class ChatConversation {
  final String id;
  final String shopperId;
  final String shopperName;
  final String? shopperAvatarUrl;
  final String storeId;
  final String storeName;
  final String? storeLogoUrl;
  final String? merchantUserId;
  final String? merchantName;
  final String? merchantAvatarUrl;
  final String? productId;
  final String? productName;
  final String? productImageUrl;
  final double? productPrice;
  final String lastMessage;
  final String? lastMessageSenderId;
  final DateTime lastMessageAt;
  final int shopperUnreadCount;
  final int merchantUnreadCount;
  final DateTime createdAt;

  const ChatConversation({
    required this.id,
    required this.shopperId,
    required this.shopperName,
    this.shopperAvatarUrl,
    required this.storeId,
    required this.storeName,
    this.storeLogoUrl,
    this.merchantUserId,
    this.merchantName,
    this.merchantAvatarUrl,
    this.productId,
    this.productName,
    this.productImageUrl,
    this.productPrice,
    this.lastMessage = '',
    this.lastMessageSenderId,
    required this.lastMessageAt,
    this.shopperUnreadCount = 0,
    this.merchantUnreadCount = 0,
    required this.createdAt,
  });

  int unreadCountFor({required bool isMerchant}) =>
      isMerchant ? merchantUnreadCount : shopperUnreadCount;

  /// Resolves the counterpart's profile photo URL:
  /// - Merchant sees the shopper's profile photo
  /// - Shopper sees the merchant/seller's profile photo (falling back to store logo)
  String? counterpartAvatarUrl({required bool isMerchant}) {
    if (isMerchant) {
      return _nonEmpty(shopperAvatarUrl);
    }
    return _nonEmpty(merchantAvatarUrl) ?? _nonEmpty(storeLogoUrl);
  }

  static String? _nonEmpty(String? raw) {
    final clean = raw?.trim();
    return (clean != null && clean.isNotEmpty) ? clean : null;
  }

  ChatConversation copyWith({
    String? id,
    String? shopperId,
    String? shopperName,
    String? shopperAvatarUrl,
    String? storeId,
    String? storeName,
    String? storeLogoUrl,
    String? merchantUserId,
    String? merchantName,
    String? merchantAvatarUrl,
    String? productId,
    String? productName,
    String? productImageUrl,
    double? productPrice,
    String? lastMessage,
    String? lastMessageSenderId,
    DateTime? lastMessageAt,
    int? shopperUnreadCount,
    int? merchantUnreadCount,
    DateTime? createdAt,
  }) {
    return ChatConversation(
      id: id ?? this.id,
      shopperId: shopperId ?? this.shopperId,
      shopperName: shopperName ?? this.shopperName,
      shopperAvatarUrl: shopperAvatarUrl ?? this.shopperAvatarUrl,
      storeId: storeId ?? this.storeId,
      storeName: storeName ?? this.storeName,
      storeLogoUrl: storeLogoUrl ?? this.storeLogoUrl,
      merchantUserId: merchantUserId ?? this.merchantUserId,
      merchantName: merchantName ?? this.merchantName,
      merchantAvatarUrl: merchantAvatarUrl ?? this.merchantAvatarUrl,
      productId: productId ?? this.productId,
      productName: productName ?? this.productName,
      productImageUrl: productImageUrl ?? this.productImageUrl,
      productPrice: productPrice ?? this.productPrice,
      lastMessage: lastMessage ?? this.lastMessage,
      lastMessageSenderId: lastMessageSenderId ?? this.lastMessageSenderId,
      lastMessageAt: lastMessageAt ?? this.lastMessageAt,
      shopperUnreadCount: shopperUnreadCount ?? this.shopperUnreadCount,
      merchantUnreadCount: merchantUnreadCount ?? this.merchantUnreadCount,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'shopper_id': shopperId,
        'shopper_name': shopperName,
        'shopper_avatar_url': shopperAvatarUrl,
        'store_id': storeId,
        'store_name': storeName,
        'store_logo_url': storeLogoUrl,
        'merchant_user_id': merchantUserId,
        'merchant_name': merchantName,
        'merchant_avatar_url': merchantAvatarUrl,
        'product_id': productId,
        'product_name': productName,
        'product_image_url': productImageUrl,
        'product_price': productPrice,
        'last_message': lastMessage,
        'last_message_sender_id': lastMessageSenderId,
        'last_message_at': lastMessageAt.toUtc().toIso8601String(),
        'shopper_unread_count': shopperUnreadCount,
        'merchant_unread_count': merchantUnreadCount,
        'created_at': createdAt.toUtc().toIso8601String(),
      };

  static DateTime _readDateTime(dynamic raw) {
    if (raw is DateTime) return raw.toLocal();
    if (raw is String && raw.trim().isNotEmpty) {
      final parsed = DateTime.tryParse(raw.trim());
      if (parsed != null) return parsed.toLocal();
    }
    return DateTime.now();
  }

  static String? _readNullableText(Map<String, dynamic> json, String key) {
    final raw = json[key]?.toString().trim();
    return (raw != null && raw.isNotEmpty) ? raw : null;
  }

  static int _readInt(Map<String, dynamic> json, String key) {
    final raw = json[key];
    if (raw is num) return raw.toInt();
    if (raw is String) return int.tryParse(raw.trim()) ?? 0;
    return 0;
  }

  static double? _readDouble(Map<String, dynamic> json, String key) {
    final raw = json[key];
    if (raw is num) return raw.toDouble();
    if (raw is String) return double.tryParse(raw.trim());
    return null;
  }

  factory ChatConversation.fromJson(Map<String, dynamic> json) {
    final createdAt = _readDateTime(json['created_at']);
    final lastMessageAt = json['last_message_at'] != null
        ? _readDateTime(json['last_message_at'])
        : createdAt;

    return ChatConversation(
      id: (json['id'] ?? '').toString().trim(),
      shopperId: (json['shopper_id'] ?? '').toString().trim(),
      shopperName:
          _readNullableText(json, 'shopper_name') ?? 'MARKETFind Shopper',
      shopperAvatarUrl: _readNullableText(json, 'shopper_avatar_url'),
      storeId: (json['store_id'] ?? '').toString().trim(),
      storeName: _readNullableText(json, 'store_name') ?? 'Local Store',
      storeLogoUrl: _readNullableText(json, 'store_logo_url'),
      merchantUserId: _readNullableText(json, 'merchant_user_id'),
      merchantName: _readNullableText(json, 'merchant_name'),
      merchantAvatarUrl: _readNullableText(json, 'merchant_avatar_url'),
      productId: _readNullableText(json, 'product_id'),
      productName: _readNullableText(json, 'product_name'),
      productImageUrl: _readNullableText(json, 'product_image_url'),
      productPrice: _readDouble(json, 'product_price'),
      lastMessage: (json['last_message'] ?? '').toString().trim(),
      lastMessageSenderId: _readNullableText(json, 'last_message_sender_id'),
      lastMessageAt: lastMessageAt,
      shopperUnreadCount: _readInt(json, 'shopper_unread_count'),
      merchantUnreadCount: _readInt(json, 'merchant_unread_count'),
      createdAt: createdAt,
    );
  }
}

class ChatMessage {
  final String id;
  final String conversationId;
  final String senderId;
  final String senderRole;
  final String body;
  final bool isRead;
  final DateTime createdAt;

  const ChatMessage({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.senderRole,
    required this.body,
    this.isRead = false,
    required this.createdAt,
  });

  ChatMessage copyWith({
    bool? isRead,
  }) {
    return ChatMessage(
      id: id,
      conversationId: conversationId,
      senderId: senderId,
      senderRole: senderRole,
      body: body,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'conversation_id': conversationId,
        'sender_id': senderId,
        'sender_role': senderRole,
        'body': body,
        'is_read': isRead,
        'created_at': createdAt.toUtc().toIso8601String(),
      };

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    final createdRaw = json['created_at'];
    DateTime createdAt = DateTime.now();
    if (createdRaw is DateTime) {
      createdAt = createdRaw.toLocal();
    } else if (createdRaw is String && createdRaw.trim().isNotEmpty) {
      createdAt = DateTime.tryParse(createdRaw.trim())?.toLocal() ?? createdAt;
    }

    return ChatMessage(
      id: (json['id'] ?? '').toString().trim(),
      conversationId: (json['conversation_id'] ?? '').toString().trim(),
      senderId: (json['sender_id'] ?? '').toString().trim(),
      senderRole: (json['sender_role'] ?? 'shopper').toString().trim(),
      body: (json['body'] ?? '').toString(),
      isRead: json['is_read'] == true,
      createdAt: createdAt,
    );
  }
}

class ChatRoomLaunchArgs {
  final ChatConversation conversation;
  final bool isMerchant;

  const ChatRoomLaunchArgs({
    required this.conversation,
    required this.isMerchant,
  });
}
