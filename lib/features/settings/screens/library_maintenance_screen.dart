import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:retropod/core/extensions/build_context_extensions.dart';
import 'package:retropod/core/extensions/go_router_extensions.dart';
import 'package:retropod/core/navigation/routes.dart';
import 'package:retropod/features/device/models/device_action.dart';
import 'package:retropod/features/device/services/device_buttons_service_provider.dart';
import 'package:retropod/features/settings/services/library_maintenance_service.dart';
import 'package:retropod/features/settings/widgets/about_list_tile.dart';
import 'package:retropod/features/status_bar/widgets/status_bar.dart';

class LibraryMaintenanceScreen extends ConsumerWidget {
  const LibraryMaintenanceScreen({super.key});

  String _formatMegabytes(int bytes) {
    final double mb = bytes / (1024 * 1024);
    return '${mb.toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final LibraryMaintenanceState state = ref.watch(libraryMaintenanceProvider);

    ref.listen(deviceButtonsServiceProvider, (prevState, newState) {
      if (newState == null ||
          context.router.locationNamed != Routes.libraryMaintenance.name) {
        return;
      }
      if (newState == DeviceAction.menu) {
        context.pop();
      } else if (newState == DeviceAction.select && !state.isRunning) {
        unawaited(
          ref.read(libraryMaintenanceProvider.notifier).runMaintenance(),
        );
      }
    });

    final int percent = (state.progress * 100).round();

    return CupertinoPageScaffold(
      child: Column(
        children: [
          StatusBar(title: Routes.libraryMaintenance.title(context)),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    state.statusMessage,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: CupertinoTheme.of(context).textTheme.textStyle
                        .copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: context.appPrimaryTextColor,
                        ),
                  ),
                  if (state.currentItem.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      state.currentItem,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: CupertinoTheme.of(context).textTheme.textStyle
                          .copyWith(
                            fontSize: 11,
                            color: context.appSecondaryTextColor,
                          ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: SizedBox(
                      height: 8,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          ColoredBox(
                            color: context.appSecondaryTextColor.withValues(
                              alpha: 0.25,
                            ),
                          ),
                          FractionallySizedBox(
                            alignment: Alignment.centerLeft,
                            widthFactor: state.isRunning
                                ? state.progress
                                : (state.phase ==
                                          LibraryMaintenancePhase.completed
                                      ? 1.0
                                      : 0.0),
                            child: const ColoredBox(
                              color: CupertinoColors.activeBlue,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    state.totalCount > 0
                        ? '${state.processedCount} / ${state.totalCount} • $percent%'
                        : '$percent%',
                    style: CupertinoTheme.of(context).textTheme.textStyle
                        .copyWith(
                          fontSize: 11,
                          color: context.appSecondaryTextColor,
                        ),
                  ),
                  const SizedBox(height: 8),
                  AboutListTile(
                    titleText: 'Repetidas borradas',
                    valueText:
                        '${state.duplicatesDeleted} / ${state.duplicatesFound}',
                  ),
                  AboutListTile(
                    titleText: 'Conservadas de Spotube',
                    valueText: '${state.spotubeKeptCount}',
                  ),
                  AboutListTile(
                    titleText: 'Espacio liberado',
                    valueText: _formatMegabytes(state.spaceFreedBytes),
                  ),
                  AboutListTile(
                    titleText: 'Carátulas actualizadas',
                    valueText: '${state.coversUpdated}',
                  ),
                  AboutListTile(
                    titleText: 'Sin encontrar',
                    valueText: '${state.coversFailed}',
                  ),
                  if (state.errorMessage != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      state.errorMessage!,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: CupertinoTheme.of(context).textTheme.textStyle
                          .copyWith(
                            fontSize: 11,
                            color: CupertinoColors.destructiveRed,
                          ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  CupertinoButton.filled(
                    padding: const EdgeInsets.symmetric(
                      vertical: 8,
                      horizontal: 12,
                    ),
                    onPressed: state.isRunning
                        ? null
                        : () {
                            unawaited(
                              ref
                                  .read(libraryMaintenanceProvider.notifier)
                                  .runMaintenance(),
                            );
                          },
                    child: Text(
                      state.isRunning
                          ? 'Procesando...'
                          : (state.phase == LibraryMaintenancePhase.completed
                                ? 'Ejecutar de nuevo'
                                : 'Iniciar limpieza y carátulas'),
                      style: const TextStyle(fontSize: 12),
                    ),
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
