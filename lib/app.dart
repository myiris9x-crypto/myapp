import 'package:flutter/material.dart';

import 'app_state.dart';
import 'device/device.dart';
import 'ui/home_screen.dart';
import 'ui/settings_screen.dart';
import 'ui/theme.dart';

Future<void> startApp(Device device) async {
  WidgetsFlutterBinding.ensureInitialized();
  final state = AppState(device);
  Object? error;
  try {
    await state.start();
  } catch (e) {
    error = e;
  }
  runApp(error == null ? NirmaanKhata(state) : _StartError(error));
}

class NirmaanKhata extends StatelessWidget {
  const NirmaanKhata(this.state, {super.key});
  final AppState state;
  @override
  Widget build(BuildContext context) => AppScope(
    state: state,
    child: Builder(
      builder: (context) {
        final app = AppScope.of(context);
        return MaterialApp(
          title: 'Nirmaan Khata',
          debugShowCheckedModeBanner: false,
          theme: appTheme(Brightness.light),
          darkTheme: appTheme(Brightness.dark),
          themeMode: app.themeMode,
          builder: (c, child) => MediaQuery.withClampedTextScaling(maxScaleFactor: 1.6, child: child!),
          home: app.projects.isEmpty ? const ProjectForm(welcome: true) : const HomeScreen(),
        );
      },
    ),
  );
}

/// Shown instead of a blank screen. Never wipes the saved records.
class _StartError extends StatelessWidget {
  const _StartError(this.error);
  final Object error;
  @override
  Widget build(BuildContext context) => MaterialApp(
    theme: appTheme(Brightness.light),
    home: Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Your records could not be opened. They have not been deleted.\n\n'
            'Free up some phone storage, restart the phone and open the app again. Do not uninstall it.\n\n$error',
            style: const TextStyle(fontSize: 17),
          ),
        ),
      ),
    ),
  );
}
