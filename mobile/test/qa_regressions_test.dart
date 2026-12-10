import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:padaro/padaro_theme_reveal.dart';
import 'package:padaro/resident_theme.dart';
import 'package:padaro/resident_verification.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  testWidgets(
    'BarangayIdUploadScreen shows ID Verified for verified residents without an uploaded file',
    (tester) async {
      final client = SupabaseClient(
        'https://example.supabase.co',
        'example-anon-key',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: residentTheme(),
          home: BarangayIdUploadScreen(
            client: client,
            userId: '00000000-0000-0000-0000-000000000000',
            verificationStatus: 'verified',
            hasIdDocument: false,
          ),
        ),
      );

      expect(find.text('Identity Verified'), findsOneWidget);
      expect(find.text('ID Verified'), findsOneWidget);
      expect(find.text('Back to PaDaro'), findsOneWidget);
      expect(find.text('Not verified'), findsNothing);
      expect(find.text('Take ID photo'), findsNothing);
      expect(find.text('Choose ID from gallery'), findsNothing);
    },
  );

  testWidgets('PadaroPullCordSwitch does not duplicate its semantics label', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    try {
      await tester.pumpWidget(
        MaterialApp(
          theme: residentTheme(),
          home: const Scaffold(body: Center(child: PadaroPullCordSwitch())),
        ),
      );

      final node = tester.getSemantics(find.byType(PadaroPullCordSwitch));
      expect(node.label, 'Pull cord to switch to dark mode');
    } finally {
      handle.dispose();
    }
  });
}
