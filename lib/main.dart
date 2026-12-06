import 'package:material_ui/material_ui.dart';
import 'models/drogabit_models.dart';
import 'services/atualizacao.dart';
import 'services/drogabit_controller.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final controller = DrogaBitController();
  controller.initialize();
  runApp(DrogaBitApp(controller: controller));
}

class DrogaBitApp extends StatelessWidget {
  final DrogaBitController controller;

  const DrogaBitApp({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final seedColor = Color(controller.activeProfile.colorHex);
        return MaterialApp(
          title: 'DrogaBit',
          debugShowCheckedModeBanner: false,
          themeMode: controller.themeMode,
          theme: ThemeData(
            useMaterial3: true,
            colorScheme: ColorScheme.fromSeed(
              seedColor: seedColor,
              brightness: Brightness.light,
            ),
            scaffoldBackgroundColor: const Color(0xFFF6F8FA),
            cardTheme: CardThemeData(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
            ),
          ),
          darkTheme: ThemeData(
            useMaterial3: true,
            colorScheme: ColorScheme.fromSeed(
              seedColor: seedColor,
              brightness: Brightness.dark,
            ),
            scaffoldBackgroundColor: const Color(0xFF111418),
            cardTheme: CardThemeData(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: Color(0xFF28303B)),
              ),
            ),
          ),
          home: DrogaBitAdaptiveShell(controller: controller),
        );
      },
    );
  }
}

class DrogaBitAdaptiveShell extends StatefulWidget {
  final DrogaBitController controller;

  const DrogaBitAdaptiveShell({super.key, required this.controller});

  @override
  State<DrogaBitAdaptiveShell> createState() => _DrogaBitAdaptiveShellState();
}

class _DrogaBitAdaptiveShellState extends State<DrogaBitAdaptiveShell> {
  int _selectedIndex = 0;
  String? _selectedTreatmentIdForTablet;

  DrogaBitController get c => widget.controller;

  @override
  void initState() {
    super.initState();
    Atualizacao.instancia.verificar();
  }

