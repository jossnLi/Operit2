// ignore_for_file: file_names

import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../l10n/generated/app_localizations.dart';
import '../viewmodel/ChatViewModel.dart';
import 'ChatMessageLocatorContent.dart';

import 'package:operit2/ui/common/icons/operit_icons.dart';
import 'package:operit_ui/operit_ui.dart' show OperitPalette;

/// Searches persisted history independently of the transcript's display window.
class ChatMessageLocatorPanel extends StatefulWidget {
  const ChatMessageLocatorPanel({
    super.key,
    required this.loadEntries,
    required this.onToggleFavorite,
    required this.onSelected,
    required this.onClose,
    this.activeTimestamp,
    this.autofocus = false,
    this.initialFavoritesOnly = false,
    this.showGrabHandle = false,
  });

  final Future<List<ChatMessageLocatorPreview>> Function(String query)
  loadEntries;
  final Future<void> Function(int timestamp, bool favorite) onToggleFavorite;
  final ValueChanged<int> onSelected;
  final VoidCallback onClose;
  final int? activeTimestamp;
  final bool autofocus;
  final bool initialFavoritesOnly;

  /// Draws the modal sheet's grab handle inside the panel, so the sheet does
  /// not have to reserve the platform's 48-high drag-handle slot.
  final bool showGrabHandle;

  @override
  State<ChatMessageLocatorPanel> createState() =>
      _ChatMessageLocatorPanelState();
}

class _ChatMessageLocatorPanelState extends State<ChatMessageLocatorPanel> {
  final _search = TextEditingController();
  final _favoriteOverrides = <int, bool>{};
  final _savingFavorites = <int>{};
  List<ChatMessageLocatorPreview> _entries = const [];
  Timer? _debounce;
  int _generation = 0;
  bool _favoritesOnly = false;
  bool _loading = true;
  bool _loadFailed = false;
  bool _favoriteFailed = false;

