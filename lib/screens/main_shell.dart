import 'package:flutter/material.dart';

import '../components/nav_floating.dart';
import 'conta.dart';
import 'descubra.dart';
import 'historico.dart';
import 'home.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;

  // A ordem precisa ser a mesma dos itens em FloatingNavBar.items
  static const _pages = [
    Home(),
    Descubra(),
    Historico(),
    Conta(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      body: IndexedStack(index: _index, children: _pages),
      bottomNavigationBar: NavFloating(
        currentIndex: _index,
        onTap: (i) => setState(() => _index = i),
      ),
    );
  }
}