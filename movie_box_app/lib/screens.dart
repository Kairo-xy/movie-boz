import 'dart:async';
import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import 'api.dart';
import 'download_controls.dart';
import 'library.dart';
import 'loading.dart';
import 'model.dart';
import 'notices.dart';
import 'player.dart';
import 'theme.dart';

void showError(BuildContext context, Object error) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$error')));
}

void openTitle(
  BuildContext context,
  MovieApi api,
  MovieLibrary library,
  MovieTitle title, {
  WatchEntry? resume,
}) {
  if (title.path.isEmpty) return;
  if (resume == null) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            DetailScreen(api: api, library: library, path: title.path),
      ),
    );
    return;
  }
  final season = resume.season;
  final episode = resume.episode;
  final saved = library.downloads[viewingKey(title.path, season, episode)];
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => PlayerScreen(
        api: api,
        library: library,
        title: title,
        season: season,
        episode: episode,
        offline: saved != null && File(saved.path).existsSync() ? saved : null,
      ),
    ),
  );
}

List<WatchEntry> latestWatchEntries(Iterable<WatchEntry> history) {
  final seen = <String>{};
  return history
      .toList()
      .reversed
      .where((entry) => seen.add(entry.title.path))
      .toList();
}

String artworkUrl(String source, int width) {
  final uri = Uri.tryParse(source);
  if (uri == null || uri.host != 'pbcdnw.aoneroom.com') return source;
  return uri
      .replace(
        queryParameters: {
          ...uri.queryParameters,
          'x-oss-process': 'image/resize,w_$width',
        },
      )
      .toString();
}

String? ratingLabel(MovieTitle title) {
  final value = '${title.rating ?? ''}'.trim();
  if (value.isEmpty || value == '0' || value == '0.0') return null;
  return value;
}

class _ArtPlaceholder extends StatelessWidget {
  final IconData icon;
  final double size;
  const _ArtPlaceholder({required this.icon, this.size = 36});
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [AppColors.surfaceHigh, AppColors.surface],
      ),
    ),
    child: Center(child: Icon(icon, size: size, color: AppColors.textMuted)),
  );
}

class Artwork extends StatelessWidget {
  final String? url;
  final int width;
  const Artwork({super.key, this.url, this.width = 420});

  @override
  Widget build(BuildContext context) => url == null || url!.isEmpty
      ? const _ArtPlaceholder(icon: Icons.movie, size: 40)
      : CachedNetworkImage(
          imageUrl: artworkUrl(url!, width),
          fit: BoxFit.cover,
          memCacheWidth: width,
          maxWidthDiskCache: width,
          fadeInDuration: const Duration(milliseconds: 250),
          placeholder: (_, _) =>
              const _ArtPlaceholder(icon: Icons.movie_outlined, size: 32),
          errorWidget: (_, _, _) =>
              const _ArtPlaceholder(icon: Icons.movie, size: 40),
        );
}

class DownloadArtwork extends StatelessWidget {
  final SavedDownload? download;
  final MovieTitle title;
  const DownloadArtwork({super.key, required this.title, this.download});

  @override
  Widget build(BuildContext context) {
    final path = download?.thumbnailPath;
    if (path == null || !File(path).existsSync()) {
      return Artwork(url: title.poster ?? title.backdrop);
    }
    return Image.file(
      File(path),
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => Artwork(url: title.poster ?? title.backdrop),
    );
  }
}

class _RatingBadge extends StatelessWidget {
  final String text;
  const _RatingBadge(this.text);
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
    decoration: BoxDecoration(
      color: const Color(0xCC0B0F13),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.star_rounded, size: 12, color: AppColors.accent),
        const SizedBox(width: 2),
        Text(
          text,
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
        ),
      ],
    ),
  );
}

class SectionTitle extends StatelessWidget {
  final String text;
  final EdgeInsetsGeometry padding;
  const SectionTitle(
    this.text, {
    super.key,
    this.padding = const EdgeInsets.fromLTRB(18, 20, 18, 12),
  });
  @override
  Widget build(BuildContext context) => Padding(
    padding: padding,
    child: Row(
      children: [
        Container(
          width: 4,
          height: 20,
          decoration: BoxDecoration(
            color: AppColors.accent,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String message;
  const EmptyState({super.key, required this.icon, required this.message});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(32),
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.surfaceHigh,
            ),
            child: Icon(icon, size: 34, color: AppColors.textMuted),
          ),
          const SizedBox(height: 14),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textMuted, height: 1.4),
          ),
        ],
      ),
    ),
  );
}

class _SurfaceTile extends StatelessWidget {
  final Widget child;
  const _SurfaceTile({required this.child});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
    child: Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: child,
    ),
  );
}

