import 'package:flutter/material.dart';

import '../app_state.dart';
import '../core/dates.dart';
import '../core/models.dart';
import '../core/money.dart';
import '../data/backup.dart';
import 'theme.dart';
import 'widgets.dart';

void openSettings(BuildContext context) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SettingsScreen()));

Future<void> editProject(BuildContext context, [Project? p]) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ProjectForm(project: p)));

/// Bottom sheet for switching between projects.
Future<void> chooseProject(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  builder: (c) {
    final app = AppScope.of(c);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: Text('Your projects', style: Theme.of(c).textTheme.titleLarge),
            ),
            for (final p in app.projects)
              ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                selected: p.id == app.project.id,
                leading: Icon(p.id == app.project.id ? Icons.check_circle_rounded : Icons.home_work_rounded),
                title: Text(
                  p.name,
                  style: const TextStyle(fontFamily: 'Mukta', fontSize: 17, fontWeight: FontWeight.w600),
                ),
                trailing: IconButton(
                  tooltip: 'Edit ${p.name}',
                  icon: const Icon(Icons.edit_rounded, size: 20),
                  onPressed: () {
                    Navigator.pop(c);
                    editProject(context, p);
                  },
                ),
                onTap: () {
                  Navigator.pop(c);
                  app.switchTo(p.id);
                },
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 12, 8, 0),
              child: OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(c);
                  editProject(context);
                },
                icon: const Icon(Icons.add_rounded),
                label: const Text('New project'),
              ),
            ),
          ],
        ),
      ),
    );
  },
);

class ProjectForm extends StatefulWidget {
  const ProjectForm({super.key, this.project, this.welcome = false});
  final Project? project;
  final bool welcome;
  @override
  State<ProjectForm> createState() => _ProjectFormState();
}

class _ProjectFormState extends State<ProjectForm> {
  final form = GlobalKey<FormState>();
  late final name = TextEditingController(text: widget.project?.name ?? (widget.welcome ? 'My Home Construction' : ''));
  late final budget = TextEditingController(text: _opt(widget.project?.budget));
  late final limit = TextEditingController(text: _opt(widget.project?.dailyLimit));
  bool busy = false;

  static String _opt(int? v) => v == null || v == 0 ? '' : moneyInput(v);

  @override
  void dispose() {
    name.dispose();
    budget.dispose();
    limit.dispose();
    super.dispose();
  }

  String? _money(String? v) =>
      v!.trim().isEmpty || parseMoney(v) != null ? null : 'Enter numbers only, for example 1500000';

  Future<void> save() async {
    if (busy || !form.currentState!.validate()) return;
    setState(() => busy = true);
    final old = widget.project, app = AppScope.read(context), nav = Navigator.of(context);
    await app.saveProject(
      Project(
        id: old?.id ?? newId(),
        name: name.text.trim(),
        budget: parseMoney(budget.text) ?? 0,
        dailyLimit: parseMoney(limit.text) ?? 0,
        created: old?.created,
      ),
      open: old == null,
    );
    if (!widget.welcome) nav.pop();
  }

