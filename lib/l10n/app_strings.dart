import 'package:material_ui/material_ui.dart';

/// Supported language metadata for the in-app language switcher.
class AppLanguageOption {
  final String code;
  final String label;
  final String nativeSubtitle;

  const AppLanguageOption({
    required this.code,
    required this.label,
    required this.nativeSubtitle,
  });
}

/// Centralized multi-language string catalog for MARKETFind:
/// - `en`: English (default fallback)
/// - `fil`: Filipino (natively supported by Flutter/OS delegates)
/// - `ceb`: Cebuano / Bisaya (custom delegate fallback)
/// - `mrw`: Maranao / Basa a Mëranaw (custom delegate fallback)
///
/// Domain-specific entries marked with `// [TODO_FIL]`, `// [TODO_CEB]`, or
/// `// [TODO_MRW]` are flagged for native speaker review.
class AppStrings {
  final String languageCode;

  const AppStrings._(this.languageCode);

  static const Set<String> supportedLanguageCodes = {'en', 'fil', 'ceb', 'mrw'};

  static const List<AppLanguageOption> supportedLanguages = [
    AppLanguageOption(
      code: 'en',
      label: 'English',
      nativeSubtitle: 'Default',
    ),
    AppLanguageOption(
      code: 'fil',
      label: 'Filipino',
      nativeSubtitle: 'Wikang Filipino',
    ),
    AppLanguageOption(
      code: 'ceb',
      label: 'Cebuano (Bisaya)',
      nativeSubtitle: 'Binisaya / Sinugboanon',
    ),
    AppLanguageOption(
      code: 'mrw',
      label: 'Mëranaw (Maranao)',
      nativeSubtitle: 'Basa a Mëranaw',
    ),
  ];

  static String normalizeCode(String? code) {
    final normalized = (code ?? '').trim().toLowerCase();
    return supportedLanguageCodes.contains(normalized) ? normalized : 'en';
  }

  static String languageDisplayName(String code) {
    return switch (normalizeCode(code)) {
      'fil' => 'Filipino',
      'ceb' => 'Cebuano (Bisaya)',
      'mrw' => 'Mëranaw (Maranao)',
      _ => 'English',
    };
  }

  static AppStrings of(BuildContext context) {
    final locale = Localizations.maybeLocaleOf(context);
    return AppStrings._(normalizeCode(locale?.languageCode));
  }

  static AppStrings forCode(String languageCode) {
    return AppStrings._(normalizeCode(languageCode));
  }

  static String tr(String languageCode, String key) {
    final code = normalizeCode(languageCode);
    return _translations[code]?[key] ?? _translations['en']?[key] ?? key;
  }

  String get(String key) => tr(languageCode, key);

  // Core seed keys
  String get appLanguage => get('app_language');
  String get home => get('home');
  String get search => get('search');
  String get profile => get('profile');
  String get settings => get('settings');
  String get login => get('login');
  String get logout => get('logout');
  String get save => get('save');
  String get cancel => get('cancel');
  String get confirm => get('confirm');
  String get loading => get('loading');
  String get errorGeneric => get('error_generic');

