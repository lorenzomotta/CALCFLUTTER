import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'pagina_calcolatrice.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
  ]);
  runApp(const AppCalcolatrice());
}

class AppCalcolatrice extends StatelessWidget {
  const AppCalcolatrice({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Calcolatrice',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFFF9800)),
        useMaterial3: true,
      ),
      home: const PaginaCalcolatrice(),
    );
  }
}
