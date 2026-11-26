import 'dart:math';

import 'package:flutter/material.dart';

import '../../config/app_theme.dart';
import '../../services/api_service.dart';
import '../../utils/formatters.dart';
import '../../widgets/common.dart';
import 'admin_menu_screen.dart';
import 'admin_orders_screen.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});
  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  Map<String, dynamic>? _stats;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final s = await ApiService.instance.adminStats();
      if (!mounted) return;
      setState(() {
        _stats = s;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  Future<void> _open(Widget page) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final s = _stats;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Dashboard'),
        actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh))],
      ),
      body: s == null
          ? (_error != null
              ? ErrorRetry(message: _error!, onRetry: _load)
              : const Center(child: CircularProgressIndicator()))
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  GridView.count(
                    crossAxisCount: MediaQuery.of(context).size.width > 700 ? 4 : 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 1.55,
                    children: [
                      _stat('Today\'s revenue', money(s['today_revenue'] as num),
                          Icons.trending_up, Colors.green),
                      _stat('Today\'s orders', '${s['today_orders']}', Icons.receipt, Colors.blue),
                      _stat('Active orders', '${s['active_orders']}',
                          Icons.local_fire_department, Colors.orange),
                      _stat('Total revenue', money(s['total_revenue'] as num),
                          Icons.account_balance_wallet, AppColors.primary),
                      _stat('All orders', '${s['total_orders']}', Icons.inventory, Colors.indigo),
                      _stat('Customers', '${s['total_customers']}', Icons.people, Colors.teal),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => _open(const AdminOrdersScreen()),
                        icon: const Icon(Icons.receipt_long),
                        label: const Text('Manage Orders'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => _open(const AdminMenuScreen()),
                        style: ElevatedButton.styleFrom(backgroundColor: Colors.blueGrey.shade700),
                        icon: const Icon(Icons.restaurant_menu),
                        label: Text('Menu (${s['total_foods']})'),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 14),
                  SectionCard(
                    title: 'Revenue — last 7 days',
                    child: _RevenueChart(
                        data: (s['revenue_last_7_days'] as List).cast<Map<String, dynamic>>()),
                  ),
                  const SizedBox(height: 14),
                  SectionCard(
                    title: 'Orders by status',
                    child: (s['orders_by_status'] as List).isEmpty
                        ? const Text('No orders yet')
                        : Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: (s['orders_by_status'] as List).map((e) {
                              final info = OrderStatusInfo.of(e['status'] as String);
                              return Chip(
                                avatar: Icon(info.icon, size: 16, color: info.color),
                                label: Text('${info.label}: ${e['count']}'),
                              );
                            }).toList(),
                          ),
                  ),
                  const SizedBox(height: 14),
                  SectionCard(
                    title: 'Best sellers',
                    child: (s['top_items'] as List).isEmpty
                        ? const Text('No sales yet')
                        : Column(
                            children: (s['top_items'] as List).asMap().entries.map((e) {
                              final item = e.value as Map<String, dynamic>;
                              return ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: CircleAvatar(
                                  backgroundColor: AppColors.primaryLight,
                                  child: Text('#${e.key + 1}',
                                      style: const TextStyle(
                                          color: AppColors.primary, fontWeight: FontWeight.w800)),
                                ),
                                title: Text(item['name'] as String),
                                subtitle: Text('${item['qty']} sold'),
                                trailing: Text(money(item['revenue'] as num),
                                    style: const TextStyle(fontWeight: FontWeight.w700)),
                              );
                            }).toList(),
                          ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _stat(String label, String value, IconData icon, Color color) => Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
                child: Icon(icon, color: color, size: 20),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(value,
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
              ),
              Text(label, style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
            ],
          ),
        ),
      );
}

/// Dependency-free bar chart.
class _RevenueChart extends StatelessWidget {
  final List<Map<String, dynamic>> data;
  const _RevenueChart({required this.data});

  @override
  Widget build(BuildContext context) {
    final values = data.map((d) => (d['revenue'] as num).toDouble()).toList();
    final peak = values.isEmpty ? 1.0 : max(values.reduce(max), 1.0);
    return SizedBox(
      height: 170,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: List.generate(data.length, (i) {
          final v = values[i];
          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                Text(v == 0 ? '' : '${(v / 1000).toStringAsFixed(1)}k',
                    style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 500),
                  height: max(4.0, 120 * v / peak),
                  decoration: BoxDecoration(
                    color: i == data.length - 1
                        ? AppColors.primary
                        : AppColors.primary.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
                const SizedBox(height: 6),
                Text(shortDay(data[i]['date'] as String),
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
              ]),
            ),
          );
        }),
      ),
    );
  }
}