class Poster extends StatelessWidget {
  final MovieTitle title;
  final VoidCallback onTap;
  const Poster({super.key, required this.title, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final rating = ratingLabel(title);
    return SizedBox(
      width: 130,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        focusColor: const Color(0x66F2B86B),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x59000000),
                    blurRadius: 12,
                    offset: Offset(0, 6),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: AspectRatio(
                  aspectRatio: 2 / 3,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Artwork(url: title.poster),
                      if (rating != null)
                        Positioned(
                          top: 6,
                          right: 6,
                          child: _RatingBadge(rating),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              title.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}

class TitleGrid extends StatelessWidget {
  final List<MovieTitle> items;
  final void Function(MovieTitle) onTap;
  const TitleGrid({super.key, required this.items, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final columns = (MediaQuery.sizeOf(context).width / 155).floor().clamp(
      2,
      6,
    );
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      sliver: SliverGrid.builder(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          crossAxisSpacing: 14,
          mainAxisSpacing: 18,
          childAspectRatio: 0.5,
        ),
        itemCount: items.length,
        itemBuilder: (_, index) =>
            Poster(title: items[index], onTap: () => onTap(items[index])),
      ),
    );
  }
}

class ScreenHeader extends StatelessWidget {
  final String title;
  const ScreenHeader(this.title, {super.key});
  @override
  Widget build(BuildContext context) {
    final brand = title == 'MovieBox';
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 14, 12, 8),
      child: Row(
        children: [
          if (brand)
            Container(
              width: 34,
              height: 34,
              margin: const EdgeInsets.only(right: 10),
              decoration: BoxDecoration(
                color: AppColors.accent,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.play_arrow_rounded,
                color: AppColors.onAccent,
              ),
            ),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: brand ? 26 : 30,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
              ),
            ),
          ),
          IconButton.filledTonal(
            tooltip: 'Settings',
            style: IconButton.styleFrom(
              backgroundColor: AppColors.surfaceHigh,
              foregroundColor: AppColors.textPrimary,
            ),
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.pushNamed(context, '/settings'),
          ),
        ],
      ),
    );
  }
}

class HomeScreen extends StatefulWidget {
  final MovieApi api;
  final MovieLibrary library;
  const HomeScreen({super.key, required this.api, required this.library});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late Future<MovieHome> data = widget.api.home();
  @override
  void initState() {
    super.initState();
    widget.library.addListener(refreshHistory);
  }

  @override
  void dispose() {
    widget.library.removeListener(refreshHistory);
    super.dispose();
  }

  void refreshHistory() {
    if (mounted) setState(() {});
  }

  void reload() {
    setState(() {
      data = widget.api.home();
    });
  }

  @override
  void didUpdateWidget(covariant HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.api != widget.api) reload();
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    color: AppColors.accent,
    onRefresh: () async {
      reload();
      try {
        await data;
      } catch (_) {
        // The FutureBuilder displays refresh errors with a retry action.
      }
    },
    child: FutureBuilder<MovieHome>(
      future: data,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done ||
            !snapshot.hasData) {
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              const ScreenHeader('MovieBox'),
              SizedBox(
                height: 400,
                child: Center(
                  child:
                      snapshot.connectionState == ConnectionState.done &&
                          snapshot.hasError
                      ? ErrorPanel(error: snapshot.error!, retry: reload)
                      : const MovieBoxLoader(label: 'Loading your home'),
                ),
              ),
            ],
          );
        }
        final home = snapshot.data!;
        final history = latestWatchEntries(widget.library.history.values);
        return ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            const ScreenHeader('MovieBox'),
            PopularCarousel(
              titles: home.sections
                  .where(
                    (section) =>
                        section.title.toLowerCase().contains('popular'),
                  )
                  .expand((section) => section.items)
                  .take(6)
                  .toList(),
              fallback: home.banners,
              onTap: (title) =>
                  openTitle(context, widget.api, widget.library, title),
            ),
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  for (final category in [
                    ('movies', 'Movies', Icons.movie_outlined),
                    ('series', 'Series', Icons.tv_rounded),
                    ('animation', 'Anime', Icons.auto_awesome_outlined),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ActionChip(
                        avatar: Icon(
                          category.$3,
                          size: 18,
                          color: AppColors.accent,
                        ),
                        label: Text(category.$2),
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => Scaffold(
                              appBar: AppBar(title: Text(category.$2)),
                              body: CatalogScreen(
                                api: widget.api,
                                library: widget.library,
                                name: category.$1,
                                label: category.$2,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (history.isNotEmpty)
              ContinueRow(
                history,
                widget.library,
                (entry) => openTitle(
                  context,
                  widget.api,
                  widget.library,
                  entry.title,
                  resume: entry,
                ),
              ),
            for (final section in home.sections)
              if (section.items.isNotEmpty)
                MovieRow(
                  section.title,
                  section.items,
                  (title) =>
                      openTitle(context, widget.api, widget.library, title),
                ),
            const SizedBox(height: 24),
          ],
        );
      },
    ),
  );
}

class PopularCarousel extends StatefulWidget {
  final List<MovieTitle> titles, fallback;
  final void Function(MovieTitle) onTap;
  const PopularCarousel({
    super.key,
    required this.titles,
    required this.fallback,
    required this.onTap,
  });
  @override
  State<PopularCarousel> createState() => _PopularCarouselState();
}

