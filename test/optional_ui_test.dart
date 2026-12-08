import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiraya/core/format.dart';
import 'package:hiraya/data/in_memory_booking_repository.dart';
import 'package:hiraya/features/profile/profile_screen.dart';
import 'package:hiraya/main.dart';
import 'package:hiraya/state/app_state.dart';
import 'package:provider/provider.dart';

void main() {
  Future<AppState> launch(WidgetTester tester, Size size) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final repo = InMemoryBookingRepository();
    final state = AppState(repo);
    addTearDown(state.dispose);
    await state.restoreSession();
    await state.signInDemo(repo.userById('s1')!);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: const ConsultApp(useMock: true),
      ),
    );
    await tester.pumpAndSettle();
    return state;
  }

  testWidgets('profile displays administered identity and changes theme', (tester) async {
    final state = await launch(tester, const Size(430, 900));
    await tester.tap(find.byTooltip('My profile'));
    await tester.pumpAndSettle();
    expect(find.text(state.me.name), findsOneWidget);
    expect(find.text('Administrator-managed account'), findsOneWidget);
    final dark = find.byKey(const ValueKey('appearance-dark'));
    await tester.ensureVisible(dark);
    await tester.pumpAndSettle();
    await tester.tap(dark);
    await tester.pumpAndSettle();
    expect(state.appearance, AppAppearance.dark);
    expect(Theme.of(tester.element(find.byType(ProfileScreen))).brightness,
        Brightness.dark);
    final light = find.byKey(const ValueKey('appearance-light'));
    await tester.ensureVisible(light);
    await tester.pumpAndSettle();
    await tester.tap(light);
    await tester.pumpAndSettle();
    expect(state.appearance, AppAppearance.light);
    expect(Theme.of(tester.element(find.byType(ProfileScreen))).brightness,
        Brightness.light);
    expect(tester.takeException(), isNull);
  });

  testWidgets('desktop and mobile navigation retain the selected calendar tab', (tester) async {
    await launch(tester, const Size(1100, 850));
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    await tester.tap(find.descendant(
      of: find.byType(NavigationRail), matching: find.text('Calendar'),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Upcoming meetings'), findsOneWidget);
    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(430, 900);
    await tester.pumpAndSettle();
    expect(find.byType(NavigationRail), findsNothing);
    expect(tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex, 1);
    await tester.tap(find.text('Today'));
    await tester.pumpAndSettle();
    expect(find.text(fmtDate(DateTime.now())), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
