import 'dart:convert';
import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/errors/app_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../providers/app_providers.dart';
import '../../widgets/app_loader.dart';
import '../../widgets/app_pull_to_refresh.dart';
import '../../widgets/app_snack_bar.dart';
import '../../widgets/app_icon.dart';

typedef _StoreMap = Map<String, dynamic>;

class _PsgcItem {
  final String code;
  final String name;
  const _PsgcItem({required this.code, required this.name});
}

class _PickedAddress {
  final String province;
  final String city;
  final String barangay;
  final String street;

  const _PickedAddress({
    required this.province,
    required this.city,
    required this.barangay,
    required this.street,
  });

  String get formatted {
    final parts = [
      if (street.isNotEmpty) street,
      'Brgy. $barangay',
      city,
      province,
    ];
    return parts.join(', ');
  }
}

class MerchantStoreSetupScreen extends ConsumerStatefulWidget {
  const MerchantStoreSetupScreen({super.key});

  @override
  ConsumerState<MerchantStoreSetupScreen> createState() =>
      _MerchantStoreSetupScreenState();
}

class _MerchantStoreSetupScreenState
    extends ConsumerState<MerchantStoreSetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _picker = ImagePicker();
  final _storeNameCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _landmarkCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _hoursCtrl = TextEditingController(text: '8:00 AM - 8:00 PM');

  static const _maxStorePhotoBytes = 5 * 1024 * 1024; // 5 MB

  String _selectedCategory = 'Groceries & Market';
  String _addressLine = '';
  String _barangay = '';
  String _city = '';
  String _province = '';
  String _loadedAddress = '';
  double? _latitude;
  double? _longitude;

  Uint8List? _pickedPhotoBytes;
  String? _pickedPhotoExt;
  String? _existingLogoUrl;
  bool _removeLogo = false;

  bool _loading = true;
  bool _saving = false;

  static const _categories = [
    'Grocery & Pantry Staples',
    'Personal Care & Hygiene',
    'Household, Cleaning & Plasticware',
    'School & Office Supplies',
    'Basic Hardware & Electrical',
    'Dry Goods, Accessories & Daily Sundries',
    'Boutique & Clothing',
    'Groceries & Market',
    'Pharmacy & Health',
    'Hardware & Supplies',
    'Food & Beverages',
    'General Merchandise',
  ];

  @override
  void initState() {
    super.initState();
    _loadStoreDetails();
  }

  @override
  void dispose() {
    _storeNameCtrl.dispose();
    _addressCtrl.dispose();
    _landmarkCtrl.dispose();
    _phoneCtrl.dispose();
    _hoursCtrl.dispose();
    super.dispose();
  }

  String _extractOperatingHours(dynamic rawHours) {
    if (rawHours is Map) {
      final val = rawHours['hours'] ??
          rawHours['schedule'] ??
          rawHours['daily'] ??
          (rawHours.values.isNotEmpty ? rawHours.values.first : null);
      if (val != null && val.toString().trim().isNotEmpty) {
        return val.toString().trim();
      }
    } else if (rawHours is String && rawHours.trim().isNotEmpty) {
      return rawHours.trim();
    }
    return '8:00 AM - 8:00 PM';
  }

  Future<void> _loadStoreDetails() async {
    final client = ref.read(supabaseClientProvider);
    final user = client.auth.currentUser;
    if (user == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }

    try {
      final merchant = await client
          .from('merchants')
          .select()
          .eq('user_id', user.id)
          .maybeSingle();

      _StoreMap? store;
      final merchantId = merchant?['id'];
      if (merchantId != null) {
        final storesRes = await client
            .from('stores')
            .select()
            .eq('merchant_id', merchantId)
            .order('created_at', ascending: true)
            .limit(1);
        final list = List<_StoreMap>.from(storesRes);
        if (list.isNotEmpty) {
          store = list.first;
        }
      }

      if (!mounted) return;

      if (store != null) {
        _storeNameCtrl.text = (store['name'] as String?) ??
            (merchant?['business_name'] as String?) ??
            '';
        _phoneCtrl.text = (store['contact_number'] as String?) ??
            (merchant?['contact_phone'] as String?) ??
            '';
        _landmarkCtrl.text = (store['landmark'] as String?) ?? '';
        _hoursCtrl.text = _extractOperatingHours(store['operating_hours']);

        final desc = (store['description'] as String?)?.trim();
        if (desc != null && _categories.contains(desc)) {
          _selectedCategory = desc;
        }

        _addressLine = (store['address_line'] as String?)?.trim() ?? '';
        _barangay = (store['barangay'] as String?)?.trim() ?? '';
        _city = (store['city'] as String?)?.trim() ?? '';
        _province = (store['province'] as String?)?.trim() ?? '';

        final displayParts = [
          if (_addressLine.isNotEmpty) _addressLine,
          if (_barangay.isNotEmpty) 'Brgy. $_barangay',
          if (_city.isNotEmpty) _city,
          if (_province.isNotEmpty) _province,
        ];
        _addressCtrl.text = displayParts.join(', ');
        _loadedAddress = _addressCtrl.text.trim();

        _latitude = (store['latitude'] as num?)?.toDouble();
        _longitude = (store['longitude'] as num?)?.toDouble();

        final rawLogo = (store['logo_url'] as String?)?.trim();
        _existingLogoUrl =
            (rawLogo != null && rawLogo.isNotEmpty) ? rawLogo : null;
        _pickedPhotoBytes = null;
        _pickedPhotoExt = null;
        _removeLogo = false;
      } else if (merchant != null) {
        _storeNameCtrl.text = (merchant['business_name'] as String?) ?? '';
        _phoneCtrl.text = (merchant['contact_phone'] as String?) ?? '';
      }
    } catch (_) {
      // Keep defaults if store record does not exist yet
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openAddressPicker() async {
    final picked = await showModalBottomSheet<_PickedAddress>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => const _AddressPickerSheet(),
    );

    if (picked != null && mounted) {
      setState(() {
        _province = picked.province;
        _city = picked.city;
        _barangay = picked.barangay;
        _addressLine = picked.street.isNotEmpty
            ? picked.street
            : 'Brgy. ${picked.barangay}';
        _addressCtrl.text = picked.formatted;
      });
    }
  }

  Future<bool> _queryNominatim(String query) async {
    try {
      final uri = Uri.parse(
        'https://nominatim.openstreetmap.org/search'
        '?format=jsonv2&q=${Uri.encodeComponent('$query, Philippines')}&limit=1',
      );
      final res = await http.get(
        uri,
        headers: {'User-Agent': 'MARKETFind-App/1.0'},
      ).timeout(const Duration(seconds: 8));

      if (res.statusCode == 200) {
        final list = jsonDecode(res.body) as List<dynamic>;
        if (list.isNotEmpty) {
          final first = list.first as _StoreMap;
          final parsedLat = double.tryParse(first['lat'].toString());
          final parsedLon = double.tryParse(first['lon'].toString());
          if (parsedLat != null && parsedLon != null) {
            _latitude = parsedLat;
            _longitude = parsedLon;
            return true;
          }
        }
      }
    } catch (_) {}
    return false;
  }

  Future<void> _geocodeLocation() async {
    final specificParts = [
      if (_barangay.isNotEmpty) _barangay,
      if (_city.isNotEmpty) _city,
      if (_province.isNotEmpty) _province,
    ];
    if (specificParts.isNotEmpty) {
      final found = await _queryNominatim(specificParts.join(', '));
      if (found) return;
    }

    final broaderParts = [
      if (_city.isNotEmpty) _city,
      if (_province.isNotEmpty) _province,
    ];
    if (broaderParts.isNotEmpty) {
      await _queryNominatim(broaderParts.join(', '));
    }
  }

  bool get _hasStorePhoto =>
      _pickedPhotoBytes != null ||
      (!_removeLogo &&
          _existingLogoUrl != null &&
          _existingLogoUrl!.isNotEmpty);

  String _mimeTypeForExtension(String ext) {
    switch (ext.toLowerCase()) {
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      case 'gif':
        return 'image/gif';
      case 'jpg':
      case 'jpeg':
      default:
        return 'image/jpeg';
    }
  }

  Future<void> _pickStorePhoto() async {
    if (_saving) return;

    final action = await showModalBottomSheet<String>(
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
              leading: const AppIcon(
                AppIconGlyph.camera,
                color: AppColors.primaryMaroon,
              ),
              title: const Text('Take Photo'),
              onTap: () => Navigator.of(ctx).pop('camera'),
            ),
            ListTile(
              leading: const AppIcon(
                AppIconGlyph.photoLibrary,
                color: AppColors.primaryMaroon,
              ),
              title: const Text('Choose from Gallery'),
              onTap: () => Navigator.of(ctx).pop('gallery'),
            ),
            if (_hasStorePhoto)
              ListTile(
                leading: const AppIcon(
                  AppIconGlyph.delete,
                  color: AppColors.outOfStockRed,
                ),
                title: const Text(
                  'Remove Store Photo',
                  style: TextStyle(color: AppColors.outOfStockRed),
                ),
                onTap: () => Navigator.of(ctx).pop('remove'),
              ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );

    if (action == null || !mounted) return;

    if (action == 'remove') {
      setState(() {
        _pickedPhotoBytes = null;
        _pickedPhotoExt = null;
        _removeLogo = true;
      });
      return;
    }

    final source =
        action == 'camera' ? ImageSource.camera : ImageSource.gallery;

    try {
      final file = await _picker.pickImage(
        source: source,
        maxWidth: 1200,
        imageQuality: 85,
      );
      if (file == null || !mounted) return;

      final bytes = await file.readAsBytes();
      if (!mounted) return;

      if (bytes.length > _maxStorePhotoBytes) {
        AppSnackBar.error(
          context,
          'Image is too large. Please choose a photo under 5 MB.',
        );
        return;
      }

      final rawExt = file.name.contains('.')
          ? file.name.split('.').last.toLowerCase()
          : 'jpg';
      final ext = ['jpg', 'jpeg', 'png', 'webp', 'gif'].contains(rawExt)
          ? rawExt
          : 'jpg';

      setState(() {
        _pickedPhotoBytes = bytes;
        _pickedPhotoExt = ext;
        _removeLogo = false;
      });
    } catch (_) {
      if (!mounted) return;
      AppSnackBar.error(
        context,
        'Could not select photo. Please check permissions.',
      );
    }
  }

  Future<void> _saveStoreSetup() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);

    final client = ref.read(supabaseClientProvider);
    String? uploadedPath;

    try {
      final user = client.auth.currentUser;
      if (user == null) {
        throw const AppException('Session expired. Please sign in again.');
      }

      String? logoUrl = _removeLogo ? null : _existingLogoUrl;
      if (_pickedPhotoBytes != null) {
        final ext = _pickedPhotoExt ?? 'jpg';
        uploadedPath =
            '${user.id}/store_photo_${DateTime.now().millisecondsSinceEpoch}.$ext';

        await client.storage.from('avatars').uploadBinary(
              uploadedPath,
              _pickedPhotoBytes!,
              fileOptions: FileOptions(
                upsert: true,
                contentType: _mimeTypeForExtension(ext),
              ),
            );
        logoUrl = client.storage.from('avatars').getPublicUrl(uploadedPath);
      }

      final storeName = _storeNameCtrl.text.trim();
      final phone = _phoneCtrl.text.trim();
      final landmark = _landmarkCtrl.text.trim();
      final hours = _hoursCtrl.text.trim();
      final fullAddress = _addressCtrl.text.trim();

      final addressChanged = fullAddress != _loadedAddress;
      if (addressChanged || _latitude == null || _longitude == null) {
        await _geocodeLocation();
      }

      // 1. Ensure parent merchant record exists & stays synced
      final merchantRow = await client
          .from('merchants')
          .select('id')
          .eq('user_id', user.id)
          .maybeSingle();

      String merchantId;
      if (merchantRow != null) {
        merchantId = merchantRow['id'].toString();
        await client.from('merchants').update({
          'business_name': storeName,
          if (phone.isNotEmpty) 'contact_phone': phone,
        }).eq('id', merchantId);
      } else {
        final meta = user.userMetadata ?? {};
        final ownerName =
            (meta['full_name'] as String?)?.trim().isNotEmpty == true
                ? (meta['full_name'] as String).trim()
                : 'Merchant Owner';
        final insertedMerchant = await client
            .from('merchants')
            .insert({
              'user_id': user.id,
              'business_name': storeName,
              'owner_full_name': ownerName,
              'contact_email': user.email ?? '',
              'contact_phone': phone,
            })
            .select('id')
            .single();
        merchantId = insertedMerchant['id'].toString();
      }

      // 2. Upsert store record in public.stores
      final storePayload = {
        'merchant_id': merchantId,
        'name': storeName,
        'description': _selectedCategory,
        'logo_url': logoUrl,
        'address_line': _addressLine.isNotEmpty ? _addressLine : fullAddress,
        'barangay': _barangay.isNotEmpty ? _barangay : 'Poblacion',
        'city': _city.isNotEmpty ? _city : 'Marawi City',
        'province': _province.isNotEmpty ? _province : 'Lanao del Sur',
        'landmark': landmark.isNotEmpty ? landmark : null,
        'contact_number': phone.isNotEmpty ? phone : null,
        'operating_hours': {
          'hours': hours.isNotEmpty ? hours : '8:00 AM - 8:00 PM',
        },
        'latitude': _latitude ?? 8.0000,
        'longitude': _longitude ?? 124.2900,
        'is_active': true,
      };

      final existingStores = await client
          .from('stores')
          .select('id')
          .eq('merchant_id', merchantId)
          .order('created_at', ascending: true)
          .limit(1);

      final existingList = List<_StoreMap>.from(existingStores);
      if (existingList.isNotEmpty) {
        final storeId = existingList.first['id'].toString();
        await client.from('stores').update(storePayload).eq('id', storeId);
      } else {
        await client.from('stores').insert(storePayload);
      }

      _loadedAddress = fullAddress;
      _existingLogoUrl = logoUrl;
      _pickedPhotoBytes = null;
      _pickedPhotoExt = null;
      _removeLogo = false;

      if (!mounted) return;
      AppSnackBar.success(context, 'Store setup saved successfully!');
    } catch (e) {
      if (uploadedPath != null) {
        try {
          await client.storage.from('avatars').remove([uploadedPath]);
        } catch (_) {}
      }
      if (!mounted) return;
      AppSnackBar.error(context, AppException.fromError(e).userMessage);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _buildStorePhotoSection({
    required bool isDark,
    required Color primaryText,
  }) {
    final subtleText = isDark ? const Color(0xFFA8A2B3) : AppColors.mutedSlate;
    final photoSurface =
        isDark ? const Color(0xFF26232D) : AppColors.pureWhite;
    final accentColor =
        isDark ? const Color(0xFFE05A78) : AppColors.primaryMaroon;
    final accentBg =
        isDark ? const Color(0xFF3A1A24) : AppColors.lightPinkBlush;

    Widget buildPlaceholder() {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: accentBg,
                borderRadius: BorderRadius.circular(14),
              ),
              alignment: Alignment.center,
              child: AppIcon(
                AppIconGlyph.addPhoto,
                size: 24,
                color: accentColor,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Add Store Photo',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: primaryText,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              'Tap to upload your storefront or store logo',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                color: subtleText,
              ),
            ),
          ],
        ),
      );
    }

    Widget photoContent;
    if (_pickedPhotoBytes != null) {
      photoContent = Padding(
        padding: const EdgeInsets.all(8),
        child: Image.memory(
          _pickedPhotoBytes!,
          width: double.infinity,
          height: double.infinity,
          fit: BoxFit.contain,
        ),
      );
    } else if (!_removeLogo &&
        _existingLogoUrl != null &&
        _existingLogoUrl!.isNotEmpty) {
      photoContent = Padding(
        padding: const EdgeInsets.all(8),
        child: Image.network(
          _existingLogoUrl!,
          width: double.infinity,
          height: double.infinity,
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => buildPlaceholder(),
        ),
      );
    } else {
      photoContent = buildPlaceholder();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              'Store Photo',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: subtleText,
              ),
            ),
            const Spacer(),
            if (_hasStorePhoto)
              GestureDetector(
                onTap: _saving ? null : _pickStorePhoto,
                child: Text(
                  'Change Photo',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: accentColor,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Material(
          color: photoSurface,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: _saving ? null : _pickStorePhoto,
            child: SizedBox(
              height: 168,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  photoContent,
                  if (_hasStorePhoto)
                    Positioned(
                      top: 10,
                      right: 10,
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFFA82443)
                              : AppColors.primaryMaroon,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        alignment: Alignment.center,
                        child: const AppIcon(
                          AppIconGlyph.cameraSolid,
                          size: 16,
                          color: AppColors.pureWhite,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF111014) : const Color(0xFFF7F7F9);
    final cardColor = isDark ? const Color(0xFF1C1A21) : AppColors.pureWhite;
    final primaryText = isDark ? const Color(0xFFF4F1F6) : AppColors.darkNavy;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: cardColor,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Text(
          'Store Setup',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: primaryText,
          ),
        ),
      ),
      body: _loading
          ? const Center(
              child: AppLoader(size: 56),
            )
          : AppPullToRefresh(
              onRefresh: _loadStoreDetails,
              child: Form(
                key: _formKey,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF1C1A21)
                          : AppColors.softSurface,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Store Details',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            color: primaryText,
                          ),
                        ),
                        const SizedBox(height: 14),
                        _buildStorePhotoSection(
                          isDark: isDark,
                          primaryText: primaryText,
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _storeNameCtrl,
                          textInputAction: TextInputAction.next,
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Store name is required'
                              : null,
                          decoration: const InputDecoration(
                            labelText: 'Store Name',
                            prefixIcon: AppIcon(AppIconGlyph.shop),
                          ),
                        ),
                        const SizedBox(height: 14),
                        DropdownButtonFormField<String>(
                          key: ValueKey(_selectedCategory),
                          initialValue: _selectedCategory,
                          decoration: const InputDecoration(
                            labelText: 'Store Category',
                            prefixIcon: AppIcon(AppIconGlyph.category),
                          ),
                          items: _categories
                              .map(
                                (c) => DropdownMenuItem(
                                  value: c,
                                  child: Text(c),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) {
                              setState(() => _selectedCategory = v);
                            }
                          },
                        ),
                        const SizedBox(height: 14),

                        // Tappable Store Address (Province -> City -> Barangay)
                        TextFormField(
                          controller: _addressCtrl,
                          readOnly: true,
                          maxLines: 2,
                          onTap: _saving ? null : _openAddressPicker,
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Please select your store address'
                              : null,
                          decoration: const InputDecoration(
                            labelText: 'Store Address',
                            hintText: 'Tap to select Province, City, Barangay',
                            prefixIcon: AppIcon(AppIconGlyph.locationPin),
                            suffixIcon: AppIcon(AppIconGlyph.chevronRight),
                          ),
                        ),
                        const SizedBox(height: 14),

                        TextFormField(
                          controller: _landmarkCtrl,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            labelText: 'Nearest Landmark (Optional)',
                            hintText: 'e.g. Near MSU Main Gate / Public Market',
                            prefixIcon: AppIcon(AppIconGlyph.flag),
                          ),
                        ),
                        const SizedBox(height: 14),

                        TextFormField(
                          controller: _phoneCtrl,
                          textInputAction: TextInputAction.next,
                          keyboardType: TextInputType.phone,
                          decoration: const InputDecoration(
                            labelText: 'Contact Number',
                            hintText: '0917 123 4567',
                            prefixIcon: AppIcon(AppIconGlyph.smartphone),
                          ),
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _hoursCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Operating Hours',
                            hintText: '8:00 AM - 8:00 PM',
                            prefixIcon: AppIcon(AppIconGlyph.clock),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  ElevatedButton(
                    onPressed: _saving ? null : _saveStoreSetup,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isDark
                          ? const Color(0xFFA82443)
                          : AppColors.primaryMaroon,
                      foregroundColor: AppColors.pureWhite,
                      elevation: 0,
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: _saving
                        ? const AppLoader(
                            size: 24,
                            color: AppColors.pureWhite,
                          )
                        : const Text(
                            'Save Store Setup',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                  ),
                ],
              ),
            ),
            ),
    );
  }
}

