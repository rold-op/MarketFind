import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

typedef DraftMap = Map<String, dynamic>;

class DraftStorageService {
  DraftStorageService._();

  static String _storageKey(String formKey) => 'draft_${formKey.trim()}';

  static Object? _sanitizeForJson(Object? value) {
    if (value == null || value is bool || value is num || value is String) {
      return value;
    }
    if (value is DateTime) {
      return value.toIso8601String();
    }
    if (value is List) {
      return value.map(_sanitizeForJson).toList();
    }
    if (value is Map) {
      return value.map(
        (key, val) => MapEntry(key.toString(), _sanitizeForJson(val)),
      );
    }
    return value.toString();
  }

  static Future<void> saveDraft(String formKey, DraftMap data) async {
    final cleanKey = formKey.trim();
    if (cleanKey.isEmpty) return;

    final prefs = await SharedPreferences.getInstance();
    final sanitized = _sanitizeForJson(data) as DraftMap;
    await prefs.setString(_storageKey(cleanKey), jsonEncode(sanitized));
  }

  static Future<DraftMap?> loadDraft(String formKey) async {
    final cleanKey = formKey.trim();
    if (cleanKey.isEmpty) return null;

    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey(cleanKey));
    if (raw == null || raw.isEmpty) return null;

    try {
      final decoded = jsonDecode(raw);
      if (decoded is DraftMap) {
        return decoded;
      }
      if (decoded is Map) {
        return decoded.map(
          (key, value) => MapEntry(key.toString(), value),
        );
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<void> clearDraft(String formKey) async {
    final cleanKey = formKey.trim();
    if (cleanKey.isEmpty) return;

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_storageKey(cleanKey));
  }
}
