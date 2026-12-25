import 'package:ajdabiya_play/core/theme/app_theme.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:flutter_test/flutter_test.dart';

/// Fingers rarely land on the text itself. The whole box is the field.
void main() {
  Future<void> show(WidgetTester tester, Widget field) => tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.dark,
      home: Scaffold(
        body: Directionality(
          textDirection: TextDirection.rtl,
          child: Center(child: SizedBox(width: 320, child: field)),
        ),
      ),
    ),
  );

  Future<void> tapEverywhere(WidgetTester tester, FocusNode focus) async {
    final Rect box = tester.getRect(find.byType(AnimatedContainer).first);
    final List<Offset> places = <Offset>[
      box.center,
      box.topCenter + const Offset(0, 3),
      box.bottomCenter - const Offset(0, 3),
      box.centerLeft + const Offset(5, 0),
      box.centerRight - const Offset(20, 0), // where the icon is
    ];
    for (final Offset place in places) {
      focus.unfocus();
      await tester.pump();
      expect(focus.hasFocus, isFalse);
      await tester.tapAt(place);
      await tester.pumpAndSettle();
      expect(focus.hasFocus, isTrue, reason: 'a tap at ${place - box.topLeft} in $box');
    }
  }

  testWidgets('a line of text with an icon', (WidgetTester tester) async {
    final FocusNode focus = FocusNode();
    addTearDown(focus.dispose);
    await show(tester, UiTextField(focusNode: focus, hint: 'بحث', leading: const Icon(Icons.search_rounded)));
    await tapEverywhere(tester, focus);
  });

  testWidgets('a chat message and a long text', (WidgetTester tester) async {
    for (final int? least in <int?>[1, null]) {
      final FocusNode focus = FocusNode();
      addTearDown(focus.dispose);
      await show(
        tester,
        UiTextField(key: ValueKey<int?>(least), focusNode: focus, hint: 'اكتب', minLines: least, maxLines: 5),
      );
      await tapEverywhere(tester, focus);
    }
  });

  testWidgets('the eye shows the password and does not count as the field', (WidgetTester tester) async {
    final FocusNode focus = FocusNode();
    addTearDown(focus.dispose);
    await show(tester, UiTextField(focusNode: focus, isPassword: true));
    expect(find.byIcon(Icons.visibility_outlined), findsOneWidget);
    await tester.tap(find.byIcon(Icons.visibility_outlined));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.visibility_off_outlined), findsOneWidget);
    expect(focus.hasFocus, isFalse);
  });

  testWidgets('a field that is switched off stays off', (WidgetTester tester) async {
    final FocusNode focus = FocusNode();
    addTearDown(focus.dispose);
    await show(tester, UiTextField(focusNode: focus, enabled: false));
    await tester.tap(find.byType(AnimatedContainer).first, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(focus.hasFocus, isFalse);
  });
}
