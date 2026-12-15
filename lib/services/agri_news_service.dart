// lib/services/agri_news_service.dart
// Agri News — fetches RSS feeds from Zimbabwean outlets (agriculture-related items only).
// Hybrid: live when online, cached (last 20 articles) when offline.
// Developed by Sir Enocks — Cor Technologies

import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

// ---------------------------------------------------------------------------
// MODEL
// ---------------------------------------------------------------------------

class NewsArticle {
  final String id;
  final String title;
  final String summary;
  final String? imageUrl;
  final String source;
  final String sourceUrl;
  final String category;
  final DateTime publishedAt;
  final bool isRead;

  const NewsArticle({
    required this.id,
    required this.title,
    required this.summary,
    this.imageUrl,
    required this.source,
    required this.sourceUrl,
    required this.category,
    required this.publishedAt,
    this.isRead = false,
  });

  String get timeAgo {
    final diff = DateTime.now().difference(publishedAt);
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    const months = [
      '', 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${publishedAt.day} ${months[publishedAt.month]}';
  }

  String get categoryEmoji {
    switch (category) {
      case 'Crop Alerts':    return '🌾';
      case 'Market':         return '📊';
      case 'Weather':        return '🌦️';
      case 'Policy':         return '🏛️';
      case 'Livestock':      return '🐄';
      case 'Horticulture':   return '🥬';
      case 'Finance':        return '💰';
      case 'Tips & Advice':  return '💡';
      default:               return '📰';
    }
  }

  NewsArticle copyWith({bool? isRead}) => NewsArticle(
        id: id,
        title: title,
        summary: summary,
        imageUrl: imageUrl,
        source: source,
        sourceUrl: sourceUrl,
        category: category,
        publishedAt: publishedAt,
        isRead: isRead ?? this.isRead,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'summary': summary,
        'image_url': imageUrl,
        'source': source,
        'source_url': sourceUrl,
        'category': category,
        'published_at': publishedAt.toIso8601String(),
        'is_read': isRead,
      };

  factory NewsArticle.fromJson(Map<String, dynamic> j) => NewsArticle(
        id: j['id'],
        title: j['title'],
        summary: j['summary'],
        imageUrl: j['image_url'],
        source: j['source'],
        sourceUrl: j['source_url'],
        category: j['category'],
        publishedAt: DateTime.parse(j['published_at']),
        isRead: j['is_read'] ?? false,
      );
}

// ---------------------------------------------------------------------------
// NEWS RESULT
// ---------------------------------------------------------------------------

class NewsResult {
  final List<NewsArticle> articles;
  final bool isFromCache;
  final String? error;
  final DateTime fetchedAt;

  const NewsResult({
    required this.articles,
    required this.fetchedAt,
    this.isFromCache = false,
    this.error,
  });
}

// ---------------------------------------------------------------------------
// SERVICE
// ---------------------------------------------------------------------------

class AgriNewsService {
  static const _cacheKey      = 'agri_news_cache_v1';
  static const _timestampKey  = 'agri_news_timestamp';
  static const _readIdsKey    = 'agri_news_read_ids';
  static const _cacheMaxAge   = 60; // minutes
  static const _maxCached     = 20;

  // RSS-to-JSON proxy (rss2json.com — free tier, no key needed)
  static const _rssProxy = 'https://api.rss2json.com/v1/api.json?rss_url=';

  // Zimbabwean outlets only. WordPress "search" feeds (?s=...&feed=rss2) return
  // only posts that match the word, so they are our agriculture-focused
  // sources. General feeds follow and are filtered by _isAgriRelevant. A feed
  // that cannot be fetched is skipped, so a dead feed never breaks the screen.
  static const List<Map<String, String>> _feeds = [
    {
      'url': 'https://www.herald.co.zw/?s=agriculture&feed=rss2',
      'source': 'The Herald',
      'category': 'Policy',
    },
    {
      'url': 'https://www.herald.co.zw/?s=farmers&feed=rss2',
      'source': 'The Herald',
      'category': 'Policy',
    },
    {
      'url': 'https://www.chronicle.co.zw/?s=agriculture&feed=rss2',
      'source': 'The Chronicle',
      'category': 'Policy',
    },
    {
      'url': 'https://www.chronicle.co.zw/?s=farmers&feed=rss2',
      'source': 'The Chronicle',
      'category': 'Policy',
    },
    {
      'url': 'https://www.herald.co.zw/feed/',
      'source': 'The Herald',
      'category': 'Policy',
    },
    {
      'url': 'https://www.chronicle.co.zw/feed/',
      'source': 'The Chronicle',
      'category': 'Policy',
    },
    {
      'url': 'https://www.newsday.co.zw/feed/',
      'source': 'NewsDay Zimbabwe',
      'category': 'Market',
    },
    {
      'url': 'https://www.theindependent.co.zw/feed/',
      'source': 'Zimbabwe Independent',
      'category': 'Policy',
    },
    {
      'url': 'https://www.dailynews.co.zw/feed',
      'source': 'Daily News',
      'category': 'Market',
    },
  ];

