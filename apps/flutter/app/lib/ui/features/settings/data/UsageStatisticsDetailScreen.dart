// ignore_for_file: file_names

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/bridge/ProxyCoreRuntimeBridge.dart';
import '../../../../core/proxy/generated/CoreProxyClients.g.dart';
import '../../../../core/proxy/generated/CoreProxyModels.g.dart' as core_proxy;
import '../../../../l10n/generated/app_localizations.dart';
import '../../../common/components/M3LoadingIndicator.dart';
import '../../../common/components/OperitDialog.dart';
import '../../../main/TopBarController.dart';
import '../components/SettingsGroup.dart';
import 'UsageTimeline.dart';
import 'UsagePricing.dart';

import 'package:operit_ui/operit_ui.dart';

const double _dashboardMaxWidth = 1440;
const double _dashboardCompactPadding = 16;
const double _dashboardWidePadding = 24;
const double _dashboardSectionSpacing = 12;

enum _UsageDateRange { lastDay, last7Days, last30Days, all, custom }

enum _DateRangeEndpoint { start, end }

class _DateRangeSelection {
  const _DateRangeSelection({required this.range, this.customRange});

  final _UsageDateRange range;
  final DateTimeRange? customRange;
}

class UsageStatisticsDetailScreen extends StatefulWidget {
  const UsageStatisticsDetailScreen({
    super.key,
    GeneratedCoreProxyClients? clients,
  }) : clients =
           clients ?? const GeneratedCoreProxyClients(ProxyCoreRuntimeBridge());

  final GeneratedCoreProxyClients clients;

  @override
  State<UsageStatisticsDetailScreen> createState() =>
      _UsageStatisticsDetailScreenState();
}

class _UsageStatisticsSnapshot {
  const _UsageStatisticsSnapshot(
    this.records,
    this.pricing,
    this.pricingLoadFailed,
  );
  final List<core_proxy.UsageRequestRecord> records;
  final UsagePricingIndex pricing;
  final bool pricingLoadFailed;
}

