import 'package:material_ui/material_ui.dart';

import 'link_screen.dart';
import 'theme/theme.dart';
import 'theme/tokens.dart';

void main() => runApp(const CustosApp());

class CustosApp extends StatelessWidget {
  const CustosApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Custos',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(CustosTheme.obsidian),
      home: const LinkScreen(),
    );
  }
}