class _AddressPickerSheet extends StatefulWidget {
  const _AddressPickerSheet();

  @override
  State<_AddressPickerSheet> createState() => _AddressPickerSheetState();
}

class _AddressPickerSheetState extends State<_AddressPickerSheet> {
  final _streetCtrl = TextEditingController();

  List<_PsgcItem> _provinces = [];
  List<_PsgcItem> _cities = [];
  List<_PsgcItem> _barangays = [];

  _PsgcItem? _selectedProvince;
  _PsgcItem? _selectedCity;
  _PsgcItem? _selectedBarangay;

  bool _loadingProvinces = true;
  bool _loadingCities = false;
  bool _loadingBarangays = false;
  String? _fetchError;

  @override
  void initState() {
    super.initState();
    _loadProvinces();
  }

  @override
  void dispose() {
    _streetCtrl.dispose();
    super.dispose();
  }

  Future<List<_PsgcItem>> _fetchPsgcList(String url) async {
    final res =
        await http.get(Uri.parse(url)).timeout(const Duration(seconds: 12));
    if (res.statusCode != 200) {
      throw const AppException(
          'Could not load location list. Please try again.');
    }
    final list = jsonDecode(res.body) as List<dynamic>;
    final items = list
        .map(
          (e) => _PsgcItem(
            code: e['code'].toString(),
            name: e['name'].toString(),
          ),
        )
        .toList();
    items.sort((a, b) => a.name.compareTo(b.name));
    return items;
  }

