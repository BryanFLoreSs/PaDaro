import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app_telemetry.dart';
import 'padaro_push.dart';
import 'padaro_splash.dart';
import 'padaro_theme_reveal.dart';
import 'resident_auth.dart';
import 'resident_sign_in.dart';
import 'resident_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await loadPadaroThemeMode();
  const url = String.fromEnvironment('SUPABASE_URL');
  const key = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
  if (url.isEmpty && key.isEmpty) {
    runApp(const PadaroApp(showSplash: true));
    return;
  }

  final endpoint = Uri.tryParse(url);
  SupabaseClient? client;
  if (endpoint != null &&
      endpoint.scheme == 'https' &&
      endpoint.host.isNotEmpty &&
      key.startsWith('sb_publishable_')) {
    await Supabase.initialize(url: url, publishableKey: key);
    client = Supabase.instance.client;
    AppTelemetry.install(client);
    await PadaroPush.instance.initialize();
  }
  runApp(
    PadaroApp(
      client: client,
      preview: false,
      showSplash: true,
      onResetPassword: client == null
          ? null
          : (email) async {
              // Recovery completes in a browser, apart from the Android app's PKCE session.
              final recoveryClient = SupabaseClient(
                url,
                key,
                authOptions: const AuthClientOptions(
                  authFlowType: AuthFlowType.implicit,
                ),
              );
              try {
                await recoveryClient.auth.resetPasswordForEmail(
                  email,
                  redirectTo: const String.fromEnvironment(
                    'PADARO_WEB_URL',
                    defaultValue: 'https://padaro.vercel.app/',
                  ),
                );
              } finally {
                await recoveryClient.dispose();
              }
            },
    ),
  );
}

class PadaroApp extends StatelessWidget {
  const PadaroApp({
    super.key,
    this.client,
    this.preview = true,
    this.showSplash = false,
    this.onResetPassword,
  });

  final SupabaseClient? client;
  final bool preview;
  final bool showSplash;
  final Future<void> Function(String email)? onResetPassword;

  @override
  Widget build(BuildContext context) {
    final auth = client?.auth;
    final home = preview
        ? const ResidentSignIn()
        : auth == null
        ? const AuthScreen(auth: null, session: null, sessionError: false)
        : StreamBuilder<AuthState>(
            stream: auth.onAuthStateChange,
            builder: (context, snapshot) => AuthScreen(
              auth: auth,
              listingsClient: client,
              session: auth.currentSession,
              onResetPassword: onResetPassword,
              sessionError: snapshot.hasError,
            ),
          );
    return PadaroThemeRevealHost(
      child: ValueListenableBuilder<ThemeMode>(
        valueListenable: padaroThemeMode,
        builder: (context, mode, _) => MaterialApp(
          title: 'PaDaro',
          debugShowCheckedModeBanner: false,
          themeMode: mode,
          theme: residentTheme(),
          darkTheme: residentDarkTheme(),
          home: showSplash ? PadaroSplashOverlay(child: home) : home,
        ),
      ),
    );
  }
}
