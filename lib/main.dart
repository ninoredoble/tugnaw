import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

import 'home.dart';
import 'jacket.dart';
import 'weather.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Screen readers on the web need the semantics tree from the first frame.
  if (kIsWeb) SemanticsBinding.instance.ensureSemantics();
  if (!kIsWeb) {
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  }
  LicenseRegistry.addLicense(() async* {
    for (final (name, file) in [('Bagel Fat One', 'BagelFatOne'), ('Gabarito', 'Gabarito')]) {
      yield LicenseEntryWithLineBreaks([name], await rootBundle.loadString('fonts/$file-OFL.txt'));
    }
  });
  runApp(TugnawApp(service: WeatherService(), store: Store()));
}

class TugnawApp extends StatelessWidget {
  const TugnawApp({super.key, required this.service, required this.store, this.clock});
  final WeatherService service;
  final Store store;

  /// Tests fix the time here.
  final DateTime Function()? clock;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Tugnaw: how cold is it up there?',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          fontFamily: 'Gabarito',
          colorScheme: ColorScheme.fromSeed(
              seedColor: pink, primary: ink, onPrimary: cream, surface: cream, onSurface: ink),
          scaffoldBackgroundColor: ice,
          textSelectionTheme: const TextSelectionThemeData(cursorColor: pink, selectionColor: Color(0x55E81C6C)),
        ),
        home: AnnotatedRegion(
          value: const SystemUiOverlayStyle(
              statusBarColor: Colors.transparent,
              statusBarIconBrightness: Brightness.dark,
              systemNavigationBarColor: Colors.transparent,
              systemNavigationBarIconBrightness: Brightness.light,
              systemNavigationBarContrastEnforced: false),
          child: Home(service: service, store: store, clock: clock ?? DateTime.now),
        ),
      );
}