class _PopularCarouselState extends State<PopularCarousel> {
  final controller = PageController(viewportFraction: 0.92);
  int index = 0;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Widget slide(MovieTitle title) {
    final rating = ratingLabel(title);
    final meta = [
      title.kind.toUpperCase(),
      if (rating != null) 'IMDb $rating',
      ...title.genres.take(2),
    ].join('  ·  ');
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: InkWell(
        onTap: () => widget.onTap(title),
        borderRadius: BorderRadius.circular(22),
        focusColor: const Color(0x66F2B86B),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Artwork(url: title.backdrop ?? title.poster, width: 900),
              const Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0x00000000),
                        Color(0x330B0F13),
                        Color(0xF20B0F13),
                      ],
                      stops: [0.3, 0.6, 1.0],
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 18,
                right: 18,
                bottom: 18,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'POPULAR NOW',
                      style: TextStyle(
                        color: AppColors.accent,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 2,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      title.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        height: 1.1,
                      ),
                    ),
                    if (meta.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        meta,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.accent,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.play_arrow_rounded,
                            size: 18,
                            color: AppColors.onAccent,
                          ),
                          SizedBox(width: 4),
                          Text(
                            'Watch now  ›',
                            style: TextStyle(
                              color: AppColors.onAccent,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final titles = widget.titles.isEmpty ? widget.fallback : widget.titles;
    if (titles.isEmpty) return const SizedBox.shrink();
    return Column(
      children: [
        SizedBox(
          height: 300,
          child: PageView.builder(
            controller: controller,
            itemCount: titles.length,
            onPageChanged: (value) => setState(() => index = value),
            itemBuilder: (context, page) => AnimatedBuilder(
              animation: controller,
              builder: (context, child) {
                var distance = (index - page).toDouble();
                if (controller.hasClients && controller.position.haveDimensions) {
                  distance = (controller.page ?? index.toDouble()) - page;
                }
                final scale = (1 - distance.abs() * 0.07).clamp(0.9, 1.0).toDouble();
                return Transform.scale(scale: scale, child: child);
              },
              child: slide(titles[page]),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < titles.length; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: i == index ? 20 : 6,
                  height: 6,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(4),
                    color: i == index ? AppColors.accent : Colors.white24,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class ContinueRow extends StatelessWidget {
  final List<WatchEntry> entries;
  final MovieLibrary library;
  final void Function(WatchEntry) onTap;
  const ContinueRow(this.entries, this.library, this.onTap, {super.key});
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const SectionTitle('Continue Watching'),
      SizedBox(
        height: 275,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          itemCount: entries.length,
          separatorBuilder: (_, _) => const SizedBox(width: 12),
          itemBuilder: (_, index) {
            final entry = entries[index];
            final progress = entry.durationSeconds <= 0
                ? 0.0
                : (entry.positionSeconds / entry.durationSeconds).clamp(
                    0.0,
                    1.0,
                  );
            return SizedBox(
              width: 150,
              child: InkWell(
                onTap: () => onTap(entry),
                borderRadius: BorderRadius.circular(14),
                focusColor: const Color(0x66F2B86B),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: SizedBox(
                        height: 205,
                        width: 150,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            DownloadArtwork(
                              title: entry.title,
                              download: library.downloads[entry.key],
                            ),
                            const Positioned.fill(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Color(0x00000000),
                                      Color(0x99000000),
                                    ],
                                    stops: [0.55, 1.0],
                                  ),
                                ),
                              ),
                            ),
                            Center(
                              child: Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: const Color(0x99000000),
                                  border: Border.all(color: Colors.white54),
                                ),
                                child: const Icon(
                                  Icons.play_arrow_rounded,
                                  size: 28,
                                ),
                              ),
                            ),
                            Positioned(
                              left: 0,
                              right: 0,
                              bottom: 0,
                              child: LinearProgressIndicator(
                                value: progress,
                                minHeight: 4,
                                backgroundColor: const Color(0x66FFFFFF),
                                color: AppColors.progress,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      entry.title.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      entry.season > 0
                          ? 'S${entry.season} E${entry.episode} · ${entry.positionSeconds ~/ 60} min'
                          : '${entry.positionSeconds ~/ 60} min watched',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    ],
  );
}

class MovieRow extends StatelessWidget {
  final String heading;
  final List<MovieTitle> titles;
  final void Function(MovieTitle) onTap;
  const MovieRow(this.heading, this.titles, this.onTap, {super.key});
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SectionTitle(heading),
      SizedBox(
        height: 255,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          itemCount: titles.length,
          separatorBuilder: (_, _) => const SizedBox(width: 14),
          itemBuilder: (_, index) =>
              Poster(title: titles[index], onTap: () => onTap(titles[index])),
        ),
      ),
    ],
  );
}

class ErrorPanel extends StatelessWidget {
  final Object error;
  final VoidCallback retry;
  const ErrorPanel({super.key, required this.error, required this.retry});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(24),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.surfaceHigh,
          ),
          child: const Icon(
            Icons.wifi_off_rounded,
            size: 36,
            color: AppColors.accent,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          '$error',
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.textMuted, height: 1.4),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: retry,
          style: TextButton.styleFrom(foregroundColor: AppColors.accent),
          child: const Text(
            'Try again',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        TextButton(
          onPressed: () => Navigator.pushNamed(context, '/settings'),
          child: const Text('Server settings'),
        ),
      ],
    ),
  );
}

class CatalogScreen extends StatefulWidget {
  final MovieApi api;
  final MovieLibrary library;
  final String name, label;
  const CatalogScreen({
    super.key,
    required this.api,
    required this.library,
    required this.name,
    required this.label,
  });
  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  final items = <MovieTitle>[];
  int? next = 1;
  bool loading = false;
  Object? error;
  int generation = 0;
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void didUpdateWidget(covariant CatalogScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.api != widget.api || oldWidget.name != widget.name) {
      reload();
    }
  }

  Future<void> reload() {
    generation++;
    setState(() {
      items.clear();
      next = 1;
      loading = false;
    });
    return load();
  }

  Future<void> load() async {
    if (loading || next == null) return;
    final page = next!;
    final serial = generation;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final result = await widget.api.catalog(widget.name, page);
      if (!mounted || serial != generation) return;
      setState(() {
        items.addAll(result.items);
        next = result.next;
      });
    } catch (e) {
      if (mounted && serial == generation) setState(() => error = e);
    } finally {
      if (mounted && serial == generation) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    color: AppColors.accent,
    onRefresh: reload,
    child: CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverToBoxAdapter(child: ScreenHeader(widget.label)),
        if (items.isNotEmpty)
          TitleGrid(
            items: items,
            onTap: (title) =>
                openTitle(context, widget.api, widget.library, title),
          ),
        if (items.isEmpty && error == null && !loading)
          const SliverToBoxAdapter(
            child: EmptyState(
              icon: Icons.movie_filter_outlined,
              message: 'No titles found.',
            ),
          ),
        if (error != null)
          SliverToBoxAdapter(
            child: ErrorPanel(error: error!, retry: load),
          ),
        if (loading)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: MovieBoxLoader(
                  label: items.isEmpty
                      ? 'Loading titles'
                      : 'Loading more titles',
                  compact: items.isNotEmpty,
                ),
              ),
            ),
          ),
        if (!loading && next != null && error == null)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: OutlinedButton(
                onPressed: load,
                child: const Text('Load more'),
              ),
            ),
          ),
      ],
    ),
  );
}

