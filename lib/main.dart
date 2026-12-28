import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() {
  runApp(const DoomsdayClockApp());
}

class DoomsdayClockApp extends StatelessWidget {
  const DoomsdayClockApp({super.key});

  @override
  Widget build(BuildContext context) {
    const gold = Color(0xFFD4AF37);
    const bgDeep = Color(0xFF060404);

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Часы Судного дня',
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: bgDeep,
        colorScheme: const ColorScheme.dark(
          primary: gold,
          secondary: Color(0xFFB71C1C),
          surface: Color(0xFF1A0B08),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.transparent,
          elevation: 0,
          centerTitle: true,
          titleTextStyle: TextStyle(
            fontSize: 15,
            letterSpacing: 3.2,
            fontWeight: FontWeight.w800,
            color: Color(0xFFF0D27A),
          ),
        ),
      ),
      home: const MainShell(),
    );
  }
}

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with TickerProviderStateMixin {
  int _currentIndex = 1;
  int? _expandedYearIndex = 4;

  // База алгоритма
  int _baseSeconds = 90;
  int _tickOffsetSeconds = 0;
  bool _liveTickEnabled = false;
  DateTime _selectedDate = DateTime.now();
  String _selectedCategory = 'ВСЕ';

  // Онлайн-автообновление и оповещения
  bool _onlineAutoRefresh = true;
  int _refreshIntervalMinutes = 15;
  String _lastSyncLabel = 'онлайн';
  bool _pushAlertsEnabled = true;
  bool _soundAlertsEnabled = true;

  // Состояние вкладки «Свой сценарий»
  int _selectedPresetIndex = 0;
  double _customImpactSeconds = -18;
  String _customCategory = 'Геополитика';
  final bool _manualAiLocked = true; // Блокировка кнопки ИИ-прогона своего вопроса
  AiAssessment? _lastAiAssessment;
  final TextEditingController _customTitleCtrl = TextEditingController();
  final TextEditingController _customSummaryCtrl = TextEditingController();
  final TextEditingController _customSourceCtrl = TextEditingController();
  final math.Random _rng = math.Random();

  // Журнал своих сценариев (запросы + объяснение почему лучше/хуже)
  final List<ScenarioLogEntry> _scenarioHistory = [];

  // Пуши
  PushBannerData? _activeBanner;
  Timer? _bannerTimer;
  final List<PushLogEntry> _pushHistory = [
    PushLogEntry(
      title: 'Система готова',
      body: 'Автообновление и ИИ-лента активны, база 90 сек.',
      deltaSeconds: 0,
      timeLabel: 'Сейчас',
    ),
  ];

  Timer? _ticker;
  Timer? _autoRefreshTimer;
  late final AnimationController _tiltController;
  late final AnimationController _gearController;

  static const List<String> _categories = [
    'ВСЕ',
    'Геополитика',
    'Экология',
    'Кибербезопасность',
    'Ядерная угроза',
    'Развитие атома',
    'Развитие ИИ',
  ];

  static const List<int> _refreshIntervals = [1, 5, 15, 60, 360, 1440];

  final List<ScenarioPreset> _todayHeadlinePool = [
    ScenarioPreset(
      category: 'Геополитика',
      title: 'Напряжённость с Ираном и проливами',
      summary: 'Эскалация в регионе, угроза судоходству и ответные меры.',
      defaultDelta: -24,
    ),
    ScenarioPreset(
      category: 'Ядерная угроза',
      title: 'Срыв консультаций по ракетам',
      summary: 'Снижение предсказуемости и рост тревожных сигналов.',
      defaultDelta: -28,
    ),
    ScenarioPreset(
      category: 'Геополитика',
      title: 'Экстренный дипломатический саммит',
      summary: 'Согласован режим тишины и возобновление инспекций.',
      defaultDelta: 26,
    ),
    ScenarioPreset(
      category: 'Кибербезопасность',
      title: 'Крупный сбой подводных кабелей',
      summary: 'Нарушение связи и биржевых контуров между регионами.',
      defaultDelta: -16,
    ),
    ScenarioPreset(
      category: 'Развитие ИИ',
      title: 'Запуск автономных ИИ-контуров ПВО',
      summary: 'Сжатие времени реакции и спор вокруг верификации.',
      defaultDelta: -14,
    ),
    ScenarioPreset(
      category: 'Развитие атома',
      title: 'Договор о защите АЭС и инспекциях',
      summary: 'Международный режим безопасности вокруг реакторов.',
      defaultDelta: 18,
    ),
    ScenarioPreset(
      category: 'Экология',
      title: 'Аномальная засуха в ключевых регионах',
      summary: 'Давление на продовольственные и водные цепи.',
      defaultDelta: -11,
    ),
    ScenarioPreset(
      category: 'Геополитика',
      title: 'Открытие горячей линии между штабами',
      summary: 'Снижение риска случайного инцидента на границе.',
      defaultDelta: 15,
    ),
  ];

  late List<ScenarioPreset> _topHeadlines;

  final List<NewsItem> _newsFeed = [
    NewsItem(
      category: 'Геополитика',
      title: 'Подписан рамочный протокол о снижении напряжённости',
      summary: 'Стороны договорились о горячей линии и ограничении манёвров.',
      fullText:
          'По итогам консультаций стороны зафиксировали правила уведомления об учениях и возобновили работу дежурных каналов связи. В модели часов это снижает геополитическое давление.',
      sourceName: 'Международный обзор',
      sourceUrl: 'https://example.org/news/geopolitics-protocol',
      publishedAt: 'Онлайн · 08:15',
      impactSeconds: 14,
    ),
    NewsItem(
      category: 'Экология',
      title: 'Климатические и температурные аномалии',
      summary: 'Усиление долгосрочных природных и ресурсных рисков.',
      fullText:
          'Метеорологические службы фиксируют аномальные пики температур и локальный дефицит водных ресурсов.',
      sourceName: 'Климатический бюллетень',
      sourceUrl: 'https://example.org/news/climate-report',
      publishedAt: 'Онлайн · 07:40',
      impactSeconds: -6,
    ),
    NewsItem(
      category: 'Кибербезопасность',
      title: 'Атаки на сети управления и связи',
      summary: 'Возрастает риск сбоев в критической инфраструктуре.',
      fullText:
          'Зафиксированы скоординированные попытки проникновения в промышленные сегменты сетей.',
      sourceName: 'CERT Monitor',
      sourceUrl: 'https://example.org/news/cyber-advisory',
      publishedAt: 'Онлайн · 22:10',
      impactSeconds: -8,
    ),
    NewsItem(
      category: 'Ядерная угроза',
      title: 'Пауза в договорах о контроле арсеналов',
      summary: 'Снижение прозрачности и рост стратегической неопределённости.',
      fullText:
          'Приостановка инспекций сокращает объём верифицируемых данных о стратегических силах.',
      sourceName: 'Bulletin Archive',
      sourceUrl: 'https://example.org/news/nuclear-pause',
      publishedAt: 'Онлайн · 19:05',
      impactSeconds: -14,
    ),
    NewsItem(
      category: 'Развитие атома',
      title: 'Новые стандарты безопасности мирного атома',
      summary: 'Укрепление контроля над реакторами и топливным циклом.',
      fullText:
          'Внедрение пассивных систем защиты и обновлённых протоколов диагностики повышает надёжность энергоблоков.',
      sourceName: 'Atomic Digest',
      sourceUrl: 'https://example.org/news/atom-standards',
      publishedAt: 'Онлайн · 2д',
      impactSeconds: 9,
    ),
    NewsItem(
      category: 'Развитие ИИ',
      title: 'Внедрение автономных ИИ-контуров',
      summary: 'Ускорение циклов принятия решений повышает цену ошибки.',
      fullText:
          'Автоматизация анализа угроз ускоряет реакцию, но требует жёсткой человеческой верификации.',
      sourceName: 'AI Safety Desk',
      sourceUrl: 'https://example.org/news/ai-autonomy',
      publishedAt: 'Онлайн · 3д',
      impactSeconds: -9,
    ),
  ];

  final List<NewsItem> _onlinePool = [
    NewsItem(
      category: 'Геополитика',
      title: 'Обострение вокруг судоходства в Персидском заливе',
      summary: 'Страховщики подняли ставки, стороны обменялись предупреждениями.',
      fullText:
          'Региональные консультации зашли в тупик на фоне новых ограничений для танкеров. Фактор усиливает давление в расчёте часов.',
      sourceName: 'Desk Wire',
      sourceUrl: 'https://example.org/online/gulf-shipping',
      publishedAt: 'Только что',
      impactSeconds: -16,
    ),
    NewsItem(
      category: 'Геополитика',
      title: 'Открыт гуманитарный коридор и возобновлён диалог',
      summary: 'Посредники сообщили о первом шаге к деэскалации.',
      fullText:
          'Стороны согласовали временные правила и вернулись за стол переговоров.',
      sourceName: 'Diplomatic Feed',
      sourceUrl: 'https://example.org/online/corridor',
      publishedAt: 'Только что',
      impactSeconds: 12,
    ),
    NewsItem(
      category: 'Экология',
      title: 'Рекордный паводок и сбой гидроэнергетики',
      summary: 'Нарушена генерация в нескольких бассейнах рек.',
      fullText:
          'Экстремальные осадки привели к экстренным сбросам воды и локальным отключениям.',
      sourceName: 'Geo Alert',
      sourceUrl: 'https://example.org/online/hydro-alert',
      publishedAt: 'Только что',
      impactSeconds: -10,
    ),
    NewsItem(
      category: 'Кибербезопасность',
      title: 'Отражена волна DDoS на расчётные шлюзы',
      summary: 'Резервные маршруты удержали доступность сервисов.',
      fullText:
          'Команды реагирования перевели трафик на фильтрацию без остановки операций.',
      sourceName: 'NetGuard',
      sourceUrl: 'https://example.org/online/ddos-mitigated',
      publishedAt: 'Только что',
      impactSeconds: 5,
    ),
    NewsItem(
      category: 'Ядерная угроза',
      title: 'Запуск совместного мониторинга сейсмодатчиков',
      summary: 'Расширена открытая телеметрия испытаний.',
      fullText:
          'Новые узлы наблюдения повысили прозрачность фоновых колебаний.',
      sourceName: 'CTBTO Stream',
      sourceUrl: 'https://example.org/online/seismic-stream',
      publishedAt: 'Только что',
      impactSeconds: 11,
    ),
    NewsItem(
      category: 'Развитие атома',
      title: 'Тест модульного реактора с пассивным охлаждением',
      summary: 'Успешно пройдена имитация потери внешнего питания.',
      fullText:
          'Система удержала температуру без вмешательства оператора.',
      sourceName: 'Reactor Lab',
      sourceUrl: 'https://example.org/online/smr-test',
      publishedAt: 'Только что',
      impactSeconds: 7,
    ),
    NewsItem(
      category: 'Развитие ИИ',
      title: 'Принят единый аудит весов для оборонных моделей',
      summary: 'Введены обязательные стресс-тесты перед релизом.',
      fullText:
          'Регуляторы закрепили пороги отключения автономных контуров.',
      sourceName: 'AI Policy Live',
      sourceUrl: 'https://example.org/online/ai-audit',
      publishedAt: 'Только что',
      impactSeconds: 8,
    ),
  ];

  final List<TimelinePoint> _timeline = [
    TimelinePoint(
      year: 1947,
      timeLabel: '7 МИНУТ',
      title: 'Атомный век',
      subtitle: 'Первая установка часов',
      details: 'Стартовая точка после появления ядерного оружия (420 сек).',
      explanation:
          'После окончания Второй мировой войны и бомбардировок Хиросимы и Нагасаки учёные впервые выставили стрелки на 23:53 из-за появления ядерного оружия и отсутствия международного контроля.',
      baseSeconds: 420,
      isCrimson: false,
    ),
    TimelinePoint(
      year: 1953,
      timeLabel: '2 МИНУТЫ',
      title: 'Термоядерный сдвиг',
      subtitle: 'Испытания водородной бомбы',
      details: 'Резкое приближение к полуночи (120 сек).',
      explanation:
          'Испытания термоядерного оружия резко повысили мощность возможных ударов и перевели часы на 2 минуты до полуночи.',
      baseSeconds: 120,
      isCrimson: true,
    ),
    TimelinePoint(
      year: 1991,
      timeLabel: '17 МИНУТ',
      title: 'Безопасная точка',
      subtitle: 'Окончание Холодной войны',
      details: 'Максимальное удаление от полуночи за всю историю.',
      explanation:
          'Снижение блокового противостояния и договоры о сокращении вооружений отодвинули стрелки на рекордную дистанцию.',
      baseSeconds: 600,
      isCrimson: false,
    ),
    TimelinePoint(
      year: 2020,
      timeLabel: '100 СЕКУНД',
      title: 'Критический порог',
      subtitle: 'Историческая лента',
      details: 'Впервые стрелки переведены ближе двух минут (100 сек).',
      explanation:
          'К ядерным рискам добавились крах части соглашений, информационные конфликты и климатическая нестабильность.',
      baseSeconds: 100,
      isCrimson: true,
    ),
    TimelinePoint(
      year: 2023,
      timeLabel: '90 СЕКУНД',
      title: 'ТЕКУЩИЙ РЕКОРД',
      subtitle: 'Максимальное приближение',
      details: 'Опорная база с учётом 6 глобальных факторов риска.',
      explanation:
          'Опорная точка приложения для пересчёта календарного горизонта с учётом активных новостей и сценариев.',
      baseSeconds: 90,
      isCrimson: true,
      isRecord: true,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _topHeadlines = List<ScenarioPreset>.from(_todayHeadlinePool.take(4));
    final firstPreset = _topHeadlines.first;
    final initialAi = _evaluateScenarioText(
      title: firstPreset.title,
      summary: firstPreset.summary,
      preferredCategory: firstPreset.category,
    );
    _customCategory = initialAi.category;
    _customImpactSeconds = initialAi.deltaSeconds.toDouble();
    _lastAiAssessment = initialAi;
    _customTitleCtrl.text = firstPreset.title;
    _customSummaryCtrl.text = firstPreset.summary;
    _customSourceCtrl.text = 'Главные сегодня · ИИ-оценка';

    _tiltController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    )..repeat(reverse: true);

    _gearController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 18),
    )..repeat();

    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || !_liveTickEnabled) return;
      setState(() => _tickOffsetSeconds--);
    });

    _restartAutoRefreshTimer();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _autoRefreshTimer?.cancel();
    _bannerTimer?.cancel();
    _tiltController.dispose();
    _gearController.dispose();
    _customTitleCtrl.dispose();
    _customSummaryCtrl.dispose();
    _customSourceCtrl.dispose();
    super.dispose();
  }

  String _nowTimeLabel() {
    final now = TimeOfDay.now();
    return '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
  }

  AiAssessment _evaluateScenarioText({
    required String title,
    required String summary,
    String? preferredCategory,
  }) {
    final text = '${title.toLowerCase()} ${summary.toLowerCase()}'.trim();
    if (text.isEmpty) {
      final cat = preferredCategory ?? 'Геополитика';
      return AiAssessment(
        category: cat,
        deltaSeconds: -8,
        verdict: 'Нейтрально-тревожный фон',
        reason: 'Недостаточно деталей — заложен базовый сдвиг направления.',
        explanation:
            'Стало хуже на 8 сек: текст пуст, поэтому модель сохранила фоновое давление категории «$cat».',
      );
    }

    int score = 0;
    final riskTriggers = <String>[];
    final reliefTriggers = <String>[];

    String category = preferredCategory ?? 'Геополитика';
    final hasNuclear = RegExp(r'ядерн|ракет|боеголов|уран|триад|атомн.*оруж|испытан').hasMatch(text);
    final hasCyber = RegExp(r'кибер|хак|ddos|кабел|сеть|сервер|вирус').hasMatch(text);
    final hasAi = RegExp(r'\bии\b|нейросет|автономн|робот|алгоритм').hasMatch(text);
    final hasEco = RegExp(r'климат|засух|павод|эколог|ледник|выброс|температур').hasMatch(text);
    final hasAtomPeace = RegExp(r'аэс|реактор|мирн.*атом|топливн').hasMatch(text) && !hasNuclear;

    if (hasNuclear) {
      category = 'Ядерная угроза';
    } else if (hasCyber) {
      category = 'Кибербезопасность';
    } else if (hasAi) {
      category = 'Развитие ИИ';
    } else if (hasEco) {
      category = 'Экология';
    } else if (hasAtomPeace) {
      category = 'Развитие атома';
    }

    switch (category) {
      case 'Ядерная угроза':
        score -= 14;
        riskTriggers.add('высокий базовый вес ядерного контура');
        break;
      case 'Геополитика':
        score -= 8;
        riskTriggers.add('фоновый вес геополитики');
        break;
      case 'Кибербезопасность':
        score -= 7;
        riskTriggers.add('риск сетевых сбоев');
        break;
      case 'Развитие ИИ':
        score -= 6;
        riskTriggers.add('повышенная цена автономных решений');
        break;
      case 'Экология':
        score -= 5;
        riskTriggers.add('накопительный климатический фон');
        break;
      case 'Развитие атома':
        score += 4;
        reliefTriggers.add('технологии контроля мирного атома');
        break;
    }

    final severeRules = <RegExp, (int, String)>{
      RegExp(r'перв\w*\s+ядерн\w*\s+ракет\w*|создал\w*\s+ядерн\w*|ядерн\w*\s+ракет\w*'):
          (-28, 'появление нового ядерного носителя'),
      RegExp(r'удар|атак\w*|вторжен\w*|войн\w*|эскалац\w*|обстрел'):
          (-14, 'силовая эскалация'),
      RegExp(r'срыв|выход\s+из\s+договор|отказ\s+от\s+инспекц|ультиматум'):
          (-12, 'разрушение механизмов контроля'),
      RegExp(r'сбой|блэкаут|катастроф\w*|авари\w*|утечк\w*'):
          (-10, 'инфраструктурный сбой'),
    };

    severeRules.forEach((re, cfg) {
      if (re.hasMatch(text)) {
        score += cfg.$1;
        riskTriggers.add(cfg.$2);
      }
    });

    final reliefRules = <RegExp, (int, String)>{
      RegExp(r'разоружен\w*|ликвидац\w*\s+арсенал|полн\w*\s+запрет'):
          (34, 'сокращение или запрет арсеналов'),
      RegExp(r'мирн\w*\s+договор|перемири\w*|прекращен\w*\s+огн\w*|саммит'):
          (24, 'дипломатическая договорённость'),
      RegExp(r'инспекц\w*|горяч\w*\s+лин\w*|диалог|согласован\w*|коридор'):
          (16, 'рост прозрачности и связи'),
      RegExp(r'отражен\w*|восстанов\w*|защит\w*|аудит'):
          (12, 'сдерживание и защита контуров'),
    };

    reliefRules.forEach((re, cfg) {
      if (re.hasMatch(text)) {
        score += cfg.$1;
        reliefTriggers.add(cfg.$2);
      }
    });

    final calShift = (_calendarDelta / 4).round();
    score += calShift;

    final clamped = score.clamp(-60, 60);
    final verdict = clamped <= -25
        ? 'Критическое приближение к XII'
        : clamped < 0
            ? 'Рост угрозы'
            : clamped >= 20
                ? 'Существенный сброс напряжения'
                : 'Умеренная разрядка';

    final allTriggers = [...riskTriggers, ...reliefTriggers];
    final reason = allTriggers.isEmpty
        ? 'ИИ-разбор ($category): общий новостной фон.'
        : 'ИИ-разбор ($category): ${allTriggers.join(", ")}.';

    final String explanation;
    if (clamped < 0) {
      explanation =
          'Стало хуже (${clamped} сек — ближе к полуночи): сработали факторы ${riskTriggers.isEmpty ? "риска" : riskTriggers.join(", ")}.'
          '${reliefTriggers.isNotEmpty ? " Частично смягчили: ${reliefTriggers.join(", ")}." : ""}';
    } else if (clamped > 0) {
      explanation =
          'Стало лучше (+${clamped} сек — дальше от полуночи): перевесили факторы ${reliefTriggers.isEmpty ? "разрядки" : reliefTriggers.join(", ")}.'
          '${riskTriggers.isNotEmpty ? " Остаточные риски: ${riskTriggers.join(", ")}." : ""}';
    } else {
      explanation = 'Баланс сохранился (0 сек): сигналы угрозы и разрядки взаимно компенсировали друг друга.';
    }

    return AiAssessment(
      category: category,
      deltaSeconds: clamped,
      verdict: verdict,
      reason: reason,
      explanation: explanation,
    );
  }

  void _recordScenarioLog({
    required String promptTitle,
    required String promptSummary,
    required String category,
    required int deltaSeconds,
    required AiAssessment ai,
    required bool published,
  }) {
    final entry = ScenarioLogEntry(
      promptTitle: promptTitle,
      promptSummary: promptSummary,
      category: category,
      deltaSeconds: deltaSeconds,
      verdict: ai.verdict,
      explanation: ai.explanation,
      timeLabel: _nowTimeLabel(),
      published: published,
    );
    setState(() {
      _scenarioHistory.insert(0, entry);
      if (_scenarioHistory.length > 40) _scenarioHistory.removeLast();
    });
  }

  void _randomizeTopHeadlines({bool auto = false}) {
    final shuffled = List<ScenarioPreset>.from(_todayHeadlinePool)..shuffle(_rng);
    final picked = shuffled.take(4).map((p) {
      final ai = _evaluateScenarioText(
        title: p.title,
        summary: p.summary,
        preferredCategory: p.category,
      );
      return ScenarioPreset(
        category: p.category,
        title: p.title,
        summary: p.summary,
        defaultDelta: ai.deltaSeconds,
      );
    }).toList();

    final lead = picked.first;
    final leadAi = _evaluateScenarioText(
      title: lead.title,
      summary: lead.summary,
      preferredCategory: lead.category,
    );
    setState(() {
      _topHeadlines = picked;
      _selectedPresetIndex = 0;
      _customCategory = leadAi.category;
      _customTitleCtrl.text = lead.title;
      _customSummaryCtrl.text = lead.summary;
      _customImpactSeconds = leadAi.deltaSeconds.toDouble();
      _lastAiAssessment = leadAi;
    });

    _triggerPush(
      title: auto ? 'Авто-ротация главных' : 'Главные новости обновлены',
      body: lead.title,
      deltaSeconds: leadAi.deltaSeconds,
    );
  }

  void _restartAutoRefreshTimer() {
    _autoRefreshTimer?.cancel();
    if (!_onlineAutoRefresh) return;
    _autoRefreshTimer = Timer.periodic(
      Duration(minutes: _refreshIntervalMinutes),
      (_) {
        if (!mounted) return;
        _refreshNewsFeed(auto: true);
        _randomizeTopHeadlines(auto: true);
      },
    );
  }

  String _formatIntervalLabel(int minutes) {
    if (minutes < 60) return '$minutes мин';
    final hours = minutes ~/ 60;
    return '$hours ч';
  }

  void _playAlertSound({bool urgent = false}) {
    if (!_soundAlertsEnabled) return;
    SystemSound.play(urgent ? SystemSoundType.alert : SystemSoundType.click);
  }

  void _triggerPush({
    required String title,
    required String body,
    required int deltaSeconds,
    NewsItem? linkedNews,
    bool forceSound = false,
  }) {
    if (forceSound || _soundAlertsEnabled) {
      _playAlertSound(urgent: deltaSeconds <= -12);
    }
    final timeStr = _nowTimeLabel();
    final sign = deltaSeconds >= 0 ? '+' : '';

    setState(() {
      _lastSyncLabel = timeStr;
      _pushHistory.insert(
        0,
        PushLogEntry(
          title: title,
          body: '$body ($sign$deltaSeconds сек)',
          deltaSeconds: deltaSeconds,
          timeLabel: timeStr,
        ),
      );
      if (_pushHistory.length > 25) _pushHistory.removeLast();

      if (_pushAlertsEnabled) {
        _activeBanner = PushBannerData(
          title: title,
          message: '$body · $sign$deltaSeconds сек',
          deltaSeconds: deltaSeconds,
          linkedNews: linkedNews,
        );
      }
    });

    _bannerTimer?.cancel();
    _bannerTimer = Timer(const Duration(seconds: 5), () {
      if (mounted) setState(() => _activeBanner = null);
    });
  }

  NewsItem _pickReplacementFor(NewsItem current) {
    final candidates = _onlinePool
        .where((n) => n.category == current.category && n.title != current.title)
        .toList();
    final pool = candidates.isNotEmpty
        ? candidates
        : _onlinePool.where((n) => n.title != current.title).toList();
    if (pool.isEmpty) return current;
    final picked = pool[_rng.nextInt(pool.length)];
    final stamp = _nowTimeLabel();
    final ai = _evaluateScenarioText(
      title: picked.title,
      summary: picked.summary,
      preferredCategory: current.category,
    );
    return NewsItem(
      category: current.category,
      title: picked.title,
      summary: picked.summary,
      fullText: picked.fullText,
      sourceName: picked.sourceName,
      sourceUrl: picked.sourceUrl,
      publishedAt: 'Онлайн · $stamp',
      impactSeconds: ai.deltaSeconds,
    );
  }

  void _refreshSingleNews(NewsItem item) {
    final index = _newsFeed.indexOf(item);
    if (index == -1) return;
    final oldImpact = item.impactSeconds;
    final replacement = _pickReplacementFor(item);
    final diff = replacement.impactSeconds - oldImpact;

    setState(() {
      _newsFeed[index] = replacement;
    });

    _triggerPush(
      title: 'Обновлено · ${replacement.category}',
      body: replacement.title,
      deltaSeconds: diff,
      linkedNews: replacement,
    );
  }

  void _refreshNewsFeed({bool auto = false}) {
    final targets = _filteredNews;
    if (targets.isEmpty) return;

    int totalDiff = 0;
    NewsItem? firstUpdated;

    setState(() {
      for (final item in List<NewsItem>.from(targets)) {
        final idx = _newsFeed.indexOf(item);
        if (idx == -1) continue;
        final replacement = _pickReplacementFor(item);
        totalDiff += replacement.impactSeconds - item.impactSeconds;
        _newsFeed[idx] = replacement;
        firstUpdated ??= replacement;
      }
    });

    _triggerPush(
      title: auto ? 'Автообновление ленты' : 'Лента обновлена онлайн',
      body: _selectedCategory == 'ВСЕ'
          ? 'Свежие сводки по всем направлениям'
          : 'Свежая сводка: $_selectedCategory',
      deltaSeconds: totalDiff,
      linkedNews: firstUpdated,
    );
  }

  int get _newsDelta {
    int sum = 0;
    for (final n in _newsFeed) {
      sum += n.impactSeconds;
    }
    return sum;
  }

  int get _calendarDelta {
    final yearPressure = ((_selectedDate.year - 2023).clamp(-5, 10)) * -1;
    final seasonalShift = ((_selectedDate.month % 6) - 2);
    return (yearPressure + seasonalShift).clamp(-18, 18);
  }

  int get _effectiveSeconds {
    final total = _baseSeconds + _newsDelta + _calendarDelta + _tickOffsetSeconds;
    return total.clamp(0, 600);
  }

  int get _scenarioPreviewSeconds {
    return (_effectiveSeconds + _customImpactSeconds.round()).clamp(0, 600);
  }

  double get _riskIndex => (1.0 - (_effectiveSeconds / 600.0)).clamp(0.0, 1.0);

  int _yearsFromSeconds(int sec) => sec.clamp(0, 600) ~/ 12;
  int _monthsFromSeconds(int sec) => sec.clamp(0, 600) % 12;

  String get _calendarAlgorithmComment {
    final netShift = _newsDelta + _calendarDelta;
    final sign = netShift >= 0 ? '+' : '';
    return 'Онлайн-лента (${_newsFeed.length} сводок): суммарный сдвиг $sign$netShift мес. на дату ${_formatDate(_selectedDate)}.';
  }

  int _categoryImpact(String category) {
    int sum = 0;
    for (final n in _newsFeed) {
      if (n.category == category) sum += n.impactSeconds;
    }
    return sum;
  }

  String _formatClock(int totalSeconds) {
    final mins = totalSeconds ~/ 60;
    final secs = totalSeconds % 60;
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  String _formatDate(DateTime d) {
    final dd = d.day.toString().padLeft(2, '0');
    final mm = d.month.toString().padLeft(2, '0');
    return '$dd.$mm.${d.year}';
  }

  String _statusLabel(int sec) {
    if (sec <= 45) return 'КРИТИЧЕСКАЯ ОПАСНОСТЬ';
    if (sec <= 90) return 'ЭКСТРЕМАЛЬНЫЙ РИСК';
    if (sec <= 180) return 'ВЫСОКОЕ НАПРЯЖЕНИЕ';
    return 'УМЕРЕННЫЙ ФОН';
  }

  List<NewsItem> get _filteredNews {
    if (_selectedCategory == 'ВСЕ') return _newsFeed;
    return _newsFeed.where((n) => n.category == _selectedCategory).toList();
  }

  void _applyPreset(int index) {
    final p = _topHeadlines[index];
    final ai = _evaluateScenarioText(
      title: p.title,
      summary: p.summary,
      preferredCategory: p.category,
    );
    setState(() {
      _selectedPresetIndex = index;
      _customCategory = ai.category;
      _customImpactSeconds = ai.deltaSeconds.toDouble();
      _lastAiAssessment = ai;
      _customTitleCtrl.text = p.title;
      _customSummaryCtrl.text = p.summary;
    });
  }

  void _submitCustomNews() {
    final title = _customTitleCtrl.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Введите заголовок новости')),
      );
      return;
    }
    final summary = _customSummaryCtrl.text.trim().isEmpty
        ? 'Пользовательский сценарий.'
        : _customSummaryCtrl.text.trim();
    final source = _customSourceCtrl.text.trim().isEmpty
        ? 'Предложено пользователем'
        : _customSourceCtrl.text.trim();
    final impact = _customImpactSeconds.round();
    final ai = _lastAiAssessment ??
        AiAssessment(
          category: _customCategory,
          deltaSeconds: impact,
          verdict: impact >= 0 ? 'Разрядка по шкале' : 'Рост угрозы по шкале',
          reason: 'Ручная настройка ползунка ($_customCategory).',
          explanation: impact >= 0
              ? 'Сдвиг +$impact сек по ручному параметру.'
              : 'Сдвиг $impact сек по ручному параметру.',
        );

    final item = NewsItem(
      category: _customCategory,
      title: title,
      summary: summary,
      fullText: '$summary\n\n${ai.reason}\n${ai.explanation}',
      sourceName: source,
      sourceUrl: 'https://example.org/user-scenario',
      publishedAt: 'Онлайн · сейчас',
      impactSeconds: impact,
    );

    _recordScenarioLog(
      promptTitle: title,
      promptSummary: summary,
      category: _customCategory,
      deltaSeconds: impact,
      ai: ai,
      published: true,
    );

    setState(() {
      _newsFeed.insert(0, item);
      _selectedCategory = 'ВСЕ';
      _currentIndex = 1;
    });

    _triggerPush(
      title: 'Свой сценарий добавлен',
      body: title,
      deltaSeconds: impact,
      linkedNews: item,
    );
  }

  Future<void> _pickCalendarDate() async {
    const gold = Color(0xFFD4AF37);
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(1947, 1, 1),
      lastDate: DateTime(2035, 12, 31),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.dark(
              primary: gold,
              onPrimary: Colors.black,
              surface: Color(0xFF1A0B09),
              onSurface: Color(0xFFEFE4C4),
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
      _triggerPush(
        title: 'Календарный пересчёт',
        body: 'Дата отчёта обновлена на ${_formatDate(picked)}',
        deltaSeconds: _calendarDelta,
      );
    }
  }

  void _openNewsDetail(NewsItem item) {
    const gold = Color(0xFFD4AF37);
    final sign = item.impactSeconds >= 0 ? '+' : '';
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF140908),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        side: BorderSide(color: Color(0xFFD4AF37)),
      ),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: gold.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF330A0A),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: gold.withValues(alpha: 0.5)),
                    ),
                    child: Text(
                      item.category.toUpperCase(),
                      style: const TextStyle(fontSize: 11, color: Color(0xFFFFD54F), fontWeight: FontWeight.bold),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '$sign${item.impactSeconds} сек',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: item.impactSeconds >= 0 ? const Color(0xFF81C784) : const Color(0xFFFF6E6E),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(item.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFFEFE4C4))),
              const SizedBox(height: 6),
              Text('${item.sourceName} • ${item.publishedAt}', style: const TextStyle(fontSize: 12, color: Colors.white54)),
              const SizedBox(height: 14),
              Text(item.fullText, style: const TextStyle(fontSize: 14, height: 1.5, color: Colors.white70)),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF0C0706),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white12),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.link, color: gold, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        item.sourceUrl,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, color: Color(0xFFFFD54F)),
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: item.sourceUrl));
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          const SnackBar(content: Text('Ссылка на источник скопирована')),
                        );
                      },
                      child: const Text('Копировать'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: gold,
                        side: BorderSide(color: gold.withValues(alpha: 0.7)),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      onPressed: () {
                        Navigator.pop(ctx);
                        _refreshSingleNews(item);
                      },
                      icon: const Icon(Icons.refresh),
                      label: const Text('Заменить свежей'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF4A0D0D),
                        foregroundColor: const Color(0xFFFFE082),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Закрыть'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  void _resetAll() {
    setState(() {
      _baseSeconds = 90;
      _tickOffsetSeconds = 0;
      _selectedDate = DateTime.now();
    });
    _triggerPush(title: 'Сброс модели', body: 'Возврат к опорным параметрам', deltaSeconds: 0);
  }

  @override
  Widget build(BuildContext context) {
    const gold = Color(0xFFD4AF37);
    final titles = [
      'СВОЙ СЦЕНАРИЙ',
      'ЧАСЫ СУДНОГО ДНЯ',
      'АРХИВ И ХРОНОЛОГИЯ',
      'ПАРАМЕТРЫ И ПУШИ',
    ];

    final pages = [
      _buildCustomScenarioTab(gold),
      _buildMainClockTab(gold),
      _buildArchiveTab(gold),
      _buildSettingsTab(gold),
    ];

    return Scaffold(
      appBar: AppBar(
        leading: const Icon(Icons.auto_awesome, color: gold, size: 19),
        title: Text(titles[_currentIndex]),
        actions: [
          IconButton(
            tooltip: 'Выбрать дату',
            icon: const Icon(Icons.calendar_month, color: gold),
            onPressed: _pickCalendarDate,
          ),
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -0.7),
            radius: 1.35,
            colors: [
              Color(0xFF3A0909),
              Color(0xFF140606),
              Color(0xFF060404),
            ],
          ),
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: GothicWatermarkWallpaperPainter(gold: gold),
                ),
              ),
            ),
            Column(
              children: [
                CustomPaint(
                  size: const Size(double.infinity, 18),
                  painter: GothicHeaderRulePainter(gold: gold),
                ),
                Expanded(child: pages[_currentIndex]),
              ],
            ),
            if (_activeBanner != null)
              Positioned(
                top: 10,
                left: 14,
                right: 14,
                child: _PushBannerCard(
                  data: _activeBanner!,
                  gold: gold,
                  onDismiss: () => setState(() => _activeBanner = null),
                  onOpen: () {
                    final news = _activeBanner?.linkedNews;
                    setState(() => _activeBanner = null);
                    if (news != null) _openNewsDetail(news);
                  },
                ),
              ),
          ],
        ),
      ),
      bottomNavigationBar: SketchBottomNav(
        currentIndex: _currentIndex,
        gold: gold,
        onTap: (i) => setState(() => _currentIndex = i),
      ),
    );
  }

  Widget _buildClockHeroCard({
    required Color gold,
    required int seconds,
    required String badgeText,
    required String commentText,
    int? deltaHighlight,
  }) {
    const crimson = Color(0xFFB71C1C);
    const brightYellow = Color(0xFFFFD54F);
    final years = _yearsFromSeconds(seconds);
    final months = _monthsFromSeconds(seconds);
    final risk = (1.0 - (seconds / 600.0)).clamp(0.0, 1.0);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
      decoration: BoxDecoration(
        gradient: const RadialGradient(
          center: Alignment.center,
          radius: 1.05,
          colors: [Color(0xFF4B0B0B), Color(0xFF170706), Color(0xFF0A0505)],
        ),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: gold.withValues(alpha: 0.9), width: 1.6),
        boxShadow: [
          BoxShadow(color: crimson.withValues(alpha: 0.45), blurRadius: 32, spreadRadius: 1),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.diamond_outlined, size: 13, color: gold.withValues(alpha: 0.8)),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  badgeText,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, letterSpacing: 1.4, color: Color(0xFFEFE4C4), fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(width: 6),
              Icon(Icons.diamond_outlined, size: 13, color: gold.withValues(alpha: 0.8)),
            ],
          ),
          const SizedBox(height: 16),
          AnimatedBuilder(
            animation: Listenable.merge([_tiltController, _gearController]),
            builder: (_, __) {
              final t = _tiltController.value;
              final tiltX = -0.24 + (math.sin(t * math.pi * 2) * 0.08);
              final tiltY = math.cos(t * math.pi * 2) * 0.14;
              final pulse = (math.sin(t * math.pi * 2) + 1) / 2;

              return Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.0022)
                  ..rotateX(tiltX)
                  ..rotateY(tiltY),
                child: SizedBox(
                  width: 248,
                  height: 248,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      IgnorePointer(
                        child: Text(
                          'ЧСД',
                          style: TextStyle(
                            fontSize: 96,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 10,
                            color: gold.withValues(alpha: 0.11 + 0.02 * pulse),
                            shadows: [
                              Shadow(color: crimson.withValues(alpha: 0.25), blurRadius: 24),
                            ],
                          ),
                        ),
                      ),
                      Positioned(
                        left: 0,
                        bottom: 6,
                        child: Transform.rotate(
                          angle: _gearController.value * math.pi * 2,
                          child: CustomPaint(
                            size: const Size(60, 60),
                            painter: GearPainter(color: gold.withValues(alpha: 0.30), teeth: 8),
                          ),
                        ),
                      ),
                      Positioned(
                        right: 2,
                        top: 8,
                        child: Transform.rotate(
                          angle: -_gearController.value * math.pi * 3,
                          child: CustomPaint(
                            size: const Size(50, 50),
                            painter: GearPainter(color: crimson.withValues(alpha: 0.38), teeth: 7),
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 214,
                        height: 214,
                        child: TweenAnimationBuilder<double>(
                          tween: Tween<double>(end: seconds.toDouble()),
                          duration: const Duration(milliseconds: 450),
                          curve: Curves.easeOutCubic,
                          builder: (_, animatedSec, __) {
                            return CustomPaint(
                              painter: Roman3DClockPainter(
                                secondsToMidnight: animatedSec.round(),
                                gold: gold,
                                crimson: crimson,
                                yellow: brightYellow,
                                pulse: pulse,
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 14),
          TweenAnimationBuilder<int>(
            tween: IntTween(begin: seconds, end: seconds),
            duration: const Duration(milliseconds: 400),
            builder: (_, val, __) {
              return Text(
                _formatClock(val),
                style: TextStyle(
                  fontSize: 50,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 3.0,
                  color: val <= 60 ? const Color(0xFFFF4D4D) : brightYellow,
                  shadows: [Shadow(color: crimson.withValues(alpha: 0.8), blurRadius: 20)],
                ),
              );
            },
          ),
          if (deltaHighlight != null) ...[
            const SizedBox(height: 4),
            Text(
              'Сдвиг ползунком: ${deltaHighlight >= 0 ? '+' : ''}$deltaHighlight сек',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: deltaHighlight >= 0 ? const Color(0xFF81C784) : const Color(0xFFFF6E6E),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
            decoration: BoxDecoration(
              color: const Color(0xFF1A0908).withValues(alpha: 0.92),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: gold.withValues(alpha: 0.55), width: 1.1),
            ),
            child: Column(
              children: [
                const Text(
                  'КАЛЕНДАРНЫЙ ГОРИЗОНТ ПО АЛГОРИТМУ',
                  style: TextStyle(fontSize: 10, letterSpacing: 1.5, color: Colors.white60, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text('$years', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: brightYellow)),
                    const SizedBox(width: 4),
                    const Text('лет', style: TextStyle(fontSize: 13, color: Colors.white70)),
                    const SizedBox(width: 14),
                    Text('$months', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: brightYellow)),
                    const SizedBox(width: 4),
                    const Text('мес.', style: TextStyle(fontSize: 13, color: Colors.white70)),
                  ],
                ),
                const SizedBox(height: 8),
                Text(commentText, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, height: 1.35, color: Color(0xFFEFE4C4))),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'ДО ПОЛУНОЧИ: $seconds СЕК  •  ${_statusLabel(seconds)}',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 11, letterSpacing: 1.3, color: Color(0xFFE8C868), fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              height: 10,
              child: CustomPaint(size: const Size(double.infinity, 10), painter: RiskBarPainter(progress: risk)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCustomScenarioTab(Color gold) {
    const brightYellow = Color(0xFFFFD54F);
    final previewSec = _scenarioPreviewSeconds;
    final delta = _customImpactSeconds.round();
    final ai = _lastAiAssessment;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildClockHeroCard(
            gold: gold,
            seconds: previewSec,
            badgeText: 'ПРЕВЬЮ СЦЕНАРИЯ • ${_formatDate(_selectedDate)}',
            deltaHighlight: delta,
            commentText:
                'На фоне новости «${_customTitleCtrl.text.trim().isEmpty ? 'Без названия' : _customTitleCtrl.text.trim()}» '
                'горизонт меняется на ${_yearsFromSeconds(previewSec)} лет ${_monthsFromSeconds(previewSec)} мес.',
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'ГЛАВНЫЕ СЕГОДНЯ (РАНДОМ)',
                style: TextStyle(color: Color(0xFFE8C868), fontSize: 12, letterSpacing: 1.5, fontWeight: FontWeight.bold),
              ),
              TextButton.icon(
                onPressed: _randomizeTopHeadlines,
                icon: const Icon(Icons.shuffle, size: 15, color: brightYellow),
                label: const Text('Рандом', style: TextStyle(color: brightYellow, fontSize: 12)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 40,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _topHeadlines.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, i) {
                final p = _topHeadlines[i];
                final active = i == _selectedPresetIndex;
                final sign = p.defaultDelta >= 0 ? '+' : '';
                return ChoiceChip(
                  label: Text(
                    '${p.title} ($sign${p.defaultDelta}с)',
                    style: TextStyle(
                      fontSize: 11,
                      color: active ? Colors.black : const Color(0xFFEFE4C4),
                      fontWeight: active ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                  selected: active,
                  selectedColor: gold,
                  backgroundColor: const Color(0xFF1A100D),
                  onSelected: (_) => _applyPreset(i),
                );
              },
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF160D0B).withValues(alpha: 0.94),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: gold.withValues(alpha: 0.65)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Expanded(
                      child: Text(
                        'ПРЕДЛОЖИТЬ СВОЮ НОВОСТЬ',
                        style: TextStyle(color: brightYellow, fontSize: 13, letterSpacing: 1.5, fontWeight: FontWeight.bold),
                      ),
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white38,
                        disabledForegroundColor: Colors.white38,
                        side: const BorderSide(color: Colors.white24),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: _manualAiLocked ? null : () {},
                      icon: const Icon(Icons.lock, size: 15),
                      label: const Text('ИИ-оценка (заблок.)', style: TextStyle(fontSize: 11)),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _customCategory,
                  dropdownColor: const Color(0xFF1E110F),
                  decoration: const InputDecoration(labelText: 'Направление', border: OutlineInputBorder()),
                  items: _categories.skip(1).map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                  onChanged: (v) {
                    if (v == null) return;
                    setState(() => _customCategory = v);
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _customTitleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Заголовок новости (например: Иран создал первую ядерную ракету)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _customSummaryCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Краткое описание (опционально)', border: OutlineInputBorder()),
                ),
                if (ai != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0E0707),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: delta >= 0
                            ? const Color(0xFF81C784).withValues(alpha: 0.55)
                            : const Color(0xFFFF6E6E).withValues(alpha: 0.55),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              ai.verdict,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: delta >= 0 ? const Color(0xFF81C784) : const Color(0xFFFF6E6E),
                              ),
                            ),
                            Text(
                              '${delta >= 0 ? '+' : ''}$delta сек',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w900,
                                color: delta >= 0 ? const Color(0xFF81C784) : const Color(0xFFFF6E6E),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(ai.reason, style: const TextStyle(fontSize: 11, color: Colors.white70)),
                        const SizedBox(height: 4),
                        Text(ai.explanation, style: const TextStyle(fontSize: 11, color: Color(0xFFEFE4C4))),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                TextField(
                  controller: _customSourceCtrl,
                  decoration: const InputDecoration(labelText: 'Источник (опционально)', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('ВЛИЯНИЕ НА ЧАСЫ', style: TextStyle(fontSize: 11, color: Colors.white70, letterSpacing: 1.2)),
                    Text(
                      '${delta >= 0 ? '+' : ''}$delta сек (${delta >= 0 ? 'дальше от XII' : 'ближе к XII'})',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: delta >= 0 ? const Color(0xFF81C784) : const Color(0xFFFF6E6E),
                      ),
                    ),
                  ],
                ),
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    activeTrackColor: const Color(0xFFB71C1C),
                    inactiveTrackColor: Colors.white12,
                    thumbColor: gold,
                  ),
                  child: Slider(
                    value: _customImpactSeconds,
                    min: -60,
                    max: 60,
                    divisions: 24,
                    onChanged: (v) => setState(() => _customImpactSeconds = v),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF5A0D0D),
                      foregroundColor: brightYellow,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(color: gold.withValues(alpha: 0.7)),
                      ),
                    ),
                    onPressed: _submitCustomNews,
                    icon: const Icon(Icons.add_alert),
                    label: const Text('Опубликовать сценарий в ленту'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'ЖУРНАЛ СВОИХ СЦЕНАРИЕВ',
                style: TextStyle(color: Color(0xFFE8C868), fontSize: 12, letterSpacing: 1.5, fontWeight: FontWeight.bold),
              ),
              if (_scenarioHistory.isNotEmpty)
                TextButton(
                  onPressed: () => setState(() => _scenarioHistory.clear()),
                  child: const Text('Очистить', style: TextStyle(fontSize: 11, color: Colors.white54)),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (_scenarioHistory.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF150C0A).withValues(alpha: 0.9),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: gold.withValues(alpha: 0.25)),
              ),
              child: const Text(
                'Пока пусто. Опубликуйте свой сценарий — запрос и объяснение появятся здесь.',
                style: TextStyle(fontSize: 12, color: Colors.white60),
              ),
            )
          else
            ..._scenarioHistory.map((entry) {
              final isGood = entry.deltaSeconds >= 0;
              final sign = isGood ? '+' : '';
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF160D0B).withValues(alpha: 0.95),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isGood ? const Color(0xFF81C784).withValues(alpha: 0.5) : const Color(0xFFFF6E6E).withValues(alpha: 0.5),
                  ),
                ),
                child: InkWell(
                  onTap: () {
                    setState(() {
                      _customTitleCtrl.text = entry.promptTitle;
                      _customSummaryCtrl.text = entry.promptSummary;
                      _customCategory = entry.category;
                      _customImpactSeconds = entry.deltaSeconds.toDouble();
                      _lastAiAssessment = AiAssessment(
                        category: entry.category,
                        deltaSeconds: entry.deltaSeconds,
                        verdict: entry.verdict,
                        reason: 'Из журнала (${entry.timeLabel})',
                        explanation: entry.explanation,
                      );
                    });
                  },
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              entry.promptTitle,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFFEFE4C4)),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '$sign${entry.deltaSeconds}с',
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 12,
                              color: isGood ? const Color(0xFF81C784) : const Color(0xFFFF6E6E),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${entry.category} · ${entry.verdict} · ${entry.published ? 'В ленте' : 'Черновик'} · ${entry.timeLabel}',
                        style: const TextStyle(fontSize: 10, color: Colors.white54),
                      ),
                      if (entry.promptSummary.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text('Запрос: ${entry.promptSummary}', style: const TextStyle(fontSize: 11, color: Colors.white70)),
                      ],
                      const SizedBox(height: 6),
                      Text(
                        entry.explanation,
                        style: TextStyle(
                          fontSize: 11,
                          height: 1.35,
                          color: isGood ? const Color(0xFFA5D6A7) : const Color(0xFFFFAB91),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildMainClockTab(Color gold) {
    const brightYellow = Color(0xFFFFD54F);
    final gaugeCategories = _categories.skip(1).toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildClockHeroCard(
            gold: gold,
            seconds: _effectiveSeconds,
            badgeText: 'ОНЛАЙН • $_lastSyncLabel • ${_formatDate(_selectedDate)}',
            commentText: _calendarAlgorithmComment,
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TextButton.icon(
                onPressed: _pickCalendarDate,
                icon: const Icon(Icons.calendar_month, size: 16, color: brightYellow),
                label: const Text('Дата отчёта', style: TextStyle(color: brightYellow, fontSize: 12)),
              ),
              const SizedBox(width: 8),
              TextButton(
                onPressed: _resetAll,
                child: const Text('Сбросить', style: TextStyle(fontSize: 12, color: Colors.white70)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            'ШКАЛЫ ФАКТОРОВ РИСКА',
            style: TextStyle(color: Color(0xFFE8C868), fontSize: 12, letterSpacing: 1.8, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: gaugeCategories.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.05,
            ),
            itemBuilder: (context, i) {
              final cat = gaugeCategories[i];
              final delta = _categoryImpact(cat);
              final norm = ((delta + 20) / 40).clamp(0.0, 1.0);
              final isGood = delta >= 0;
              final activeFilter = _selectedCategory == cat;

              return InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => setState(() => _selectedCategory = activeFilter ? 'ВСЕ' : cat),
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: (activeFilter ? const Color(0xFF330B0A) : const Color(0xFF150C0A)).withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: activeFilter ? brightYellow : gold.withValues(alpha: 0.35),
                      width: activeFilter ? 1.5 : 1.0,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 44,
                        height: 44,
                        child: CustomPaint(
                          painter: MiniGaugePainter(
                            value: norm,
                            color: isGood ? const Color(0xFF81C784) : const Color(0xFFFF5252),
                            trackColor: Colors.white12,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${delta >= 0 ? '+' : ''}$deltaс',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: isGood ? const Color(0xFF81C784) : const Color(0xFFFF6E6E),
                        ),
                      ),
                      Text(cat, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 9, color: Colors.white70)),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'ОНЛАЙН-ЛЕНТА НОВОСТЕЙ',
                style: TextStyle(color: Color(0xFFE8C868), fontSize: 13, letterSpacing: 1.6, fontWeight: FontWeight.bold),
              ),
              TextButton.icon(
                onPressed: () => _refreshNewsFeed(),
                icon: const Icon(Icons.refresh, size: 16, color: brightYellow),
                label: const Text('Обновить', style: TextStyle(color: brightYellow, fontSize: 12)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _categories.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, i) {
                final cat = _categories[i];
                final selected = cat == _selectedCategory;
                return ChoiceChip(
                  label: Text(
                    cat,
                    style: TextStyle(
                      fontSize: 11,
                      color: selected ? Colors.black : const Color(0xFFEFE4C4),
                      fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                  selected: selected,
                  selectedColor: gold,
                  backgroundColor: const Color(0xFF1A100D),
                  onSelected: (_) => setState(() => _selectedCategory = cat),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          ..._filteredNews.map((item) {
            final sign = item.impactSeconds >= 0 ? '+' : '';
            final isGood = item.impactSeconds >= 0;
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    const Color(0xFF2E0B0B).withValues(alpha: 0.94),
                    const Color(0xFF160908).withValues(alpha: 0.94),
                  ],
                ),
                borderRadius: BorderRadius.circular(15),
                border: Border.all(
                  color: isGood ? const Color(0xFF81C784).withValues(alpha: 0.7) : gold.withValues(alpha: 0.75),
                ),
              ),
              child: ListTile(
                onTap: () => _openNewsDetail(item),
                title: Row(
                  children: [
                    Expanded(child: Text(item.title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13))),
                    const SizedBox(width: 6),
                    Text(
                      '$sign${item.impactSeconds}с',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: isGood ? const Color(0xFF81C784) : const Color(0xFFFF6E6E),
                      ),
                    ),
                  ],
                ),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    '${item.category} • ${item.publishedAt} • ${item.summary}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, color: Colors.white60),
                  ),
                ),
                trailing: IconButton(
                  tooltip: 'Обновить новость из блока',
                  icon: const Icon(Icons.refresh, color: Color(0xFFFFD54F)),
                  onPressed: () => _refreshSingleNews(item),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildArchiveTab(Color gold) {
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      itemCount: _timeline.length,
      itemBuilder: (context, i) {
        final p = _timeline[i];
        final isLast = i == _timeline.length - 1;
        final isExpanded = _expandedYearIndex == i;
        final nodeColor = p.isCrimson ? const Color(0xFFD32F2F) : gold;

        void toggleExpand() => setState(() => _expandedYearIndex = isExpanded ? null : i);

        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                flex: 3,
                child: InkWell(
                  onTap: toggleExpand,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 12, right: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(p.title, textAlign: TextAlign.right, style: const TextStyle(fontSize: 11, color: Colors.white70)),
                        Text(p.subtitle, textAlign: TextAlign.right, style: const TextStyle(fontSize: 10, color: Colors.white38)),
                      ],
                    ),
                  ),
                ),
              ),
              SizedBox(
                width: 34,
                child: Column(
                  children: [
                    GestureDetector(
                      onTap: toggleExpand,
                      child: Container(
                        width: 22,
                        height: 22,
                        margin: const EdgeInsets.only(top: 10),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: gold, width: 1.6),
                          boxShadow: [BoxShadow(color: nodeColor.withValues(alpha: 0.75), blurRadius: 12)],
                        ),
                        child: Center(
                          child: Container(width: 10, height: 10, decoration: BoxDecoration(shape: BoxShape.circle, color: nodeColor)),
                        ),
                      ),
                    ),
                    if (!isLast) Expanded(child: Container(width: 1.5, color: gold.withValues(alpha: 0.65))),
                  ],
                ),
              ),
              Expanded(
                flex: 5,
                child: Padding(
                  padding: const EdgeInsets.only(left: 10, bottom: 22, top: 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      InkWell(
                        onTap: toggleExpand,
                        borderRadius: BorderRadius.circular(8),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${p.year} — ${p.timeLabel}',
                                  style: const TextStyle(color: Color(0xFFEFE4C4), fontWeight: FontWeight.w600, fontSize: 14),
                                ),
                              ),
                              Icon(isExpanded ? Icons.expand_less : Icons.expand_more, size: 18, color: gold.withValues(alpha: 0.8)),
                            ],
                          ),
                        ),
                      ),
                      AnimatedCrossFade(
                        firstChild: const SizedBox.shrink(),
                        secondChild: Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(top: 6),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFF190B09).withValues(alpha: 0.95),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: gold.withValues(alpha: 0.35)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(p.details, style: const TextStyle(color: Color(0xFFFFD54F), fontSize: 11, fontWeight: FontWeight.w600)),
                              const SizedBox(height: 6),
                              Text(p.explanation, style: const TextStyle(color: Colors.white70, fontSize: 12, height: 1.45)),
                              const SizedBox(height: 6),
                              TextButton(
                                style: TextButton.styleFrom(
                                  padding: EdgeInsets.zero,
                                  minimumSize: const Size(0, 28),
                                  foregroundColor: const Color(0xFFFFD54F),
                                ),
                                onPressed: () {
                                  setState(() {
                                    _baseSeconds = p.baseSeconds;
                                    _tickOffsetSeconds = 0;
                                    _selectedDate = DateTime(p.year, 1, 24);
                                    _currentIndex = 1;
                                  });
                                },
                                child: const Text('Подставить год в часы →', style: TextStyle(fontSize: 11)),
                              ),
                            ],
                          ),
                        ),
                        crossFadeState: isExpanded ? CrossFadeState.showSecond : CrossFadeState.showFirst,
                        duration: const Duration(milliseconds: 220),
                      ),
                      if (p.isRecord) ...[
                        const SizedBox(height: 10),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(colors: [Color(0xFF6B0D0D), Color(0xFF280505)]),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: const Color(0xFFFF6E6E), width: 1.3),
                          ),
                          child: Column(
                            children: [
                              const Text(
                                'ТЕКУЩИЙ РЕКОРД',
                                style: TextStyle(letterSpacing: 1.6, fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFFFFE082)),
                              ),
                              const SizedBox(height: 10),
                              SizedBox(
                                width: 68,
                                height: 68,
                                child: CustomPaint(
                                  painter: Roman3DClockPainter(
                                    secondsToMidnight: _effectiveSeconds,
                                    gold: const Color(0xFFEFE4C4),
                                    crimson: const Color(0xFFFF5252),
                                    yellow: const Color(0xFFFFD54F),
                                    pulse: 0.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSettingsTab(Color gold) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SwitchListTile(
          activeThumbColor: gold,
          title: const Text('Онлайн-автообновление'),
          subtitle: Text(
            _onlineAutoRefresh
                ? 'Каждые ${_formatIntervalLabel(_refreshIntervalMinutes)} · синхр. $_lastSyncLabel'
                : 'Выключено — только ручное обновление',
          ),
          value: _onlineAutoRefresh,
          onChanged: (v) {
            setState(() => _onlineAutoRefresh = v);
            _restartAutoRefreshTimer();
          },
        ),
        Container(
          margin: const EdgeInsets.symmetric(vertical: 6),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFF160D0B).withValues(alpha: 0.94),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: gold.withValues(alpha: 0.3)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'ЧАСТОТА АВТООБНОВЛЕНИЯ (1 МИН — 24 Ч)',
                style: TextStyle(fontSize: 11, letterSpacing: 1.2, color: Color(0xFFE8C868), fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _refreshIntervals.map((mins) {
                  final active = _refreshIntervalMinutes == mins;
                  return ChoiceChip(
                    label: Text(
                      _formatIntervalLabel(mins),
                      style: TextStyle(
                        fontSize: 12,
                        color: active ? Colors.black : const Color(0xFFEFE4C4),
                        fontWeight: active ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                    selected: active,
                    selectedColor: gold,
                    backgroundColor: const Color(0xFF231310),
                    onSelected: (_) {
                      setState(() {
                        _refreshIntervalMinutes = mins;
                        _onlineAutoRefresh = true;
                      });
                      _restartAutoRefreshTimer();
                    },
                  );
                }).toList(),
              ),
            ],
          ),
        ),
        SwitchListTile(
          activeThumbColor: gold,
          title: const Text('Пуш-уведомления'),
          subtitle: const Text('Баннер сверху при обновлении ленты и сдвигах'),
          value: _pushAlertsEnabled,
          onChanged: (v) => setState(() => _pushAlertsEnabled = v),
        ),
        SwitchListTile(
          activeThumbColor: gold,
          title: const Text('Звуковое оповещение'),
          subtitle: const Text('Сигнал при свежих новостях и тревожных сдвигах'),
          value: _soundAlertsEnabled,
          onChanged: (v) {
            setState(() => _soundAlertsEnabled = v);
            if (v) _playAlertSound();
          },
        ),
        SwitchListTile(
          activeThumbColor: gold,
          title: const Text('Живой тик секунд'),
          subtitle: const Text('Выключен по умолчанию: расчёт от факторов'),
          value: _liveTickEnabled,
          onChanged: (v) => setState(() => _liveTickEnabled = v),
        ),
        ListTile(
          title: const Text('Базовая точка'),
          subtitle: Text('$_baseSeconds сек'),
          trailing: DropdownButton<int>(
            dropdownColor: const Color(0xFF1E110F),
            value: _baseSeconds,
            items: const [
              DropdownMenuItem(value: 60, child: Text('60 сек')),
              DropdownMenuItem(value: 90, child: Text('90 сек')),
              DropdownMenuItem(value: 120, child: Text('120 сек')),
              DropdownMenuItem(value: 300, child: Text('300 сек')),
            ],
            onChanged: (v) {
              if (v == null) return;
              setState(() {
                _baseSeconds = v;
                _tickOffsetSeconds = 0;
              });
            },
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'ЖУРНАЛ УВЕДОМЛЕНИЙ',
          style: TextStyle(color: Color(0xFFE8C868), fontSize: 12, letterSpacing: 1.5, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        ..._pushHistory.map(
          (entry) => Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF160D0B).withValues(alpha: 0.94),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: gold.withValues(alpha: 0.25)),
            ),
            child: Row(
              children: [
                Icon(
                  entry.deltaSeconds >= 0 ? Icons.arrow_upward : Icons.arrow_downward,
                  size: 16,
                  color: entry.deltaSeconds >= 0 ? const Color(0xFF81C784) : const Color(0xFFFF6E6E),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(entry.title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                      Text(entry.body, style: const TextStyle(color: Colors.white60, fontSize: 11)),
                    ],
                  ),
                ),
                Text(entry.timeLabel, style: const TextStyle(color: Colors.white38, fontSize: 10)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class AiAssessment {
  const AiAssessment({
    required this.category,
    required this.deltaSeconds,
    required this.verdict,
    required this.reason,
    required this.explanation,
  });

  final String category;
  final int deltaSeconds;
  final String verdict;
  final String reason;
  final String explanation;
}

class ScenarioLogEntry {
  const ScenarioLogEntry({
    required this.promptTitle,
    required this.promptSummary,
    required this.category,
    required this.deltaSeconds,
    required this.verdict,
    required this.explanation,
    required this.timeLabel,
    required this.published,
  });

  final String promptTitle;
  final String promptSummary;
  final String category;
  final int deltaSeconds;
  final String verdict;
  final String explanation;
  final String timeLabel;
  final bool published;
}

class GothicWatermarkWallpaperPainter extends CustomPainter {
  GothicWatermarkWallpaperPainter({required this.gold});
  final Color gold;

  @override
  void paint(Canvas canvas, Size size) {
    final tp = TextPainter(
      text: TextSpan(
        text: 'ЧСД',
        style: TextStyle(
          fontSize: 82,
          fontWeight: FontWeight.w900,
          letterSpacing: 14,
          color: gold.withValues(alpha: 0.048),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    const stepY = 195.0;
    const stepX = 330.0;
    int row = 0;

    for (double y = -40; y < size.height + 120; y += stepY) {
      final offsetX = (row % 2 == 0) ? -40.0 : 95.0;
      for (double x = offsetX; x < size.width + 120; x += stepX) {
        canvas.save();
        canvas.translate(x, y);
        canvas.rotate(-0.18);
        tp.paint(canvas, Offset.zero);
        canvas.restore();
      }
      row++;
    }
  }

  @override
  bool shouldRepaint(covariant GothicWatermarkWallpaperPainter old) => old.gold != gold;
}

class GothicHeaderRulePainter extends CustomPainter {
  GothicHeaderRulePainter({required this.gold});
  final Color gold;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = gold.withValues(alpha: 0.72)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;

    final mid = size.width / 2;
    canvas.drawLine(const Offset(0, 2), Offset(size.width, 2), p);
    final path = Path()
      ..moveTo(mid - 22, 2)
      ..lineTo(mid - 9, 9)
      ..lineTo(mid, 16)
      ..lineTo(mid + 9, 9)
      ..lineTo(mid + 22, 2);
    canvas.drawPath(path, p);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _PushBannerCard extends StatelessWidget {
  const _PushBannerCard({
    required this.data,
    required this.gold,
    required this.onDismiss,
    required this.onOpen,
  });

  final PushBannerData data;
  final Color gold;
  final VoidCallback onDismiss;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final isPositive = data.deltaSeconds >= 0;
    return Material(
      color: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFF3A0B0B), Color(0xFF140807)]),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: gold, width: 1.2),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.65), blurRadius: 16)],
        ),
        child: Row(
          children: [
            Icon(
              Icons.notifications_active,
              color: isPositive ? const Color(0xFF81C784) : const Color(0xFFFFD54F),
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: InkWell(
                onTap: data.linkedNews != null ? onOpen : null,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(data.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFFFFE082))),
                    Text(data.message, style: const TextStyle(fontSize: 11, color: Colors.white70)),
                  ],
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close, size: 16, color: Colors.white54),
              onPressed: onDismiss,
            ),
          ],
        ),
      ),
    );
  }
}

