// ignore_for_file: file_names

import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter/material.dart';

import '../../../../../core/host/FileSaveService.dart';
import '../../../../../core/host/FileShareService.dart';
import '../../../../common/components/OperitDialog.dart';
import 'ChatShareImageGenerator.dart';

import 'package:operit2/ui/common/icons/operit_icons.dart';

/// Full-height bottom sheet previewing the rendered share image.
class ChatShareImagePreviewDialog extends StatefulWidget {
  const ChatShareImagePreviewDialog({
    super.key,
    required this.image,
    required this.onDismiss,
  });

  final ChatShareImage image;
  final VoidCallback onDismiss;

  @override
  State<ChatShareImagePreviewDialog> createState() =>
      _ChatShareImagePreviewDialogState();
}

class _ChatShareImagePreviewDialogState
    extends State<ChatShareImagePreviewDialog> {
  bool _busy = false;
  late final String _fileName =
      'operit_share_${DateTime.now().millisecondsSinceEpoch}.png';

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final previewHeight = MediaQuery.sizeOf(context).height * 0.58;
    return OperitSheetSurface(
      title: '长图预览',
      maxHeightFactor: 0.96,
      showCloseButton: false,
      titleActions: <Widget>[
        IconButton(
          tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
          onPressed: widget.onDismiss,
          icon: const Icon(OperitIcons.close_rounded),
        ),
      ],
      footer: Row(
        children: <Widget>[
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _busy ? null : _saveImage,
              icon: const Icon(OperitIcons.download_rounded, size: 18),
              label: const Text('保存到文件'),
              style: OutlinedButton.styleFrom(
                foregroundColor: colorScheme.onSurface,
                side: BorderSide(
                  color: colorScheme.outlineVariant.withValues(alpha: 0.7),
                ),
                minimumSize: const Size(0, 48),
                shape: const StadiumBorder(),
                textStyle: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Builder(
              builder: (buttonContext) => FilledButton.icon(
                onPressed: _busy ? null : () => _shareImage(buttonContext),
                icon: const Icon(OperitIcons.share_outlined, size: 18),
                label: const Text('分享图片'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  shape: const StadiumBorder(),
                  textStyle: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 2, 18, 6),
        child: SizedBox(
          height: previewHeight,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerHighest.withValues(
                alpha: 0.45,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: InteractiveViewer(
                minScale: 0.4,
                maxScale: 5,
                child: Center(child: Image.memory(widget.image.bytes)),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _saveImage() => _runAction('保存失败', () async {
    final path = await FileSaveService.saveBytes(
      bytes: widget.image.bytes,
      name: _fileName,
      mimeType: 'image/png',
      acceptedTypeGroups: const <XTypeGroup>[
        XTypeGroup(
          label: 'PNG 图片',
          extensions: <String>['png'],
          mimeTypes: <String>['image/png'],
          uniformTypeIdentifiers: <String>['public.png'],
        ),
      ],
    );
    if (path != null && mounted) {
      _showMessage('图片已保存');
    }
  });

  Future<void> _shareImage(BuildContext buttonContext) async {
    final box = buttonContext.findRenderObject()! as RenderBox;
    final origin = box.localToGlobal(Offset.zero) & box.size;
    await _runAction(
      '分享失败',
      () => FileShareService.shareBytes(
        bytes: widget.image.bytes,
        name: _fileName,
        mimeType: 'image/png',
        sharePositionOrigin: origin,
      ),
    );
  }

  Future<void> _runAction(
    String errorLabel,
    Future<void> Function() action,
  ) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (error) {
      if (mounted) _showMessage('$errorLabel：$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}
