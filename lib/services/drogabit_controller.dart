import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../models/drogabit_models.dart';

class ScheduledTaskInstance {
  final TreatmentItem item;
  final String scheduledTime;
  final DailyLogEntry? logEntry;
  final DateTime targetDate;

  const ScheduledTaskInstance({
    required this.item,
    required this.scheduledTime,
    required this.targetDate,
    this.logEntry,
  });

  double get effectiveDose => item.effectiveDoseForDate(targetDate);

  String? get taperingStatus => item.taperingStatusForDate(targetDate);

  TaskResolutionStatus get status =>
      logEntry?.status ?? TaskResolutionStatus.pending;

  bool get isResolved =>
      status == TaskResolutionStatus.confirmed ||
      status == TaskResolutionStatus.skipped;
}

class DrogaBitController extends ChangeNotifier {
  static const MethodChannel _nativeChannel =
      MethodChannel('br.com.antigravity.drogabit/native');

  bool _isLoaded = false;
  bool get isLoaded => _isLoaded;

  ThemeMode _themeMode = ThemeMode.system;
  ThemeMode get themeMode => _themeMode;

  DateTime _selectedDate = DateTime.now();
  DateTime get selectedDate => _selectedDate;

  String _activeProfileId = 'p_titular';
  String get activeProfileId => _activeProfileId;

  bool _vaultLockEnabled = false;
  bool get vaultLockEnabled => _vaultLockEnabled;

  String _vaultPinHash = '';
  bool get hasVaultPin => _vaultPinHash.isNotEmpty;

  bool _isVaultLocked = false;
  bool get isVaultLocked => _isVaultLocked;

  List<SubProfile> _profiles = [];
  List<TreatmentItem> _treatments = [];
  List<DailyLogEntry> _logs = [];
  List<DoctorSpecialist> _doctors = [];
  List<MedicalAppointment> _appointments = [];

  int _glucoseTargetMin = 70;
  int _glucoseTargetMax = 140;
  double _weightGoalKg = 74.0;

  Map<String, dynamic> _securityAudit = {
    'packageName': 'br.com.antigravity.drogabit',
    'permissions': <String>[
      'android.permission.POST_NOTIFICATIONS',
      'android.permission.VIBRATE',
      'android.permission.RECEIVE_BOOT_COMPLETED',
    ],
    'hasInternet': false,
    'hasLocation': false,
    'hasAdId': false,
  };

  Map<String, dynamic> get securityAudit => _securityAudit;
  int get glucoseTargetMin => _glucoseTargetMin;
  int get glucoseTargetMax => _glucoseTargetMax;
  double get weightGoalKg => _weightGoalKg;

  List<SubProfile> get profiles => List.unmodifiable(_profiles);

  SubProfile get activeProfile => _profiles.firstWhere(
        (p) => p.id == _activeProfileId,
        orElse: () => _profiles.isNotEmpty
            ? _profiles.first
            : const SubProfile(
                id: 'p_titular',
                name: 'Meu Perfil',
                relationship: 'Titular',
                colorHex: 0xFF007991,
              ),
      );

  List<TreatmentItem> get activeProfileTreatments => _treatments
      .where((t) => t.profileId == _activeProfileId)
      .toList();

  List<DailyLogEntry> get activeProfileLogs =>
      _logs.where((l) => l.profileId == _activeProfileId).toList();

  List<DoctorSpecialist> get activeProfileDoctors =>
      _doctors.where((d) => d.profileId == _activeProfileId).toList();

  List<MedicalAppointment> get activeProfileAppointments => _appointments
      .where((a) => a.profileId == _activeProfileId)
      .toList()
    ..sort((a, b) => '${a.dateKey} ${a.time}'.compareTo('${b.dateKey} ${b.time}'));

