import 'package:flutter/material.dart';
import 'package:jvgee_diplom/screen/forgot_password_screen.dart';
import 'package:jvgee_diplom/services/gemini_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'firebase_init.dart';
import 'theme/app_theme.dart';
import 'screen/auth_gate.dart';
import 'screen/home_screen.dart';
import 'screen/market_screen.dart';
import 'providers/app_state.dart';
import 'providers/portfolio_provider.dart';
import 'providers/mse_market_provider.dart';
import 'providers/crypto_market_provider.dart';
import 'providers/advisor_provider.dart';
import 'providers/chat_grounding.dart';
import 'providers/user_preferences_provider.dart';
import 'screen/portfolio_suggestions_screen.dart';

/// Дизайн шалгах горим: `--dart-define=UI_PREVIEW=true`-ээр build хийвэл
/// Firebase, нэвтрэлтгүйгээр (зочин багцтай) шууд нүүр хуудас нээгдэнэ.
/// Энгийн build-д ордоггүй.
const bool kUiPreview = bool.fromEnvironment('UI_PREVIEW');

/// Апп далд/ил болох үед ханшийн шинэчлэлийг зогсоох/сэргээх.
late final AppLifecycleListener appLifecycleListener;

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kUiPreview) try {
    // Вэб дээр тохиргоог Firebase Hosting-оос уншина (firebase_init.dart).
    await initFirebase();
  } catch (e) {
    runApp(StartupErrorApp(message: '$e'));
    return;
  }
  // Gemini-ийн түлхүүрийг эхлэхэд сүлжээгээр шалгахаа больсон: үр дүнг нь
  // ашигладаггүй байсан бөгөөд интернэтгүй үед апп 10 сек хүлээгддэг байв.
  if (!kUiPreview) await GeminiService().init();
  final sharedPrefs = await SharedPreferences.getInstance();

  // Монголын хөрөнгийн биржийн бодит ханш (open.mse.mn, үнэгүй)
  final mseMarket = MseMarketProvider()
    ..setRefreshInterval(MseMarketProvider.parseRefreshInterval(
        sharedPrefs.getString(MseMarketProvider.refreshPrefKey)))
    ..start();
  // Крипто ханш (Binance) + ам.доллар/төгрөгийн ханш
  final cryptoMarket = CryptoMarketProvider()..start();

  appLifecycleListener = AppLifecycleListener(
    onHide: () {
      mseMarket.pause();
      cryptoMarket.pause();
    },
    onShow: () {
      mseMarket.resume();
      cryptoMarket.resume();
    },
  );

  // Нэвтэрсэн хэрэглэгч бүрийн багц (Firestore + утасны кэш)
  final portfolio = kUiPreview
      ? PortfolioProvider(userIds: Stream<String?>.value(null))
      : PortfolioProvider();
  if (kUiPreview) {
    // Дизайн шалгахад хоосон биш багц харагдуулах жишээ гүйлгээ
    Future<void>.delayed(const Duration(milliseconds: 800), () async {
      if (portfolio.holdings.isNotEmpty) return;
      await portfolio.buyStock('APU', 600, 1080);
      await portfolio.buyStock('KHAN', 700, 1950);
      await portfolio.buyStock('TTL', 20, 57000);
      await portfolio.buyStock('XAC', 900, 1420);
    });
  }
  void trackHoldings() =>
      mseMarket.trackSymbols(portfolio.holdings.map((h) => h.symbol));
  portfolio.addListener(trackHoldings);
  mseMarket.addListener(() => portfolio.updateLivePrices(
        mseMarket.lastPrices,
        previousCloses: mseMarket.previousCloses,
      ));
  cryptoMarket.addListener(
      () => portfolio.updateLivePrices(cryptoMarket.lastPricesMnt));

  // Өөрийн AI зөвлөх (Gemini-гүй) ба хэрэглэгчийн тохиргоо
  final advisor = AdvisorProvider()..load();
  final userPreferences = UserPreferencesProvider();

  // AI чатыг апп-ын бодит өгөгдөлд тулгуурлуулах
  final grounding = ChatGrounding(
    advisor: advisor,
    portfolio: portfolio,
    preferences: userPreferences,
    mse: mseMarket,
  );
  GeminiService()
    ..contextBuilder = grounding.context
    ..localAnswer = grounding.localAnswer
    ..offlineAnswer = grounding.offlineAnswer
    ..toolHandler = grounding.tool;

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<MseMarketProvider>.value(value: mseMarket),
        ChangeNotifierProvider<CryptoMarketProvider>.value(value: cryptoMarket),
        ChangeNotifierProvider<AdvisorProvider>.value(value: advisor),
        ChangeNotifierProvider<PortfolioProvider>.value(value: portfolio),
        ChangeNotifierProvider<UserPreferencesProvider>.value(
            value: userPreferences),
      ],
      child: ChangeNotifierProvider(
        create: (_) => AppState(),
        child: AppTheme(),
      ),
    ),
  );
}

/// Firebase эхлүүлж чадаагүй үед (жишээ нь вэб тохиргоо алга) цагаан
/// дэлгэцийн оронд шалтгааныг харуулна.
class StartupErrorApp extends StatelessWidget {
  final String message;
  const StartupErrorApp({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.cloud_off, size: 48, color: Colors.grey),
                const SizedBox(height: 16),
                const Text('Апп эхлүүлэхэд алдаа гарлаа',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                SelectableText(message, textAlign: TextAlign.center),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class AppTheme extends StatelessWidget {
  const AppTheme({super.key});

  @override
  Widget build(BuildContext context) {
    // Get the current theme mode from the UserPreferencesProvider
    final userPreferences = Provider.of<UserPreferencesProvider>(context);
    final isDarkMode = userPreferences.isDarkMode;

    return MaterialApp(
      title: 'Хөрөнгө оруулалтын зөвлөх',
      debugShowCheckedModeBanner: false,
      theme: AppStyle.light(),
      darkTheme: AppStyle.dark(),
      themeMode: isDarkMode ? ThemeMode.dark : ThemeMode.light,
      // Нэвтэрсэн хэрэглэгчийг шууд нүүр хуудас руу оруулна
      home: AuthGate(),
      routes: {
        '/home': (context) => HomeScreen(),
        '/market': (context) => MarketScreen(),
        '/portfolio_suggestions': (context) => PortfolioSuggestionsScreen(),
        '/forgot_password': (context) => ForgotPasswordScreen(),
      },
    );
  }
}