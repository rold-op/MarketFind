import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/errors/app_exception.dart';
import '../../core/responsive/responsive_layout.dart';
import '../../core/theme/app_colors.dart';
import '../../providers/app_providers.dart';
import '../../util/auth_dialogs.dart';
import 'merchant_store_setup_screen.dart';

String _tr(String lang, String key) {
  const dict = {
    'en': {
      'profile': 'Profile',
      'merchant_badge': 'Merchant Account',
      'edit_profile': 'Edit Profile',
      'store_setup': 'Store Setup',
      'store_setup_sub': 'Location & Details',
      'language': 'Language',
      'appearance': 'Appearance',
      'change_password': 'Change Password',
      'sign_out': 'Sign Out',
      'light': 'Light',
      'dark': 'Dark',
      'system': 'System',
      'select_language': 'Select Language',
      'select_appearance': 'Select Appearance',
      'full_name': 'Full Name',
      'mobile_number': 'Mobile Number',
      'location': 'Location / Area',
      'save_changes': 'Save Changes',
      'camera': 'Take Photo (Camera)',
      'gallery': 'Choose from Gallery',
      'current_password': 'Current Password',
      'new_password': 'New Password',
      'confirm_password': 'Confirm New Password',
      'verify_and_update': 'Verify & Update Password',
    },
    'fil': {
      'profile': 'Profile',
      'merchant_badge': 'Account ng Merchant',
      'edit_profile': 'I-edit ang Profile',
      'store_setup': 'Setup ng Tindahan',
      'store_setup_sub': 'Lokasyon at Detalye',
      'language': 'Wika',
      'appearance': 'Tema ng App',
      'change_password': 'Palitan ang Password',
      'sign_out': 'Mag-sign Out',
      'light': 'Maliwanag',
      'dark': 'Madilim',
      'system': 'Sistema',
      'select_language': 'Pumili ng Wika',
      'select_appearance': 'Pumili ng Tema',
      'full_name': 'Buong Pangalan',
      'mobile_number': 'Numero ng Cellphone',
      'location': 'Lokasyon / Lugar',
      'save_changes': 'I-save ang Pagbabago',
      'camera': 'Kumuha ng Larawan (Camera)',
      'gallery': 'Pumili sa Gallery',
      'current_password': 'Kasalukuyang Password',
      'new_password': 'Bagong Password',
      'confirm_password': 'Kumpirmahin ang Bagong Password',
      'verify_and_update': 'I-verify at Palitan ang Password',
    },
    'ceb': {
      'profile': 'Profile',
      'merchant_badge': 'Account sa Merchant',
      'edit_profile': 'I-edit ang Profile',
      'store_setup': 'Setup sa Tindahan',
      'store_setup_sub': 'Lokasyon ug Detalye',
      'language': 'Pinulongan',
      'appearance': 'Tema sa App',
      'change_password': 'Ilisi ang Password',
      'sign_out': 'Mag-sign Out',
      'light': 'Hayag',
      'dark': 'Ngitngit',
      'system': 'Sistema',
      'select_language': 'Pilia ang Pinulongan',
      'select_appearance': 'Pilia ang Tema',
      'full_name': 'Tibuok Ngalan',
      'mobile_number': 'Numero sa Selpon',
      'location': 'Lokasyon / Lugar',
      'save_changes': 'I-save ang Kausaban',
      'camera': 'Pagkuha og Hulagway (Camera)',
      'gallery': 'Pilia sa Gallery',
      'current_password': 'Kasamtangang Password',
      'new_password': 'Bag-ong Password',
      'confirm_password': 'Kumpirmaha ang Bag-ong Password',
      'verify_and_update': 'I-verify ug Ilisi ang Password',
    },
  };
  return dict[lang]?[key] ?? dict['en']![key]!;
}

class MerchantProfileScreen extends ConsumerStatefulWidget {
  const MerchantProfileScreen({super.key});

  @override
  ConsumerState<MerchantProfileScreen> createState() =>
      _MerchantProfileScreenState();
}