class _UsageStatisticsDetailScreenState
    extends State<UsageStatisticsDetailScreen> {
  late Future<_UsageStatisticsSnapshot> _future;
  _UsageDateRange _selectedDateRange = _UsageDateRange.lastDay;
  DateTimeRange? _customDateRange;
  bool _resetting = false;
  TopBarController? _topBarController;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _topBarController = TopBarScope.of(context);
    _syncTopBarActions();
  }

  void _syncTopBarActions() {
    final controller = _topBarController;
    if (controller == null) return;
    final l10n = AppLocalizations.of(context);
    if (l10n == null) return;
    controller.setActions(
      (context) => <Widget>[
        IconButton(
          tooltip: l10n.refresh,
          onPressed: _resetting ? null : _reload,
          icon: const Icon(OperitIcons.refresh_rounded, size: 20),
        ),
        IconButton(
          tooltip: l10n.settingsDataResetTokenStats,
          onPressed: _resetting ? null : _resetStatistics,
          icon: const Icon(OperitIcons.restart_alt_rounded, size: 20),
        ),
      ],
      owner: this,
    );
  }

  @override
  void dispose() {
    _topBarController?.clearActions(owner: this);
    super.dispose();
  }

  Future<_UsageStatisticsSnapshot> _load() async {
    final store = widget.clients.repositoryUsageStatisticsStore;
    final pricingFuture = () async {
      try {
        final result = await Future.wait<Object>([
          store.getAllTokenStatsModels(),
          widget.clients.preferencesModelConfigManager.getAllModelSummaries(),
        ]);
        return (
          UsagePricingIndex(
            saved: result[0] as List<core_proxy.TokenStatsModel>,
            configured: result[1] as List<core_proxy.ProviderModelSummary>,
          ),
          false,
        );
      } catch (_) {
        return (UsagePricingIndex(), true);
      }
    }();
    final records = await store.getAllRequestRecords();
    final (pricing, failed) = await pricingFuture;
    return _UsageStatisticsSnapshot(records, pricing, failed);
  }

  void _reload() {
    setState(() {
      _future = _load();
    });
  }

  /// Confirms deletion of the saved usage records and reloads the report.
  Future<void> _resetStatistics() async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showOperitDialog<bool>(
      context: context,
      builder: (dialogContext) => OperitConfirmDialog(
        title: l10n.settingsDataResetTokenStats,
        message: l10n.settingsUsageReportResetConfirmation,
        confirmLabel: l10n.settingsDataResetTokenStats,
        cancelLabel: l10n.cancel,
        destructive: true,
        confirmValue: true,
        cancelValue: false,
      ),
    );
    if (!mounted || confirmed != true) {
      return;
    }
    setState(() => _resetting = true);
    try {
      await widget.clients.chatRuntimeHolderMain.resetTokenStatistics();
      if (mounted) {
        _reload();
      }
    } finally {
      if (mounted) {
        setState(() => _resetting = false);
      }
    }
  }

  /// Opens a popup dialog and applies the selected date range.
  Future<void> _openDateRangeDialog(_UsageStatisticsViewData viewData) async {
    final dataStart = _dateOnly(viewData.firstRecordAt)!;
    final dataEnd = _dateOnly(viewData.lastRecordAt)!;
    final initialCustomRange = _customDateRange == null
        ? DateTimeRange(start: dataStart, end: dataEnd)
        : _customDateRange!;
    final selection = await showOperitDialog<_DateRangeSelection>(
      context: context,
      builder: (context) => _DateRangePickerDialog(
        selectedRange: _selectedDateRange,
        customRange: initialCustomRange,
      ),
    );
    if (!mounted || selection == null) {
      return;
    }
    setState(() {
      _selectedDateRange = selection.range;
      _customDateRange = selection.customRange;
    });
  }

  DateTimeRange? _timelineDateRange() {
    if (_selectedDateRange == _UsageDateRange.all) return null;
    final now = DateTime.now();
    if (_selectedDateRange == _UsageDateRange.lastDay) {
      return DateTimeRange(
        start: now.subtract(const Duration(hours: 24)),
        end: now,
      );
    }
    final today = _dateOnly(now)!;
    final start = switch (_selectedDateRange) {
      _UsageDateRange.last7Days => today.subtract(const Duration(days: 6)),
      _UsageDateRange.last30Days => today.subtract(const Duration(days: 29)),
      _UsageDateRange.custom => _customDateRange!.start,
      _UsageDateRange.all || _UsageDateRange.lastDay => today,
    };
    final lastDay = _selectedDateRange == _UsageDateRange.custom
        ? _customDateRange!.end
        : today;
    return DateTimeRange(
      start: start,
      end: DateTime(lastDay.year, lastDay.month, lastDay.day + 1),
    );
  }

  /// Embeds the report in settings with actions available in the top bar.
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return _buildReport(l10n);
  }

  /// Renders saved request totals and trends for the selected time range.
  Widget _buildReport(AppLocalizations l10n) {
    return FutureBuilder<_UsageStatisticsSnapshot>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          Error.throwWithStackTrace(snapshot.error!, snapshot.stackTrace!);
        }
        final loaded = snapshot.data;
        if (loaded == null) {
          return const M3LoadingPane();
        }
        final allViewData = _UsageStatisticsViewData.fromRequestRecords(
          loaded.records,
          l10n,
          loaded.pricing,
        );
        if (allViewData.records.isEmpty) {
          return _UsageStatisticsEmptyState(
            title: l10n.settingsDataDetailedStatsEmpty,
            description: l10n.settingsDataDetailedStatsDescription,
          );
        }
        final selectedWindow = _timelineDateRange();
        final viewData = allViewData.selectTimeRange(selectedWindow);
        return LayoutBuilder(
          builder: (context, constraints) {
            final pagePadding = _dashboardPagePadding(constraints.maxWidth);
            final contentWidth = math.min(
              constraints.maxWidth - pagePadding * 2,
              _dashboardMaxWidth,
            );
            return ListView(
              // 顶部留白让报告卡片和标题栏分开，否则卡片像是贴在 AppBar 下沿。
              padding: EdgeInsets.fromLTRB(pagePadding, 10, pagePadding, 20),
              children: <Widget>[
                Align(
                  alignment: Alignment.topCenter,
                  child: SizedBox(
                    width: contentWidth,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        SettingsGroup(
                          children: <Widget>[
                            _UsageStatisticsHeaderBar(
                              description:
                                  l10n.settingsDataDetailedStatsDescription,
                              dateLabel: _usageDateRangeSummary(
                                l10n,
                                viewData,
                                _selectedDateRange,
                                _customDateRange,
                              ),
                              sourceLabel:
                                  l10n.settingsDataDetailedStatsSourceLabel,
                              onDateRangePressed: () =>
                                  _openDateRangeDialog(allViewData),
                            ),
                            _UsageMetricGrid(
                              maxWidth: math.max(0, contentWidth - 30),
                              metrics: <({String label, String value})>[
                                (
                                  label: l10n
                                      .settingsDataDetailedStatsTotalRequests,
                                  value: _formatFullInt(viewData.totalRequests),
                                ),
                                (
                                  label: l10n.settingsDataInputTokens,
                                  value: _formatFullInt(
                                    viewData.totalInputTokens,
                                  ),
                                ),
                                (
                                  label: l10n.settingsDataOutputTokens,
                                  value: _formatFullInt(
                                    viewData.totalOutputTokens,
                                  ),
                                ),
                                (
                                  label:
                                      l10n.settingsDataDetailedStatsCachedInput,
                                  value: _formatFullInt(
                                    viewData.totalCachedInputTokens,
                                  ),
                                ),
                                (
                                  label: l10n.settingsDataTimelineCacheRate,
                                  value: viewData.totalInputTokens == 0
                                      ? '—'
                                      : '${(viewData.totalCachedInputTokens / viewData.totalInputTokens * 100).toStringAsFixed(1)}%',
                                ),
                                (
                                  label: viewData.hasUnpricedRecords
                                      ? l10n.settingsDataTimelineKnownSpend
                                      : l10n.settingsDataTimelineSpend,
                                  value: viewData.spendSummary,
                                ),
                              ],
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                15,
                                14,
                                15,
                                14,
                              ),
                              child: _UsageHeatmapCard(
                                title:
                                    l10n.settingsDataDetailedStatsHeatmapTitle,
                                subtitle: l10n
                                    .settingsDataDetailedStatsHeatmapSubtitle,
                                emptyLabel:
                                    l10n.settingsDataDetailedStatsNoDataInRange,
                                days: viewData.heatmapDays,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: _dashboardSectionSpacing),
                        UsageTimeline(
                          records: viewData.records,
                          dateRange: selectedWindow,
                          pricingLoadFailed: loaded.pricingLoadFailed,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _UsageStatisticsViewData {
  const _UsageStatisticsViewData({
    required this.records,
    required this.heatmapDays,
    required this.totalInputTokens,
    required this.totalOutputTokens,
    required this.totalCachedInputTokens,
  });

  final List<UsageTimelineRecord> records;
  final List<_HeatmapDay> heatmapDays;
  final int totalInputTokens;
  final int totalOutputTokens;
  final int totalCachedInputTokens;

  int get totalRequests => records.length;
  DateTime? get firstRecordAt => records.firstOrNull?.occurredAt;
  DateTime? get lastRecordAt => records.lastOrNull?.occurredAt;

  bool get hasUnpricedRecords =>
      records.any((record) => record.estimatedCost == null);

  String get spendSummary {
    final totals = <String, double>{};
    for (final record in records) {
      final cost = record.estimatedCost;
      if (cost != null) {
        totals.update(
          record.currency!,
          (value) => value + cost,
          ifAbsent: () => cost,
        );
      }
    }
    if (totals.isEmpty) return '—';
    return totals.entries
        .map((entry) => '${entry.key} ${formatUsageMoney(entry.value)}')
        .join(' / ');
  }

  _UsageStatisticsViewData selectTimeRange(DateTimeRange? range) {
    if (range == null) return this;
    return fromUsageRecords(
      records
          .where(
            (record) =>
                !record.occurredAt.isBefore(range.start) &&
                record.occurredAt.isBefore(range.end),
          )
          .toList(),
    );
  }

  static _UsageStatisticsViewData fromRequestRecords(
    List<core_proxy.UsageRequestRecord> requestRecords,
    AppLocalizations l10n,
    UsagePricingIndex pricing,
  ) {
    return fromUsageRecords(
      requestRecords
          .map(
            (record) => UsageTimelineRecord(
              occurredAt: DateTime.fromMillisecondsSinceEpoch(
                record.createdAtMs,
              ).toLocal(),
              provider: _providerLabel(record.provider, l10n),
              model: _modelLabel(record.modelName, l10n),
              inputTokens: record.inputTokens,
              outputTokens: record.outputTokens,
              cachedInputTokens: record.cachedInputTokens,
              pricing: pricing.forModel(record.provider, record.modelName),
            ),
          )
          .toList(),
    );
  }

  static _UsageStatisticsViewData fromUsageRecords(
    List<UsageTimelineRecord> source,
  ) {
    final records = List<UsageTimelineRecord>.of(source)
      ..sort((a, b) => a.occurredAt.compareTo(b.occurredAt));
    final days = <DateTime, _DayUsageAccumulator>{};
    var input = 0;
    var output = 0;
    var cached = 0;
    for (final record in records) {
      input += record.inputTokens;
      output += record.outputTokens;
      cached += record.cachedInputTokens;
      days
          .putIfAbsent(_dateOnly(record.occurredAt)!, _DayUsageAccumulator.new)
          .add(record);
    }
    return _UsageStatisticsViewData(
      records: records,
      heatmapDays: _buildHeatmapDays(
        days.entries
            .map(
              (entry) => _DayUsagePoint(
                day: entry.key,
                requestCount: entry.value.requestCount,
                inputTokens: entry.value.inputTokens,
                outputTokens: entry.value.outputTokens,
              ),
            )
            .toList(),
      ),
      totalInputTokens: input,
      totalOutputTokens: output,
      totalCachedInputTokens: cached,
    );
  }
}

class _DayUsageAccumulator {
  int requestCount = 0;
  int inputTokens = 0;
  int outputTokens = 0;

  void add(UsageTimelineRecord record) {
    requestCount += 1;
    inputTokens += record.inputTokens;
    outputTokens += record.outputTokens;
  }
}

class _DayUsagePoint {
  const _DayUsagePoint({
    required this.day,
    required this.requestCount,
    required this.inputTokens,
    required this.outputTokens,
  });

  final DateTime day;
  final int requestCount;
  final int inputTokens;
  final int outputTokens;
}

class _HeatmapDay {
  const _HeatmapDay({
    required this.day,
    required this.requestCount,
    required this.totalTokens,
  });

  final DateTime day;
  final int requestCount;
  final int totalTokens;
}

class _UsageStatisticsEmptyState extends StatelessWidget {
  const _UsageStatisticsEmptyState({
    required this.title,
    required this.description,
  });

  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                title,
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.4,
                  fontWeight: FontWeight.w600,
                  color: palette.ink,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                description,
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.7,
                  color: palette.ink3,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _UsageStatisticsHeaderBar extends StatelessWidget {
  const _UsageStatisticsHeaderBar({
    required this.description,
    required this.dateLabel,
    required this.sourceLabel,
    required this.onDateRangePressed,
  });

  final String description;
  final String dateLabel;
  final String sourceLabel;
  final VoidCallback onDateRangePressed;

  /// Builds the report caption and its popup-backed time pills inside the card.
  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(15, 14, 15, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            description,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11.5, height: 1.6, color: palette.ink3),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              _UsageStatisticsMetaPill(
                label: dateLabel,
                onTap: onDateRangePressed,
              ),
              _UsageStatisticsMetaPill(label: sourceLabel),
            ],
          ),
        ],
      ),
    );
  }
}

/// One metric row of the totals grid inside the usage card.
class _UsageMetricGrid extends StatelessWidget {
  const _UsageMetricGrid({required this.metrics, required this.maxWidth});

  final List<({String label, String value})> metrics;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    final columns = math.max(
      1,
      math.min(metrics.length, (maxWidth / 148).floor()),
    );
    final rows = <Widget>[];
    for (var start = 0; start < metrics.length; start += columns) {
      final cells = metrics.sublist(
        start,
        math.min(start + columns, metrics.length),
      );
      final children = <Widget>[];
      for (var index = 0; index < cells.length; index++) {
        if (index > 0) {
          children.add(
            Container(
              width: 1,
              height: _usageMetricCellHeight,
              color: palette.lineSoft,
            ),
          );
        }
        children.add(
          Expanded(
            child: _UsageMetricCell(
              label: cells[index].label,
              value: cells[index].value,
            ),
          ),
        );
      }
      if (rows.isNotEmpty) {
        rows.add(Container(height: 1, color: palette.lineSoft));
      }
      rows.add(Row(children: children));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: rows,
    );
  }
}

/// A single totals cell: 20/600 value above an 11pt grey label.
class _UsageMetricCell extends StatelessWidget {
  const _UsageMetricCell({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    return SizedBox(
      height: _usageMetricCellHeight,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            SizedBox(
              height: 24,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: constraints.maxWidth,
                      ),
                      child: Text(
                        value,
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 20,
                          height: 1.2,
                          fontWeight: FontWeight.w600,
                          color: palette.ink,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, height: 1.4, color: palette.ink3),
            ),
          ],
        ),
      ),
    );
  }
}

