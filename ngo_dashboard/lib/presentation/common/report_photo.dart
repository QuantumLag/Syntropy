import 'package:flutter/material.dart';
import 'package:syntropy/core/theme/app_colors.dart';

/// A photo sent in with a report. Tap to see it full size.
class ReportPhoto extends StatefulWidget {
  final String url;
  final double? height; // null fills the parent
  const ReportPhoto(this.url, {super.key, this.height = 200});

  @override
  State<ReportPhoto> createState() => _ReportPhotoState();
}

class _ReportPhotoState extends State<ReportPhoto> {
  // The signed link changes on every refresh; the picture doesn't, so load it once.
  late String _url = widget.url;

  @override
  void didUpdateWidget(ReportPhoto old) {
    super.didUpdateWidget(old);
    if (Uri.parse(widget.url).path != Uri.parse(_url).path) _url = widget.url;
  }

  void _open() => showDialog(
    context: context,
    builder: (context) => Dialog(
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          InteractiveViewer(child: Image.network(_url, fit: BoxFit.contain)),
          Positioned(
            top: 8,
            right: 8,
            child: IconButton.filledTonal(
              tooltip: "Close",
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.close),
            ),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(10),
    child: SizedBox(
      height: widget.height,
      width: double.infinity,
      child: Material(
        color: AppColors.textMuted.withValues(alpha: 0.12),
        child: InkWell(
          onTap: _open,
          child: Image.network(
            _url,
            fit: BoxFit.cover,
            semanticLabel: "Photo sent with this report",
            errorBuilder: (_, _, _) => const Center(child: Text("The photo couldn't be loaded")),
          ),
        ),
      ),
    ),
  );
}