class SketchBottomNav extends StatelessWidget {
  const SketchBottomNav({
    super.key,
    required this.currentIndex,
    required this.gold,
    required this.onTap,
  });

  final int currentIndex;
  final Color gold;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final icons = [Icons.edit_note, Icons.schedule, Icons.timeline, Icons.notifications_outlined];
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF0E0C0A),
        border: Border(top: BorderSide(color: gold.withValues(alpha: 0.65))),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: List.generate(icons.length, (i) {
              final active = i == currentIndex;
              return InkWell(
                onTap: () => onTap(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: active ? Border.all(color: gold, width: 1.4) : null,
                    boxShadow: active ? [BoxShadow(color: gold.withValues(alpha: 0.3), blurRadius: 12)] : null,
                  ),
                  child: Icon(icons[i], size: 25, color: active ? const Color(0xFFFFE082) : gold.withValues(alpha: 0.72)),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

class GearPainter extends CustomPainter {
  GearPainter({required this.color, required this.teeth});
  final Color color;
  final int teeth;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final rOuter = size.width / 2;
    final rInner = rOuter * 0.72;
    final path = Path();

    for (int i = 0; i < teeth; i++) {
      final a0 = (i / teeth) * math.pi * 2;
      final a1 = a0 + (math.pi / teeth) * 0.45;
      final a2 = a0 + (math.pi / teeth);
      final a3 = a0 + (math.pi / teeth) * 1.45;

      final p0 = Offset(c.dx + rInner * math.cos(a0), c.dy + rInner * math.sin(a0));
      final p1 = Offset(c.dx + rOuter * math.cos(a1), c.dy + rOuter * math.sin(a1));
      final p2 = Offset(c.dx + rOuter * math.cos(a2), c.dy + rOuter * math.sin(a2));
      final p3 = Offset(c.dx + rInner * math.cos(a3), c.dy + rInner * math.sin(a3));

      if (i == 0) path.moveTo(p0.dx, p0.dy);
      path.lineTo(p1.dx, p1.dy);
      path.lineTo(p2.dx, p2.dy);
      path.lineTo(p3.dx, p3.dy);
    }
    path.close();

    canvas.drawPath(path, Paint()..color = color..style = PaintingStyle.stroke..strokeWidth = 1.6);
    canvas.drawCircle(c, rInner * 0.45, Paint()..color = color..style = PaintingStyle.stroke..strokeWidth = 1.4);
  }

  @override
  bool shouldRepaint(covariant GearPainter old) => old.color != color || old.teeth != teeth;
}

class RiskBarPainter extends CustomPainter {
  RiskBarPainter({required this.progress});
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = const Color(0xFF1A100E));
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width * progress, size.height),
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFD4AF37), Color(0xFFFF8F00), Color(0xFFFF3D3D)],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant RiskBarPainter old) => old.progress != progress;
}

