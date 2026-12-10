import 'package:material_ui/material_ui.dart';

import '../../logic/state/app_pages.dart';
import '../../logic/state/app_scope.dart';
import '../../shared/actions.dart';
import '../../shared/layout.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/theme/tokens.dart';
import '../../shared/widgets/basics.dart';
import '../../shared/widgets/brand_bar.dart';
import '../../shared/widgets/vault_seal.dart';
import 'first_run_intro.dart';
import 'set_up_form.dart';

/// First run, around the form that sets the passphrase: one column on
/// phones, and on wide windows an introduction beside the form in a card.
/// Restoring a backup instead is offered under the form.
class FirstRunScreen extends StatefulWidget {
  const FirstRunScreen({super.key});

  @override
  State<FirstRunScreen> createState() => _FirstRunScreenState();
}

class _FirstRunScreenState extends State<FirstRunScreen> {
  /// Keeps what was typed when the window crosses into the wide layout.
  final _form = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final form = SetUpForm(key: _form);
    if (context.windowSize == WindowSize.expanded) return _Wide(form: form);
    final theme = context.theme;
    return ListView(
      children: [
        ResponsiveBody(
          maxWidth: 480,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: Space.lg),
              const BrandBar(),
              const SizedBox(height: Space.xl),
              Center(child: VaultSeal(color: theme.ring, size: 112)),
              const SizedBox(height: Space.xl),
              const FirstRunHeading(center: true),
              const SizedBox(height: Space.xl),
              form,
              const SizedBox(height: Space.lg),
              const _RestoreLink(),
              const SizedBox(height: Space.xl),
            ],
          ),
        ),
      ],
    );
  }
}

/// Wide windows: the introduction and its facts on the left, the form in a
/// card on the right.
class _Wide extends StatelessWidget {
  const _Wide({required this.form});

  final Widget form;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final material = Theme.of(context);
    final card = Panel(
      padding: const EdgeInsets.all(Space.xl),
      child: Theme(
        // Fields stand out from the card they sit on.
        data: material.copyWith(
          inputDecorationTheme: material.inputDecorationTheme.copyWith(
            fillColor: theme.surface2,
          ),
        ),
        child: form,
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: const EdgeInsets.symmetric(
          horizontal: Space.xxl * 2,
          vertical: Space.xl,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: constraints.maxHeight - Space.xl * 2,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const BrandBar(),
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1120),
                  child: Row(
                    spacing: Space.xxl * 2,
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 480),
                            child: const FirstRunIntroduction(),
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 460,
                        child: Column(
                          spacing: Space.lg,
                          children: [card, const _RestoreLink()],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: Space.xl),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Have a backup file?" and the way to restore one instead.
class _RestoreLink extends StatelessWidget {
  const _RestoreLink();

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Text('Have a backup file?', style: context.theme.secondary),
      TextButton.icon(
        icon: Icon(AppActions.restoreBackup.icon.data),
        label: Text(AppActions.restoreBackup.label),
        onPressed: () =>
            AppScope.shellOf(context).open(const AppPage.restore()),
      ),
    ],
  );
}