class SearchScreen extends StatefulWidget {
  final MovieApi api;
  final MovieLibrary library;
  final bool active;
  const SearchScreen({
    super.key,
    required this.api,
    required this.library,
    this.active = true,
  });
  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final text = TextEditingController();
  final searchFocus = FocusNode(debugLabel: 'Search input');
  final items = <MovieTitle>[];
  List<String> hints = [];
  int? next;
  bool loading = false;
  bool hasSearched = false;
  Object? error;
  Timer? debounce;
  int generation = 0;
  @override
  void initState() {
    super.initState();
    widget.api
        .popular()
        .then((value) {
          if (mounted && text.text.isEmpty) setState(() => hints = value);
        })
        .catchError((_) {});
  }

  @override
  void didUpdateWidget(covariant SearchScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.api != widget.api) changed(text.text);
    if (widget.active &&
        !oldWidget.active &&
        MediaQuery.sizeOf(context).width >= 900) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.active) searchFocus.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    debounce?.cancel();
    text.dispose();
    searchFocus.dispose();
    super.dispose();
  }

  void changed(String query) {
    debounce?.cancel();
    generation++;
    final serial = generation;
    setState(() {
      items.clear();
      next = null;
      loading = false;
      hasSearched = false;
      error = null;
      hints = [];
    });
    if (query.trim().isEmpty) {
      widget.api
          .popular()
          .then((value) {
            if (mounted && serial == generation) setState(() => hints = value);
          })
          .catchError((_) {});
      return;
    }
    debounce = Timer(const Duration(milliseconds: 400), () {
      if (!mounted || serial != generation) return;
      setState(() => next = 1);
      load();
    });
  }

  Future<void> submit([String? term]) async {
    if (term != null) {
      text.text = term;
      text.selection = TextSelection.collapsed(offset: term.length);
    }
    final query = text.text.trim();
    if (query.isEmpty) return;
    debounce?.cancel();
    generation++;
    setState(() {
      items.clear();
      hints = [];
      next = 1;
      loading = false;
      hasSearched = false;
      error = null;
    });
    FocusScope.of(context).unfocus();
    await load();
  }

  Future<void> load() async {
    if (loading || next == null) return;
    final page = next!;
    final serial = generation;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final result = await widget.api.search(text.text.trim(), page);
      if (!mounted || serial != generation) return;
      setState(() {
        items.addAll(result.items);
        next = result.next;
        hasSearched = true;
      });
    } catch (e) {
      if (mounted && serial == generation) setState(() => error = e);
    } finally {
      if (mounted && serial == generation) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => CustomScrollView(
    slivers: [
      SliverToBoxAdapter(
        child: Column(
          children: [
            const ScreenHeader('Search'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      focusNode: searchFocus,
                      controller: text,
                      textInputAction: TextInputAction.search,
                      onChanged: changed,
                      onSubmitted: (_) => submit(),
                      decoration: InputDecoration(
                        hintText: 'Find a movie or series',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: MediaQuery.sizeOf(context).width >= 900
                            ? null
                            : IconButton(
                                tooltip: 'Search',
                                icon: const Icon(Icons.arrow_forward),
                                onPressed: submit,
                              ),
                      ),
                    ),
                  ),
                  if (MediaQuery.sizeOf(context).width >= 900) ...[
                    const SizedBox(width: 12),
                    FilledButton.icon(
                      onPressed: submit,
                      icon: const Icon(Icons.search),
                      label: const Text('Search'),
                    ),
                    const SizedBox(width: 8),
                    TextButton(
                      onPressed: () {
                        text.clear();
                        changed('');
                      },
                      child: const Text('Clear'),
                    ),
                  ],
                ],
              ),
            ),
            if (hints.isNotEmpty) ...[
              const Padding(
                padding: EdgeInsets.fromLTRB(18, 22, 18, 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'POPULAR SEARCHES',
                    style: TextStyle(
                      color: AppColors.accent,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.5,
                    ),
                  ),
                ),
              ),
              for (final hint in hints.take(10))
                _SurfaceTile(
                  child: ListTile(
                    leading: const Icon(
                      Icons.trending_up_rounded,
                      size: 20,
                      color: AppColors.accent,
                    ),
                    title: Text(hint),
                    trailing: const Icon(Icons.north_west, size: 18),
                    onTap: () => submit(hint),
                  ),
                ),
            ],
          ],
        ),
      ),
      if (items.isNotEmpty)
        TitleGrid(
          items: items,
          onTap: (title) =>
              openTitle(context, widget.api, widget.library, title),
        ),
      if (hasSearched &&
          !loading &&
          error == null &&
          text.text.isNotEmpty &&
          items.isEmpty)
        const SliverToBoxAdapter(
          child: EmptyState(
            icon: Icons.search_off_rounded,
            message: 'No results found.',
          ),
        ),
      if (error != null)
        SliverToBoxAdapter(
          child: SizedBox(
            height: 250,
            child: ErrorPanel(error: error!, retry: load),
          ),
        ),
      if (loading)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Center(
              child: MovieBoxLoader(
                label: items.isEmpty
                    ? 'Searching titles'
                    : 'Loading more titles',
                compact: items.isNotEmpty,
              ),
            ),
          ),
        ),
      if (!loading && next != null && error == null)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: OutlinedButton(
              onPressed: load,
              child: const Text('Load more'),
            ),
          ),
        ),
    ],
  );
}

