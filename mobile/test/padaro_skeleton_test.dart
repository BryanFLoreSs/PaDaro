import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:padaro/padaro_skeleton.dart';

void main() {
  Widget host(Widget child) => MaterialApp(home: Scaffold(body: child));

  testWidgets('skeleton list announces a loading label and shimmers', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      host(const PadaroSkeletonList(label: 'Loading requests')),
    );

    expect(find.bySemanticsLabel('Loading requests'), findsOneWidget);
    expect(find.byType(PadaroSkeletonBox), findsWidgets);
    expect(tester.binding.hasScheduledFrame, isTrue);
    semantics.dispose();
  });

  testWidgets('shimmer holds still under reduced motion', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

    await tester.pumpWidget(
      host(
        const Column(
          children: [
            PadaroSkeletonGrid(count: 2),
            Expanded(
              child: PadaroSkeletonList(
                style: PadaroSkeletonStyle.chat,
                count: 2,
              ),
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets(
    'PadaroSkeletonHandover cross-fades from skeleton to content and respects reduced motion',
    (tester) async {
      await tester.pumpWidget(
        host(
          const PadaroSkeletonHandover(
            loading: true,
            skeleton: Text('skeleton'),
            child: Text('content'),
          ),
        ),
      );
      expect(find.text('skeleton'), findsOneWidget);
      expect(find.text('content'), findsNothing);

      await tester.pumpWidget(
        host(
          const PadaroSkeletonHandover(
            loading: false,
            skeleton: Text('skeleton'),
            child: Text('content'),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(FadeTransition), findsWidgets);
      expect(find.text('content'), findsOneWidget);

      await tester.pumpAndSettle();
      expect(find.text('skeleton'), findsNothing);
      expect(find.text('content'), findsOneWidget);

      // Reduced motion snaps immediately without scheduling animation frames.
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );

      await tester.pumpWidget(
        host(
          const PadaroSkeletonHandover(
            loading: true,
            skeleton: Text('skeleton-rm'),
            child: Text('content-rm'),
          ),
        ),
      );
      await tester.pumpWidget(
        host(
          const PadaroSkeletonHandover(
            loading: false,
            skeleton: Text('skeleton-rm'),
            child: Text('content-rm'),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('skeleton-rm'), findsNothing);
      expect(find.text('content-rm'), findsOneWidget);
      expect(tester.binding.hasScheduledFrame, isFalse);
    },
  );

  testWidgets(
    'PadaroSliverSkeletonHandover fades in loaded sliver and snaps under reduced motion',
    (tester) async {
      Widget buildScroll(bool loading) => host(
        CustomScrollView(
          slivers: [
            PadaroSliverSkeletonHandover(
              loading: loading,
              skeleton: const Text('sliver-skeleton'),
              sliver: const SliverToBoxAdapter(child: Text('sliver-content')),
            ),
          ],
        ),
      );

      await tester.pumpWidget(buildScroll(true));
      expect(find.text('sliver-skeleton'), findsOneWidget);
      expect(find.text('sliver-content'), findsNothing);

      await tester.pumpWidget(buildScroll(false));
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(SliverFadeTransition), findsOneWidget);
      expect(find.text('sliver-content'), findsOneWidget);

      await tester.pumpAndSettle();
      expect(find.text('sliver-skeleton'), findsNothing);
      expect(find.text('sliver-content'), findsOneWidget);

      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );

      await tester.pumpWidget(buildScroll(true));
      await tester.pumpWidget(buildScroll(false));
      await tester.pump();
      expect(find.text('sliver-skeleton'), findsNothing);
      expect(find.text('sliver-content'), findsOneWidget);
      expect(tester.binding.hasScheduledFrame, isFalse);
    },
  );
}
