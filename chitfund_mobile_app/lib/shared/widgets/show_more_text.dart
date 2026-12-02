import 'dart:convert';
import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';

/// Direct port of frontend/src/components/ShowMoreText.jsx
class ShowMoreText extends StatefulWidget {
  final dynamic text;
  final int maxChars;
  final TextStyle? style;

  const ShowMoreText({
    super.key,
    required this.text,
    this.maxChars = 75,
    this.style,
  });

  @override
  State<ShowMoreText> createState() => _ShowMoreTextState();
}

class _ShowMoreTextState extends State<ShowMoreText> {
  bool _expanded = false;

  String _resolveString(dynamic raw) {
    if (raw == null) return '';
    if (raw is String) return raw;
    if (raw is Map && raw['type'] == 'Buffer' && raw['data'] is List) {
      try {
        final bytes = (raw['data'] as List).map((e) => (e as num).toInt()).toList();
        return utf8.decode(bytes);
      } catch (_) {}
    }
    if (raw is List) {
      return raw.map((e) => e.toString()).join(', ');
    }
    return raw.toString();
  }

  @override
  Widget build(BuildContext context) {
    final fullText = _resolveString(widget.text);
    if (fullText.length <= widget.maxChars) {
      return Text(
        fullText,
        style: widget.style ?? TextStyle(fontSize: 12, color: context.textBody),
      );
    }

    final displayed = _expanded ? fullText : '${fullText.substring(0, widget.maxChars)}...';
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          displayed,
          style: widget.style ?? TextStyle(fontSize: 12, color: context.textBody),
        ),
        const SizedBox(width: 4),
        GestureDetector(
          onTap: () => setState(() => _expanded = !_expanded),
          child: Text(
            _expanded ? 'Show less' : 'Show more',
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: AppColors.blue500,
            ),
          ),
        ),
      ],
    );
  }
}
