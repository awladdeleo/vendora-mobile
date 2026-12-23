import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';

/// Opens a sign-in page in the phone's browser and waits for the link back into
/// the app; null when the customer closed it.
typedef WebSignIn = Future<Uri?> Function(Uri page);

/// The link scheme that opens the app again. The same in AndroidManifest.xml and
/// in the server's config/api.php (`app_scheme`).
const appLinkScheme = 'com.vendora.vendora';

Future<Uri?> openWebSignIn(Uri page) async {
  try {
    return Uri.parse(await FlutterWebAuth2.authenticate(url: '$page', callbackUrlScheme: appLinkScheme));
  } on PlatformException catch (e) {
    if (e.code == 'CANCELED') return null;
    rethrow;
  }
}

/// A secret for one sign-in. The browser only sees its [challenge]; the server gives
/// the token to whoever knows the [verifier], so a caught link is useless (PKCE).
class SignInSecret {
  final String verifier = _random();

  String get challenge => base64UrlEncode(sha256.convert(ascii.encode(verifier)).bytes).replaceAll('=', '');

  static String _random() {
    final r = Random.secure();
    return base64UrlEncode([for (var i = 0; i < 48; i++) r.nextInt(256)]);
  }
}
