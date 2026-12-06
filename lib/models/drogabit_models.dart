import 'package:material_ui/material_ui.dart';

enum TreatmentCategory {
  medication,
  measurement,
  symptom,
  activity,
}

enum FrequencyType {
  daily,
  everyXHours,
  everyXDays,
  specificWeekdays,
  cyclic,
  asNeeded,
}

enum TaskResolutionStatus {
  pending,
  confirmed,
  snoozed,
  skipped,
}

enum InteractionSeverity {
  contraindicated,
  serious,
  medium,
  low,
}

class TaperingStep {
  final int durationDays;
  final double dose;

  const TaperingStep({
    required this.durationDays,
    required this.dose,
  });

  Map<String, dynamic> toJson() => {
        'durationDays': durationDays,
        'dose': dose,
      };

  factory TaperingStep.fromJson(Map<String, dynamic> json) => TaperingStep(
        durationDays: (json['durationDays'] as num?)?.toInt() ?? 7,
        dose: (json['dose'] as num?)?.toDouble() ?? 1.0,
      );
}

class SubProfile {
  final String id;
  final String name;
  final String relationship;
  final int colorHex;
  final int birthYear;
  final double heightCm;
  final int targetWaterMl;

  const SubProfile({
    required this.id,
    required this.name,
    required this.relationship,
    required this.colorHex,
    this.birthYear = 1985,
    this.heightCm = 172.0,
    this.targetWaterMl = 2250,
  });

  SubProfile copyWith({
    String? name,
    String? relationship,
    int? colorHex,
    int? birthYear,
    double? heightCm,
    int? targetWaterMl,
  }) {
    return SubProfile(
      id: id,
      name: name ?? this.name,
      relationship: relationship ?? this.relationship,
      colorHex: colorHex ?? this.colorHex,
      birthYear: birthYear ?? this.birthYear,
      heightCm: heightCm ?? this.heightCm,
      targetWaterMl: targetWaterMl ?? this.targetWaterMl,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'relationship': relationship,
        'colorHex': colorHex,
        'birthYear': birthYear,
        'heightCm': heightCm,
        'targetWaterMl': targetWaterMl,
      };

  factory SubProfile.fromJson(Map<String, dynamic> json) => SubProfile(
        id: json['id'] as String,
        name: json['name'] as String,
        relationship: (json['relationship'] as String?) ?? 'Titular',
        colorHex: (json['colorHex'] as num?)?.toInt() ?? 0xFF007991,
        birthYear: (json['birthYear'] as num?)?.toInt() ?? 1985,
        heightCm: (json['heightCm'] as num?)?.toDouble() ?? 172.0,
        targetWaterMl: (json['targetWaterMl'] as num?)?.toInt() ?? 2250,
      );
}

class TreatmentItem {
  final String id;
  final String profileId;
  final String name;
  final String activePrinciple;
  final TreatmentCategory category;
  final String unit;
  final double dosePerIntake;
  final List<String> times; // HH:mm
  final FrequencyType frequencyType;
  final int intervalValue; // A cada X dias ou X horas
  final List<int> weekdays; // 1 = Seg .. 7 = Dom
  final int cycleActiveDays;
  final int cyclePauseDays;
  final String startDateIso;
  final String? endDateIso;
  final String intakeAdvice;
  final bool trackInventory;
  final double currentStock;
  final double packageSize;
  final double lowStockThreshold;
  final bool isInjectable;
  final bool criticalAlert;
  final String? prescriberId;
  final String notes;
  final bool isPaused;
  final int colorHex;
  final List<TaperingStep> taperingSteps;

  const TreatmentItem({
    required this.id,
    required this.profileId,
    required this.name,
    this.activePrinciple = '',
    this.category = TreatmentCategory.medication,
    this.unit = 'comprimido(s)',
    this.dosePerIntake = 1.0,
    required this.times,
    this.frequencyType = FrequencyType.daily,
    this.intervalValue = 1,
    this.weekdays = const [1, 2, 3, 4, 5, 6, 7],
    this.cycleActiveDays = 21,
    this.cyclePauseDays = 7,
    required this.startDateIso,
    this.endDateIso,
    this.intakeAdvice = 'Sem restrição',
    this.trackInventory = true,
    this.currentStock = 30.0,
    this.packageSize = 30.0,
    this.lowStockThreshold = 7.0,
    this.isInjectable = false,
    this.criticalAlert = false,
    this.prescriberId,
    this.notes = '',
    this.isPaused = false,
    this.colorHex = 0xFF007991,
    this.taperingSteps = const [],
  });

  bool get hasTapering => taperingSteps.isNotEmpty;

  /// Calcula a dose automática do dia se houver protocolo de Desmame / Escalonamento
  double effectiveDoseForDate(DateTime date) {
    if (taperingSteps.isEmpty) return dosePerIntake;
    final targetDay = DateTime(date.year, date.month, date.day);
    final startParsed = DateTime.tryParse(startDateIso);
    final startDay = startParsed != null
        ? DateTime(startParsed.year, startParsed.month, startParsed.day)
        : targetDay;
    final elapsedDays = targetDay.difference(startDay).inDays;
    if (elapsedDays < 0) return taperingSteps.first.dose;

    var accumulated = 0;
    for (final step in taperingSteps) {
      accumulated += step.durationDays;
      if (elapsedDays < accumulated) {
        return step.dose;
      }
    }
    return taperingSteps.last.dose;
  }

