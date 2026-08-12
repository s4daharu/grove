// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'work_tracker_database.dart';

// ignore_for_file: type=lint
class $WorkEntriesTable extends WorkEntries
    with TableInfo<$WorkEntriesTable, WorkEntryRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $WorkEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _projectMeta = const VerificationMeta(
    'project',
  );
  @override
  late final GeneratedColumn<String> project = GeneratedColumn<String>(
    'project',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _durationSecondsMeta = const VerificationMeta(
    'durationSeconds',
  );
  @override
  late final GeneratedColumn<int> durationSeconds = GeneratedColumn<int>(
    'duration_seconds',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dateMeta = const VerificationMeta('date');
  @override
  late final GeneratedColumn<DateTime> date = GeneratedColumn<DateTime>(
    'date',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _categoryMeta = const VerificationMeta(
    'category',
  );
  @override
  late final GeneratedColumn<String> category = GeneratedColumn<String>(
    'category',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isDemoMeta = const VerificationMeta('isDemo');
  @override
  late final GeneratedColumn<bool> isDemo = GeneratedColumn<bool>(
    'is_demo',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_demo" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    title,
    project,
    durationSeconds,
    date,
    category,
    note,
    isDemo,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'work_entries';
  @override
  VerificationContext validateIntegrity(
    Insertable<WorkEntryRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('project')) {
      context.handle(
        _projectMeta,
        project.isAcceptableOrUnknown(data['project']!, _projectMeta),
      );
    } else if (isInserting) {
      context.missing(_projectMeta);
    }
    if (data.containsKey('duration_seconds')) {
      context.handle(
        _durationSecondsMeta,
        durationSeconds.isAcceptableOrUnknown(
          data['duration_seconds']!,
          _durationSecondsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_durationSecondsMeta);
    }
    if (data.containsKey('date')) {
      context.handle(
        _dateMeta,
        date.isAcceptableOrUnknown(data['date']!, _dateMeta),
      );
    } else if (isInserting) {
      context.missing(_dateMeta);
    }
    if (data.containsKey('category')) {
      context.handle(
        _categoryMeta,
        category.isAcceptableOrUnknown(data['category']!, _categoryMeta),
      );
    } else if (isInserting) {
      context.missing(_categoryMeta);
    }
    if (data.containsKey('note')) {
      context.handle(
        _noteMeta,
        note.isAcceptableOrUnknown(data['note']!, _noteMeta),
      );
    } else if (isInserting) {
      context.missing(_noteMeta);
    }
    if (data.containsKey('is_demo')) {
      context.handle(
        _isDemoMeta,
        isDemo.isAcceptableOrUnknown(data['is_demo']!, _isDemoMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  WorkEntryRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return WorkEntryRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      project: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}project'],
      )!,
      durationSeconds: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_seconds'],
      )!,
      date: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}date'],
      )!,
      category: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category'],
      )!,
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      )!,
      isDemo: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_demo'],
      )!,
    );
  }

  @override
  $WorkEntriesTable createAlias(String alias) {
    return $WorkEntriesTable(attachedDatabase, alias);
  }
}

