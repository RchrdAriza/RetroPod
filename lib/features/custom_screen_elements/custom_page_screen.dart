import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:retropod/core/extensions/build_context_extensions.dart';
import 'package:retropod/core/extensions/go_router_extensions.dart';
import 'package:retropod/features/device/models/device_action.dart';
import 'package:retropod/features/device/services/device_buttons_service_provider.dart';

mixin CustomPageScreen<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  abstract final String routeName;
  abstract final List displayItems;
  late final PageController pageController;
  final double viewPortFraction = 1;
  final int initialPage = 0;
  double currentPage = 0;
  int selectedDisplayItem = 0;
  int _targetPage = 0;
  bool _isAnimatingToTarget = false;

  void onSelectPressed();

  void onSelectLongPress() {}

  Future<void> scrollForward() async {
    if (displayItems.isEmpty) {
      return;
    }
    final int nextPage = (_targetPage + 1).clamp(0, displayItems.length - 1);
    if (nextPage == _targetPage) {
      return;
    }
    _animateToTargetPage(nextPage);
  }

  Future<void> scrollBackward() async {
    if (displayItems.isEmpty) {
      return;
    }
    final int prevPage = (_targetPage - 1).clamp(0, displayItems.length - 1);
    if (prevPage == _targetPage) {
      return;
    }
    _animateToTargetPage(prevPage);
  }

  void _animateToTargetPage(int target) {
    _targetPage = target;
    _isAnimatingToTarget = true;
    unawaited(
      pageController
          .animateToPage(
            target,
            duration: const Duration(milliseconds: 140),
            curve: Curves.easeOutCubic,
          )
          .whenComplete(() {
            if (mounted && _targetPage == target) {
              _isAnimatingToTarget = false;
            }
          }),
    );
  }

  void onMenuButtonPressed() {
    context.pop();
  }

  Future<void> seekForward() async {
    await scrollForward();
  }

  Future<void> seekBackward() async {
    await scrollBackward();
  }

  Future<void> rotateForward() async {
    await scrollForward();
  }

  Future<void> rotateBackward() async {
    await scrollBackward();
  }

  void seekForwardLongPress() {}

  void seekBackwardLongPress() {}

  void onLongPressEnd() {}

  Future<void> deviceControlHandler(_, DeviceAction? newState) async {
    if (newState == null || context.router.locationNamed != routeName) {
      return;
    }
    switch (newState) {
      case DeviceAction.menu:
        onMenuButtonPressed();
        break;
      case DeviceAction.select:
        onSelectPressed();
        break;
      case DeviceAction.selectLongPress:
        onSelectLongPress();
        break;
      case DeviceAction.rotateForward:
        await rotateForward();
        break;
      case DeviceAction.rotateBackward:
        await rotateBackward();
        break;
      case DeviceAction.seekForward:
        await seekForward();
        break;
      case DeviceAction.seekBackward:
        await seekBackward();
        break;
      case DeviceAction.seekForwardLongPress:
        seekForwardLongPress();
        break;
      case DeviceAction.seekBackwardLongPress:
        seekBackwardLongPress();
        break;
      case DeviceAction.playPause:
        break;
      case DeviceAction.longPressEnd:
        onLongPressEnd();
        break;
    }
  }

  void _updatePage() {
    if (displayItems.isEmpty) {
      return;
    }
    setState(() {
      currentPage = pageController.page ?? currentPage;
      selectedDisplayItem = currentPage.round().clamp(
        0,
        displayItems.length - 1,
      );
      if (!_isAnimatingToTarget) {
        _targetPage = selectedDisplayItem;
      }
    });
  }

  @override
  void initState() {
    _targetPage = initialPage;
    selectedDisplayItem = initialPage;
    currentPage = initialPage.toDouble();
    pageController = PageController(
      initialPage: initialPage,
      viewportFraction: viewPortFraction,
      keepPage: false,
    );
    pageController.addListener(_updatePage);
    super.initState();
    ref.listenManual(deviceButtonsServiceProvider, deviceControlHandler);
  }

  @override
  void dispose() {
    pageController.removeListener(_updatePage);
    pageController.dispose();
    super.dispose();
  }
}