  /// Retorna descrição legível da etapa atual do desmame na data selecionada
  String? taperingStatusForDate(DateTime date) {
    if (taperingSteps.isEmpty) return null;
    final targetDay = DateTime(date.year, date.month, date.day);
    final startParsed = DateTime.tryParse(startDateIso);
    final startDay = startParsed != null
        ? DateTime(startParsed.year, startParsed.month, startParsed.day)
        : targetDay;
    final elapsedDays = targetDay.difference(startDay).inDays;
    final totalDays =
        taperingSteps.fold<int>(0, (sum, step) => sum + step.durationDays);

    if (elapsedDays < 0) {
      return 'Desmame inicia em $startDateIso (Etapa 1/${taperingSteps.length})';
    }
    var accumulated = 0;
    for (var i = 0; i < taperingSteps.length; i++) {
      final step = taperingSteps[i];
      final stepStart = accumulated;
      accumulated += step.durationDays;
      if (elapsedDays < accumulated) {
        final dayInStep = (elapsedDays - stepStart) + 1;
        return 'Desmame Etapa ${i + 1}/${taperingSteps.length} (Dia $dayInStep de ${step.durationDays}): ${step.dose} $unit';
      }
    }
    return 'Desmame concluído ($totalDays dias) — Dose final: ${taperingSteps.last.dose} $unit';
  }

  double get dailyConsumption {
    if (isPaused || frequencyType == FrequencyType.asNeeded || times.isEmpty) {
      return 0.0;
    }
    final activeDose = effectiveDoseForDate(DateTime.now());
    final intakesPerActiveDay = times.length * activeDose;
    switch (frequencyType) {
      case FrequencyType.daily:
      case FrequencyType.everyXHours:
        return intakesPerActiveDay;
      case FrequencyType.everyXDays:
        return intakesPerActiveDay / (intervalValue <= 0 ? 1 : intervalValue);
      case FrequencyType.specificWeekdays:
        return intakesPerActiveDay * (weekdays.length / 7.0);
      case FrequencyType.cyclic:
        final totalCycle = cycleActiveDays + cyclePauseDays;
        if (totalCycle <= 0) return intakesPerActiveDay;
        return intakesPerActiveDay * (cycleActiveDays / totalCycle);
      case FrequencyType.asNeeded:
        return 0.0;
    }
  }

  int? get estimatedDaysLeft {
    if (!trackInventory || category != TreatmentCategory.medication) return null;
    final daily = dailyConsumption;
    if (daily <= 0) return null;
    return (currentStock / daily).floor();
  }

  DateTime? get estimatedRunOutDate {
    final days = estimatedDaysLeft;
    if (days == null) return null;
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day).add(Duration(days: days));
  }

  bool get isLowStock {
    if (!trackInventory || category != TreatmentCategory.medication || isPaused) {
      return false;
    }
    if (currentStock <= lowStockThreshold) return true;
    final days = estimatedDaysLeft;
    return days != null && days <= 5;
  }

  bool isScheduledForDate(DateTime date) {
    if (isPaused) return false;
    if (frequencyType == FrequencyType.asNeeded) return false;

    final targetDay = DateTime(date.year, date.month, date.day);
    final startParsed = DateTime.tryParse(startDateIso);
    final startDay = startParsed != null
        ? DateTime(startParsed.year, startParsed.month, startParsed.day)
        : targetDay;

    if (targetDay.isBefore(startDay)) return false;

    if (endDateIso != null && endDateIso!.isNotEmpty) {
      final endParsed = DateTime.tryParse(endDateIso!);
      if (endParsed != null) {
        final endDay = DateTime(endParsed.year, endParsed.month, endParsed.day);
        if (targetDay.isAfter(endDay)) return false;
      }
    }

    // Se tem protocolo de desmame com duração total finita, verifica se já encerrou
    if (taperingSteps.isNotEmpty) {
      final totalTaperDays =
          taperingSteps.fold<int>(0, (sum, s) => sum + s.durationDays);
      final diffFromStart = targetDay.difference(startDay).inDays;
      if (diffFromStart >= totalTaperDays) return false;
    }

    final diffDays = targetDay.difference(startDay).inDays;

    switch (frequencyType) {
      case FrequencyType.daily:
      case FrequencyType.everyXHours:
        return true;
      case FrequencyType.everyXDays:
        final step = intervalValue <= 0 ? 1 : intervalValue;
        return diffDays % step == 0;
      case FrequencyType.specificWeekdays:
        return weekdays.contains(targetDay.weekday);
      case FrequencyType.cyclic:
        final totalCycle = cycleActiveDays + cyclePauseDays;
        if (totalCycle <= 0) return true;
        final dayInCycle = diffDays % totalCycle;
        return dayInCycle < cycleActiveDays;
      case FrequencyType.asNeeded:
        return false;
    }
  }

  String get frequencySummaryPt {
    final taperSuffix = taperingSteps.isNotEmpty
        ? ' • [Desmame em ${taperingSteps.length} etapas]'
        : '';
    switch (frequencyType) {
      case FrequencyType.daily:
        return (times.length == 1
                ? 'Uma vez ao dia (${times.first})'
                : '${times.length}x ao dia (${times.join(", ")})') +
            taperSuffix;
      case FrequencyType.everyXHours:
        return 'A cada $intervalValue horas (${times.join(", ")})$taperSuffix';
      case FrequencyType.everyXDays:
        return 'A cada $intervalValue dias (${times.join(", ")})$taperSuffix';
      case FrequencyType.specificWeekdays:
        const names = {
          1: 'Seg',
          2: 'Ter',
          3: 'Qua',
          4: 'Qui',
          5: 'Sex',
          6: 'Sáb',
          7: 'Dom'
        };
        final daysStr = weekdays.map((d) => names[d] ?? '').join(', ');
        return '$daysStr (${times.join(", ")})$taperSuffix';
      case FrequencyType.cyclic:
        return 'Ciclo: $cycleActiveDays dias ativo / $cyclePauseDays dias pausa$taperSuffix';
      case FrequencyType.asNeeded:
        return 'Quando necessário (SOS / Sem alarme fixo)';
    }
  }

