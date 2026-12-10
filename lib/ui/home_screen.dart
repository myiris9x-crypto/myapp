import 'package:flutter/material.dart';

import '../app_state.dart';
import '../core/calc.dart';
import '../core/catalog.dart';
import 'dashboard_screen.dart';
import 'entries_screen.dart';
import 'entry_form.dart';
import 'expenses_screen.dart';
import 'reports_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int tab = 0;

  Future<void> quickAdd() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (c) {
      final entries = AppScope.of(c).entries;
      final again = [for (final k in Kind.values) ...frequent(entries, k, max: 3)];
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                child: Text('What did you spend on today?', style: Theme.of(c).textTheme.titleLarge),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    for (final k in Kind.values) ...[
                      if (k != Kind.material) const SizedBox(width: 10),
                      Expanded(
                        child: AddKindButton(
                          k,
                          onTap: () {
                            Navigator.pop(c);
                            openForm(context, k);
                          },
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (again.isNotEmpty) ...[
                const SizedBox(height: 18),
                QuickAdd(again, beforeOpen: () => Navigator.pop(c)),
              ],
            ],
          ),
        ),
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    const titles = ['', 'Materials', 'Labour', 'Expenses', 'Reports'];
    return PopScope(
      canPop: tab == 0,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) setState(() => tab = 0);
      },
      child: Scaffold(
        appBar: AppBar(
          titleSpacing: 16,
          title: tab != 0
              ? Text(titles[tab])
              : Semantics(
                  button: true,
                  hint: 'Switch project',
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => chooseProject(context),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(child: Text(app.project.name, overflow: TextOverflow.ellipsis)),
                          const Icon(Icons.expand_more_rounded),
                        ],
                      ),
                    ),
                  ),
                ),
          actions: [
            IconButton(
              tooltip: 'Search',
              icon: const Icon(Icons.search_rounded),
              onPressed: () =>
                  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SearchScreen())),
            ),
            IconButton(
              tooltip: 'Settings',
              icon: const Icon(Icons.settings_outlined),
              onPressed: () => openSettings(context),
            ),
            const SizedBox(width: 6),
          ],
        ),
        // A new key per project resets filters and scroll when you switch.
        body: IndexedStack(
          key: ValueKey(app.project.id),
          index: tab,
          children: [
            DashboardView(openTab: (i) => setState(() => tab = i)),
            const EntriesView(kind: Kind.material),
            const EntriesView(kind: Kind.labour),
            const ExpensesView(),
            const ReportsView(),
          ],
        ),
        floatingActionButton: FloatingActionButton(
          tooltip: 'Add expense',
          backgroundColor: Theme.of(context).colorScheme.primary,
          foregroundColor: Theme.of(context).colorScheme.onPrimary,
          onPressed: quickAdd,
          child: const Icon(Icons.add_rounded, size: 30),
        ),
        bottomNavigationBar: MediaQuery.withNoTextScaling(
          child: NavigationBar(
            selectedIndex: tab,
            onDestinationSelected: (i) => setState(() => tab = i),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.space_dashboard_outlined),
                selectedIcon: Icon(Icons.space_dashboard_rounded),
                label: 'Dashboard',
              ),
              NavigationDestination(
                icon: Icon(Icons.inventory_2_outlined),
                selectedIcon: Icon(Icons.inventory_2_rounded),
                label: 'Materials',
              ),
              NavigationDestination(
                icon: Icon(Icons.engineering_outlined),
                selectedIcon: Icon(Icons.engineering_rounded),
                label: 'Labour',
              ),
              NavigationDestination(
                icon: Icon(Icons.receipt_long_outlined),
                selectedIcon: Icon(Icons.receipt_long_rounded),
                label: 'Expenses',
              ),
              NavigationDestination(
                icon: Icon(Icons.insights_outlined),
                selectedIcon: Icon(Icons.insights_rounded),
                label: 'Reports',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
