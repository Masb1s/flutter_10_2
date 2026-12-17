import 'package:flutter/material.dart';
import 'orders_screen.dart';
import 'products_screen.dart';
import 'stats_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: const [
          ProductsScreen(),
          OrdersScreen(),
          StatsScreen(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.inventory_2), label: 'Товари'),
          NavigationDestination(
              icon: Icon(Icons.receipt_long), label: 'Замовлення'),
          NavigationDestination(icon: Icon(Icons.bar_chart), label: 'Статистика'),
        ],
      ),
    );
  }
}