/// Height of one totals cell, shared with the vertical hairline separators.
const double _usageMetricCellHeight = 72;

class _DateRangePickerDialog extends StatefulWidget {
  const _DateRangePickerDialog({
    required this.selectedRange,
    required this.customRange,
  });

  final _UsageDateRange selectedRange;
  final DateTimeRange customRange;

  /// Creates state for the popup date range selector.
  @override
  State<_DateRangePickerDialog> createState() => _DateRangePickerDialogState();
}

class _DateRangePickerDialogState extends State<_DateRangePickerDialog> {
  late _UsageDateRange _range;
  late DateTimeRange _customRange;

  /// Initializes the dialog with the active dashboard range.
  @override
  void initState() {
    super.initState();
    _range = widget.selectedRange;
    _customRange = widget.customRange;
  }

  /// Selects one of the popup range modes.
  void _selectRange(_UsageDateRange range) {
    setState(() {
      _range = range;
    });
  }

  /// Opens a date picker for one custom range endpoint.
  Future<void> _pickEndpoint(_DateRangeEndpoint endpoint) async {
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: endpoint == _DateRangeEndpoint.start
          ? _customRange.start
          : _customRange.end,
      firstDate: DateTime(1970),
      lastDate: DateTime(2100, 12, 31),
    );
    if (pickedDate == null) {
      return;
    }
    final pickedDay = _dateOnly(pickedDate)!;
    setState(() {
      var startDay = _customRange.start;
      var endDay = _customRange.end;
      switch (endpoint) {
        case _DateRangeEndpoint.start:
          startDay = pickedDay;
          if (endDay.isBefore(startDay)) {
            endDay = startDay;
          }
        case _DateRangeEndpoint.end:
          endDay = pickedDay;
          if (startDay.isAfter(endDay)) {
            startDay = endDay;
          }
      }
      _range = _UsageDateRange.custom;
      _customRange = DateTimeRange(start: startDay, end: endDay);
    });
  }

  /// Closes the dialog with the selected date range.
  void _submit() {
    Navigator.of(context).pop(
      _DateRangeSelection(
        range: _range,
        customRange: _dateOnlyRange(_customRange),
      ),
    );
  }

  /// Builds the popup date range selector.
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final materialL10n = MaterialLocalizations.of(context);
    final palette = OperitPalette.of(context);
    return OperitDialogScaffold(
      title: l10n.settingsDataDetailedStatsCustomRangePickerTitle,
      maxWidth: 340,
      showCloseButton: true,
      actions: <Widget>[
        OperitDialogButton(
          label: l10n.cancel,
          onTap: () => Navigator.of(context).pop(),
        ),
        OperitDialogButton(label: l10n.save, primary: true, onTap: _submit),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (final range in _UsageDateRange.values)
            _rangeOption(context, palette, l10n, range),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 160),
            child: _range == _UsageDateRange.custom
                ? Padding(
                    key: const ValueKey<String>('custom-range-fields'),
                    padding: const EdgeInsets.only(top: 10),
                    child: Column(
                      children: <Widget>[
                        _endpointField(
                          context,
                          palette,
                          materialL10n.dateRangeStartLabel,
                          _formatDate(_customRange.start),
                          () => _pickEndpoint(_DateRangeEndpoint.start),
                        ),
                        const SizedBox(height: 8),
                        _endpointField(
                          context,
                          palette,
                          materialL10n.dateRangeEndLabel,
                          _formatDate(_customRange.end),
                          () => _pickEndpoint(_DateRangeEndpoint.end),
                        ),
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  /// Builds one selectable range row without radio circles or check icons.
  Widget _rangeOption(
    BuildContext context,
    OperitPalette palette,
    AppLocalizations l10n,
    _UsageDateRange range,
  ) {
    final selected = _range == range;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => _selectRange(range),
        child: Container(
          height: 44,
          margin: const EdgeInsets.only(bottom: 4),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.centerLeft,
          decoration: BoxDecoration(
            color: selected ? palette.surfaceAlt : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            _usageDateRangeLabel(l10n, range),
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
              color: selected ? palette.ink : palette.ink2,
            ),
          ),
        ),
      ),
    );
  }

  /// Builds one tappable date endpoint field.
  Widget _endpointField(
    BuildContext context,
    OperitPalette palette,
    String label,
    String value,
    VoidCallback onTap,
  ) {
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            border: Border.all(color: palette.line),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: <Widget>[
              Text(label, style: TextStyle(fontSize: 11, color: palette.ink3)),
              const Spacer(),
              Text(
                value,
                style: TextStyle(fontSize: 12.5, color: palette.ink2),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _UsageStatisticsMetaPill extends StatelessWidget {
  const _UsageStatisticsMetaPill({required this.label, this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            color: palette.surfaceAlt,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11, height: 1.3, color: palette.ink2),
          ),
        ),
      ),
    );
  }
}

