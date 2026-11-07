import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum AppTab { home, pills, contacts, more }

/// Lets code outside the widget tree (a notification tap) close pushed
/// screens and land on a tab.
final appNavigatorKey = GlobalKey<NavigatorState>();

final tabProvider = NotifierProvider<TabNotifier, AppTab>(TabNotifier.new);

class TabNotifier extends Notifier<AppTab> {
  @override
  AppTab build() => AppTab.home;

  void go(AppTab t) => state = t;
}