  TreatmentItem copyWith({
    String? name,
    String? activePrinciple,
    TreatmentCategory? category,
    String? unit,
    double? dosePerIntake,
    List<String>? times,
    FrequencyType? frequencyType,
    int? intervalValue,
    List<int>? weekdays,
    int? cycleActiveDays,
    int? cyclePauseDays,
    String? startDateIso,
    String? endDateIso,
    String? intakeAdvice,
    bool? trackInventory,
    double? currentStock,
    double? packageSize,
    double? lowStockThreshold,
    bool? isInjectable,
    bool? criticalAlert,
    String? prescriberId,
    String? notes,
    bool? isPaused,
    int? colorHex,
    List<TaperingStep>? taperingSteps,
  }) {
    return TreatmentItem(
      id: id,
      profileId: profileId,
      name: name ?? this.name,
      activePrinciple: activePrinciple ?? this.activePrinciple,
      category: category ?? this.category,
      unit: unit ?? this.unit,
      dosePerIntake: dosePerIntake ?? this.dosePerIntake,
      times: times ?? this.times,
      frequencyType: frequencyType ?? this.frequencyType,
      intervalValue: intervalValue ?? this.intervalValue,
      weekdays: weekdays ?? this.weekdays,
      cycleActiveDays: cycleActiveDays ?? this.cycleActiveDays,
      cyclePauseDays: cyclePauseDays ?? this.cyclePauseDays,
      startDateIso: startDateIso ?? this.startDateIso,
      endDateIso: endDateIso ?? this.endDateIso,
      intakeAdvice: intakeAdvice ?? this.intakeAdvice,
      trackInventory: trackInventory ?? this.trackInventory,
      currentStock: currentStock ?? this.currentStock,
      packageSize: packageSize ?? this.packageSize,
      lowStockThreshold: lowStockThreshold ?? this.lowStockThreshold,
      isInjectable: isInjectable ?? this.isInjectable,
      criticalAlert: criticalAlert ?? this.criticalAlert,
      prescriberId: prescriberId ?? this.prescriberId,
      notes: notes ?? this.notes,
      isPaused: isPaused ?? this.isPaused,
      colorHex: colorHex ?? this.colorHex,
      taperingSteps: taperingSteps ?? this.taperingSteps,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'profileId': profileId,
        'name': name,
        'activePrinciple': activePrinciple,
        'category': category.name,
        'unit': unit,
        'dosePerIntake': dosePerIntake,
        'times': times,
        'frequencyType': frequencyType.name,
        'intervalValue': intervalValue,
        'weekdays': weekdays,
        'cycleActiveDays': cycleActiveDays,
        'cyclePauseDays': cyclePauseDays,
        'startDateIso': startDateIso,
        'endDateIso': endDateIso,
        'intakeAdvice': intakeAdvice,
        'trackInventory': trackInventory,
        'currentStock': currentStock,
        'packageSize': packageSize,
        'lowStockThreshold': lowStockThreshold,
        'isInjectable': isInjectable,
        'criticalAlert': criticalAlert,
        'prescriberId': prescriberId,
        'notes': notes,
        'isPaused': isPaused,
        'colorHex': colorHex,
        'taperingSteps': taperingSteps.map((s) => s.toJson()).toList(),
      };

  factory TreatmentItem.fromJson(Map<String, dynamic> json) => TreatmentItem(
        id: json['id'] as String,
        profileId: json['profileId'] as String,
        name: json['name'] as String,
        activePrinciple: (json['activePrinciple'] as String?) ?? '',
        category: TreatmentCategory.values.firstWhere(
          (e) => e.name == json['category'],
          orElse: () => TreatmentCategory.medication,
        ),
        unit: (json['unit'] as String?) ?? 'comprimido(s)',
        dosePerIntake: (json['dosePerIntake'] as num?)?.toDouble() ?? 1.0,
        times: ((json['times'] as List?) ?? const ['08:00'])
            .map((e) => e.toString())
            .toList(),
        frequencyType: FrequencyType.values.firstWhere(
          (e) => e.name == json['frequencyType'],
          orElse: () => FrequencyType.daily,
        ),
        intervalValue: (json['intervalValue'] as num?)?.toInt() ?? 1,
        weekdays: ((json['weekdays'] as List?) ?? const [1, 2, 3, 4, 5, 6, 7])
            .map((e) => (e as num).toInt())
            .toList(),
        cycleActiveDays: (json['cycleActiveDays'] as num?)?.toInt() ?? 21,
        cyclePauseDays: (json['cyclePauseDays'] as num?)?.toInt() ?? 7,
        startDateIso: (json['startDateIso'] as String?) ?? '2026-01-01',
        endDateIso: json['endDateIso'] as String?,
        intakeAdvice: (json['intakeAdvice'] as String?) ?? 'Sem restrição',
        trackInventory: (json['trackInventory'] as bool?) ?? true,
        currentStock: (json['currentStock'] as num?)?.toDouble() ?? 30.0,
        packageSize: (json['packageSize'] as num?)?.toDouble() ?? 30.0,
        lowStockThreshold:
            (json['lowStockThreshold'] as num?)?.toDouble() ?? 7.0,
        isInjectable: (json['isInjectable'] as bool?) ?? false,
        criticalAlert: (json['criticalAlert'] as bool?) ?? false,
        prescriberId: json['prescriberId'] as String?,
        notes: (json['notes'] as String?) ?? '',
        isPaused: (json['isPaused'] as bool?) ?? false,
        colorHex: (json['colorHex'] as num?)?.toInt() ?? 0xFF007991,
        taperingSteps: ((json['taperingSteps'] as List?) ?? const [])
            .map((e) => TaperingStep.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );
}

class ScheduleOptimizationSuggestion {
  final String treatmentId;
  final String treatmentName;
  final List<String> oldTimes;
  final List<String> recommendedTimes;
  final String clinicalReason;

  const ScheduleOptimizationSuggestion({
    required this.treatmentId,
    required this.treatmentName,
    required this.oldTimes,
    required this.recommendedTimes,
    required this.clinicalReason,
  });

  bool get hasChange => oldTimes.join(',') != recommendedTimes.join(',');
}

class PharmacistScheduleOptimizer {
  static String _norm(String s) => s
      .toLowerCase()
      .replaceAll(RegExp(r'[áàâã]'), 'a')
      .replaceAll(RegExp(r'[éê]'), 'e')
      .replaceAll(RegExp(r'[í]'), 'i')
      .replaceAll(RegExp(r'[óôõ]'), 'o')
      .replaceAll(RegExp(r'[ú]'), 'u')
      .replaceAll('ç', 'c');

  static List<ScheduleOptimizationSuggestion> generatePlan(
    List<TreatmentItem> treatments,
  ) {
    final meds = treatments
        .where((t) =>
            t.category == TreatmentCategory.medication &&
            !t.isPaused &&
            t.frequencyType != FrequencyType.asNeeded)
        .toList();

    var hasFastingMorningMed = false;
    for (final m in meds) {
      final text = _norm('${m.name} ${m.activePrinciple} ${m.intakeAdvice}');
      if (text.contains('jejum') ||
          text.contains('levotiroxina') ||
          text.contains('puran') ||
          text.contains('omeprazol') ||
          text.contains('pantoprazol') ||
          text.contains('alendronato')) {
        hasFastingMorningMed = true;
      }
    }

    final suggestions = <ScheduleOptimizationSuggestion>[];

    for (final m in meds) {
      final text = _norm('${m.name} ${m.activePrinciple} ${m.intakeAdvice}');
      final count = m.times.length;
      List<String> newTimes = List<String>.from(m.times);
      var reason = 'Horário padronizado para facilitar a adesão diária.';

      if (text.contains('levotiroxina') ||
          text.contains('puran') ||
          text.contains('euthyrox') ||
          text.contains('alendronato')) {
        newTimes = ['06:30'];
        reason =
            'Hormônio tireoidiano / bisfosfonato requer jejum absoluto (30–60 min antes do café) e isolamento de outros fármacos.';
      } else if (text.contains('omeprazol') ||
          text.contains('pantoprazol') ||
          text.contains('esomeprazol')) {
        newTimes = hasFastingMorningMed ? ['07:00'] : ['07:00'];
        reason =
            'Inibidor de bomba de prótons tem eficácia máxima 30 min antes da primeira refeição.';
      } else if (text.contains('calcio') ||
          text.contains('ferro') ||
          text.contains('sulfato ferroso') ||
          text.contains('magnesio')) {
        newTimes = count >= 2 ? ['12:30', '20:30'] : ['12:30'];
        reason =
            'Suplementos minerais (Cálcio/Ferro/Magnésio) foram deslocados para o almoço (12:30) garantindo > 4h de distância dos medicamentos em jejum.';
      } else if (text.contains('sinvastatina') ||
          text.contains('clonazepam') ||
          text.contains('zolpidem') ||
          text.contains('amitriptilina') ||
          text.contains('melatonina')) {
        newTimes = ['22:00'];
        reason =
            'Estatinas de meia-vida curta e medicamentos sedativos têm melhor ação e segurança no período noturno (22:00).';
      } else if (text.contains('prednisona') ||
          text.contains('prednisolona') ||
          text.contains('hidrocortisona') ||
          text.contains('furosemida') ||
          text.contains('hidroclorotiazida')) {
        newTimes = count >= 2 ? ['08:00', '14:00'] : ['08:00'];
        reason =
            'Corticoides (ciclo circadiano do cortisol) e diuréticos devem ser tomados pela manhã/início da tarde para não prejudicar o sono noturno.';
      } else if (count == 2) {
        newTimes = ['08:00', '20:00'];
        reason =
            'Espaçamento simétrico de 12/12h (08:00 e 20:00) para estabilidade plasmática constante.';
      } else if (count == 3) {
        newTimes = ['07:00', '15:00', '23:00'];
        reason =
            'Espaçamento simétrico de 8/8h (07:00, 15:00 e 23:00) respeitando o período de descanso noturno.';
      } else if (count == 4) {
        newTimes = ['06:00', '12:00', '18:00', '23:59'];
        reason = 'Espaçamento regular de 6/6h distribuído ao longo do dia.';
      } else if (count == 1 && m.times.first != '08:00') {
        newTimes = ['08:00'];
        reason = 'Consolidado junto ao café da manhã (08:00) para evitar esquecimentos.';
      }

      suggestions.add(
        ScheduleOptimizationSuggestion(
          treatmentId: m.id,
          treatmentName: m.name,
          oldTimes: m.times,
          recommendedTimes: newTimes,
          clinicalReason: reason,
        ),
      );
    }

    return suggestions;
  }
}

class DailyLogEntry {
  final String id;
  final String profileId;
  final String treatmentId;
  final String treatmentName;
  final TreatmentCategory category;
  final String dateKey; // YYYY-MM-DD
  final String scheduledTime; // HH:mm
  final TaskResolutionStatus status;
  final String resolvedAtIso;
  final String? snoozedUntilTime;
  final String? skipReason;
  final double doseTaken;
  final String unit;
  final String? injectionSiteCode;
  final double? value1; // Sistólica / Glicemia / Peso / Água mL
  final double? value2; // Diastólica
  final double? value3; // Pulso bpm
  final int? moodScore; // 1..5
  final List<String> symptoms;
  final String notes;

  const DailyLogEntry({
    required this.id,
    required this.profileId,
    required this.treatmentId,
    required this.treatmentName,
    required this.category,
    required this.dateKey,
    required this.scheduledTime,
    required this.status,
    required this.resolvedAtIso,
    this.snoozedUntilTime,
    this.skipReason,
    this.doseTaken = 1.0,
    this.unit = 'comprimido(s)',
    this.injectionSiteCode,
    this.value1,
    this.value2,
    this.value3,
    this.moodScore,
    this.symptoms = const [],
    this.notes = '',
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'profileId': profileId,
        'treatmentId': treatmentId,
        'treatmentName': treatmentName,
        'category': category.name,
        'dateKey': dateKey,
        'scheduledTime': scheduledTime,
        'status': status.name,
        'resolvedAtIso': resolvedAtIso,
        'snoozedUntilTime': snoozedUntilTime,
        'skipReason': skipReason,
        'doseTaken': doseTaken,
        'unit': unit,
        'injectionSiteCode': injectionSiteCode,
        'value1': value1,
        'value2': value2,
        'value3': value3,
        'moodScore': moodScore,
        'symptoms': symptoms,
        'notes': notes,
      };

  factory DailyLogEntry.fromJson(Map<String, dynamic> json) => DailyLogEntry(
        id: json['id'] as String,
        profileId: json['profileId'] as String,
        treatmentId: json['treatmentId'] as String,
        treatmentName: json['treatmentName'] as String,
        category: TreatmentCategory.values.firstWhere(
          (e) => e.name == json['category'],
          orElse: () => TreatmentCategory.medication,
        ),
        dateKey: json['dateKey'] as String,
        scheduledTime: json['scheduledTime'] as String,
        status: TaskResolutionStatus.values.firstWhere(
          (e) => e.name == json['status'],
          orElse: () => TaskResolutionStatus.confirmed,
        ),
        resolvedAtIso: json['resolvedAtIso'] as String,
        snoozedUntilTime: json['snoozedUntilTime'] as String?,
        skipReason: json['skipReason'] as String?,
        doseTaken: (json['doseTaken'] as num?)?.toDouble() ?? 1.0,
        unit: (json['unit'] as String?) ?? 'comprimido(s)',
        injectionSiteCode: json['injectionSiteCode'] as String?,
        value1: (json['value1'] as num?)?.toDouble(),
        value2: (json['value2'] as num?)?.toDouble(),
        value3: (json['value3'] as num?)?.toDouble(),
        moodScore: (json['moodScore'] as num?)?.toInt(),
        symptoms: ((json['symptoms'] as List?) ?? const [])
            .map((e) => e.toString())
            .toList(),
        notes: (json['notes'] as String?) ?? '',
      );
}

class InjectionSiteDefinition {
  final String code;
  final String bodyArea; // Abdômen, Coxas, Braços Superiores
  final String labelPt;

  const InjectionSiteDefinition({
    required this.code,
    required this.bodyArea,
    required this.labelPt,
  });

  static const List<InjectionSiteDefinition> allZones = [
    InjectionSiteDefinition(
      code: 'ABD_SUP_ESQ',
      bodyArea: 'Abdômen',
      labelPt: 'Abdômen Superior Esquerdo',
    ),
    InjectionSiteDefinition(
      code: 'ABD_SUP_MED',
      bodyArea: 'Abdômen',
      labelPt: 'Abdômen Superior Médio',
    ),
    InjectionSiteDefinition(
      code: 'ABD_SUP_DIR',
      bodyArea: 'Abdômen',
      labelPt: 'Abdômen Superior Direito',
    ),
    InjectionSiteDefinition(
      code: 'ABD_INF_ESQ',
      bodyArea: 'Abdômen',
      labelPt: 'Abdômen Inferior Esquerdo',
    ),
    InjectionSiteDefinition(
      code: 'ABD_INF_MED',
      bodyArea: 'Abdômen',
      labelPt: 'Abdômen Inferior Médio',
    ),
    InjectionSiteDefinition(
      code: 'ABD_INF_DIR',
      bodyArea: 'Abdômen',
      labelPt: 'Abdômen Inferior Direito',
    ),
    InjectionSiteDefinition(
      code: 'COXA_SUP_ESQ',
      bodyArea: 'Coxas',
      labelPt: 'Coxa Externa Superior Esquerda',
    ),
    InjectionSiteDefinition(
      code: 'COXA_MED_ESQ',
      bodyArea: 'Coxas',
      labelPt: 'Coxa Externa Média Esquerda',
    ),
    InjectionSiteDefinition(
      code: 'COXA_INF_ESQ',
      bodyArea: 'Coxas',
      labelPt: 'Coxa Externa Inferior Esquerda',
    ),
    InjectionSiteDefinition(
      code: 'COXA_SUP_DIR',
      bodyArea: 'Coxas',
      labelPt: 'Coxa Externa Superior Direita',
    ),
    InjectionSiteDefinition(
      code: 'COXA_MED_DIR',
      bodyArea: 'Coxas',
      labelPt: 'Coxa Externa Média Direita',
    ),
    InjectionSiteDefinition(
      code: 'COXA_INF_DIR',
      bodyArea: 'Coxas',
      labelPt: 'Coxa Externa Inferior Direita',
    ),
    InjectionSiteDefinition(
      code: 'BRACO_SUP_ESQ',
      bodyArea: 'Braços Superiores',
      labelPt: 'Braço Superior Esquerdo (Posterior)',
    ),
    InjectionSiteDefinition(
      code: 'BRACO_INF_ESQ',
      bodyArea: 'Braços Superiores',
      labelPt: 'Braço Médio Esquerdo (Posterior)',
    ),
    InjectionSiteDefinition(
      code: 'BRACO_SUP_DIR',
      bodyArea: 'Braços Superiores',
      labelPt: 'Braço Superior Direito (Posterior)',
    ),
    InjectionSiteDefinition(
      code: 'BRACO_INF_DIR',
      bodyArea: 'Braços Superiores',
      labelPt: 'Braço Médio Direito (Posterior)',
    ),
  ];

  static String labelForCode(String? code) {
    if (code == null) return 'Não informado';
    for (final z in allZones) {
      if (z.code == code) return z.labelPt;
    }
    return code;
  }
}

class DoctorSpecialist {
  final String id;
  final String profileId;
  final String name;
  final String specialty;
  final String crm;
  final String phone;
  final String address;
  final String notes;

  const DoctorSpecialist({
    required this.id,
    required this.profileId,
    required this.name,
    required this.specialty,
    this.crm = '',
    this.phone = '',
    this.address = '',
    this.notes = '',
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'profileId': profileId,
        'name': name,
        'specialty': specialty,
        'crm': crm,
        'phone': phone,
        'address': address,
        'notes': notes,
      };

  factory DoctorSpecialist.fromJson(Map<String, dynamic> json) =>
      DoctorSpecialist(
        id: json['id'] as String,
        profileId: json['profileId'] as String,
        name: json['name'] as String,
        specialty: (json['specialty'] as String?) ?? 'Clínico Geral',
        crm: (json['crm'] as String?) ?? '',
        phone: (json['phone'] as String?) ?? '',
        address: (json['address'] as String?) ?? '',
        notes: (json['notes'] as String?) ?? '',
      );
}

class AppointmentQuestion {
  final String id;
  final String question;
  final String answerNotes;
  final bool asked;

  const AppointmentQuestion({
    required this.id,
    required this.question,
    this.answerNotes = '',
    this.asked = false,
  });

  AppointmentQuestion copyWith({
    String? question,
    String? answerNotes,
    bool? asked,
  }) =>
      AppointmentQuestion(
        id: id,
        question: question ?? this.question,
        answerNotes: answerNotes ?? this.answerNotes,
        asked: asked ?? this.asked,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'question': question,
        'answerNotes': answerNotes,
        'asked': asked,
      };

  factory AppointmentQuestion.fromJson(Map<String, dynamic> json) =>
      AppointmentQuestion(
        id: json['id'] as String,
        question: json['question'] as String,
        answerNotes: (json['answerNotes'] as String?) ?? '',
        asked: (json['asked'] as bool?) ?? false,
      );
}

class MedicalAppointment {
  final String id;
  final String profileId;
  final String doctorId;
  final String doctorName;
  final String specialty;
  final String dateKey; // YYYY-MM-DD
  final String time; // HH:mm
  final String location;
  final List<AppointmentQuestion> questions;
  final String summaryNotes;

  const MedicalAppointment({
    required this.id,
    required this.profileId,
    required this.doctorId,
    required this.doctorName,
    required this.specialty,
    required this.dateKey,
    required this.time,
    this.location = '',
    this.questions = const [],
    this.summaryNotes = '',
  });

  MedicalAppointment copyWith({
    List<AppointmentQuestion>? questions,
    String? summaryNotes,
  }) =>
      MedicalAppointment(
        id: id,
        profileId: profileId,
        doctorId: doctorId,
        doctorName: doctorName,
        specialty: specialty,
        dateKey: dateKey,
        time: time,
        location: location,
        questions: questions ?? this.questions,
        summaryNotes: summaryNotes ?? this.summaryNotes,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'profileId': profileId,
        'doctorId': doctorId,
        'doctorName': doctorName,
        'specialty': specialty,
        'dateKey': dateKey,
        'time': time,
        'location': location,
        'questions': questions.map((q) => q.toJson()).toList(),
        'summaryNotes': summaryNotes,
      };

  factory MedicalAppointment.fromJson(Map<String, dynamic> json) =>
      MedicalAppointment(
        id: json['id'] as String,
        profileId: json['profileId'] as String,
        doctorId: (json['doctorId'] as String?) ?? '',
        doctorName: json['doctorName'] as String,
        specialty: (json['specialty'] as String?) ?? '',
        dateKey: json['dateKey'] as String,
        time: (json['time'] as String?) ?? '09:00',
        location: (json['location'] as String?) ?? '',
        questions: ((json['questions'] as List?) ?? const [])
            .map((e) =>
                AppointmentQuestion.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        summaryNotes: (json['summaryNotes'] as String?) ?? '',
      );
}

class DrugInteractionFinding {
  final String drugA;
  final String drugB;
  final InteractionSeverity severity;
  final String title;
  final String riskDescription;
  final String recommendation;
  final bool hasSameTimeConflict;

  const DrugInteractionFinding({
    required this.drugA,
    required this.drugB,
    required this.severity,
    required this.title,
    required this.riskDescription,
    required this.recommendation,
    this.hasSameTimeConflict = false,
  });

  Color get badgeColor {
    switch (severity) {
      case InteractionSeverity.contraindicated:
        return const Color(0xFFC80000);
      case InteractionSeverity.serious:
        return const Color(0xFFFF1A1A);
      case InteractionSeverity.medium:
        return const Color(0xFFFF8800);
      case InteractionSeverity.low:
        return const Color(0xFFD4A000);
    }
  }

  String get severityLabelPt {
    switch (severity) {
      case InteractionSeverity.contraindicated:
        return 'Interação Contraindicada';
      case InteractionSeverity.serious:
        return 'Interação Séria';
      case InteractionSeverity.medium:
        return 'Interação Média';
      case InteractionSeverity.low:
        return 'Interação Leve / Horário';
    }
  }
}

class DrugInteractionEngine {
  static String _normalize(String input) {
    return input
        .toLowerCase()
        .replaceAll(RegExp(r'[áàâã]'), 'a')
        .replaceAll(RegExp(r'[éê]'), 'e')
        .replaceAll(RegExp(r'[í]'), 'i')
        .replaceAll(RegExp(r'[óôõ]'), 'o')
        .replaceAll(RegExp(r'[ú]'), 'u')
        .replaceAll('ç', 'c')
        .trim();
  }

  static bool _matchesAny(TreatmentItem item, List<String> keywords) {
    final text = _normalize('${item.name} ${item.activePrinciple}');
    for (final kw in keywords) {
      if (text.contains(_normalize(kw))) return true;
    }
    return false;
  }

  static bool _shareScheduleTime(TreatmentItem a, TreatmentItem b) {
    for (final tA in a.times) {
      if (b.times.contains(tA)) return true;
    }
    return false;
  }

  static List<DrugInteractionFinding> analyze(List<TreatmentItem> medications) {
    final activeMeds = medications
        .where((m) =>
            m.category == TreatmentCategory.medication && !m.isPaused)
        .toList();

    final findings = <DrugInteractionFinding>[];

    // 1. Verificação de Duplicidade Terapêutica (mesmo princípio ativo)
    for (var i = 0; i < activeMeds.length; i++) {
      for (var j = i + 1; j < activeMeds.length; j++) {
        final a = activeMeds[i];
        final b = activeMeds[j];
        final pA = _normalize(a.activePrinciple);
        final pB = _normalize(b.activePrinciple);
        if (pA.isNotEmpty && pA == pB) {
          findings.add(
            DrugInteractionFinding(
              drugA: a.name,
              drugB: b.name,
              severity: InteractionSeverity.serious,
              title: 'Duplicidade Terapêutica (${a.activePrinciple})',
              riskDescription:
                  'Ambos os medicamentos possuem o mesmo princípio ativo (${a.activePrinciple}), gerando risco de superdosagem acidental.',
              recommendation:
                  'Confirme com seu médico ou farmacêutico se ambos devem ser mantidos simultaneamente.',
              hasSameTimeConflict: _shareScheduleTime(a, b),
            ),
          );
        }
      }
    }

    // 2. Regras Farmacológicas Clínicas Offline
    final rules = <_InteractionRule>[
      const _InteractionRule(
        groupA: ['varfarina', 'marevan', 'rivaroxabana', 'xarelto', 'apixabana', 'eliquis', 'dabigatrana'],
        groupB: ['aas', 'acido acetilsalicilico', 'aspirina', 'ibuprofeno', 'diclofenaco', 'naproxeno', 'nimesulida', 'cetoprofeno', 'meloxicam'],
        severity: InteractionSeverity.serious,
        title: 'Anticoagulante + Anti-inflamatório / AAS',
        risk:
            'Aumenta significativamente o risco de sangramento gastrointestinal e hemorragias sistêmicas.',
        advice:
            'Evite usar anti-inflamatórios sem prescrição expressa. Para dor ou febre, converse com seu médico sobre alternativas seguras.',
      ),
      const _InteractionRule(
        groupA: ['sildenafila', 'viagra', 'tadalafila', 'cialis', 'vardenafila'],
        groupB: ['mononitrato', 'dinitrato', 'isossorbida', 'sustrate', 'nitroglicerina', 'propatilnitrato'],
        severity: InteractionSeverity.contraindicated,
        title: 'Inibidor PDE5 + Nitrato Cardiovascular',
        risk:
            'Combinação estritamente contraindicada: pode causar queda severa e potencialmente fatal da pressão arterial (hipotensão grave).',
        advice:
            'Não utilize estes medicamentos juntos em nenhuma hipótese. Procure orientação médica imediata.',
      ),
      const _InteractionRule(
        groupA: ['sinvastatina', 'atorvastatina'],
        groupB: ['anlodipino', 'amiodarona', 'diltiazem', 'verapamil', 'claritromicina'],
        severity: InteractionSeverity.medium,
        title: 'Estatina + Bloqueador de Canal de Cálcio / Antiarrítmico',
        risk:
            'Aumenta a concentração sanguínea da estatina, elevando o risco de dores musculares (miopatia) e rabdomiólise.',
        advice:
            'Com Sinvastatina + Anlodipino, a dose de Sinvastatina geralmente é limitada a 20 mg/dia. Monitore dores ou fraqueza muscular.',
      ),
      const _InteractionRule(
        groupA: ['losartana', 'enalapril', 'ramipril', 'captopril', 'valsartana', 'candesartana', 'olmesartana'],
        groupB: ['espironolactona', 'amilorida', 'cloreto de potassio', 'ibuprofeno', 'diclofenaco', 'naproxeno'],
        severity: InteractionSeverity.medium,
        title: 'Anti-hipertensivo (IECA/BRA) + Poupador de Potássio ou AINE',
        risk:
            'Pode elevar os níveis de potássio no sangue (hipercalemia) ou reduzir o efeito anti-hipertensivo e sobrecarregar os rins.',
        advice:
            'Monitore a pressão arterial e a função renal/potássio conforme orientação médica.',
      ),
      const _InteractionRule(
        groupA: ['levotiroxina', 'puran', 'euthyrox', 'synthroid', 'levoid'],
        groupB: ['carbonato de calcio', 'calcio', 'sulfato ferroso', 'ferro', 'omeprazol', 'pantoprazol', 'esomeprazol', 'hidroxido de aluminio', 'magnesio'],
        severity: InteractionSeverity.medium,
        title: 'Redução de Absorção da Levotiroxina',
        risk:
            'Cálcio, ferro e protetores gástricos reduzem a absorção intestinal do hormônio tireoidiano se tomados próximos.',
        advice:
            'Tome a Levotiroxina em jejum absoluto (30 a 60 min antes do café) e dê um intervalo mínimo de 4 horas antes de suplementos de cálcio ou ferro.',
      ),
      const _InteractionRule(
        groupA: ['fluoxetina', 'sertralina', 'escitalopram', 'paroxetina', 'venlafaxina', 'duloxetina', 'citalopram'],
        groupB: ['tramadol', 'sumatriptana', 'zolmitriptana', 'litio', 'selegilina', 'ciclobenzaprina'],
        severity: InteractionSeverity.serious,
        title: 'Risco de Síndrome Serotoninérgica',
        risk:
            'O uso combinado aumenta o excesso de serotonina no sistema nervoso, podendo causar taquicardia, tremores, suor excessivo e agitação.',
        advice:
            'Informe seu médico sobre ambos os medicamentos e fique atento a tremores, febre ou agitação.',
      ),
      const _InteractionRule(
        groupA: ['ciprofloxacino', 'levofloxacino', 'norfloxacino', 'tetraciclina', 'doxiciclina'],
        groupB: ['calcio', 'carbonato de calcio', 'sulfato ferroso', 'ferro', 'magnesio', 'zinco', 'antiacido'],
        severity: InteractionSeverity.medium,
        title: 'Quelante Mineral + Antibiótico (Quinolona/Tetraciclina)',
        risk:
            'Cálcio, ferro, magnésio e antiácidos se ligam ao antibiótico no estômago, impedindo sua absorção e reduzindo a eficácia contra a infecção.',
        advice:
            'Separe os horários em pelo menos 2 horas antes ou 4 horas depois do suplemento mineral/antiácido.',
      ),
      const _InteractionRule(
        groupA: ['metformina', 'glifage', 'insulina', 'glibenclamida', 'gliclazida', 'glimepirida', 'semaglutida', 'ozempic'],
        groupB: ['atenolol', 'propranolol', 'metoprolol', 'carvedilol', 'prednisona', 'dexametasona'],
        severity: InteractionSeverity.low,
        title: 'Antidiabético + Betabloqueador ou Corticoide',
        risk:
            'Betabloqueadores podem mascarar sinais de hipoglicemia (como tremores), enquanto corticoides podem elevar a glicemia.',
        advice:
            'Reforce o monitoramento da glicemia capilar no DrogaBit e acompanhe sua faixa alvo.',
      ),
      const _InteractionRule(
        groupA: ['clonazepam', 'rivotril', 'alprazolam', 'diazepam', 'zolpidem', 'lorazepam'],
        groupB: ['morfina', 'codeina', 'tramadol', 'pregabalina', 'gabapentina', 'prometazina', 'ciclobenzaprina'],
        severity: InteractionSeverity.serious,
        title: 'Depressores do Sistema Nervoso Central',
        risk:
            'Aumenta a sedação, sonolência intensa, risco de quedas (especialmente em idosos) e depressão respiratória.',
        advice:
            'Evite dirigir ou operar máquinas e confirme com o médico o ajuste de horários (preferencialmente noturno).',
      ),
    ];

    for (var i = 0; i < activeMeds.length; i++) {
      for (var j = i + 1; j < activeMeds.length; j++) {
        final a = activeMeds[i];
        final b = activeMeds[j];

        for (final rule in rules) {
          final matchAB = _matchesAny(a, rule.groupA) && _matchesAny(b, rule.groupB);
          final matchBA = _matchesAny(a, rule.groupB) && _matchesAny(b, rule.groupA);
          if (matchAB || matchBA) {
            findings.add(
              DrugInteractionFinding(
                drugA: a.name,
                drugB: b.name,
                severity: rule.severity,
                title: rule.title,
                riskDescription: rule.risk,
                recommendation: rule.advice,
                hasSameTimeConflict: _shareScheduleTime(a, b),
              ),
            );
          }
        }
      }
    }

    findings.sort((a, b) => a.severity.index.compareTo(b.severity.index));
    return findings;
  }
}

class _InteractionRule {
  final List<String> groupA;
  final List<String> groupB;
  final InteractionSeverity severity;
  final String title;
  final String risk;
  final String advice;

  const _InteractionRule({
    required this.groupA,
    required this.groupB,
    required this.severity,
    required this.title,
    required this.risk,
    required this.advice,
  });
}