class _UsageStatisticsSectionCard extends StatelessWidget {
  const _UsageStatisticsSectionCard({
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 13,
            height: 1.4,
            fontWeight: FontWeight.w600,
            color: palette.ink,
          ),
        ),
        if (subtitle.trim().isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11, height: 1.5, color: palette.ink3),
          ),
        ],
        const SizedBox(height: 12),
        child,
      ],
    );
  }
}

class _UsageHeatmapCard extends StatefulWidget {
  const _UsageHeatmapCard({
    required this.title,
    required this.subtitle,
    required this.emptyLabel,
    required this.days,
  });

  final String title;
  final String subtitle;
  final String emptyLabel;
  final List<_HeatmapDay> days;

  /// Creates state for the interactive heatmap.
  @override
  State<_UsageHeatmapCard> createState() => _UsageHeatmapCardState();
}

class _UsageHeatmapCardState extends State<_UsageHeatmapCard> {
  _HeatmapDay? _selectedDay;

  /// Synchronizes the selected cell with the active range data.
  @override
  void didUpdateWidget(covariant _UsageHeatmapCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final selectedDay = _selectedDay;
    if (selectedDay == null) {
      return;
    }
    _HeatmapDay? updatedDay;
    for (final day in widget.days) {
      if (_sameCalendarDay(day.day, selectedDay.day)) {
        updatedDay = day;
        break;
      }
    }
    _selectedDay = updatedDay;
  }

