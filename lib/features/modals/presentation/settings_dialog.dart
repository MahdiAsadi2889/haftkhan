import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/l10n/persian_utils.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/sync/game_notifier.dart';
import '../../menu/presentation/widgets/persian_ornaments.dart';

class SettingsDialog extends ConsumerStatefulWidget {
  const SettingsDialog({super.key, required this.onClose});

  final VoidCallback onClose;

  @override
  ConsumerState<SettingsDialog> createState() => _SettingsDialogState();
}

class _SettingsDialogState extends ConsumerState<SettingsDialog> {
  late final TextEditingController _nameController;
  bool _confirmReset = false;

  @override
  void initState() {
    super.initState();
    final currentName = ref.read(gameNotifierProvider).snapshot.player.displayName;
    _nameController = TextEditingController(text: currentName);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final gameState = ref.watch(gameNotifierProvider);
    final player = gameState.snapshot.player;
    final notifier = ref.read(gameNotifierProvider.notifier);
    final sound = ref.read(soundEngineProvider);

    final soundPct = (player.soundVolume * 100).round();
    final musicPct = (player.musicVolume * 100).round();

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 540),
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.parchment,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: AppColors.saffron.withValues(alpha: 0.55),
              width: 1.8,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x73091326),
                blurRadius: 28,
                offset: Offset(0, 12),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppColors.lapis, AppColors.lapisMid, AppColors.lapisDark],
                  ),
                  border: Border(
                    bottom: BorderSide(color: AppColors.saffron.withValues(alpha: 0.45)),
                  ),
                ),
                child: Row(
                  children: [
                    const ShamsehEmblem(size: 22, color: AppColors.amberLight),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'تنظیمات بازی',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () {
                        sound.playTap();
                        widget.onClose();
                      },
                      tooltip: 'بستن',
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.white.withValues(alpha: 0.12),
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),

              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Display name
                      const Text(
                        'نام پهلوان (بدون نیاز به ثبت‌نام)',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.bold,
                          color: AppColors.slateMuted,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _nameController,
                              maxLength: 32,
                              decoration: InputDecoration(
                                counterText: '',
                                isDense: true,
                                filled: true,
                                fillColor: Colors.white,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                    color: AppColors.lapis.withValues(alpha: 0.2),
                                  ),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(color: AppColors.saffron),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton(
                            onPressed: () async {
                              sound.playTap();
                              await notifier.updateDisplayName(_nameController.text);
                              if (!mounted) return;
                              final saved = ref.read(gameNotifierProvider).snapshot.player.displayName;
                              _nameController.text = saved;
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.lapis,
                              foregroundColor: Colors.white,
                              minimumSize: const Size(86, 46),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Text('ذخیره نام', style: TextStyle(fontSize: 13)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Audio controls
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.sandstone,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.saffron.withValues(alpha: 0.25)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'تنظیمات مستقل موسیقی حماسی و افکت صوتی',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.bold,
                                color: AppColors.lapis,
                              ),
                            ),
                            const SizedBox(height: 12),
                            _AudioControlTile(
                              icon: Icons.volume_up_rounded,
                              label: 'افکت صوتی',
                              enabled: player.soundEnabled,
                              activeColor: AppColors.turquoise,
                              volumePct: soundPct,
                              volumeLabel: 'بلندی افکت',
                              onToggle: () => notifier.updateAudioSettings(
                                soundEnabled: !player.soundEnabled,
                                musicEnabled: player.musicEnabled,
                              ),
                              onVolumeChanged: (v) => notifier.updateAudioVolumes(
                                soundVolume: v,
                                musicVolume: player.musicVolume,
                              ),
                            ),
                            const SizedBox(height: 10),
                            _AudioControlTile(
                              icon: Icons.music_note_rounded,
                              label: 'موسیقی حماسی',
                              enabled: player.musicEnabled,
                              activeColor: AppColors.saffron,
                              volumePct: musicPct,
                              volumeLabel: 'بلندی موسیقی',
                              onToggle: () => notifier.updateAudioSettings(
                                soundEnabled: player.soundEnabled,
                                musicEnabled: !player.musicEnabled,
                              ),
                              onVolumeChanged: (v) => notifier.updateAudioVolumes(
                                soundVolume: player.soundVolume,
                                musicVolume: v,
                              ),
                            ),
                            const SizedBox(height: 10),
                            const Text(
                              'موسیقی پس‌زمینه در دستگاه چهارگاه/همایون با شبیه‌سازی زنده سازهای تنبور، دف، دهل و زهی به‌صورت کامل و آفلاین درون گوشی تولید و اجرا می‌شود.',
                              style: TextStyle(
                                fontSize: 11.5,
                                height: 1.55,
                                color: AppColors.slateMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Offline & Sync card
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.sandstone,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: AppColors.lapis.withValues(alpha: 0.12),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              gameState.isOnline
                                  ? Icons.cloud_done_rounded
                                  : Icons.cloud_off_rounded,
                              color: gameState.isOnline
                                  ? AppColors.turquoise
                                  : AppColors.saffronDark,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    gameState.isOnline
                                        ? 'متصل · ذخیره خودکار ابری و آفلاین'
                                        : 'حالت آفلاین · ذخیره محلی فعال',
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.lapis,
                                    ),
                                  ),
                                  Text(
                                    gameState.pendingCount > 0
                                        ? '${toPersianDigits(gameState.pendingCount)} تغییر در صف همگام‌سازی'
                                        : 'تمام پیشرفت شما ذخیره شده است',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: AppColors.slateMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: (!gameState.isOnline || gameState.isSyncing)
                                  ? null
                                  : () {
                                      sound.playTap();
                                      notifier.flushSyncQueue();
                                    },
                              style: OutlinedButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: AppColors.lapis,
                                minimumSize: const Size(96, 40),
                                padding: const EdgeInsets.symmetric(horizontal: 10),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              icon: const Icon(Icons.refresh_rounded, size: 16),
                              label: const Text('همگام‌سازی', style: TextStyle(fontSize: 12)),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Child safety banner
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.turquoise.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: AppColors.turquoise.withValues(alpha: 0.25),
                          ),
                        ),
                        child: const Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.verified_user_rounded, color: AppColors.turquoise, size: 20),
                            SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'محیط امن کودک (۷ تا ۱۳ سال): بدون تبلیغات، بدون خرید درون‌برنامه‌ای، و با تفکیک دقیق داستان ساده‌شده کودکانه از روایت اصیل شاهنامه فردوسی.',
                                style: TextStyle(
                                  fontSize: 12,
                                  height: 1.6,
                                  color: AppColors.lapis,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Divider(height: 1),
                      const SizedBox(height: 8),

                      // 2-step reset
                      if (!_confirmReset)
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            onPressed: () {
                              sound.playTap();
                              setState(() => _confirmReset = true);
                            },
                            style: TextButton.styleFrom(
                              foregroundColor: Colors.red.shade700,
                            ),
                            icon: const Icon(Icons.delete_outline_rounded, size: 18),
                            label: const Text(
                              'پاک کردن پیشرفت و شروع از خوان اول',
                              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                            ),
                          ),
                        )
                      else
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.red.shade50,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.red.shade200),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'آیا مطمئن هستید که تمام ستاره‌ها و خوان‌ها بازنشانی شوند؟',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.red.shade900,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  OutlinedButton(
                                    onPressed: () => setState(() => _confirmReset = false),
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor: Colors.white,
                                      foregroundColor: AppColors.lapis,
                                      minimumSize: const Size(80, 38),
                                    ),
                                    child: const Text('انصراف', style: TextStyle(fontSize: 12)),
                                  ),
                                  const SizedBox(width: 8),
                                  ElevatedButton(
                                    onPressed: () async {
                                      sound.playTap();
                                      await notifier.resetProgress();
                                      if (mounted) {
                                        setState(() => _confirmReset = false);
                                      }
                                    },
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.red.shade600,
                                      foregroundColor: Colors.white,
                                      minimumSize: const Size(120, 38),
                                    ),
                                    child: const Text(
                                      'بله، بازنشانی شود',
                                      style: TextStyle(fontSize: 12),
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
            ],
          ),
        ),
      ),
    );
  }
}

