import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';

/// Unified reusable avatar across lists, cards, headers, details & receipts:
/// - Renders remote HTTPS images via `CachedNetworkImage` with shimmer/placeholder + fallback
/// - Renders compressed `data:image` base64 photos safely
/// - Supports optional tap-to-zoom full-screen lightbox (`InteractiveViewer` pinch/pan)
/// - Falls back to a gently animated Male, Female, or Neutral illustrated avatar (never broken-image icon)
class CustomerAvatar extends StatefulWidget {
  final String? photoUrl;
  final String? name;
  final String? gender; // 'MALE' | 'FEMALE' | null (neutral)
  final double size;
  final double? borderRadius; // null = circular
  final bool enableZoom;
  final bool animateFallback;
  final Color? accentColor;

  const CustomerAvatar({
    super.key,
    this.photoUrl,
    this.name,
    this.gender,
    this.size = 44,
    this.borderRadius,
    this.enableZoom = true,
    this.animateFallback = true,
    this.accentColor,
  });

  @override
  State<CustomerAvatar> createState() => _CustomerAvatarState();
}

class _CustomerAvatarState extends State<CustomerAvatar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animCtrl;
  Uint8List? _cachedBytes;
  String? _lastDataUri;

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    );
    if (widget.animateFallback && !_hasValidPhoto) {
      _animCtrl.repeat(reverse: true);
    }
    _decodeIfNeeded();
  }

  @override
  void didUpdateWidget(covariant CustomerAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.photoUrl != widget.photoUrl) {
      _decodeIfNeeded();
      if (widget.animateFallback && !_hasValidPhoto) {
        if (!_animCtrl.isAnimating) _animCtrl.repeat(reverse: true);
      } else {
        _animCtrl.stop();
      }
    }
  }

  @override
  void dispose() {
    _animCtrl.dispose();
    super.dispose();
  }

  String get _cleanUrl => (widget.photoUrl ?? '').trim();

  bool get _isDataUri => _cleanUrl.startsWith('data:image') && _cleanUrl.contains(',');

  bool get _isNetworkUrl =>
      _cleanUrl.startsWith('https://') || _cleanUrl.startsWith('http://');

  bool get _hasValidPhoto => (_isDataUri && _cachedBytes != null) || _isNetworkUrl;

  void _decodeIfNeeded() {
    if (_cleanUrl == _lastDataUri) return;
    _lastDataUri = _cleanUrl;
    _cachedBytes = null;
    if (_isDataUri) {
      try {
        final rawB64 = _cleanUrl.split(',').last;
        if (rawB64.isNotEmpty) {
          _cachedBytes = base64Decode(rawB64);
        }
      } catch (_) {
        _cachedBytes = null;
      }
    }
  }

  void _openZoomDialog(BuildContext context) {
    if (!widget.enableZoom || !_hasValidPhoto) return;
    showDialog<void>(
      context: context,
      barrierColor: Colors.black87,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        child: Stack(
          alignment: Alignment.center,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.xl),
              child: Container(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(ctx).size.height * 0.78,
                  maxWidth: MediaQuery.of(ctx).size.width * 0.94,
                ),
                color: Colors.black,
                child: InteractiveViewer(
                  minScale: 1.0,
                  maxScale: 4.0,
                  child: _buildRawPhotoImage(BoxFit.contain),
                ),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: Material(
                color: Colors.black54,
                shape: const CircleBorder(),
                child: IconButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  icon: const Icon(LucideIcons.x, color: Colors.white, size: 20),
                  tooltip: 'Close',
                ),
              ),
            ),
            if ((widget.name ?? '').trim().isNotEmpty)
              Positioned(
                bottom: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Text(
                    widget.name!.trim(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildRawPhotoImage(BoxFit fit) {
    if (_isDataUri && _cachedBytes != null) {
      return Image.memory(
        _cachedBytes!,
        fit: fit,
        errorBuilder: (_, __, ___) => _buildAnimatedFallback(),
      );
    }
    if (_isNetworkUrl) {
      return CachedNetworkImage(
        imageUrl: _cleanUrl,
        fit: fit,
        placeholder: (_, __) => Container(
          color: (widget.accentColor ?? AppColors.indigo500).withOpacity(0.12),
          child: const Center(
            child: SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 1.8),
            ),
          ),
        ),
        errorWidget: (_, __, ___) => _buildAnimatedFallback(),
      );
    }
    return _buildAnimatedFallback();
  }

  Widget _buildAnimatedFallback() {
    final g = (widget.gender ?? '').trim().toUpperCase();
    final isMale = g == 'MALE' || g == 'M';
    final isFemale = g == 'FEMALE' || g == 'F';
    final Color primaryColor = isFemale
        ? const Color(0xFFEC4899)
        : (isMale ? AppColors.blue600 : (widget.accentColor ?? AppColors.indigo500));

    return AnimatedBuilder(
      animation: _animCtrl,
      builder: (context, child) {
        final wave = widget.animateFallback
            ? math.sin(_animCtrl.value * math.pi)
            : 0.0;
        final scale = 0.96 + (wave * 0.06);
        final floatDy = -1.2 * wave;
        return Container(
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                primaryColor.withOpacity(0.16),
                primaryColor.withOpacity(0.06),
              ],
            ),
          ),
          alignment: Alignment.center,
          child: Transform.translate(
            offset: Offset(0, floatDy),
            child: Transform.scale(
              scale: scale,
              child: CustomPaint(
                size: Size(widget.size * 0.72, widget.size * 0.72),
                painter: _IllustratedAvatarPainter(
                  isMale: isMale,
                  isFemale: isFemale,
                  color: primaryColor,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final radius = widget.borderRadius != null
        ? BorderRadius.circular(widget.borderRadius!)
        : BorderRadius.circular(widget.size / 2);

    final avatarBody = Container(
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(
        borderRadius: radius,
        border: Border.all(
          color: (widget.accentColor ?? AppColors.indigo500).withOpacity(0.24),
          width: 1.5,
        ),
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: _hasValidPhoto
            ? _buildRawPhotoImage(BoxFit.cover)
            : _buildAnimatedFallback(),
      ),
    );

    if (widget.enableZoom && _hasValidPhoto) {
      return Semantics(
        button: true,
        label: 'View photo of ${widget.name ?? 'person'}',
        child: InkWell(
          onTap: () => _openZoomDialog(context),
          borderRadius: radius,
          child: avatarBody,
        ),
      );
    }

    return avatarBody;
  }
}

class _IllustratedAvatarPainter extends CustomPainter {
  final bool isMale;
  final bool isFemale;
  final Color color;

  const _IllustratedAvatarPainter({
    required this.isMale,
    required this.isFemale,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final fill = Paint()
      ..color = color.withOpacity(0.85)
      ..style = PaintingStyle.fill;
    final accent = Paint()
      ..color = color.withOpacity(0.55)
      ..style = PaintingStyle.fill;

    // Head
    final headCenter = Offset(w * 0.5, h * 0.34);
    final headR = w * 0.21;
    if (isFemale) {
      // Soft hair bun/frame silhouette behind head for female avatar
      final hairPath = Path()
        ..addOval(Rect.fromCircle(center: Offset(w * 0.5, h * 0.32), radius: headR * 1.28))
        ..addRRect(RRect.fromRectAndRadius(
          Rect.fromLTWH(w * 0.26, h * 0.28, w * 0.48, h * 0.34),
          Radius.circular(w * 0.14),
        ));
      canvas.drawPath(hairPath, accent);
    } else if (isMale) {
      // Subtle short-hair top arc for male avatar
      final capRect = Rect.fromCircle(center: Offset(w * 0.5, h * 0.30), radius: headR * 1.12);
      canvas.drawArc(capRect, math.pi * 1.05, math.pi * 0.9, true, accent);
    }

    canvas.drawCircle(headCenter, headR, fill);

    // Shoulders torso arc
    final shoulderPath = Path()
      ..moveTo(w * 0.16, h * 0.92)
      ..quadraticBezierTo(w * 0.18, h * 0.60, w * 0.5, h * 0.60)
      ..quadraticBezierTo(w * 0.82, h * 0.60, w * 0.84, h * 0.92)
      ..close();
    canvas.drawPath(shoulderPath, fill);
  }

  @override
  bool shouldRepaint(covariant _IllustratedAvatarPainter old) =>
      old.isMale != isMale || old.isFemale != isFemale || old.color != color;
}
