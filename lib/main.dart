import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:gym_tracker_app/app.dart';
import 'package:gym_tracker_app/data/backend.dart';
import 'package:gym_tracker_app/state/backend_state.dart';
import 'package:gym_tracker_app/util/legacy_database_cleanup.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await deleteLegacyWorkoutDatabase();

  // Loads the glass shaders before the first frame so the tab bar does not
  // flash in unstyled.
  await LiquidGlassWidgets.initialize();

  // Live unless the hidden menu on the welcome screen chose dev.
  final backend = await readSavedBackend(const FileBackendStorage());
  await connectSupabase(backend);

  const webClientId =
      '791952466087-cea58i93srcvru1sqo002l4kkp3d431c.apps.googleusercontent.com';
  const iosClientId =
      '791952466087-q1khddlagnculpproa9ks0g79eeh1u5s.apps.googleusercontent.com';
  final googleSignIn = GoogleSignIn.instance;
  await googleSignIn.initialize(
    serverClientId: webClientId,
    clientId: iosClientId,
  );

  runApp(
    ProviderScope(
      overrides: [startupBackendProvider.overrideWithValue(backend)],
      child: LiquidGlassWidgets.wrap(
        adaptiveQuality: true,
        // Glass follows the app's theme, including the Appearance setting.
        brightnessResolver: Theme.maybeBrightnessOf,
        child: const App(),
      ),
    ),
  );
}
