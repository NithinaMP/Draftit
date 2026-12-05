import 'package:flutter/foundation.dart';

/// Lets any screen switch the bottom-nav tab in MainShell.
class ShellTabController {
  ShellTabController._();

  static const int notes = 0;
  static const int examAi = 1;
  static const int career = 2;
  static const int settings = 3;

  static final ValueNotifier<int> index = ValueNotifier<int>(0);

  static void goTo(int tab) => index.value = tab;
}