  @override
  void initState() {
    super.initState();
    _favoritesOnly = widget.initialFavoritesOnly;
    _loadEntries();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  bool _isFavorite(ChatMessageLocatorPreview entry) =>
      _favoriteOverrides[entry.timestamp] ?? entry.isFavorite;

  void _queryChanged(String _) {
    _debounce?.cancel();
    // Invalidate the in-flight request before the debounce starts.
    _generation++;
    setState(() {
      _loading = true;
      _loadFailed = false;
    });
    _debounce = Timer(const Duration(milliseconds: 220), _loadEntries);
  }

  Future<void> _loadEntries() async {
    _debounce?.cancel();
    final generation = ++_generation;
    setState(() {
      _loading = true;
      _loadFailed = false;
    });
    try {
      final entries = await widget.loadEntries(_search.text.trim());
      if (!mounted || generation != _generation) return;
      setState(() {
        _entries = entries;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _loading = false;
        _loadFailed = true;
      });
    }
  }

  Future<void> _toggleFavorite(ChatMessageLocatorPreview entry) async {
    final timestamp = entry.timestamp;
    if (_savingFavorites.contains(timestamp)) return;
    final favorite = !_isFavorite(entry);
    setState(() {
      _savingFavorites.add(timestamp);
      _favoriteFailed = false;
    });
    try {
      await widget.onToggleFavorite(timestamp, favorite);
      if (!mounted) return;
      setState(() => _favoriteOverrides[timestamp] = favorite);
    } catch (_) {
      if (!mounted) return;
      setState(() => _favoriteFailed = true);
    } finally {
      if (mounted) setState(() => _savingFavorites.remove(timestamp));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final palette = OperitPalette.of(context);
    final entries = _favoritesOnly
        ? _entries.where(_isFavorite).toList(growable: false)
        : _entries;
    final countLabel = _loading || _loadFailed
        ? ''
        : l10n.messageLocatorResultCount(entries.length);
    return LayoutBuilder(
      builder: (context, constraints) {
        // The hosting sheet or dialog owns the surface tone; painting another
        // one here made the drag-handle strip and the body read as two panels.
        final panel = Material(
          type: MaterialType.transparency,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.showGrabHandle) ...[
                const SizedBox(height: 6),
                Center(
                  child: Container(
                    width: 32,
                    height: 4,
                    decoration: BoxDecoration(
                      color: palette.ink3.withValues(alpha: 0.30),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
              ],
              _header(l10n, countLabel),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _searchField(l10n),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 16, 6),
                child: Row(
                  children: [
                    _tab(l10n.messageLocatorAll, favorites: false),
                    const SizedBox(width: 2),
                    _tab(l10n.messageLocatorFavorites, favorites: true),
                  ],
                ),
              ),
              if (_favoriteFailed)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                  child: Text(
                    l10n.messageLocatorFavoriteFailed,
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.4,
                      color: palette.ink3,
                    ),
                  ),
                ),
              Container(height: 1, color: palette.lineSoft),
              Expanded(child: _results(l10n, entries)),
            ],
          ),
        );
        // Keep controls reachable when a landscape keyboard leaves little room.
        if (constraints.maxHeight < 300) {
          return SingleChildScrollView(
            child: SizedBox(height: 300, child: panel),
          );
        }
        return panel;
      },
    );
  }

  /// Title, live result count and the single way out, on one 38-high line.
  Widget _header(AppLocalizations l10n, String countLabel) {
    final palette = OperitPalette.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(16, widget.showGrabHandle ? 2 : 12, 8, 2),
      child: SizedBox(
        height: 38,
        child: Row(
          children: [
            Text(
              l10n.messageLocatorTitle,
              style: TextStyle(
                fontSize: 15,
                height: 1.2,
                fontWeight: FontWeight.w600,
                color: palette.ink,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                countLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  height: 1.2,
                  color: palette.ink3,
                ),
              ),
            ),
            IconButton(
              tooltip: l10n.close,
              onPressed: widget.onClose,
              icon: Icon(
                OperitIcons.close_rounded,
                size: 17,
                color: palette.ink3,
              ),
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints.tightFor(width: 32, height: 32),
            ),
          ],
        ),
      ),
    );
  }

  /// One inset field: fill only, no outline, no accent on focus.
  Widget _searchField(AppLocalizations l10n) {
    final palette = OperitPalette.of(context);
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide.none,
    );
    return SizedBox(
      height: 44,
      child: TextField(
        key: const ValueKey('message-locator-search'),
        controller: _search,
        autofocus: widget.autofocus,
        textInputAction: TextInputAction.search,
        onChanged: _queryChanged,
        onSubmitted: (_) => _loadEntries(),
        style: TextStyle(fontSize: 13.5, color: palette.ink),
        cursorColor: palette.ink2,
        cursorWidth: 1.4,
        decoration: InputDecoration(
          hintText: l10n.messageLocatorSearchHint,
          hintStyle: TextStyle(fontSize: 13.5, color: palette.ink3),
          prefixIcon: Icon(
            OperitIcons.search_rounded,
            size: 18,
            color: palette.ink3,
          ),
          prefixIconConstraints: const BoxConstraints(
            minWidth: 40,
            minHeight: 44,
          ),
          suffixIcon: _search.text.isEmpty
              ? null
              : IconButton(
                  tooltip: l10n.clearSearch,
                  onPressed: () {
                    _search.clear();
                    _queryChanged('');
                  },
                  icon: Icon(
                    OperitIcons.close_rounded,
                    size: 16,
                    color: palette.ink3,
                  ),
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 36,
                    height: 36,
                  ),
                ),
          filled: true,
          fillColor: palette.surfaceAlt,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
          border: border,
          enabledBorder: border,
          focusedBorder: border,
        ),
      ),
    );
  }

  /// A plain text scope switch; the selected one gets a 6% ink wash, no pill.
  Widget _tab(String label, {required bool favorites}) {
    final palette = OperitPalette.of(context);
    final selected = _favoritesOnly == favorites;
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => setState(() => _favoritesOnly = favorites),
      child: Container(
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: selected
              ? palette.ink.withValues(alpha: 0.06)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (favorites) ...[
              Icon(
                selected
                    ? OperitIcons.star_rounded
                    : OperitIcons.star_outline_rounded,
                size: 13,
                color: selected ? palette.ink2 : palette.ink3,
              ),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                height: 1.2,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                color: selected ? palette.ink : palette.ink3,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _results(
    AppLocalizations l10n,
    List<ChatMessageLocatorPreview> entries,
  ) {
    if (_loading) {
      return const Center(
        child: SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }
    if (_loadFailed) {
      return _empty(
        OperitIcons.cloud_off_rounded,
        l10n.messageLocatorLoadFailed,
        action: TextButton(
          onPressed: _loadEntries,
          style: TextButton.styleFrom(
            visualDensity: VisualDensity.compact,
            minimumSize: const Size(0, 30),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            foregroundColor: OperitPalette.of(context).ink2,
          ),
          child: Text(
            l10n.retry,
            style: const TextStyle(fontSize: 12),
          ),
        ),
      );
    }
    if (entries.isEmpty) {
      return _empty(
        _favoritesOnly
            ? OperitIcons.star_outline_rounded
            : OperitIcons.search_off_rounded,
        _favoritesOnly && _search.text.trim().isEmpty
            ? l10n.messageLocatorNoFavorites
            : l10n.messageLocatorNoMatches,
      );
    }
    return ListView.builder(
      key: const ValueKey('message-locator-results'),
      padding: const EdgeInsets.only(top: 2, bottom: 12),
      itemCount: entries.length,
      itemBuilder: (context, index) => _entry(entries[index]),
    );
  }

  Widget _empty(IconData icon, String label, {Widget? action}) {
    final palette = OperitPalette.of(context);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 24, color: palette.ink3.withValues(alpha: 0.55)),
          const SizedBox(height: 10),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, height: 1.4, color: palette.ink3),
          ),
          if (action != null) ...[const SizedBox(height: 6), action],
        ],
      ),
    );
  }

  Widget _entry(ChatMessageLocatorPreview entry) {
    final palette = OperitPalette.of(context);
    final l10n = AppLocalizations.of(context)!;
    final title = entry.displayName.trim().isEmpty
        ? senderLabel(context, entry.sender)
        : entry.displayName.trim();
    final favorite = _isFavorite(entry);
    final saving = _savingFavorites.contains(entry.timestamp);
    final active = entry.timestamp == widget.activeTimestamp;
    final time = DateTime.fromMillisecondsSinceEpoch(entry.timestamp);
    final localizations = MaterialLocalizations.of(context);
    final clock = localizations.formatTimeOfDay(
      TimeOfDay.fromDateTime(time),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
    final now = DateTime.now();
    final sameDay =
        time.year == now.year && time.month == now.month && time.day == now.day;
    final timeLabel = sameDay
        ? clock
        : '${localizations.formatShortDate(time)} $clock';
    final preview = buildMessagePreview(l10n, entry, _search.text);
    return Material(
      color: active
          ? palette.ink.withValues(alpha: 0.045)
          : Colors.transparent,
      child: InkWell(
        key: ValueKey('message-locator-entry-${entry.timestamp}'),
        onTap: () => widget.onSelected(entry.timestamp),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 11, 6, 11),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              height: 1.2,
                              fontWeight: FontWeight.w600,
                              color: active ? palette.ink : palette.ink2,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          timeLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10.5,
                            height: 1.2,
                            color: palette.ink3,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text.rich(
                      _highlight(preview),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.5,
                        color: palette.ink2.withValues(alpha: 0.78),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 2),
              IconButton(
                key: ValueKey('message-locator-favorite-${entry.timestamp}'),
                tooltip: favorite
                    ? l10n.messageLocatorRemoveFavorite
                    : l10n.messageLocatorAddFavorite,
                onPressed: saving ? null : () => _toggleFavorite(entry),
                icon: saving
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 1.5),
                      )
                    : Icon(
                        favorite
                            ? OperitIcons.star_rounded
                            : OperitIcons.star_outline_rounded,
                        size: 17,
                        color: favorite
                            ? palette.ink2
                            : palette.ink3.withValues(alpha: 0.55),
                      ),
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints.tightFor(
                  width: 36,
                  height: 36,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  TextSpan _highlight(String text) {
    final query = _search.text.trim().toLowerCase();
    if (query.isEmpty) return TextSpan(text: text);
    final normalized = text.toLowerCase();
    final spans = <InlineSpan>[];
    var start = 0;
    while (start < text.length) {
      final match = normalized.indexOf(query, start);
      if (match < 0) {
        spans.add(TextSpan(text: text.substring(start)));
        break;
      }
      if (match > start) {
        spans.add(TextSpan(text: text.substring(start, match)));
      }
      final end = match + query.length;
      spans.add(
        TextSpan(
          text: text.substring(match, end),
          style: TextStyle(
            color: OperitPalette.of(context).ink,
            backgroundColor: OperitPalette.of(
              context,
            ).ink.withValues(alpha: 0.10),
            fontWeight: FontWeight.w600,
          ),
        ),
      );
      start = end;
    }
    return TextSpan(children: spans);
  }
}