class _ExpandableText extends StatefulWidget {
  final String text;
  const _ExpandableText(this.text);
  @override
  State<_ExpandableText> createState() => _ExpandableTextState();
}

class _ExpandableTextState extends State<_ExpandableText> {
  bool expanded = false;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final style = TextStyle(
        height: 1.45,
        fontSize: 14.5,
        color: AppColors.textPrimary.withValues(alpha: 0.86),
      );
      final painter = TextPainter(
        text: TextSpan(text: widget.text, style: style),
        maxLines: 4,
        textDirection: TextDirection.ltr,
        textScaler: MediaQuery.textScalerOf(context),
      )..layout(maxWidth: constraints.maxWidth);
      final overflows = painter.didExceedMaxLines;
      painter.dispose();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            alignment: Alignment.topCenter,
            child: Text(
              widget.text,
              style: style,
              maxLines: expanded ? null : 4,
              overflow: expanded ? TextOverflow.visible : TextOverflow.ellipsis,
            ),
          ),
          if (overflows)
            TextButton(
              onPressed: () => setState(() => expanded = !expanded),
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: const Size(0, 36),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                foregroundColor: AppColors.accent,
              ),
              child: Text(expanded ? 'Show less' : 'Read more'),
            ),
        ],
      );
    },
  );
}