class WorkEntryRow extends DataClass implements Insertable<WorkEntryRow> {
  final String id;
  final String title;
  final String project;
  final int durationSeconds;
  final DateTime date;
  final String category;
  final String note;
  final bool isDemo;
  const WorkEntryRow({
    required this.id,
    required this.title,
    required this.project,
    required this.durationSeconds,
    required this.date,
    required this.category,
    required this.note,
    required this.isDemo,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['title'] = Variable<String>(title);
    map['project'] = Variable<String>(project);
    map['duration_seconds'] = Variable<int>(durationSeconds);
    map['date'] = Variable<DateTime>(date);
    map['category'] = Variable<String>(category);
    map['note'] = Variable<String>(note);
    map['is_demo'] = Variable<bool>(isDemo);
    return map;
  }

  WorkEntriesCompanion toCompanion(bool nullToAbsent) {
    return WorkEntriesCompanion(
      id: Value(id),
      title: Value(title),
      project: Value(project),
      durationSeconds: Value(durationSeconds),
      date: Value(date),
      category: Value(category),
      note: Value(note),
      isDemo: Value(isDemo),
    );
  }

  factory WorkEntryRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return WorkEntryRow(
      id: serializer.fromJson<String>(json['id']),
      title: serializer.fromJson<String>(json['title']),
      project: serializer.fromJson<String>(json['project']),
      durationSeconds: serializer.fromJson<int>(json['durationSeconds']),
      date: serializer.fromJson<DateTime>(json['date']),
      category: serializer.fromJson<String>(json['category']),
      note: serializer.fromJson<String>(json['note']),
      isDemo: serializer.fromJson<bool>(json['isDemo']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'title': serializer.toJson<String>(title),
      'project': serializer.toJson<String>(project),
      'durationSeconds': serializer.toJson<int>(durationSeconds),
      'date': serializer.toJson<DateTime>(date),
      'category': serializer.toJson<String>(category),
      'note': serializer.toJson<String>(note),
      'isDemo': serializer.toJson<bool>(isDemo),
    };
  }

  WorkEntryRow copyWith({
    String? id,
    String? title,
    String? project,
    int? durationSeconds,
    DateTime? date,
    String? category,
    String? note,
    bool? isDemo,
  }) => WorkEntryRow(
    id: id ?? this.id,
    title: title ?? this.title,
    project: project ?? this.project,
    durationSeconds: durationSeconds ?? this.durationSeconds,
    date: date ?? this.date,
    category: category ?? this.category,
    note: note ?? this.note,
    isDemo: isDemo ?? this.isDemo,
  );
  WorkEntryRow copyWithCompanion(WorkEntriesCompanion data) {
    return WorkEntryRow(
      id: data.id.present ? data.id.value : this.id,
      title: data.title.present ? data.title.value : this.title,
      project: data.project.present ? data.project.value : this.project,
      durationSeconds: data.durationSeconds.present
          ? data.durationSeconds.value
          : this.durationSeconds,
      date: data.date.present ? data.date.value : this.date,
      category: data.category.present ? data.category.value : this.category,
      note: data.note.present ? data.note.value : this.note,
      isDemo: data.isDemo.present ? data.isDemo.value : this.isDemo,
    );
  }

  @override
  String toString() {
    return (StringBuffer('WorkEntryRow(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('project: $project, ')
          ..write('durationSeconds: $durationSeconds, ')
          ..write('date: $date, ')
          ..write('category: $category, ')
          ..write('note: $note, ')
          ..write('isDemo: $isDemo')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    title,
    project,
    durationSeconds,
    date,
    category,
    note,
    isDemo,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is WorkEntryRow &&
          other.id == this.id &&
          other.title == this.title &&
          other.project == this.project &&
          other.durationSeconds == this.durationSeconds &&
          other.date == this.date &&
          other.category == this.category &&
          other.note == this.note &&
          other.isDemo == this.isDemo);
}

class WorkEntriesCompanion extends UpdateCompanion<WorkEntryRow> {
  final Value<String> id;
  final Value<String> title;
  final Value<String> project;
  final Value<int> durationSeconds;
  final Value<DateTime> date;
  final Value<String> category;
  final Value<String> note;
  final Value<bool> isDemo;
  final Value<int> rowid;
  const WorkEntriesCompanion({
    this.id = const Value.absent(),
    this.title = const Value.absent(),
    this.project = const Value.absent(),
    this.durationSeconds = const Value.absent(),
    this.date = const Value.absent(),
    this.category = const Value.absent(),
    this.note = const Value.absent(),
    this.isDemo = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  WorkEntriesCompanion.insert({
    required String id,
    required String title,
    required String project,
    required int durationSeconds,
    required DateTime date,
    required String category,
    required String note,
    this.isDemo = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       title = Value(title),
       project = Value(project),
       durationSeconds = Value(durationSeconds),
       date = Value(date),
       category = Value(category),
       note = Value(note);
  static Insertable<WorkEntryRow> custom({
    Expression<String>? id,
    Expression<String>? title,
    Expression<String>? project,
    Expression<int>? durationSeconds,
    Expression<DateTime>? date,
    Expression<String>? category,
    Expression<String>? note,
    Expression<bool>? isDemo,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (title != null) 'title': title,
      if (project != null) 'project': project,
      if (durationSeconds != null) 'duration_seconds': durationSeconds,
      if (date != null) 'date': date,
      if (category != null) 'category': category,
      if (note != null) 'note': note,
      if (isDemo != null) 'is_demo': isDemo,
      if (rowid != null) 'rowid': rowid,
    });
  }

  WorkEntriesCompanion copyWith({
    Value<String>? id,
    Value<String>? title,
    Value<String>? project,
    Value<int>? durationSeconds,
    Value<DateTime>? date,
    Value<String>? category,
    Value<String>? note,
    Value<bool>? isDemo,
    Value<int>? rowid,
  }) {
    return WorkEntriesCompanion(
      id: id ?? this.id,
      title: title ?? this.title,
      project: project ?? this.project,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      date: date ?? this.date,
      category: category ?? this.category,
      note: note ?? this.note,
      isDemo: isDemo ?? this.isDemo,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (project.present) {
      map['project'] = Variable<String>(project.value);
    }
    if (durationSeconds.present) {
      map['duration_seconds'] = Variable<int>(durationSeconds.value);
    }
    if (date.present) {
      map['date'] = Variable<DateTime>(date.value);
    }
    if (category.present) {
      map['category'] = Variable<String>(category.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (isDemo.present) {
      map['is_demo'] = Variable<bool>(isDemo.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('WorkEntriesCompanion(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('project: $project, ')
          ..write('durationSeconds: $durationSeconds, ')
          ..write('date: $date, ')
          ..write('category: $category, ')
          ..write('note: $note, ')
          ..write('isDemo: $isDemo, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ProjectsTable extends Projects with TableInfo<$ProjectsTable, Project> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ProjectsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta(
    'sortOrder',
  );
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [name, sortOrder];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'projects';
  @override
  VerificationContext validateIntegrity(
    Insertable<Project> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    } else if (isInserting) {
      context.missing(_sortOrderMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {name};
  @override
  Project map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Project(
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      )!,
    );
  }

  @override
  $ProjectsTable createAlias(String alias) {
    return $ProjectsTable(attachedDatabase, alias);
  }
}

class Project extends DataClass implements Insertable<Project> {
  final String name;
  final int sortOrder;
  const Project({required this.name, required this.sortOrder});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['name'] = Variable<String>(name);
    map['sort_order'] = Variable<int>(sortOrder);
    return map;
  }

  ProjectsCompanion toCompanion(bool nullToAbsent) {
    return ProjectsCompanion(name: Value(name), sortOrder: Value(sortOrder));
  }

  factory Project.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Project(
      name: serializer.fromJson<String>(json['name']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'name': serializer.toJson<String>(name),
      'sortOrder': serializer.toJson<int>(sortOrder),
    };
  }

  Project copyWith({String? name, int? sortOrder}) =>
      Project(name: name ?? this.name, sortOrder: sortOrder ?? this.sortOrder);
  Project copyWithCompanion(ProjectsCompanion data) {
    return Project(
      name: data.name.present ? data.name.value : this.name,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Project(')
          ..write('name: $name, ')
          ..write('sortOrder: $sortOrder')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(name, sortOrder);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Project &&
          other.name == this.name &&
          other.sortOrder == this.sortOrder);
}

class ProjectsCompanion extends UpdateCompanion<Project> {
  final Value<String> name;
  final Value<int> sortOrder;
  final Value<int> rowid;
  const ProjectsCompanion({
    this.name = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ProjectsCompanion.insert({
    required String name,
    required int sortOrder,
    this.rowid = const Value.absent(),
  }) : name = Value(name),
       sortOrder = Value(sortOrder);
  static Insertable<Project> custom({
    Expression<String>? name,
    Expression<int>? sortOrder,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (name != null) 'name': name,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ProjectsCompanion copyWith({
    Value<String>? name,
    Value<int>? sortOrder,
    Value<int>? rowid,
  }) {
    return ProjectsCompanion(
      name: name ?? this.name,
      sortOrder: sortOrder ?? this.sortOrder,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ProjectsCompanion(')
          ..write('name: $name, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $WorkspaceSettingsTable extends WorkspaceSettings
    with TableInfo<$WorkspaceSettingsTable, WorkspaceSetting> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $WorkspaceSettingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<int> key = GeneratedColumn<int>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _weeklyGoalHoursMeta = const VerificationMeta(
    'weeklyGoalHours',
  );
  @override
  late final GeneratedColumn<int> weeklyGoalHours = GeneratedColumn<int>(
    'weekly_goal_hours',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _weekStartsMondayMeta = const VerificationMeta(
    'weekStartsMonday',
  );
  @override
  late final GeneratedColumn<bool> weekStartsMonday = GeneratedColumn<bool>(
    'week_starts_monday',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("week_starts_monday" IN (0, 1))',
    ),
  );
  static const VerificationMeta _remindersEnabledMeta = const VerificationMeta(
    'remindersEnabled',
  );
  @override
  late final GeneratedColumn<bool> remindersEnabled = GeneratedColumn<bool>(
    'reminders_enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("reminders_enabled" IN (0, 1))',
    ),
  );
  static const VerificationMeta _includeDemoDataMeta = const VerificationMeta(
    'includeDemoData',
  );
  @override
  late final GeneratedColumn<bool> includeDemoData = GeneratedColumn<bool>(
    'include_demo_data',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("include_demo_data" IN (0, 1))',
    ),
  );
  static const VerificationMeta _initializedMeta = const VerificationMeta(
    'initialized',
  );
  @override
  late final GeneratedColumn<bool> initialized = GeneratedColumn<bool>(
    'initialized',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("initialized" IN (0, 1))',
    ),
  );
  @override
  List<GeneratedColumn> get $columns => [
    key,
    weeklyGoalHours,
    weekStartsMonday,
    remindersEnabled,
    includeDemoData,
    initialized,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'workspace_settings';
  @override
  VerificationContext validateIntegrity(
    Insertable<WorkspaceSetting> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    }
    if (data.containsKey('weekly_goal_hours')) {
      context.handle(
        _weeklyGoalHoursMeta,
        weeklyGoalHours.isAcceptableOrUnknown(
          data['weekly_goal_hours']!,
          _weeklyGoalHoursMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_weeklyGoalHoursMeta);
    }
    if (data.containsKey('week_starts_monday')) {
      context.handle(
        _weekStartsMondayMeta,
        weekStartsMonday.isAcceptableOrUnknown(
          data['week_starts_monday']!,
          _weekStartsMondayMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_weekStartsMondayMeta);
    }
    if (data.containsKey('reminders_enabled')) {
      context.handle(
        _remindersEnabledMeta,
        remindersEnabled.isAcceptableOrUnknown(
          data['reminders_enabled']!,
          _remindersEnabledMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_remindersEnabledMeta);
    }
    if (data.containsKey('include_demo_data')) {
      context.handle(
        _includeDemoDataMeta,
        includeDemoData.isAcceptableOrUnknown(
          data['include_demo_data']!,
          _includeDemoDataMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_includeDemoDataMeta);
    }
    if (data.containsKey('initialized')) {
      context.handle(
        _initializedMeta,
        initialized.isAcceptableOrUnknown(
          data['initialized']!,
          _initializedMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_initializedMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  WorkspaceSetting map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return WorkspaceSetting(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}key'],
      )!,
      weeklyGoalHours: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}weekly_goal_hours'],
      )!,
      weekStartsMonday: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}week_starts_monday'],
      )!,
      remindersEnabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}reminders_enabled'],
      )!,
      includeDemoData: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}include_demo_data'],
      )!,
      initialized: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}initialized'],
      )!,
    );
  }

  @override
  $WorkspaceSettingsTable createAlias(String alias) {
    return $WorkspaceSettingsTable(attachedDatabase, alias);
  }
}

class WorkspaceSetting extends DataClass
    implements Insertable<WorkspaceSetting> {
  final int key;
  final int weeklyGoalHours;
  final bool weekStartsMonday;
  final bool remindersEnabled;
  final bool includeDemoData;
  final bool initialized;
  const WorkspaceSetting({
    required this.key,
    required this.weeklyGoalHours,
    required this.weekStartsMonday,
    required this.remindersEnabled,
    required this.includeDemoData,
    required this.initialized,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<int>(key);
    map['weekly_goal_hours'] = Variable<int>(weeklyGoalHours);
    map['week_starts_monday'] = Variable<bool>(weekStartsMonday);
    map['reminders_enabled'] = Variable<bool>(remindersEnabled);
    map['include_demo_data'] = Variable<bool>(includeDemoData);
    map['initialized'] = Variable<bool>(initialized);
    return map;
  }

  WorkspaceSettingsCompanion toCompanion(bool nullToAbsent) {
    return WorkspaceSettingsCompanion(
      key: Value(key),
      weeklyGoalHours: Value(weeklyGoalHours),
      weekStartsMonday: Value(weekStartsMonday),
      remindersEnabled: Value(remindersEnabled),
      includeDemoData: Value(includeDemoData),
      initialized: Value(initialized),
    );
  }

  factory WorkspaceSetting.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return WorkspaceSetting(
      key: serializer.fromJson<int>(json['key']),
      weeklyGoalHours: serializer.fromJson<int>(json['weeklyGoalHours']),
      weekStartsMonday: serializer.fromJson<bool>(json['weekStartsMonday']),
      remindersEnabled: serializer.fromJson<bool>(json['remindersEnabled']),
      includeDemoData: serializer.fromJson<bool>(json['includeDemoData']),
      initialized: serializer.fromJson<bool>(json['initialized']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<int>(key),
      'weeklyGoalHours': serializer.toJson<int>(weeklyGoalHours),
      'weekStartsMonday': serializer.toJson<bool>(weekStartsMonday),
      'remindersEnabled': serializer.toJson<bool>(remindersEnabled),
      'includeDemoData': serializer.toJson<bool>(includeDemoData),
      'initialized': serializer.toJson<bool>(initialized),
    };
  }

  WorkspaceSetting copyWith({
    int? key,
    int? weeklyGoalHours,
    bool? weekStartsMonday,
    bool? remindersEnabled,
    bool? includeDemoData,
    bool? initialized,
  }) => WorkspaceSetting(
    key: key ?? this.key,
    weeklyGoalHours: weeklyGoalHours ?? this.weeklyGoalHours,
    weekStartsMonday: weekStartsMonday ?? this.weekStartsMonday,
    remindersEnabled: remindersEnabled ?? this.remindersEnabled,
    includeDemoData: includeDemoData ?? this.includeDemoData,
    initialized: initialized ?? this.initialized,
  );
  WorkspaceSetting copyWithCompanion(WorkspaceSettingsCompanion data) {
    return WorkspaceSetting(
      key: data.key.present ? data.key.value : this.key,
      weeklyGoalHours: data.weeklyGoalHours.present
          ? data.weeklyGoalHours.value
          : this.weeklyGoalHours,
      weekStartsMonday: data.weekStartsMonday.present
          ? data.weekStartsMonday.value
          : this.weekStartsMonday,
      remindersEnabled: data.remindersEnabled.present
          ? data.remindersEnabled.value
          : this.remindersEnabled,
      includeDemoData: data.includeDemoData.present
          ? data.includeDemoData.value
          : this.includeDemoData,
      initialized: data.initialized.present
          ? data.initialized.value
          : this.initialized,
    );
  }

  @override
  String toString() {
    return (StringBuffer('WorkspaceSetting(')
          ..write('key: $key, ')
          ..write('weeklyGoalHours: $weeklyGoalHours, ')
          ..write('weekStartsMonday: $weekStartsMonday, ')
          ..write('remindersEnabled: $remindersEnabled, ')
          ..write('includeDemoData: $includeDemoData, ')
          ..write('initialized: $initialized')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    key,
    weeklyGoalHours,
    weekStartsMonday,
    remindersEnabled,
    includeDemoData,
    initialized,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is WorkspaceSetting &&
          other.key == this.key &&
          other.weeklyGoalHours == this.weeklyGoalHours &&
          other.weekStartsMonday == this.weekStartsMonday &&
          other.remindersEnabled == this.remindersEnabled &&
          other.includeDemoData == this.includeDemoData &&
          other.initialized == this.initialized);
}

class WorkspaceSettingsCompanion extends UpdateCompanion<WorkspaceSetting> {
  final Value<int> key;
  final Value<int> weeklyGoalHours;
  final Value<bool> weekStartsMonday;
  final Value<bool> remindersEnabled;
  final Value<bool> includeDemoData;
  final Value<bool> initialized;
  const WorkspaceSettingsCompanion({
    this.key = const Value.absent(),
    this.weeklyGoalHours = const Value.absent(),
    this.weekStartsMonday = const Value.absent(),
    this.remindersEnabled = const Value.absent(),
    this.includeDemoData = const Value.absent(),
    this.initialized = const Value.absent(),
  });
  WorkspaceSettingsCompanion.insert({
    this.key = const Value.absent(),
    required int weeklyGoalHours,
    required bool weekStartsMonday,
    required bool remindersEnabled,
    required bool includeDemoData,
    required bool initialized,
  }) : weeklyGoalHours = Value(weeklyGoalHours),
       weekStartsMonday = Value(weekStartsMonday),
       remindersEnabled = Value(remindersEnabled),
       includeDemoData = Value(includeDemoData),
       initialized = Value(initialized);
  static Insertable<WorkspaceSetting> custom({
    Expression<int>? key,
    Expression<int>? weeklyGoalHours,
    Expression<bool>? weekStartsMonday,
    Expression<bool>? remindersEnabled,
    Expression<bool>? includeDemoData,
    Expression<bool>? initialized,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (weeklyGoalHours != null) 'weekly_goal_hours': weeklyGoalHours,
      if (weekStartsMonday != null) 'week_starts_monday': weekStartsMonday,
      if (remindersEnabled != null) 'reminders_enabled': remindersEnabled,
      if (includeDemoData != null) 'include_demo_data': includeDemoData,
      if (initialized != null) 'initialized': initialized,
    });
  }

  WorkspaceSettingsCompanion copyWith({
    Value<int>? key,
    Value<int>? weeklyGoalHours,
    Value<bool>? weekStartsMonday,
    Value<bool>? remindersEnabled,
    Value<bool>? includeDemoData,
    Value<bool>? initialized,
  }) {
    return WorkspaceSettingsCompanion(
      key: key ?? this.key,
      weeklyGoalHours: weeklyGoalHours ?? this.weeklyGoalHours,
      weekStartsMonday: weekStartsMonday ?? this.weekStartsMonday,
      remindersEnabled: remindersEnabled ?? this.remindersEnabled,
      includeDemoData: includeDemoData ?? this.includeDemoData,
      initialized: initialized ?? this.initialized,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<int>(key.value);
    }
    if (weeklyGoalHours.present) {
      map['weekly_goal_hours'] = Variable<int>(weeklyGoalHours.value);
    }
    if (weekStartsMonday.present) {
      map['week_starts_monday'] = Variable<bool>(weekStartsMonday.value);
    }
    if (remindersEnabled.present) {
      map['reminders_enabled'] = Variable<bool>(remindersEnabled.value);
    }
    if (includeDemoData.present) {
      map['include_demo_data'] = Variable<bool>(includeDemoData.value);
    }
    if (initialized.present) {
      map['initialized'] = Variable<bool>(initialized.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('WorkspaceSettingsCompanion(')
          ..write('key: $key, ')
          ..write('weeklyGoalHours: $weeklyGoalHours, ')
          ..write('weekStartsMonday: $weekStartsMonday, ')
          ..write('remindersEnabled: $remindersEnabled, ')
          ..write('includeDemoData: $includeDemoData, ')
          ..write('initialized: $initialized')
          ..write(')'))
        .toString();
  }
}

class $ActiveSessionsTable extends ActiveSessions
    with TableInfo<$ActiveSessionsTable, ActiveSession> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ActiveSessionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<int> key = GeneratedColumn<int>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _sessionIdMeta = const VerificationMeta(
    'sessionId',
  );
  @override
  late final GeneratedColumn<String> sessionId = GeneratedColumn<String>(
    'session_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _projectMeta = const VerificationMeta(
    'project',
  );
  @override
  late final GeneratedColumn<String> project = GeneratedColumn<String>(
    'project',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _categoryMeta = const VerificationMeta(
    'category',
  );
  @override
  late final GeneratedColumn<String> category = GeneratedColumn<String>(
    'category',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _startedAtMeta = const VerificationMeta(
    'startedAt',
  );
  @override
  late final GeneratedColumn<DateTime> startedAt = GeneratedColumn<DateTime>(
    'started_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _elapsedSecondsMeta = const VerificationMeta(
    'elapsedSeconds',
  );
  @override
  late final GeneratedColumn<int> elapsedSeconds = GeneratedColumn<int>(
    'elapsed_seconds',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _resumedAtMeta = const VerificationMeta(
    'resumedAt',
  );
  @override
  late final GeneratedColumn<DateTime> resumedAt = GeneratedColumn<DateTime>(
    'resumed_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    key,
    sessionId,
    title,
    project,
    category,
    startedAt,
    elapsedSeconds,
    resumedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'active_sessions';
  @override
  VerificationContext validateIntegrity(
    Insertable<ActiveSession> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    }
    if (data.containsKey('session_id')) {
      context.handle(
        _sessionIdMeta,
        sessionId.isAcceptableOrUnknown(data['session_id']!, _sessionIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sessionIdMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('project')) {
      context.handle(
        _projectMeta,
        project.isAcceptableOrUnknown(data['project']!, _projectMeta),
      );
    } else if (isInserting) {
      context.missing(_projectMeta);
    }
    if (data.containsKey('category')) {
      context.handle(
        _categoryMeta,
        category.isAcceptableOrUnknown(data['category']!, _categoryMeta),
      );
    } else if (isInserting) {
      context.missing(_categoryMeta);
    }
    if (data.containsKey('started_at')) {
      context.handle(
        _startedAtMeta,
        startedAt.isAcceptableOrUnknown(data['started_at']!, _startedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_startedAtMeta);
    }
    if (data.containsKey('elapsed_seconds')) {
      context.handle(
        _elapsedSecondsMeta,
        elapsedSeconds.isAcceptableOrUnknown(
          data['elapsed_seconds']!,
          _elapsedSecondsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_elapsedSecondsMeta);
    }
    if (data.containsKey('resumed_at')) {
      context.handle(
        _resumedAtMeta,
        resumedAt.isAcceptableOrUnknown(data['resumed_at']!, _resumedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  ActiveSession map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ActiveSession(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}key'],
      )!,
      sessionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}session_id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      project: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}project'],
      )!,
      category: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category'],
      )!,
      startedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}started_at'],
      )!,
      elapsedSeconds: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}elapsed_seconds'],
      )!,
      resumedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}resumed_at'],
      ),
    );
  }

  @override
  $ActiveSessionsTable createAlias(String alias) {
    return $ActiveSessionsTable(attachedDatabase, alias);
  }
}

class ActiveSession extends DataClass implements Insertable<ActiveSession> {
  final int key;
  final String sessionId;
  final String title;
  final String project;
  final String category;
  final DateTime startedAt;
  final int elapsedSeconds;
  final DateTime? resumedAt;
  const ActiveSession({
    required this.key,
    required this.sessionId,
    required this.title,
    required this.project,
    required this.category,
    required this.startedAt,
    required this.elapsedSeconds,
    this.resumedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<int>(key);
    map['session_id'] = Variable<String>(sessionId);
    map['title'] = Variable<String>(title);
    map['project'] = Variable<String>(project);
    map['category'] = Variable<String>(category);
    map['started_at'] = Variable<DateTime>(startedAt);
    map['elapsed_seconds'] = Variable<int>(elapsedSeconds);
    if (!nullToAbsent || resumedAt != null) {
      map['resumed_at'] = Variable<DateTime>(resumedAt);
    }
    return map;
  }

  ActiveSessionsCompanion toCompanion(bool nullToAbsent) {
    return ActiveSessionsCompanion(
      key: Value(key),
      sessionId: Value(sessionId),
      title: Value(title),
      project: Value(project),
      category: Value(category),
      startedAt: Value(startedAt),
      elapsedSeconds: Value(elapsedSeconds),
      resumedAt: resumedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(resumedAt),
    );
  }

  factory ActiveSession.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ActiveSession(
      key: serializer.fromJson<int>(json['key']),
      sessionId: serializer.fromJson<String>(json['sessionId']),
      title: serializer.fromJson<String>(json['title']),
      project: serializer.fromJson<String>(json['project']),
      category: serializer.fromJson<String>(json['category']),
      startedAt: serializer.fromJson<DateTime>(json['startedAt']),
      elapsedSeconds: serializer.fromJson<int>(json['elapsedSeconds']),
      resumedAt: serializer.fromJson<DateTime?>(json['resumedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<int>(key),
      'sessionId': serializer.toJson<String>(sessionId),
      'title': serializer.toJson<String>(title),
      'project': serializer.toJson<String>(project),
      'category': serializer.toJson<String>(category),
      'startedAt': serializer.toJson<DateTime>(startedAt),
      'elapsedSeconds': serializer.toJson<int>(elapsedSeconds),
      'resumedAt': serializer.toJson<DateTime?>(resumedAt),
    };
  }

  ActiveSession copyWith({
    int? key,
    String? sessionId,
    String? title,
    String? project,
    String? category,
    DateTime? startedAt,
    int? elapsedSeconds,
    Value<DateTime?> resumedAt = const Value.absent(),
  }) => ActiveSession(
    key: key ?? this.key,
    sessionId: sessionId ?? this.sessionId,
    title: title ?? this.title,
    project: project ?? this.project,
    category: category ?? this.category,
    startedAt: startedAt ?? this.startedAt,
    elapsedSeconds: elapsedSeconds ?? this.elapsedSeconds,
    resumedAt: resumedAt.present ? resumedAt.value : this.resumedAt,
  );
  ActiveSession copyWithCompanion(ActiveSessionsCompanion data) {
    return ActiveSession(
      key: data.key.present ? data.key.value : this.key,
      sessionId: data.sessionId.present ? data.sessionId.value : this.sessionId,
      title: data.title.present ? data.title.value : this.title,
      project: data.project.present ? data.project.value : this.project,
      category: data.category.present ? data.category.value : this.category,
      startedAt: data.startedAt.present ? data.startedAt.value : this.startedAt,
      elapsedSeconds: data.elapsedSeconds.present
          ? data.elapsedSeconds.value
          : this.elapsedSeconds,
      resumedAt: data.resumedAt.present ? data.resumedAt.value : this.resumedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ActiveSession(')
          ..write('key: $key, ')
          ..write('sessionId: $sessionId, ')
          ..write('title: $title, ')
          ..write('project: $project, ')
          ..write('category: $category, ')
          ..write('startedAt: $startedAt, ')
          ..write('elapsedSeconds: $elapsedSeconds, ')
          ..write('resumedAt: $resumedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    key,
    sessionId,
    title,
    project,
    category,
    startedAt,
    elapsedSeconds,
    resumedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ActiveSession &&
          other.key == this.key &&
          other.sessionId == this.sessionId &&
          other.title == this.title &&
          other.project == this.project &&
          other.category == this.category &&
          other.startedAt == this.startedAt &&
          other.elapsedSeconds == this.elapsedSeconds &&
          other.resumedAt == this.resumedAt);
}

class ActiveSessionsCompanion extends UpdateCompanion<ActiveSession> {
  final Value<int> key;
  final Value<String> sessionId;
  final Value<String> title;
  final Value<String> project;
  final Value<String> category;
  final Value<DateTime> startedAt;
  final Value<int> elapsedSeconds;
  final Value<DateTime?> resumedAt;
  const ActiveSessionsCompanion({
    this.key = const Value.absent(),
    this.sessionId = const Value.absent(),
    this.title = const Value.absent(),
    this.project = const Value.absent(),
    this.category = const Value.absent(),
    this.startedAt = const Value.absent(),
    this.elapsedSeconds = const Value.absent(),
    this.resumedAt = const Value.absent(),
  });
  ActiveSessionsCompanion.insert({
    this.key = const Value.absent(),
    required String sessionId,
    required String title,
    required String project,
    required String category,
    required DateTime startedAt,
    required int elapsedSeconds,
    this.resumedAt = const Value.absent(),
  }) : sessionId = Value(sessionId),
       title = Value(title),
       project = Value(project),
       category = Value(category),
       startedAt = Value(startedAt),
       elapsedSeconds = Value(elapsedSeconds);
  static Insertable<ActiveSession> custom({
    Expression<int>? key,
    Expression<String>? sessionId,
    Expression<String>? title,
    Expression<String>? project,
    Expression<String>? category,
    Expression<DateTime>? startedAt,
    Expression<int>? elapsedSeconds,
    Expression<DateTime>? resumedAt,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (sessionId != null) 'session_id': sessionId,
      if (title != null) 'title': title,
      if (project != null) 'project': project,
      if (category != null) 'category': category,
      if (startedAt != null) 'started_at': startedAt,
      if (elapsedSeconds != null) 'elapsed_seconds': elapsedSeconds,
      if (resumedAt != null) 'resumed_at': resumedAt,
    });
  }

  ActiveSessionsCompanion copyWith({
    Value<int>? key,
    Value<String>? sessionId,
    Value<String>? title,
    Value<String>? project,
    Value<String>? category,
    Value<DateTime>? startedAt,
    Value<int>? elapsedSeconds,
    Value<DateTime?>? resumedAt,
  }) {
    return ActiveSessionsCompanion(
      key: key ?? this.key,
      sessionId: sessionId ?? this.sessionId,
      title: title ?? this.title,
      project: project ?? this.project,
      category: category ?? this.category,
      startedAt: startedAt ?? this.startedAt,
      elapsedSeconds: elapsedSeconds ?? this.elapsedSeconds,
      resumedAt: resumedAt ?? this.resumedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<int>(key.value);
    }
    if (sessionId.present) {
      map['session_id'] = Variable<String>(sessionId.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (project.present) {
      map['project'] = Variable<String>(project.value);
    }
    if (category.present) {
      map['category'] = Variable<String>(category.value);
    }
    if (startedAt.present) {
      map['started_at'] = Variable<DateTime>(startedAt.value);
    }
    if (elapsedSeconds.present) {
      map['elapsed_seconds'] = Variable<int>(elapsedSeconds.value);
    }
    if (resumedAt.present) {
      map['resumed_at'] = Variable<DateTime>(resumedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ActiveSessionsCompanion(')
          ..write('key: $key, ')
          ..write('sessionId: $sessionId, ')
          ..write('title: $title, ')
          ..write('project: $project, ')
          ..write('category: $category, ')
          ..write('startedAt: $startedAt, ')
          ..write('elapsedSeconds: $elapsedSeconds, ')
          ..write('resumedAt: $resumedAt')
          ..write(')'))
        .toString();
  }
}

abstract class _$WorkTrackerDatabase extends GeneratedDatabase {
  _$WorkTrackerDatabase(QueryExecutor e) : super(e);
  $WorkTrackerDatabaseManager get managers => $WorkTrackerDatabaseManager(this);
  late final $WorkEntriesTable workEntries = $WorkEntriesTable(this);
  late final $ProjectsTable projects = $ProjectsTable(this);
  late final $WorkspaceSettingsTable workspaceSettings =
      $WorkspaceSettingsTable(this);
  late final $ActiveSessionsTable activeSessions = $ActiveSessionsTable(this);
  late final Index workEntriesDate = Index(
    'work_entries_date',
    'CREATE INDEX work_entries_date ON work_entries (date)',
  );
  late final Index workEntriesProject = Index(
    'work_entries_project',
    'CREATE INDEX work_entries_project ON work_entries (project)',
  );
  late final Index workEntriesCategory = Index(
    'work_entries_category',
    'CREATE INDEX work_entries_category ON work_entries (category)',
  );
  late final Index workEntriesTitle = Index(
    'work_entries_title',
    'CREATE INDEX work_entries_title ON work_entries (title)',
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    workEntries,
    projects,
    workspaceSettings,
    activeSessions,
    workEntriesDate,
    workEntriesProject,
    workEntriesCategory,
    workEntriesTitle,
  ];
}

typedef $$WorkEntriesTableCreateCompanionBuilder =
    WorkEntriesCompanion Function({
      required String id,
      required String title,
      required String project,
      required int durationSeconds,
      required DateTime date,
      required String category,
      required String note,
      Value<bool> isDemo,
      Value<int> rowid,
    });
typedef $$WorkEntriesTableUpdateCompanionBuilder =
    WorkEntriesCompanion Function({
      Value<String> id,
      Value<String> title,
      Value<String> project,
      Value<int> durationSeconds,
      Value<DateTime> date,
      Value<String> category,
      Value<String> note,
      Value<bool> isDemo,
      Value<int> rowid,
    });

class $$WorkEntriesTableFilterComposer
    extends Composer<_$WorkTrackerDatabase, $WorkEntriesTable> {
  $$WorkEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get project => $composableBuilder(
    column: $table.project,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationSeconds => $composableBuilder(
    column: $table.durationSeconds,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isDemo => $composableBuilder(
    column: $table.isDemo,
    builder: (column) => ColumnFilters(column),
  );
}

class $$WorkEntriesTableOrderingComposer
    extends Composer<_$WorkTrackerDatabase, $WorkEntriesTable> {
  $$WorkEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get project => $composableBuilder(
    column: $table.project,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationSeconds => $composableBuilder(
    column: $table.durationSeconds,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isDemo => $composableBuilder(
    column: $table.isDemo,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$WorkEntriesTableAnnotationComposer
    extends Composer<_$WorkTrackerDatabase, $WorkEntriesTable> {
  $$WorkEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get project =>
      $composableBuilder(column: $table.project, builder: (column) => column);

  GeneratedColumn<int> get durationSeconds => $composableBuilder(
    column: $table.durationSeconds,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get date =>
      $composableBuilder(column: $table.date, builder: (column) => column);

  GeneratedColumn<String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);

  GeneratedColumn<bool> get isDemo =>
      $composableBuilder(column: $table.isDemo, builder: (column) => column);
}

class $$WorkEntriesTableTableManager
    extends
        RootTableManager<
          _$WorkTrackerDatabase,
          $WorkEntriesTable,
          WorkEntryRow,
          $$WorkEntriesTableFilterComposer,
          $$WorkEntriesTableOrderingComposer,
          $$WorkEntriesTableAnnotationComposer,
          $$WorkEntriesTableCreateCompanionBuilder,
          $$WorkEntriesTableUpdateCompanionBuilder,
          (
            WorkEntryRow,
            BaseReferences<
              _$WorkTrackerDatabase,
              $WorkEntriesTable,
              WorkEntryRow
            >,
          ),
          WorkEntryRow,
          PrefetchHooks Function()
        > {
  $$WorkEntriesTableTableManager(
    _$WorkTrackerDatabase db,
    $WorkEntriesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$WorkEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$WorkEntriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$WorkEntriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> project = const Value.absent(),
                Value<int> durationSeconds = const Value.absent(),
                Value<DateTime> date = const Value.absent(),
                Value<String> category = const Value.absent(),
                Value<String> note = const Value.absent(),
                Value<bool> isDemo = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => WorkEntriesCompanion(
                id: id,
                title: title,
                project: project,
                durationSeconds: durationSeconds,
                date: date,
                category: category,
                note: note,
                isDemo: isDemo,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String title,
                required String project,
                required int durationSeconds,
                required DateTime date,
                required String category,
                required String note,
                Value<bool> isDemo = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => WorkEntriesCompanion.insert(
                id: id,
                title: title,
                project: project,
                durationSeconds: durationSeconds,
                date: date,
                category: category,
                note: note,
                isDemo: isDemo,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$WorkEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$WorkTrackerDatabase,
      $WorkEntriesTable,
      WorkEntryRow,
      $$WorkEntriesTableFilterComposer,
      $$WorkEntriesTableOrderingComposer,
      $$WorkEntriesTableAnnotationComposer,
      $$WorkEntriesTableCreateCompanionBuilder,
      $$WorkEntriesTableUpdateCompanionBuilder,
      (
        WorkEntryRow,
        BaseReferences<_$WorkTrackerDatabase, $WorkEntriesTable, WorkEntryRow>,
      ),
      WorkEntryRow,
      PrefetchHooks Function()
    >;
typedef $$ProjectsTableCreateCompanionBuilder =
    ProjectsCompanion Function({
      required String name,
      required int sortOrder,
      Value<int> rowid,
    });
typedef $$ProjectsTableUpdateCompanionBuilder =
    ProjectsCompanion Function({
      Value<String> name,
      Value<int> sortOrder,
      Value<int> rowid,
    });

class $$ProjectsTableFilterComposer
    extends Composer<_$WorkTrackerDatabase, $ProjectsTable> {
  $$ProjectsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ProjectsTableOrderingComposer
    extends Composer<_$WorkTrackerDatabase, $ProjectsTable> {
  $$ProjectsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ProjectsTableAnnotationComposer
    extends Composer<_$WorkTrackerDatabase, $ProjectsTable> {
  $$ProjectsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);
}

class $$ProjectsTableTableManager
    extends
        RootTableManager<
          _$WorkTrackerDatabase,
          $ProjectsTable,
          Project,
          $$ProjectsTableFilterComposer,
          $$ProjectsTableOrderingComposer,
          $$ProjectsTableAnnotationComposer,
          $$ProjectsTableCreateCompanionBuilder,
          $$ProjectsTableUpdateCompanionBuilder,
          (
            Project,
            BaseReferences<_$WorkTrackerDatabase, $ProjectsTable, Project>,
          ),
          Project,
          PrefetchHooks Function()
        > {
  $$ProjectsTableTableManager(_$WorkTrackerDatabase db, $ProjectsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ProjectsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ProjectsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ProjectsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> name = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ProjectsCompanion(
                name: name,
                sortOrder: sortOrder,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String name,
                required int sortOrder,
                Value<int> rowid = const Value.absent(),
              }) => ProjectsCompanion.insert(
                name: name,
                sortOrder: sortOrder,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ProjectsTableProcessedTableManager =
    ProcessedTableManager<
      _$WorkTrackerDatabase,
      $ProjectsTable,
      Project,
      $$ProjectsTableFilterComposer,
      $$ProjectsTableOrderingComposer,
      $$ProjectsTableAnnotationComposer,
      $$ProjectsTableCreateCompanionBuilder,
      $$ProjectsTableUpdateCompanionBuilder,
      (Project, BaseReferences<_$WorkTrackerDatabase, $ProjectsTable, Project>),
      Project,
      PrefetchHooks Function()
    >;
typedef $$WorkspaceSettingsTableCreateCompanionBuilder =
    WorkspaceSettingsCompanion Function({
      Value<int> key,
      required int weeklyGoalHours,
      required bool weekStartsMonday,
      required bool remindersEnabled,
      required bool includeDemoData,
      required bool initialized,
    });
typedef $$WorkspaceSettingsTableUpdateCompanionBuilder =
    WorkspaceSettingsCompanion Function({
      Value<int> key,
      Value<int> weeklyGoalHours,
      Value<bool> weekStartsMonday,
      Value<bool> remindersEnabled,
      Value<bool> includeDemoData,
      Value<bool> initialized,
    });

class $$WorkspaceSettingsTableFilterComposer
    extends Composer<_$WorkTrackerDatabase, $WorkspaceSettingsTable> {
  $$WorkspaceSettingsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get weeklyGoalHours => $composableBuilder(
    column: $table.weeklyGoalHours,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get weekStartsMonday => $composableBuilder(
    column: $table.weekStartsMonday,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get remindersEnabled => $composableBuilder(
    column: $table.remindersEnabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get includeDemoData => $composableBuilder(
    column: $table.includeDemoData,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get initialized => $composableBuilder(
    column: $table.initialized,
    builder: (column) => ColumnFilters(column),
  );
}

class $$WorkspaceSettingsTableOrderingComposer
    extends Composer<_$WorkTrackerDatabase, $WorkspaceSettingsTable> {
  $$WorkspaceSettingsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get weeklyGoalHours => $composableBuilder(
    column: $table.weeklyGoalHours,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get weekStartsMonday => $composableBuilder(
    column: $table.weekStartsMonday,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get remindersEnabled => $composableBuilder(
    column: $table.remindersEnabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get includeDemoData => $composableBuilder(
    column: $table.includeDemoData,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get initialized => $composableBuilder(
    column: $table.initialized,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$WorkspaceSettingsTableAnnotationComposer
    extends Composer<_$WorkTrackerDatabase, $WorkspaceSettingsTable> {
  $$WorkspaceSettingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<int> get weeklyGoalHours => $composableBuilder(
    column: $table.weeklyGoalHours,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get weekStartsMonday => $composableBuilder(
    column: $table.weekStartsMonday,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get remindersEnabled => $composableBuilder(
    column: $table.remindersEnabled,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get includeDemoData => $composableBuilder(
    column: $table.includeDemoData,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get initialized => $composableBuilder(
    column: $table.initialized,
    builder: (column) => column,
  );
}

class $$WorkspaceSettingsTableTableManager
    extends
        RootTableManager<
          _$WorkTrackerDatabase,
          $WorkspaceSettingsTable,
          WorkspaceSetting,
          $$WorkspaceSettingsTableFilterComposer,
          $$WorkspaceSettingsTableOrderingComposer,
          $$WorkspaceSettingsTableAnnotationComposer,
          $$WorkspaceSettingsTableCreateCompanionBuilder,
          $$WorkspaceSettingsTableUpdateCompanionBuilder,
          (
            WorkspaceSetting,
            BaseReferences<
              _$WorkTrackerDatabase,
              $WorkspaceSettingsTable,
              WorkspaceSetting
            >,
          ),
          WorkspaceSetting,
          PrefetchHooks Function()
        > {
  $$WorkspaceSettingsTableTableManager(
    _$WorkTrackerDatabase db,
    $WorkspaceSettingsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$WorkspaceSettingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$WorkspaceSettingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$WorkspaceSettingsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> key = const Value.absent(),
                Value<int> weeklyGoalHours = const Value.absent(),
                Value<bool> weekStartsMonday = const Value.absent(),
                Value<bool> remindersEnabled = const Value.absent(),
                Value<bool> includeDemoData = const Value.absent(),
                Value<bool> initialized = const Value.absent(),
              }) => WorkspaceSettingsCompanion(
                key: key,
                weeklyGoalHours: weeklyGoalHours,
                weekStartsMonday: weekStartsMonday,
                remindersEnabled: remindersEnabled,
                includeDemoData: includeDemoData,
                initialized: initialized,
              ),
          createCompanionCallback:
              ({
                Value<int> key = const Value.absent(),
                required int weeklyGoalHours,
                required bool weekStartsMonday,
                required bool remindersEnabled,
                required bool includeDemoData,
                required bool initialized,
              }) => WorkspaceSettingsCompanion.insert(
                key: key,
                weeklyGoalHours: weeklyGoalHours,
                weekStartsMonday: weekStartsMonday,
                remindersEnabled: remindersEnabled,
                includeDemoData: includeDemoData,
                initialized: initialized,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$WorkspaceSettingsTableProcessedTableManager =
    ProcessedTableManager<
      _$WorkTrackerDatabase,
      $WorkspaceSettingsTable,
      WorkspaceSetting,
      $$WorkspaceSettingsTableFilterComposer,
      $$WorkspaceSettingsTableOrderingComposer,
      $$WorkspaceSettingsTableAnnotationComposer,
      $$WorkspaceSettingsTableCreateCompanionBuilder,
      $$WorkspaceSettingsTableUpdateCompanionBuilder,
      (
        WorkspaceSetting,
        BaseReferences<
          _$WorkTrackerDatabase,
          $WorkspaceSettingsTable,
          WorkspaceSetting
        >,
      ),
      WorkspaceSetting,
      PrefetchHooks Function()
    >;
typedef $$ActiveSessionsTableCreateCompanionBuilder =
    ActiveSessionsCompanion Function({
      Value<int> key,
      required String sessionId,
      required String title,
      required String project,
      required String category,
      required DateTime startedAt,
      required int elapsedSeconds,
      Value<DateTime?> resumedAt,
    });
typedef $$ActiveSessionsTableUpdateCompanionBuilder =
    ActiveSessionsCompanion Function({
      Value<int> key,
      Value<String> sessionId,
      Value<String> title,
      Value<String> project,
      Value<String> category,
      Value<DateTime> startedAt,
      Value<int> elapsedSeconds,
      Value<DateTime?> resumedAt,
    });

class $$ActiveSessionsTableFilterComposer
    extends Composer<_$WorkTrackerDatabase, $ActiveSessionsTable> {
  $$ActiveSessionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sessionId => $composableBuilder(
    column: $table.sessionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get project => $composableBuilder(
    column: $table.project,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get elapsedSeconds => $composableBuilder(
    column: $table.elapsedSeconds,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get resumedAt => $composableBuilder(
    column: $table.resumedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ActiveSessionsTableOrderingComposer
    extends Composer<_$WorkTrackerDatabase, $ActiveSessionsTable> {
  $$ActiveSessionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sessionId => $composableBuilder(
    column: $table.sessionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get project => $composableBuilder(
    column: $table.project,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get elapsedSeconds => $composableBuilder(
    column: $table.elapsedSeconds,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get resumedAt => $composableBuilder(
    column: $table.resumedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ActiveSessionsTableAnnotationComposer
    extends Composer<_$WorkTrackerDatabase, $ActiveSessionsTable> {
  $$ActiveSessionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get sessionId =>
      $composableBuilder(column: $table.sessionId, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get project =>
      $composableBuilder(column: $table.project, builder: (column) => column);

  GeneratedColumn<String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);

  GeneratedColumn<DateTime> get startedAt =>
      $composableBuilder(column: $table.startedAt, builder: (column) => column);

  GeneratedColumn<int> get elapsedSeconds => $composableBuilder(
    column: $table.elapsedSeconds,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get resumedAt =>
      $composableBuilder(column: $table.resumedAt, builder: (column) => column);
}

class $$ActiveSessionsTableTableManager
    extends
        RootTableManager<
          _$WorkTrackerDatabase,
          $ActiveSessionsTable,
          ActiveSession,
          $$ActiveSessionsTableFilterComposer,
          $$ActiveSessionsTableOrderingComposer,
          $$ActiveSessionsTableAnnotationComposer,
          $$ActiveSessionsTableCreateCompanionBuilder,
          $$ActiveSessionsTableUpdateCompanionBuilder,
          (
            ActiveSession,
            BaseReferences<
              _$WorkTrackerDatabase,
              $ActiveSessionsTable,
              ActiveSession
            >,
          ),
          ActiveSession,
          PrefetchHooks Function()
        > {
  $$ActiveSessionsTableTableManager(
    _$WorkTrackerDatabase db,
    $ActiveSessionsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ActiveSessionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ActiveSessionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ActiveSessionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> key = const Value.absent(),
                Value<String> sessionId = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> project = const Value.absent(),
                Value<String> category = const Value.absent(),
                Value<DateTime> startedAt = const Value.absent(),
                Value<int> elapsedSeconds = const Value.absent(),
                Value<DateTime?> resumedAt = const Value.absent(),
              }) => ActiveSessionsCompanion(
                key: key,
                sessionId: sessionId,
                title: title,
                project: project,
                category: category,
                startedAt: startedAt,
                elapsedSeconds: elapsedSeconds,
                resumedAt: resumedAt,
              ),
          createCompanionCallback:
              ({
                Value<int> key = const Value.absent(),
                required String sessionId,
                required String title,
                required String project,
                required String category,
                required DateTime startedAt,
                required int elapsedSeconds,
                Value<DateTime?> resumedAt = const Value.absent(),
              }) => ActiveSessionsCompanion.insert(
                key: key,
                sessionId: sessionId,
                title: title,
                project: project,
                category: category,
                startedAt: startedAt,
                elapsedSeconds: elapsedSeconds,
                resumedAt: resumedAt,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ActiveSessionsTableProcessedTableManager =
    ProcessedTableManager<
      _$WorkTrackerDatabase,
      $ActiveSessionsTable,
      ActiveSession,
      $$ActiveSessionsTableFilterComposer,
      $$ActiveSessionsTableOrderingComposer,
      $$ActiveSessionsTableAnnotationComposer,
      $$ActiveSessionsTableCreateCompanionBuilder,
      $$ActiveSessionsTableUpdateCompanionBuilder,
      (
        ActiveSession,
        BaseReferences<
          _$WorkTrackerDatabase,
          $ActiveSessionsTable,
          ActiveSession
        >,
      ),
      ActiveSession,
      PrefetchHooks Function()
    >;

class $WorkTrackerDatabaseManager {
  final _$WorkTrackerDatabase _db;
  $WorkTrackerDatabaseManager(this._db);
  $$WorkEntriesTableTableManager get workEntries =>
      $$WorkEntriesTableTableManager(_db, _db.workEntries);
  $$ProjectsTableTableManager get projects =>
      $$ProjectsTableTableManager(_db, _db.projects);
  $$WorkspaceSettingsTableTableManager get workspaceSettings =>
      $$WorkspaceSettingsTableTableManager(_db, _db.workspaceSettings);
  $$ActiveSessionsTableTableManager get activeSessions =>
      $$ActiveSessionsTableTableManager(_db, _db.activeSessions);
}