  // ---------------------------------------------------------------------------
  // LOAD — online first, fallback to cache, fallback to curated static
  // ---------------------------------------------------------------------------

  static Future<NewsResult> loadNews({bool forceRefresh = false}) async {
    final prefs = await SharedPreferences.getInstance();

    if (!forceRefresh) {
      final cached = _loadCache(prefs);
      if (cached != null) return cached;
    }

    // Try fetching live — track whether we had a network error
    bool networkFailed = false;
    try {
      final articles = await _fetchFromFeeds();
      if (articles.isNotEmpty) {
        await _saveCache(prefs, articles);
        return NewsResult(
          articles: _applyReadState(articles, prefs),
          fetchedAt: DateTime.now(),
          isFromCache: false,
        );
      }
      // Feeds reachable but returned no matching articles —
      // show static content silently (no error banner)
    } catch (_) {
      networkFailed = true;
    }

    // Stale cache — show with offline notice only if network actually failed
    final stale = _loadCache(prefs, ignoreAge: true);
    if (stale != null) {
      return NewsResult(
        articles: stale.articles,
        fetchedAt: stale.fetchedAt,
        isFromCache: true,
        error: networkFailed ? 'Offline — showing cached news.' : null,
      );
    }

    // Static curated fallback — only show error banner if truly offline
    final staticArticles = _staticArticles();
    return NewsResult(
      articles: _applyReadState(staticArticles, prefs),
      fetchedAt: DateTime.now(),
      isFromCache: false,
      error: networkFailed ? 'You are offline — showing farming tips.' : null,
    );
  }

  // ---------------------------------------------------------------------------
  // FETCH FROM RSS FEEDS
  // ---------------------------------------------------------------------------

  static Future<List<NewsArticle>> _fetchFromFeeds() async {
    // All feeds are fetched at the same time so many feeds stay fast.
    final results = await Future.wait(_feeds.map(_fetchOneFeed));
    final allArticles = results.expand((list) => list).toList();

    // Sort newest first, deduplicate, cap at _maxCached
    allArticles.sort((a, b) => b.publishedAt.compareTo(a.publishedAt));
    final seen = <String>{};
    return allArticles
        .where((a) => seen.add(a.title
            .toLowerCase()
            .substring(0, a.title.length.clamp(0, 40))))
        .take(_maxCached)
        .toList();
  }

  static Future<List<NewsArticle>> _fetchOneFeed(
      Map<String, String> feed) async {
    final out = <NewsArticle>[];
    try {
      final url =
          '$_rssProxy${Uri.encodeComponent(feed['url']!)}&count=10';
      final response = await http
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return out;

      final json = jsonDecode(response.body) as Map<String, dynamic>;
      if (json['status'] != 'ok') return out;

      final items = json['items'] as List? ?? [];
      for (final item in items) {
        final map = item as Map<String, dynamic>;

        final title = map['title'] as String? ?? '';
        final content = map['content'] as String? ?? '';
        if (!_isAgriRelevant(title, content)) continue;

        final pubDate = _parseDate(map['pubDate'] as String? ?? '');
        final id = '${feed['source']}_${pubDate.millisecondsSinceEpoch}';

        final rawSummary =
            map['description'] as String? ?? map['content'] as String? ?? '';
        final summary = _stripHtml(rawSummary);

        final thumbnail = map['thumbnail'] as String?;
        final imageUrl = (thumbnail != null && thumbnail.isNotEmpty)
            ? thumbnail
            : _extractImageFromContent(content);

        out.add(NewsArticle(
          id: id,
          title: title.isEmpty ? 'Untitled' : title,
          summary: summary.length > 300
              ? '${summary.substring(0, 297)}…'
              : summary,
          imageUrl: imageUrl,
          source: feed['source']!,
          sourceUrl: map['link'] as String? ?? '',
          category: _classifyCategory(title, content, feed['category']!),
          publishedAt: pubDate,
        ));
      }
    } catch (_) {
      // skip a failed feed
    }
    return out;
  }

