import 'package:flutter/material.dart';
import 'detector.dart';

void main() {
  runApp(const BanknoteApp());
}

class BanknoteApp extends StatelessWidget {
  const BanknoteApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Plata🤑',
      theme: ThemeData.dark(),
      home: const DetectorScreen(),
    );
  }
}