  /// Selects the heatmap cell at a tapped canvas position.
  void _handleTapDown(TapDownDetails details, double cellSize, double cellGap) {
    final tappedDay = _heatmapDayAtPosition(
      widget.days,
      details.localPosition,
      cellSize,
      cellGap,
    );
    if (tappedDay == null) {
      return;
    }
    setState(() {
      final selectedDay = _selectedDay;
      _selectedDay =
          selectedDay != null &&
              _sameCalendarDay(selectedDay.day, tappedDay.day)
          ? null
          : tappedDay;
    });
  }

  /// Builds the detail text shown below the heatmap grid.
  String _detailLabel(AppLocalizations l10n) {
    final selectedDay = _selectedDay;
    if (selectedDay == null) {
      return l10n.settingsDataDetailedStatsHeatmapTapHint;
    }
    return l10n.settingsDataDetailedStatsHeatmapDayDetail(
      _formatDate(selectedDay.day),
      _formatCompactInt(selectedDay.totalTokens),
      _formatFullInt(selectedDay.requestCount),
    );
  }

  /// Builds the interactive usage heatmap card.
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context)!;
    return _UsageStatisticsSectionCard(
      title: widget.title,
      subtitle: widget.subtitle,
      child: widget.days.isEmpty
          ? Padding(
              padding: const EdgeInsets.all(16),
              child: Text(widget.emptyLabel),
            )
          : LayoutBuilder(
              builder: (context, constraints) {
                const cellSize = 12.0;
                const cellGap = 4.0;
                final weekCount = _heatmapWeekCount(widget.days);
                final heatmapWidth =
                    weekCount * cellSize + math.max(0, weekCount - 1) * cellGap;
                final heatmapHeight =
                    DateTime.daysPerWeek * cellSize +
                    (DateTime.daysPerWeek - 1) * cellGap;
                final paintWidth = math.max(heatmapWidth, constraints.maxWidth);
                final maxTokens = widget.days.fold<int>(
                  0,
                  (currentMax, day) => math.max(currentMax, day.totalTokens),
                );
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: SizedBox(
                        width: paintWidth,
                        height: heatmapHeight,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTapDown: (details) =>
                              _handleTapDown(details, cellSize, cellGap),
                          child: MouseRegion(
                            cursor: SystemMouseCursors.click,
                            child: CustomPaint(
                              painter: _UsageHeatmapPainter(
                                days: widget.days,
                                cellSize: cellSize,
                                cellGap: cellGap,
                                colorScheme: colorScheme,
                                maxTokens: maxTokens,
                                selectedDay: _selectedDay,
                              ),
                              child: const SizedBox.expand(),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    _UsageHeatmapLegend(
                      detailLabel: _detailLabel(l10n),
                      lowLabel: l10n.settingsDataDetailedStatsHeatmapLow,
                      highLabel: l10n.settingsDataDetailedStatsHeatmapHigh,
                    ),
                  ],
                );
              },
            ),
    );
  }
}