  // ---------------------------------------------------------------------------
  // CACHE HELPERS
  // ---------------------------------------------------------------------------

  static NewsResult? _loadCache(SharedPreferences prefs,
      {bool ignoreAge = false}) {
    final tsStr = prefs.getString(_timestampKey);
    if (tsStr == null) return null;

    final ts  = DateTime.parse(tsStr);
    final age = DateTime.now().difference(ts).inMinutes;
    if (!ignoreAge && age > _cacheMaxAge) return null;

    try {
      final json = prefs.getString(_cacheKey);
      if (json == null) return null;
      final list = jsonDecode(json) as List;
      final articles = list
          .map((e) => NewsArticle.fromJson(e as Map<String, dynamic>))
          .toList();
      return NewsResult(
        articles: _applyReadState(articles, prefs),
        fetchedAt: ts,
        isFromCache: true,
      );
    } catch (_) {
      return null;
    }
  }

  static Future<void> _saveCache(
      SharedPreferences prefs, List<NewsArticle> articles) async {
    await prefs.setString(
        _cacheKey, jsonEncode(articles.map((a) => a.toJson()).toList()));
    await prefs.setString(_timestampKey, DateTime.now().toIso8601String());
  }

  // ---------------------------------------------------------------------------
  // READ STATE
  // ---------------------------------------------------------------------------

  static List<NewsArticle> _applyReadState(
      List<NewsArticle> articles, SharedPreferences prefs) {
    final readIds =
        prefs.getStringList(_readIdsKey)?.toSet() ?? <String>{};
    return articles
        .map((a) => a.copyWith(isRead: readIds.contains(a.id)))
        .toList();
  }

  static Future<void> markAsRead(String articleId) async {
    final prefs = await SharedPreferences.getInstance();
    final ids = prefs.getStringList(_readIdsKey) ?? [];
    if (!ids.contains(articleId)) {
      ids.add(articleId);
      await prefs.setStringList(_readIdsKey, ids);
    }
  }

  // ---------------------------------------------------------------------------
  // CLASSIFICATION HELPERS
  // ---------------------------------------------------------------------------

  // Words that clearly mean farming (whole-word matches, so "Washington" or
  // "England" can no longer count as "ton" or "land").
  static final RegExp _strongAgri = RegExp(
    r'\b(farm\w*|agricultur\w*|agribusiness|agri[- ]\w+|agronom\w*|crops?|'
    r'harvest\w*|maize|tobacco|wheat|sorghum|millet|soya\w*|soybeans?|'
    r'groundnuts?|cotton|horticultur\w*|livestock|cattle|goats?|poultry|'
    r'dairy|beef|irrigation|fertili[sz]er\w*|seeds?|agritex|gmb|'
    r'grain marketing|pfumvudza|intwasa|command agriculture|armyworm|'
    r'locusts?|drought|food security|smallholder\w*|tillage|veterinar\w*|'
    r'foot and mouth|anthrax|contract farming|pesticide\w*|herbicide\w*|'
    r'fungicide\w*|tomato\w*|potato\w*|vegetables?|pigs?|abattoir\w*|'
    r'rangeland|pasture|dip ?tanks?|dipping)\b',
    caseSensitive: false,
  );

  // Headlines about sport, crime, entertainment or party politics.
  static final RegExp _offTopic = RegExp(
    r'\b(soccer|football|psl|warriors|dynamos|highlanders|caps united|'
    r'cricket|rugby|netball|athletics|boxing|concert|album|musician|'
    r'celebrity|gospel|movie|film|fashion|zanu|election|protest\w*|'
    r'arrest\w*|court|police|murder|accident)\b',
    caseSensitive: false,
  );

  static bool _isAgriRelevant(String title, String content) {
    // A clear farming term in the headline is enough.
    if (_strongAgri.hasMatch(title)) return true;
    // Otherwise reject sport / crime / politics headlines outright...
    if (_offTopic.hasMatch(title)) return false;
    // ...and accept only if the text uses several different farming terms.
    final distinct = _strongAgri
        .allMatches('$title $content')
        .map((m) => m.group(0)!.toLowerCase())
        .toSet();
    return distinct.length >= 3;
  }