  static const Map<String, Map<String, String>> _translations = {
    'en': {
      // Core seed keys
      'app_language': 'Language',
      'home': 'Home',
      'search': 'Search',
      'profile': 'Profile',
      'settings': 'Settings',
      'login': 'Log In',
      'logout': 'Log Out',
      'save': 'Save',
      'cancel': 'Cancel',
      'confirm': 'Confirm',
      'loading': 'Loading...',
      'error_generic': 'Something went wrong',

      // Navigation & Shells
      'stores': 'Stores',
      'account': 'Account',
      'dashboard': 'Dashboard',
      'inventory': 'Inventory',

      // Home & Discovery
      'discover': 'Discover',
      'search_placeholder': 'Search for brands, items, stores...',
      'search_items_placeholder': 'Search for brands, items...',
      'all_items': 'All Items',
      'compare_deals': 'Compare Deals',
      'category': 'Category',
      'see_all': 'See all',
      'trending_now': 'Trending Now',
      'shop_now': 'Shop Now',
      'all': 'All',
      'nearby_stores': 'Nearby Stores',
      'search_store_placeholder': 'Search store name or area...',
      'retry': 'Retry',
      'try_again': 'Try Again',

      // Profile & Settings
      'verified_shopper': 'Verified Shopper',
      'merchant_badge': 'Merchant Account',
      'edit_profile': 'Edit Profile',
      'store_setup': 'Store Setup',
      'store_setup_sub': 'Location & Details',
      'language': 'Language',
      'appearance': 'Appearance',
      'change_password': 'Change Password',
      'sign_out': 'Sign Out',
      'sign_out_title': 'Sign out?',
      'sign_out_prompt': 'Ready to sign out?',
      'light': 'Light',
      'dark': 'Dark',
      'system': 'System',
      'select_language': 'Select Language',
      'select_appearance': 'Select Appearance',
      'full_name': 'Full Name',
      'mobile_number': 'Mobile Number',
      'location': 'Location',
      'province': 'Province',
      'city': 'City / Municipality',
      'barangay': 'Barangay',
      'zip_code': 'ZIP Code',
      'save_changes': 'Save Changes',
      'camera': 'Take Photo (Camera)',
      'gallery': 'Choose from Gallery',
      'current_password': 'Current Password',
      'new_password': 'New Password',
      'confirm_password': 'Confirm New Password',
      'verify_and_update': 'Verify & Update Password',

      // Auth
      'sign_in': 'Sign In',
      'forgot_password': 'Forgot Password?',
      'email_address': 'Email Address',
      'password': 'Password',
    },
    'fil': {
      // Core seed keys
      'app_language': 'Wika',
      'home': 'Tahanan',
      'search': 'Maghanap',
      'profile': 'Profile',
      'settings': 'Mga Setting',
      'login': 'Mag-log In',
      'logout': 'Mag-log Out',
      'save': 'I-save',
      'cancel': 'Kanselahin',
      'confirm': 'Kumpirmahin',
      'loading': 'Naglo-load...',
      'error_generic': 'May nangyaring mali',

      // Navigation & Shells
      'stores': 'Mga Tindahan', // [TODO_FIL]
      'account': 'Account', // [TODO_FIL]
      'dashboard': 'Dashboard', // [TODO_FIL]
      'inventory': 'Imbentaryo', // [TODO_FIL]

      // Home & Discovery
      'discover': 'Tuklasin', // [TODO_FIL]
      'search_placeholder': 'Maghanap ng brand, produkto, tindahan...', // [TODO_FIL]
      'search_items_placeholder': 'Maghanap ng brand, produkto...', // [TODO_FIL]
      'all_items': 'Lahat ng Item', // [TODO_FIL]
      'compare_deals': 'Ihambing ang Presyo', // [TODO_FIL]
      'category': 'Kategorya', // [TODO_FIL]
      'see_all': 'Tingnan lahat', // [TODO_FIL]
      'trending_now': 'Patok Ngayon', // [TODO_FIL]
      'shop_now': 'Mamili Ngayon', // [TODO_FIL]
      'all': 'Lahat', // [TODO_FIL]
      'nearby_stores': 'Malapit na Tindahan', // [TODO_FIL]
      'search_store_placeholder': 'Maghanap ng pangalan ng tindahan o lugar...', // [TODO_FIL]
      'retry': 'Subukan Ulit', // [TODO_FIL]
      'try_again': 'Subukan Muli', // [TODO_FIL]

      // Profile & Settings
      'verified_shopper': 'Beripikadong Mamimili', // [TODO_FIL]
      'merchant_badge': 'Account ng Merchant', // [TODO_FIL]
      'edit_profile': 'I-edit ang Profile', // [TODO_FIL]
      'store_setup': 'Setup ng Tindahan', // [TODO_FIL]
      'store_setup_sub': 'Lokasyon at Detalye', // [TODO_FIL]
      'language': 'Wika',
      'appearance': 'Tema ng App', // [TODO_FIL]
      'change_password': 'Palitan ang Password', // [TODO_FIL]
      'sign_out': 'Mag-log Out',
      'sign_out_title': 'Mag-log Out?',
      'sign_out_prompt': 'Handa ka na bang mag-sign out?', // [TODO_FIL]
      'light': 'Maliwanag', // [TODO_FIL]
      'dark': 'Madilim', // [TODO_FIL]
      'system': 'Sistema', // [TODO_FIL]
      'select_language': 'Pumili ng Wika', // [TODO_FIL]
      'select_appearance': 'Pumili ng Tema', // [TODO_FIL]
      'full_name': 'Buong Pangalan', // [TODO_FIL]
      'mobile_number': 'Numero ng Cellphone', // [TODO_FIL]
      'location': 'Lokasyon', // [TODO_FIL]
      'province': 'Probinsya', // [TODO_FIL]
      'city': 'Lungsod / Bayan', // [TODO_FIL]
      'barangay': 'Barangay', // [TODO_FIL]
      'zip_code': 'ZIP Code', // [TODO_FIL]
      'save_changes': 'I-save ang Pagbabago', // [TODO_FIL]
      'camera': 'Kumuha ng Larawan (Camera)', // [TODO_FIL]
      'gallery': 'Pumili sa Gallery', // [TODO_FIL]
      'current_password': 'Kasalukuyang Password', // [TODO_FIL]
      'new_password': 'Bagong Password', // [TODO_FIL]
      'confirm_password': 'Kumpirmahin ang Bagong Password', // [TODO_FIL]
      'verify_and_update': 'I-verify at Palitan ang Password', // [TODO_FIL]

      // Auth
      'sign_in': 'Mag-log In',
      'forgot_password': 'Nakalimutan ang Password?', // [TODO_FIL]
      'email_address': 'Email Address', // [TODO_FIL]
      'password': 'Password',
    },
    'ceb': {
      // Core seed keys
      'app_language': 'Pinulongan',
      'home': 'Balay / Home',
      'search': 'Pangita',
      'profile': 'Profile',
      'settings': 'Mga Setting',
      'login': 'Sulod',
      'logout': 'Gawas',
      'save': 'Tipigi',
      'cancel': 'Kanselahon',
      'confirm': 'Kumpirmahon',
      'loading': 'Nag-load...',
      'error_generic': 'Adunay nahitabong sayop',

      // Navigation & Shells
      'stores': 'Mga Tindahan', // [TODO_CEB]
      'account': 'Account', // [TODO_CEB]
      'dashboard': 'Dashboard', // [TODO_CEB]
      'inventory': 'Imbentaryo', // [TODO_CEB]

      // Home & Discovery
      'discover': 'Diskubre', // [TODO_CEB]
      'search_placeholder': 'Pangita og brand, palaliton, tindahan...', // [TODO_CEB]
      'search_items_placeholder': 'Pangita og brand, palaliton...', // [TODO_CEB]
      'all_items': 'Tanang Item', // [TODO_CEB]
      'compare_deals': 'Itandi ang Presyo', // [TODO_CEB]
      'category': 'Kategorya', // [TODO_CEB]
      'see_all': 'Tan-awa tanan', // [TODO_CEB]
      'trending_now': 'Sikat Karon', // [TODO_CEB]
      'shop_now': 'Palit Karon', // [TODO_CEB]
      'all': 'Tanan', // [TODO_CEB]
      'nearby_stores': 'Duol nga Tindahan', // [TODO_CEB]
      'search_store_placeholder': 'Pangita og ngalan sa tindahan o lugar...', // [TODO_CEB]
      'retry': 'Sulayi Usab', // [TODO_CEB]
      'try_again': 'Sulayi Pag-usab', // [TODO_CEB]

      // Profile & Settings
      'verified_shopper': 'Beripikadong Mamalitay', // [TODO_CEB]
      'merchant_badge': 'Account sa Merchant', // [TODO_CEB]
      'edit_profile': 'I-edit ang Profile', // [TODO_CEB]
      'store_setup': 'Setup sa Tindahan', // [TODO_CEB]
      'store_setup_sub': 'Lokasyon ug Detalye', // [TODO_CEB]
      'language': 'Pinulongan',
      'appearance': 'Tema sa App', // [TODO_CEB]
      'change_password': 'Ilisi ang Password', // [TODO_CEB]
      'sign_out': 'Gawas',
      'sign_out_title': 'Gawas?',
      'sign_out_prompt': 'Andam na ka mogawas?', // [TODO_CEB]
      'light': 'Hayag', // [TODO_CEB]
      'dark': 'Ngitngit', // [TODO_CEB]
      'system': 'Sistema', // [TODO_CEB]
      'select_language': 'Pilia ang Pinulongan', // [TODO_CEB]
      'select_appearance': 'Pilia ang Tema', // [TODO_CEB]
      'full_name': 'Tibuok Ngalan', // [TODO_CEB]
      'mobile_number': 'Numero sa Selpon', // [TODO_CEB]
      'location': 'Lokasyon', // [TODO_CEB]
      'province': 'Probinsya', // [TODO_CEB]
      'city': 'Dakbayan / Lungsod', // [TODO_CEB]
      'barangay': 'Barangay', // [TODO_CEB]
      'zip_code': 'ZIP Code', // [TODO_CEB]
      'save_changes': 'Tipigi ang Kausaban', // [TODO_CEB]
      'camera': 'Pagkuha og Hulagway (Camera)', // [TODO_CEB]
      'gallery': 'Pilia sa Gallery', // [TODO_CEB]
      'current_password': 'Kasamtangang Password', // [TODO_CEB]
      'new_password': 'Bag-ong Password', // [TODO_CEB]
      'confirm_password': 'Kumpirmaha ang Bag-ong Password', // [TODO_CEB]
      'verify_and_update': 'I-verify ug Ilisi ang Password', // [TODO_CEB]

      // Auth
      'sign_in': 'Sulod',
      'forgot_password': 'Nakalimtan ang Password?', // [TODO_CEB]
      'email_address': 'Email Address', // [TODO_CEB]
      'password': 'Password',
    },
    'mrw': {
      // Core seed keys
      'app_language': 'Basa',
      'home': 'Walay',
      'search': 'Mbanog',
      'profile': 'Profil',
      'settings': 'Atoran',
      'login': 'Sold',
      'logout': 'Liyo',
      'save': 'Simpan',
      'cancel': 'Batal',
      'confirm': 'Tangkëd',
      'loading': 'Pënggola...',
      'error_generic': 'Adën a miyasagad a ribat',

      // Navigation & Shells
      'stores': 'Mga Tinda', // [TODO_MRW]
      'account': 'Profil',
      'dashboard': 'Dashboard', // [TODO_MRW]
      'inventory': 'Imbentaryo', // [TODO_MRW]

      // Home & Discovery
      'discover': 'Mbanog', // [TODO_MRW]
      'search_placeholder': 'Mbanog sa mga barangan, tinda...', // [TODO_MRW]
      'search_items_placeholder': 'Mbanog sa mga barangan...', // [TODO_MRW]
      'all_items': 'Langon', // [TODO_MRW]
      'compare_deals': 'Pëmbidingën so Arga', // [TODO_MRW]
      'category': 'Kategoriya', // [TODO_MRW]
      'see_all': 'Ilaya Langon', // [TODO_MRW]
      'trending_now': 'Mabantog Imanto', // [TODO_MRW]
      'shop_now': 'Pëmasa Imanto', // [TODO_MRW]
      'all': 'Langon', // [TODO_MRW]
      'nearby_stores': 'Mga Tinda sa Marani', // [TODO_MRW]
      'search_store_placeholder': 'Mbanog sa ngaran o tinda...', // [TODO_MRW]
      'retry': 'Kasoyan', // [TODO_MRW]
      'try_again': 'Kasoyan Pharoman', // [TODO_MRW]

      // Profile & Settings
      'verified_shopper': 'Tiyangkëd a Pëmamasa', // [TODO_MRW]
      'merchant_badge': 'Account o Padagang', // [TODO_MRW]
      'edit_profile': 'Sambiin so Profil', // [TODO_MRW]
      'store_setup': 'Atoran o Tinda', // [TODO_MRW]
      'store_setup_sub': 'Darpa ago Detalye', // [TODO_MRW]
      'language': 'Basa',
      'appearance': 'Bontal o App', // [TODO_MRW]
      'change_password': 'Sambiin so Password', // [TODO_MRW]
      'sign_out': 'Liyo',
      'sign_out_title': 'Liyo?',
      'sign_out_prompt': 'Pënggola ka liliyo?', // [TODO_MRW]
      'light': 'Maliwanag', // [TODO_MRW]
      'dark': 'Malibëtëng', // [TODO_MRW]
      'system': 'Sistema', // [TODO_MRW]
      'select_language': 'Pili sa Basa', // [TODO_MRW]
      'select_appearance': 'Pili sa Bontal', // [TODO_MRW]
      'full_name': 'Taman a Ngaran', // [TODO_MRW]
      'mobile_number': 'Numero sa Selpon', // [TODO_MRW]
      'location': 'Darpa', // [TODO_MRW]
      'province': 'Probinsya', // [TODO_MRW]
      'city': 'Ingëd / Siyudad', // [TODO_MRW]
      'barangay': 'Barangay', // [TODO_MRW]
      'zip_code': 'ZIP Code', // [TODO_MRW]
      'save_changes': 'Simpan',
      'camera': 'Kowa sa Litratu (Camera)', // [TODO_MRW]
      'gallery': 'Pili sa Gallery', // [TODO_MRW]
      'current_password': 'Imanto a Password', // [TODO_MRW]
      'new_password': 'Bago a Password', // [TODO_MRW]
      'confirm_password': 'Tangkëda so Bago a Password', // [TODO_MRW]
      'verify_and_update': 'Tangkëd ago Simpan', // [TODO_MRW]

      // Auth
      'sign_in': 'Sold',
      'forgot_password': 'Miyalipatan so Password?', // [TODO_MRW]
      'email_address': 'Email Address', // [TODO_MRW]
      'password': 'Password', // [TODO_MRW]
    },
  };
}
