import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/network/dio_client.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/device_actions.dart';
import 'customer_avatar.dart';

/// Shared mobile/desktop photo uploader that compresses images client-side,
/// uploads them via `POST /upload/photo` to Cloudinary, and emits the CDN URL.
class PhotoPickerField extends StatefulWidget {
  final String? photoUrl;
  final String name;
  final String? gender;
  final String label;
  final bool compact;
  final ValueChanged<String?> onPhotoChanged;
  final ValueChanged<String?>? onGenderChanged;
  final ValueChanged<bool>? onUploadingChanged;
  final ValueChanged<String>? onError;

  const PhotoPickerField({
    super.key,
    required this.photoUrl,
    required this.name,
    required this.onPhotoChanged,
    this.gender,
    this.label = 'Photo',
    this.compact = false,
    this.onGenderChanged,
    this.onUploadingChanged,
    this.onError,
  });

  @override
  State<PhotoPickerField> createState() => _PhotoPickerFieldState();
}

class _PhotoPickerFieldState extends State<PhotoPickerField> {
  bool _uploading = false;
  double? _progress;
  String _errorText = '';

  Future<void> _pickAndUpload(ImageSource source) async {
    if (_uploading) return;
    final picked = await DeviceActions.pickAndCompressImage(
      context,
      source,
      onError: (msg) {
        if (!mounted) return;
        setState(() => _errorText = msg);
        widget.onError?.call(msg);
      },
    );
    if (picked == null || !mounted) return;

    setState(() {
      _uploading = true;
      _progress = 0;
      _errorText = '';
    });
    widget.onUploadingChanged?.call(true);

    try {
      final uploadedUrl = await DeviceActions.uploadPhotoMultipart(
        dio: DioClient.instance,
        endpoint: '/upload/photo',
        photo: picked,
        onProgress: (p) {
          if (mounted) setState(() => _progress = p);
        },
      );
      if (!mounted) return;
      if (uploadedUrl == null || uploadedUrl.trim().isEmpty) {
        const msg = 'Upload succeeded but no URL was returned.';
        setState(() => _errorText = msg);
        widget.onError?.call(msg);
        return;
      }
      widget.onPhotoChanged(uploadedUrl.trim());
    } catch (e) {
      if (!mounted) return;
      final msg = e.toString().replaceFirst('Exception: ', '').trim();
      final readable = msg.isNotEmpty ? msg : 'Failed to upload image.';
      setState(() => _errorText = readable);
      widget.onError?.call(readable);
    } finally {
      if (mounted) {
        setState(() {
          _uploading = false;
          _progress = null;
        });
        widget.onUploadingChanged?.call(false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasPhoto = (widget.photoUrl ?? '').trim().isNotEmpty;
    final normGender = (widget.gender ?? '').trim().toUpperCase();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: EdgeInsets.all(widget.compact ? 8 : 10),
          decoration: BoxDecoration(
            color: context.isDark
                ? Colors.white.withOpacity(0.03)
                : AppColors.lightWell,
            borderRadius: BorderRadius.circular(widget.compact ? 12 : 16),
            border: Border.all(color: context.cardBorder),
          ),
          child: Row(
            children: [
              Stack(
                alignment: Alignment.center,
                children: [
                  CustomerAvatar(
                    photoUrl: widget.photoUrl,
                    name: widget.name.trim().isEmpty ? 'Photo' : widget.name.trim(),
                    gender: widget.gender,
                    size: widget.compact ? 42 : 52,
                    borderRadius: widget.compact ? 12 : 15,
                  ),
                  if (_uploading)
                    Container(
                      width: widget.compact ? 42 : 52,
                      height: widget.compact ? 42 : 52,
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(widget.compact ? 12 : 15),
                      ),
                      child: Center(
                        child: SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            value: (_progress != null && _progress! > 0 && _progress! < 1)
                                ? _progress
                                : null,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _uploading ? 'Uploading to cloud storage...' : widget.label,
                      style: TextStyle(
                        fontSize: widget.compact ? 11 : 12,
                        fontWeight: FontWeight.w700,
                        color: context.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _uploading ? null : () => _pickAndUpload(ImageSource.camera),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          icon: const Icon(LucideIcons.camera, size: 13),
                          label: const Text('Camera', style: TextStyle(fontSize: 11)),
                        ),
                        OutlinedButton.icon(
                          onPressed: _uploading ? null : () => _pickAndUpload(ImageSource.gallery),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          icon: const Icon(LucideIcons.image, size: 13),
                          label: const Text('Gallery', style: TextStyle(fontSize: 11)),
                        ),
                        if (hasPhoto && !_uploading)
                          TextButton.icon(
                            onPressed: () {
                              setState(() => _errorText = '');
                              widget.onPhotoChanged(null);
                            },
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            icon: const Icon(LucideIcons.trash2, size: 13, color: AppColors.rose600),
                            label: const Text(
                              'Remove',
                              style: TextStyle(fontSize: 11, color: AppColors.rose600),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (_errorText.isNotEmpty) ...[
          const SizedBox(height: 5),
          Text(
            _errorText,
            style: const TextStyle(
              color: AppColors.rose600,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
        if (widget.onGenderChanged != null) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Gender:',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: context.textSecondary,
                ),
              ),
              for (final opt in const [
                ('MALE', 'Male'),
                ('FEMALE', 'Female'),
                ('OTHER', 'Other'),
              ])
                ChoiceChip(
                  label: Text(opt.$2, style: const TextStyle(fontSize: 11)),
                  selected: normGender == opt.$1,
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  onSelected: (_) {
                    final next = normGender == opt.$1 ? null : opt.$1;
                    widget.onGenderChanged?.call(next);
                  },
                ),
            ],
          ),
        ],
      ],
    );
  }
}
