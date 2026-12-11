import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../data/card_secrets.dart';
import '../../data/database.dart';
import '../widgets.dart';

/// Gradient for a card, from its name and issuer.
List<Color> cardGradient(CreditCard c) {
  final n = '${c.name} ${c.issuer}'.toLowerCase();
  if (n.contains('orange') || n.contains('ornge') || n.contains('swiggy')) {
    return const [Color(0xFFFF8A00), Color(0xFFE52E71)];
  }
  if (n.contains('coral')) return const [Color(0xFFFF7E5F), Color(0xFFB0303A)];
  if (n.contains('privilege') || n.contains('priviledge') || n.contains('reserve')) {
    return const [Color(0xFF3A1C71), Color(0xFF0F0C29)];
  }
  if (n.contains('neo')) return const [Color(0xFF8E2DE2), Color(0xFF4A00E0)];
  if (n.contains('league')) return const [Color(0xFF232526), Color(0xFF8E0E00)];
  if (n.contains('millennia') || n.contains('regalia')) {
    return const [Color(0xFF141E30), Color(0xFF243B55)];
  }
  final base = bankBrand(c.issuer.isEmpty ? c.name : c.issuer).color;
  return [base, Color.lerp(base, Colors.black, 0.45)!];
}

String networkLabel(String network) => switch (network) {
  'visa' => 'VISA',
  'mastercard' => 'mastercard',
  'rupay' => 'RuPay',
  'amex' => 'AMEX',
  'jcb' => 'JCB',
  'diners' => 'Diners',
  _ => '',
};

/// A credit card drawn like the physical one.
class CardVisual extends StatelessWidget {
  const CardVisual({
    super.key,
    required this.card,
    this.secret,
    this.hideAmounts = false,
    this.onCopy,
  });

  final CreditCard card;

  /// Shown in full when set; otherwise the number is masked.
  final CardSecret? secret;
  final bool hideAmounts;

  /// When set (details unlocked), small copy buttons appear beside the
  /// number, expiry and CVV: `onCopy(value, label)`.
  final void Function(String value, String label)? onCopy;

  @override
  Widget build(BuildContext context) {
    const white = Colors.white;
    final soft = white.withValues(alpha: 0.75);
    final number = secret?.number;
    final shown = number != null && number.isNotEmpty
        ? formatCardNumber(number)
        : '••••  ••••  ••••  ${card.last4.isEmpty ? '••••' : card.last4}';
    final used = card.creditLimit == 0 ? 0.0 : card.spent / card.creditLimit;
    return AspectRatio(
      aspectRatio: 1.85,
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: cardGradient(card),
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
              color: cardGradient(card).last.withValues(alpha: 0.35),
              blurRadius: 18,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Stack(
          children: [
            Positioned(
              right: -60,
              top: -60,
              child: Container(
                width: 200,
                height: 200,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: white.withValues(alpha: 0.08),
                ),
              ),
            ),
            Positioned(
              left: -40,
              bottom: -80,
              child: Container(
                width: 180,
                height: 180,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: white.withValues(alpha: 0.06),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              card.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: white,
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (card.issuer.isNotEmpty)
                              Text(card.issuer, style: TextStyle(color: soft, fontSize: 12)),
                          ],
                        ),
                      ),
                      Text(
                        networkLabel(card.network),
                        style: const TextStyle(
                          color: white,
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          fontStyle: FontStyle.italic,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  Row(
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  shown,
                                  style: const TextStyle(
                                    color: white,
                                    fontSize: 20,
                                    letterSpacing: 2,
                                    fontWeight: FontWeight.w600,
                                    fontFeatures: [FontFeature.tabularFigures()],
                                  ),
                                ),
                              ),
                            ),
                            if (onCopy != null && number != null && number.isNotEmpty)
                              _CopyDot(onTap: () => onCopy!(number, 'Card number')),
                          ],
                        ),
                      ),
                      Gaps.w12,
                      // Tap-to-pay (contactless) symbol.
                      Icon(
                        Icons.contactless_rounded,
                        color: white.withValues(alpha: 0.9),
                        size: 30,
                        semanticLabel: 'Contactless',
                      ),
                    ],
                  ),
                  const Spacer(),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      _Label(
                        'VALID THRU',
                        card.expiry.isEmpty ? '--/--' : card.expiry,
                        onCopy: onCopy == null || secret == null || card.expiry.isEmpty
                            ? null
                            : () => onCopy!(card.expiry, 'Expiry'),
                      ),
                      Gaps.w24,
                      _Label(
                        'CVV',
                        secret?.cvv ?? '•••',
                        onCopy: onCopy == null || (secret?.cvv ?? '').isEmpty
                            ? null
                            : () => onCopy!(secret!.cvv!, 'CVV'),
                      ),
                      const Spacer(),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text('SPENT', style: TextStyle(color: soft, fontSize: 9.5)),
                          Text(
                            hideAmounts
                                ? '₹ ••••'
                                : '${rupees(card.spent, paiseDigits: false)} / ${compactRupees(card.creditLimit)}',
                            style: const TextStyle(
                              color: white,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  Gaps.h8,
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: used.clamp(0, 1).toDouble(),
                      minHeight: 4,
                      color: white,
                      backgroundColor: white.withValues(alpha: 0.22),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.label, this.value, {this.onCopy});

  final String label;
  final String value;
  final VoidCallback? onCopy;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontSize: 9.5)),
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 14,
              letterSpacing: 1,
            ),
          ),
          if (onCopy != null) _CopyDot(onTap: onCopy!, small: true),
        ],
      ),
    ],
  );
}

/// A small translucent copy button that sits on the card.
class _CopyDot extends StatelessWidget {
  const _CopyDot({required this.onTap, this.small = false});

  final VoidCallback onTap;
  final bool small;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 6),
    child: Material(
      color: Colors.white.withValues(alpha: 0.18),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.all(small ? 4 : 6),
          child: Icon(Icons.copy_rounded, color: Colors.white, size: small ? 12 : 15),
        ),
      ),
    ),
  );
}
