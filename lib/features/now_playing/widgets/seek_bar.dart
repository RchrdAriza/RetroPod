import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:retropod/core/constants/app_palette.dart';
import 'package:retropod/core/services/audio_player_service.dart';

class SeekBar extends ConsumerWidget {
  final double max;
  final double value;
  final Future<void> Function(int seconds)? onSeek;

  const SeekBar({
    super.key,
    required this.max,
    required this.value,
    this.onSeek,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDarkTheme =
        CupertinoTheme.of(context).brightness == Brightness.dark;
    final inactiveGradientColors = isDarkTheme
        ? const [
            AppPalette.darkSliderGradientColor1,
            AppPalette.darkSliderGradientColor2,
          ]
        : const [
            AppPalette.inActiveSliderGradientColor1,
            AppPalette.inActiveSliderGradientColor2,
          ];
    final borderColor = isDarkTheme
        ? AppPalette.darkSliderBorderColor
        : AppPalette.sliderBorderColor;
    final progressShadowColor = isDarkTheme
        ? AppPalette.darkNowProgressBarShadowColor
        : AppPalette.nowProgressBarShadowColor;

    final double safeMax = max > 0 ? max : 1.0;

    return Expanded(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final double safeWidth = constraints.maxWidth > 0
              ? constraints.maxWidth
              : 1.0;
          final double ratio = (value / safeMax).clamp(0.0, 1.0);
          return Stack(
            clipBehavior: Clip.none,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: GestureDetector(
                  onTapDown: (tapDownDetails) async {
                    final double tapRatio =
                        (tapDownDetails.localPosition.dx / safeWidth).clamp(
                          0.0,
                          1.0,
                        );
                    final int targetSeekValue = (tapRatio * safeMax).floor();
                    if (onSeek != null) {
                      await onSeek!(targetSeekValue);
                    } else {
                      await ref
                          .read(audioPlayerServiceProvider.notifier)
                          .seekToDuration(targetSeekValue);
                    }
                  },
                  child: SizedBox(
                    height: 20,
                    width: constraints.maxWidth,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: inactiveGradientColors,
                        ),
                        border: Border.all(color: borderColor),
                      ),
                    ),
                  ),
                ),
              ),
              IgnorePointer(
                child: AnimatedContainer(
                  height: 20,
                  width: ratio * constraints.maxWidth,
                  margin: const EdgeInsets.symmetric(horizontal: 8),
                  duration: const Duration(milliseconds: 10),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        AppPalette.nowProgressBarGradientColor1,
                        AppPalette.nowProgressBarGradientColor2,
                        AppPalette.nowProgressBarGradientColor1,
                        AppPalette.nowProgressBarGradientColor3,
                        AppPalette.nowProgressBarGradientColor4,
                        AppPalette.nowProgressBarGradientColor5,
                        AppPalette.nowProgressBarGradientColor6,
                        AppPalette.nowProgressBarGradientColor7,
                        AppPalette.nowProgressBarGradientColor8,
                      ],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: progressShadowColor,
                        spreadRadius: 1,
                        blurRadius: 2,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
