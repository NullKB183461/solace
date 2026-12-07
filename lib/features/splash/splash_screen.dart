// Solace – dreamy splash screen
// Style: Dreamy 2D Illustration + Ambient Motion Design + Soft Pastel
//
// Setup:   flutter pub add google_fonts
// Usage:   home: SplashScreen(nextBuilder: (_) => const HomeScreen()),
//
// Everything is drawn in code: no image assets needed.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/routing/soft_page_route.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_palette.dart';
import '../../core/utils/color_utils.dart';
import '../../shared/illustrations/shapes.dart';

// ---------------------------------------------------------------------------
// Colours for light and dark. The sky matches the app's own background
// (SolacePalette) and the native launch screen, so start-up has no flash.
// ---------------------------------------------------------------------------

@immutable
class _SplashLook {
  const _SplashLook({
    required this.skyTop,
    required this.skyBottom,
    required this.cloudTop,
    required this.cloudBottom,
    required this.cloudStrength,
    required this.starColors,
    required this.dotColors,
    required this.haloStrength,
    required this.title,
    required this.tagline,
    required this.dots,
  });

  final Color skyTop, skyBottom;
  final Color cloudTop, cloudBottom;

  /// Multiplies cloud opacity: soft white clouds by day, faint lilac mist
  /// at night.
  final double cloudStrength;
  final List<Color> starColors, dotColors;

  /// Multiplies the glow around the logo, so it stays gentle on a dark sky.
  final double haloStrength;
  final Color title, tagline, dots;

  static final light = _SplashLook(
    skyTop: SolacePalette.light.skyTop,
    skyBottom: SolacePalette.light.skyBottom,
    cloudTop: Colors.white,
    cloudBottom: SolaceColors.lavender,
    cloudStrength: 1,
    starColors: const [SolaceColors.moonGlow, SolaceColors.softGold],
    dotColors: const [SolaceColors.softGold, SolaceColors.sage],
    haloStrength: 1,
    title: SolaceColors.deepOlive,
    tagline: SolaceColors.tagline,
    dots: SolaceColors.moss,
  );

  static final dark = _SplashLook(
    skyTop: SolacePalette.dark.skyTop,
    skyBottom: SolacePalette.dark.skyBottom,
    cloudTop: SolaceColors.lavender,
    cloudBottom: SolaceColors.lilac,
    cloudStrength: 0.22,
    starColors: const [SolaceColors.moonGlow, SolaceColors.softGold],
    dotColors: const [SolaceColors.moonGlow, SolaceColors.lilac],
    haloStrength: 0.4,
    title: SolacePalette.dark.textPrimary,
    tagline: SolacePalette.dark.textSecondary,
    dots: SolacePalette.dark.primary,
  );
}

// ---------------------------------------------------------------------------
// Screen
// ---------------------------------------------------------------------------

class SplashScreen extends StatefulWidget {
  const SplashScreen({
    super.key,
    required this.nextBuilder,
    this.minDuration = const Duration(milliseconds: 4200),
  });