class MiniGaugePainter extends CustomPainter {
  MiniGaugePainter({required this.value, required this.color, required this.trackColor});
  final double value;
  final Color color;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width / 2 - 4;
    const startAngle = math.pi * 0.75;
    const sweep = math.pi * 1.5;

    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r),
      startAngle,
      sweep,
      false,
      Paint()..color = trackColor..style = PaintingStyle.stroke..strokeWidth = 4..strokeCap = StrokeCap.round,
    );
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r),
      startAngle,
      sweep * value,
      false,
      Paint()..color = color..style = PaintingStyle.stroke..strokeWidth = 4..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant MiniGaugePainter old) => old.value != value || old.color != color;
}

class Roman3DClockPainter extends CustomPainter {
  Roman3DClockPainter({
    required this.secondsToMidnight,
    required this.gold,
    required this.crimson,
    required this.yellow,
    required this.pulse,
  });

  final int secondsToMidnight;
  final Color gold;
  final Color crimson;
  final Color yellow;
  final double pulse;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width / 2;

    canvas.drawCircle(c, r - 3, Paint()..color = gold..style = PaintingStyle.stroke..strokeWidth = 3.4);
    canvas.drawCircle(c, r - 8, Paint()..color = gold.withValues(alpha: 0.45)..style = PaintingStyle.stroke..strokeWidth = 1.0);
    canvas.drawCircle(
      c,
      r - 9,
      Paint()..shader = const RadialGradient(colors: [Color(0xFF330909), Color(0xFF0A0505)]).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r - 20),
      -math.pi,
      math.pi / 2,
      false,
      Paint()..color = crimson.withValues(alpha: 0.35 + 0.3 * pulse)..style = PaintingStyle.stroke..strokeWidth = 13,
    );

    for (int i = 0; i < 60; i++) {
      final angle = (i * 6 - 90) * math.pi / 180;
      final isHour = i % 5 == 0;
      final isDanger = i >= 45 || i == 0;
      final inner = isHour ? r - 26 : r - 18;
      final outer = r - 11;
      canvas.drawLine(
        Offset(c.dx + inner * math.cos(angle), c.dy + inner * math.sin(angle)),
        Offset(c.dx + outer * math.cos(angle), c.dy + outer * math.sin(angle)),
        Paint()
          ..color = isDanger ? (isHour ? yellow : gold.withValues(alpha: 0.8)) : Colors.white24
          ..strokeWidth = isHour ? 2.4 : 1.0,
      );
    }

    const romans = {0: 'XII', 3: 'III', 6: 'VI', 9: 'IX', 10: 'X', 11: 'XI'};
    romans.forEach((hour, label) {
      final angle = (hour * 30 - 90) * math.pi / 180;
      final textR = r - 40;
      final tp = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(color: hour == 0 ? yellow : gold, fontSize: hour == 0 ? 16 : 11, fontWeight: FontWeight.bold),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(c.dx + textR * math.cos(angle) - tp.width / 2, c.dy + textR * math.sin(angle) - tp.height / 2));
    });

    final frac = (secondsToMidnight.clamp(0, 600)) / 60.0;
    final minAngle = (-90 - frac * 6) * math.pi / 180;
    final hrAngle = (-90 - frac * 0.5) * math.pi / 180;

    canvas.drawLine(
      c,
      Offset(c.dx + r * 0.44 * math.cos(hrAngle), c.dy + r * 0.44 * math.sin(hrAngle)),
      Paint()..color = gold..strokeWidth = 4.6..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      c,
      Offset(c.dx + r * 0.72 * math.cos(minAngle), c.dy + r * 0.72 * math.sin(minAngle)),
      Paint()..color = const Color(0xFFFF4242)..strokeWidth = 3.0..strokeCap = StrokeCap.round,
    );

    canvas.drawArc(
      Rect.fromCircle(center: Offset(c.dx - r * 0.15, c.dy - r * 0.2), radius: r * 0.55),
      -math.pi * 0.85,
      math.pi * 0.55,
      false,
      Paint()..color = Colors.white.withValues(alpha: 0.06)..style = PaintingStyle.stroke..strokeWidth = 10..strokeCap = StrokeCap.round,
    );

    canvas.drawCircle(c, 8, Paint()..color = gold);
    canvas.drawCircle(c, 3.5, Paint()..color = const Color(0xFF140605));
  }

  @override
  bool shouldRepaint(covariant Roman3DClockPainter old) =>
      old.secondsToMidnight != secondsToMidnight || old.pulse != pulse;
}