  Future<void> remove() async {
    final app = AppScope.read(context), nav = Navigator.of(context), p = widget.project!;
    final n = (await app.store.entries(p.id)).length;
    if (!mounted) return;
    if (!await confirm(
      context,
      'Delete ${p.name}?',
      'This deletes the project and all $n of its entries. This cannot be undone.',
      'Delete project',
    )) {
      return;
    }
    nav.pop();
    await app.deleteProject(p);
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.welcome, text = Theme.of(context).textTheme, muted = Palette.of(context).muted;
    final body = Form(
      key: form,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: ListView(
            padding: EdgeInsets.fromLTRB(20, w ? 48 : 12, 20, 32),
            children: [
              if (w) ...[
                Align(
                  alignment: Alignment.centerLeft,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: Image.asset('assets/icon.png', width: 76),
                  ),
                ),
                const SizedBox(height: 20),
                Text('Know what your house is costing you', style: text.headlineMedium),
                const SizedBox(height: 6),
                Text(
                  'Write down materials, labour and other costs each day. Everything is saved on your phone and works without internet.',
                  style: text.bodyLarge?.copyWith(color: muted),
                ),
                const SizedBox(height: 26),
              ],
              TextFormField(
                controller: name,
                maxLength: 60,
                textCapitalization: TextCapitalization.words,
                validator: (v) => v!.trim().isEmpty ? 'Enter a project name' : null,
                decoration: const InputDecoration(labelText: 'Project name', counterText: ''),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: budget,
                validator: _money,
                keyboardType: TextInputType.number,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: 'Total budget (optional)',
                  prefixText: '₹ ',
                  helperText: (parseMoney(budget.text) ?? 0) > 0
                      ? rupees(parseMoney(budget.text)!)
                      : 'You can add this later',
                ),
              ),
              if (!w) ...[
                const SizedBox(height: 14),
                TextFormField(
                  controller: limit,
                  validator: _money,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Daily spending alert (optional)',
                    prefixText: '₹ ',
                    helperText: 'You see a warning when a day’s spending goes above this',
                  ),
                ),
              ],
              const SizedBox(height: 22),
              FilledButton(
                onPressed: busy ? null : save,
                child: Text(
                  w
                      ? 'Start'
                      : widget.project == null
                      ? 'Create project'
                      : 'Save changes',
                ),
              ),
              if (w) ...[
                const SizedBox(height: 10),
                TextButton(onPressed: () => restoreFromFile(context), child: const Text('I have a backup to restore')),
              ],
              if (widget.project != null && AppScope.of(context).projects.length > 1) ...[
                const SizedBox(height: 14),
                TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
                  onPressed: remove,
                  icon: const Icon(Icons.delete_outline_rounded),
                  label: const Text('Delete this project'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
    return Scaffold(
      appBar: w ? null : AppBar(title: Text(widget.project == null ? 'New project' : 'Edit project')),
      body: SafeArea(child: body),
    );
  }
}

Future<void> restoreFromFile(BuildContext context) async {
  final app = AppScope.read(context), messenger = ScaffoldMessenger.of(context);
  void say(String s) => messenger
    ..clearSnackBars()
    ..showSnackBar(SnackBar(content: Text(s)));
  try {
    final bytes = await app.device.pickFile();
    if (bytes == null) return;
    final b = readBackup(bytes);
    var replace = true;
    if (app.projects.isNotEmpty) {
      if (!context.mounted) return;
      final choice = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Restore this backup?'),
          content: Text(
            'Made on ${dayLabel(b.createdAt)}. It has ${b.projects.length} '
            '${b.projects.length == 1 ? 'project' : 'projects'} and ${b.entries.length} entries.\n\n'
            'Combine keeps what is on this phone and adds what is missing.\n\n'
            'Replace removes what is on this phone first. You can undo it from Settings.',
          ),
          actionsOverflowButtonSpacing: 4,
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Replace')),
            FilledButton(onPressed: () => Navigator.pop(c, false), child: const Text('Combine')),
          ],
        ),
      );
      if (choice == null) return;
      replace = choice;
    }
    await app.restore(b, replace: replace);
    say('Backup restored');
  } on BackupError catch (e) {
    say(e.message);
  } catch (_) {
    say('Could not restore. Your records were not changed.');
  }
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context), text = Theme.of(context).textTheme, muted = Palette.of(context).muted;
    const title = TextStyle(fontFamily: 'Mukta', fontSize: 17, fontWeight: FontWeight.w600);
    Widget head(String s) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 22, 4, 8),
      child: Text(s, style: text.titleMedium),
    );
    Widget tile(IconData i, String t, String s, void Function(BuildContext) tap) => Builder(
      builder: (c) => ListTile(
        leading: Icon(i),
        title: Text(t, style: title),
        subtitle: Text(
          s,
          style: TextStyle(fontFamily: 'Mukta', fontSize: 14.5, color: muted),
        ),
        onTap: () => tap(c),
      ),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
            children: [
              head('Project'),
              Panel(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    tile(
                      Icons.tune_rounded,
                      app.project.name,
                      '${app.project.budget == 0 ? 'No budget set' : 'Budget ${rupees(app.project.budget)}'}, '
                      '${app.project.dailyLimit == 0 ? 'no daily alert' : 'daily alert at ${rupees(app.project.dailyLimit)}'}',
                      (c) => editProject(c, app.project),
                    ),
                    const Divider(indent: 56),
                    tile(
                      Icons.home_work_rounded,
                      'Switch or add a project',
                      '${app.projects.length} ${app.projects.length == 1 ? 'project' : 'projects'}',
                      chooseProject,
                    ),
                  ],
                ),
              ),
              head('Backup'),
              Panel(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    tile(
                      Icons.backup_rounded,
                      'Save a backup',
                      'To Google Drive, iCloud, WhatsApp or Files. '
                          '${app.lastBackup == null ? 'No backup yet' : 'Last one: ${dayLabel(app.lastBackup!)}'}',
                      (c) async {
                        try {
                          final ok = await app.backup(originOf(c));
                          if (c.mounted && ok) toast(c, 'Backup file shared');
                        } catch (_) {
                          if (c.mounted) toast(c, 'Could not make the backup. Check that your phone has free storage.');
                        }
                      },
                    ),
                    const Divider(indent: 56),
                    tile(
                      Icons.settings_backup_restore_rounded,
                      'Restore a backup',
                      'Choose a backup file you saved earlier',
                      restoreFromFile,
                    ),
                    if (app.canUndoRestore) ...[
                      const Divider(indent: 56),
                      tile(Icons.undo_rounded, 'Undo last restore', 'Go back to the records you had before it', (
                        c,
                      ) async {
                        if (await confirm(
                          c,
                          'Undo the last restore?',
                          'Your records go back to how they were just before it. Anything added since then is removed.',
                          'Undo restore',
                        )) {
                          await app.undoRestore();
                          if (c.mounted) toast(c, 'Restore undone');
                        }
                      }),
                    ],
                  ],
                ),
              ),
              head('Appearance'),
              SegmentedButton<ThemeMode>(
                showSelectedIcon: false,
                style: SegmentedButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  textStyle: const TextStyle(fontFamily: 'Mukta', fontSize: 16, fontWeight: FontWeight.w600),
                ),
                segments: const [
                  ButtonSegment(value: ThemeMode.system, label: Text('Automatic')),
                  ButtonSegment(value: ThemeMode.light, label: Text('Light')),
                  ButtonSegment(value: ThemeMode.dark, label: Text('Dark')),
                ],
                selected: {app.themeMode},
                onSelectionChanged: (s) => app.setTheme(s.first),
              ),
              const SizedBox(height: 28),
              Text(
                'Nirmaan Khata 1.0.0',
                textAlign: TextAlign.center,
                style: TextStyle(color: muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
