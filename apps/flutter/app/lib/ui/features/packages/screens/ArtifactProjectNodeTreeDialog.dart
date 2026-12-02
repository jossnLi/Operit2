// ignore_for_file: file_names

import 'package:flutter/material.dart';
import 'package:operit_ui/operit_ui.dart';

import '../../../../core/proxy/generated/CoreProxyModels.g.dart' as core_proxy;
import '../../../common/components/OperitDialog.dart';
import '../market/ArtifactMarketSupport.dart';

class ArtifactVersionAssetDetail {
  const ArtifactVersionAssetDetail({
    required this.versionId,
    required this.version,
    required this.formatVer,
    required this.publishedAt,
    required this.assetUrl,
    required this.assetKind,
  });

  final String versionId;
  final String version;
  final String formatVer;
  final String? publishedAt;
  final String assetUrl;
  final String assetKind;
}

class ArtifactVersionListDialog extends StatelessWidget {
  const ArtifactVersionListDialog({super.key, required this.entry});

  final core_proxy.MarketEntrySummary entry;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    final versions = _versionAssets(entry);
    final latestVersionId = entry.latestVersion?.id ?? '';

    return OperitDialogScaffold(
      title: entry.title,
      maxWidth: 340,
      showCloseButton: true,
      contentPadding: EdgeInsets.zero,
      child: SizedBox(
        width: double.maxFinite,
        height: 420,
        child: versions.isEmpty
            ? Center(
                child: Text(
                  '暂无可用版本',
                  style: TextStyle(fontSize: 12.5, color: palette.ink3),
                ),
              )
            : ListView.builder(
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
                itemCount: versions.length,
                itemBuilder: (context, index) {
                  final version = versions[index];
                  final isLatest =
                      version.versionId == latestVersionId ||
                      (latestVersionId.isEmpty && index == 0);
                  final meta = <String>[
                    if (version.publishedAt != null)
                      formatMarketDate(version.publishedAt!),
                    if (version.assetKind.trim().isNotEmpty) version.assetKind,
                  ].join(' · ');

                  return InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () {
                      Navigator.of(context).pop(version);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        color: isLatest
                            ? palette.ink.withValues(alpha: 0.08)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  version.version.isNotEmpty
                                      ? version.version
                                      : 'v?',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13,
                                    height: 1.3,
                                    fontWeight: isLatest
                                        ? FontWeight.w600
                                        : FontWeight.w400,
                                    color: palette.ink,
                                  ),
                                ),
                                if (meta.isNotEmpty) ...<Widget>[
                                  const SizedBox(height: 4),
                                  Text(
                                    meta,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11,
                                      height: 1.4,
                                      color: palette.ink3,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          if (isLatest) ...<Widget>[
                            const SizedBox(width: 10),
                            Text(
                              '最新',
                              style: TextStyle(
                                fontSize: 10.5,
                                height: 1.3,
                                color: palette.ink3,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }

  /// Builds selectable marketplace versions and their downloadable assets.
  List<ArtifactVersionAssetDetail> _versionAssets(
    core_proxy.MarketEntrySummary entry,
  ) {
    final assetsByVersionId = <String, core_proxy.MarketEntryAsset>{
      for (final asset in entry.assets) asset.versionId: asset,
    };
    final versions = entry.versions
        .map((version) {
          final asset = assetsByVersionId[version.id];
          return ArtifactVersionAssetDetail(
            versionId: version.id,
            version: version.version,
            formatVer: version.formatVer,
            publishedAt: version.publishedAt,
            assetUrl: asset?.url ?? '',
            assetKind: asset?.kind ?? '',
          );
        })
        .toList(growable: false);
    return versions.reversed.toList(growable: false);
  }
}

/// Show a linear version list dialog and return the selected version detail.
Future<ArtifactVersionAssetDetail?> showArtifactVersionListDialog(
  BuildContext context, {
  required core_proxy.MarketEntrySummary entry,
}) {
  return showOperitDialog<ArtifactVersionAssetDetail>(
    context: context,
    builder: (context) => ArtifactVersionListDialog(entry: entry),
  );
}