  static String _classifyCategory(
      String title, String content, String defaultCat) {
    final t = '$title $content'.toLowerCase();

    if (t.contains('price') || t.contains('market') ||
        t.contains('export') || t.contains('import') ||
        t.contains('commodity') || t.contains('trade'))
      return 'Market';
    if (t.contains('pest') || t.contains('disease') ||
        t.contains('armyworm') || t.contains('locust') ||
        t.contains('blight') || t.contains('rust'))
      return 'Crop Alerts';
    if (t.contains('rain') || t.contains('drought') ||
        t.contains('flood') || t.contains('weather') ||
        t.contains('climate') || t.contains('el ni'))
      return 'Weather';
    if (t.contains('policy') || t.contains('government') ||
        t.contains('minister') || t.contains('law') ||
        t.contains('regulation') || t.contains('subsidy'))
      return 'Policy';
    if (t.contains('cattle') || t.contains('livestock') ||
        t.contains('poultry') || t.contains('dairy') ||
        t.contains('beef') || t.contains('pig'))
      return 'Livestock';
    if (t.contains('vegetable') || t.contains('tomato') ||
        t.contains('horticulture') || t.contains('onion'))
      return 'Horticulture';
    if (t.contains('loan') || t.contains('finance') ||
        t.contains('bank') || t.contains('credit') ||
        t.contains('insurance')) return 'Finance';

    return defaultCat;
  }

  // ---------------------------------------------------------------------------
  // HTML / DATE UTILS
  // ---------------------------------------------------------------------------

  static String _stripHtml(String html) {
    return html
        .replaceAll(RegExp(r'<[^>]*>'), ' ')
        .replaceAll(RegExp(r'&amp;'), '&')
        .replaceAll(RegExp(r'&nbsp;'), ' ')
        .replaceAll(RegExp(r'&lt;'), '<')
        .replaceAll(RegExp(r'&gt;'), '>')
        .replaceAll(RegExp(r'&quot;'), '"')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static String? _extractImageFromContent(String content) {
    final match = RegExp('<img[^>]+src=["\'](.*?)["\']')
        .firstMatch(content);
    return match?.group(1);
  }

  static DateTime _parseDate(String dateStr) {
    if (dateStr.isEmpty) return DateTime.now();
    try {
      return DateTime.parse(dateStr);
    } catch (_) {
      return DateTime.now();
    }
  }

  // ---------------------------------------------------------------------------
  // STATIC CURATED ARTICLES (offline fallback)
  // ---------------------------------------------------------------------------

  static List<NewsArticle> _staticArticles() {
    // Evergreen farming tips shown when no news can be loaded. These are
    // general guidance, not news, and contain no prices or dated claims.
    final now = DateTime.now();
    NewsArticle tip(int n, String title, String summary, String category) =>
        NewsArticle(
          id: 'tip_$n',
          title: title,
          summary: summary,
          source: 'AgricAssist ZW tips',
          sourceUrl: '',
          category: category,
          publishedAt: now.subtract(Duration(minutes: n)),
        );
    return [
      tip(
          1,
          'Prepare your soil before the rains',
          'Have your soil tested and apply lime or fertiliser only as the '
              'results recommend. Compost or well-rotted manure improves soil '
              'structure and water holding. Plan seed, fertiliser and labour '
              'needs early.',
          'Tips & Advice'),
      tip(
          2,
          'Scout maize regularly for fall armyworm',
          'From emergence, check young maize every week. Look inside the '
              'whorl for fresh chewing damage and frass. Early detection makes '
              'control easier. Ask your Agritex extension officer about '
              'registered products and follow the label exactly.',
          'Crop Alerts'),
      tip(
          3,
          'Keep your farm records up to date',
          'Record planting dates, inputs, spraying, harvests, sales and '
              'expenses as they happen. Good records show which crops and '
              'practices pay and help you plan the next season.',
          'Tips & Advice'),
      tip(
          4,
          'Protect your herd: vaccinate and report',
          'Follow the vaccination schedule advised by your veterinarian or '
              'the Department of Veterinary Services. Report suspected '
              'notifiable diseases such as foot and mouth or anthrax '
              'immediately and do not move sick animals.',
          'Livestock'),
      tip(
          5,
          'Read the label before you spray',
          'Always read the pesticide label for the dose, protective '
              'equipment and the waiting period before harvest. Never store '
              'chemicals in food or drink containers and keep them away from '
              'children.',
          'Tips & Advice'),
    ];
  }

  // ---------------------------------------------------------------------------
  // CATEGORIES
  // ---------------------------------------------------------------------------

  static const List<String> categories = [
    'All',
    'Crop Alerts',
    'Market',
    'Weather',
    'Policy',
    'Livestock',
    'Horticulture',
    'Finance',
    'Tips & Advice',
  ];
}