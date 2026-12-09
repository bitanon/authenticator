import 'package:material_ui/material_ui.dart';

import 'theme.dart';
import 'widgets.dart';

/// Shows a styled bottom sheet with a grabber, an optional [title] and the
/// built body. The sheet follows theme changes while it is open.
Future<T?> showAppSheet<T>({
  required BuildContext context,
  String? title,
  required WidgetBuilder builder,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0x8C000000),
    builder: (ctx) => _SheetBody(title: title, child: builder(ctx)),
  );
}

class _SheetBody extends StatelessWidget {
  final String? title;
  final Widget child;

  const _SheetBody({this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: theme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border(
            top: BorderSide(color: theme.border),
            left: BorderSide(color: theme.border),
            right: BorderSide(color: theme.border),
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x80000000),
              blurRadius: 60,
              offset: Offset(0, -20),
            ),
          ],
        ),
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 34),
        child: SafeArea(
          top: false,
          minimum: EdgeInsets.only(bottom: navigationInset(context)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 5,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: theme.borderHi,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              if (title case final title?) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Text(
                    title,
                    style: theme.ui(size: 19, weight: FontWeight.w700),
                  ),
                ),
                const SizedBox(height: 14),
              ],
              Flexible(
                child: Material(type: MaterialType.transparency, child: child),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Asks a yes/no question. Resolves true only when [action] is chosen.
Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(action),
        ),
      ],
    ),
  );
  return confirmed == true;
}

/// Runs [action] and reports the outcome with a toast: [done] when it
/// completes, if given, or [failed] when it throws. Returns whether it
/// completed.
Future<bool> runAction(
  BuildContext context,
  Future<void> Function() action, {
  String? done,
  required String failed,
}) async {
  try {
    await action();
  } catch (_) {
    if (context.mounted) showAppToast(context, failed);
    return false;
  }
  if (done != null && context.mounted) showAppToast(context, done);
  return true;
}

OverlayEntry? _activeToast;

/// Shows a centered pill toast near the bottom of the screen.
void showAppToast(BuildContext context, String message) {
  final overlay = Overlay.of(context, rootOverlay: true);
  _activeToast?.remove();
  late OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _Toast(
      message: message,
      onDismissed: () {
        if (_activeToast == entry) _activeToast = null;
        entry.remove();
      },
    ),
  );
  _activeToast = entry;
  overlay.insert(entry);
}

class _Toast extends StatefulWidget {
  final String message;
  final VoidCallback onDismissed;

  const _Toast({required this.message, required this.onDismissed});

  @override
  State<_Toast> createState() => _ToastState();
}

class _ToastState extends State<_Toast> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 300),
  );

  @override
  void initState() {
    super.initState();
    _c.forward();
    Future.delayed(const Duration(milliseconds: 1600), () async {
      if (!mounted) return;
      await _c.reverse();
      widget.onDismissed();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final curve = CurvedAnimation(
      parent: _c,
      curve: const Cubic(0.32, 0.72, 0, 1),
    );
    return Positioned(
      left: 0,
      right: 0,
      bottom: 96,
      child: IgnorePointer(
        child: Center(
          child: AnimatedBuilder(
            animation: curve,
            builder: (context, child) => Opacity(
              opacity: curve.value,
              child: Transform.translate(
                offset: Offset(0, 16 * (1 - curve.value)),
                child: Transform.scale(
                  scale: 0.96 + 0.04 * curve.value,
                  child: child,
                ),
              ),
            ),
            child: Material(
              type: MaterialType.transparency,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 11,
                ),
                decoration: BoxDecoration(
                  color: theme.dark
                      ? const Color(0xFF1C1F27).withValues(alpha: 0.92)
                      : Colors.white.withValues(alpha: 0.96),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: theme.borderHi),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x66000000),
                      blurRadius: 30,
                      offset: Offset(0, 10),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.check_rounded, size: 18, color: theme.accent),
                    const SizedBox(width: 10),
                    Text(widget.message, style: theme.label),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
