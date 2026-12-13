import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import 'package:Highlanders/features/posts/data/posts_api.dart';
import 'package:Highlanders/core/network/realtime_client.dart';
import 'package:Highlanders/core/session/session.dart';
import 'package:Highlanders/core/theme/theme.dart';
import 'package:Highlanders/core/theme/brand_colors.dart';
import 'package:Highlanders/features/profile/widgets/change_email_sheet.dart';
import 'package:Highlanders/core/network/network_read.dart'
    show userFacingError;
import 'package:Highlanders/shared/widgets/app_snack_bar.dart';
import 'package:Highlanders/shared/widgets/city_field.dart';
import 'package:Highlanders/shared/widgets/profile_form_header.dart';
import 'package:Highlanders/features/profile/widgets/profile_cover.dart';
import 'package:Highlanders/shared/widgets/user_avatar.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key, this.focusCity = false});

  /// Opens with the city field focused, from "Add location" on the profile.
  final bool focusCity;

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _nameController;
  late TextEditingController _phoneController;
  late TextEditingController _emailController;
  late TextEditingController _cityController;
  late TextEditingController _dobController;

  String _profilePhoto = '';
  XFile? _cover;
  String _selectedGender = 'Male';
  String _selectedPlayer = 'Alaeddine Ajaraie';
  DateTime? _dob;
  bool _uploadingPhoto = false;
  bool _saving = false;
  VerifiedEmailChange? _emailChange;

  Future<void> _changeEmail() async {
    final change = await showDialog<VerifiedEmailChange>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ChangeEmailSheet(currentEmail: Session.email),
    );
    if (mounted && change != null) {
      setState(() {
        _emailChange = change;
        _emailController.text = change.email;
      });
    }
  }

  final List<String> _playerList = [
    'Alaeddine Ajaraie',
    'Michel Zabaco',
    'Parthib Gogoi',
    'Phalguni Singh',
    'Macarton Louis Nickson',
    'Mohammed Ali Bemammer',
    'Guillermo Fernandez',
    'Gurmeet Singh',
    'Asheer Akhtar',
    'Buanthanglun Samte',
  ];

  final List<String> _avatarPresets = [
    'https://images.unsplash.com/photo-1534528741775-53994a69daeb?auto=format&fit=crop&w=300&q=80',
    'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?auto=format&fit=crop&w=300&q=80',
    'https://images.unsplash.com/photo-1517841905240-472988babdf9?auto=format&fit=crop&w=300&q=80',
    'https://images.unsplash.com/photo-1539571696357-5a69c17a67c6?auto=format&fit=crop&w=300&q=80',
    'https://images.unsplash.com/photo-1494790108377-be9c29b29330?auto=format&fit=crop&w=300&q=80',
  ];

  @override
  void initState() {
    super.initState();
    _dob = _parseDob(Session.dob);
    _nameController = TextEditingController(text: Session.name);
    _phoneController = TextEditingController(text: _phoneDigits(Session.phone));
    _emailController = TextEditingController(text: Session.email);
    _cityController = TextEditingController(text: Session.city);
    _dobController = TextEditingController(
      text: _dob == null ? Session.dob : _displayDate(_dob!),
    );

    _profilePhoto = Session.profilePhoto;

    if (Session.gender.isNotEmpty) _selectedGender = Session.gender;
    if (Session.favoritePlayer.isNotEmpty &&
        _playerList.contains(Session.favoritePlayer)) {
      _selectedPlayer = Session.favoritePlayer;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _cityController.dispose();
    _dobController.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto(ImageSource source) async {
    Navigator.pop(context); // close sheet
    try {
      final picker = ImagePicker();
      final file = await picker.pickImage(
        source: source,
        maxWidth: 1000,
        maxHeight: 1000,
        imageQuality: 85,
      );
      if (file == null) return;

      setState(() => _uploadingPhoto = true);
      try {
        final uploadedUrl = await PostsApi.instance.upload(file);
        if (uploadedUrl.isNotEmpty && mounted) {
          setState(() => _profilePhoto = uploadedUrl);
        }
      } catch (error) {
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(
            AppSnackBar(
              tone: AppSnackBarTone.error,
              content: Text("Photo upload failed. Please try again."),
            ),
          );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          AppSnackBar(
            tone: AppSnackBarTone.error,
            content: Text('Could not access image: $e'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _uploadingPhoto = false);
    }
  }

  Future<void> _chooseCover() async {
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1800,
        maxHeight: 1000,
        imageQuality: 85,
      );
      if (file != null && mounted) setState(() => _cover = file);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          AppSnackBar(
            tone: AppSnackBarTone.error,
            content: Text('Could not open your cover photo. Try again.'),
          ),
        );
      }
    }
  }

  void _showPhotoOptions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'Change Profile Picture',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF1E2229),
                ),
              ),
              const SizedBox(height: 16),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF0F0),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.camera_alt_outlined,
                    color: Color(0xFF881A1A),
                  ),
                ),
                title: const Text(
                  'Take a Photo',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                onTap: () => _pickPhoto(ImageSource.camera),
              ),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF0F0),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.photo_library_outlined,
                    color: Color(0xFF881A1A),
                  ),
                ),
                title: const Text(
                  'Choose from Gallery',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                onTap: () => _pickPhoto(ImageSource.gallery),
              ),
              const SizedBox(height: 10),
              const Text(
                'OR CHOOSE A HIGHLANDER AVATAR',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF8A92A0),
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 56,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _avatarPresets.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 12),
                  itemBuilder: (ctx, idx) {
                    final preset = _avatarPresets[idx];
                    final isSelected = _profilePhoto == preset;
                    return GestureDetector(
                      key: ValueKey('avatar-preset-$idx'),
                      onTap: () {
                        setState(() => _profilePhoto = preset);
                        Navigator.pop(ctx);
                      },
                      child: Container(
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isSelected
                                ? const Color(0xFF881A1A)
                                : Colors.grey.shade300,
                            width: isSelected ? 3 : 1.5,
                          ),
                        ),
                        child: ClipOval(
                          child: Image.network(
                            preset,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => JerseyAvatarFallback(
                              name: _nameController.text,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _isoDate(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  String _displayDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')} / ${date.month.toString().padLeft(2, '0')} / ${date.year}';

  String _phoneDigits(String raw) {
    var digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('91') && digits.length > 10) {
      digits = digits.substring(2);
    }
    return digits;
  }

  DateTime? _parseDob(String raw) {
    final value = raw.trim();
    if (value.isEmpty) return null;
    final iso = DateTime.tryParse(value);
    if (iso != null) return DateTime(iso.year, iso.month, iso.day);
    final shown = RegExp(r'^(\d{1,2})\s*/\s*(\d{1,2})\s*/\s*(\d{4})$')
        .firstMatch(value);
    if (shown != null) {
      final day = int.parse(shown.group(1)!);
      final month = int.parse(shown.group(2)!);
      final year = int.parse(shown.group(3)!);
      if (month >= 1 && month <= 12 && day >= 1 && day <= 31) {
        return DateTime(year, month, day);
      }
    }
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final words = value.split(RegExp(r'\s+'));
    if (words.length == 3) {
      final day = int.tryParse(words[0]);
      final month = months.indexOf(words[1]) + 1;
      final year = int.tryParse(words[2]);
      if (day != null && month > 0 && year != null) {
        return DateTime(year, month, day);
      }
    }
    return null;
  }

  Future<void> _selectDob() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dob ?? DateTime(now.year - 18, now.month, now.day),
      firstDate: DateTime(1940),
      lastDate: now,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: authRed,
              onPrimary: Colors.white,
              onSurface: Color(0xFF1E2229),
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        _dob = DateTime(picked.year, picked.month, picked.day);
        _dobController.text = _displayDate(_dob!);
      });
    }
  }

  Future<void> _saveProfile() async {
    if (_saving || _uploadingPhoto) return;
    if (!_formKey.currentState!.validate()) return;

    final email = _emailController.text.trim().toLowerCase();
    final emailChanged = email != Session.email.trim().toLowerCase();
    if (emailChanged &&
        (_emailChange?.email != email ||
            _emailChange!.proof.isEmpty ||
            _emailChange!.currentEmailProof.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        AppSnackBar(
          tone: AppSnackBarTone.warning,
          content: Text('Verify the new email with OTP before saving.'),
        ),
      );
      return;
    }

    setState(() => _saving = true);

    final newName = _nameController.text.trim();
    final newCity = _cityController.text.trim();
    final newDob = _dob == null ? _dobController.text.trim() : _isoDate(_dob!);

    try {
      if (Session.token.isEmpty)
        throw Exception('Please sign in again to save your profile.');
      final cover = _cover;
      final coverUrl = cover == null
          ? null
          : await PostsApi.instance.upload(cover);
      final result = await PostsApi.instance.request(
        '/api/auth/me',
        method: 'PUT',
        body: {
          'full_name': newName,
          'city': newCity,
          'profile_photo': _profilePhoto,
          'profileImage': _profilePhoto,
          if (coverUrl != null) ...{
            'cover_photo': coverUrl,
            'coverImage': coverUrl,
          },
          'gender': _selectedGender,
          'dob': newDob,
          'location': newCity,
          if (emailChanged) ...{
            'email': email,
            'emailVerificationToken': _emailChange!.proof,
            'currentEmailVerificationToken': _emailChange!.currentEmailProof,
          },
        },
      );
      final saved = result['data'];
      if (saved is! Map)
        throw Exception('Profile could not be saved. Please try again.');
      final savedPhoto =
          (saved['profile_photo'] ?? saved['profileImage'] ?? _profilePhoto)
              as String;
      await Session.updateDetails(
        name: saved['full_name'] as String? ?? newName,
        city: saved['city'] as String? ?? newCity,
        profilePhoto: savedPhoto,
        coverPhoto: coverUrl == null
            ? null
            : (saved['cover_photo'] ?? saved['coverImage'] ?? coverUrl)
                  as String,
        gender: _selectedGender,
        dob: newDob,
        favoritePlayer: _selectedPlayer,
        email: saved['email'] as String? ?? Session.email,
        emailVerified:
            saved['email_verified'] as bool? ?? Session.emailVerified,
      );
      RealtimeClient.instance.dispatchSettingsUpdate({
        'resource': 'posts',
        'action': 'profile-updated',
      });

      if (!mounted) return;

      showAppSnackBar(
        context,
        title: 'Profile updated',
        message: 'Your changes are saved.',
      );

      Navigator.pop(context, true);
    } catch (err) {
      if (mounted) {
        showAppSnackBar(
          context,
          title: 'Could not save profile',
          message: userFacingError(err),
          tone: AppSnackBarTone.error,
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  static const _ink = Color(0xFF1C1B22);
  static const _muted = Color(0xFF8A8590);
  static const _fieldFill = Color(0xFFF8F7F9);
  static const _fieldBorder = Color(0xFFE9E6EA);

  Widget _label(
    String text, {
    Widget? trailing,
    double top = 16,
    double bottom = 7,
  }) => Padding(
    padding: EdgeInsets.only(top: top, bottom: bottom, left: 2),
    child: Row(
      children: [
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Color(0xFF55505C),
              letterSpacing: 0.1,
            ),
          ),
        ),
        ?trailing,
      ],
    ),
  );

  InputDecoration _field({String? hint, IconData? icon, Widget? suffix}) =>
      profileFormField(hint: hint, suffix: suffix).copyWith(
        filled: true,
        fillColor: _fieldFill,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 15,
        ),
        prefixIcon: icon == null
            ? null
            : Icon(icon, size: 19, color: const Color(0xFF9B95A0)),
        prefixIconConstraints: const BoxConstraints(minWidth: 44),
        suffixIconConstraints: const BoxConstraints(minWidth: 44),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _fieldBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: brandAccent, width: 1.4),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFD0283A)),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFD0283A), width: 1.4),
        ),
      );

  Widget _section({
    required IconData icon,
    required String title,
    required List<Widget> children,
  }) => Padding(
    padding: const EdgeInsets.only(top: 28),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(icon, size: 16, color: brandAccent),
            const SizedBox(width: 8),
            Text(
              title.toUpperCase(),
              style: const TextStyle(
                color: brandAccent,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.1,
              ),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Divider(height: 1, thickness: 1, color: _fieldBorder),
            ),
          ],
        ),
        ...children,
      ],
    ),
  );

  Widget _hero(bool busy) {
    final top = MediaQuery.paddingOf(context).top;
    final coverHeight = 176 + top;
    const avatar = 112.0;
    const overlap = 28.0;
    final sheetTop = coverHeight - overlap;
    final hasCover = _cover != null || Session.coverPhoto.trim().isNotEmpty;
    final photo = _uploadingPhoto
        ? const Center(
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: brandAccent,
            ),
          )
        : _profilePhoto.trim().isEmpty
        ? ValueListenableBuilder<TextEditingValue>(
            valueListenable: _nameController,
            builder: (_, value, _) => JerseyAvatarFallback(name: value.text),
          )
        : UserAvatar(
            image: _profilePhoto,
            name: _nameController.text,
            radius: avatar / 2,
            backgroundColor: const Color(0xFFFCE0E2),
            foregroundColor: brandAccent,
          );
    return SizedBox(
      height: sheetTop + avatar / 2 + 4,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: coverHeight,
            child: ProfileCover(
              fallbackAsset: 'assets/images/profile-stadium.png',
              source: Session.coverPhoto,
              preview: _cover == null ? null : FileImage(File(_cover!.path)),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: coverHeight,
            child: const IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0x99000000),
                      Color(0x00000000),
                      Color(0x33000000),
                    ],
                    stops: [0, .45, 1],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            right: 16,
            top: sheetTop - 48,
            child: Material(
              color: const Color(0x73000000),
              shape: const StadiumBorder(
                side: BorderSide(color: Color(0x40FFFFFF)),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: busy ? null : _chooseCover,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.photo_camera_outlined,
                        size: 15,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        hasCover ? 'Change cover' : 'Add cover',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: sheetTop,
            left: 0,
            right: 0,
            bottom: -1,
            child: const DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(overlap),
                ),
              ),
            ),
          ),
          Positioned(
            top: sheetTop - avatar / 2,
            left: 0,
            right: 0,
            child: Center(
              child: Semantics(
                button: true,
                label:
                    '${_profilePhoto.trim().isEmpty ? 'Add' : 'Change'} profile photo',
                child: GestureDetector(
                  key: const ValueKey('edit-profile-photo'),
                  onTap: busy ? null : _showPhotoOptions,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: avatar,
                        height: avatar,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Color(0xFFFCE0E2),
                          border: Border.fromBorderSide(
                            BorderSide(color: Colors.white, width: 4),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Color(0x2618132C),
                              blurRadius: 18,
                              offset: Offset(0, 6),
                            ),
                          ],
                        ),
                        child: ClipOval(child: photo),
                      ),
                      Positioned(
                        right: 2,
                        bottom: 2,
                        child: Container(
                          width: 34,
                          height: 34,
                          decoration: const BoxDecoration(
                            color: brandAccent,
                            shape: BoxShape.circle,
                            border: Border.fromBorderSide(
                              BorderSide(color: Colors.white, width: 3),
                            ),
                          ),
                          child: const Icon(
                            Icons.photo_camera_rounded,
                            size: 16,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _genderOption(String gender) {
    final selected = _selectedGender == gender;
    final icon = switch (gender) {
      'Male' => Icons.male_rounded,
      'Female' => Icons.female_rounded,
      _ => Icons.transgender_rounded,
    };
    return Material(
      color: selected ? brandAccent : _fieldFill,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: selected ? brandAccent : _fieldBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: _saving ? null : () => setState(() => _selectedGender = gender),
        child: SizedBox(
          height: 48,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 18,
                color: selected ? Colors.white : const Color(0xFF9B95A0),
              ),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  gender,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? Colors.white : const Color(0xFF55505C),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const fieldStyle = TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w600,
      color: _ink,
    );
    final busy = _saving || _uploadingPhoto;
    return AuthTheme(
      child: Scaffold(
        backgroundColor: Colors.white,
        extendBodyBehindAppBar: true,
        appBar: AppBar(
          automaticallyImplyLeading: false,
          toolbarHeight: 56,
          centerTitle: true,
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          systemOverlayStyle: SystemUiOverlayStyle.light,
          elevation: 0,
          scrolledUnderElevation: 0,
          leading: Padding(
            padding: const EdgeInsets.only(left: 12),
            child: Center(
              child: Material(
                color: const Color(0x59000000),
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => Navigator.maybePop(context),
                  child: const SizedBox(
                    width: 40,
                    height: 40,
                    child: Icon(
                      Icons.arrow_back_rounded,
                      size: 22,
                      color: Colors.white,
                      semanticLabel: 'Back',
                    ),
                  ),
                ),
              ),
            ),
          ),
          leadingWidth: 56,
          title: const Text(
            'Edit profile',
            style: TextStyle(
              color: Colors.white,
              fontFamily: clubFontFamily,
              fontSize: 18,
              fontWeight: FontWeight.w700,
              shadows: [Shadow(color: Color(0x66000000), blurRadius: 8)],
            ),
          ),
        ),
        bottomNavigationBar: Container(
          padding: EdgeInsets.fromLTRB(
            20,
            12,
            20,
            12 + MediaQuery.paddingOf(context).bottom,
          ),
          decoration: const BoxDecoration(
            color: Colors.white,
            boxShadow: [
              BoxShadow(
                color: Color(0x1218132C),
                blurRadius: 16,
                offset: Offset(0, -4),
              ),
            ],
          ),
          child: FilledButton.icon(
            style: authButtonStyle().copyWith(
              minimumSize: const WidgetStatePropertyAll(Size.fromHeight(52)),
              backgroundColor: WidgetStateProperty.resolveWith(
                (states) => states.contains(WidgetState.disabled)
                    ? brandAccent.withValues(alpha: 0.45)
                    : brandAccent,
              ),
              foregroundColor: const WidgetStatePropertyAll(Colors.white),
              shape: WidgetStatePropertyAll(
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              textStyle: const WidgetStatePropertyAll(
                TextStyle(
                  fontFamily: clubFontFamily,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            onPressed: busy ? null : _saveProfile,
            icon: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.check_rounded, size: 20),
            label: Text(_saving ? 'Saving…' : 'Save changes'),
          ),
        ),
        body: SafeArea(
          top: false,
          bottom: false,
          child: Form(
            key: _formKey,
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _hero(busy),
                  const SizedBox(height: 12),
                  ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _nameController,
                    builder: (_, value, _) => Text(
                      value.text.trim().isEmpty
                          ? 'Your name'
                          : value.text.trim(),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _ink,
                        fontFamily: clubFontFamily,
                        fontSize: 21,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Center(
                    child: TextButton.icon(
                      onPressed: busy ? null : _showPhotoOptions,
                      style: TextButton.styleFrom(
                        foregroundColor: brandAccent,
                        minimumSize: const Size(0, 30),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        visualDensity: VisualDensity.compact,
                      ),
                      icon: const Icon(Icons.edit_rounded, size: 14),
                      label: Text(
                        _profilePhoto.trim().isEmpty
                            ? 'Add profile photo'
                            : 'Change profile photo',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _section(
                          icon: Icons.person_rounded,
                          title: 'Personal details',
                          children: [
                            _label('Full name', top: 14),
                            TextFormField(
                              key: const ValueKey(
                                'edit-profile-field-Full Name *',
                              ),
                              controller: _nameController,
                              readOnly: _saving,
                              maxLength: 100,
                              textCapitalization: TextCapitalization.words,
                              style: fieldStyle,
                              decoration: _field(
                                hint: 'Enter your full name',
                                icon: Icons.badge_outlined,
                              ).copyWith(counterText: ''),
                              validator: (value) =>
                                  value == null || value.trim().isEmpty
                                  ? 'Enter your full name'
                                  : null,
                            ),
                            _label('Gender'),
                            Row(
                              children: [
                                for (final gender in [
                                  'Male',
                                  'Female',
                                  'Other',
                                ]) ...[
                                  if (gender != 'Male')
                                    const SizedBox(width: 8),
                                  Expanded(child: _genderOption(gender)),
                                ],
                              ],
                            ),
                            _label('Date of birth'),
                            TextFormField(
                              controller: _dobController,
                              readOnly: true,
                              onTap: _saving ? null : _selectDob,
                              style: fieldStyle,
                              decoration: _field(
                                hint: 'DD / MM / YYYY',
                                icon: Icons.cake_outlined,
                                suffix: const Icon(
                                  Icons.calendar_today_outlined,
                                  size: 18,
                                  color: _muted,
                                ),
                              ),
                            ),
                          ],
                        ),
                        _section(
                          icon: Icons.contact_mail_rounded,
                          title: 'Contact',
                          children: [
                            _label(
                              'Email address',
                              top: 8,
                              bottom: 3,
                              trailing: TextButton(
                                onPressed: _saving ? null : _changeEmail,
                                style: TextButton.styleFrom(
                                  foregroundColor: brandAccent,
                                  backgroundColor: brandAccentLight,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                  minimumSize: const Size(0, 28),
                                  shape: const StadiumBorder(),
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                child: const Text(
                                  'Change',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                            TextFormField(
                              key: const ValueKey(
                                'edit-profile-field-Email Address',
                              ),
                              controller: _emailController,
                              readOnly: true,
                              style: fieldStyle.copyWith(
                                color: const Color(0xFF55505C),
                              ),
                              decoration:
                                  _field(
                                    icon: Icons.mail_outline_rounded,
                                    suffix:
                                        _emailChange != null ||
                                            !Session.emailVerified
                                        ? null
                                        : Container(
                                            margin: const EdgeInsets.only(
                                              right: 10,
                                            ),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFE6F6EC),
                                              borderRadius:
                                                  BorderRadius.circular(20),
                                            ),
                                            child: const Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  Icons.verified_rounded,
                                                  color: Color(0xFF22A55A),
                                                  size: 14,
                                                ),
                                                SizedBox(width: 4),
                                                Text(
                                                  'Verified',
                                                  style: TextStyle(
                                                    color: Color(0xFF22A55A),
                                                    fontWeight: FontWeight.w700,
                                                    fontSize: 11,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                  ).copyWith(
                                    fillColor: const Color(0xFFF1F0F3),
                                    helperText: _emailChange == null
                                        ? null
                                        : 'OTP verified · Save to apply',
                                    helperStyle: const TextStyle(
                                      color: Color(0xFF22A55A),
                                      fontSize: 12,
                                    ),
                                    suffixIconConstraints: const BoxConstraints(
                                      minWidth: 0,
                                      minHeight: 0,
                                    ),
                                  ),
                            ),
                            _label('Mobile number'),
                            TextFormField(
                              controller: _phoneController,
                              readOnly: _saving,
                              keyboardType: TextInputType.phone,
                              maxLength: 10,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              style: fieldStyle,
                              decoration: _field(hint: 'Enter mobile number')
                                  .copyWith(
                                    counterText: '',
                                    prefixIcon: const Padding(
                                      padding: EdgeInsets.only(
                                        left: 12,
                                        right: 10,
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.phone_iphone_rounded,
                                            size: 19,
                                            color: Color(0xFF9B95A0),
                                          ),
                                          SizedBox(width: 8),
                                          Text(
                                            '+91',
                                            style: TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w600,
                                              color: _ink,
                                            ),
                                          ),
                                          SizedBox(width: 10),
                                          SizedBox(
                                            width: 1,
                                            height: 22,
                                            child: ColoredBox(
                                              color: Color(0xFFDAD6DC),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    prefixIconConstraints: const BoxConstraints(
                                      minWidth: 0,
                                      minHeight: 0,
                                    ),
                                  ),
                            ),
                          ],
                        ),
                        _section(
                          icon: Icons.location_on_rounded,
                          title: 'Location',
                          children: [
                            _label('City', top: 14),
                            CityField(
                              controller: _cityController,
                              readOnly: _saving,
                              autofocus: widget.focusCity,
                              decoration: _field(
                                hint: 'Search for your city',
                                icon: Icons.location_city_rounded,
                                suffix: const Icon(
                                  Icons.search_rounded,
                                  size: 20,
                                  color: _muted,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
