import 'dart:io';

import 'package:flutter/material.dart';

import '../i18n/app_strings.dart';
import '../models/profile.dart';
import '../services/profile_service.dart';
import '../theme/exon_theme.dart';
import 'widgets/exon_art.dart';

/// Netflix tarzi modern, akici profil secme ve hesap duzenleme ekrani.
class ProfileSelectScreen extends StatefulWidget {
  const ProfileSelectScreen({
    super.key,
    required this.profileService,
    required this.strings,
    required this.onProfileChosen,
  });

  final ProfileService profileService;
  final AppStrings strings;
  final VoidCallback onProfileChosen;

  @override
  State<ProfileSelectScreen> createState() => _ProfileSelectScreenState();
}

class _ProfileSelectScreenState extends State<ProfileSelectScreen> {
  bool _manageMode = false;

  static const List<int> _palette = <int>[
    0xFF3B82F6, // Kobalt
    0xFF10B981, // Zumrut
    0xFFF59E0B, // Kehribar
    0xFFEF4444, // Kirmizi
    0xFF0EA5E9, // Buz Mavisi
    0xFF475569, // Arduvaz
  ];

  Future<void> _onTileTap(UserProfile profile) async {
    if (_manageMode) {
      await _openEditorDialog(existing: profile);
      return;
    }
    if (!profile.hasPin) {
      await widget.profileService.selectProfile(profile.id);
      widget.onProfileChosen();
      return;
    }
    final TextEditingController pinCtrl = TextEditingController();
    String? error;
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext ctx, StateSetter setDlg) {
            return AlertDialog(
              backgroundColor: ExonColors.surface,
              title: Text('${profile.displayName} — PIN'),
              content: TextField(
                controller: pinCtrl,
                obscureText: true,
                autofocus: true,
                keyboardType: TextInputType.number,
                maxLength: 6,
                decoration: InputDecoration(hintText: 'PIN', errorText: error),
                onSubmitted: (_) async {
                  final bool valid = await widget.profileService
                      .selectProfile(profile.id, pin: pinCtrl.text);
                  if (valid && ctx.mounted) {
                    Navigator.of(ctx).pop(true);
                  } else {
                    setDlg(() => error = 'Hatalı PIN.');
                  }
                },
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: const Text('Vazgeç'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    final bool valid = await widget.profileService
                        .selectProfile(profile.id, pin: pinCtrl.text);
                    if (valid && ctx.mounted) {
                      Navigator.of(ctx).pop(true);
                    } else {
                      setDlg(() => error = 'Hatalı PIN.');
                    }
                  },
                  child: const Text('Giriş'),
                ),
              ],
            );
          },
        );
      },
    );
    pinCtrl.dispose();
    if (ok == true) widget.onProfileChosen();
  }

  Future<void> _openEditorDialog({UserProfile? existing}) async {
    final TextEditingController nameCtrl =
        TextEditingController(text: existing?.displayName ?? '');
    final TextEditingController photoCtrl =
        TextEditingController(text: existing?.avatarImagePath ?? '');
    final TextEditingController pinCtrl = TextEditingController();
    int selectedColor = existing?.avatarColorHex ?? _palette.first;
    bool clearPin = false;

    await showDialog<void>(
      context: context,
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext ctx, StateSetter setDlg) {
            final bool canDelete =
                existing != null && widget.profileService.profiles.length > 1;
            return AlertDialog(
              backgroundColor: ExonColors.surface,
              title: Text(
                existing == null
                    ? widget.strings.addProfile
                    : widget.strings.editProfile,
              ),
              content: SizedBox(
                width: 420,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    TextField(
                      controller: nameCtrl,
                      autofocus: true,
                      decoration: const InputDecoration(
                        labelText: 'Kullanıcı Adı',
                        hintText: 'Örn. Ahmet',
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Avatar Rengi',
                      style: TextStyle(
                        fontSize: 12,
                        color: ExonColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 10,
                      children: <Widget>[
                        for (final int hex in _palette)
                          InkWell(
                            onTap: () => setDlg(() => selectedColor = hex),
                            borderRadius: BorderRadius.circular(999),
                            child: Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Color(hex),
                                border: Border.all(
                                  color: selectedColor == hex
                                      ? Colors.white
                                      : Colors.transparent,
                                  width: 2.5,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: photoCtrl,
                      decoration: InputDecoration(
                        labelText: 'Profil Fotoğrafı Dosya Yolu (Opsiyonel)',
                        hintText: 'C:\\Users\\...\\avatar.png',
                        suffixIcon: photoCtrl.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.close, size: 18),
                                onPressed: () => setDlg(photoCtrl.clear),
                              )
                            : null,
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: pinCtrl,
                      obscureText: true,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      decoration: InputDecoration(
                        labelText: existing?.hasPin == true
                            ? 'Yeni PIN (Değiştirmek için)'
                            : 'Opsiyonel PIN',
                      ),
                    ),
                    if (existing?.hasPin == true)
                      CheckboxListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        value: clearPin,
                        title: const Text(
                          'Mevcut PIN korumasını kaldır',
                          style: TextStyle(fontSize: 12.5),
                        ),
                        onChanged: (bool? v) =>
                            setDlg(() => clearPin = v ?? false),
                      ),
                  ],
                ),
              ),
              actions: <Widget>[
                if (canDelete)
                  TextButton(
                    onPressed: () async {
                      await widget.profileService.deleteProfile(existing.id);
                      if (ctx.mounted) Navigator.of(ctx).pop();
                    },
                    style: TextButton.styleFrom(foregroundColor: ExonColors.err),
                    child: const Text('Profili Sil'),
                  ),
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Vazgeç'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    final String name = nameCtrl.text.trim();
                    if (name.isEmpty) return;
                    final String photo = photoCtrl.text.trim();
                    final String pin = pinCtrl.text.trim();
                    if (existing == null) {
                      await widget.profileService.createProfile(
                        displayName: name,
                        avatarColorHex: selectedColor,
                        avatarImagePath: photo.isNotEmpty ? photo : null,
                        pin: pin.isNotEmpty ? pin : null,
                      );
                    } else {
                      await widget.profileService.updateProfile(
                        profileId: existing.id,
                        displayName: name,
                        avatarColorHex: selectedColor,
                        avatarImagePath: photo.isNotEmpty ? photo : null,
                        clearAvatarImage: photo.isEmpty,
                        newPin: pin.isNotEmpty ? pin : null,
                        clearPin: clearPin,
                      );
                    }
                    if (ctx.mounted) Navigator.of(ctx).pop();
                  },
                  child: const Text('Kaydet'),
                ),
              ],
            );
          },
        );
      },
    );
    nameCtrl.dispose();
    photoCtrl.dispose();
    pinCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ExonColors.bg0,
      body: AnimatedBuilder(
        animation: widget.profileService,
        builder: (BuildContext context, Widget? _) {
          final List<UserProfile> profiles = widget.profileService.profiles;
          return SafeArea(
            child: Column(
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 22),
                  child: Row(
                    children: <Widget>[
                      const ExonLogoMark(size: 28),
                      const SizedBox(width: 10),
                      const Text(
                        'EXONCORE',
                        style: TextStyle(
                          fontSize: 16,
                          letterSpacing: 3.6,
                          fontWeight: FontWeight.w800,
                          color: ExonColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(
                            _manageMode
                                ? widget.strings.manageProfiles
                                : widget.strings.whoIsPlaying,
                            style: const TextStyle(
                              fontSize: 42,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.6,
                              color: ExonColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 40),
                          Wrap(
                            spacing: 28,
                            runSpacing: 28,
                            alignment: WrapAlignment.center,
                            children: <Widget>[
                              for (int idx = 0; idx < profiles.length; idx++)
                                _NetflixProfileTile(
                                  profile: profiles[idx],
                                  manageMode: _manageMode,
                                  autofocus: idx == 0,
                                  onTap: () => _onTileTap(profiles[idx]),
                                ),
                              _NetflixAddTile(
                                label: widget.strings.addProfile,
                                onTap: () => _openEditorDialog(),
                              ),
                            ],
                          ),
                          const SizedBox(height: 44),
                          OutlinedButton(
                            onPressed: () =>
                                setState(() => _manageMode = !_manageMode),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 28,
                                vertical: 14,
                              ),
                              side: BorderSide(
                                color: _manageMode
                                    ? ExonColors.accent
                                    : ExonColors.line2,
                              ),
                              foregroundColor: _manageMode
                                  ? ExonColors.textPrimary
                                  : ExonColors.textSecondary,
                            ),
                            child: Text(
                              _manageMode
                                  ? widget.strings.doneManaging
                                  : widget.strings.manageProfiles,
                              style: const TextStyle(
                                letterSpacing: 1.4,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _NetflixProfileTile extends StatefulWidget {
  const _NetflixProfileTile({
    required this.profile,
    required this.manageMode,
    required this.onTap,
    this.autofocus = false,
  });

  final UserProfile profile;
  final bool manageMode;
  final VoidCallback onTap;
  final bool autofocus;

  @override
  State<_NetflixProfileTile> createState() => _NetflixProfileTileState();
}

class _NetflixProfileTileState extends State<_NetflixProfileTile> {
  bool _hover = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final bool active = _hover || _focused;
    final bool hasPhoto = widget.profile.avatarImagePath != null &&
        widget.profile.avatarImagePath!.isNotEmpty &&
        File(widget.profile.avatarImagePath!).existsSync();
    final Color tileColor = Color(widget.profile.avatarColorHex);

    return FocusableActionDetector(
      autofocus: widget.autofocus,
      onShowHoverHighlight: (bool v) => setState(() => _hover = v),
      onShowFocusHighlight: (bool v) => setState(() => _focused = v),
      actions: <Type, Action<Intent>>{
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            widget.onTap();
            return null;
          },
        ),
      },
      child: GestureDetector(
        onTap: widget.onTap,
        child: SizedBox(
          width: 156,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              AnimatedScale(
                scale: active ? 1.07 : 1.0,
                duration: const Duration(milliseconds: 170),
                curve: Curves.easeOutCubic,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: 148,
                  height: 148,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: <Color>[
                        tileColor,
                        Color.lerp(tileColor, ExonColors.bg0, 0.45)!,
                      ],
                    ),
                    border: Border.all(
                      color: active ? ExonColors.accent : ExonColors.line2,
                      width: active ? 3.5 : 1.5,
                    ),
                    boxShadow: active
                        ? const <BoxShadow>[
                            BoxShadow(
                              color: ExonColors.accentRing,
                              spreadRadius: 4,
                            ),
                          ]
                        : null,
                  ),
                    clipBehavior: Clip.antiAlias,
                    child: Stack(
                      fit: StackFit.expand,
                      children: <Widget>[
                        if (hasPhoto)
                          Image.file(
                            File(widget.profile.avatarImagePath!),
                            fit: BoxFit.cover,
                          )
                        else
                          Center(
                            child: Text(
                              widget.profile.initials,
                              style: const TextStyle(
                                fontSize: 48,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                                letterSpacing: 1,
                              ),
                            ),
                          ),
                        if (widget.manageMode)
                          const ColoredBox(
                            color: Color(0x990D0F12),
                            child: Center(
                              child: Icon(
                                Icons.edit_outlined,
                                size: 36,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        if (widget.profile.hasPin && !widget.manageMode)
                          const Positioned(
                            right: 8,
                            bottom: 8,
                            child: Icon(
                              Icons.lock_outline,
                              size: 16,
                              color: Colors.white70,
                            ),
                          ),
                      ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                widget.profile.displayName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                  color: active
                      ? ExonColors.textPrimary
                      : ExonColors.textSecondary,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                formatPlayDuration(widget.profile.totalPlaySeconds()),
                style: const TextStyle(
                  fontSize: 12,
                  color: ExonColors.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NetflixAddTile extends StatefulWidget {
  const _NetflixAddTile({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  State<_NetflixAddTile> createState() => _NetflixAddTileState();
}

class _NetflixAddTileState extends State<_NetflixAddTile> {
  bool _hover = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final bool active = _hover || _focused;
    return FocusableActionDetector(
      onShowHoverHighlight: (bool v) => setState(() => _hover = v),
      onShowFocusHighlight: (bool v) => setState(() => _focused = v),
      actions: <Type, Action<Intent>>{
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            widget.onTap();
            return null;
          },
        ),
      },
      child: GestureDetector(
        onTap: widget.onTap,
        child: SizedBox(
          width: 156,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              AnimatedScale(
                scale: active ? 1.07 : 1.0,
                duration: const Duration(milliseconds: 170),
                child: Container(
                  width: 148,
                  height: 148,
                  decoration: BoxDecoration(
                    color: active ? ExonColors.surface2 : ExonColors.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: active ? ExonColors.accent : ExonColors.line2,
                      width: active ? 3 : 1.5,
                    ),
                    boxShadow: active
                        ? const <BoxShadow>[
                            BoxShadow(
                              color: ExonColors.accentRing,
                              spreadRadius: 4,
                            ),
                          ]
                        : null,
                  ),
                  child: Icon(
                    Icons.add,
                    size: 52,
                    color: active
                        ? ExonColors.textPrimary
                        : ExonColors.textSecondary,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                widget.label,
                style: TextStyle(
                  fontSize: 16,
                  color: active
                      ? ExonColors.textPrimary
                      : ExonColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