class _UsageHeatmapLegend extends StatelessWidget {
  const _UsageHeatmapLegend({
    required this.detailLabel,
    required this.lowLabel,
    required this.highLabel,
  });

  final String detailLabel;
  final String lowLabel;
  final String highLabel;

  /// Builds the heatmap footer with details and intensity legend.
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final labelStyle = Theme.of(
      context,
    ).textTheme.labelSmall?.copyWith(color: colorScheme.onSurfaceVariant);
    return Wrap(
      spacing: 10,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 160),
          child: Text(
            detailLabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: labelStyle,
          ),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(lowLabel, style: labelStyle),
            const SizedBox(width: 8),
            for (var index = 0; index < 5; index += 1) ...<Widget>[
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: _heatmapCellColor(index / 4, colorScheme),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              if (index < 4) const SizedBox(width: 4),
            ],
            const SizedBox(width: 8),
            Text(highLabel, style: labelStyle),
          ],
        ),
      ],
    );
  }
}

class _UsageHeatmapPainter extends CustomPainter {
  const _UsageHeatmapPainter({
    required this.days,
    required this.cellSize,
    required this.cellGap,
    required this.colorScheme,
    required this.maxTokens,
    required this.selectedDay,
  });

  final List<_HeatmapDay> days;
  final double cellSize;
  final double cellGap;
  final ColorScheme colorScheme;
  final int maxTokens;
  final _HeatmapDay? selectedDay;