  Future<void> _loadProvinces() async {
    setState(() {
      _loadingProvinces = true;
      _fetchError = null;
    });
    try {
      final data = await _fetchPsgcList(
        'https://psgc.gitlab.io/api/provinces.json',
      );
      if (!mounted) return;
      setState(() {
        _provinces = data;
        _loadingProvinces = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadingProvinces = false;
        _fetchError =
            'Could not load provinces. Check your internet connection.';
      });
    }
  }

  Future<void> _onProvinceChanged(_PsgcItem? val) async {
    if (val == null) return;
    setState(() {
      _selectedProvince = val;
      _selectedCity = null;
      _selectedBarangay = null;
      _cities = [];
      _barangays = [];
      _loadingCities = true;
      _fetchError = null;
    });

    try {
      final data = await _fetchPsgcList(
        'https://psgc.gitlab.io/api/provinces/${val.code}/cities-municipalities.json',
      );
      if (!mounted || _selectedProvince?.code != val.code) return;
      setState(() {
        _cities = data;
        _loadingCities = false;
      });
    } catch (_) {
      if (!mounted || _selectedProvince?.code != val.code) return;
      setState(() {
        _loadingCities = false;
        _fetchError =
            'Could not load cities. Please select the province again.';
      });
    }
  }

  Future<void> _onCityChanged(_PsgcItem? val) async {
    if (val == null) return;
    setState(() {
      _selectedCity = val;
      _selectedBarangay = null;
      _barangays = [];
      _loadingBarangays = true;
      _fetchError = null;
    });

    try {
      final data = await _fetchPsgcList(
        'https://psgc.gitlab.io/api/cities-municipalities/${val.code}/barangays.json',
      );
      if (!mounted || _selectedCity?.code != val.code) return;
      setState(() {
        _barangays = data;
        _loadingBarangays = false;
      });
    } catch (_) {
      if (!mounted || _selectedCity?.code != val.code) return;
      setState(() {
        _loadingBarangays = false;
        _fetchError = 'Could not load barangays. Please select the city again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        16,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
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
            const Text(
              'Select Store Address',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 16),
            if (_fetchError != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: AppColors.outOfStockBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _fetchError!,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.outOfStockRed,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (_provinces.isEmpty)
                      TextButton(
                        onPressed: _loadProvinces,
                        child: const Text('Retry'),
                      ),
                  ],
                ),
              ),
            ],

            // 1. Province Dropdown
            DropdownButtonFormField<_PsgcItem>(
              key: ValueKey('prov_${_selectedProvince?.code}'),
              initialValue: _selectedProvince,
              isExpanded: true,
              decoration: InputDecoration(
                labelText:
                    _loadingProvinces ? 'Loading Provinces...' : 'Province',
                prefixIcon: const AppIcon(AppIconGlyph.map),
              ),
              items: _provinces
                  .map(
                    (p) => DropdownMenuItem(
                      value: p,
                      child: Text(p.name, overflow: TextOverflow.ellipsis),
                    ),
                  )
                  .toList(),
              onChanged: _loadingProvinces ? null : _onProvinceChanged,
            ),
            const SizedBox(height: 12),

            // 2. City / Municipality Dropdown
            DropdownButtonFormField<_PsgcItem>(
              key: ValueKey('city_${_selectedCity?.code}'),
              initialValue: _selectedCity,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: _loadingCities
                    ? 'Loading Cities/Municipalities...'
                    : 'City / Municipality',
                prefixIcon: const AppIcon(AppIconGlyph.city),
              ),
              items: _cities
                  .map(
                    (c) => DropdownMenuItem(
                      value: c,
                      child: Text(c.name, overflow: TextOverflow.ellipsis),
                    ),
                  )
                  .toList(),
              onChanged: (_selectedProvince == null || _loadingCities)
                  ? null
                  : _onCityChanged,
            ),
            const SizedBox(height: 12),