class _MerchantProfileScreenState extends ConsumerState<MerchantProfileScreen> {
  String _languageDisplayName(String code) {
    switch (code) {
      case 'fil':
        return 'Filipino';
      case 'ceb':
        return 'Cebuano';
      default:
        return 'English';
    }
  }

  String _themeDisplayName(ThemeMode mode, String lang) {
    switch (mode) {
      case ThemeMode.dark:
        return _tr(lang, 'dark');
      case ThemeMode.system:
        return _tr(lang, 'system');
      case ThemeMode.light:
        return _tr(lang, 'light');
    }
  }

  Future<void> _openEditProfileSheet(User user, String lang) async {
    final updated = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => _EditProfileSheet(user: user, lang: lang),
    );

    if (updated == true && mounted) {
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Profile updated!'),
          backgroundColor: AppColors.inStockGreen,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _openChangePasswordSheet(User user, String lang) async {
    final updated = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => _ChangePasswordSheet(user: user, lang: lang),
    );

    if (updated == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Password verified and updated successfully!'),
          backgroundColor: AppColors.inStockGreen,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _openLanguagePicker(String currentLang) {
    const options = [
      ('en', 'English'),
      ('fil', 'Filipino'),
      ('ceb', 'Cebuano'),
    ];
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 14),
            Text(
              _tr(currentLang, 'select_language'),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            ...options.map(
              (item) => ListTile(
                title: Text(item.$2),
                trailing: item.$1 == currentLang
                    ? const Icon(
                        Icons.check_circle_rounded,
                        color: AppColors.primaryMaroon,
                      )
                    : null,
                onTap: () {
                  ref.read(appLanguageProvider.notifier).state = item.$1;
                  Navigator.of(ctx).pop();
                },
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  void _openAppearancePicker(ThemeMode currentMode, String lang) {
    final options = [
      (ThemeMode.light, _tr(lang, 'light'), Icons.light_mode_outlined),
      (ThemeMode.dark, _tr(lang, 'dark'), Icons.dark_mode_outlined),
      (
        ThemeMode.system,
        _tr(lang, 'system'),
        Icons.settings_brightness_outlined
      ),
    ];
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 14),
            Text(
              _tr(lang, 'select_appearance'),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            ...options.map(
              (item) => ListTile(
                leading: Icon(item.$3),
                title: Text(item.$2),
                trailing: item.$1 == currentMode
                    ? const Icon(
                        Icons.check_circle_rounded,
                        color: AppColors.primaryMaroon,
                      )
                    : null,
                onTap: () {
                  ref.read(themeModeProvider.notifier).state = item.$1;
                  Navigator.of(ctx).pop();
                },
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(supabaseClientProvider).auth.currentUser;
    final lang = ref.watch(appLanguageProvider);
    final themeMode = ref.watch(themeModeProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final cardColor = isDark ? const Color(0xFF1C1A21) : AppColors.pureWhite;
    final bgColor = isDark ? const Color(0xFF111014) : const Color(0xFFF7F7F9);
    final primaryText = isDark ? const Color(0xFFF4F1F6) : AppColors.darkNavy;

    final meta = user?.userMetadata ?? {};
    final fullName = (meta['full_name'] as String?)?.trim().isNotEmpty == true
        ? meta['full_name'] as String
        : 'MARKETFind Merchant';
    final email = user?.email ?? 'No email available';
    final location = (meta['location'] as String?)?.trim().isNotEmpty == true
        ? meta['location'] as String
        : 'Marawi City, PH';
    final avatarUrl = meta['avatar_url'] as String?;

    final initials = fullName
        .split(' ')
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part[0].toUpperCase())
        .join();

    return Scaffold(
      backgroundColor: bgColor,
      body: Stack(
        children: [
          Container(
            height: 260,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: [
                  isDark
                      ? AppColors.primaryMaroon.withValues(alpha: 0.35)
                      : AppColors.lightPinkBlush.withValues(alpha: 0.9),
                  bgColor,
                ],
              ),
            ),
          ),
          SafeArea(
            child: ResponsiveContentContainer(
              maxWidth: 760,
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  ResponsiveInfo.of(context).horizontalPadding,
                  14,
                  ResponsiveInfo.of(context).horizontalPadding,
                  32,
                ),
              children: [
                Text(
                  _tr(lang, 'profile'),
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                    color: primaryText,
                  ),
                ),
                const SizedBox(height: 16),

                // Main Centered Profile Card
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 24,
                  ),
                  decoration: BoxDecoration(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(26),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black
                            .withValues(alpha: isDark ? 0.25 : 0.05),
                        blurRadius: 24,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      CircleAvatar(
                        radius: 40,
                        backgroundColor: AppColors.lightPinkBlush,
                        backgroundImage:
                            (avatarUrl != null && avatarUrl.isNotEmpty)
                                ? NetworkImage(avatarUrl)
                                : null,
                        child: (avatarUrl == null || avatarUrl.isEmpty)
                            ? Text(
                                initials.isEmpty ? 'M' : initials,
                                style: const TextStyle(
                                  fontSize: 26,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.primaryMaroon,
                                ),
                              )
                            : null,
                      ),
                      const SizedBox(height: 14),
                      Text(
                        fullName,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: primaryText,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        email,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.mutedSlate,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            _tr(lang, 'merchant_badge'),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.mutedSlate,
                            ),
                          ),
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 6),
                            child: Text(
                              '•',
                              style: TextStyle(color: AppColors.mutedSlate),
                            ),
                          ),
                          const Icon(
                            Icons.location_on_rounded,
                            size: 14,
                            color: AppColors.primaryMaroon,
                          ),
                          const SizedBox(width: 2),
                          Flexible(
                            child: Text(
                              location,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.mutedSlate,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      ElevatedButton.icon(
                        onPressed: user == null
                            ? null
                            : () => _openEditProfileSheet(user, lang),
                        icon: const Icon(Icons.edit_outlined, size: 16),
                        label: Text(
                          _tr(lang, 'edit_profile'),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primaryMaroon,
                          foregroundColor: AppColors.pureWhite,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 26,
                            vertical: 12,
                          ),
                          shape: const StadiumBorder(),
                          elevation: 0,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // Store Management Group
                _MerchantSettingsCardGroup(
                  cardColor: cardColor,
                  isDark: isDark,
                  items: [
                    _MerchantSettingsTile(
                      icon: Icons.storefront_outlined,
                      title: _tr(lang, 'store_setup'),
                      trailingText: _tr(lang, 'store_setup_sub'),
                      textColor: primaryText,
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const MerchantStoreSetupScreen(),
                          ),
                        );
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Preferences Group
                _MerchantSettingsCardGroup(
                  cardColor: cardColor,
                  isDark: isDark,
                  items: [
                    _MerchantSettingsTile(
                      icon: Icons.translate_rounded,
                      title: _tr(lang, 'language'),
                      trailingText: _languageDisplayName(lang),
                      textColor: primaryText,
                      onTap: () => _openLanguagePicker(lang),
                    ),
                    _MerchantSettingsTile(
                      icon: Icons.palette_outlined,
                      title: _tr(lang, 'appearance'),
                      trailingText: _themeDisplayName(themeMode, lang),
                      textColor: primaryText,
                      onTap: () => _openAppearancePicker(themeMode, lang),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Account Group
                _MerchantSettingsCardGroup(
                  cardColor: cardColor,
                  isDark: isDark,
                  items: [
                    _MerchantSettingsTile(
                      icon: Icons.lock_outline_rounded,
                      title: _tr(lang, 'change_password'),
                      textColor: primaryText,
                      onTap: user == null
                          ? () {}
                          : () => _openChangePasswordSheet(user, lang),
                    ),
                    _MerchantSettingsTile(
                      icon: Icons.logout_rounded,
                      title: _tr(lang, 'sign_out'),
                      textColor: primaryText,
                      isDestructive: true,
                      onTap: () => confirmAndSignOut(context, ref),
                    ),
                  ],
                ),
              ],
            ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EditProfileSheet extends ConsumerStatefulWidget {
  final User user;
  final String lang;

  const _EditProfileSheet({required this.user, required this.lang});

  @override
  ConsumerState<_EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends ConsumerState<_EditProfileSheet> {
  static const int _maxAvatarBytes = 5 * 1024 * 1024; // 5 MB

  final _picker = ImagePicker();
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _locationCtrl;

  String? _currentAvatarUrl;
  Uint8List? _pickedBytes;
  String? _pickedExt;
  bool _saving = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    final meta = widget.user.userMetadata ?? {};
    _nameCtrl = TextEditingController(
      text: (meta['full_name'] as String?) ?? '',
    );
    _phoneCtrl = TextEditingController(
      text: (meta['phone'] as String?) ?? '',
    );
    _locationCtrl = TextEditingController(
      text: (meta['location'] as String?) ?? 'Marawi City, PH',
    );
    _currentAvatarUrl = meta['avatar_url'] as String?;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _locationCtrl.dispose();
    super.dispose();
  }

  String _mimeTypeForExtension(String ext) {
    switch (ext) {
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      case 'gif':
        return 'image/gif';
      default:
        return 'image/jpeg';
    }
  }

  Future<void> _pickAvatar() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            ListTile(
              leading: const Icon(
                Icons.camera_alt_outlined,
                color: AppColors.primaryMaroon,
              ),
              title: Text(_tr(widget.lang, 'camera')),
              onTap: () => Navigator.of(ctx).pop(ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(
                Icons.photo_library_outlined,
                color: AppColors.primaryMaroon,
              ),
              title: Text(_tr(widget.lang, 'gallery')),
              onTap: () => Navigator.of(ctx).pop(ImageSource.gallery),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );

    if (source == null || !mounted) return;

    try {
      final file = await _picker.pickImage(
        source: source,
        maxWidth: 800,
        imageQuality: 80,
      );
      if (file == null || !mounted) return;

      final bytes = await file.readAsBytes();
      if (!mounted) return;

      if (bytes.length > _maxAvatarBytes) {
        setState(() {
          _errorText = 'Image is too large. Please choose a photo under 5 MB.';
        });
        return;
      }

      final rawExt = file.name.contains('.')
          ? file.name.split('.').last.toLowerCase()
          : 'jpg';
      final ext = ['jpg', 'jpeg', 'png', 'webp', 'gif'].contains(rawExt)
          ? rawExt
          : 'jpg';

      setState(() {
        _pickedBytes = bytes;
        _pickedExt = ext;
        _errorText = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorText = 'Could not select photo. Please check permissions.';
      });
    }
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _errorText = null;
    });

    final client = ref.read(supabaseClientProvider);
    final meta = widget.user.userMetadata ?? {};
    String? uploadedPath;

    try {
      String? avatarUrl = _currentAvatarUrl;

      if (_pickedBytes != null) {
        final ext = _pickedExt ?? 'jpg';
        uploadedPath =
            '${widget.user.id}/avatar_${DateTime.now().millisecondsSinceEpoch}.$ext';

        await client.storage.from('avatars').uploadBinary(
              uploadedPath,
              _pickedBytes!,
              fileOptions: FileOptions(
                upsert: true,
                contentType: _mimeTypeForExtension(ext),
              ),
            );
        avatarUrl = client.storage.from('avatars').getPublicUrl(uploadedPath);
      }

      final newName = _nameCtrl.text.trim();
      final newPhone = _phoneCtrl.text.trim();
      final newLocation = _locationCtrl.text.trim();

      await client.auth.updateUser(
        UserAttributes(
          data: {
            ...meta,
            'full_name': newName,
            'phone': newPhone,
            'location': newLocation,
            if (avatarUrl != null) 'avatar_url': avatarUrl,
          },
        ),
      );

      await client.from('profiles').update({
        'full_name': newName,
        'phone': newPhone,
      }).eq('id', widget.user.id);

      await client.from('merchants').update({
        'owner_full_name': newName,
        'contact_phone': newPhone,
      }).eq('user_id', widget.user.id);

      ref.invalidate(currentProfileProvider);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (uploadedPath != null) {
        try {
          await client.storage.from('avatars').remove([uploadedPath]);
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        _saving = false;
        _errorText = AppException.fromError(e).userMessage;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        20,
        24,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.lightGrey,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                _tr(widget.lang, 'edit_profile'),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 18),
              if (_errorText != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: AppColors.outOfStockBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    _errorText!,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.outOfStockRed,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
              Center(
                child: GestureDetector(
                  onTap: _saving ? null : _pickAvatar,
                  child: Stack(
                    alignment: Alignment.bottomRight,
                    children: [
                      CircleAvatar(
                        radius: 44,
                        backgroundColor: AppColors.lightPinkBlush,
                        backgroundImage: _pickedBytes != null
                            ? MemoryImage(_pickedBytes!)
                            : (_currentAvatarUrl != null &&
                                    _currentAvatarUrl!.isNotEmpty
                                ? NetworkImage(_currentAvatarUrl!)
                                    as ImageProvider
                                : null),
                        child: (_pickedBytes == null &&
                                (_currentAvatarUrl == null ||
                                    _currentAvatarUrl!.isEmpty))
                            ? const Icon(
                                Icons.storefront_rounded,
                                size: 38,
                                color: AppColors.primaryMaroon,
                              )
                            : null,
                      ),
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: const BoxDecoration(
                          color: AppColors.primaryMaroon,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.camera_alt_rounded,
                          size: 16,
                          color: AppColors.pureWhite,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _nameCtrl,
                textInputAction: TextInputAction.next,
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Full name is required'
                    : null,
                decoration: InputDecoration(
                  labelText: _tr(widget.lang, 'full_name'),
                  prefixIcon: const Icon(Icons.person_outline_rounded),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phoneCtrl,
                textInputAction: TextInputAction.next,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: _tr(widget.lang, 'mobile_number'),
                  hintText: '0917 123 4567',
                  prefixIcon: const Icon(Icons.phone_iphone_rounded),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _locationCtrl,
                decoration: InputDecoration(
                  labelText: _tr(widget.lang, 'location'),
                  hintText: 'Marawi City, PH',
                  prefixIcon: const Icon(Icons.location_on_outlined),
                ),
              ),
              const SizedBox(height: 22),
              ElevatedButton(
                onPressed: _saving ? null : _saveProfile,
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size.fromHeight(50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: _saving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.pureWhite,
                        ),
                      )
                    : Text(_tr(widget.lang, 'save_changes')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChangePasswordSheet extends ConsumerStatefulWidget {
  final User user;
  final String lang;

  const _ChangePasswordSheet({required this.user, required this.lang});

  @override
  ConsumerState<_ChangePasswordSheet> createState() =>
      _ChangePasswordSheetState();
}

class _ChangePasswordSheetState extends ConsumerState<_ChangePasswordSheet> {
  final _formKey = GlobalKey<FormState>();
  final _currentPwdCtrl = TextEditingController();
  final _newPwdCtrl = TextEditingController();
  final _confirmPwdCtrl = TextEditingController();

  bool _saving = false;
  bool _obscure = true;
  String? _errorText;

  @override
  void dispose() {
    _currentPwdCtrl.dispose();
    _newPwdCtrl.dispose();
    _confirmPwdCtrl.dispose();
    super.dispose();
  }

  Future<void> _updatePassword() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _errorText = null;
    });

    try {
      final client = ref.read(supabaseClientProvider);
      final email = widget.user.email;
      if (email == null) {
        throw const AuthException('No email linked to this account.');
      }

      await client.auth.signInWithPassword(
        email: email,
        password: _currentPwdCtrl.text,
      );

      await client.auth.updateUser(
        UserAttributes(password: _newPwdCtrl.text),
      );

      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _errorText = e.message.toLowerCase().contains('invalid login')
            ? 'Current password is incorrect.'
            : e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _errorText = AppException.fromError(e).userMessage;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        20,
        24,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.lightGrey,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                _tr(widget.lang, 'change_password'),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'For your security, please verify your current password before setting a new one.',
                style: TextStyle(
                  fontSize: 12.5,
                  color: AppColors.mutedSlate,
                ),
              ),
              const SizedBox(height: 16),
              if (_errorText != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.outOfStockBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    _errorText!,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.outOfStockRed,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              TextFormField(
                controller: _currentPwdCtrl,
                textInputAction: TextInputAction.next,
                obscureText: _obscure,
                validator: (v) => (v == null || v.isEmpty)
                    ? 'Current password is required'
                    : null,
                decoration: InputDecoration(
                  labelText: _tr(widget.lang, 'current_password'),
                  prefixIcon: const Icon(Icons.verified_user_outlined),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _newPwdCtrl,
                textInputAction: TextInputAction.next,
                obscureText: _obscure,
                validator: (v) {
                  if (v == null || v.length < 8) {
                    return 'Use at least 8 characters';
                  }
                  if (!RegExp(r'[A-Z]').hasMatch(v) ||
                      !RegExp(r'[0-9]').hasMatch(v)) {
                    return 'Include at least 1 uppercase letter & 1 number';
                  }
                  if (v == _currentPwdCtrl.text) {
                    return 'New password must be different from current';
                  }
                  return null;
                },
                decoration: InputDecoration(
                  labelText: _tr(widget.lang, 'new_password'),
                  prefixIcon: const Icon(Icons.lock_outline_rounded),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscure
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _confirmPwdCtrl,
                obscureText: _obscure,
                validator: (v) =>
                    v != _newPwdCtrl.text ? 'Passwords do not match' : null,
                decoration: InputDecoration(
                  labelText: _tr(widget.lang, 'confirm_password'),
                  prefixIcon: const Icon(Icons.lock_reset_rounded),
                ),
              ),
              const SizedBox(height: 22),
              ElevatedButton(
                onPressed: _saving ? null : _updatePassword,
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size.fromHeight(50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: _saving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.pureWhite,
                        ),
                      )
                    : Text(_tr(widget.lang, 'verify_and_update')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MerchantSettingsCardGroup extends StatelessWidget {
  final List<_MerchantSettingsTile> items;
  final Color cardColor;
  final bool isDark;

  const _MerchantSettingsCardGroup({
    required this.items,
    required this.cardColor,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: List.generate(items.length, (i) {
            return Column(
              children: [
                items[i],
                if (i < items.length - 1)
                  Divider(
                    height: 1,
                    indent: 56,
                    endIndent: 18,
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.08)
                        : const Color(0xFFF0F1F4),
                  ),
              ],
            );
          }),
        ),
      ),
    );
  }
}

class _MerchantSettingsTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? trailingText;
  final Color textColor;
  final bool isDestructive;
  final VoidCallback onTap;

  const _MerchantSettingsTile({
    required this.icon,
    required this.title,
    required this.textColor,
    required this.onTap,
    this.trailingText,
    this.isDestructive = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = isDestructive ? AppColors.outOfStockRed : textColor;
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
      leading: Icon(icon, size: 22, color: color),
      title: Text(
        title,
        style: TextStyle(
          fontSize: 14.5,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (trailingText != null) ...[
            Text(
              trailingText!,
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.mutedSlate,
              ),
            ),
            const SizedBox(width: 6),
          ],
          Icon(
            Icons.chevron_right_rounded,
            size: 20,
            color:
                isDestructive ? AppColors.outOfStockRed : AppColors.mutedSlate,
          ),
        ],
      ),
    );
  }
}
