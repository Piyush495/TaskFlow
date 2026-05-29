part of '../home_screen.dart';

class _LockedPaywall extends StatefulWidget {
  final SubscriptionState state;
  final Future<void> Function(SubscriptionPlan) onChoose;

  const _LockedPaywall({required this.state, required this.onChoose});

  @override
  State<_LockedPaywall> createState() => _LockedPaywallState();
}

class _LockedPaywallState extends State<_LockedPaywall> {
  SubscriptionPlan _selected = SubscriptionPlan.yearly;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? palette.subtleSurface : const Color(0xFFE5E7EB);
    return PopScope(
      canPop: false,
      child: Stack(
        children: [
          Positioned.fill(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
              child: Container(color: Colors.black.withValues(alpha: 0.55)),
            ),
          ),
          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Material(
                  color: cardBg,
                  elevation: 12,
                  borderRadius: BorderRadius.circular(20),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 24, 24, 22),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: const Color(0xFF6366F1)
                                    .withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                Icons.lock_outline,
                                color: Color(0xFF6366F1),
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Your free trial has ended',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: palette.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Choose a plan to keep using TaskFlow. '
                          'Your tasks are safe — they will be available the moment your payment is confirmed.',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 13,
                            color: palette.textMuted,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 18),
                        IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                child: _PlanCard(
                                  title: 'Monthly',
                                  price: '\$4.99',
                                  period: '/month',
                                  description: 'Billed once a month.',
                                  selected:
                                      _selected == SubscriptionPlan.monthly,
                                  onSelect: () => setState(
                                    () => _selected = SubscriptionPlan.monthly,
                                  ),
                                  features: const [
                                    'Unlimited tasks',
                                    'Smart deadline reminders',
                                    'Sticky-note pinning',
                                    'Cancel anytime',
                                  ],
                                  ctaLabel: 'Choose Pro Plan',
                                  onChoose: () =>
                                      widget.onChoose(SubscriptionPlan.monthly),
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: _PlanCard(
                                  title: 'Yearly',
                                  price: '\$49.99',
                                  period: '/year',
                                  description: 'Equivalent to \$4.17/month.',
                                  badge: 'BEST VALUE',
                                  selected:
                                      _selected == SubscriptionPlan.yearly,
                                  onSelect: () => setState(
                                    () => _selected = SubscriptionPlan.yearly,
                                  ),
                                  features: const [
                                    'Everything in Monthly',
                                    'Save \$9.89 a year',
                                    'Priority support',
                                    'Early access to new features',
                                  ],
                                  ctaLabel: 'Choose Max Plan',
                                  onChoose: () =>
                                      widget.onChoose(SubscriptionPlan.yearly),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'Secure checkout via Stripe. The app will unlock automatically once payment is confirmed.',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 11,
                            color: palette.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _UpgradeDialog extends StatefulWidget {
  final SubscriptionState state;

  const _UpgradeDialog({required this.state});

  @override
  State<_UpgradeDialog> createState() => _UpgradeDialogState();
}

class _UpgradeDialogState extends State<_UpgradeDialog> {
  SubscriptionPlan _selected = SubscriptionPlan.yearly;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final dialogHeight = MediaQuery.of(context).size.height / 2;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dialogBg = isDark ? palette.subtleSurface : const Color(0xFFE5E7EB);
    return Dialog(
      backgroundColor: dialogBg,
      surfaceTintColor: Colors.transparent,
      elevation: 8,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: SizedBox(
        height: dialogHeight,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 16, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Choose your plan',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: palette.textPrimary,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close,
                          color: palette.textMuted, size: 20),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                Text(
                  'Pick the plan that suits you. Cancel anytime.',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    color: palette.textMuted,
                  ),
                ),
                const SizedBox(height: 14),
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: _PlanCard(
                          title: 'Monthly',
                          price: '\$4.99',
                          period: '/month',
                          description: 'Billed once a month.',
                          selected: _selected == SubscriptionPlan.monthly,
                          onSelect: () => setState(
                            () => _selected = SubscriptionPlan.monthly,
                          ),
                          features: const [
                            'Unlimited tasks',
                            'Smart deadline reminders',
                            'Sticky-note pinning',
                            'Cancel anytime',
                          ],
                          ctaLabel: 'Choose Pro Plan',
                          onChoose: () => Navigator.of(context)
                              .pop(SubscriptionPlan.monthly),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: _PlanCard(
                          title: 'Yearly',
                          price: '\$49.99',
                          period: '/year',
                          description: 'Equivalent to \$4.17/month.',
                          badge: 'BEST VALUE',
                          selected: _selected == SubscriptionPlan.yearly,
                          onSelect: () => setState(
                            () => _selected = SubscriptionPlan.yearly,
                          ),
                          features: const [
                            'Everything in Monthly',
                            'Save \$9.89 a year',
                            'Priority support',
                            'Early access to new features',
                          ],
                          ctaLabel: 'Choose Max Plan',
                          onChoose: () => Navigator.of(context)
                              .pop(SubscriptionPlan.yearly),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Secure checkout via Stripe.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    color: palette.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  final String title;
  final String price;
  final String period;
  final String description;
  final String? badge;
  final bool selected;
  final VoidCallback onSelect;
  final List<String> features;
  final String ctaLabel;
  final VoidCallback onChoose;

  const _PlanCard({
    required this.title,
    required this.price,
    required this.period,
    required this.description,
    required this.selected,
    required this.onSelect,
    required this.features,
    required this.ctaLabel,
    required this.onChoose,
    this.badge,
  });

  static const _selectedColor = Color(0xFF6366F1);

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final borderColor =
        selected ? _selectedColor : palette.cardBorderStrong;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onSelect,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(
            color: palette.cardBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: borderColor,
              width: selected ? 2 : 1.2,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    title,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: palette.textPrimary,
                    ),
                  ),
                  if (badge != null) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: _selectedColor,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        badge!,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ),
                  ],
                  const Spacer(),
                  _SelectionRadio(
                    selected: selected,
                    color: _selectedColor,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    price,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: palette.textPrimary,
                      height: 1,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 2, left: 3),
                    child: Text(
                      period,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: palette.textMuted,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                description,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11,
                  color: palette.textMuted,
                  height: 1.3,
                ),
              ),
              const SizedBox(height: 10),
              for (final feature in features)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.check_circle,
                        size: 14,
                        color: _selectedColor,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          feature,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: palette.textPrimary,
                            height: 1.3,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              const Spacer(),
              FilledButton(
                onPressed: onChoose,
                style: FilledButton.styleFrom(
                  backgroundColor:
                      selected ? _selectedColor : palette.textPrimary,
                  foregroundColor:
                      selected ? Colors.white : palette.cardBg,
                  minimumSize: const Size.fromHeight(38),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: Text(
                  ctaLabel,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SelectionRadio extends StatelessWidget {
  final bool selected;
  final Color color;

  const _SelectionRadio({required this.selected, required this.color});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 140),
      width: 18,
      height: 18,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected ? color : Colors.transparent,
        border: Border.all(
          color: selected ? color : palette.cardBorderStrong,
          width: 2,
        ),
      ),
      child: selected
          ? const Icon(Icons.check, size: 11, color: Colors.white)
          : null,
    );
  }
}