class _AudioControlTile extends StatelessWidget {
  const _AudioControlTile({
    required this.icon,
    required this.label,
    required this.enabled,
    required this.activeColor,
    required this.volumePct,
    required this.volumeLabel,
    required this.onToggle,
    required this.onVolumeChanged,
  });

  final IconData icon;
  final String label;
  final bool enabled;
  final Color activeColor;
  final int volumePct;
  final String volumeLabel;
  final VoidCallback onToggle;
  final ValueChanged<double> onVolumeChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.lapis.withValues(alpha: 0.1)),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: onToggle,
            borderRadius: BorderRadius.circular(10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: enabled ? activeColor : AppColors.sandstone,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: enabled ? activeColor : AppColors.lapis.withValues(alpha: 0.15),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(
                        icon,
                        size: 18,
                        color: enabled ? Colors.white : AppColors.slateMuted,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        label,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.bold,
                          color: enabled ? Colors.white : AppColors.slateMuted,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    enabled ? 'روشن' : 'خاموش',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: enabled ? Colors.white : AppColors.slateMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                volumeLabel,
                style: const TextStyle(fontSize: 11.5, color: AppColors.slateMuted),
              ),
              Text(
                '${toPersianDigits(volumePct)}٪',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.bold,
                  color: AppColors.lapis,
                ),
              ),
            ],
          ),
          Slider(
            value: (volumePct / 100.0).clamp(0.0, 1.0),
            onChanged: enabled ? onVolumeChanged : null,
            activeColor: activeColor,
          ),
        ],
      ),
    );
  }
}
