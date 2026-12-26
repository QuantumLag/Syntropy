import 'package:flutter/material.dart';
import 'package:syntropy/core/services/api_service.dart';
import 'package:syntropy/core/services/session.dart';
import 'package:syntropy/core/theme/app_colors.dart';
import 'package:syntropy/core/theme/app_text_styles.dart';
import 'package:syntropy/presentation/common/ui.dart';

/// Strip along the top of the app: whose data this is, and the switch to the demo and back.
class DataBar extends StatefulWidget {
  final String organisation;
  final bool demoAvailable;

  /// Whether this is the topmost thing on the screen, under the phone's status bar.
  final bool topInset;
  const DataBar({
    super.key,
    required this.organisation,
    this.demoAvailable = true,
    this.topInset = true,
  });

  @override
  State<DataBar> createState() => _DataBarState();
}

class _DataBarState extends State<DataBar> {
  bool _busy = false;

  Future<void> _switch(bool demo) async {
    setState(() => _busy = true);
    try {
      demo ? await ApiService.openDemo() : await Session.instance.leaveDemo();
    } catch (e) {
      if (mounted) showToast(context, "$e", error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final demo = Session.instance.isDemo;
    // Inside the volunteer app the strip is only as wide as a phone.
    final narrow = !widget.topInset || MediaQuery.sizeOf(context).width < 760;
    return Material(
      color: demo
          ? Color.alphaBlend(AppColors.accentAmber.withAlpha(36), AppColors.backgroundSecondary)
          : AppColors.backgroundSecondary,
      shape: const Border(bottom: BorderSide(color: AppColors.borderSubtle)),
      child: SafeArea(
        top: widget.topInset,
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  demo
                      ? (narrow
                            ? "Sample data"
                            : "You're in the demo. Everything here is sample data.")
                      : (widget.organisation.isEmpty ? "Syntropy" : widget.organisation),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.title,
                ),
              ),
              if (demo || widget.demoAvailable) ...[
                const SizedBox(width: 12),
                DataToggle(demo: demo, onChanged: _busy ? null : _switch),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class DataToggle extends StatelessWidget {
  final bool demo;
  final ValueChanged<bool>? onChanged;
  const DataToggle({super.key, required this.demo, required this.onChanged});

  @override
  Widget build(BuildContext context) => SegmentedButton<bool>(
    showSelectedIcon: false,
    style: const ButtonStyle(
      visualDensity: VisualDensity.compact,
      tapTargetSize: MaterialTapTargetSize.padded,
    ),
    segments: const [
      ButtonSegment(value: false, label: Text("Real data")),
      ButtonSegment(value: true, label: Text("Demo")),
    ],
    selected: {demo},
    onSelectionChanged: onChanged == null ? null : (s) => onChanged!(s.first),
  );
}
