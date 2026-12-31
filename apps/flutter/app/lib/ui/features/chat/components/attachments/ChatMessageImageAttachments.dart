// ignore_for_file: file_names

import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../../util/ChatMarkupRegex.dart';
import '../../../../common/components/OperitDialog.dart';

import '../style/input/common/ChatAttachmentImagePreview.dart';
import 'AttachmentViewerDialog.dart';

import 'package:operit2/ui/common/icons/operit_icons.dart';
import 'package:operit_ui/operit_ui.dart' show OperitPalette;

/// Models an attachment parsed from message markup.
class AttachmentData {
  const AttachmentData({
    required this.id,
    required this.filename,
    required this.type,
    this.size = 0,
    this.content = '',
    this.mediaPoolType,
    this.path,
    this.nodeId,
  });

  /// Both message styles retain the same stable file location from the stored tag.
  factory AttachmentData.fromMarkupMatch(RegExpMatch match) {
    final tag = match.group(0)!.split('>').first;
    final location = <String, String>{
      for (final attribute in _locationAttributes.allMatches(tag))
        attribute.group(1)!: decodeChatXmlText(attribute.group(2)!),
    };
    return AttachmentData(
      id: decodeChatXmlText(match.group(1)!),
      filename: decodeChatXmlText(match.group(2)!),
      type: decodeChatXmlText(match.group(3)!),
      size: int.tryParse(match.group(4) ?? '') ?? 0,
      content: decodeChatXmlText(match.group(5) ?? ''),
      path: location['path'],
      nodeId: location['node_id'],
    );
  }

  static final _locationAttributes = RegExp(r'\s(path|node_id)="([^"]*)"');

  final String id;
  final String filename;
  final String type;
  final int size;
  final String content;
  final String? mediaPoolType;
  final String? path;
  final String? nodeId;

  String get _mime => type.toLowerCase().split(';').first.trim();

  String? get _mediaKind {
    for (final kind in const ['image', 'audio', 'video']) {
      if (mediaPoolType == kind) return kind;
    }
    for (final kind in const ['image', 'audio', 'video']) {
      if (_mime.startsWith('$kind/')) return kind;
    }
    final extension = filename.split('.').last.toLowerCase();
    if (const {
      'png',
      'jpg',
      'jpeg',
      'webp',
      'gif',
      'bmp',
      'heic',
      'heif',
    }.contains(extension)) {
      return 'image';
    }
    if (const {
      'mp3',
      'wav',
      'm4a',
      'aac',
      'ogg',
      'flac',
      'opus',
    }.contains(extension)) {
      return 'audio';
    }
    if (const {'mp4', 'mov', 'webm', 'mkv', 'avi', 'm4v'}.contains(extension)) {
      return 'video';
    }
    return null;
  }

  bool get isImage => _mediaKind == 'image';
  bool get isAudio => _mediaKind == 'audio';
  bool get isVideo => _mediaKind == 'video';

  /// Fallback media extensions must open the same preview as their thumbnails.
  String get previewMimeType =>
      _mediaKind == null || _mime.startsWith('$_mediaKind/')
      ? (_mediaKind == null ? type : _mime)
      : '$_mediaKind/*';

  /// Inline text with a synthetic identity is context, even when named *.txt.
  /// File paths and media pool references retain their file/media presentation.
  bool get isInlineContext {
    if (isImage || isAudio || isVideo || mediaPoolType != null) return false;
    final inlineType =
        _mime.startsWith('text/') ||
        const {'application/json', 'application/xml'}.contains(_mime) ||
        _mime.endsWith('+json') ||
        _mime.endsWith('+xml') ||
        _mime.endsWith('+plain');
    if (!inlineType || content.trim().isEmpty) return false;
    if (id.startsWith('workspace_mention:') ||
        id.startsWith('package_attach:')) {
      return true;
    }
    // Also handles Windows paths, relative paths, URLs and content/file URIs.
    return !id.contains('/') &&
        !id.contains(r'\') &&
        id.toLowerCase() != filename.toLowerCase();
  }
}

/// Displays attachments (images, audio, video, documents, files) as thumbnails / cards:
/// - In command line mode (Cursor style): renders normal left-to-right flow.
/// - In bubble mode: measures against bubble width; when total unstacked width
///   exceeds bubble width, collapses into a poker-card stack with an expand/collapse toggle.
class ChatMessageAttachments extends StatefulWidget {
  const ChatMessageAttachments({
    super.key,
    required this.attachments,
    required this.enableDialogs,
    this.bubbleWidth,
    this.isBubbleMode = false,
  });

