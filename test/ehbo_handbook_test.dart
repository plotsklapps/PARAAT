import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paraat/models/ehbo_handbook.dart';
import 'package:paraat/screens/ehboscreen/ehbo_screen.dart';
import 'package:paraat/state/handbook_controller.dart';
import 'package:paraat/state/paraat_app_state.dart';
import 'package:paraat/state/paraat_scope.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test(
    'HandbookController laadt alle 8 hoofdstukken en 65 onderwerpen',
    () async {
      final controller = HandbookController();
      addTearDown(controller.dispose);

      await controller.initialize();

      expect(controller.isLoaded, isTrue);
      expect(controller.errorMessage, isNull);
      expect(controller.categories.length, 8);
      expect(controller.allTopics.length, 65);
      expect(controller.featuredUrgentTopics.length, 6);

      for (final topic in controller.allTopics) {
        expect(topic.id, isNotEmpty);
        expect(topic.title, isNotEmpty);
        expect(
          topic.doThis,
          isNotEmpty,
          reason: 'Geen doe_dit bij ${topic.id}',
        );
      }

      // Zoeken via Nederlandse zoektermen & urgentiefilter
      final tourniquetHits = controller.search('tourniquet');
      expect(tourniquetHits, isNotEmpty);
      expect(tourniquetHits.first.id, 'levensbedreigend_bloedverlies');

      final criticalHits = controller.search(
        '',
        urgencyFilter: EhboUrgency.kritiek,
      );
      expect(criticalHits.length, 24);
      expect(
        criticalHits.every((t) => t.urgency == EhboUrgency.kritiek),
        isTrue,
      );
    },
  );

  test(
    'HandbookController vangt ontbrekend asset netjes af zonder crash',
    () async {
      final controller = HandbookController(
        assetLoader: (_) async => throw Exception('Asset ontbreekt'),
      );
      addTearDown(controller.dispose);

      await controller.initialize();

      expect(controller.isLoaded, isFalse);
      expect(controller.errorMessage, isNotNull);
      expect(controller.categories, isEmpty);
      expect(controller.search('reanimatie'), isEmpty);
    },
  );

  testWidgets(
    'EhboScreen navigeert van 8 hoofdstukken → onderwerpenlijst → detailpagina',
    (tester) async {
      final appState = ParaatAppState(autoFetchLive: false);
      addTearDown(appState.dispose);
      await tester.runAsync(appState.initialize);

      await tester.pumpWidget(
        ParaatScope(
          state: appState,
          child: const MaterialApp(home: Scaffold(body: EhboScreen())),
        ),
      );
      await tester.pumpAndSettle();

      // 8 hoofdstukken zichtbaar
      expect(find.text('Hoofdstukken (8)'), findsOneWidget);
      expect(find.text('Levensbedreigend & Vitale Functies'), findsOneWidget);

      // Tik op hoofdstuk 2 → opent EhboCategoryScreen
      await tester.tap(find.text('Levensbedreigend & Vitale Functies'));
      await tester.pumpAndSettle();
      expect(
        find.text('Levensbedreigend bloedverlies & amputatie'),
        findsOneWidget,
      );

      // Tik op onderwerp → opent EhboTopicScreen met alle secties
      await tester.tap(find.text('Levensbedreigend bloedverlies & amputatie'));
      await tester.pumpAndSettle();

      expect(find.text('Herken de situatie'), findsOneWidget);
      expect(find.text('Doe dit'), findsOneWidget);

      final scrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text('Als hulp uitblijft'),
        300,
        scrollable: scrollable,
      );
      expect(find.text('Als hulp uitblijft'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Doe dit NIET'),
        300,
        scrollable: scrollable,
      );
      expect(find.text('Doe dit NIET'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Bronnen'),
        300,
        scrollable: scrollable,
      );
      expect(find.text('Bronnen'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