class DetailScreen extends StatefulWidget {
  final MovieApi api;
  final MovieLibrary library;
  final String path;
  const DetailScreen({
    super.key,
    required this.api,
    required this.library,
    required this.path,
  });
  @override
  State<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends State<DetailScreen> {
  late Future<MovieDetail> future;
  int season = 0, episode = 0;
  bool busy = false;
  String? downloadLabel;
  bool showEpisodeSearch = false;
  final episodeSearch = TextEditingController();
  @override
  void initState() {
    super.initState();
    widget.library.addListener(refreshDownloads);
    future = loadDetail();
  }

  void refreshDownloads() {
    if (mounted) setState(() {});
  }

  Future<MovieDetail> loadDetail() async {
    final value = await widget.api.detail(widget.path);
    if (mounted && season == 0 && episode == 0 && value.seasons.isNotEmpty) {
      final recent = latestWatchEntries(widget.library.history.values)
          .where((entry) => entry.title.path == widget.path)
          .firstOrNull;
      setState(() {
        season = recent?.season ?? value.seasons.first.number;
        episode = recent?.episode ?? 1;
      });
    }
    return value;
  }

  @override
  void dispose() {
    episodeSearch.dispose();
    widget.library.removeListener(refreshDownloads);
    super.dispose();
  }

  List<(int, int)> visibleEpisodes(MovieDetail detail) {
    final selectedSeason = detail.seasons.any((item) => item.number == season)
        ? season
        : detail.seasons.first.number;
    final all = [
      for (final item in detail.seasons)
        for (var number = 1; number <= item.episodes; number++)
          (item.number, number),
    ];
    final query = episodeSearch.text.trim().toLowerCase();
    if (!showEpisodeSearch || query.isEmpty) {
      return all.where((item) => item.$1 == selectedSeason).toList();
    }
    final explicit = RegExp(
      r's(?:eason)?\s*(\d+)\s*e(?:p(?:isode)?)?\s*(\d+)',
    ).firstMatch(query);
    if (explicit != null) {
      final wantedSeason = int.parse(explicit.group(1)!);
      final wantedEpisode = int.parse(explicit.group(2)!);
      return all
          .where(
            (item) => item.$1 == wantedSeason && item.$2 == wantedEpisode,
          )
          .toList();
    }
    final number = int.tryParse(query);
    if (number != null) {
      return all.where((item) => item.$2 == number).toList();
    }
    return all.where((item) {
      final label = 'season ${item.$1} episode ${item.$2}';
      return label.contains(query);
    }).toList();
  }

  Future<void> play(MovieTitle title, {SavedDownload? offline}) async {
    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (_) => PlayerScreen(
              api: widget.api,
              library: widget.library,
              title: title,
              season: season,
              episode: episode,
              offline: offline,
            ),
          ),
        )
        .then((_) {
          if (mounted) setState(() {});
        });
  }

  Future<void> download(MovieTitle title) async {
    if (busy) return;
    final requestedSeason = season;
    final requestedEpisode = episode;
    final task = widget.library.taskFor(
      title,
      requestedSeason,
      requestedEpisode,
    );
    if (task.active) return;
    setState(() {
      busy = true;
      downloadLabel = 'Getting download options';
    });
    try {
      final playback = await widget.api.playback(
        title.path,
        requestedSeason,
        requestedEpisode,
      );
      if (!mounted) return;
      final choices = playback.streams
          .where((s) => s.format.toUpperCase() == 'MP4' && !s.locked)
          .toList();
      if (choices.isEmpty) {
        throw ApiException('No downloadable MP4 stream is available.');
      }
      setState(() => downloadLabel = null);
      final selected = await showModalBottomSheet<MovieStream>(
        context: context,
        builder: (_) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              const ListTile(
                title: Text(
                  'Download quality',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
                ),
              ),
              for (final stream in choices.reversed)
                ListTile(
                  leading: const Icon(
                    Icons.hd_outlined,
                    color: AppColors.accent,
                  ),
                  title: Text('${stream.resolution}p'),
                  subtitle: Text(
                    stream.size == null
                        ? 'MP4'
                        : '${(stream.size! / 1048576).round()} MB · MP4',
                  ),
                  onTap: () => Navigator.pop(context, stream),
                ),
            ],
          ),
        ),
      );
      if (selected == null || !mounted) return;
      setState(() => downloadLabel = 'Preparing download');
      MovieCaption? caption;
      try {
        final options = await widget.api.captions(
          title.path,
          selected.id,
          requestedSeason,
          requestedEpisode,
        );
        for (final option in options) {
          if (option.language.toLowerCase().startsWith('en')) {
            caption = option;
            break;
          }
        }
      } catch (_) {}
      if (!mounted) return;
      setState(() => downloadLabel = null);
      final saved = await task.start(
        widget.api,
        widget.library,
        title,
        requestedSeason,
        requestedEpisode,
        selected,
        caption,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              saved == null
                  ? 'Download started. You can leave this screen; manage it in Downloads.'
                  : 'Already downloaded. To change quality, delete the saved copy from Downloads first.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
          downloadLabel = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    extendBodyBehindAppBar: true,
    appBar: AppBar(
      title: const Text('Title details'),
      backgroundColor: Colors.transparent,
    ),
    body: SafeArea(
      top: false,
      child: FutureBuilder<MovieDetail>(
        future: future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done ||
              !snapshot.hasData) {
            return Center(
              child:
                  snapshot.connectionState == ConnectionState.done &&
                      snapshot.hasError
                  ? ErrorPanel(
                      error: snapshot.error!,
                      retry: () => setState(() {
                        future = loadDetail();
                      }),
                    )
                  : const MovieBoxLoader(label: 'Loading details'),
            );
          }
          final detail = snapshot.data!;
          final title = detail.title;
          final task = widget.library.taskFor(title, season, episode);
          final watch =
              widget.library.history[viewingKey(title.path, season, episode)];
          final saved =
              widget.library.downloads[viewingKey(title.path, season, episode)];
          return ListView(
            padding: EdgeInsets.zero,
            children: [
              Stack(
                children: [
                  SizedBox(
                    height: 340,
                    width: double.infinity,
                    child: Artwork(
                      url: title.backdrop ?? title.poster,
                      width: 1080,
                    ),
                  ),
                  const Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Color(0xB30B0F13),
                            Color(0x000B0F13),
                            Color(0x990B0F13),
                            AppColors.background,
                          ],
                          stops: [0.0, 0.3, 0.75, 1.0],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 18,
                    right: 18,
                    bottom: 4,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title.title,
                          style: const TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.w800,
                            height: 1.1,
                            letterSpacing: -0.5,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          [
                            title.kind.toUpperCase(),
                            if (title.rating != null) 'IMDb ${title.rating}',
                            ...title.genres.take(3),
                          ].join('  ·  '),
                          style: const TextStyle(
                            color: AppColors.textMuted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _ExpandableText(
                      title.description.isEmpty
                          ? 'No synopsis available.'
                          : title.description,
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(64, 54),
                        ),
                        onPressed:
                            title.available &&
                                (detail.seasons.isEmpty || episode > 0)
                            ? () => play(
                                title,
                                offline:
                                    saved != null &&
                                        File(saved.path).existsSync()
                                    ? saved
                                    : null,
                              )
                            : null,
                        icon: const Icon(Icons.play_arrow_rounded),
                        label: Text(
                          watch == null
                              ? 'Play'
                              : 'Continue at ${Duration(seconds: watch.positionSeconds).inMinutes} min',
                        ),
                      ),
                    ),
                    if (detail.seasons.isNotEmpty && episode == 0)
                      const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: Text(
                          'Choose an episode to play or download.',
                          style: TextStyle(color: AppColors.textMuted),
                        ),
                      ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed:
                            busy ||
                                task.active ||
                                !title.available ||
                                (detail.seasons.isNotEmpty && episode == 0)
                            ? null
                            : () => download(title),
                        icon: downloadLabel == null
                            ? const Icon(Icons.download_outlined)
                            : const SizedBox.shrink(),
                        label: downloadLabel == null
                            ? const Text('Download MP4')
                            : MovieBoxLoader(
                                label: downloadLabel!,
                                compact: true,
                              ),
                      ),
                    ),
                    if (saved != null && File(saved.path).existsSync())
                      TextButton.icon(
                        onPressed: () => play(title, offline: saved),
                        icon: const Icon(Icons.offline_pin),
                        label: Text('Play downloaded ${saved.resolution}p'),
                      ),
                    DownloadControls(task: task),
                    if (detail.seasons.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Episodes',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Find episode',
                            icon: Icon(
                              showEpisodeSearch ? Icons.close : Icons.search,
                            ),
                            onPressed: () => setState(() {
                              showEpisodeSearch = !showEpisodeSearch;
                              if (!showEpisodeSearch) episodeSearch.clear();
                            }),
                          ),
                        ],
                      ),
                      if (showEpisodeSearch)
                        TextField(
                          controller: episodeSearch,
                          keyboardType: TextInputType.text,
                          decoration: const InputDecoration(
                            hintText: 'Episode number, or S2 E4',
                            prefixIcon: Icon(Icons.search),
                            isDense: true,
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.outline),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<int>(
                            isExpanded: true,
                            borderRadius: BorderRadius.circular(14),
                            dropdownColor: AppColors.surfaceHigh,
                            value:
                                detail.seasons.any((s) => s.number == season)
                                ? season
                                : detail.seasons.first.number,
                            items: [
                              for (final s in detail.seasons)
                                DropdownMenuItem(
                                  value: s.number,
                                  child: Text('Season ${s.number}'),
                                ),
                            ],
                            onChanged: (value) => setState(() {
                              season = value!;
                              episode = 1;
                            }),
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Builder(
                        builder: (context) {
                          final matches = visibleEpisodes(detail);
                          final searching =
                              showEpisodeSearch &&
                              episodeSearch.text.trim().isNotEmpty;
                          if (matches.isEmpty) {
                            return const Padding(
                              padding: EdgeInsets.only(top: 8),
                              child: Text('No episode matches that.'),
                            );
                          }
                          return Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final item in matches)
                                  ChoiceChip(
                                    showCheckmark: false,
                                    label: Text(
                                      searching
                                          ? 'S${item.$1} E${item.$2}'
                                          : '${item.$2}',
                                    ),
                                    selected:
                                        episode == item.$2 &&
                                        season == item.$1,
                                    onSelected: (_) => setState(() {
                                      season = item.$1;
                                      episode = item.$2;
                                    }),
                                  ),
                              ],
                            ),
                          );
                        },
                      ),
                    ],
                    if (detail.dubs.isNotEmpty) ...[
                      const SizedBox(height: 22),
                      const Text(
                        'Other audio versions',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      for (final dub in detail.dubs)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            tileColor: AppColors.surface,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                            title: Text(dub.title),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => openTitle(
                              context,
                              widget.api,
                              widget.library,
                              dub,
                            ),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
              FutureBuilder<MoviePage>(
                future: widget.api.recommendations(widget.path),
                builder: (_, result) =>
                    result.hasData && result.data!.items.isNotEmpty
                    ? MovieRow(
                        'You might also like',
                        result.data!.items,
                        (item) => openTitle(
                          context,
                          widget.api,
                          widget.library,
                          item,
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
              const SizedBox(height: 24),
            ],
          );
        },
      ),
    ),
  );
}

