import 'package:flutter/foundation.dart';

class NavigationProvider extends ChangeNotifier {
  String _currentScreen = 'dashboard';

  String get currentScreen => _currentScreen;

  void setCurrentScreen(String screen) {
    _currentScreen = screen;
    notifyListeners();
  }
}