  /// Paints the heatmap cells and the selected-cell indicator.
  @override
  void paint(Canvas canvas, Size size) {
    if (days.isEmpty) {
      return;
    }
    final leadingCells = days.first.day.weekday - DateTime.monday;
    final divisor = math.max(1, maxTokens);
    final selectedStrokePaint = Paint()
      ..color = colorScheme.onSurface.withValues(alpha: 0.72)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8;
    for (var index = 0; index < days.length; index += 1) {
      final day = days[index];
      final cellIndex = leadingCells + index;
      final column = cellIndex ~/ DateTime.daysPerWeek;
      final row = cellIndex % DateTime.daysPerWeek;
      final ratio = day.totalTokens / divisor;
      final rect = Rect.fromLTWH(
        column * (cellSize + cellGap),
        row * (cellSize + cellGap),
        cellSize,
        cellSize,
      );
      final paint = Paint()..color = _heatmapCellColor(ratio, colorScheme);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(3)),
        paint,
      );
      final selectedDay = this.selectedDay;
      if (selectedDay != null && _sameCalendarDay(selectedDay.day, day.day)) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect.deflate(1), const Radius.circular(3)),
          selectedStrokePaint,
        );
      }
    }
  }

  /// Returns whether a heatmap repaint is required.
  @override
  bool shouldRepaint(covariant _UsageHeatmapPainter oldDelegate) {
    return oldDelegate.days != days ||
        oldDelegate.cellSize != cellSize ||
        oldDelegate.cellGap != cellGap ||
        oldDelegate.colorScheme != colorScheme ||
        oldDelegate.maxTokens != maxTokens ||
        oldDelegate.selectedDay != selectedDay;
  }
}

String _providerLabel(String provider, AppLocalizations l10n) {
  final value = provider.trim();
  return value.isEmpty
      ? l10n.settingsDataDetailedStatsUnlabeledProvider
      : value;
}

String _modelLabel(String model, AppLocalizations l10n) {
  final value = model.trim();
  return value.isEmpty ? l10n.settingsDataDetailedStatsUnlabeledModel : value;
}

/// Builds continuous day cells for the usage heatmap.
List<_HeatmapDay> _buildHeatmapDays(List<_DayUsagePoint> points) {
  if (points.isEmpty) {
    return const <_HeatmapDay>[];
  }
  final pointsByDay = <DateTime, _DayUsagePoint>{
    for (final point in points) point.day: point,
  };
  final firstDay = points.first.day;
  final lastDay = points.last.day;
  final days = <_HeatmapDay>[];
  for (
    var day = firstDay;
    !day.isAfter(lastDay);
    day = day.add(const Duration(days: 1))
  ) {
    final point = pointsByDay[day];
    days.add(
      _HeatmapDay(
        day: day,
        requestCount: point?.requestCount ?? 0,
        totalTokens: point == null ? 0 : point.inputTokens + point.outputTokens,
      ),
    );
  }
  return days;
}

/// Returns the heatmap day at a local canvas position.
_HeatmapDay? _heatmapDayAtPosition(
  List<_HeatmapDay> days,
  Offset position,
  double cellSize,
  double cellGap,
) {
  if (days.isEmpty || position.dx < 0 || position.dy < 0) {
    return null;
  }
  final step = cellSize + cellGap;
  final column = position.dx ~/ step;
  final row = position.dy ~/ step;
  final xInsideCell = position.dx - column * step;
  final yInsideCell = position.dy - row * step;
  if (xInsideCell >= cellSize || yInsideCell >= cellSize) {
    return null;
  }
  final leadingCells = days.first.day.weekday - DateTime.monday;
  final dayIndex = column * DateTime.daysPerWeek + row - leadingCells;
  if (dayIndex < 0 || dayIndex >= days.length) {
    return null;
  }
  return days[dayIndex];
}

/// Returns whether two timestamps land on the same calendar day.
bool _sameCalendarDay(DateTime left, DateTime right) {
  return left.year == right.year &&
      left.month == right.month &&
      left.day == right.day;
}