class LibraryScreen extends StatefulWidget {
  final MovieApi api;
  final MovieLibrary library;
  const LibraryScreen({super.key, required this.api, required this.library});
  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  @override
  void initState() {
    super.initState();
    widget.library.addListener(refresh);
  }

  @override
  void dispose() {
    widget.library.removeListener(refresh);
    super.dispose();
  }

  void refresh() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final downloads = widget.library.downloads.values
        .toList()
        .reversed
        .toList();
    final history = latestWatchEntries(widget.library.history.values);
    return ListView(
      children: [
        const ScreenHeader('Downloads'),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 4, 18, 8),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.outline),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline, color: AppColors.accent, size: 20),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Downloads continue in the background. Android notifications show progress. '
                    'If your device stops a transfer, reopen MovieBox to recover it.',
                    style: TextStyle(color: AppColors.textMuted, height: 1.4),
                  ),
                ),
              ],
            ),
          ),
        ),
        for (final task in widget.library.downloadTasks.values)
          if (!task.complete &&
              !task.cancelled &&
              (task.active || task.error != null))
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${task.title.title}${task.season > 0 ? ' · S${task.season} E${task.episode}' : ''}',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    DownloadControls(task: task),
                  ],
                ),
              ),
            ),
        const SectionTitle('Saved on this device'),
        if (downloads.isEmpty)
          const _SurfaceTile(
            child: ListTile(
              leading: Icon(
                Icons.download_for_offline_outlined,
                color: AppColors.textMuted,
              ),
              title: Text('No downloads yet.'),
              subtitle: Text('Saved videos stay on this device.'),
            ),
          ),
        for (final entry in downloads)
          _SurfaceTile(
            child: ListTile(
              leading: SizedBox(
                width: 54,
                height: 68,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: DownloadArtwork(title: entry.title, download: entry),
                ),
              ),
              title: Text(entry.title.title),
              subtitle: Text(
                '${entry.resolution}p${entry.season > 0 ? ' · S${entry.season} E${entry.episode}' : ''} · ${entry.subtitlePath != null && File(entry.subtitlePath!).existsSync() ? 'Subtitles saved' : 'No subtitles'}',
              ),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => PlayerScreen(
                    api: widget.api,
                    library: widget.library,
                    title: entry.title,
                    season: entry.season,
                    episode: entry.episode,
                    offline: entry,
                  ),
                ),
              ),
              trailing: IconButton(
                tooltip: 'Delete download',
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  final yes = await showDialog<bool>(
                    context: context,
                    builder: (_) => AlertDialog(
                      title: const Text('Delete download?'),
                      content: Text(entry.title.title),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: const Text('Cancel'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(context, true),
                          child: const Text('Delete'),
                        ),
                      ],
                    ),
                  );
                  if (yes == true) await widget.library.removeDownload(entry);
                },
              ),
            ),
          ),
        const SectionTitle('Continue Watching'),
        if (history.isEmpty)
          const _SurfaceTile(
            child: ListTile(
              leading: Icon(
                Icons.history_rounded,
                color: AppColors.textMuted,
              ),
              title: Text('Nothing in progress yet.'),
              subtitle: Text('Your place is saved as you watch.'),
            ),
          ),
        for (final entry in history)
          _SurfaceTile(
            child: ListTile(
              leading: SizedBox(
                width: 54,
                height: 68,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: DownloadArtwork(
                    title: entry.title,
                    download: widget.library.downloads[entry.key],
                  ),
                ),
              ),
              title: Text(entry.title.title),
              subtitle: Text(
                '${entry.season > 0 ? 'S${entry.season} E${entry.episode} · ' : ''}${Duration(seconds: entry.positionSeconds).inMinutes} min watched',
              ),
              trailing: const Icon(
                Icons.play_circle_outline_rounded,
                color: AppColors.accent,
              ),
              onTap: () {
                final saved = widget.library.downloads[entry.key];
                if (saved != null && File(saved.path).existsSync()) {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => PlayerScreen(
                        api: widget.api,
                        library: widget.library,
                        title: entry.title,
                        season: entry.season,
                        episode: entry.episode,
                        offline: saved,
                      ),
                    ),
                  );
                } else {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => PlayerScreen(
                        api: widget.api,
                        library: widget.library,
                        title: entry.title,
                        season: entry.season,
                        episode: entry.episode,
                      ),
                    ),
                  );
                }
              },
            ),
          ),
        const SizedBox(height: 24),
      ],
    );
  }
}

