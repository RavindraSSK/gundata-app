import 'package:flutter/material.dart';

import 'ui/home_screen.dart';
import 'ui/theme.dart';

void main() => runApp(const GundataApp());

class GundataApp extends StatelessWidget {
  const GundataApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Gundata',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: const HomeScreen(),
    );
  }
}
