import 'package:flutter_test/flutter_test.dart';
import 'package:ikredme/models/ikredme_handbook.dart';
import 'package:ikredme/screens/handbookscreen/handbook_screen.dart';
import 'package:ikredme/screens/handbookscreen/handbook_topic_screen.dart';
import 'package:ikredme/screens/handbookscreen/widgets/handbook_illustration_card.dart';
import 'package:ikredme/screens/handbookscreen/widgets/handbook_section_card.dart';
import 'package:ikredme/state/handbook_controller.dart';
import 'package:ikredme/state/ikredme_app_state.dart';
import 'package:ikredme/state/ikredme_scope.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test(
    'HandbookController laadt zowel EHBO (8/65) als Overleven (8/42) volledig',
    () async {
      final controller = HandbookController();
      addTearDown(controller.dispose);

      await controller.initialize();

      expect(controller.isLoaded(HandbookKind.ehbo), isTrue);
      expect(controller.isLoaded(HandbookKind.overleven), isTrue);
      expect(controller.errorFor(HandbookKind.ehbo), isNull);
      expect(controller.errorFor(HandbookKind.overleven), isNull);

      expect(controller.ehbo!.categories.length, 8);
      expect(controller.ehbo!.totalTopicCount, 65);
      expect(controller.overleven!.categories.length, 8);
      expect(controller.overleven!.totalTopicCount, 42);
      expect(controller.allTopics.length, 107);
      expect(controller.featuredUrgentTopics.length, 12);

      for (final topic in controller.allTopics) {
        expect(topic.id, isNotEmpty);
        expect(topic.title, isNotEmpty);
        expect(
          topic.doThis,
          isNotEmpty,
          reason: 'Geen doe_dit bij ${topic.id}',
        );
      }

      // Zoeken op Nederlandse zoektermen uit beide handboeken
      final tourniquetHits = controller.searchAll('tourniquet');
      expect(tourniquetHits, isNotEmpty);
      expect(tourniquetHits.first.id, 'levensbedreigend_bloedverlies');

      final bugOutHits = controller.searchAll('bug-out bag');
      expect(bugOutHits, isNotEmpty);
      expect(bugOutHits.first.id, 'noodtas_bug_out_bag');
      expect(bugOutHits.first.illustrationId, 'noodtas_3_lagen');

      final criticalEhbo = controller.search(
        HandbookKind.ehbo,
        '',
        urgencyFilter: HandbookUrgency.kritiek,
      );
      expect(criticalEhbo.length, 24);

      final criticalOverleven = controller.search(
        HandbookKind.overleven,
        '',
        urgencyFilter: HandbookUrgency.kritiek,
      );
      expect(criticalOverleven.length, 12);

      // Controleer dat alle 27 illustratie_id's via Flutter's AssetManifest op 43 platen uitkomen
      final topicsWithIllus = controller.overleven!.allTopics
          .where((t) => t.illustrationId != null)
          .toList();
      expect(topicsWithIllus.length, 27);
      var totalResolved = 0;
      for (final topic in topicsWithIllus) {
        final paths = await HandbookIllustrationResolver.resolveAssets(
          topic.illustrationId!,
        );
        expect(
          paths,
          isNotEmpty,
          reason: 'Geen asset gevonden voor ${topic.illustrationId}',
        );
        totalResolved += paths.length;
      }
      expect(totalResolved, 43);
    },
  );

  test(
    'HandbookController vangt ontbrekende assets netjes af zonder crash',
    () async {
      final controller = HandbookController(
        assetLoader: (_) async => throw Exception('Asset ontbreekt'),
      );
      addTearDown(controller.dispose);

      await controller.initialize();

      expect(controller.isLoaded(HandbookKind.ehbo), isFalse);
      expect(controller.isLoaded(HandbookKind.overleven), isFalse);
      expect(controller.errorFor(HandbookKind.ehbo), isNotNull);
      expect(controller.errorFor(HandbookKind.overleven), isNotNull);
      expect(controller.allTopics, isEmpty);
      expect(controller.searchAll('reanimatie'), isEmpty);
    },
  );

  testWidgets(
    'HandbookScreen navigeert in EHBO van hoofdstuk naar onderwerp-detail',
    (tester) async {
      final appState = IkRedMeAppState(autoFetchLive: false);
      addTearDown(appState.dispose);
      await tester.runAsync(appState.initialize);

      await tester.pumpWidget(
        IkRedMeScope(
          state: appState,
          child: const MaterialApp(
            home: Scaffold(body: HandbookScreen(kind: HandbookKind.ehbo)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Eerste Hulp (EHBO)'), findsOneWidget);
      expect(find.text('Hoofdstukken (8)'), findsOneWidget);
      await tester.tap(find.text('Levensbedreigend & Vitale Functies'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Levensbedreigend bloedverlies & amputatie'));
      await tester.pumpAndSettle();
      expect(find.text('Herken de situatie'), findsOneWidget);
      expect(find.text('Doe dit'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'HandbookScreen navigeert in Overleven van hoofdstuk naar detail & checklist',
    (tester) async {
      final appState = IkRedMeAppState(autoFetchLive: false);
      addTearDown(appState.dispose);
      await tester.runAsync(appState.initialize);

      await tester.pumpWidget(
        IkRedMeScope(
          state: appState,
          child: const MaterialApp(
            home: Scaffold(body: HandbookScreen(kind: HandbookKind.overleven)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Overleven & Noodsituaties'), findsOneWidget);
      expect(find.text('Hoofdstukken (8)'), findsOneWidget);
      expect(
        find.text('Schuilen, Oorlog & Extreme Dreigingen'),
        findsOneWidget,
      );

      await tester.tap(find.text('Schuilen, Oorlog & Extreme Dreigingen'));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Brand in huis & veilig vluchten bij rook'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        find.text('Brand in huis & veilig vluchten bij rook'),
        findsOneWidget,
      );

      await tester.tap(find.text('Brand in huis & veilig vluchten bij rook'));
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

  testWidgets(
    'HandbookTopicScreen toont swipebare illustratie-galerij op de juiste plek',
    (tester) async {
      final appState = IkRedMeAppState(autoFetchLive: false);
      addTearDown(appState.dispose);
      await tester.runAsync(appState.initialize);

      final knopenTopic = appState.handbook.overleven!.topicById(
        'essentiele_knopen_en_touw',
      )!;

      await tester.pumpWidget(
        IkRedMeScope(
          state: appState,
          child: MaterialApp(home: HandbookTopicScreen(topic: knopenTopic)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(HandbookIllustrationCard), findsOneWidget);
      expect(find.byType(CarouselView), findsOneWidget);
      expect(find.byType(Image), findsWidgets);
      expect(find.text('Plaat 1 van 5'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  test('Alle handboek-items zijn vrij van ingebakken nummers of dubbele opsommingen', () async {
    final controller = HandbookController();
    addTearDown(controller.dispose);
    await controller.initialize();

    final badPrefix = RegExp(
      r'^\s*(?:\d+\s*[.)]\s+|[-•*▪▸]\s+|(?:eenvoudigste\s+)?stap\s+\d+)',
      caseSensitive: false,
    );

    for (final kind in HandbookKind.values) {
      final handbook = controller.byKind(kind)!;
      for (final topic in handbook.allTopics) {
        final sections = <String, List<String>>{
          'doe_dit': topic.doThis,
          'als_hulp_uitblijft': topic.whenHelpIsUnavailable,
          'doe_dit_niet': topic.doNot,
          'let_op': topic.watchOut,
          'tips': topic.tips,
        };
        for (final entry in sections.entries) {
          for (final item in entry.value) {
            expect(
              badPrefix.hasMatch(item),
              isFalse,
              reason: 'Onverwachte prefix in ${topic.id}.${entry.key}: "$item"',
            );
          }
        }
      }
    }

    expect(
      HandbookSectionCard.cleanItemText('1. Waterdichte lucifers'),
      'Waterdichte lucifers',
    );
    expect(HandbookSectionCard.cleanItemText('• 4. Vuursteen'), 'Vuursteen');
  });

  testWidgets('Alleen Doe dit is genummerd; overige secties tonen bolletjes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 3200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final appState = IkRedMeAppState(autoFetchLive: false);
    addTearDown(appState.dispose);
    await tester.runAsync(appState.initialize);

    final vuurTopic = appState.handbook.overleven!.topicById(
      'vuur_aansteken_zonder_aansteker',
    )!;

    await tester.pumpWidget(
      IkRedMeScope(
        state: appState,
        child: MaterialApp(home: HandbookTopicScreen(topic: vuurTopic)),
      ),
    );
    await tester.pumpAndSettle();

    final sectionCards = tester
        .widgetList<HandbookSectionCard>(find.byType(HandbookSectionCard))
        .toList();
    expect(sectionCards.length, greaterThanOrEqualTo(4));
    expect(sectionCards.where((c) => c.numbered).map((c) => c.title), [
      'Doe dit',
    ]);
    for (final card in sectionCards) {
      if (card.title == 'Doe dit') {
        expect(card.numbered, isTrue);
      } else {
        expect(
          card.numbered,
          isFalse,
          reason: 'Sectie "${card.title}" mag niet genummerd zijn',
        );
      }
    }
  });
}
