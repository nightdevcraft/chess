import 'dart:io';
import 'dart:ui' as ui;

import 'package:adaptive_nav/adaptive_nav.dart';
import 'package:chess/app/app.dart';
import 'package:chess/app/nav/app_nav.dart';
import 'package:chess/app/nav/app_route.dart';
import 'package:chess/app/theme.dart';
import 'package:chess/core/config/app_config.dart';
import 'package:chess/core/feedback/feedback.dart';
import 'package:chess/core/storage/kv_store.dart';
import 'package:chess/features/board/board_theme.dart';
import 'package:chess/features/board/piece_art.dart';
import 'package:chess/features/game/engine_service.dart';
import 'package:chess/features/progress/styles_catalog.dart' show kShumokUrl;
import 'package:chess/features/promo/cross_promo.dart' show kNardyUrl;
import 'package:chess/l10n/l10n.dart';
import 'package:chess_engine/chess_engine.dart' hide File;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final loader = FontLoader(family)
    ..addFont(Future.value(ByteData.sublistView(Uint8List.fromList(f.readAsBytesSync()))));
  await loader.load();
}

Future<void> loadFonts() async {
  await _font('Onest', 'assets/fonts/Onest-Variable.ttf');
  await _font('Forum', 'assets/fonts/Forum-Regular.ttf');
  await _font('MarckScript', 'assets/fonts/MarckScript-Regular.ttf');
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root != null) {
    await _font('MaterialIcons', '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  }
}

Map<String, BoardTheme> loadThemes() => {
      for (final id in kBundledThemeIds)
        id: BoardTheme.tryParse(File('assets/themes/$id.json').readAsStringSync())!,
    };

/// Картинка текстурной доски темы [id] (в тестах декодируется вне
/// фейкового времени — через `tester.runAsync`). `null` — тема без текстуры.
Future<ui.Image?> loadTexture(String id) async {
  final tex = loadThemes()[id]!.texture;
  if (tex == null) return null;
  final codec = await ui.instantiateImageCodec(File(tex).readAsBytesSync());
  return (await codec.getNextFrame()).image;
}

const phone = Size(390, 844);

Future<void> setPhone(WidgetTester tester) async {
  tester.view.physicalSize = phone * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
}

/// Эталоны снимают сборку для RuStore на Android: ссылки «Оценить», Нарды и
/// Шумок на месте, наборы — за ролики.
final _config = AppConfig(
  appName: 'Нарды',
  packageName: 'ru.nightdevcraft.chess',
  version: '0.2.0',
  build: 1,
  channelPrefix: 'chess',
  privacyPolicyUrl: 'https://example.com',
  distribution: Distribution.resolve(
    flag: 'rustore',
    platform: TargetPlatform.android,
    packageName: 'ru.nightdevcraft.chess',
    shumokRuStoreUrl: kShumokUrl,
    nardyRuStoreUrl: kNardyUrl,
  ),
);

Widget app(
  Widget home, {
  String theme = 'night',
  KvStore? kv,
  List<Object> extra = const [],
  String lang = 'ru',
  PieceArt? army,
  BoardTheme? boardTheme,
  ui.Image? texture,
  AppConfig? config,
}) {
  final themes = loadThemes();
  final store = kv ?? MemoryKvStore();
  return ProviderScope(
    overrides: [
      appConfigProvider.overrideWithValue(config ?? _config),
      kvStoreProvider.overrideWithValue(store),
      themesProvider.overrideWithValue(themes),
      // В тестах нет нативной стороны just_audio.
      soundPlayerProvider.overrideWithValue(const NoSound()),
    ],
    child: Consumer(builder: (context, ref, _) {
      final plain = themes[theme]!.withTexture(texture);
      final t = boardTheme ?? (army == null ? plain : plain.withCosmetics(pieceArt: army));
      return BoardThemeScope(
        theme: t,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(t, large: false),
          builder: (context, child) => BoardThemeScope(theme: t, child: child!),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: kAppLocales,
          locale: Locale(lang),
          home: home,
        ),
      );
    }),
  );
}

/// Приложение целиком — с шеллом, боковой панелью и маршрутами. [overrides]
/// — сверх обычных (например, готовая тема для кадров стора).
Widget shell({
  KvStore? kv,
  String lang = 'ru',
  AppConfig? config,
  EngineService? engine,
  List<Override> overrides = const [],
}) =>
    ProviderScope(
      overrides: [
        ...overrides,
        appConfigProvider.overrideWithValue(config ?? _config),
        // ИИ — заглушка: мгновенный ход без Stockfish.
        engineServiceProvider.overrideWithValue(engine ?? StubEngine()),
        kvStoreProvider.overrideWithValue((kv ?? MemoryKvStore())..put('core.locale', lang)),
        themesProvider.overrideWithValue(loadThemes()),
        soundPlayerProvider.overrideWithValue(const NoSound()),
      ],
      child: const ChessApp(),
    );

AdaptiveRouterDelegate<AppRoute> delegateOf(WidgetTester tester) =>
    tester.element(find.byType(MaterialApp)).getInheritedWidgetOfExactType<AppNav>()!.delegate;

/// Середина партии: итальянская партия после рокировки белых.
String midgameFen() => 'r1bq1rk1/pppp1ppp/2n2n2/2b1p3/2B1P3/3P1N2/PPP2PPP/RNBQ1RK1 w - - 5 6';

/// ИИ для тестов интерфейса: ход и подсказка — первым подходящим ходом
/// ([quickMove]), без Stockfish и его изолятов. [delay] — «думает» столько
/// (по часам теста).
class StubEngine extends EngineService {
  StubEngine({this.delay = Duration.zero});

  final Duration delay;

  @override
  void warmUp() {}

  @override
  Future<void> newGame() async {}

  @override
  Future<NormalMove> choose(ChessGame game, BotLevel level) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    return quickMove(game);
  }

  @override
  Future<NormalMove?> hint(ChessGame game) async => game.isOver ? null : quickMove(game);

  @override
  Future<void> close() async {}
}
