import 'dart:developer';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gym_tracker_app/data/backend.dart';
import 'package:gym_tracker_app/screens/welcome/widgets/backend_sheet.dart';
import 'package:gym_tracker_app/screens/welcome/widgets/email_auth_sheet.dart';
import 'package:gym_tracker_app/state/backend_state.dart';
import 'package:gym_tracker_app/state/clock_provider.dart';
import 'package:gym_tracker_app/state/user_authentication_state.dart';
import 'package:gym_tracker_app/theme/app_tokens.dart';
import 'package:gym_tracker_app/theme/app_typography.dart';
import 'package:gym_tracker_app/util/privacy_policy.dart';
import 'package:gym_tracker_app/widgets/app_background.dart';
import 'package:gym_tracker_app/widgets/app_button.dart';
import 'package:gym_tracker_app/widgets/app_text_link.dart';

/// Shown when signed out: the logo, the headline and the sign-in buttons.
class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  /// Taps on the logo that open the database menu, and the time they must
  /// fall within.
  static const _logoTapsToOpenMenu = 5;
  static const _logoTapWindow = Duration(seconds: 3);

  bool _isSigningIn = false;
  final List<DateTime> _logoTaps = [];

  void _onLogoTap() {
    final now = ref.read(clockProvider)();
    _logoTaps
      ..add(now)
      ..removeWhere((tap) => now.difference(tap) > _logoTapWindow);
    if (_logoTaps.length >= _logoTapsToOpenMenu) {
      _logoTaps.clear();
      _chooseBackend();
    }
  }

  Future<void> _chooseBackend() async {
    final current = ref.read(backendProvider);
    final chosen = await showBackendSheet(context: context, current: current);
    if (chosen == null || chosen == current || !mounted) {
      return;
    }

    setState(() => _isSigningIn = true);
    String message;
    try {
      await ref.read(backendProvider.notifier).select(chosen);
      message = 'Now using the ${chosen.label.toLowerCase()} database.';
    } catch (error, stackTrace) {
      log(
        'Switching to the ${chosen.name} backend failed.',
        error: error,
        stackTrace: stackTrace,
      );
      message = 'Could not switch to the ${chosen.label.toLowerCase()} '
          'database.';
    }
    if (mounted) {
      setState(() => _isSigningIn = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _openPrivacyPolicy() async {
    final opened = await openPrivacyPolicy();

    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to open the privacy policy.'),
        ),
      );
    }
  }

  Future<void> _signIn(Future<void> Function() signIn) async {
    if (_isSigningIn) {
      return;
    }

    setState(() => _isSigningIn = true);
    try {
      await signIn();
    } catch (error, stackTrace) {
      log(
        'Login was unsuccessful.',
        error: error,
        stackTrace: stackTrace,
      );
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text(
                'Login was unsuccessful. Check your connection and try again.',
              ),
            ),
          );
      }
    } finally {
      if (mounted) {
        setState(() => _isSigningIn = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final auth = ref.read(userAuthenticationProvider.notifier);
    final backend = ref.watch(backendProvider);
    // Sign in with Apple is offered on iOS only.
    final showApple =
        !kIsWeb && Theme.of(context).platform == TargetPlatform.iOS;

    return Scaffold(
      backgroundColor: t.bg,
      body: Stack(
        fit: StackFit.expand,
        children: [
          const AppBackground(),
          if (_isSigningIn)
            Center(child: CircularProgressIndicator(color: t.accentText))
          else
            SafeArea(
              // The design places the buttons 44 above the bottom edge.
              bottom: false,
              child: Padding(
                // 44 below the link, less the 2 of padding inside it.
                padding: const EdgeInsets.fromLTRB(24, 42, 24, 42),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        GestureDetector(
                          onTap: _onLogoTap,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(t.radii.button),
                            child: SizedBox(
                              width: 64,
                              height: 64,
                              child: Image.asset(
                                'assets/icon/icon.png',
                                fit: BoxFit.cover,
                                semanticLabel: 'FittenUp',
                              ),
                            ),
                          ),
                        ),
                        const Spacer(),
                        // Live shows nothing, so real users never see it.
                        if (backend != Backend.live)
                          Text(
                            '${backend.label.toUpperCase()} DATABASE',
                            style: AppTypography.label
                                .copyWith(color: t.accentText),
                          ),
                      ],
                    ),
                    const SizedBox(height: 28),
                    Text(
                      'WELCOME',
                      style: AppTypography.labelLarge
                          .copyWith(color: t.accentText),
                    ),
                    SizedBox(height: t.spacing.gap14),
                    const Text(
                      'Track your workouts. Crush your goals.',
                      style: AppTypography.headline,
                    ),
                    const Spacer(),
                    if (showApple) ...[
                      AppButton(
                        label: 'Sign in with Apple',
                        style: AppButtonStyle.inverse,
                        onPressed: () => _signIn(auth.signInWithApple),
                      ),
                      SizedBox(height: t.spacing.gap10),
                    ],
                    AppButton(
                      label: 'Sign in with Google',
                      style: AppButtonStyle.card,
                      onPressed: () => _signIn(auth.signInWithGoogle),
                    ),
                    SizedBox(height: t.spacing.gap10),
                    Center(
                      child: AppTextLink(
                        label: 'Sign in with email',
                        color: t.fg,
                        style: AppTypography.link,
                        verticalPadding: 10,
                        onTap: () => showEmailAuthSheet(
                          context: context,
                          onOpenPrivacyPolicy: _openPrivacyPolicy,
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Center(
                      child: AppTextLink(
                        label: 'Privacy Policy',
                        onTap: _openPrivacyPolicy,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
