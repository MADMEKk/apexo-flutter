import 'package:apexo/core/observable.dart';
import 'package:apexo/services/launch.dart';
import 'package:apexo/services/offline_login.dart';
import 'package:apexo/services/local_auth.dart';
import 'package:apexo/utils/logger.dart';
import 'package:fluent_ui/fluent_ui.dart';

class _LoginScreenState {
  final emailField = TextEditingController();
  final passwordField = TextEditingController();
  final loginError = ObservableState("");
  final loadingIndicator = ObservableState("");
  final selectedTab = ObservableState(0);
  final obscureText = ObservableState(true);

  void finishedLoginProcess([String error = ""]) {
    loadingIndicator("");
    loginError(error);
  }

  void resetButton() async {
    loginError("");
    loadingIndicator("Resetting password");
    try {
      // Check if user exists
      final email = emailField.text;
      if (email.isEmpty) {
        loginError("Please enter your email address.");
        loadingIndicator("");
        return;
      }
      
      // In offline mode, we can't actually send reset emails
      // Instead, we'll show instructions for contacting the admin
      loginError("In offline mode, please contact your system administrator to reset your password.");
      loadingIndicator("");
    } catch (e, s) {
      logger("Error during resetting password: $e", s);
      loginError("Error while resetting password: $e");
      loadingIndicator("");
    }
  }

  void loginButton() {
    String email = emailField.text;
    String password = passwordField.text;
    
    if (email.isEmpty || password.isEmpty) {
      loginError("Please enter both email and password");
      return;
    }
    
    offlineLogin.activate(email, password);
  }

  _LoginScreenState() {
    Future.delayed(const Duration(milliseconds: 300), () {
      if (launch.isDemo) {
        // For demo mode, use demo credentials
        emailField.text = "demo@clinic.local";
        passwordField.text = "demo123";
        loginButton();
      }
    });
  }
}

final loginCtrl = _LoginScreenState();
