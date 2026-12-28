import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:padaro/main.dart';

void main() {
  testWidgets('an approved booking blocks a request sharing its end date', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 900);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(const PadaroApp());

    Future<void> tap(String label) async {
      await tester.tap(find.text(label).hitTestable().last);
      await tester.pumpAndSettle();
    }

    await tap('Enter sample preview');
    await tap('Owner');
    await tap('My listings');
    await tap('Add listing');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Equipment name'),
      'Kubota Hand Tractor',
    );
    await tap('Category');
    await tap('Farm machinery');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Description'),
      'Heavy-duty diesel hand tractor',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Daily rental rate'),
      '150',
    );
    final save = find.text('Save listing');
    await tester.scrollUntilVisible(
      save,
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tap('Save listing');
    expect(find.text('Kubota Hand Tractor'), findsOneWidget);
    expect(find.text('My listings'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tap('Kubota Hand Tractor');
    await tap('Marco Cruz');
    final approve = find.widgetWithText(FilledButton, 'Approve request');
    await tester.scrollUntilVisible(approve, 220);
    await tester.drag(find.byType(ListView).first, const Offset(0, -100));
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(approve).onPressed, isNotNull);
    await tap('Approve request');

    await tester.drag(find.byType(ListView).first, const Offset(0, 600));
    await tester.pumpAndSettle();
    await tap('Ernesto Tan');
    await tester.scrollUntilVisible(approve, 220);
    expect(tester.widget<FilledButton>(approve).onPressed, isNull);
    expect(find.textContaining('Already reserved for'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
