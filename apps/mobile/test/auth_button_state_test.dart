import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:auracare/core/theme.dart';
import 'package:auracare/features/auth/auth_screens.dart';
import 'package:auracare/widgets/aura_widgets.dart';

/// Regression cover for a defect where the auth buttons could never be pressed.
///
/// Both screens disable their submit button while required fields are empty,
/// and that condition is evaluated during `build`. The controllers had no
/// listeners (and signup omitted the guardian field), so typing never triggered
/// a rebuild: the button stayed in its first-render, disabled state and the
/// form was unsubmittable. It looks like a styling problem but is a state bug.
void main() {
  Future<void> pumpScreen(WidgetTester tester, Widget screen) {
    return tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(theme: buildAuraTheme(), home: screen),
      ),
    );
  }

  /// Filled button is disabled when its `onPressed` is null, which AuraButton
  /// renders by wrapping in an Opacity of 0.5.
  bool buttonEnabled(WidgetTester tester, String label) {
    final opacity = tester.widget<Opacity>(
      find.ancestor(of: find.text(label), matching: find.byType(Opacity)),
    );
    return opacity.opacity == 1.0;
  }

  /// The signup form is taller than the viewport, so controls below the fold are
  /// not built until the list scrolls. Bring a finder into view before using it.
  Future<void> reveal(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(
      finder,
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
  }

  Finder inputWithPlaceholder(String placeholder) => find.byWidgetPredicate(
    (w) => w is AuraInput && w.placeholder == placeholder,
  );

  group('Login form', () {
    testWidgets('sign in stays disabled until both fields have content', (
      tester,
    ) async {
      await pumpScreen(tester, const LoginScreen());

      expect(buttonEnabled(tester, 'Sign in'), isFalse);

      await tester.enterText(find.byType(AuraInput).first, 'aria@example.com');
      await tester.pump();
      expect(
        buttonEnabled(tester, 'Sign in'),
        isFalse,
        reason: 'password is still empty',
      );

      await tester.enterText(find.byType(AuraInput).last, 'AuraCare!Demo1');
      await tester.pump();
      expect(
        buttonEnabled(tester, 'Sign in'),
        isTrue,
        reason: 'both fields have content, so the button must enable',
      );
    });
  });

  group('Signup form', () {
    testWidgets('create account enables only once every requirement is met', (
      tester,
    ) async {
      await pumpScreen(tester, const RegisterScreen());

      final dob = inputWithPlaceholder('2004-06-15');
      await tester.enterText(inputWithPlaceholder('Aria'), 'Aria');
      await tester.enterText(
        inputWithPlaceholder('you@example.com'),
        'new.member@example.com',
      );
      await tester.enterText(
        inputWithPlaceholder('••••••••••'),
        'AuraCare!Demo1',
      );
      await reveal(tester, dob);
      await tester.enterText(dob, '1999-04-02');
      await tester.pump();

      // Anchor each checkbox to its label: the list builds lazily, so a
      // positional index into find.byType(Checkbox) is not stable.
      final terms = find.descendant(
        of: find.ancestor(
          of: find.text('I agree to the terms of use.'),
          matching: find.byType(InkWell),
        ),
        matching: find.byType(Checkbox),
      );
      await reveal(tester, terms);
      expect(
        buttonEnabled(tester, 'Create account'),
        isFalse,
        reason: 'consent checkboxes are still unticked',
      );

      await tester.tap(terms);
      await tester.pumpAndSettle();
      final privacy = find.descendant(
        of: find.ancestor(
          of: find.text('I have read the privacy notice.'),
          matching: find.byType(InkWell),
        ),
        matching: find.byType(Checkbox),
      );
      await reveal(tester, privacy);
      await tester.tap(privacy);
      await tester.pumpAndSettle();

      expect(
        buttonEnabled(tester, 'Create account'),
        isTrue,
        reason: 'an adult account with consent should be submittable',
      );
    });

    testWidgets('specialist signup requires an adult date of birth', (
      tester,
    ) async {
      await pumpScreen(tester, const RegisterScreen());

      final dropdown = find.byKey(const Key('account-type-dropdown'));
      expect(dropdown, findsOneWidget);
      expect(find.text('Normal user (student or adult)'), findsOneWidget);

      await tester.tap(dropdown);
      await tester.pumpAndSettle();
      await tester.tap(
        find.text('Specialist (counsellor or wellbeing professional)').last,
      );
      await tester.pumpAndSettle();

      final dob = inputWithPlaceholder('2004-06-15');
      await reveal(tester, dob);
      await tester.enterText(dob, '2010-05-20');
      await tester.pumpAndSettle();

      expect(
        find.text('Specialist accounts are for adults aged 18 and over.'),
        findsOneWidget,
        reason: 'an under-18 specialist account must be blocked in the UI',
      );
    });

    testWidgets('a minor must add a guardian email before submitting', (
      tester,
    ) async {
      // 2010 -> under 18, so the guardian field appears and gates submission.
      await pumpScreen(tester, const RegisterScreen());

      final dob = inputWithPlaceholder('2004-06-15');
      await tester.enterText(inputWithPlaceholder('Aria'), 'Diya');
      await tester.enterText(
        inputWithPlaceholder('you@example.com'),
        'teen.member@example.com',
      );
      await tester.enterText(
        inputWithPlaceholder('••••••••••'),
        'AuraCare!Demo1',
      );
      await reveal(tester, dob);
      await tester.enterText(dob, '2010-05-20');
      await tester.pumpAndSettle();

      final terms = find.descendant(
        of: find.ancestor(
          of: find.text('I agree to the terms of use.'),
          matching: find.byType(InkWell),
        ),
        matching: find.byType(Checkbox),
      );
      await reveal(tester, terms);
      await tester.tap(terms);
      await tester.pumpAndSettle();
      final privacy = find.descendant(
        of: find.ancestor(
          of: find.text('I have read the privacy notice.'),
          matching: find.byType(InkWell),
        ),
        matching: find.byType(Checkbox),
      );
      await reveal(tester, privacy);
      await tester.tap(privacy);
      await tester.pumpAndSettle();

      // Labels render through RichText, so they cannot be found by text, and
      // counting inputs is unreliable because the list disposes off-screen
      // children. Locate the guardian field by its placeholder instead.
      final guardian = find.byWidgetPredicate(
        (w) => w is AuraInput && w.placeholder == 'guardian@example.com',
      );
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -600));
      await tester.pumpAndSettle();
      expect(
        guardian,
        findsOneWidget,
        reason: 'the guardian field must appear for an under-18 date of birth',
      );
      expect(
        buttonEnabled(tester, 'Create account'),
        isFalse,
        reason: 'under 18 without a guardian email must not be submittable',
      );

      await tester.enterText(guardian, 'guardian@example.com');
      await tester.pumpAndSettle();

      expect(
        buttonEnabled(tester, 'Create account'),
        isTrue,
        reason: 'a minor with a guardian email and consent should be able to submit',
      );
    });
  });
}
