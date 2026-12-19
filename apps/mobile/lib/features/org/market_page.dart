/// 市场页：从 GitHub 索引拉取插件列表，支持分页懒加载。
///
/// 数据源是可替换的：默认读仓库里的 registry.json，后续接自建服务器
/// 只要换 [MarketSource]，页面代码不动。
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../data/org/plugin.dart';
import '../../data/org/plugin_store.dart';
import '../../org/theme.dart';
import '../../org/ui.dart';
import 'plugin_detail_page.dart';

/// 市场里的一条插件条目。
class MarketEntry {
  final String id;
  final String name;
  final String version;
  final String author;
  final String description;
  final List<String> tags;
  final String? downloadUrl;
  /// 备用下载地址：主源（CDN）失败时回退，避免单一源不可达导致装不上。
  final String? downloadAlt;
  final int? sizeKb;
  final int downloads;
  final int score;
  final DateTime? updatedAt;
  final bool featured;
  final int sections;

  const MarketEntry({
    required this.id,
    required this.name,
    required this.version,
    this.author = '',
    this.description = '',
    this.tags = const <String>[],
    this.downloadUrl,
    this.downloadAlt,
    this.sizeKb,
    this.downloads = 0,
    this.score = 0,
    this.updatedAt,
    this.featured = false,
    this.sections = 0,
  });

  factory MarketEntry.fromJson(Map<String, dynamic> j) => MarketEntry(
        id: (j['id'] as String?) ?? '',
        name: (j['name'] as String?) ?? '',
        version: (j['version'] as String?) ?? '0.0.0',
        author: (j['author'] as String?) ?? '',
        description: (j['description'] as String?) ?? '',
        tags: (j['tags'] as List?)?.whereType<String>().toList() ?? const <String>[],
        downloadUrl: j['download'] as String? ?? j['url'] as String?,
        downloadAlt: j['downloadAlt'] as String?,
        sizeKb: (j['sizeKb'] as num?)?.toInt(),
        downloads: (j['downloads'] as num?)?.toInt() ?? 0,
        score: (j['score'] as num?)?.toInt() ?? 0,
        updatedAt: DateTime.tryParse((j['updatedAt'] as String?) ?? ''),
        featured: (j['featured'] as bool?) ?? false,
        sections: (j['sections'] as num?)?.toInt() ?? 0,
      );
}

/// 市场数据源。预留接口：以后换成 HTTP 服务器只实现这个类。
abstract class MarketSource {
  String get label;
  Future<List<MarketEntry>> fetch();
}

/// 从 GitHub 拉索引，支持多个候选地址依次重试。
///
/// 为什么需要多源：raw.githubusercontent.com 在部分网络下不可达，
/// jsDelivr 通常更稳；两者内容相同，谁先用谁。
class GitHubRegistrySource implements MarketSource {
  final List<String> indexUrls;
  @override
  final String label;

  const GitHubRegistrySource({required this.indexUrls, this.label = 'GitHub 官方源'});

  @override
  Future<List<MarketEntry>> fetch() async {
    final errors = <String>[];
    for (final url in indexUrls) {
      try {
        return await _fetchOne(url);
      } catch (err) {
        errors.add('${Uri.parse(url).host}: $err');
      }
    }
    throw Exception(errors.join('\n'));
  }

  Future<List<MarketEntry>> _fetchOne(String url) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final req = await client.getUrl(Uri.parse(url));
      req.headers.set('User-Agent', 'ORG-bot');
      final res = await req.close().timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) {
        throw HttpException('HTTP ${res.statusCode}');
      }
      final body = await res.transform(utf8.decoder).join();
      final decoded = jsonDecode(body);
      final list = decoded is Map ? (decoded['plugins'] as List?) : decoded as List?;
      if (list == null) return <MarketEntry>[];
      return list
          .whereType<Map>()
          .map((e) => MarketEntry.fromJson(e.cast<String, dynamic>()))
          .where((e) => e.id.isNotEmpty)
          .toList();
    } finally {
      client.close(force: true);
    }
  }
}

/// 市场排序方式。
enum MarketSort {
  ranking('排行榜'),
  hot('最热'),
  latest('最新');

  const MarketSort(this.label);
  final String label;
}

class MarketPage extends StatefulWidget {
  const MarketPage({super.key});

  @override
  State<MarketPage> createState() => _MarketPageState();
}