            // 3. Barangay Dropdown
            DropdownButtonFormField<_PsgcItem>(
              key: ValueKey('brgy_${_selectedBarangay?.code}'),
              initialValue: _selectedBarangay,
              isExpanded: true,
              decoration: InputDecoration(
                labelText:
                    _loadingBarangays ? 'Loading Barangays...' : 'Barangay',
                prefixIcon: const AppIcon(AppIconGlyph.locationPin),
              ),
              items: _barangays
                  .map(
                    (b) => DropdownMenuItem(
                      value: b,
                      child: Text(b.name, overflow: TextOverflow.ellipsis),
                    ),
                  )
                  .toList(),
              onChanged: (_selectedCity == null || _loadingBarangays)
                  ? null
                  : (val) => setState(() => _selectedBarangay = val),
            ),
            const SizedBox(height: 12),

            // 4. Optional Street / Purok
            TextField(
              controller: _streetCtrl,
              decoration: const InputDecoration(
                labelText: 'Street / Purok / Building (Optional)',
                hintText: 'e.g. Purok 2, Stall 4',
                prefixIcon: AppIcon(AppIconGlyph.home),
              ),
            ),
            const SizedBox(height: 20),

            ElevatedButton(
              onPressed: (_selectedProvince == null ||
                      _selectedCity == null ||
                      _selectedBarangay == null)
                  ? null
                  : () {
                      Navigator.of(context).pop(
                        _PickedAddress(
                          province: _selectedProvince!.name,
                          city: _selectedCity!.name,
                          barangay: _selectedBarangay!.name,
                          street: _streetCtrl.text.trim(),
                        ),
                      );
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryMaroon,
                foregroundColor: AppColors.pureWhite,
                minimumSize: const Size.fromHeight(50),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: const Text(
                'Confirm Address',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
