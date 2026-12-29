import 'package:flutter/material.dart';
import 'package:bidlive/core/theme/app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../providers/app_providers.dart';

class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  bool _opening = false;

  Future<void> _tryDemo() async {
    if (_opening) return;
    setState(() => _opening = true);
    final result = await ref.read(authRepositoryProvider).signInAsDemo();
    if (!mounted) return;
    setState(() => _opening = false);
    result.fold(
        (failure) => ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failure.message))),
        (_) {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.palette.surface,
      body: SafeArea(child: LayoutBuilder(builder: (context, box) {
        final wide = box.maxWidth >= 920;
        final gutter = wide ? 52.0 : 22.0;
        final align = wide ? TextAlign.left : TextAlign.center;
        final art = ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (bounds) => const RadialGradient(
            radius: .82,
            colors: [Colors.white, Colors.white, Colors.transparent],
            stops: [0, .68, 1],
          ).createShader(bounds),
          child: Image.asset('assets/images/welcome_gavel.png',
              fit: BoxFit.contain, excludeFromSemantics: true),
        );
        final intro = Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment:
                wide ? CrossAxisAlignment.start : CrossAxisAlignment.center,
            children: [
              Text.rich(
                  TextSpan(text: 'Your next find\n', children: [
                    TextSpan(
                        text: 'is up for bid.',
                        style: TextStyle(color: context.palette.primary))
                  ]),
                  textAlign: align,
                  style: TextStyle(
                      color: context.palette.onSurface,
                      height: 1.06,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1.6,
                      fontSize: wide
                          ? 54
                          : box.maxWidth < 360
                              ? 34
                              : 42)),
              const SizedBox(height: 16),
              Text(
                  'Compare live auctions, place your bid or put an item of your own up for sale.',
                  textAlign: align,
                  style: TextStyle(
                      fontSize: 16,
                      height: 1.5,
                      color: context.palette.onSurfaceVariant)),
              const SizedBox(height: 28),
              SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                      onPressed: _opening ? null : () => context.push('/login'),
                      style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.brand,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(0, 54),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16))),
                      iconAlignment: IconAlignment.end,
                      icon: const Icon(Icons.arrow_forward_rounded),
                      label: const Text('Sign in',
                          style: TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w700)))),
              const SizedBox(height: 12),
              SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                      onPressed:
                          _opening ? null : () => context.push('/register'),
                      style: OutlinedButton.styleFrom(
                          foregroundColor: context.palette.onSurface,
                          side:
                              BorderSide(color: context.palette.outlineVariant),
                          backgroundColor: context.palette.surfaceContainerLow,
                          minimumSize: const Size(0, 52),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16))),
                      child: const Text('Create account',
                          style: TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w600)))),
              const SizedBox(height: 10),
              Center(
                  child: TextButton.icon(
                      onPressed: _opening ? null : _tryDemo,
                      style: TextButton.styleFrom(
                          foregroundColor: context.palette.primary),
                      icon: const Icon(Icons.bolt_rounded, size: 19),
                      label: Text(
                          _opening ? 'Opening demo…' : 'Try Instant Demo'))),
              Center(
                  child: Text('Demo bids and listings stay on this device.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: 12,
                          color: context.palette.onSurfaceVariant))),
            ]);
        return SingleChildScrollView(
            child: Center(
                child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 1300, minHeight: box.maxHeight),
          child: Padding(
              padding: EdgeInsets.fromLTRB(gutter, 24, gutter, 26),
              child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    Row(
                        mainAxisAlignment: wide
                            ? MainAxisAlignment.start
                            : MainAxisAlignment.center,
                        children: [
                          ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: Image.asset('assets/images/app_logo.png',
                                  width: 36, height: 36)),
                          const SizedBox(width: 10),
                          Text('BidLive',
                              style: TextStyle(
                                  color: context.palette.onSurface,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -.8,
                                  fontSize: 25)),
                          const SizedBox(width: 12),
                          IconButton(
                            tooltip: ref.watch(themeModeProvider)
                                ? 'Switch to light mode'
                                : 'Switch to dark mode',
                            onPressed:
                                ref.read(themeModeProvider.notifier).toggle,
                            icon: Icon(
                                context.palette.brightness == Brightness.dark
                                    ? Icons.light_mode
                                    : Icons.dark_mode),
                          ),
                        ]),
                    if (wide)
                      Padding(
                          padding: const EdgeInsets.symmetric(vertical: 36),
                          child: Row(children: [
                            Expanded(flex: 4, child: intro),
                            const SizedBox(width: 18),
                            Expanded(flex: 6, child: art)
                          ]))
                    else ...[
                      SizedBox(
                          height:
                              (box.maxHeight * .34).clamp(165, 335).toDouble(),
                          child: art),
                      ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 405),
                          child: intro),
                    ]
                  ])),
        )));
      })),
    );
  }
}