class BookmarksScreen extends StatefulWidget {
  final MovieApi api;
  final MovieLibrary library;
  const BookmarksScreen({super.key, required this.api, required this.library});
  @override
  State<BookmarksScreen> createState() => _BookmarksScreenState();
}

class _BookmarksScreenState extends State<BookmarksScreen> {
  @override
  void initState() {
    super.initState();
    widget.library.addListener(refresh);
  }

  @override
  void dispose() {
    widget.library.removeListener(refresh);
    super.dispose();
  }

  void refresh() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final titles = widget.library.bookmarks.values.toList().reversed.toList();
    return CustomScrollView(
      slivers: [
        const SliverToBoxAdapter(child: ScreenHeader('Library')),
        if (titles.isEmpty)
          const SliverToBoxAdapter(
            child: EmptyState(
              icon: Icons.bookmark_border_rounded,
              message:
                  'No bookmarks yet. Save titles from the watch page to find them here.',
            ),
          ),
        if (titles.isNotEmpty)
          TitleGrid(
            items: titles,
            onTap: (title) =>
                openTitle(context, widget.api, widget.library, title),
          ),
      ],
    );
  }
}

class _SettingsCard extends StatelessWidget {
  final List<Widget> children;
  const _SettingsCard({required this.children});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: AppColors.outline),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    ),
  );
}

class SettingsScreen extends StatefulWidget {
  final MovieApi api;
  final MovieLibrary library;
  final VoidCallback onSaved;
  final bool standalone;
  const SettingsScreen({
    super.key,
    required this.api,
    required this.library,
    required this.onSaved,
    this.standalone = false,
  });
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final address = TextEditingController();
  late final token = TextEditingController(text: widget.library.token);
  bool testing = false;
  bool saving = false;
  @override
  void dispose() {
    address.dispose();
    token.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (testing) return;
    final enteredAddress = address.text.trim();
    final raw = enteredAddress.isEmpty ? widget.library.server : enteredAddress;
    final accessToken = token.text.trim();
    final uri = Uri.tryParse(raw);
    if (uri == null ||
        !['http', 'https'].contains(uri.scheme) ||
        uri.host.isEmpty) {
      showError(context, 'Enter a full http:// or https:// server address.');
      return;
    }
    setState(() {
      testing = true;
      saving = false;
    });
    final candidate = MovieApi(baseUrl: raw, token: accessToken);
    try {
      await candidate.ping();
      if (!mounted) return;
      setState(() => saving = true);
      await widget.library.configure(raw, accessToken);
      if (!mounted) return;
      address.clear();
      widget.onSaved();
      if (mounted) {
        if (widget.standalone) {
          Navigator.pop(context);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Server connection saved.')),
          );
        }
      }
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      candidate.close();
      if (mounted) {
        setState(() {
          testing = false;
          saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final content = ListView(
      padding: const EdgeInsets.all(18),
      children: [
        if (!widget.standalone)
          const Padding(
            padding: EdgeInsets.only(bottom: 16),
            child: Text(
              'Settings',
              style: TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
              ),
            ),
          ),
        _SettingsCard(
          children: [
            const Row(
              children: [
                Icon(Icons.dns_outlined, color: AppColors.accent),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Connect to your scraper',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Text(
              'Your server address is hidden. Leave this field blank to keep your current connection, or enter a new address to change it.',
              style: TextStyle(color: AppColors.textMuted, height: 1.4),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: address,
              enabled: !testing,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: 'API address',
                hintText: 'Enter a new server address',
                prefixIcon: Icon(Icons.link_rounded),
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: token,
              enabled: !testing,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'API token (if configured)',
                prefixIcon: Icon(Icons.key_rounded),
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: testing ? null : save,
                child: testing
                    ? MovieBoxLoader(
                        label: saving ? 'Saving connection' : 'Connecting',
                        compact: true,
                      )
                    : const Text('Connect and save'),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Use this app and server only on a trusted network or private VPN.',
              style: TextStyle(color: AppColors.textMuted, fontSize: 13),
            ),
          ],
        ),
        const SizedBox(height: 16),
        const _SettingsCard(
          children: [
            DonateButton(),
            SizedBox(height: 10),
            Text(
              'Donations are optional and do not unlock features. Opens an external support page; review its public donor notice before donating.',
              style: TextStyle(color: AppColors.textMuted, fontSize: 13),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Material(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            leading: const Icon(Icons.info_outline, color: AppColors.accent),
            title: const Text('Credits and licenses'),
            subtitle: const Text('Movie Box by R3AP3R Editz'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const CreditsScreen()),
            ),
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
    return widget.standalone
        ? Scaffold(
            appBar: AppBar(title: const Text('Server settings')),
            body: SafeArea(child: content),
          )
        : content;
  }
}