  static String formatDateKey(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static String formatDateBr(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    return '$d/$m/${dt.year}';
  }

  Future<void> initialize() async {
    if (_isLoaded) return;
    await _loadFromDiskOrSeed();
    await _fetchSecurityAudit();
    if (_vaultLockEnabled && _vaultPinHash.isNotEmpty) {
      _isVaultLocked = true;
    }
    _isLoaded = true;
    notifyListeners();
  }

  Future<void> _fetchSecurityAudit() async {
    try {
      final res = await _nativeChannel.invokeMethod<Map>('getSecurityAudit');
      if (res != null) {
        _securityAudit = Map<String, dynamic>.from(res);
      }
    } catch (_) {}
  }

  Future<File> _getDbFile() async {
    try {
      final dirPath = await _nativeChannel.invokeMethod<String>('getStorageDir');
      if (dirPath != null && dirPath.isNotEmpty) {
        return File('$dirPath/drogabit_db_v1.json');
      }
    } catch (_) {}
    return File('${Directory.systemTemp.path}/drogabit_db_v1.json');
  }

  Future<void> _loadFromDiskOrSeed() async {
    try {
      final file = await _getDbFile();
      if (await file.exists()) {
        final content = await file.readAsString();
        if (content.trim().isNotEmpty) {
          _importFromJsonMap(jsonDecode(content) as Map<String, dynamic>);
          return;
        }
      }
    } catch (_) {}
    _seedInitialData();
    await _saveToDisk();
  }

  Future<void> _saveToDisk() async {
    try {
      final file = await _getDbFile();
      final jsonStr =
          const JsonEncoder.withIndent('  ').convert(exportToJsonMap());
      await file.writeAsString(jsonStr);
    } catch (_) {}
  }

  Map<String, dynamic> exportToJsonMap() => {
        'version': 2,
        'exportedAt': DateTime.now().toIso8601String(),
        'activeProfileId': _activeProfileId,
        'themeMode': _themeMode.name,
        'vaultLockEnabled': _vaultLockEnabled,
        'vaultPinHash': _vaultPinHash,
        'glucoseTargetMin': _glucoseTargetMin,
        'glucoseTargetMax': _glucoseTargetMax,
        'weightGoalKg': _weightGoalKg,
        'profiles': _profiles.map((p) => p.toJson()).toList(),
        'treatments': _treatments.map((t) => t.toJson()).toList(),
        'logs': _logs.map((l) => l.toJson()).toList(),
        'doctors': _doctors.map((d) => d.toJson()).toList(),
        'appointments': _appointments.map((a) => a.toJson()).toList(),
      };

  void _importFromJsonMap(Map<String, dynamic> map) {
    _activeProfileId = (map['activeProfileId'] as String?) ?? 'p_titular';
    final themeStr = (map['themeMode'] as String?) ?? 'system';
    _themeMode = ThemeMode.values.firstWhere(
      (e) => e.name == themeStr,
      orElse: () => ThemeMode.system,
    );
    _vaultLockEnabled = (map['vaultLockEnabled'] as bool?) ?? false;
    _vaultPinHash = (map['vaultPinHash'] as String?) ?? '';
    if (_vaultPinHash.isEmpty) {
      _vaultLockEnabled = false;
    }
    _glucoseTargetMin = (map['glucoseTargetMin'] as num?)?.toInt() ?? 70;
    _glucoseTargetMax = (map['glucoseTargetMax'] as num?)?.toInt() ?? 140;
    _weightGoalKg = (map['weightGoalKg'] as num?)?.toDouble() ?? 74.0;

    _profiles = ((map['profiles'] as List?) ?? const [])
        .map((e) => SubProfile.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    _treatments = ((map['treatments'] as List?) ?? const [])
        .map((e) => TreatmentItem.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    _logs = ((map['logs'] as List?) ?? const [])
        .map((e) => DailyLogEntry.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    _doctors = ((map['doctors'] as List?) ?? const [])
        .map((e) =>
            DoctorSpecialist.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    _appointments = ((map['appointments'] as List?) ?? const [])
        .map((e) =>
            MedicalAppointment.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();

    if (_profiles.isEmpty) {
      _seedInitialData();
    }
  }

  Future<bool> importFromJsonString(String rawJson) async {
    try {
      final decoded = jsonDecode(rawJson) as Map<String, dynamic>;
      _importFromJsonMap(decoded);
      await _saveToDisk();
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  // ===========================================================================
  // COFRE BIOMÉTRICO / PIN LOCAL & BACKUP CRIPTOGRAFADO AES-256-GCM
  // ===========================================================================
  void lockVaultNow() {
    if (_vaultPinHash.isEmpty) return;
    _isVaultLocked = true;
    notifyListeners();
  }

  Future<bool> unlockWithPin(String enteredPin) async {
    final trimmed = enteredPin.trim();
    if (trimmed.isEmpty || _vaultPinHash.isEmpty) return false;
    try {
      final ok = await _nativeChannel.invokeMethod<bool>('verifyPin', {
        'pin': trimmed,
        'storedHash': _vaultPinHash,
      });
      if (ok == true) {
        _isVaultLocked = false;
        notifyListeners();
        return true;
      }
    } catch (_) {}
    return false;
  }

  Future<bool> unlockWithBiometricsOrDeviceCredential() async {
    try {
      final ok = await _nativeChannel.invokeMethod<bool>('authenticateDevice', {
        'title': 'Desbloquear Cofre DrogaBit',
        'description': 'Use sua impressão digital ou PIN do aparelho',
      });
      if (ok == true) {
        _isVaultLocked = false;
        notifyListeners();
        return true;
      }
    } catch (_) {}
    return false;
  }

  Future<bool> configureVaultSecurity({
    required bool enabled,
    required String pin,
  }) async {
    final trimmed = pin.trim();
    if (trimmed.isNotEmpty) {
      if (trimmed.length < 4) return false;
      final hashed = await _nativeChannel.invokeMethod<String>('hashPin', {
        'pin': trimmed,
      });
      if (hashed == null || hashed.isEmpty) return false;
      _vaultPinHash = hashed;
    }
    if (enabled && _vaultPinHash.isEmpty) {
      return false;
    }
    _vaultLockEnabled = enabled;
    if (!enabled) {
      _isVaultLocked = false;
    }
    await _saveToDisk();
    notifyListeners();
    return true;
  }

  /// LGPD (Art. 18, VI): elimina todos os dados locais armazenados no aparelho.
  Future<void> wipeAllLocalData() async {
    try {
      final file = await _getDbFile();
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {}
    _treatments = [];
    _logs = [];
    _doctors = [];
    _appointments = [];
    _vaultLockEnabled = false;
    _vaultPinHash = '';
    _isVaultLocked = false;
    _profiles = [
      const SubProfile(
        id: 'p_titular',
        name: 'Perfil Principal',
        relationship: 'Titular',
        colorHex: 0xFF007991,
      ),
    ];
    _activeProfileId = 'p_titular';
    await _saveToDisk();
    notifyListeners();
  }

  Future<String> exportEncryptedBackupAesGcm(String password) async {
    final plainJson = const JsonEncoder().convert(exportToJsonMap());
    try {
      final res = await _nativeChannel.invokeMethod<String>('encryptAesGcm', {
        'plainText': plainJson,
        'password': password,
      });
      if (res != null && res.isNotEmpty) {
        return res;
      }
    } catch (_) {}
    // Fallback determinístico caso executado fora do Android
    final b64 = base64Encode(utf8.encode(plainJson));
    return 'DROGABIT_LOCAL_B64:$b64';
  }

  Future<bool> importEncryptedBackupAesGcm(
    String encryptedPayload,
    String password,
  ) async {
    try {
      final trimmed = encryptedPayload.trim();
      String plainJson;
      if (trimmed.startsWith('DROGABIT_AES256GCM_V1:')) {
        final decrypted =
            await _nativeChannel.invokeMethod<String>('decryptAesGcm', {
          'payload': trimmed,
          'password': password,
        });
        if (decrypted == null || decrypted.isEmpty) return false;
        plainJson = decrypted;
      } else if (trimmed.startsWith('DROGABIT_LOCAL_B64:')) {
        plainJson =
            utf8.decode(base64Decode(trimmed.substring('DROGABIT_LOCAL_B64:'.length)));
      } else {
        plainJson = trimmed;
      }
      return await importFromJsonString(plainJson);
    } catch (_) {
      return false;
    }
  }

  // ===========================================================================
  // OTIMIZADOR AUTOMÁTICO DE HORÁRIOS ("CRONOGRAMA FARMACÊUTICO")
  // ===========================================================================
  List<ScheduleOptimizationSuggestion> getScheduleOptimizationPlan() {
    return PharmacistScheduleOptimizer.generatePlan(activeProfileTreatments);
  }

  Future<int> applyScheduleOptimizationPlan() async {
    final suggestions = getScheduleOptimizationPlan();
    var changedCount = 0;
    for (final s in suggestions) {
      if (!s.hasChange) continue;
      final idx = _treatments.indexWhere((t) => t.id == s.treatmentId);
      if (idx >= 0) {
        _treatments[idx] = _treatments[idx].copyWith(times: s.recommendedTimes);
        changedCount++;
      }
    }
    if (changedCount > 0) {
      await _saveToDisk();
      notifyListeners();
    }
    return changedCount;
  }

  void _seedInitialData() {
    final now = DateTime.now();
    final todayKey = formatDateKey(now);
    final yesterdayKey = formatDateKey(now.subtract(const Duration(days: 1)));
    final twoDaysAgoKey = formatDateKey(now.subtract(const Duration(days: 2)));
    final startIso = formatDateKey(now.subtract(const Duration(days: 30)));
    final taperStartIso = formatDateKey(now.subtract(const Duration(days: 6)));

    _profiles = [
      const SubProfile(
        id: 'p_titular',
        name: 'Perfil Principal (Exemplo)',
        relationship: 'Titular',
        colorHex: 0xFF007991,
        birthYear: 1984,
        heightCm: 175.0,
        targetWaterMl: 2500,
      ),
      const SubProfile(
        id: 'p_mae',
        name: 'Familiar (Exemplo)',
        relationship: 'Dependente',
        colorHex: 0xFF6C3FCC,
        birthYear: 1954,
        heightCm: 162.0,
        targetWaterMl: 2000,
      ),
    ];

    _doctors = [
      const DoctorSpecialist(
        id: 'doc_1',
        profileId: 'p_titular',
        name: 'Dra. Exemplo Cardiologia',
        specialty: 'Cardiologia e Clínica Médica',
        crm: 'CRM-UF 000000',
        phone: '(00) 0000-0000',
        address: 'Consultório Exemplo, 000',
        notes: 'Registro de exemplo (pode ser editado ou excluído).',
      ),
      const DoctorSpecialist(
        id: 'doc_2',
        profileId: 'p_titular',
        name: 'Dr. Exemplo Endocrinologia',
        specialty: 'Endocrinologia e Metabologia',
        crm: 'CRM-UF 000001',
        phone: '(00) 0000-0001',
        address: 'Consultório Exemplo, 001',
        notes: 'Registro de exemplo (pode ser editado ou excluído).',
      ),
    ];

    _treatments = [
      TreatmentItem(
        id: 'med_levotiroxina',
        profileId: 'p_titular',
        name: 'Levotiroxina Sódica 50 mcg',
        activePrinciple: 'Levotiroxina',
        category: TreatmentCategory.medication,
        unit: 'comprimido(s)',
        dosePerIntake: 1,
        times: const ['07:00'],
        frequencyType: FrequencyType.daily,
        startDateIso: startIso,
        intakeAdvice: 'Em jejum (30 min antes do café)',
        trackInventory: true,
        currentStock: 24,
        packageSize: 30,
        lowStockThreshold: 7,
        prescriberId: 'doc_2',
        notes: 'Tomar com meio copo de água pura.',
        colorHex: 0xFF007991,
      ),
      TreatmentItem(
        id: 'med_losartana',
        profileId: 'p_titular',
        name: 'Losartana Potássica 50 mg',
        activePrinciple: 'Losartana',
        category: TreatmentCategory.medication,
        unit: 'comprimido(s)',
        dosePerIntake: 1,
        times: const ['08:00', '20:00'],
        frequencyType: FrequencyType.daily,
        startDateIso: startIso,
        intakeAdvice: 'Sem restrição',
        trackInventory: true,
        currentStock: 9,
        packageSize: 30,
        lowStockThreshold: 10,
        criticalAlert: true,
        prescriberId: 'doc_1',
        notes: 'Controle contínuo da pressão arterial.',
        colorHex: 0xFF2E90E5,
      ),
      TreatmentItem(
        id: 'med_calcio',
        profileId: 'p_titular',
        name: 'Carbonato de Cálcio + Vit. D3',
        activePrinciple: 'Carbonato de Cálcio',
        category: TreatmentCategory.medication,
        unit: 'cápsula(s)',
        dosePerIntake: 1,
        times: const ['12:30'],
        frequencyType: FrequencyType.daily,
        startDateIso: startIso,
        intakeAdvice: 'Após a refeição',
        trackInventory: true,
        currentStock: 42,
        packageSize: 60,
        lowStockThreshold: 10,
        prescriberId: 'doc_2',
        notes: 'Mantido no almoço para não interferir na Levotiroxina.',
        colorHex: 0xFF26B072,
      ),
      // Exemplo de medicamento com Protocolo de Desmame Gradual (Tapering) ativo!
      TreatmentItem(
        id: 'med_prednisona_taper',
        profileId: 'p_titular',
        name: 'Prednisona (Desmame Gradual)',
        activePrinciple: 'Prednisona',
        category: TreatmentCategory.medication,
        unit: 'mg',
        dosePerIntake: 10,
        times: const ['08:00'],
        frequencyType: FrequencyType.daily,
        startDateIso: taperStartIso,
        intakeAdvice: 'Após a refeição',
        trackInventory: true,
        currentStock: 120,
        packageSize: 100,
        lowStockThreshold: 20,
        colorHex: 0xFFE35205,
        notes: 'Protocolo automático: 20mg (5d) -> 10mg (5d) -> 5mg (5d).',
        taperingSteps: const [
          TaperingStep(durationDays: 5, dose: 20),
          TaperingStep(durationDays: 5, dose: 10),
          TaperingStep(durationDays: 5, dose: 5),
        ],
      ),
      TreatmentItem(
        id: 'med_insulina_glp1',
        profileId: 'p_titular',
        name: 'Semaglutida / Caneta Subcutânea',
        activePrinciple: 'Semaglutida',
        category: TreatmentCategory.medication,
        unit: 'injeção(ões)',
        dosePerIntake: 1,
        times: const ['09:00'],
        frequencyType: FrequencyType.specificWeekdays,
        weekdays: List<int>.filled(1, now.weekday),
        startDateIso: startIso,
        intakeAdvice: 'Sem restrição',
        trackInventory: true,
        currentStock: 3,
        packageSize: 4,
        lowStockThreshold: 1,
        isInjectable: true,
        prescriberId: 'doc_2',
        notes: 'Alternar local de aplicação entre abdômen, coxa e braço.',
        colorHex: 0xFF6C3FCC,
      ),
      TreatmentItem(
        id: 'meas_pa',
        profileId: 'p_titular',
        name: 'Pressão Arterial e Pulso',
        category: TreatmentCategory.measurement,
        unit: 'mmHg',
        dosePerIntake: 1,
        times: const ['08:15', '20:15'],
        frequencyType: FrequencyType.daily,
        startDateIso: startIso,
        intakeAdvice: 'Em repouso por 5 min',
        trackInventory: false,
        colorHex: 0xFFD73434,
      ),
      TreatmentItem(
        id: 'meas_glicemia',
        profileId: 'p_titular',
        name: 'Glicemia Capilar',
        category: TreatmentCategory.measurement,
        unit: 'mg/dL',
        dosePerIntake: 1,
        times: const ['07:30'],
        frequencyType: FrequencyType.daily,
        startDateIso: startIso,
        intakeAdvice: 'Em jejum',
        trackInventory: false,
        colorHex: 0xFFFF9600,
      ),
      TreatmentItem(
        id: 'act_agua',
        profileId: 'p_titular',
        name: 'Hidratação (Copo 250 mL)',
        category: TreatmentCategory.activity,
        unit: 'mL',
        dosePerIntake: 250,
        times: const ['10:00', '14:30', '17:00'],
        frequencyType: FrequencyType.daily,
        startDateIso: startIso,
        intakeAdvice: 'Com bastante água',
        trackInventory: false,
        colorHex: 0xFF0092BC,
      ),
      TreatmentItem(
        id: 'symp_diario',
        profileId: 'p_titular',
        name: 'Check-up de Humor e Sintomas',
        category: TreatmentCategory.symptom,
        unit: 'avaliação',
        dosePerIntake: 1,
        times: const ['21:00'],
        frequencyType: FrequencyType.daily,
        startDateIso: startIso,
        trackInventory: false,
        colorHex: 0xFF9E66C0,
      ),
      TreatmentItem(
        id: 'med_mae_anlodipino',
        profileId: 'p_mae',
        name: 'Besilato de Anlodipino 5 mg',
        activePrinciple: 'Anlodipino',
        category: TreatmentCategory.medication,
        unit: 'comprimido(s)',
        dosePerIntake: 1,
        times: const ['08:00'],
        frequencyType: FrequencyType.daily,
        startDateIso: startIso,
        intakeAdvice: 'Após a refeição',
        trackInventory: true,
        currentStock: 18,
        packageSize: 30,
        lowStockThreshold: 7,
        colorHex: 0xFF6C3FCC,
      ),
    ];

    _appointments = [
      MedicalAppointment(
        id: 'app_1',
        profileId: 'p_titular',
        doctorId: 'doc_1',
        doctorName: 'Dra. Exemplo Cardiologia',
        specialty: 'Cardiologia',
        dateKey: formatDateKey(now.add(const Duration(days: 5))),
        time: '14:30',
        location: 'Consultório Exemplo, 000',
        questions: const [
          AppointmentQuestion(
            id: 'q1',
            question: 'Posso manter o horário da Losartana às 08h e 20h?',
            asked: true,
            answerNotes: 'Confirmado, manter intervalo de 12h.',
          ),
          AppointmentQuestion(
            id: 'q2',
            question: 'Verificar se a meta de pressão abaixo de 130x80 mmHg está adequada.',
            asked: false,
          ),
          AppointmentQuestion(
            id: 'q3',
            question: 'Solicitar renovação da receita para os próximos 6 meses.',
            asked: false,
          ),
        ],
        summaryNotes: 'Levar relatório exportado do DrogaBit.',
      ),
    ];

    _logs = [
      DailyLogEntry(
        id: 'log_hist_1',
        profileId: 'p_titular',
        treatmentId: 'med_levotiroxina',
        treatmentName: 'Levotiroxina Sódica 50 mcg',
        category: TreatmentCategory.medication,
        dateKey: twoDaysAgoKey,
        scheduledTime: '07:00',
        status: TaskResolutionStatus.confirmed,
        resolvedAtIso: '${twoDaysAgoKey}T07:02:00',
        doseTaken: 1,
        unit: 'comprimido(s)',
      ),
      DailyLogEntry(
        id: 'log_hist_2',
        profileId: 'p_titular',
        treatmentId: 'med_losartana',
        treatmentName: 'Losartana Potássica 50 mg',
        category: TreatmentCategory.medication,
        dateKey: twoDaysAgoKey,
        scheduledTime: '08:00',
        status: TaskResolutionStatus.confirmed,
        resolvedAtIso: '${twoDaysAgoKey}T08:05:00',
        doseTaken: 1,
        unit: 'comprimido(s)',
      ),
      DailyLogEntry(
        id: 'log_hist_3',
        profileId: 'p_titular',
        treatmentId: 'meas_pa',
        treatmentName: 'Pressão Arterial e Pulso',
        category: TreatmentCategory.measurement,
        dateKey: twoDaysAgoKey,
        scheduledTime: '08:15',
        status: TaskResolutionStatus.confirmed,
        resolvedAtIso: '${twoDaysAgoKey}T08:16:00',
        unit: 'mmHg',
        value1: 124,
        value2: 78,
        value3: 68,
      ),
      DailyLogEntry(
        id: 'log_hist_4',
        profileId: 'p_titular',
        treatmentId: 'meas_glicemia',
        treatmentName: 'Glicemia Capilar',
        category: TreatmentCategory.measurement,
        dateKey: twoDaysAgoKey,
        scheduledTime: '07:30',
        status: TaskResolutionStatus.confirmed,
        resolvedAtIso: '${twoDaysAgoKey}T07:31:00',
        unit: 'mg/dL',
        value1: 94,
      ),
      DailyLogEntry(
        id: 'log_hist_5',
        profileId: 'p_titular',
        treatmentId: 'med_levotiroxina',
        treatmentName: 'Levotiroxina Sódica 50 mcg',
        category: TreatmentCategory.medication,
        dateKey: yesterdayKey,
        scheduledTime: '07:00',
        status: TaskResolutionStatus.confirmed,
        resolvedAtIso: '${yesterdayKey}T07:01:00',
        doseTaken: 1,
        unit: 'comprimido(s)',
      ),
      DailyLogEntry(
        id: 'log_hist_6',
        profileId: 'p_titular',
        treatmentId: 'med_losartana',
        treatmentName: 'Losartana Potássica 50 mg',
        category: TreatmentCategory.medication,
        dateKey: yesterdayKey,
        scheduledTime: '08:00',
        status: TaskResolutionStatus.confirmed,
        resolvedAtIso: '${yesterdayKey}T08:03:00',
        doseTaken: 1,
        unit: 'comprimido(s)',
      ),
      DailyLogEntry(
        id: 'log_hist_7',
        profileId: 'p_titular',
        treatmentId: 'meas_pa',
        treatmentName: 'Pressão Arterial e Pulso',
        category: TreatmentCategory.measurement,
        dateKey: yesterdayKey,
        scheduledTime: '08:15',
        status: TaskResolutionStatus.confirmed,
        resolvedAtIso: '${yesterdayKey}T08:18:00',
        unit: 'mmHg',
        value1: 121,
        value2: 76,
        value3: 66,
      ),
      DailyLogEntry(
        id: 'log_hist_8',
        profileId: 'p_titular',
        treatmentId: 'meas_glicemia',
        treatmentName: 'Glicemia Capilar',
        category: TreatmentCategory.measurement,
        dateKey: yesterdayKey,
        scheduledTime: '07:30',
        status: TaskResolutionStatus.confirmed,
        resolvedAtIso: '${yesterdayKey}T07:32:00',
        unit: 'mg/dL',
        value1: 91,
      ),
      DailyLogEntry(
        id: 'log_hist_9',
        profileId: 'p_titular',
        treatmentId: 'med_insulina_glp1',
        treatmentName: 'Semaglutida / Caneta Subcutânea',
        category: TreatmentCategory.medication,
        dateKey: twoDaysAgoKey,
        scheduledTime: '09:00',
        status: TaskResolutionStatus.confirmed,
        resolvedAtIso: '${twoDaysAgoKey}T09:05:00',
        doseTaken: 1,
        unit: 'injeção(ões)',
        injectionSiteCode: 'ABD_SUP_ESQ',
      ),
      DailyLogEntry(
        id: 'log_today_1',
        profileId: 'p_titular',
        treatmentId: 'med_levotiroxina',
        treatmentName: 'Levotiroxina Sódica 50 mcg',
        category: TreatmentCategory.medication,
        dateKey: todayKey,
        scheduledTime: '07:00',
        status: TaskResolutionStatus.confirmed,
        resolvedAtIso: '${todayKey}T07:04:00',
        doseTaken: 1,
        unit: 'comprimido(s)',
      ),
    ];
  }

  void setThemeMode(ThemeMode mode) {
    _themeMode = mode;
    _saveToDisk();
    notifyListeners();
  }

  void setSelectedDate(DateTime date) {
    _selectedDate = DateTime(date.year, date.month, date.day);
    notifyListeners();
  }

  void setActiveProfile(String profileId) {
    _activeProfileId = profileId;
    _saveToDisk();
    notifyListeners();
  }

  void addOrUpdateProfile(SubProfile profile) {
    final idx = _profiles.indexWhere((p) => p.id == profile.id);
    if (idx >= 0) {
      _profiles[idx] = profile;
    } else {
      _profiles.add(profile);
    }
    _activeProfileId = profile.id;
    _saveToDisk();
    notifyListeners();
  }

  List<ScheduledTaskInstance> tasksForDate(DateTime date) {
    final dateKey = formatDateKey(date);
    final result = <ScheduledTaskInstance>[];

    for (final item in activeProfileTreatments) {
      if (!item.isScheduledForDate(date)) continue;
      for (final timeStr in item.times) {
        DailyLogEntry? matchedLog;
        for (final log in activeProfileLogs) {
          if (log.dateKey == dateKey &&
              log.treatmentId == item.id &&
              log.scheduledTime == timeStr) {
            matchedLog = log;
            break;
          }
        }
        result.add(
          ScheduledTaskInstance(
            item: item,
            scheduledTime: timeStr,
            targetDate: date,
            logEntry: matchedLog,
          ),
        );
      }
    }

    result.sort((a, b) => a.scheduledTime.compareTo(b.scheduledTime));
    return result;
  }

  Map<String, List<ScheduledTaskInstance>> groupedTasksForDate(DateTime date) {
    final list = tasksForDate(date);
    final grouped = <String, List<ScheduledTaskInstance>>{};
    for (final task in list) {
      grouped.putIfAbsent(task.scheduledTime, () => []).add(task);
    }
    return grouped;
  }

  List<TreatmentItem> get lowStockMedications => activeProfileTreatments
      .where((t) => t.isLowStock)
      .toList();

  List<DrugInteractionFinding> get activeDrugInteractions =>
      DrugInteractionEngine.analyze(activeProfileTreatments);

  int get currentStreakDays {
    var streak = 0;
    final today = DateTime.now();
    for (var i = 0; i < 60; i++) {
      final d = today.subtract(Duration(days: i));
      final dKey = formatDateKey(d);
      final dayLogs = activeProfileLogs.where((l) => l.dateKey == dKey).toList();
      final confirmedCount = dayLogs
          .where((l) => l.status == TaskResolutionStatus.confirmed)
          .length;
      if (confirmedCount > 0) {
        streak++;
      } else if (i > 0) {
        break;
      }
    }
    return streak;
  }

  double adherencePercentage({int days = 30}) {
    final cutoff = DateTime.now().subtract(Duration(days: days));
    final cutoffKey = formatDateKey(cutoff);
    final recentLogs =
        activeProfileLogs.where((l) => l.dateKey.compareTo(cutoffKey) >= 0).toList();
    final confirmed = recentLogs
        .where((l) => l.status == TaskResolutionStatus.confirmed)
        .length;
    final skipped = recentLogs
        .where((l) => l.status == TaskResolutionStatus.skipped)
        .length;
    final total = confirmed + skipped;
    if (total == 0) return 100.0;
    return (confirmed / total) * 100.0;
  }

  String? get lastUsedInjectionSiteCode {
    final injLogs = activeProfileLogs
        .where((l) =>
            l.injectionSiteCode != null && l.injectionSiteCode!.isNotEmpty)
        .toList()
      ..sort((a, b) => b.resolvedAtIso.compareTo(a.resolvedAtIso));
    if (injLogs.isEmpty) return null;
    return injLogs.first.injectionSiteCode;
  }

  InjectionSiteDefinition get recommendedNextInjectionSite {
    final lastUsedMap = <String, String>{};
    for (final log in activeProfileLogs) {
      final code = log.injectionSiteCode;
      if (code != null && code.isNotEmpty) {
        final existing = lastUsedMap[code];
        if (existing == null || log.resolvedAtIso.compareTo(existing) > 0) {
          lastUsedMap[code] = log.resolvedAtIso;
        }
      }
    }

    final sortedZones = List<InjectionSiteDefinition>.from(
      InjectionSiteDefinition.allZones,
    )..sort((a, b) {
        final tA = lastUsedMap[a.code];
        final tB = lastUsedMap[b.code];
        if (tA == null && tB == null) return 0;
        if (tA == null) return -1;
        if (tB == null) return 1;
        return tA.compareTo(tB);
      });

    return sortedZones.first;
  }

  Future<void> confirmTask({
    required TreatmentItem item,
    required String scheduledTime,
    DateTime? date,
    String? injectionSiteCode,
    double? value1,
    double? value2,
    double? value3,
    int? moodScore,
    List<String> symptoms = const [],
    String notes = '',
  }) async {
    final targetDate = date ?? _selectedDate;
    final dateKey = formatDateKey(targetDate);
    final effectiveDose = item.effectiveDoseForDate(targetDate);

    final existingIdx = _logs.indexWhere(
      (l) =>
          l.profileId == _activeProfileId &&
          l.dateKey == dateKey &&
          l.treatmentId == item.id &&
          l.scheduledTime == scheduledTime,
    );

    final alreadyConfirmed = existingIdx >= 0 &&
        _logs[existingIdx].status == TaskResolutionStatus.confirmed;

    if (existingIdx >= 0) {
      _logs.removeAt(existingIdx);
    }

    _logs.add(
      DailyLogEntry(
        id: 'log_${DateTime.now().microsecondsSinceEpoch}',
        profileId: _activeProfileId,
        treatmentId: item.id,
        treatmentName: item.name,
        category: item.category,
        dateKey: dateKey,
        scheduledTime: scheduledTime,
        status: TaskResolutionStatus.confirmed,
        resolvedAtIso: DateTime.now().toIso8601String(),
        doseTaken: effectiveDose,
        unit: item.unit,
        injectionSiteCode: injectionSiteCode,
        value1: value1 ??
            (item.category == TreatmentCategory.activity ? effectiveDose : null),
        value2: value2,
        value3: value3,
        moodScore: moodScore,
        symptoms: symptoms,
        notes: notes,
      ),
    );

    if (!alreadyConfirmed &&
        item.category == TreatmentCategory.medication &&
        item.trackInventory) {
      final tIdx = _treatments.indexWhere((t) => t.id == item.id);
      if (tIdx >= 0) {
        final newStock = (_treatments[tIdx].currentStock - effectiveDose)
            .clamp(0.0, 99999.0);
        _treatments[tIdx] = _treatments[tIdx].copyWith(currentStock: newStock);
      }
    }

    await _saveToDisk();
    notifyListeners();
  }

  Future<void> snoozeTask({
    required TreatmentItem item,
    required String scheduledTime,
    required int minutes,
  }) async {
    final dateKey = formatDateKey(_selectedDate);
    final now = DateTime.now().add(Duration(minutes: minutes));
    final snoozedTime =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    _logs.removeWhere(
      (l) =>
          l.profileId == _activeProfileId &&
          l.dateKey == dateKey &&
          l.treatmentId == item.id &&
          l.scheduledTime == scheduledTime,
    );

    _logs.add(
      DailyLogEntry(
        id: 'log_${DateTime.now().microsecondsSinceEpoch}',
        profileId: _activeProfileId,
        treatmentId: item.id,
        treatmentName: item.name,
        category: item.category,
        dateKey: dateKey,
        scheduledTime: scheduledTime,
        status: TaskResolutionStatus.snoozed,
        resolvedAtIso: DateTime.now().toIso8601String(),
        snoozedUntilTime: snoozedTime,
        doseTaken: item.effectiveDoseForDate(_selectedDate),
        unit: item.unit,
      ),
    );

    await _saveToDisk();
    notifyListeners();
  }

  Future<void> skipTask({
    required TreatmentItem item,
    required String scheduledTime,
    required String reason,
  }) async {
    final dateKey = formatDateKey(_selectedDate);
    final existingIdx = _logs.indexWhere(
      (l) =>
          l.profileId == _activeProfileId &&
          l.dateKey == dateKey &&
          l.treatmentId == item.id &&
          l.scheduledTime == scheduledTime,
    );

    if (existingIdx >= 0 &&
        _logs[existingIdx].status == TaskResolutionStatus.confirmed &&
        item.category == TreatmentCategory.medication &&
        item.trackInventory) {
      final tIdx = _treatments.indexWhere((t) => t.id == item.id);
      if (tIdx >= 0) {
        _treatments[tIdx] = _treatments[tIdx].copyWith(
          currentStock: _treatments[tIdx].currentStock + _logs[existingIdx].doseTaken,
        );
      }
    }

    if (existingIdx >= 0) {
      _logs.removeAt(existingIdx);
    }

    _logs.add(
      DailyLogEntry(
        id: 'log_${DateTime.now().microsecondsSinceEpoch}',
        profileId: _activeProfileId,
        treatmentId: item.id,
        treatmentName: item.name,
        category: item.category,
        dateKey: dateKey,
        scheduledTime: scheduledTime,
        status: TaskResolutionStatus.skipped,
        resolvedAtIso: DateTime.now().toIso8601String(),
        skipReason: reason,
        doseTaken: 0,
        unit: item.unit,
      ),
    );

    await _saveToDisk();
    notifyListeners();
  }

  Future<void> undoTask({
    required TreatmentItem item,
    required String scheduledTime,
  }) async {
    final dateKey = formatDateKey(_selectedDate);
    final existingIdx = _logs.indexWhere(
      (l) =>
          l.profileId == _activeProfileId &&
          l.dateKey == dateKey &&
          l.treatmentId == item.id &&
          l.scheduledTime == scheduledTime,
    );

    if (existingIdx >= 0) {
      final old = _logs[existingIdx];
      if (old.status == TaskResolutionStatus.confirmed &&
          item.category == TreatmentCategory.medication &&
          item.trackInventory) {
        final tIdx = _treatments.indexWhere((t) => t.id == item.id);
        if (tIdx >= 0) {
          _treatments[tIdx] = _treatments[tIdx].copyWith(
            currentStock: _treatments[tIdx].currentStock + old.doseTaken,
          );
        }
      }
      _logs.removeAt(existingIdx);
      await _saveToDisk();
      notifyListeners();
    }
  }

  Future<void> confirmAllForTimeSlot(String scheduledTime) async {
    final tasks = groupedTasksForDate(_selectedDate)[scheduledTime] ?? [];
    for (final t in tasks) {
      if (t.status != TaskResolutionStatus.confirmed) {
        await confirmTask(
          item: t.item,
          scheduledTime: scheduledTime,
          injectionSiteCode:
              t.item.isInjectable ? recommendedNextInjectionSite.code : null,
        );
      }
    }
  }

  Future<void> logSpontaneousEntry({
    required String name,
    required TreatmentCategory category,
    required String unit,
    double dose = 1.0,
    double? value1,
    double? value2,
    double? value3,
    int? moodScore,
    List<String> symptoms = const [],
    String? injectionSiteCode,
    String notes = '',
  }) async {
    final now = DateTime.now();
    final timeStr =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    _logs.add(
      DailyLogEntry(
        id: 'log_spont_${now.microsecondsSinceEpoch}',
        profileId: _activeProfileId,
        treatmentId: 'spont_${now.millisecondsSinceEpoch}',
        treatmentName: name,
        category: category,
        dateKey: formatDateKey(_selectedDate),
        scheduledTime: timeStr,
        status: TaskResolutionStatus.confirmed,
        resolvedAtIso: now.toIso8601String(),
        doseTaken: dose,
        unit: unit,
        value1: value1,
        value2: value2,
        value3: value3,
        moodScore: moodScore,
        symptoms: symptoms,
        injectionSiteCode: injectionSiteCode,
        notes: notes,
      ),
    );
    await _saveToDisk();
    notifyListeners();
  }

  Future<void> saveTreatment(TreatmentItem item) async {
    final idx = _treatments.indexWhere((t) => t.id == item.id);
    if (idx >= 0) {
      _treatments[idx] = item;
    } else {
      _treatments.add(item);
    }
    await _saveToDisk();
    notifyListeners();
  }

  Future<void> deleteTreatment(String id) async {
    _treatments.removeWhere((t) => t.id == id);
    await _saveToDisk();
    notifyListeners();
  }

  Future<void> togglePauseTreatment(String id) async {
    final idx = _treatments.indexWhere((t) => t.id == id);
    if (idx >= 0) {
      _treatments[idx] =
          _treatments[idx].copyWith(isPaused: !_treatments[idx].isPaused);
      await _saveToDisk();
      notifyListeners();
    }
  }

  Future<void> restockPackage(String treatmentId, {double? customAmount}) async {
    final idx = _treatments.indexWhere((t) => t.id == treatmentId);
    if (idx >= 0) {
      final addQty = customAmount ?? _treatments[idx].packageSize;
      _treatments[idx] = _treatments[idx].copyWith(
        currentStock: _treatments[idx].currentStock + addQty,
      );
      await _saveToDisk();
      notifyListeners();
    }
  }

  Future<void> saveDoctor(DoctorSpecialist doctor) async {
    final idx = _doctors.indexWhere((d) => d.id == doctor.id);
    if (idx >= 0) {
      _doctors[idx] = doctor;
    } else {
      _doctors.add(doctor);
    }
    await _saveToDisk();
    notifyListeners();
  }

  Future<void> deleteDoctor(String id) async {
    _doctors.removeWhere((d) => d.id == id);
    await _saveToDisk();
    notifyListeners();
  }

  Future<void> saveAppointment(MedicalAppointment appointment) async {
    final idx = _appointments.indexWhere((a) => a.id == appointment.id);
    if (idx >= 0) {
      _appointments[idx] = appointment;
    } else {
      _appointments.add(appointment);
    }
    await _saveToDisk();
    notifyListeners();
  }

  Future<void> toggleAppointmentQuestion(
    String appointmentId,
    String questionId,
  ) async {
    final idx = _appointments.indexWhere((a) => a.id == appointmentId);
    if (idx < 0) return;
    final app = _appointments[idx];
    final updatedQuestions = app.questions.map((q) {
      if (q.id == questionId) {
        return q.copyWith(asked: !q.asked);
      }
      return q;
    }).toList();
    _appointments[idx] = app.copyWith(questions: updatedQuestions);
    await _saveToDisk();
    notifyListeners();
  }

  Future<void> addQuestionToAppointment(
    String appointmentId,
    String questionText,
  ) async {
    final idx = _appointments.indexWhere((a) => a.id == appointmentId);
    if (idx < 0) return;
    final app = _appointments[idx];
    final updated = [
      ...app.questions,
      AppointmentQuestion(
        id: 'q_${DateTime.now().microsecondsSinceEpoch}',
        question: questionText,
      ),
    ];
    _appointments[idx] = app.copyWith(questions: updated);
    await _saveToDisk();
    notifyListeners();
  }

  Future<void> triggerNativeTestNotification({
    required String title,
    required String body,
  }) async {
    try {
      await _nativeChannel.invokeMethod('requestNotificationPermission');
      await _nativeChannel.invokeMethod('showNotification', {
        'id': DateTime.now().millisecondsSinceEpoch % 100000,
        'title': title,
        'body': body,
      });
    } catch (_) {}
  }

  Future<void> shareContent({
    required String title,
    required String content,
  }) async {
    try {
      await _nativeChannel.invokeMethod('shareText', {
        'title': title,
        'content': content,
      });
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: content));
    }
  }

  String generateMedicalReportText() {
    final p = activeProfile;
    final buf = StringBuffer();
    buf.writeln('=====================================================');
    buf.writeln('RELATÓRIO CLÍNICO DE TRATAMENTO E SAÚDE — DROGABIT');
    buf.writeln('100% Gerado Localmente no Dispositivo (Zero Nuvem)');
    buf.writeln('=====================================================');
    buf.writeln('Paciente: ${p.name} (${p.relationship})');
    buf.writeln('Ano de Nascimento: ${p.birthYear} | Altura: ${p.heightCm.toStringAsFixed(0)} cm');
    buf.writeln('Data de Emissão: ${formatDateBr(DateTime.now())}');
    buf.writeln('Adesão Terapêutica (30 dias): ${adherencePercentage().toStringAsFixed(1)}%');
    buf.writeln('Ofensiva Atual (Streak): $currentStreakDays dia(s)');
    buf.writeln('');
    buf.writeln('--- 1. PLANO DE MEDICAMENTOS E TRATAMENTOS ATIVOS ---');
    for (final t in activeProfileTreatments) {
      final statusStr = t.isPaused ? '[PAUSADO]' : '[ATIVO]';
      final effDose = t.effectiveDoseForDate(DateTime.now());
      buf.writeln(
        '• $statusStr ${t.name} ($effDose ${t.unit}) — ${t.frequencySummaryPt}',
      );
      final taperInfo = t.taperingStatusForDate(DateTime.now());
      if (taperInfo != null) {
        buf.writeln('  Escalonamento/Desmame: $taperInfo');
      }
      if (t.intakeAdvice.isNotEmpty) {
        buf.writeln('  Orientação: ${t.intakeAdvice}');
      }
      if (t.trackInventory && t.category == TreatmentCategory.medication) {
        buf.writeln(
          '  Estoque: ${t.currentStock.toStringAsFixed(0)} ${t.unit} (${t.estimatedDaysLeft ?? "-"} dias restantes)',
        );
      }
    }

    final interactions = activeDrugInteractions;
    if (interactions.isNotEmpty) {
      buf.writeln('');
      buf.writeln('--- 2. ALERTAS DE INTERAÇÃO MEDICAMENTOSA ---');
      for (final inter in interactions) {
        buf.writeln(
          '• [${inter.severityLabelPt}] ${inter.drugA} + ${inter.drugB}: ${inter.title}',
        );
        buf.writeln('  Recomendação: ${inter.recommendation}');
      }
    }

    buf.writeln('');
    buf.writeln('--- 3. ÚLTIMOS REGISTROS E SINAIS VITAIS ---');
    final sortedLogs = List<DailyLogEntry>.from(activeProfileLogs)
      ..sort((a, b) => b.resolvedAtIso.compareTo(a.resolvedAtIso));
    for (final log in sortedLogs.take(20)) {
      var detail = '${log.doseTaken} ${log.unit}';
      if (log.value1 != null && log.value2 != null) {
        detail =
            '${log.value1!.toStringAsFixed(0)}/${log.value2!.toStringAsFixed(0)} mmHg (Pulso: ${log.value3?.toStringAsFixed(0) ?? "-"} bpm)';
      } else if (log.value1 != null) {
        detail = '${log.value1!.toStringAsFixed(1)} ${log.unit}';
      }
      if (log.injectionSiteCode != null) {
        detail +=
            ' | Local: ${InjectionSiteDefinition.labelForCode(log.injectionSiteCode)}';
      }
      buf.writeln(
        '• ${log.dateKey} ${log.scheduledTime} — ${log.treatmentName}: [${log.status.name.toUpperCase()}] ($detail)',
      );
    }

    return buf.toString();
  }
}
