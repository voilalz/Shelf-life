import 'dart:math';

import 'calendar_date.dart';
import 'label_rule.dart';

/// Where an item is kept.
enum StorageSpot {
  fridge('Fridge'),
  freezer('Freezer'),
  pantry('Pantry'),
  bathroom('Bathroom'),
  medicine('Medicine'),
  other('Other');

  const StorageSpot(this.label);

  final String label;
}

enum ItemStatus { active, used, discarded }

/// Marker for [ShelfItem.copyWith] so nullable fields can be cleared.
const Object _unset = Object();

class ShelfItem {
  const ShelfItem({
    required this.id,
    required this.name,
    required this.purchasedOn,
    required this.createdAt,
    required this.updatedAt,
    this.spot = StorageSpot.pantry,
    this.labelText = '',
    this.rules = const [],
    this.openedOn,
    this.overrideDate,
    this.leadDays,
    this.notes = '',
    this.status = ItemStatus.active,
    this.closedOn,
  });

  /// A new active item bought today.
  factory ShelfItem.create({
    required String name,
    required DateTime now,
    StorageSpot spot = StorageSpot.pantry,
  }) {
    return ShelfItem(
      id: newId(),
      name: name,
      spot: spot,
      purchasedOn: CalendarDate.fromDateTime(now),
      createdAt: now,
      updatedAt: now,
    );
  }

  final String id;
  final String name;
  final StorageSpot spot;

  /// The label text as typed, pasted or scanned.
  final String labelText;
  final List<LabelRule> rules;
  final CalendarDate purchasedOn;
  final CalendarDate? openedOn;

  /// A date the user set by hand. It replaces every rule, for example after
  /// freezing something.
  final CalendarDate? overrideDate;

  /// Days of warning before the effective date. Null uses the app default.
  final int? leadDays;
  final String notes;
  final ItemStatus status;

  /// When the item was marked used or discarded.
  final DateTime? closedOn;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isActive => status == ItemStatus.active;

  bool get hasOpeningRule => rules.any((rule) => rule is AfterOpeningRule);

  static final Random _random = Random.secure();

  static String newId() {
    final buffer = StringBuffer();
    for (var i = 0; i < 16; i++) {
      buffer.write(_random.nextInt(16).toRadixString(16));
    }
    return buffer.toString();
  }

  ShelfItem copyWith({
    String? name,
    StorageSpot? spot,
    String? labelText,
    List<LabelRule>? rules,
    CalendarDate? purchasedOn,
    Object? openedOn = _unset,
    Object? overrideDate = _unset,
    Object? leadDays = _unset,
    String? notes,
    ItemStatus? status,
    Object? closedOn = _unset,
    DateTime? updatedAt,
  }) {
    return ShelfItem(
      id: id,
      name: name ?? this.name,
      spot: spot ?? this.spot,
      labelText: labelText ?? this.labelText,
      rules: rules ?? this.rules,
      purchasedOn: purchasedOn ?? this.purchasedOn,
      openedOn: identical(openedOn, _unset)
          ? this.openedOn
          : openedOn as CalendarDate?,
      overrideDate: identical(overrideDate, _unset)
          ? this.overrideDate
          : overrideDate as CalendarDate?,
      leadDays: identical(leadDays, _unset) ? this.leadDays : leadDays as int?,
      notes: notes ?? this.notes,
      status: status ?? this.status,
      closedOn: identical(closedOn, _unset)
          ? this.closedOn
          : closedOn as DateTime?,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'spot': spot.name,
    'labelText': labelText,
    'rules': [for (final rule in rules) rule.toJson()],
    'purchasedOn': purchasedOn.toIso(),
    if (openedOn != null) 'openedOn': openedOn!.toIso(),
    if (overrideDate != null) 'overrideDate': overrideDate!.toIso(),
    if (leadDays != null) 'leadDays': leadDays,
    'notes': notes,
    'status': status.name,
    if (closedOn != null) 'closedOn': closedOn!.toUtc().toIso8601String(),
    'createdAt': createdAt.toUtc().toIso8601String(),
    'updatedAt': updatedAt.toUtc().toIso8601String(),
  };

  /// Reads an item written by [toJson]. Returns null if required fields are
  /// missing, so one damaged entry does not lose the rest of a backup.
  static ShelfItem? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'];
    final name = json['name'];
    final purchasedOn = CalendarDate.tryParse(json['purchasedOn']);
    final createdAt = _parseTime(json['createdAt']);
    if (id is! String || id.isEmpty || name is! String) return null;
    if (purchasedOn == null || createdAt == null) return null;
    final rawRules = json['rules'];
    final leadDays = json['leadDays'];
    return ShelfItem(
      id: id,
      name: name,
      spot: StorageSpot.values.asNameMap()[json['spot']] ?? StorageSpot.other,
      labelText: json['labelText'] is String ? json['labelText'] as String : '',
      rules: [
        if (rawRules is List)
          for (final raw in rawRules) ?LabelRule.fromJson(raw),
      ],
      purchasedOn: purchasedOn,
      openedOn: CalendarDate.tryParse(json['openedOn']),
      overrideDate: CalendarDate.tryParse(json['overrideDate']),
      leadDays: leadDays is int && leadDays >= 0 ? leadDays : null,
      notes: json['notes'] is String ? json['notes'] as String : '',
      status:
          ItemStatus.values.asNameMap()[json['status']] ?? ItemStatus.active,
      closedOn: _parseTime(json['closedOn']),
      createdAt: createdAt,
      updatedAt: _parseTime(json['updatedAt']) ?? createdAt,
    );
  }

  static DateTime? _parseTime(Object? value) {
    if (value is! String) return null;
    return DateTime.tryParse(value)?.toLocal();
  }
}