  final WidgetBuilder nextBuilder;
  final Duration minDuration;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  // One-time entrance sequence.
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );

  // Endless clock that drives all ambient motion (drift, twinkle, float).
  // One hour is far longer than the splash will ever last.
  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: const Duration(hours: 1),
  );

  late final Animation<double> _sky = CurvedAnimation(
    parent: _intro,
    curve: const Interval(0.0, 0.6, curve: Curves.easeOut),
  );
  late final Animation<double> _bubble = CurvedAnimation(
    parent: _intro,
    curve: const Interval(0.0, 0.42, curve: Curves.easeOutCubic),
  );
  late final Animation<double> _moon = CurvedAnimation(
    parent: _intro,
    curve: const Interval(0.28, 0.70, curve: Curves.easeInOut),
  );
  late final Animation<double> _text = CurvedAnimation(
    parent: _intro,
    curve: const Interval(0.55, 1.0, curve: Curves.easeOut),
  );

  late final List<_Star> _stars = _makeStars();

  // Far clouds: small, faint, slow.
  late final List<_Cloud> _backClouds = [
    _Cloud(width: 120, y: 0.10, speed: 5.0, offset: 0.15, opacity: 0.55),
    _Cloud(width: 100, y: 0.33, speed: 6.0, offset: 0.85, opacity: 0.50),
    _Cloud(width: 90, y: 0.22, speed: 3.5, offset: 0.62, opacity: 0.45),
    _Cloud(width: 110, y: 0.66, speed: 4.0, offset: 0.40, opacity: 0.50),
  ];

  // Near clouds: large soft bank along the bottom edge.
  late final List<_Cloud> _frontClouds = [
    _Cloud(
      width: 260,
      y: 0.91,
      speed: 7.0,
      offset: 0.10,
      opacity: 0.95,
      bob: 3,
    ),
    _Cloud(width: 320, y: 0.94, speed: 5.0, offset: 0.55, opacity: 1.0, bob: 3),
    _Cloud(
      width: 220,
      y: 0.89,
      speed: 9.0,
      offset: 0.85,
      opacity: 0.90,
      bob: 3,
    ),
  ];

  bool _started = false;

  // Opacity of the whole splash. Stays at 1 until the next route is pushed,
  // then follows that route's animation in reverse so the splash dissolves
  // out while the next screen dissolves in (instead of sitting underneath it).
  Animation<double> _exit = kAlwaysCompleteAnimation;
  CurvedAnimation? _exitCurve;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;

    if (MediaQuery.disableAnimationsOf(context)) {
      // "Remove animations" is on: show the finished picture, no motion.
      _intro.value = 1;
      _clock.value = 4 / 3600;
    } else {
      _intro.forward();
      _clock.forward();
    }
    _goNext();
  }

  /// Real start-up work goes here (settings, login check, database...).
  Future<void> _loadApp() async {
    try {
      await GoogleFonts.pendingFonts([
        GoogleFonts.nunito(fontWeight: FontWeight.w300),
        GoogleFonts.nunito(fontStyle: FontStyle.italic),
        GoogleFonts.cormorantGaramond(fontWeight: FontWeight.w600),
      ]).timeout(const Duration(seconds: 2));
    } catch (_) {
      // Offline or slow: the default font is used instead.
    }
  }

  Future<void> _goNext() async {
    await Future.wait([Future<void>.delayed(widget.minDuration), _loadApp()]);
    if (!mounted) return;
    // Gentle dissolve into the next screen while the sky keeps drifting.
    final route = SoftPageRoute<void>(
      builder: widget.nextBuilder,
      duration: const Duration(milliseconds: 1100),
      slide: false,
    );
    Navigator.of(context).pushReplacement(route);

    // The splash is the app's home route (a MaterialPageRoute), so the
    // fade-out in SoftPageRoute's secondary animation never reaches it.
    // Fade it out here, in step with the incoming route.
    final incoming = route.animation;
    if (incoming != null && mounted) {
      setState(() {
        // Finish fading out within the first ~40% of the hand-off, so the
        // splash text is gone before the next screen's text is fully in.
        _exitCurve = CurvedAnimation(
          parent: incoming,
          curve: const Interval(0.0, 0.4, curve: Curves.easeOut),
        );
        _exit = ReverseAnimation(_exitCurve!);
      });
    }
  }

  @override
  void dispose() {
    _exitCurve?.dispose();
    _intro.dispose();
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Status and navigation bar icons follow the theme through the app's
    // root AnnotatedRegion (app.dart), which covers this screen too.
    final look = context.palette.isDark ? _SplashLook.dark : _SplashLook.light;
    return Scaffold(
      body: FadeTransition(
        opacity: _exit,
        child: Container(
          key: const ValueKey('splash-sky'),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [look.skyTop, look.skyBottom],
              stops: const [0.0, 0.8],
            ),
          ),
          child: Stack(
            children: [
              // Sky: stars + tiny moons, then far clouds.
              Positioned.fill(
                child: CustomPaint(
                  painter: _StarsPainter(
                    stars: _stars,
                    clock: _clock,
                    intro: _intro,
                    look: look,
                  ),
                ),
              ),
              Positioned.fill(
                child: CustomPaint(
                  painter: _CloudsPainter(
                    clouds: _backClouds,
                    clock: _clock,
                    reveal: _sky,
                    look: look,
                  ),
                ),
              ),

              // Hero: floating bubble + name + tagline.
              SafeArea(
                child: SizedBox.expand(
                  child: Column(
                    children: [
                      const Spacer(flex: 4),
                      SizedBox(
                        width: 168,
                        height: 168,
                        child: CustomPaint(
                          painter: _LogoPainter(
                            bubble: _bubble,
                            moon: _moon,
                            clock: _clock,
                            look: look,
                          ),
                        ),
                      ),
                      const SizedBox(height: 30),
                      FadeTransition(
                        opacity: _text,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 32),
                          child: Column(
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(left: 6),
                                child: Text(
                                  'Solace',
                                  style: GoogleFonts.nunito(
                                    fontSize: 44,
                                    fontWeight: FontWeight.w300,
                                    letterSpacing: 6,
                                    color: look.title,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                'A little comfort, whenever you need it.',
                                textAlign: TextAlign.center,
                                style: GoogleFonts.nunito(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w400,
                                  fontStyle: FontStyle.italic,
                                  letterSpacing: 0.3,
                                  height: 1.4,
                                  color: look.tagline,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const Spacer(flex: 5),
                    ],
                  ),
                ),
              ),

              // Near clouds sit in front of everything, along the bottom.
              Positioned.fill(
                child: CustomPaint(
                  painter: _CloudsPainter(
                    clouds: _frontClouds,
                    clock: _clock,
                    reveal: _sky,
                    look: look,
                  ),
                ),
              ),

              // Loader dots resting on the clouds.
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 64),
                    child: Center(
                      child: FadeTransition(
                        opacity: _text,
                        child: _TypingDots(color: look.dots),
                      ),
                    ),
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

// ---------------------------------------------------------------------------
// Clouds
// ---------------------------------------------------------------------------

class _Cloud {
  _Cloud({
    required this.width,
    required this.y,
    required this.speed,
    required this.offset,
    required this.opacity,
    this.bob = 4,
  }) : path = cloudPath(width);

  final double width;
  final double y; // top of the cloud, as a fraction of screen height
  final double speed; // drift in px per second
  final double offset; // starting position along the path, 0..1
  final double opacity;
  final double bob; // vertical float in px
  final Path path;
}

class _CloudsPainter extends CustomPainter {
  _CloudsPainter({
    required this.clouds,
    required this.clock,
    required this.reveal,
    required this.look,
  }) : super(repaint: Listenable.merge([clock, reveal]));

  final List<_Cloud> clouds;
  final Animation<double> clock;
  final Animation<double> reveal;
  final _SplashLook look;

  @override
  void paint(Canvas canvas, Size size) {
    final t = clock.value * 3600;
    for (final c in clouds) {
      final travel = size.width + c.width;
      final x = ((c.offset * travel + t * c.speed) % travel) - c.width;
      final y = size.height * c.y + math.sin(t * 0.35 + c.offset * 6) * c.bob;
      final a = c.opacity * reveal.value * look.cloudStrength;
      final h = c.width * 0.46;

      canvas.save();
      canvas.translate(x, y);
      canvas.drawPath(
        c.path,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [tint(look.cloudTop, a), tint(look.cloudBottom, a * 0.9)],
          ).createShader(Rect.fromLTWH(0, 0, c.width, h)),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_CloudsPainter old) =>
      old.clouds != clouds || old.look != look;
}

// ---------------------------------------------------------------------------
// Stars and tiny moons
// ---------------------------------------------------------------------------

enum _StarKind { sparkle, dot, crescent }

class _Star {
  const _Star({
    required this.kind,
    required this.x,
    required this.y,
    required this.size,
    required this.phase,
    required this.speed,
    required this.delay,
    required this.tone,
  });

  final _StarKind kind;
  final double x, y; // fractions of the screen
  final double size;
  final double phase; // twinkle offset
  final double speed; // twinkle rate
  final double delay; // 0..1, when it appears during the intro
  final int tone; // which of the theme's two star (or dot) colours
}

List<_Star> _makeStars() {
  final rnd = math.Random(11); // fixed seed: same sky every launch
  final out = <_Star>[];

  while (out.length < 30) {
    final x = rnd.nextDouble();
    final y = rnd.nextDouble() * 0.70;
    // Keep the middle clear so the logo and name stay calm.
    if ((x - 0.5).abs() < 0.30 && y > 0.14 && y < 0.66) continue;

    final roll = rnd.nextDouble();
    _StarKind kind;
    double size;
    var tone = rnd.nextInt(2);
    if (out.length < 2) {
      kind = _StarKind.crescent;
      size = 7 + rnd.nextDouble() * 3;
    } else if (roll < 0.55) {
      kind = _StarKind.sparkle;
      size = 4.5 + rnd.nextDouble() * 5.5;
    } else {
      kind = _StarKind.dot;
      size = 1.1 + rnd.nextDouble() * 1.4;
      tone = rnd.nextBool() ? 0 : 1;
    }

    out.add(
      _Star(
        kind: kind,
        x: x,
        y: y,
        size: size,
        phase: rnd.nextDouble() * math.pi * 2,
        speed: 0.6 + rnd.nextDouble() * 1.0,
        delay: rnd.nextDouble(),
        tone: tone,
      ),
    );
  }
  return out;
}

class _StarsPainter extends CustomPainter {
  _StarsPainter({
    required this.stars,
    required this.clock,
    required this.intro,
    required this.look,
  }) : super(repaint: Listenable.merge([clock, intro]));

  final List<_Star> stars;
  final Animation<double> clock;
  final Animation<double> intro;
  final _SplashLook look;

  @override
  void paint(Canvas canvas, Size size) {
    final t = clock.value * 3600;

    for (final s in stars) {
      final appear = clamp01((intro.value - 0.10 - s.delay * 0.45) / 0.25);
      if (appear <= 0) continue;

      final tw = 0.5 + 0.5 * math.sin(t * s.speed + s.phase);
      final alpha = (0.30 + 0.70 * tw) * appear;
      final pos = Offset(
        s.x * size.width + math.cos(t * 0.25 + s.phase) * 3,
        s.y * size.height + math.sin(t * 0.35 + s.phase) * 4,
      );

      final color = s.kind == _StarKind.dot
          ? look.dotColors[s.tone]
          : look.starColors[s.tone];
      if (s.kind == _StarKind.sparkle) {
        final r = s.size * (0.82 + 0.28 * tw);
        canvas.drawCircle(
          pos,
          r * 1.5,
          Paint()
            ..color = tint(color, alpha * 0.35)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
        );
        canvas.drawPath(
          sparklePath(pos, r),
          Paint()..color = tint(color, alpha),
        );
      } else if (s.kind == _StarKind.dot) {
        canvas.drawCircle(
          pos,
          s.size,
          Paint()..color = tint(color, alpha * 0.8),
        );
      } else {
        canvas.save();
        canvas.translate(pos.dx, pos.dy);
        canvas.rotate(s.phase * 0.3 + math.sin(t * 0.3 + s.phase) * 0.15);
        canvas.drawCircle(
          Offset.zero,
          s.size * 1.6,
          Paint()
            ..color = tint(SolaceColors.softGold, alpha * 0.30)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
        );
        canvas.drawPath(
          crescentPath(Offset.zero, s.size),
          Paint()..color = tint(SolaceColors.moonGlow, 0.55 + 0.45 * appear),
        );
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(_StarsPainter old) =>
      old.stars != stars || old.look != look;
}

// ---------------------------------------------------------------------------
// Logo: olive speech bubble with a cream crescent, floating in a soft halo
// ---------------------------------------------------------------------------

class _LogoPainter extends CustomPainter {
  _LogoPainter({
    required this.bubble,
    required this.moon,
    required this.clock,
    required this.look,
  }) : super(repaint: Listenable.merge([bubble, moon, clock]));

  final Animation<double> bubble; // bubble rises in
  final Animation<double> moon; // crescent turns into place
  final Animation<double> clock;
  final _SplashLook look;

  Path _bubblePath(Offset c, double r) {
    final circle = Path()..addOval(Rect.fromCircle(center: c, radius: r));
    final tail = Path()
      ..moveTo(c.dx - r * 0.20, c.dy + r * 0.92)
      ..quadraticBezierTo(
        c.dx - r * 0.62,
        c.dy + r * 1.04,
        c.dx - r * 1.02,
        c.dy + r * 1.16,
      )
      ..quadraticBezierTo(
        c.dx - r * 0.92,
        c.dy + r * 0.80,
        c.dx - r * 0.90,
        c.dy + r * 0.40,
      )
      ..close();
    return Path.combine(PathOperation.union, circle, tail);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final t = clock.value * 3600;
    final bubbleT = bubble.value;
    final moonT = moon.value;

    final breathe = 0.5 + 0.5 * math.sin(t * 2 * math.pi / 4.6);
    final bob = math.sin(t * 2 * math.pi / 6.0) * 6; // slow float
    final rise = 38 * (1 - bubbleT); // drifts up into place at the start

    final w = size.width;
    final c = Offset(w / 2, w * 0.47);
    final r = w * 0.36;

    canvas.save();
    canvas.translate(0, bob + rise);

    // Two layered halos: wide moonlight, then a warmer inner glow.
    final outerR = r * (2.2 + 0.2 * breathe);
    canvas.drawCircle(
      c,
      outerR,
      Paint()
        ..shader = RadialGradient(
          colors: [
            tint(
              SolaceColors.moonGlow,
              0.95 * look.haloStrength * bubbleT * (0.7 + 0.3 * breathe),
            ),
            tint(SolaceColors.moonGlow, 0),
          ],
        ).createShader(Rect.fromCircle(center: c, radius: outerR)),
    );
    final innerR = r * (1.5 + 0.12 * breathe);
    canvas.drawCircle(
      c,
      innerR,
      Paint()
        ..shader = RadialGradient(
          colors: [
            tint(
              SolaceColors.softGold,
              0.40 * look.haloStrength * bubbleT * (0.6 + 0.4 * breathe),
            ),
            tint(SolaceColors.softGold, 0),
          ],
        ).createShader(Rect.fromCircle(center: c, radius: innerR)),
    );

    // Bubble (grows very slightly as it "breathes").
    final scale = (0.88 + 0.12 * bubbleT) * (1 + 0.025 * breathe);
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.scale(scale);
    canvas.translate(-c.dx, -c.dy);

    final path = _bubblePath(c, r);
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            tint(SolaceColors.sage, bubbleT),
            tint(SolaceColors.moss, bubbleT),
          ],
        ).createShader(path.getBounds()),
    );

    // Crescent turns gently into place.
    if (moonT > 0) {
      final mc = c + Offset(r * 0.08, -r * 0.02);
      canvas.save();
      canvas.translate(mc.dx, mc.dy);
      canvas.rotate((1 - moonT) * -0.9);
      canvas.translate(-mc.dx, -mc.dy);
      canvas.drawPath(
        crescentPath(mc, r * 0.50),
        Paint()..color = tint(SolaceColors.moonGlow, moonT),
      );
      canvas.restore();
    }

    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LogoPainter old) => old.look != look;
}

// ---------------------------------------------------------------------------
// Loader: three dots that pulse in turn, like someone typing
// ---------------------------------------------------------------------------

class _TypingDots extends StatefulWidget {
  const _TypingDots({required this.color});

  final Color color;

  @override
  State<_TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<_TypingDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (i) {
            final t = (_c.value - i * 0.18) % 1.0;
            final pulse = still
                ? 0.5
                : (t < 0.6 ? math.sin(t / 0.6 * math.pi) : 0.0);
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Transform.translate(
                offset: Offset(0, -3 * pulse),
                child: Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: tint(widget.color, 0.25 + 0.75 * pulse),
                  ),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}
