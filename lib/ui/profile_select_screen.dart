import 'package:flutter/material.dart';

import '../models/profile.dart';
import '../services/profile_service.dart';
import '../theme/exon_theme.dart';

/// "Kim oynuyor?" profil secim, ekleme, duzenleme, silme ve PIN ekrani.
class ProfileSelectScreen extends StatefulWidget {
  const ProfileSelectScreen({
    super.key,
    required this.profileService,
    required this.onProfileChosen,
  });

  final ProfileService profileService;
  final VoidCallback onProfileChosen;

  @override
  State<ProfileSelectScreen> createState() => _ProfileSelectScreenState();
}

class _ProfileSelectScreenState extends State<ProfileSelectScreen> {
  Future<void> _selectProfile(UserProfile profile) async {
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
          builder: (BuildContext ctx, StateSetter setDlgState) {
            return AlertDialog(
              backgroundColor: ExonColors.surface,
              title: Text('${profile.displayName} — PIN Girin'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  TextField(
                    controller: pinCtrl,
                    obscureText: true,
                    autofocus: true,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    decoration: InputDecoration(
                      hintText: 'PIN',
                      errorText: error,
                    ),
                    onSubmitted: (_) async {
                      final bool valid = await widget.profileService
                          .selectProfile(profile.id, pin: pinCtrl.text);
                      if (valid && ctx.mounted) {
                        Navigator.of(ctx).pop(true);
                      } else {
                        setDlgState(() => error = 'Hatali PIN.');
                      }
                    },
                  ),
                ],
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: const Text('Vazgec'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    final bool valid = await widget.profileService
                        .selectProfile(profile.id, pin: pinCtrl.text);
                    if (valid && ctx.mounted) {
                      Navigator.of(ctx).pop(true);
                    } else {
                      setDlgState(() => error = 'Hatali PIN.');
                    }
                  },
                  child: const Text('Giris Yap'),
                ),
              ],
            );
          },
        );
      },
    );
    pinCtrl.dispose();
    if (ok == true) {
      widget.onProfileChosen();
    }
  }

  Future<void> _openCreateDialog() async {
    final TextEditingController nameCtrl = TextEditingController();
    final TextEditingController pinCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (BuildContext ctx) {
        return AlertDialog(
          backgroundColor: ExonColors.surface,
          title: const Text('Yeni Profil Olustur'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TextField(
                controller: nameCtrl,
                autofocus: true,
                decoration: const InputDecoration(hintText: 'Profil adi (orn. Ahmet)'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: pinCtrl,
                obscureText: true,
                keyboardType: TextInputType.number,
                maxLength: 6,
                decoration: const InputDecoration(hintText: 'Opsiyonel PIN (bos birakilabilir)'),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Vazgec'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty) return;
                await widget.profileService.createProfile(
                  displayName: nameCtrl.text,
                  pin: pinCtrl.text.trim().isEmpty ? null : pinCtrl.text.trim(),
                );
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              child: const Text('Olustur'),
            ),
          ],
        );
      },
    );
    nameCtrl.dispose();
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
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 880),
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      'Kim oynuyor?',
                      style: Theme.of(context).textTheme.displaySmall,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Her hesabin kutuphanesi, kayitlari ve oynama suresi ayri saklanir.',
                      style: TextStyle(color: ExonColors.textSecondary),
                    ),
                    const SizedBox(height: 36),
                    Wrap(
                      spacing: 20,
                      runSpacing: 20,
                      alignment: WrapAlignment.center,
                      children: <Widget>[
                        for (final UserProfile p in profiles)
                          _ProfileCard(
                            profile: p,
                            onTap: () => _selectProfile(p),
                            onDelete: profiles.length > 1
                                ? () => widget.profileService.deleteProfile(p.id)
                                : null,
                          ),
                        _AddProfileCard(onTap: _openCreateDialog),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({
    required this.profile,
    required this.onTap,
    this.onDelete,
  });

  final UserProfile profile;
  final VoidCallback onTap;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: 176,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: ExonColors.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: ExonColors.line),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: ExonColors.surface2,
                border: Border.all(color: ExonColors.line2),
              ),
              alignment: Alignment.center,
              child: Text(
                profile.initials,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: ExonColors.accentText,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              profile.displayName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: ExonColors.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Toplam: ${formatPlayDuration(profile.totalPlaySeconds())}',
              style: const TextStyle(fontSize: 12, color: ExonColors.textMuted),
            ),
            if (profile.hasPin) ...<Widget>[
              const SizedBox(height: 6),
              const Text(
                'PIN Korumali',
                style: TextStyle(fontSize: 11, color: ExonColors.accentText),
              ),
            ],
            if (onDelete != null) ...<Widget>[
              const SizedBox(height: 8),
              TextButton(
                onPressed: onDelete,
                style: TextButton.styleFrom(
                  foregroundColor: ExonColors.err,
                  visualDensity: VisualDensity.compact,
                ),
                child: const Text('Sil', style: TextStyle(fontSize: 12)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AddProfileCard extends StatelessWidget {
  const _AddProfileCard({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: 176,
        height: 184,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: ExonColors.bg1,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: ExonColors.line2),
        ),
        child: const Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Icon(Icons.add, size: 32, color: ExonColors.textSecondary),
            SizedBox(height: 12),
            Text(
              'Yeni Profil',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: ExonColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