/// Returns the number of week columns needed by the heatmap.
int _heatmapWeekCount(List<_HeatmapDay> days) {
  if (days.isEmpty) {
    return 0;
  }
  final leadingCells = days.first.day.weekday - DateTime.monday;
  final cellCount = leadingCells + days.length;
  return (cellCount / DateTime.daysPerWeek).ceil();
}

/// Returns the heatmap color for a normalized token intensity.
Color _heatmapCellColor(double ratio, ColorScheme colorScheme) {
  if (ratio <= 0) {
    return colorScheme.surfaceContainerHighest.withValues(alpha: 0.42);
  }
  final adjustedRatio = 0.24 + ratio.clamp(0.0, 1.0) * 0.76;
  return Color.lerp(
    colorScheme.surfaceContainerHighest,
    colorScheme.primary,
    adjustedRatio,
  )!;
}

/// Returns dashboard horizontal padding for the active viewport width.
double _dashboardPagePadding(double width) {
  return width >= 720 ? _dashboardWidePadding : _dashboardCompactPadding;
}

/// Returns the localized label for a date range chip.
String _usageDateRangeLabel(AppLocalizations l10n, _UsageDateRange range) {
  return switch (range) {
    _UsageDateRange.lastDay => l10n.settingsDataDetailedStatsRangeLastDay,
    _UsageDateRange.all => l10n.settingsDataDetailedStatsRangeAll,
    _UsageDateRange.last7Days => l10n.settingsDataDetailedStatsRangeLast7Days,
    _UsageDateRange.last30Days => l10n.settingsDataDetailedStatsRangeLast30Days,
    _UsageDateRange.custom => l10n.settingsDataDetailedStatsRangeCustom,
  };
}

/// Builds the compact date summary shown in the dashboard toolbar.
String _usageDateRangeSummary(
  AppLocalizations l10n,
  _UsageStatisticsViewData viewData,
  _UsageDateRange range,
  DateTimeRange? customRange,
) {
  if (range == _UsageDateRange.custom) {
    final selectedRange = customRange!;
    return l10n.settingsDataDetailedStatsDateRange(
      _formatDate(selectedRange.start),
      _formatDate(selectedRange.end),
    );
  }
  final firstRecordAt = viewData.firstRecordAt;
  final lastRecordAt = viewData.lastRecordAt;
  if (firstRecordAt == null || lastRecordAt == null) {
    if (range == _UsageDateRange.all) {
      return l10n.settingsDataDetailedStatsHistoricalTotal;
    }
    return '${_usageDateRangeLabel(l10n, range)} · ${l10n.settingsDataDetailedStatsNoDataInRange}';
  }
  final dateSpan = l10n.settingsDataDetailedStatsDateRange(
    _formatDate(firstRecordAt),
    _formatDate(lastRecordAt),
  );
  if (range == _UsageDateRange.all) {
    return dateSpan;
  }
  return '${_usageDateRangeLabel(l10n, range)} · $dateSpan';
}

/// Returns the date component of a timestamp.
DateTime? _dateOnly(DateTime? value) {
  if (value == null) {
    return null;
  }
  return DateTime(value.year, value.month, value.day);
}

/// Returns a date-only range for inclusive day matching.
DateTimeRange _dateOnlyRange(DateTimeRange range) {
  return DateTimeRange(
    start: _dateOnly(range.start)!,
    end: _dateOnly(range.end)!,
  );
}

String _formatCompactInt(int value) {
  final absValue = value.abs();
  if (absValue >= 1000000000) {
    return '${(value / 1000000000).toStringAsFixed(absValue >= 10000000000 ? 0 : 1)}B';
  }
  if (absValue >= 1000000) {
    return '${(value / 1000000).toStringAsFixed(absValue >= 10000000 ? 0 : 1)}M';
  }
  if (absValue >= 1000) {
    return '${(value / 1000).toStringAsFixed(absValue >= 10000 ? 0 : 1)}K';
  }
  return value.toString();
}

String _formatFullInt(int value) {
  final digits = value.abs().toString();
  final buffer = StringBuffer();
  for (var index = 0; index < digits.length; index++) {
    final reverseIndex = digits.length - index;
    buffer.write(digits[index]);
    if (reverseIndex > 1 && reverseIndex % 3 == 1) {
      buffer.write(',');
    }
  }
  return value < 0 ? '-$buffer' : buffer.toString();
}

String _formatDate(DateTime value) {
  return '${value.year}-${_twoDigits(value.month)}-${_twoDigits(value.day)}';
}

String _twoDigits(int value) => value.toString().padLeft(2, '0');
