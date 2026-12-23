import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../state/settings_provider.dart';
import 'theme.dart';

extension ContextX on BuildContext {
  ThemeData get theme => Theme.of(this);
  ColorScheme get cs => Theme.of(this).colorScheme;
  TextTheme get tt => Theme.of(this).textTheme;
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
  double get width => MediaQuery.sizeOf(this).width;

  /// Formats a USD amount in the selected currency. Use inside `build` only.
  String money(double usd) => Provider.of<SettingsProvider>(this).money(usd);

  /// Same as [money] but safe in callbacks (does not subscribe).
  String moneyNow(double usd) => Provider.of<SettingsProvider>(this, listen: false).money(usd);

  bool get multiVendor => Provider.of<SettingsProvider>(this).multiVendor;
  bool get multiVendorRead => Provider.of<SettingsProvider>(this, listen: false).multiVendor;

  Future<T?> push<T>(Widget page) => Navigator.of(this).push<T>(MaterialPageRoute(builder: (_) => page));
  Future<T?> pushReplacement<T>(Widget page) => Navigator.of(this).pushReplacement(MaterialPageRoute(builder: (_) => page));
  void pop<T>([T? result]) => Navigator.of(this).pop(result);

  void snack(String message, {bool error = false, SnackBarAction? action}) {
    final m = ScaffoldMessenger.of(this);
    m.hideCurrentSnackBar();
    m.showSnackBar(SnackBar(
      content: Row(children: [
        Icon(error ? Icons.error_outline : Icons.check_circle_outline, color: Colors.white, size: 20),
        const SizedBox(width: 10),
        Expanded(child: Text(message)),
      ]),
      backgroundColor: error ? AppColors.danger : AppColors.primaryDark,
      action: action,
      // one with a button would otherwise stay until it is pressed
      persist: false,
      dismissDirection: DismissDirection.horizontal,
      duration: const Duration(milliseconds: 2600),
    ));
  }
}

final _date = DateFormat('MMM d, yyyy');
final _dateTime = DateFormat('MMM d, yyyy · h:mm a');
final _time = DateFormat('h:mm a');

String fmtDate(DateTime d) => _date.format(d);
String fmtDateTime(DateTime d) => _dateTime.format(d);
String fmtTime(DateTime d) => _time.format(d);

String timeAgo(DateTime d) {
  final diff = DateTime.now().difference(d);
  if (diff.inSeconds < 60) return 'Just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
  if (diff.inHours < 24) return '${diff.inHours}h ago';
  if (diff.inDays < 7) return '${diff.inDays}d ago';
  return fmtDate(d);
}

String compactNumber(num n) => NumberFormat.compact().format(n);

String? validateEmail(String? v) {
  if (v == null || v.trim().isEmpty) return 'Email is required';
  if (!RegExp(r'^[\w.+-]+@[\w-]+\.[\w.-]+$').hasMatch(v.trim())) return 'Enter a valid email';
  return null;
}

String? validateRequired(String? v, [String field = 'This field']) =>
    (v == null || v.trim().isEmpty) ? '$field is required' : null;

String? validatePassword(String? v) {
  if (v == null || v.isEmpty) return 'Password is required';
  if (v.length < 6) return 'At least 6 characters';
  return null;
}

String? validatePhone(String? v) {
  if (v == null || v.trim().isEmpty) return 'Phone is required';
  if (v.replaceAll(RegExp(r'[^0-9]'), '').length < 8) return 'Enter a valid phone number';
  return null;
}
