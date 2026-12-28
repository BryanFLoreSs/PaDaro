import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:padaro/main.dart';

void main() {
  testWidgets('filtering a blocked day hides the tractor until dates clear', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 1100);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(const PadaroApp());

    Future<void> tap(Finder finder) async {
      await tester.tap(finder.hitTestable().first);
      await tester.pumpAndSettle();
    }

    await tap(find.text('Enter sample preview'));
    final tractor = find.text('Kubota L4018 4WD Tractor + Rotary Tiller');
    expect(tractor, findsOneWidget);
    await tap(find.text('Filter by dates'));
    final today = DateTime.now();
    final blockedDay = DateTime(today.year, today.month, today.day + 4);
    final day = find.text(blockedDay.day.toString()).hitTestable();
    final targetDay = blockedDay.month == today.month ? day.first : day.at(1);
    await tester.tap(targetDay);
    await tester.pumpAndSettle();
    await tester.tap(targetDay);
    await tester.pumpAndSettle();
    await tap(find.text('Save'));

    expect(tractor, findsNothing);
    expect(find.text('Kubota DC-70 Plus Combine Harvester'), findsOneWidget);
    await tap(find.byTooltip('Clear date filter'));
    expect(tractor, findsOneWidget);
  });
}