  final List<AttachmentData> attachments;
  final bool enableDialogs;
  final double? bubbleWidth;
  final bool isBubbleMode;

  @override
  State<ChatMessageAttachments> createState() => _ChatMessageAttachmentsState();
}

/// Backwards compatibility subclass for image-specific call sites.
class ChatMessageImageAttachments extends ChatMessageAttachments {
  const ChatMessageImageAttachments({
    super.key,
    required List<AttachmentData> images,
    required super.enableDialogs,
    super.bubbleWidth,
    super.isBubbleMode,
  }) : super(attachments: images);
}

class _ChatMessageAttachmentsState extends State<ChatMessageAttachments> {
  static const double _cardSize = 72.0;
  static const double _cardSpacing = 8.0;

  bool _isExpanded = false;

  List<AttachmentData> get _visualAttachments => widget.attachments
      .where((attachment) => !attachment.isInlineContext)
      .toList();

  void _openViewer(AttachmentData attachment) {
    if (!widget.enableDialogs) return;
    showDialog<void>(
      context: context,
      barrierColor: Colors.transparent,
      builder: (dialogContext) => AttachmentViewerDialog(
        visible: true,
        attachment: ChatAttachment(
          id: attachment.id,
          filename: attachment.filename,
          mimeType: attachment.previewMimeType,
          size: attachment.size,
          content: attachment.content,
          mediaPoolType: attachment.mediaPoolType,
          path: attachment.path,
          nodeId: attachment.nodeId,
        ),
        onDismiss: () => Navigator.of(dialogContext).pop(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_visualAttachments.isEmpty) return const SizedBox.shrink();
    return widget.isBubbleMode
        ? _buildBubbleLayout()
        : _buildCommandLineLayout();
  }

  /// Command line mode: normal left-to-right flow.
  Widget _buildCommandLineLayout() {
    return Wrap(
      spacing: _cardSpacing,
      runSpacing: _cardSpacing,
      children: <Widget>[
        for (final attachment in _visualAttachments)
          _AttachmentThumbnailCard(
            attachment: attachment,
            size: _cardSize,
            onTap: () => _openViewer(attachment),
          ),
      ],
    );
  }

  /// Bubble mode: poker stack when exceeding bubble width, otherwise flat unstacked.
  Widget _buildBubbleLayout() {
    final count = _visualAttachments.length;
    final unstackedWidth = count * _cardSize + (count - 1) * _cardSpacing;
    final measuredWidth = widget.bubbleWidth;
    final exceedsBubble =
        count > 1 && measuredWidth != null && unstackedWidth > measuredWidth;

    if (!exceedsBubble) {
      return Wrap(
        alignment: WrapAlignment.end,
        spacing: _cardSpacing,
        runSpacing: _cardSpacing,
        children: <Widget>[
          for (final attachment in _visualAttachments)
            _AttachmentThumbnailCard(
              attachment: attachment,
              size: _cardSize,
              onTap: () => _openViewer(attachment),
            ),
        ],
      );
    }

    return AnimatedSize(
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      alignment: Alignment.centerRight,
      child: _isExpanded ? _buildExpandedGrid() : _buildPokerCardStack(),
    );
  }

  /// Poker card stack: layers cards with rotation and offset.
  Widget _buildPokerCardStack() {
    final count = _visualAttachments.length;
    final visibleCount = math.min(count, 3);
    const stackWidth = _cardSize + 16.0;
    const stackHeight = _cardSize + 8.0;

    return Tooltip(
      message: '点击展开共 $count 个附件',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _isExpanded = true),
        child: SizedBox(
          width: stackWidth,
          height: stackHeight,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.bottomRight,
            children: <Widget>[
              // Render from bottom/back layer to top/front layer
              for (var i = visibleCount - 1; i >= 0; i--)
                _buildStackedCard(
                  layerIndex: i,
                  totalVisible: visibleCount,
                  attachment: _visualAttachments[i],
                ),
              // Count badge on top right of the deck
              Positioned(
                top: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: OperitPalette.of(context).ink.withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        OperitIcons.style_outlined,
                        size: 11,
                        color: OperitPalette.of(context).page,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        '$count',
                        style: TextStyle(
                          color: OperitPalette.of(context).page,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStackedCard({
    required int layerIndex,
    required int totalVisible,
    required AttachmentData attachment,
  }) {
    // layerIndex: 0 is front card, 1 is middle, 2 is back card
    final double dx;
    final double dy;
    final double angle;
    final double scale;

    switch (layerIndex) {
      case 2:
        dx = -14.0;
        dy = -4.0;
        angle = -0.07;
        scale = 0.92;
        break;
      case 1:
        dx = -7.0;
        dy = -2.0;
        angle = -0.035;
        scale = 0.96;
        break;
      default:
        dx = 0.0;
        dy = 0.0;
        angle = 0.0;
        scale = 1.0;
        break;
    }

    return Transform.translate(
      offset: Offset(dx, dy),
      child: Transform.rotate(
        angle: angle,
        child: Transform.scale(
          scale: scale,
          child: _AttachmentThumbnailCard(
            attachment: attachment,
            size: _cardSize,
            interactive: false,
            elevation: layerIndex == 0 ? 4.0 : 2.0,
          ),
        ),
      ),
    );
  }

  /// Expanded grid: displays all thumbnails with a collapse toggle.
  Widget _buildExpandedGrid() {
    final palette = OperitPalette.of(context);
    final count = _visualAttachments.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => setState(() => _isExpanded = false),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: palette.surfaceAlt,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: palette.lineSoft),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    OperitIcons.unfold_less_rounded,
                    size: 13,
                    color: palette.ink3,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '收起 ($count)',
                    style: TextStyle(
                      fontSize: 11,
                      color: palette.ink3,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Wrap(
          alignment: WrapAlignment.end,
          spacing: _cardSpacing,
          runSpacing: _cardSpacing,
          children: <Widget>[
            for (final attachment in _visualAttachments)
              _AttachmentThumbnailCard(
                attachment: attachment,
                size: _cardSize,
                onTap: () => _openViewer(attachment),
              ),
          ],
        ),
      ],
    );
  }
}

/// Renders a single attachment thumbnail card with rounded corners, subtle shadow, and preview.
class _AttachmentThumbnailCard extends StatelessWidget {
  const _AttachmentThumbnailCard({
    required this.attachment,
    required this.size,
    this.onTap,
    this.interactive = true,
    this.elevation = 2.0,
  });

  final AttachmentData attachment;
  final double size;
  final VoidCallback? onTap;
  final bool interactive;
  final double elevation;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    final borderRadius = BorderRadius.circular(10);

    final Widget cardBody;
    if (attachment.isImage) {
      cardBody = ChatAttachmentImagePreview(
        attachmentPath: attachment.id,
        fileName: attachment.filename,
        mediaPoolType: attachment.mediaPoolType,
        sourceNodeId: attachment.nodeId,
        fit: BoxFit.cover,
      );
    } else {
      final icon = _getAttachmentIcon(attachment);
      final label = _getAttachmentDisplayLabel(attachment);
      cardBody = Container(
        color: palette.surfaceAlt,
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            Icon(icon, size: 24, color: palette.ink3),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 9.5,
                height: 1.15,
                fontWeight: FontWeight.w500,
                color: palette.ink2,
              ),
            ),
          ],
        ),
      );
    }

    return Tooltip(
      message: attachment.filename,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: palette.surfaceAlt,
          borderRadius: borderRadius,
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: palette.shadow.withValues(
                alpha: elevation > 2 ? 0.28 : 0.16,
              ),
              blurRadius: elevation * 2,
              offset: Offset(0, elevation / 2),
            ),
          ],
          border: Border.all(color: palette.lineSoft, width: 1),
        ),
        child: ClipRRect(
          borderRadius: borderRadius,
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              cardBody,
              if (interactive && onTap != null)
                Material(
                  color: Colors.transparent,
                  child: InkWell(borderRadius: borderRadius, onTap: onTap),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

IconData _getAttachmentIcon(AttachmentData attachment) {
  final mime = attachment.type.toLowerCase();
  final ext = attachment.filename.toLowerCase();
  if (mime.startsWith('image/')) {
    return OperitIcons.image_outlined;
  }
  if (mime.startsWith('audio/')) {
    return OperitIcons.audio_file_outlined;
  }
  if (mime.startsWith('video/')) {
    return OperitIcons.video_file_outlined;
  }
  if (attachment.type == 'text/json' &&
      attachment.filename == 'screen_content.json') {
    return OperitIcons.screenshot_monitor_outlined;
  }
  if (ext.endsWith('.pdf')) {
    return OperitIcons.picture_as_pdf_outlined;
  }
  if (ext.endsWith('.dart') ||
      ext.endsWith('.rs') ||
      ext.endsWith('.py') ||
      ext.endsWith('.js') ||
      ext.endsWith('.ts') ||
      ext.endsWith('.json') ||
      ext.endsWith('.html') ||
      ext.endsWith('.css') ||
      ext.endsWith('.cpp') ||
      ext.endsWith('.c') ||
      ext.endsWith('.h') ||
      ext.endsWith('.java') ||
      ext.endsWith('.kt')) {
    return OperitIcons.code_outlined;
  }
  if (ext.endsWith('.zip') ||
      ext.endsWith('.tar') ||
      ext.endsWith('.gz') ||
      ext.endsWith('.7z') ||
      ext.endsWith('.rar')) {
    return OperitIcons.folder_zip_outlined;
  }
  if (ext.endsWith('.txt') || ext.endsWith('.md')) {
    return OperitIcons.article_outlined;
  }
  return OperitIcons.description_outlined;
}

String _getAttachmentDisplayLabel(AttachmentData attachment) {
  if (attachment.type == 'text/json' &&
      attachment.filename == 'screen_content.json') {
    return 'Screen';
  }
  return attachment.filename;
}

/// Supplementary prompt context is message metadata, separate from attachments.
/// Renders a quiet whisper trigger and opens a structured tabbed bottom sheet.
class ChatMessageContextMetadata extends StatelessWidget {
  const ChatMessageContextMetadata({
    super.key,
    required this.attachments,
    required this.enableDialogs,
  });

  final List<AttachmentData> attachments;
  final bool enableDialogs;

  @override
  Widget build(BuildContext context) {
    final contexts = attachments
        .where((attachment) => attachment.isInlineContext)
        .toList();
    if (contexts.isEmpty) return const SizedBox.shrink();
    final palette = OperitPalette.of(context);
    final label = contexts.length == 1
        ? '补充上下文'
        : '附 ${contexts.length} 项上下文';
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: enableDialogs ? () => _showDetails(context, contexts) : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                OperitIcons.attach_file_rounded,
                size: 11.5,
                color: palette.ink3.withValues(alpha: 0.85),
              ),
              const SizedBox(width: 3),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  height: 1.2,
                  fontWeight: FontWeight.w400,
                  color: palette.ink3,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showDetails(BuildContext context, List<AttachmentData> contexts) {
    showOperitSheet<void>(
      context: context,
      builder: (sheetContext) => _SupplementaryContextSheet(contexts: contexts),
    );
  }
}

class _SupplementaryContextSheet extends StatefulWidget {
  const _SupplementaryContextSheet({required this.contexts});

  final List<AttachmentData> contexts;

  @override
  State<_SupplementaryContextSheet> createState() =>
      _SupplementaryContextSheetState();
}

class _SupplementaryContextSheetState
    extends State<_SupplementaryContextSheet> {
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    final palette = OperitPalette.of(context);
    final current =
        widget.contexts[_selectedIndex.clamp(0, widget.contexts.length - 1)];
    final allContent = widget.contexts.length == 1
        ? widget.contexts.single.content
        : widget.contexts
              .map((entry) => '${_contextLabel(entry)}\n${entry.content}')
              .join('\n\n');

    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 560,
          maxHeight: MediaQuery.sizeOf(context).height * 0.78,
        ),
        child: Material(
          color: palette.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          clipBehavior: Clip.antiAlias,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Center(
                    child: Container(
                      width: 34,
                      height: 3.5,
                      decoration: BoxDecoration(
                        color: palette.line,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              '补充上下文',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: palette.ink,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '随该条消息附带的 ${widget.contexts.length} 项上下文',
                              style: TextStyle(
                                fontSize: 12,
                                color: palette.ink3,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: Icon(
                          Icons.close,
                          size: 18,
                          color: palette.ink3,
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                  if (widget.contexts.length > 1) ...<Widget>[
                    const SizedBox(height: 8),
                    Container(
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(
                            color: palette.line.withValues(alpha: 0.65),
                            width: 0.8,
                          ),
                        ),
                      ),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: <Widget>[
                            for (
                              var i = 0;
                              i < widget.contexts.length;
                              i++
                            ) ...<Widget>[
                              if (i > 0) const SizedBox(width: 18),
                              GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () =>
                                    setState(() => _selectedIndex = i),
                                child: Container(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  decoration: BoxDecoration(
                                    border: Border(
                                      bottom: BorderSide(
                                        color: i == _selectedIndex
                                            ? palette.ink
                                            : Colors.transparent,
                                        width: 1.8,
                                      ),
                                    ),
                                  ),
                                  child: Text(
                                    _contextLabel(widget.contexts[i]),
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: i == _selectedIndex
                                          ? FontWeight.w600
                                          : FontWeight.w500,
                                      color: i == _selectedIndex
                                          ? palette.ink
                                          : palette.ink3,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: palette.surfaceAlt,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: SingleChildScrollView(
                        child: SelectableText(
                          current.content,
                          style: TextStyle(
                            fontSize: 13.5,
                            height: 1.68,
                            color: palette.ink,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: <Widget>[
                      TextButton.icon(
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: allContent));
                          ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                            const SnackBar(content: Text('已复制补充上下文')),
                          );
                        },
                        icon: Icon(
                          Icons.copy_outlined,
                          size: 14,
                          color: palette.ink2,
                        ),
                        label: const Text('复制全部'),
                        style: TextButton.styleFrom(
                          backgroundColor: palette.surfaceAlt,
                          foregroundColor: palette.ink2,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          shape: const StadiumBorder(),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: () => Navigator.of(context).pop(),
                        style: FilledButton.styleFrom(
                          backgroundColor: palette.ink,
                          foregroundColor: palette.surface,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 8,
                          ),
                          shape: const StadiumBorder(),
                        ),
                        child: const Text('完成'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

String _contextLabel(AttachmentData attachment) {
  if (attachment.id.startsWith('message_insert_extra_bundle_')) return '附加信息';
  if (attachment.id.startsWith('workspace_mention:')) {
    return '@${attachment.filename}';
  }
  if (attachment.id.startsWith('pasted_text')) return '粘贴文本';
  if (attachment.id.startsWith('screen_ocr_') ||
      attachment.filename == 'screen_content.json') {
    return '屏幕内容';
  }
  if (attachment.id.startsWith('notifications_')) return '当前通知';
  if (attachment.id.startsWith('location_')) return '当前位置';
  return attachment.filename;
}