class _MarketPageState extends State<MarketPage> {
  /// 默认源：三个候选依次尝试。接入自建服务器时只需换掉这个实例。
  ///
  /// 顺序很重要：jsDelivr 对 @main 引用有很长的缓存（可达数小时），
  /// 会把旧版 registry.json 一直吐回来，导致市场显示过期内容。
  /// raw.githubusercontent 缓存只有几分钟，所以放在最前面。
  MarketSource _source = const GitHubRegistrySource(
    indexUrls: <String>[
      'https://raw.githubusercontent.com/luckylaomo/changsheng-studio/main/registry.json',
      'https://gcore.jsdelivr.net/gh/luckylaomo/changsheng-studio@main/registry.json',
      'https://cdn.jsdelivr.net/gh/luckylaomo/changsheng-studio@main/registry.json',
    ],
  );

  /// 排序方式。
  MarketSort _sort = MarketSort.ranking;

  bool _loading = true;
  String? _error;
  List<MarketEntry> _entries = <MarketEntry>[];
  String _query = '';
  String _category = '全部';
  static const int _pageSize = 20;
  int _visible = _pageSize;

  final ScrollController _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _load();
  }

  @override
  void dispose() {
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    super.dispose();
  }

  /// 滚动到距底部 300px 时加载下一页。
  void _onScroll() {
    if (!_scroll.hasClients) return;
    final max = _scroll.position.maxScrollExtent;
    if (_scroll.position.pixels >= max - 300) {
      final filtered = _filtered.length;
      if (_visible < filtered) {
        setState(() => _visible = (_visible + _pageSize).clamp(0, filtered));
      }
    }
  }

  List<MarketEntry> get _filtered {
    var list = List<MarketEntry>.from(_entries);
    if (_category != '全部') {
      list = list.where((e) => e.tags.contains(_category)).toList();
    }
    if (_query.isNotEmpty) {
      list = list
          .where((e) =>
              e.name.contains(_query) ||
              e.description.contains(_query) ||
              e.id.toLowerCase().contains(_query.toLowerCase()))
          .toList();
    }

    // 排序
    switch (_sort) {
      case MarketSort.ranking:
        // 排行榜：精选优先，其次评分，最后下载量
        list.sort((a, b) {
          if (a.featured != b.featured) return a.featured ? -1 : 1;
          final byScore = b.score.compareTo(a.score);
          if (byScore != 0) return byScore;
          return b.downloads.compareTo(a.downloads);
        });
      case MarketSort.hot:
        list.sort((a, b) => b.downloads.compareTo(a.downloads));
      case MarketSort.latest:
        list.sort((a, b) {
          final ta = a.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          final tb = b.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          return tb.compareTo(ta);
        });
    }
    return list;
  }

  List<String> get _categories {
    final set = <String>{'全部'};
    for (final e in _entries) {
      for (final t in e.tags) {
        set.add(t);
      }
    }
    return set.take(8).toList();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await _source.fetch();
      if (!mounted) return;
      setState(() {
        _entries = list;
        _visible = _pageSize;
        _loading = false;
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '拉取失败：$err';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('市场'),
        actions: <Widget>[
          IconButton(
            tooltip: '刷新',
            icon: const Icon(Icons.refresh),
            onPressed: _load,
          ),
        ],
      ),
      body: _loading
          ? const ListSkeleton(count: 5)
          : _error != null
              ? _errorView()
              : _body(),
    );
  }

  Widget _errorView() {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(D.s8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(Icons.cloud_off, size: 36, color: theme.colorScheme.onSurfaceVariant),
            const SizedBox(height: D.s3),
            Text('市场暂时连不上', style: theme.textTheme.titleMedium),
            const SizedBox(height: D.s2),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: D.s4),
            FilledButton.tonal(onPressed: _load, child: const Text('重试')),
            const SizedBox(height: D.s2),
            Text(
              '索引地址：${_source.label}',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _body() {
    final list = _filtered;
    if (_entries.isEmpty) {
      return const EmptyView(
        icon: Icons.storefront_outlined,
        title: '市场上还没有插件',
        message: '索引为空，或还没有人发布。',
      );
    }
    final shown = list.take(_visible).toList();

    return CustomScrollView(
      controller: _scroll,
      slivers: <Widget>[
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(D.pageInset, D.s2, D.pageInset, D.s2),
            child: TextField(
              decoration: const InputDecoration(
                hintText: '搜索插件',
                prefixIcon: Icon(Icons.search, size: 20),
                isDense: true,
              ),
              onChanged: (v) => setState(() {
                _query = v;
                _visible = _pageSize;
              }),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: D.pageInset),
            child: Row(
              children: _categories
                  .map((c) => Padding(
                        padding: const EdgeInsets.only(right: D.s2),
                        child: ChoiceChip(
                          label: Text(c),
                          selected: _category == c,
                          onSelected: (_) => setState(() {
                            _category = c;
                            _visible = _pageSize;
                          }),
                        ),
                      ))
                  .toList(),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(D.pageInset, D.s2, D.pageInset, 0),
            child: Row(
              children: <Widget>[
                Text(
                  '排序',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
                const SizedBox(width: D.s2),
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: MarketSort.values
                          .map((m) => Padding(
                                padding: const EdgeInsets.only(right: D.s2),
                                child: ChoiceChip(
                                  label: Text(m.label),
                                  selected: _sort == m,
                                  onSelected: (_) => setState(() {
                                    _sort = m;
                                    _visible = _pageSize;
                                  }),
                                ),
                              ))
                          .toList(),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        SliverList.separated(
          itemCount: shown.length,
          separatorBuilder: (_, __) => const SizedBox(height: D.s2),
          itemBuilder: (_, i) => Padding(
            padding: EdgeInsets.fromLTRB(
              D.pageInset,
              i == 0 ? D.s3 : 0,
              D.pageInset,
              0,
            ),
            child: StaggerIn(index: i, child: _MarketCard(entry: shown[i])),
          ),
        ),
        if (_visible < list.length)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: D.s4),
              child: Center(child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )),
            ),
          ),
        const SliverToBoxAdapter(child: SizedBox(height: D.bottomSpace)),
      ],
    );
  }
}

class _MarketCard extends StatelessWidget {
  final MarketEntry entry;

  const _MarketCard({required this.entry});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(D.s4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    entry.name.isEmpty ? '?' : entry.name.substring(0, 1),
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: D.s3),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Flexible(
                            child: Text(
                              entry.name,
                              style: theme.textTheme.titleMedium,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: D.s2),
                          Tag('v${entry.version}'),
                          if (entry.featured) ...<Widget>[
                            const SizedBox(width: D.s1),
                            Tag('精选', color: D.starting),
                          ],
                        ],
                      ),
                      if (entry.description.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 2),
                        Text(
                          entry.description,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: D.s2),
            Row(
              children: <Widget>[
                Icon(Icons.download_outlined, size: 13, color: theme.colorScheme.onSurfaceVariant),
                const SizedBox(width: 3),
                Text(
                  _formatCount(entry.downloads),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: D.s3),
                Icon(Icons.star_outline, size: 13, color: theme.colorScheme.onSurfaceVariant),
                const SizedBox(width: 3),
                Text(
                  '${entry.score}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                if (entry.updatedAt != null) ...<Widget>[
                  const SizedBox(width: D.s3),
                  Text(
                    _formatDate(entry.updatedAt!),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
                const Spacer(),
                if (entry.sizeKb != null)
                  Text(
                    '${entry.sizeKb} KB',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: D.s2),
            SizedBox(
              width: double.infinity,
              child: FilledButton.tonal(
                onPressed: () => _install(context),
                child: const Text('安装'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _formatCount(int n) {
    if (n >= 10000) return '${(n / 10000).toStringAsFixed(1)}万';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}k';
    return '$n';
  }

  static String _formatDate(DateTime t) =>
      '${t.year}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';

  /// 下载并安装：主源失败自动回退备用源。
  Future<void> _install(BuildContext context) async {
    final urls = <String>[
      if (entry.downloadUrl != null) entry.downloadUrl!,
      if (entry.downloadAlt != null) entry.downloadAlt!,
    ];
    if (urls.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('这个插件没有提供下载地址')),
      );
      return;
    }

    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    messenger.showSnackBar(
      SnackBar(content: Text('正在下载「${entry.name}」…'), duration: const Duration(seconds: 2)),
    );

    final errors = <String>[];
    for (final url in urls) {
      try {
        final bytes = await _fetchBytes(url);
        final installed = await PluginStore.instance.installFromZip(bytes);
        messenger.showSnackBar(
          SnackBar(content: Text('已安装「${installed.manifest.name}」')),
        );
        await navigator.push(
          MaterialPageRoute<void>(
            builder: (_) => PluginDetailPage(pluginId: installed.id),
          ),
        );
        return;
      } on PluginFormatException catch (err) {
        messenger.showSnackBar(
          SnackBar(content: Text('包格式不对：${err.message}')),
        );
        return;
      } catch (err) {
        errors.add('${Uri.parse(url).host}: $err');
      }
    }
    messenger.showSnackBar(
      SnackBar(content: Text('下载失败\n${errors.join('\n')}')),
    );
  }

  static Future<Uint8List> _fetchBytes(String url) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    try {
      final req = await client.getUrl(Uri.parse(url));
      req.headers.set('User-Agent', 'ORG-bot');
      final res = await req.close().timeout(const Duration(seconds: 60));
      if (res.statusCode != 200) throw HttpException('HTTP ${res.statusCode}');
      final chunks = <int>[];
      await for (final chunk in res) {
        chunks.addAll(chunk);
      }
      return Uint8List.fromList(chunks);
    } finally {
      client.close(force: true);
    }
  }
}