class ScenarioPreset {
  const ScenarioPreset({
    required this.category,
    required this.title,
    required this.summary,
    required this.defaultDelta,
  });

  final String category;
  final String title;
  final String summary;
  final int defaultDelta;
}

class NewsItem {
  NewsItem({
    required this.category,
    required this.title,
    required this.summary,
    required this.fullText,
    required this.sourceName,
    required this.sourceUrl,
    required this.publishedAt,
    required this.impactSeconds,
  });

  final String category;
  final String title;
  final String summary;
  final String fullText;
  final String sourceName;
  final String sourceUrl;
  final String publishedAt;
  final int impactSeconds;
}

class TimelinePoint {
  const TimelinePoint({
    required this.year,
    required this.timeLabel,
    required this.title,
    required this.subtitle,
    required this.details,
    required this.explanation,
    required this.baseSeconds,
    this.isCrimson = false,
    this.isRecord = false,
  });

  final int year;
  final String timeLabel;
  final String title;
  final String subtitle;
  final String details;
  final String explanation;
  final int baseSeconds;
  final bool isCrimson;
  final bool isRecord;
}

class PushBannerData {
  const PushBannerData({required this.title, required this.message, required this.deltaSeconds, this.linkedNews});
  final String title;
  final String message;
  final int deltaSeconds;
  final NewsItem? linkedNews;
}

class PushLogEntry {
  const PushLogEntry({required this.title, required this.body, required this.deltaSeconds, required this.timeLabel});
  final String title;
  final String body;
  final int deltaSeconds;
  final String timeLabel;
}
