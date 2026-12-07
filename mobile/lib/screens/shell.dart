import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/providers.dart';
import '../theme/app_theme.dart';
import 'assistant_screen.dart';
import 'home_screen.dart';
import 'orders_screen.dart';
import 'profile_screen.dart';
import 'stores_screen.dart';

/// Lets any screen switch bottom-nav tabs.
class ShellController extends InheritedWidget {
  final void Function(int index) go;
  const ShellController({super.key, required this.go, required super.child});
  static ShellController of(BuildContext c) => c.dependOnInheritedWidgetOfExactType<ShellController>()!;
  @override
  bool updateShouldNotify(covariant ShellController old) => false;
}

class MainShell extends StatefulWidget {
  const MainShell({super.key});
  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;
  static const _pages = [HomeScreen(), StoresScreen(), AssistantScreen(), OrdersScreen(), ProfileScreen()];
  static const _items = [
    (Icons.home_outlined, Icons.home_rounded, 'Home'),
    (Icons.storefront_outlined, Icons.storefront_rounded, 'Stores'),
    (Icons.chat_bubble_outline_rounded, Icons.chat_bubble_rounded, 'Assistant'),
    (Icons.receipt_long_outlined, Icons.receipt_long_rounded, 'Orders'),
    (Icons.person_outline_rounded, Icons.person_rounded, 'Profile'),
  ];

  @override
  void initState() {
    super.initState();
    // Firestore rules need a signed-in user, so (re)load the catalogue after each login.
    WidgetsBinding.instance.addPostFrameCallback((_) => context.read<CatalogProvider>().start());
  }

  void _go(int i) => setState(() => _index = i);

  @override
  Widget build(BuildContext context) => ShellController(
        go: _go,
        child: PopScope(
          canPop: _index == 0,
          onPopInvokedWithResult: (didPop, _) { if (!didPop) _go(0); },
          child: Scaffold(
            body: IndexedStack(index: _index, children: _pages),
            bottomNavigationBar: Container(
              decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: AppColors.border))),
              child: SafeArea(
                child: SizedBox(
                  height: 64,
                  child: Row(children: List.generate(_items.length, (i) {
                    final (off, on, label) = _items[i];
                    final active = i == _index;
                    return Expanded(child: Semantics(
                      selected: active, button: true, label: label,
                      child: InkWell(
                        onTap: () => _go(i),
                        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 260), curve: Curves.easeOut,
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
                            decoration: BoxDecoration(color: active ? AppColors.forest100 : Colors.transparent, borderRadius: BorderRadius.circular(12)),
                            child: Icon(active ? on : off, size: 22, color: active ? AppColors.forest : AppColors.muted),
                          ),
                          const SizedBox(height: 3),
                          Text(label, style: ui(10.5, weight: active ? FontWeight.w800 : FontWeight.w600, color: active ? AppColors.forest : AppColors.muted)),
                        ]),
                      ),
                    ));
                  })),
                ),
              ),
            ),
          ),
        ),
      );
}