  @override
  Widget build(BuildContext context) {
    if (c.isVaultLocked) {
      return _buildBiometricVaultLockScreen(context);
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isTablet = constraints.maxWidth >= 600;
        final interactions = c.activeDrugInteractions;
        final lowStock = c.lowStockMedications;
        final treatmentBadgeCount = interactions.length + lowStock.length;

        final pages = <Widget>[
          _buildTodayTab(context, isTablet),
          _buildTreatmentTab(context, isTablet),
          _buildProgressTab(context, isTablet),
          _buildTeamAndProfilesTab(context, isTablet),
        ];

        return Scaffold(
          appBar: _buildTopAppBar(context),
          body: isTablet
              ? Row(
                  children: [
                    NavigationRail(
                      selectedIndex: _selectedIndex,
                      onDestinationSelected: (idx) =>
                          setState(() => _selectedIndex = idx),
                      labelType: NavigationRailLabelType.all,
                      leading: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: FloatingActionButton.small(
                          heroTag: 'fab_rail',
                          tooltip: 'Adicionar ou Registro Avulso',
                          onPressed: () => _showQuickActionMenu(context),
                          child: const Icon(Icons.add),
                        ),
                      ),
                      destinations: [
                        const NavigationRailDestination(
                          icon: Icon(Icons.today_outlined),
                          selectedIcon: Icon(Icons.today),
                          label: Text('Hoje'),
                        ),
                        NavigationRailDestination(
                          icon: Badge(
                            isLabelVisible: treatmentBadgeCount > 0,
                            label: Text('$treatmentBadgeCount'),
                            child: const Icon(Icons.medication_outlined),
                          ),
                          selectedIcon: Badge(
                            isLabelVisible: treatmentBadgeCount > 0,
                            label: Text('$treatmentBadgeCount'),
                            child: const Icon(Icons.medication),
                          ),
                          label: const Text('Tratamento'),
                        ),
                        const NavigationRailDestination(
                          icon: Icon(Icons.insights_outlined),
                          selectedIcon: Icon(Icons.insights),
                          label: Text('Progresso'),
                        ),
                        const NavigationRailDestination(
                          icon: Icon(Icons.groups_outlined),
                          selectedIcon: Icon(Icons.groups),
                          label: Text('Equipe & Perfis'),
                        ),
                      ],
                    ),
                    const VerticalDivider(width: 1),
                    Expanded(child: pages[_selectedIndex]),
                  ],
                )
              : pages[_selectedIndex],
          bottomNavigationBar: isTablet
              ? null
              : NavigationBar(
                  selectedIndex: _selectedIndex,
                  onDestinationSelected: (idx) =>
                      setState(() => _selectedIndex = idx),
                  destinations: [
                    const NavigationDestination(
                      icon: Icon(Icons.today_outlined),
                      selectedIcon: Icon(Icons.today),
                      label: 'Hoje',
                    ),
                    NavigationDestination(
                      icon: Badge(
                        isLabelVisible: treatmentBadgeCount > 0,
                        label: Text('$treatmentBadgeCount'),
                        child: const Icon(Icons.medication_outlined),
                      ),
                      selectedIcon: Badge(
                        isLabelVisible: treatmentBadgeCount > 0,
                        label: Text('$treatmentBadgeCount'),
                        child: const Icon(Icons.medication),
                      ),
                      label: 'Tratamento',
                    ),
                    const NavigationDestination(
                      icon: Icon(Icons.insights_outlined),
                      selectedIcon: Icon(Icons.insights),
                      label: 'Progresso',
                    ),
                    const NavigationDestination(
                      icon: Icon(Icons.groups_outlined),
                      selectedIcon: Icon(Icons.groups),
                      label: 'Equipe & Perfis',
                    ),
                  ],
                ),
          floatingActionButton: isTablet
              ? null
              : FloatingActionButton.extended(
                  onPressed: () => _showQuickActionMenu(context),
                  icon: const Icon(Icons.add),
                  label: Text(
                    _selectedIndex == 0
                        ? 'Registro Avulso'
                        : _selectedIndex == 1
                            ? 'Novo Tratamento'
                            : 'Ação Rápida',
                  ),
                ),
        );
      },
    );
  }

  // ===========================================================================
  // TELA DE BLOQUEIO DO COFRE BIOMÉTRICO / PIN LOCAL
  // ===========================================================================
  Widget _buildBiometricVaultLockScreen(BuildContext context) {
    final pinCtrl = TextEditingController();
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircleAvatar(
                      radius: 34,
                      backgroundColor: scheme.primaryContainer,
                      child: Icon(
                        Icons.fingerprint,
                        size: 40,
                        color: scheme.onPrimaryContainer,
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Cofre Biométrico DrogaBit',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 20,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Seus dados clínicos estão protegidos localmente no aparelho.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () async {
                          final unlocked =
                              await c.unlockWithBiometricsOrDeviceCredential();
                          if (!unlocked && context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Autenticação cancelada. Você também pode usar seu PIN abaixo.',
                                ),
                              ),
                            );
                          }
                        },
                        icon: const Icon(Icons.fingerprint),
                        label: const Text('Desbloquear com Digital / Aparelho'),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: pinCtrl,
                      obscureText: true,
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      decoration: const InputDecoration(
                        labelText: 'Ou digite o PIN do Cofre',
                        border: OutlineInputBorder(),
                      ),
                      onSubmitted: (val) async {
                        final ok = await c.unlockWithPin(val);
                        if (!ok && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('PIN incorreto.')),
                          );
                        }
                      },
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: () async {
                          final ok = await c.unlockWithPin(pinCtrl.text);
                          if (!ok && context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('PIN incorreto.')),
                            );
                          }
                        },
                        child: const Text('Entrar com PIN'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  PreferredSizeWidget _buildTopAppBar(BuildContext context) {
    final profile = c.activeProfile;
    final scheme = Theme.of(context).colorScheme;
    return AppBar(
      titleSpacing: 16,
      title: Row(
        children: [
          Icon(
            Icons.medication_liquid,
            color: scheme.primary,
            size: 24,
          ),
          const SizedBox(width: 8),
          const Text(
            'DrogaBit',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 19,
            ),
          ),
        ],
      ),
      actions: [
        PopupMenuButton<String>(
          tooltip: 'Trocar Perfil',
          icon: CircleAvatar(
            radius: 14,
            backgroundColor: Color(profile.colorHex),
            child: Text(
              profile.name.substring(0, 1).toUpperCase(),
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
          ),
          onSelected: (val) {
            if (val == '__new__') {
              _showEditProfileDialog(context);
            } else {
              c.setActiveProfile(val);
            }
          },
          itemBuilder: (ctx) => [
            ...c.profiles.map(
              (p) => PopupMenuItem<String>(
                value: p.id,
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 12,
                      backgroundColor: Color(p.colorHex),
                      child: Text(
                        p.name.substring(0, 1).toUpperCase(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '${p.name} (${p.relationship})',
                        style: TextStyle(
                          fontWeight: p.id == profile.id
                              ? FontWeight.bold
                              : FontWeight.normal,
                        ),
                      ),
                    ),
                    if (p.id == profile.id) const Icon(Icons.check, size: 18),
                  ],
                ),
              ),
            ),
            const PopupMenuDivider(),
            const PopupMenuItem<String>(
              value: '__new__',
              child: Row(
                children: [
                  Icon(Icons.person_add_alt_1, size: 18),
                  SizedBox(width: 10),
                  Text('Adicionar Familiar / Perfil'),
                ],
              ),
            ),
          ],
        ),
        IconButton(
          tooltip: 'Alternar Modo Claro / Escuro',
          icon: Icon(
            c.themeMode == ThemeMode.dark
                ? Icons.light_mode
                : Icons.dark_mode_outlined,
          ),
          onPressed: () {
            final next = c.themeMode == ThemeMode.dark
                ? ThemeMode.light
                : ThemeMode.dark;
            c.setThemeMode(next);
          },
        ),
      ],
    );
  }

  // ===========================================================================
  // ABA 1: HOJE (SIMPLIFICADA — APENAS DATA, HORÁRIO, REMÉDIO E TOMAR/PULAR)
  // ===========================================================================
  Widget _buildTodayTab(BuildContext context, bool isTablet) {
    final selectedDate = c.selectedDate;
    final grouped = c.groupedTasksForDate(selectedDate);

    return ListView(
      padding: EdgeInsets.symmetric(
        horizontal: isTablet ? 28 : 16,
        vertical: 10,
      ),
      children: [
        _buildSimpleDateHeader(context),
        ListenableBuilder(
          listenable: Atualizacao.instancia,
          builder: (context, _) {
            final nova = Atualizacao.instancia.aviso;
            if (nova == null) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(top: 10),
              child: _buildUpdateNoticeCard(context, nova),
            );
          },
        ),
        const SizedBox(height: 10),
        if (grouped.isEmpty)
          _buildEmptyTodayCard(context)
        else
          ...grouped.entries.map(
            (entry) => _buildTimeSlotCard(
              context,
              scheduledTime: entry.key,
              tasks: entry.value,
            ),
          ),
        const SizedBox(height: 88),
      ],
    );
  }

  Widget _buildUpdateNoticeCard(BuildContext context, VersaoPublicada versao) {
    final cores = Theme.of(context).colorScheme;
    return Card(
      color: cores.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.system_update, color: cores.onPrimaryContainer),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Nova versão do DrogaBit: ${versao.versao}',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          color: cores.onPrimaryContainer,
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(left: 36, top: 4, right: 8),
              child: Text(
                'Baixe o arquivo e toque em Atualizar. Seus medicamentos e registros continuam salvos no celular.',
                style: TextStyle(color: cores.onPrimaryContainer, fontSize: 13),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: Atualizacao.instancia.dispensar,
                  child: const Text('Agora não'),
                ),
                const SizedBox(width: 4),
                FilledButton.icon(
                  icon: const Icon(Icons.download, size: 18),
                  label: const Text('Baixar atualização'),
                  onPressed: () async {
                    final ok = await Atualizacao.instancia.abrirDownload(versao);
                    if (!ok && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Não foi possível abrir o navegador para baixar a atualização.',
                          ),
                        ),
                      );
                    }
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSimpleDateHeader(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final sel = c.selectedDate;
    final isToday = DrogaBitController.formatDateKey(sel) ==
        DrogaBitController.formatDateKey(today);

    return Row(
      children: [
        IconButton(
          tooltip: 'Dia anterior',
          icon: const Icon(Icons.chevron_left),
          onPressed: () =>
              c.setSelectedDate(sel.subtract(const Duration(days: 1))),
        ),
        Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: sel,
                firstDate: DateTime(2020),
                lastDate: DateTime(2035),
              );
              if (picked != null) {
                c.setSelectedDate(picked);
              }
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.calendar_today, size: 16),
                  const SizedBox(width: 8),
                  Text(
                    isToday
                        ? 'Hoje, ${DrogaBitController.formatDateBr(sel)}'
                        : DrogaBitController.formatDateBr(sel),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (!isToday)
          TextButton(
            onPressed: () => c.setSelectedDate(today),
            child: const Text('Hoje'),
          ),
        IconButton(
          tooltip: 'Próximo dia',
          icon: const Icon(Icons.chevron_right),
          onPressed: () => c.setSelectedDate(sel.add(const Duration(days: 1))),
        ),
      ],
    );
  }

  Widget _buildEmptyTodayCard(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          children: [
            const Icon(
              Icons.check_circle_outline,
              size: 48,
              color: Color(0xFF007991),
            ),
            const SizedBox(height: 12),
            const Text(
              'Nenhum lembrete para esta data',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: () => _showAddOrEditTreatmentSheet(context),
              icon: const Icon(Icons.add),
              label: const Text('Novo Remédio'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTimeSlotCard(
    BuildContext context, {
    required String scheduledTime,
    required List<ScheduledTaskInstance> tasks,
  }) {
    final allConfirmed =
        tasks.every((t) => t.status == TaskResolutionStatus.confirmed);

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.schedule,
                  size: 18,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 6),
                Text(
                  scheduledTime,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                const Spacer(),
                if (!allConfirmed && tasks.length > 1)
                  TextButton(
                    onPressed: () => c.confirmAllForTimeSlot(scheduledTime),
                    child: const Text('Tomar todos'),
                  ),
              ],
            ),
            const Divider(height: 14),
            ...tasks.map((task) => _buildTaskRow(context, task)),
          ],
        ),
      ),
    );
  }

  Widget _buildTaskRow(BuildContext context, ScheduledTaskInstance task) {
    final item = task.item;
    final log = task.logEntry;
    final status = task.status;
    final effDose = task.effectiveDose;

    Color statusColor;
    String statusText;
    switch (status) {
      case TaskResolutionStatus.confirmed:
        statusColor = const Color(0xFF00995C);
        statusText = 'Tomado';
        if (log?.value1 != null && log?.value2 != null) {
          statusText =
              '${log!.value1!.toStringAsFixed(0)}/${log.value2!.toStringAsFixed(0)} mmHg';
        } else if (log?.value1 != null &&
            item.category == TreatmentCategory.measurement) {
          statusText = '${log!.value1!.toStringAsFixed(0)} ${item.unit}';
        }
        break;
      case TaskResolutionStatus.snoozed:
        statusColor = const Color(0xFFD97706);
        statusText = 'Adiado (${log?.snoozedUntilTime ?? ""})';
        break;
      case TaskResolutionStatus.skipped:
        statusColor = const Color(0xFFDC2626);
        statusText = 'Pulado';
        break;
      case TaskResolutionStatus.pending:
        statusColor = Theme.of(context).colorScheme.onSurfaceVariant;
        statusText =
            '${effDose.toStringAsFixed(effDose % 1 == 0 ? 0 : 1)} ${item.unit}';
        break;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                    decoration: status == TaskResolutionStatus.skipped
                        ? TextDecoration.lineThrough
                        : null,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  statusText,
                  style: TextStyle(
                    fontSize: 13,
                    color: statusColor,
                    fontWeight: status == TaskResolutionStatus.pending
                        ? FontWeight.normal
                        : FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          if (status == TaskResolutionStatus.pending ||
              status == TaskResolutionStatus.snoozed) ...[
            FilledButton.tonal(
              onPressed: () => _handleConfirmTaskInteraction(context, task),
              child: const Text('Tomar'),
            ),
            const SizedBox(width: 6),
            TextButton(
              onPressed: () => c.skipTask(
                item: item,
                scheduledTime: task.scheduledTime,
                reason: 'Pulado',
              ),
              child: const Text('Pular'),
            ),
          ] else ...[
            TextButton.icon(
              onPressed: () => c.undoTask(
                item: item,
                scheduledTime: task.scheduledTime,
              ),
              icon: const Icon(Icons.undo, size: 16),
              label: const Text('Desfazer'),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _handleConfirmTaskInteraction(
    BuildContext context,
    ScheduledTaskInstance task,
  ) async {
    final item = task.item;

    if (item.isInjectable) {
      final recommended = c.recommendedNextInjectionSite;
      String selectedZone = recommended.code;
      final confirmedZone = await showDialog<String>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setStateDialog) => AlertDialog(
            title: const Text('Rodízio de Local de Injeção'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF007991).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.auto_awesome,
                          color: Color(0xFF007991),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Sugestão descansada: ${recommended.labelPt}',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: selectedZone,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Local aplicado',
                      border: OutlineInputBorder(),
                    ),
                    items: InjectionSiteDefinition.allZones
                        .map(
                          (z) => DropdownMenuItem(
                            value: z.code,
                            child: Text('${z.bodyArea}: ${z.labelPt}'),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setStateDialog(() => selectedZone = v);
                    },
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, selectedZone),
                child: const Text('Confirmar Aplicação'),
              ),
            ],
          ),
        ),
      );

      if (confirmedZone != null) {
        await c.confirmTask(
          item: item,
          scheduledTime: task.scheduledTime,
          injectionSiteCode: confirmedZone,
        );
      }
      return;
    }

    if (item.category == TreatmentCategory.measurement) {
      await _showRecordMeasurementDialog(
        context,
        item: item,
        scheduledTime: task.scheduledTime,
      );
      return;
    }

    if (item.category == TreatmentCategory.symptom) {
      await _showRecordSymptomDialog(
        context,
        item: item,
        scheduledTime: task.scheduledTime,
      );
      return;
    }

    await c.confirmTask(
      item: item,
      scheduledTime: task.scheduledTime,
    );
  }

  Future<void> _showRecordMeasurementDialog(
    BuildContext context, {
    required TreatmentItem item,
    required String scheduledTime,
  }) async {
    final isBloodPressure = item.unit.toLowerCase().contains('mmhg') ||
        item.name.toLowerCase().contains('pressão');
    final c1 = TextEditingController(text: isBloodPressure ? '122' : '95');
    final c2 = TextEditingController(text: '78');
    final c3 = TextEditingController(text: '68');

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Registrar ${item.name}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isBloodPressure) ...[
              TextField(
                controller: c1,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Pressão Sistólica (Máxima - mmHg)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: c2,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Pressão Diastólica (Mínima - mmHg)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: c3,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Frequência Cardíaca / Pulso (bpm)',
                  border: OutlineInputBorder(),
                ),
              ),
            ] else ...[
              TextField(
                controller: c1,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: 'Valor (${item.unit})',
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Salvar Medição'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final v1 = double.tryParse(c1.text.replaceAll(',', '.')) ?? 0;
      final v2 = isBloodPressure
          ? (double.tryParse(c2.text.replaceAll(',', '.')) ?? 80)
          : null;
      final v3 = isBloodPressure
          ? (double.tryParse(c3.text.replaceAll(',', '.')) ?? 70)
          : null;
      await c.confirmTask(
        item: item,
        scheduledTime: scheduledTime,
        value1: v1,
        value2: v2,
        value3: v3,
      );
    }
  }

  Future<void> _showRecordSymptomDialog(
    BuildContext context, {
    required TreatmentItem item,
    required String scheduledTime,
  }) async {
    int mood = 4;
    final selectedSymptoms = <String>{};
    const allSymptoms = [
      'Sem sintomas',
      'Dor de cabeça',
      'Fadiga / Cansaço',
      'Tontura',
      'Náusea',
      'Insônia',
      'Ansiedade',
      'Dor muscular',
    ];

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDialog) => AlertDialog(
          title: const Text('Check-up de Humor e Sintomas'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Como você está se sentindo agora?',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(value: 1, label: Text('😣')),
                    ButtonSegment(value: 2, label: Text('😕')),
                    ButtonSegment(value: 3, label: Text('😐')),
                    ButtonSegment(value: 4, label: Text('🙂')),
                    ButtonSegment(value: 5, label: Text('😄')),
                  ],
                  selected: {mood},
                  onSelectionChanged: (s) =>
                      setStateDialog(() => mood = s.first),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Sintomas percebidos:',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: allSymptoms.map((sym) {
                    final isSel = selectedSymptoms.contains(sym);
                    return FilterChip(
                      label: Text(sym),
                      selected: isSel,
                      onSelected: (v) {
                        setStateDialog(() {
                          if (v) {
                            selectedSymptoms.add(sym);
                          } else {
                            selectedSymptoms.remove(sym);
                          }
                        });
                      },
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Registrar'),
            ),
          ],
        ),
      ),
    );

    if (ok == true) {
      await c.confirmTask(
        item: item,
        scheduledTime: scheduledTime,
        moodScore: mood,
        symptoms: selectedSymptoms.toList(),
      );
    }
  }

  // ===========================================================================
  // ABA 2: TRATAMENTO (MASTER-DETAIL EM TABLETS, INTERAÇÕES, OTIMIZADOR, DESMAME)
  // ===========================================================================
  Widget _buildTreatmentTab(BuildContext context, bool isTablet) {
    final items = c.activeProfileTreatments;
    final interactions = c.activeDrugInteractions;

    if (isTablet && items.isNotEmpty) {
      final selectedItem = items.firstWhere(
        (t) => t.id == _selectedTreatmentIdForTablet,
        orElse: () => items.first,
      );
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: _buildTreatmentListPane(
              context,
              items: items,
              interactions: interactions,
              selectedId: selectedItem.id,
              onSelect: (item) =>
                  setState(() => _selectedTreatmentIdForTablet = item.id),
            ),
          ),
          const VerticalDivider(width: 1),
          Expanded(
            flex: 3,
            child: _buildTreatmentDetailPane(context, selectedItem),
          ),
        ],
      );
    }

    return _buildTreatmentListPane(
      context,
      items: items,
      interactions: interactions,
      selectedId: null,
      onSelect: (item) =>
          _showAddOrEditTreatmentSheet(context, existing: item),
    );
  }

  Widget _buildTreatmentListPane(
    BuildContext context, {
    required List<TreatmentItem> items,
    required List<DrugInteractionFinding> interactions,
    required String? selectedId,
    required void Function(TreatmentItem) onSelect,
  }) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // 1. Card do Verificador Offline de Interações Medicamentosas
        Card(
          color: interactions.isEmpty
              ? const Color(0xFF00995C).withValues(alpha: 0.1)
              : interactions.first.badgeColor.withValues(alpha: 0.12),
          child: ListTile(
            leading: Icon(
              interactions.isEmpty
                  ? Icons.verified_outlined
                  : Icons.warning_amber_rounded,
              color: interactions.isEmpty
                  ? const Color(0xFF00995C)
                  : interactions.first.badgeColor,
              size: 30,
            ),
            title: Text(
              interactions.isEmpty
                  ? 'Verificador de Interações: Nenhuma interação grave'
                  : '${interactions.length} Interação(ões) Medicamentosa(s) Detectada(s)',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Text(
              interactions.isEmpty
                  ? 'Motor farmacológico 100% offline ativo. Toque para revisar.'
                  : 'Toque para ver riscos clínicos e recomendações de espaçamento.',
            ),
            trailing: const Icon(Icons.open_in_new, size: 18),
            onTap: () => _showDrugInteractionsModal(context),
          ),
        ),
        const SizedBox(height: 10),

        // 2. Card do Otimizador Automático de Horários ("Cronograma Farmacêutico")
        Card(
          child: ListTile(
            leading: const CircleAvatar(
              backgroundColor: Color(0xFFE0F2FE),
              child: Icon(Icons.auto_fix_high, color: Color(0xFF0284C7)),
            ),
            title: const Text(
              'Otimizador Automático de Horários (Cronograma Farmacêutico)',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: const Text(
              'Calcula o espaçamento ideal (jejum, cálcio/ferro > 4h, 12/12h e noturnos).',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _showScheduleOptimizerSheet(context),
          ),
        ),
        const SizedBox(height: 10),

        // 3. Card do Mapa de Rodízio de Locais de Injeção
        Card(
          child: ListTile(
            leading: const CircleAvatar(
              backgroundColor: Color(0xFFEDE9FE),
              child: Icon(Icons.vaccines, color: Color(0xFF6C3FCC)),
            ),
            title: const Text(
              'Mapa de Rodízio de Locais de Injeção',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Text(
              'Próximo local sugerido: ${c.recommendedNextInjectionSite.labelPt}',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _showInjectionRotationSheet(context),
          ),
        ),
        const SizedBox(height: 16),

        Row(
          children: [
            Text(
              'Plano de Tratamento (${items.length})',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
            ),
            const Spacer(),
            FilledButton.tonalIcon(
              onPressed: () => _showAddOrEditTreatmentSheet(context),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Adicionar'),
            ),
          ],
        ),
        const SizedBox(height: 8),

        ...items.map((item) {
          final isSel = item.id == selectedId;
          final daysLeft = item.estimatedDaysLeft;
          final effDose = item.effectiveDoseForDate(c.selectedDate);
          final taperInfo = item.taperingStatusForDate(c.selectedDate);

          return Card(
            margin: const EdgeInsets.only(bottom: 10),
            color: isSel
                ? Theme.of(context)
                    .colorScheme
                    .primaryContainer
                    .withValues(alpha: 0.45)
                : null,
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => onSelect(item),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          backgroundColor:
                              Color(item.colorHex).withValues(alpha: 0.16),
                          child: Icon(
                            item.category == TreatmentCategory.medication
                                ? (item.isInjectable
                                    ? Icons.vaccines
                                    : Icons.medication)
                                : item.category == TreatmentCategory.measurement
                                    ? Icons.monitor_heart
                                    : item.category == TreatmentCategory.symptom
                                        ? Icons.mood
                                        : Icons.water_drop,
                            color: Color(item.colorHex),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      item.name,
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15.5,
                                        decoration: item.isPaused
                                            ? TextDecoration.lineThrough
                                            : null,
                                      ),
                                    ),
                                  ),
                                  if (item.isPaused)
                                    const Chip(
                                      label: Text('PAUSADO'),
                                      visualDensity: VisualDensity.compact,
                                    ),
                                ],
                              ),
                              Text(
                                '${effDose.toStringAsFixed(effDose % 1 == 0 ? 0 : 1)} ${item.unit} • ${item.frequencySummaryPt}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              if (taperInfo != null)
                                Padding(
                                  padding: const EdgeInsets.only(top: 3),
                                  child: Text(
                                    '📉 $taperInfo',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFFE35205),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        Chip(
                          avatar: const Icon(Icons.restaurant, size: 15),
                          label: Text(item.intakeAdvice),
                          visualDensity: VisualDensity.compact,
                        ),
                        if (item.trackInventory &&
                            item.category == TreatmentCategory.medication)
                          ActionChip(
                            avatar: Icon(
                              Icons.inventory_2_outlined,
                              size: 15,
                              color: item.isLowStock
                                  ? const Color(0xFFD97706)
                                  : null,
                            ),
                            label: Text(
                              'Estoque: ${item.currentStock.toStringAsFixed(0)} ${item.unit}'
                              '${daysLeft != null ? " (~$daysLeft d)" : ""}',
                            ),
                            visualDensity: VisualDensity.compact,
                            onPressed: () {
                              c.restockPackage(item.id);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Estoque de ${item.name} reposto (+${item.packageSize.toStringAsFixed(0)})!',
                                  ),
                                ),
                              );
                            },
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
        const SizedBox(height: 80),
      ],
    );
  }

  Widget _buildTreatmentDetailPane(BuildContext context, TreatmentItem item) {
    final daysLeft = item.estimatedDaysLeft;
    final runOutDate = item.estimatedRunOutDate;
    final taperInfo = item.taperingStatusForDate(c.selectedDate);

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Row(
          children: [
            CircleAvatar(
              radius: 26,
              backgroundColor: Color(item.colorHex).withValues(alpha: 0.16),
              child: Icon(
                item.isInjectable ? Icons.vaccines : Icons.medication,
                color: Color(item.colorHex),
                size: 28,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.name,
                    style: const TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (item.activePrinciple.isNotEmpty)
                    Text('Princípio Ativo: ${item.activePrinciple}'),
                ],
              ),
            ),
            OutlinedButton.icon(
              onPressed: () =>
                  _showAddOrEditTreatmentSheet(context, existing: item),
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: const Text('Editar'),
            ),
            const SizedBox(width: 8),
            IconButton(
              tooltip:
                  item.isPaused ? 'Retomar tratamento' : 'Pausar tratamento',
              onPressed: () => c.togglePauseTreatment(item.id),
              icon: Icon(
                item.isPaused
                    ? Icons.play_circle_outline
                    : Icons.pause_circle_outline,
              ),
            ),
            IconButton(
              tooltip: 'Excluir tratamento',
              onPressed: () => c.deleteTreatment(item.id),
              icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Posologia e Horários',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                const SizedBox(height: 10),
                Text('• Frequência: ${item.frequencySummaryPt}'),
                Text(
                  '• Dose hoje: ${item.effectiveDoseForDate(c.selectedDate)} ${item.unit}',
                ),
                if (taperInfo != null) Text('• Escalonamento/Desmame: $taperInfo'),
                Text('• Recomendação alimentar: ${item.intakeAdvice}'),
                if (item.notes.isNotEmpty) Text('• Observações: ${item.notes}'),
              ],
            ),
          ),
        ),
        if (item.taperingSteps.isNotEmpty) ...[
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Protocolo de Desmame / Escalonamento Gradual',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  const SizedBox(height: 8),
                  ...item.taperingSteps.asMap().entries.map(
                        (e) => Text(
                          '• Etapa ${e.key + 1}: ${e.value.dose} ${item.unit} durante ${e.value.durationDays} dias',
                        ),
                      ),
                ],
              ),
            ),
          ),
        ],
        if (item.trackInventory &&
            item.category == TreatmentCategory.medication) ...[
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Previsão Matemática de Estoque',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '• Quantidade atual em casa: ${item.currentStock.toStringAsFixed(0)} ${item.unit}',
                  ),
                  Text(
                    '• Consumo médio diário: ${item.dailyConsumption.toStringAsFixed(1)} ${item.unit}/dia',
                  ),
                  if (daysLeft != null && runOutDate != null)
                    Text(
                      '• Estimativa de término: $daysLeft dias (${DrogaBitController.formatDateBr(runOutDate)})',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: item.isLowStock
                            ? const Color(0xFFD97706)
                            : const Color(0xFF00995C),
                      ),
                    ),
                  const SizedBox(height: 12),
                  FilledButton.tonalIcon(
                    onPressed: () => c.restockPackage(item.id),
                    icon: const Icon(Icons.add_box_outlined),
                    label: Text(
                      'Adicionar +1 Caixa (+${item.packageSize.toStringAsFixed(0)} ${item.unit})',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  // ===========================================================================
  // ABA 3: PROGRESSO & DIÁRIO (ADESÃO, SINAIS VITAIS, IMC & BACKUP AES-256)
  // ===========================================================================
  Widget _buildProgressTab(BuildContext context, bool isTablet) {
    final logs = c.activeProfileLogs;
    final bpLogs = logs
        .where((l) => l.value1 != null && l.value2 != null)
        .toList()
      ..sort((a, b) => b.resolvedAtIso.compareTo(a.resolvedAtIso));
    final glucoseLogs = logs
        .where(
          (l) =>
              l.value1 != null &&
              l.value2 == null &&
              l.unit.toLowerCase().contains('mg/dl'),
        )
        .toList()
      ..sort((a, b) => b.resolvedAtIso.compareTo(a.resolvedAtIso));

    final profile = c.activeProfile;
    final heightM = (profile.heightCm / 100.0).clamp(1.0, 2.5);
    final bmi = c.weightGoalKg / (heightM * heightM);

    return ListView(
      padding: EdgeInsets.symmetric(
        horizontal: isTablet ? 28 : 16,
        vertical: 16,
      ),
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _buildMetricStatCard(
              context,
              title: 'Adesão (30 dias)',
              value: '${c.adherencePercentage(days: 30).toStringAsFixed(0)}%',
              subtitle: 'Meta terapêutica >= 85%',
              icon: Icons.verified_outlined,
              color: const Color(0xFF00995C),
            ),
            _buildMetricStatCard(
              context,
              title: 'Ofensiva Atual',
              value: '${c.currentStreakDays} dias',
              subtitle: 'Série contínua',
              icon: Icons.local_fire_department,
              color: const Color(0xFFFF6D00),
            ),
            _buildMetricStatCard(
              context,
              title: 'IMC de Referência',
              value: bmi.toStringAsFixed(1),
              subtitle:
                  'Altura: ${profile.heightCm.toStringAsFixed(0)} cm | Meta: ${c.weightGoalKg.toStringAsFixed(1)} kg',
              icon: Icons.monitor_weight_outlined,
              color: const Color(0xFF007991),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Exportação 100% Local + Backup Criptografado AES-256-GCM
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.enhanced_encryption, color: Color(0xFF007991)),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Relatório Médico & Backup Criptografado (AES-256-GCM)',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15.5,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  'Gere seu relatório médico diretamente na memória do aparelho ou exporte um backup blindado com senha (PBKDF2-SHA256 + AES-256-GCM).',
                  style: TextStyle(fontSize: 12.5),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: () => _showMedicalReportPreviewDialog(context),
                      icon: const Icon(Icons.assignment_outlined, size: 18),
                      label: const Text('Relatório Médico Local'),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: () =>
                          _showEncryptedBackupDialog(context, isExport: true),
                      icon: const Icon(Icons.lock_outline, size: 18),
                      label: const Text('Exportar Backup AES-256'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () =>
                          _showEncryptedBackupDialog(context, isExport: false),
                      icon: const Icon(Icons.restore, size: 18),
                      label: const Text('Restaurar Backup AES-256'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        // Painel de Pressão Arterial
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.favorite, color: Color(0xFFD73434)),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Curva de Pressão Arterial e Pulso',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15.5,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () => _showQuickSpontaneousVitalDialog(
                        context,
                        isBloodPressure: true,
                      ),
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text('Nova Aferição'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (bpLogs.isEmpty)
                  const Text('Nenhuma aferição registrada.')
                else
                  ...bpLogs.take(5).map((l) {
                    final sys = l.value1!.round();
                    final dia = l.value2!.round();
                    final pulse = l.value3?.round() ?? 70;
                    final isHigh = sys >= 140 || dia >= 90;
                    final isBorderline = !isHigh && (sys >= 130 || dia >= 85);
                    final classification = isHigh
                        ? 'Elevada / Alerta'
                        : isBorderline
                            ? 'Limítrofe'
                            : 'Normal / Controlada';
                    final badgeColor = isHigh
                        ? const Color(0xFFDC2626)
                        : isBorderline
                            ? const Color(0xFFD97706)
                            : const Color(0xFF00995C);

                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          Container(
                            width: 92,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: badgeColor.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '$sys/$dia mmHg',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: badgeColor,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              '$classification • Pulso: $pulse bpm',
                              style: const TextStyle(fontSize: 13),
                            ),
                          ),
                          Text(
                            '${l.dateKey} ${l.scheduledTime}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    );
                  }),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // Painel de Glicemia Capilar
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.bloodtype, color: Color(0xFFFF9600)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Glicemia Capilar (Alvo: ${c.glucoseTargetMin}–${c.glucoseTargetMax} mg/dL)',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15.5,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () => _showQuickSpontaneousVitalDialog(
                        context,
                        isBloodPressure: false,
                      ),
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text('Nova Glicemia'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (glucoseLogs.isEmpty)
                  const Text('Nenhuma medição de glicemia registrada.')
                else
                  ...glucoseLogs.take(5).map((l) {
                    final val = l.value1!.round();
                    final inRange =
                        val >= c.glucoseTargetMin && val <= c.glucoseTargetMax;
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Icon(
                            inRange
                                ? Icons.check_circle
                                : Icons.warning_amber_rounded,
                            size: 18,
                            color: inRange
                                ? const Color(0xFF00995C)
                                : const Color(0xFFD97706),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '$val mg/dL',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              inRange
                                  ? 'Dentro da meta'
                                  : 'Fora do intervalo alvo',
                              style: const TextStyle(fontSize: 12.5),
                            ),
                          ),
                          Text(
                            '${l.dateKey} ${l.scheduledTime}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    );
                  }),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        const Text(
          'Histórico Recente do Diário',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
        ),
        const SizedBox(height: 8),
        ...logs.reversed.take(15).map(
              (l) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  dense: true,
                  leading: Icon(
                    l.status == TaskResolutionStatus.confirmed
                        ? Icons.check_circle
                        : l.status == TaskResolutionStatus.skipped
                            ? Icons.cancel
                            : Icons.schedule,
                    color: l.status == TaskResolutionStatus.confirmed
                        ? const Color(0xFF00995C)
                        : l.status == TaskResolutionStatus.skipped
                            ? const Color(0xFFDC2626)
                            : const Color(0xFFD97706),
                  ),
                  title: Text(
                    l.treatmentName,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    '${l.dateKey} às ${l.scheduledTime}'
                    '${l.injectionSiteCode != null ? " • Local: ${InjectionSiteDefinition.labelForCode(l.injectionSiteCode)}" : ""}'
                    '${l.skipReason != null ? " • Motivo: ${l.skipReason}" : ""}',
                  ),
                  trailing: Text(
                    l.value1 != null && l.value2 != null
                        ? '${l.value1!.round()}/${l.value2!.round()} mmHg'
                        : l.value1 != null
                            ? '${l.value1!.round()} ${l.unit}'
                            : '${l.doseTaken.toStringAsFixed(0)} ${l.unit}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ),
        const SizedBox(height: 80),
      ],
    );
  }

  Widget _buildMetricStatCard(
    BuildContext context, {
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color color,
  }) {
    return SizedBox(
      width: 210,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, color: color, size: 20),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      title,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                value,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // ABA 4: EQUIPE, CONSULTAS MÉDICAS (COM CHECKLIST DE PERGUNTAS) & PERFIS
  // ===========================================================================
  Widget _buildTeamAndProfilesTab(BuildContext context, bool isTablet) {
    final appointments = c.activeProfileAppointments;
    final doctors = c.activeProfileDoctors;

    return ListView(
      padding: EdgeInsets.symmetric(
        horizontal: isTablet ? 28 : 16,
        vertical: 16,
      ),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.family_restroom, color: Color(0xFF007991)),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Modo Cuidador — Perfis Locais da Família',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () => _showEditProfileDialog(context),
                      icon: const Icon(Icons.person_add_alt_1, size: 16),
                      label: const Text('Novo Perfil'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: c.profiles.map((p) {
                    final isCurrent = p.id == c.activeProfileId;
                    return ChoiceChip(
                      label: Text('${p.name} (${p.relationship})'),
                      selected: isCurrent,
                      onSelected: (_) => c.setActiveProfile(p.id),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.shield_outlined, color: Color(0xFF007991)),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Privacidade, Cofre & Transparência (LGPD)',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  'Seus dados de saúde ficam salvos exclusivamente neste aparelho, sem anúncios ou envio externo. A internet é usada apenas para conferir novas versões públicas no GitHub.',
                  style: TextStyle(fontSize: 12.5),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.tonalIcon(
                      onPressed: () => _showVaultSettingsDialog(context),
                      icon: const Icon(Icons.lock_outline, size: 18),
                      label: const Text('Cofre & PIN'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _checkForUpdatesManually(context),
                      icon: const Icon(Icons.system_update_outlined, size: 18),
                      label: const Text('Procurar atualização'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _showPrivacyAuditSheet(context),
                      icon: const Icon(Icons.verified_user_outlined, size: 18),
                      label: const Text('Auditoria LGPD'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _confirmWipeLocalDataDialog(context),
                      icon: const Icon(Icons.delete_forever_outlined, size: 18),
                      label: const Text('Apagar Dados Locais'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Consultas & Perguntas para o Médico',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
              ),
            ),
            FilledButton.tonalIcon(
              onPressed: () => _showAddAppointmentDialog(context),
              icon: const Icon(Icons.event_available, size: 18),
              label: const Text('Nova Consulta'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ...appointments.map(
          (app) => Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const CircleAvatar(
                        child: Icon(Icons.medical_services_outlined),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${app.doctorName} (${app.specialty})',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15.5,
                              ),
                            ),
                            Text('Data: ${app.dateKey} às ${app.time}'),
                            if (app.location.isNotEmpty)
                              Text(
                                app.location,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 20),
                  Row(
                    children: [
                      const Text(
                        'Checklist de Perguntas para a Consulta:',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13.5,
                        ),
                      ),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: () =>
                            _showAddQuestionDialog(context, app.id),
                        icon: const Icon(Icons.add_comment_outlined, size: 16),
                        label: const Text('Anexar Dúvida'),
                      ),
                    ],
                  ),
                  ...app.questions.map(
                    (q) => CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: q.asked,
                      title: Text(
                        q.question,
                        style: TextStyle(
                          decoration:
                              q.asked ? TextDecoration.lineThrough : null,
                        ),
                      ),
                      subtitle: q.answerNotes.isNotEmpty
                          ? Text('Nota: ${q.answerNotes}')
                          : null,
                      onChanged: (_) =>
                          c.toggleAppointmentQuestion(app.id, q.id),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Minha Equipe Médica',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
              ),
            ),
            TextButton.icon(
              onPressed: () => _showAddDoctorDialog(context),
              icon: const Icon(Icons.person_add_outlined, size: 18),
              label: const Text('Adicionar Médico'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ...doctors.map(
          (doc) => Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: ListTile(
              leading: const CircleAvatar(
                child: Icon(Icons.local_hospital_outlined),
              ),
              title: Text(
                doc.name,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Text(
                '${doc.specialty} • ${doc.crm}\n${doc.phone} • ${doc.address}',
              ),
              isThreeLine: true,
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: () => c.deleteDoctor(doc.id),
              ),
            ),
          ),
        ),
        const SizedBox(height: 80),
      ],
    );
  }

  // ===========================================================================
  // MODAIS: OTIMIZADOR DE HORÁRIOS, COFRE BIOMÉTRICO, AES-256 & PRIVACIDADE
  // ===========================================================================
  void _showScheduleOptimizerSheet(BuildContext context) {
    final plan = c.getScheduleOptimizationPlan();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.78,
        maxChildSize: 0.95,
        builder: (ctx, scrollCtrl) => ListView(
          controller: scrollCtrl,
          padding: const EdgeInsets.all(20),
          children: [
            const Row(
              children: [
                Icon(Icons.auto_fix_high, color: Color(0xFF0284C7), size: 28),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Otimizador Automático de Horários (Cronograma Farmacêutico)',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 19),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'O motor farmacológico analisa os medicamentos ativos e organiza os horários para maximizar a absorção e evitar interações de horário (como Levotiroxina em jejum vs. Cálcio/Ferro no almoço).',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 14),
            ...plan.map(
              (s) => Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.treatmentName,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15.5,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Chip(
                            label: Text('Atual: ${s.oldTimes.join(", ")}'),
                            visualDensity: VisualDensity.compact,
                          ),
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 8),
                            child: Icon(Icons.arrow_forward, size: 16),
                          ),
                          Chip(
                            backgroundColor:
                                const Color(0xFF00995C).withValues(alpha: 0.16),
                            label: Text(
                              'Ideal: ${s.recommendedTimes.join(", ")}',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF00995C),
                              ),
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        s.clinicalReason,
                        style: const TextStyle(fontSize: 12.5),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () async {
                final count = await c.applyScheduleOptimizationPlan();
                if (ctx.mounted) Navigator.pop(ctx);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        count > 0
                            ? '$count medicamento(s) tiveram seus horários otimizados com sucesso!'
                            : 'Seus horários já estão no padrão farmacêutico ótimo!',
                      ),
                    ),
                  );
                }
              },
              icon: const Icon(Icons.check_circle_outline),
              label: const Text('Aplicar Cronograma Otimizado Agora'),
            ),
          ],
        ),
      ),
    );
  }

  void _showVaultSettingsDialog(BuildContext context) {
    bool enabled = c.vaultLockEnabled;
    final pinCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDialog) => AlertDialog(
          title: const Text('Cofre Biométrico & PIN Local'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Exigir Biometria / PIN ao abrir o DrogaBit'),
                value: enabled,
                onChanged: (v) => setStateDialog(() => enabled = v),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: pinCtrl,
                obscureText: true,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: c.hasVaultPin
                      ? 'Novo PIN (deixe vazio para manter o atual)'
                      : 'Defina um PIN Local (mín. 4 dígitos)',
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            if (c.hasVaultPin)
              TextButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  c.lockVaultNow();
                },
                child: const Text('Bloquear Tela Agora'),
              ),
            FilledButton(
              onPressed: () async {
                final saved = await c.configureVaultSecurity(
                  enabled: enabled,
                  pin: pinCtrl.text,
                );
                if (!ctx.mounted) return;
                if (!saved) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Defina um PIN de pelo menos 4 dígitos para ativar o cofre.',
                      ),
                    ),
                  );
                  return;
                }
                Navigator.pop(ctx);
              },
              child: const Text('Salvar'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showEncryptedBackupDialog(
    BuildContext context, {
    required bool isExport,
  }) async {
    final passCtrl = TextEditingController();
    final payloadCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          isExport
              ? 'Exportar Backup Criptografado (AES-256-GCM)'
              : 'Restaurar Backup Criptografado (AES-256-GCM)',
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'A chave de 256 bits é derivada localmente via PBKDF2-HMAC-SHA256 (65.536 iterações) com sal e IV aleatórios.',
                style: TextStyle(fontSize: 12.5),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: passCtrl,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Senha de Criptografia',
                  border: OutlineInputBorder(),
                ),
              ),
              if (!isExport) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: payloadCtrl,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Cole aqui o conteúdo DROGABIT_AES256GCM_V1:...',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(isExport ? 'Criptografar e Compartilhar' : 'Descriptografar'),
          ),
        ],
      ),
    );

    if (ok == true && passCtrl.text.trim().isNotEmpty) {
      if (isExport) {
        final encrypted =
            await c.exportEncryptedBackupAesGcm(passCtrl.text.trim());
        await c.shareContent(
          title: 'Backup Criptografado DrogaBit (AES-256-GCM)',
          content: encrypted,
        );
      } else {
        final success = await c.importEncryptedBackupAesGcm(
          payloadCtrl.text.trim(),
          passCtrl.text.trim(),
        );
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                success
                    ? 'Backup descriptografado e restaurado com sucesso!'
                    : 'Falha ao descriptografar: verifique a senha ou o texto colado.',
              ),
            ),
          );
        }
      }
    }
  }

  Future<void> _confirmWipeLocalDataDialog(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Apagar Todos os Dados Locais?'),
        content: const Text(
          'Esta ação remove permanentemente tratamentos, registros, consultas, médicos e configurações de cofre salvos neste aparelho (LGPD Art. 18, VI).',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Apagar Tudo'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await c.wipeAllLocalData();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Todos os dados locais foram apagados do aparelho.'),
          ),
        );
      }
    }
  }

  Future<void> _checkForUpdatesManually(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final atual = await Atualizacao.instancia.versaoInstalada();
    messenger.showSnackBar(
      SnackBar(
        content: Text('Verificando atualizações (versão atual $atual)...'),
        duration: const Duration(seconds: 2),
      ),
    );
    try {
      final nova = await Atualizacao.instancia.verificar(forcar: true);
      if (!context.mounted) return;
      messenger.hideCurrentSnackBar();
      if (nova != null) {
        showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text('Nova versão disponível: ${nova.versao}'),
            content: Text(
              'Você está usando a versão $atual. Baixe o arquivo e toque em Atualizar; seus medicamentos continuam salvos no celular.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Agora não'),
              ),
              FilledButton.icon(
                icon: const Icon(Icons.download, size: 18),
                label: const Text('Baixar atualização'),
                onPressed: () async {
                  Navigator.pop(ctx);
                  await Atualizacao.instancia.abrirDownload(nova);
                },
              ),
            ],
          ),
        );
      } else {
        messenger.showSnackBar(
          SnackBar(
            content: Text('Você já está na versão mais recente ($atual).'),
          ),
        );
      }
    } catch (_) {
      if (!context.mounted) return;
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Não foi possível consultar o GitHub agora. Verifique sua conexão.',
          ),
        ),
      );
    }
  }

  void _showPrivacyAuditSheet(BuildContext context) {
    final audit = c.securityAudit;
    final perms = (audit['permissions'] as List?) ?? const [];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.82,
        maxChildSize: 0.95,
        builder: (ctx, scrollController) => ListView(
          controller: scrollController,
          padding: const EdgeInsets.all(20),
          children: [
            const Row(
              children: [
                Icon(Icons.verified_user, color: Color(0xFF00A86B), size: 32),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Escudo de Privacidade DrogaBit',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 20),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Auditoria real executada em tempo de execução no pacote instalado versus o APK original do MyTherapy:',
            ),
            const SizedBox(height: 14),
            Card(
              color: const Color(0xFF00A86B).withValues(alpha: 0.1),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Status do DrogaBit (Dados 100% Locais):',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '• Permissão de INTERNET: ${audit['hasInternet'] == true ? "USADA APENAS PARA CONFERIR ATUALIZAÇÕES PÚBLICAS NO GITHUB (ZERO ENVIO DE DADOS)" : "AUSENTE"}',
                    ),
                    Text(
                      '• Permissão de GPS / Localização: ${audit['hasLocation'] == true ? "PRESENTE" : "AUSENTE"}',
                    ),
                    Text(
                      '• ID de Publicidade (AD_ID): ${audit['hasAdId'] == true ? "PRESENTE" : "AUSENTE"}',
                    ),
                    const Text(
                      '• Criptografia de Backup: AES-256-GCM + PBKDF2-HMAC-SHA256 (65.536 iterações)',
                    ),
                    Text(
                      '• Permissões totais declaradas (${perms.length}): ${perms.join(", ")}',
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      '• Direitos LGPD: dados tratados localmente para uso pessoal, exportação criptografada sob sua senha e exclusão integral a qualquer momento.',
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Card(
              child: Padding(
                padding: EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '🚫 O que foi eliminado do MyTherapy original (176 MB):',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    SizedBox(height: 6),
                    Text(
                      '• 6 Redes de Anúncios removidas: Google AdMob, Meta Audience Network, TikTok Pangle (18 Activities), Unity Ads, Vungle e Mintegral.',
                    ),
                    Text(
                      '• 4 Rastreadores Comportamentais removidos: AppsFlyer, CleverTap, Firebase Analytics/RemoteConfig e Sentry NDK.',
                    ),
                    Text(
                      '• Removidas as permissões ACCESS_FINE_LOCATION (GPS preciso), DETECT_SCREEN_CAPTURE (detector de print) e AD_ID.',
                    ),
                    Text(
                      '• Removido o bloqueio de datas do calendário que exigia assistir vídeo publicitário.',
                    ),
                    Text(
                      '• Removido o envio de relatório PDF por e-mail não criptografado a partir de servidor externo.',
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showDrugInteractionsModal(BuildContext context) {
    final interactions = c.activeDrugInteractions;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.75,
        builder: (ctx, scrollCtrl) => ListView(
          controller: scrollCtrl,
          padding: const EdgeInsets.all(20),
          children: [
            const Text(
              'Verificador Offline de Interações Medicamentosas',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 19),
            ),
            const SizedBox(height: 6),
            const Text(
              'Analisa automaticamente princípios ativos, riscos de sangramento, síndrome serotoninérgica, quelantes de absorção e duplicidades.',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 14),
            if (interactions.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(18),
                  child: Text(
                    '✅ Nenhuma interação potencialmente perigosa foi encontrada entre os medicamentos ativos deste perfil.',
                  ),
                ),
              )
            else
              ...interactions.map(
                (inter) => Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: inter.badgeColor.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            inter.severityLabelPt,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: inter.badgeColor,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${inter.drugA} + ${inter.drugB}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          inter.title,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 6),
                        Text('Risco: ${inter.riskDescription}'),
                        const SizedBox(height: 6),
                        Text(
                          'Conduta: ${inter.recommendation}',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _showInjectionRotationSheet(BuildContext context) {
    final recommended = c.recommendedNextInjectionSite;
    final lastUsed = c.lastUsedInjectionSiteCode;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.75,
        builder: (ctx, scrollCtrl) => ListView(
          controller: scrollCtrl,
          padding: const EdgeInsets.all(20),
          children: [
            const Text(
              'Mapa Anatômico de Rodízio de Injeção',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 19),
            ),
            const SizedBox(height: 6),
            Text(
              'Último local registrado: ${InjectionSiteDefinition.labelForCode(lastUsed)}\n'
              'Próximo local recomendado: ${recommended.labelPt}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 14),
            ...['Abdômen', 'Coxas', 'Braços Superiores'].map((area) {
              final zones = InjectionSiteDefinition.allZones
                  .where((z) => z.bodyArea == area)
                  .toList();
              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        area,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: zones.map((z) {
                          final isRec = z.code == recommended.code;
                          final isLast = z.code == lastUsed;
                          return Chip(
                            avatar: Icon(
                              isRec
                                  ? Icons.star
                                  : isLast
                                      ? Icons.history
                                      : Icons.circle_outlined,
                              size: 16,
                              color: isRec
                                  ? const Color(0xFF00995C)
                                  : isLast
                                      ? const Color(0xFFD97706)
                                      : null,
                            ),
                            label: Text(
                              z.labelPt
                                  .replaceAll('$area ', '')
                                  .replaceAll('Externa ', ''),
                            ),
                            backgroundColor: isRec
                                ? const Color(0xFF00995C).withValues(alpha: 0.15)
                                : isLast
                                    ? const Color(0xFFD97706)
                                        .withValues(alpha: 0.15)
                                    : null,
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  void _showQuickActionMenu(BuildContext context) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(
                Icons.medication_liquid,
                color: Color(0xFF007991),
              ),
              title: const Text('Adicionar Medicamento ou Lembrete Fixo'),
              subtitle: const Text(
                'Com controle de estoque, desmame gradual e interações',
              ),
              onTap: () {
                Navigator.pop(ctx);
                _showAddOrEditTreatmentSheet(context);
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.auto_fix_high,
                color: Color(0xFF0284C7),
              ),
              title: const Text('Otimizar Horários da Prescrição'),
              subtitle: const Text('Espaçamento farmacêutico inteligente'),
              onTap: () {
                Navigator.pop(ctx);
                _showScheduleOptimizerSheet(context);
              },
            ),
            ListTile(
              leading: const Icon(Icons.favorite, color: Color(0xFFD73434)),
              title: const Text('Registrar Pressão Arterial Agora'),
              onTap: () {
                Navigator.pop(ctx);
                _showQuickSpontaneousVitalDialog(context, isBloodPressure: true);
              },
            ),
            ListTile(
              leading: const Icon(Icons.bloodtype, color: Color(0xFFFF9600)),
              title: const Text('Registrar Glicemia Capilar Agora'),
              onTap: () {
                Navigator.pop(ctx);
                _showQuickSpontaneousVitalDialog(
                  context,
                  isBloodPressure: false,
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.water_drop, color: Color(0xFF0092BC)),
              title: const Text('Registrar +250 mL de Água'),
              onTap: () {
                Navigator.pop(ctx);
                c.logSpontaneousEntry(
                  name: 'Hidratação (Copo 250 mL)',
                  category: TreatmentCategory.activity,
                  unit: 'mL',
                  dose: 250,
                  value1: 250,
                );
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('+250 mL de água registrados!')),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showQuickSpontaneousVitalDialog(
    BuildContext context, {
    required bool isBloodPressure,
  }) async {
    final c1 = TextEditingController(text: isBloodPressure ? '120' : '92');
    final c2 = TextEditingController(text: '78');
    final c3 = TextEditingController(text: '68');

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          isBloodPressure
              ? 'Nova Aferição de Pressão Arterial'
              : 'Nova Medição de Glicemia',
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: c1,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: isBloodPressure
                    ? 'Sistólica (mmHg)'
                    : 'Glicemia Capilar (mg/dL)',
                border: const OutlineInputBorder(),
              ),
            ),
            if (isBloodPressure) ...[
              const SizedBox(height: 10),
              TextField(
                controller: c2,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Diastólica (mmHg)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: c3,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Pulso (bpm)',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Salvar'),
          ),
        ],
      ),
    );

    if (ok == true) {
      final v1 = double.tryParse(c1.text) ?? 100;
      if (isBloodPressure) {
        final v2 = double.tryParse(c2.text) ?? 80;
        final v3 = double.tryParse(c3.text) ?? 70;
        await c.logSpontaneousEntry(
          name: 'Pressão Arterial e Pulso',
          category: TreatmentCategory.measurement,
          unit: 'mmHg',
          value1: v1,
          value2: v2,
          value3: v3,
        );
      } else {
        await c.logSpontaneousEntry(
          name: 'Glicemia Capilar',
          category: TreatmentCategory.measurement,
          unit: 'mg/dL',
          value1: v1,
        );
      }
    }
  }

  void _showAddOrEditTreatmentSheet(
    BuildContext context, {
    TreatmentItem? existing,
  }) {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final principleCtrl =
        TextEditingController(text: existing?.activePrinciple ?? '');
    final doseCtrl = TextEditingController(
      text: (existing?.dosePerIntake ?? 1).toStringAsFixed(0),
    );
    final timesCtrl = TextEditingController(
      text: (existing?.times ?? const ['08:00', '20:00']).join(', '),
    );
    final stockCtrl = TextEditingController(
      text: (existing?.currentStock ?? 30).toStringAsFixed(0),
    );
    final pkgCtrl = TextEditingController(
      text: (existing?.packageSize ?? 30).toStringAsFixed(0),
    );
    var category = existing?.category ?? TreatmentCategory.medication;
    var unit = existing?.unit ?? 'comprimido(s)';
    var freq = existing?.frequencyType ?? FrequencyType.daily;
    var advice = existing?.intakeAdvice ?? 'Sem restrição';
    var trackInventory = existing?.trackInventory ?? true;
    var isInjectable = existing?.isInjectable ?? false;
    var useTapering = existing?.hasTapering ?? false;

    final taperDose1 = TextEditingController(
      text: existing != null && existing.taperingSteps.isNotEmpty
          ? existing.taperingSteps[0].dose.toString()
          : '20',
    );
    final taperDays1 = TextEditingController(
      text: existing != null && existing.taperingSteps.isNotEmpty
          ? existing.taperingSteps[0].durationDays.toString()
          : '7',
    );
    final taperDose2 = TextEditingController(
      text: existing != null && existing.taperingSteps.length > 1
          ? existing.taperingSteps[1].dose.toString()
          : '10',
    );
    final taperDays2 = TextEditingController(
      text: existing != null && existing.taperingSteps.length > 1
          ? existing.taperingSteps[1].durationDays.toString()
          : '7',
    );
    final taperDose3 = TextEditingController(
      text: existing != null && existing.taperingSteps.length > 2
          ? existing.taperingSteps[2].dose.toString()
          : '5',
    );
    final taperDays3 = TextEditingController(
      text: existing != null && existing.taperingSteps.length > 2
          ? existing.taperingSteps[2].durationDays.toString()
          : '7',
    );

    const units = [
      'comprimido(s)',
      'cápsula(s)',
      'gota(s)',
      'mL',
      'mg',
      'UI',
      'injeção(ões)',
      'inalação(ões)',
      'sachê(s)',
      'adesivo(s)',
      'mmHg',
      'mg/dL',
      'kg',
    ];
    const advices = [
      'Sem restrição',
      'Em jejum (30 min antes do café)',
      'Antes da refeição',
      'Durante a refeição',
      'Após a refeição',
      'Com bastante água',
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateSheet) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.viewInsetsOf(ctx).bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  existing == null
                      ? 'Adicionar ao Plano de Tratamento'
                      : 'Editar ${existing.name}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 19,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nome do Medicamento / Medição',
                    hintText: 'Ex.: Prednisona, Varfarina 5 mg',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: principleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Princípio Ativo (para checagem de interações)',
                    hintText: 'Ex.: Prednisona, Varfarina, Losartana',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: doseCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Dose padrão',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: units.contains(unit) ? unit : units.first,
                        decoration: const InputDecoration(
                          labelText: 'Unidade',
                          border: OutlineInputBorder(),
                        ),
                        items: units
                            .map((u) =>
                                DropdownMenuItem(value: u, child: Text(u)))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setStateSheet(() => unit = v);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<FrequencyType>(
                  initialValue: freq,
                  decoration: const InputDecoration(
                    labelText: 'Frequência',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: FrequencyType.daily,
                      child: Text('Diariamente'),
                    ),
                    DropdownMenuItem(
                      value: FrequencyType.everyXHours,
                      child: Text('A cada X horas (6/6h, 8/8h, 12/12h)'),
                    ),
                    DropdownMenuItem(
                      value: FrequencyType.everyXDays,
                      child: Text('A cada X dias'),
                    ),
                    DropdownMenuItem(
                      value: FrequencyType.cyclic,
                      child:
                          Text('Modo Cíclico (ex.: 21 dias ativo / 7 pausa)'),
                    ),
                    DropdownMenuItem(
                      value: FrequencyType.asNeeded,
                      child: Text('Quando necessário (SOS / Sem alarme)'),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) setStateSheet(() => freq = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: timesCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Horários separados por vírgula (HH:mm)',
                    hintText: '08:00, 20:00',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue:
                      advices.contains(advice) ? advice : advices.first,
                  decoration: const InputDecoration(
                    labelText: 'Recomendação Alimentar',
                    border: OutlineInputBorder(),
                  ),
                  items: advices
                      .map((a) => DropdownMenuItem(value: a, child: Text(a)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setStateSheet(() => advice = v);
                  },
                ),
                // Modo Desmame Gradual / Escalonamento Automático de Doses
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Modo Desmame Gradual / Escalonamento Automático',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Altera a dose diária automaticamente a cada etapa de dias',
                  ),
                  value: useTapering,
                  onChanged: (v) => setStateSheet(() => useTapering = v),
                ),
                if (useTapering) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: taperDose1,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Etapa 1: Dose',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: taperDays1,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Por (dias)',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: taperDose2,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Etapa 2: Dose',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: taperDays2,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Por (dias)',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: taperDose3,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Etapa 3: Dose',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: taperDays3,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Por (dias)',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Medicamento Injetável (Ativar Rodízio de Local)',
                  ),
                  value: isInjectable,
                  onChanged: (v) => setStateSheet(() => isInjectable = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Monitorar Estoque e Data de Término'),
                  value: trackInventory,
                  onChanged: (v) => setStateSheet(() => trackInventory = v),
                ),
                if (trackInventory)
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: stockCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Estoque Atual',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: pkgCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Qtd. na Caixa',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () {
                      final name = nameCtrl.text.trim();
                      if (name.isEmpty) return;
                      final parsedTimes = timesCtrl.text
                          .split(',')
                          .map((s) => s.trim())
                          .where((s) => s.isNotEmpty)
                          .toList();
                      final steps = useTapering
                          ? <TaperingStep>[
                              TaperingStep(
                                durationDays:
                                    int.tryParse(taperDays1.text) ?? 7,
                                dose: double.tryParse(taperDose1.text) ?? 20,
                              ),
                              TaperingStep(
                                durationDays:
                                    int.tryParse(taperDays2.text) ?? 7,
                                dose: double.tryParse(taperDose2.text) ?? 10,
                              ),
                              TaperingStep(
                                durationDays:
                                    int.tryParse(taperDays3.text) ?? 7,
                                dose: double.tryParse(taperDose3.text) ?? 5,
                              ),
                            ]
                          : const <TaperingStep>[];

                      final newItem = TreatmentItem(
                        id: existing?.id ??
                            'med_${DateTime.now().millisecondsSinceEpoch}',
                        profileId: c.activeProfileId,
                        name: name,
                        activePrinciple: principleCtrl.text.trim(),
                        category: category,
                        unit: unit,
                        dosePerIntake: double.tryParse(doseCtrl.text) ?? 1.0,
                        times: parsedTimes.isEmpty ? ['08:00'] : parsedTimes,
                        frequencyType: freq,
                        startDateIso: existing?.startDateIso ??
                            DrogaBitController.formatDateKey(DateTime.now()),
                        intakeAdvice: advice,
                        trackInventory: trackInventory,
                        currentStock: double.tryParse(stockCtrl.text) ?? 30.0,
                        packageSize: double.tryParse(pkgCtrl.text) ?? 30.0,
                        isInjectable: isInjectable,
                        taperingSteps: steps,
                      );
                      c.saveTreatment(newItem);
                      Navigator.pop(ctx);
                    },
                    icon: const Icon(Icons.save_outlined),
                    label: const Text('Salvar no Plano de Tratamento'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showMedicalReportPreviewDialog(BuildContext context) {
    final report = c.generateMedicalReportText();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Relatório Clínico Local'),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: SelectableText(
              report,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Fechar'),
          ),
          FilledButton.icon(
            onPressed: () {
              Navigator.pop(ctx);
              c.shareContent(
                title: 'Relatório Clínico DrogaBit - ${c.activeProfile.name}',
                content: report,
              );
            },
            icon: const Icon(Icons.share, size: 18),
            label: const Text('Compartilhar / Salvar'),
          ),
        ],
      ),
    );
  }

  void _showEditProfileDialog(BuildContext context) {
    final nameCtrl = TextEditingController();
    final relCtrl = TextEditingController(text: 'Familiar');
    final heightCtrl = TextEditingController(text: '170');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Novo Perfil Familiar Local'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Nome do Familiar / Paciente',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: relCtrl,
              decoration: const InputDecoration(
                labelText: 'Parentesco / Relação',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: heightCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Altura (cm)',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              if (nameCtrl.text.trim().isEmpty) return;
              c.addOrUpdateProfile(
                SubProfile(
                  id: 'prof_${DateTime.now().millisecondsSinceEpoch}',
                  name: nameCtrl.text.trim(),
                  relationship: relCtrl.text.trim(),
                  colorHex: 0xFF26B072,
                  heightCm: double.tryParse(heightCtrl.text) ?? 170,
                ),
              );
              Navigator.pop(ctx);
            },
            child: const Text('Criar Perfil'),
          ),
        ],
      ),
    );
  }

  void _showAddQuestionDialog(BuildContext context, String appointmentId) {
    final qCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nova Pergunta para a Consulta'),
        content: TextField(
          controller: qCtrl,
          decoration: const InputDecoration(
            labelText: 'O que você quer perguntar ao médico?',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              if (qCtrl.text.trim().isEmpty) return;
              c.addQuestionToAppointment(appointmentId, qCtrl.text.trim());
              Navigator.pop(ctx);
            },
            child: const Text('Adicionar'),
          ),
        ],
      ),
    );
  }

  void _showAddAppointmentDialog(BuildContext context) {
    final docCtrl = TextEditingController();
    final specCtrl = TextEditingController(text: 'Clínica Médica');
    final dateCtrl = TextEditingController(
      text: DrogaBitController.formatDateKey(
        DateTime.now().add(const Duration(days: 7)),
      ),
    );
    final timeCtrl = TextEditingController(text: '10:00');
    final qCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Agendar Consulta Médica'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: docCtrl,
                decoration: const InputDecoration(
                  labelText: 'Nome do Médico(a)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: specCtrl,
                decoration: const InputDecoration(
                  labelText: 'Especialidade',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: dateCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Data (AAAA-MM-DD)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: timeCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Hora (HH:mm)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: qCtrl,
                decoration: const InputDecoration(
                  labelText: 'Primeira pergunta para levar à consulta',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              if (docCtrl.text.trim().isEmpty) return;
              c.saveAppointment(
                MedicalAppointment(
                  id: 'app_${DateTime.now().millisecondsSinceEpoch}',
                  profileId: c.activeProfileId,
                  doctorId: '',
                  doctorName: docCtrl.text.trim(),
                  specialty: specCtrl.text.trim(),
                  dateKey: dateCtrl.text.trim(),
                  time: timeCtrl.text.trim(),
                  questions: qCtrl.text.trim().isEmpty
                      ? const []
                      : [
                          AppointmentQuestion(
                            id: 'q_${DateTime.now().millisecondsSinceEpoch}',
                            question: qCtrl.text.trim(),
                          ),
                        ],
                ),
              );
              Navigator.pop(ctx);
            },
            child: const Text('Salvar Consulta'),
          ),
        ],
      ),
    );
  }

  void _showAddDoctorDialog(BuildContext context) {
    final nameCtrl = TextEditingController();
    final specCtrl = TextEditingController();
    final crmCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Adicionar Médico à Equipe'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Nome do Médico(a)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: specCtrl,
                decoration: const InputDecoration(
                  labelText: 'Especialidade',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: crmCtrl,
                decoration: const InputDecoration(
                  labelText: 'CRM',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: phoneCtrl,
                decoration: const InputDecoration(
                  labelText: 'Telefone / Consultório',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              if (nameCtrl.text.trim().isEmpty) return;
              c.saveDoctor(
                DoctorSpecialist(
                  id: 'doc_${DateTime.now().millisecondsSinceEpoch}',
                  profileId: c.activeProfileId,
                  name: nameCtrl.text.trim(),
                  specialty: specCtrl.text.trim(),
                  crm: crmCtrl.text.trim(),
                  phone: phoneCtrl.text.trim(),
                ),
              );
              Navigator.pop(ctx);
            },
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
  }
}
