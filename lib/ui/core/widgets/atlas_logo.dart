import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// The Atlas mark, drawn from the same path the web panel uses
/// (`resources/js/Components/AtlasLogo.vue`): a solid "A" with a filled apex,
/// open only between the feet, in a 64×64 viewBox.
class AtlasLogo extends StatelessWidget {
  const AtlasLogo({super.key, this.size = 40, this.color});

  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _AtlasMarkPainter(color ?? AtlasColors.teal400),
      ),
    );
  }
}

class _AtlasMarkPainter extends CustomPainter {
  const _AtlasMarkPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 64;
    canvas.scale(scale, scale);

    final path = Path()
      ..moveTo(32, 6)
      ..lineTo(54, 56)
      ..lineTo(44, 56)
      ..lineTo(38.5, 42)
      ..lineTo(25.5, 42)
      ..lineTo(20, 56)
      ..lineTo(10, 56)
      ..close();

    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_AtlasMarkPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Logo plus wordmark, matching the panel's `showWordmark` variant.
class AtlasWordmark extends StatelessWidget {
  const AtlasWordmark({super.key, this.size = 32});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AtlasLogo(size: size),
        SizedBox(width: size * 0.28),
        Text(
          'Atlas',
          style: TextStyle(
            fontSize: size * 0.42,
            fontWeight: FontWeight.w800,
            letterSpacing: size * 0.017,
            height: 1.1,
            color: AtlasColors.graphite900,
          ),
        ),
      ],
    );
  }
}
