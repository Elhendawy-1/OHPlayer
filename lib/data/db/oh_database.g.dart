// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'oh_database.dart';

// ignore_for_file: type=lint
class $VideoHistoriesTable extends VideoHistories
    with TableInfo<$VideoHistoriesTable, VideoHistory> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $VideoHistoriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _contentUriMeta = const VerificationMeta(
    'contentUri',
  );
  @override
  late final GeneratedColumn<String> contentUri = GeneratedColumn<String>(
    'content_uri',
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
  static const VerificationMeta _lastPositionMsMeta = const VerificationMeta(
    'lastPositionMs',
  );
  @override
  late final GeneratedColumn<int> lastPositionMs = GeneratedColumn<int>(
    'last_position_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _durationMsMeta = const VerificationMeta(
    'durationMs',
  );
  @override
  late final GeneratedColumn<int> durationMs = GeneratedColumn<int>(
    'duration_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _savedSpeedMeta = const VerificationMeta(
    'savedSpeed',
  );
  @override
  late final GeneratedColumn<double> savedSpeed = GeneratedColumn<double>(
    'saved_speed',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(1.0),
  );
  static const VerificationMeta _audioTrackIdMeta = const VerificationMeta(
    'audioTrackId',
  );
  @override
  late final GeneratedColumn<String> audioTrackId = GeneratedColumn<String>(
    'audio_track_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _subtitleTrackIdMeta = const VerificationMeta(
    'subtitleTrackId',
  );
  @override
  late final GeneratedColumn<String> subtitleTrackId = GeneratedColumn<String>(
    'subtitle_track_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _subtitleDelayMsMeta = const VerificationMeta(
    'subtitleDelayMs',
  );
  @override
  late final GeneratedColumn<int> subtitleDelayMs = GeneratedColumn<int>(
    'subtitle_delay_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _lastPlayedAtMeta = const VerificationMeta(
    'lastPlayedAt',
  );
  @override
  late final GeneratedColumn<int> lastPlayedAt = GeneratedColumn<int>(
    'last_played_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isCompletedMeta = const VerificationMeta(
    'isCompleted',
  );
  @override
  late final GeneratedColumn<bool> isCompleted = GeneratedColumn<bool>(
    'is_completed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_completed" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    contentUri,
    title,
    lastPositionMs,
    durationMs,
    savedSpeed,
    audioTrackId,
    subtitleTrackId,
    subtitleDelayMs,
    lastPlayedAt,
    isCompleted,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'video_histories';
  @override
  VerificationContext validateIntegrity(
    Insertable<VideoHistory> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('content_uri')) {
      context.handle(
        _contentUriMeta,
        contentUri.isAcceptableOrUnknown(data['content_uri']!, _contentUriMeta),
      );
    } else if (isInserting) {
      context.missing(_contentUriMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('last_position_ms')) {
      context.handle(
        _lastPositionMsMeta,
        lastPositionMs.isAcceptableOrUnknown(
          data['last_position_ms']!,
          _lastPositionMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_lastPositionMsMeta);
    }
    if (data.containsKey('duration_ms')) {
      context.handle(
        _durationMsMeta,
        durationMs.isAcceptableOrUnknown(data['duration_ms']!, _durationMsMeta),
      );
    } else if (isInserting) {
      context.missing(_durationMsMeta);
    }
    if (data.containsKey('saved_speed')) {
      context.handle(
        _savedSpeedMeta,
        savedSpeed.isAcceptableOrUnknown(data['saved_speed']!, _savedSpeedMeta),
      );
    }
    if (data.containsKey('audio_track_id')) {
      context.handle(
        _audioTrackIdMeta,
        audioTrackId.isAcceptableOrUnknown(
          data['audio_track_id']!,
          _audioTrackIdMeta,
        ),
      );
    }
    if (data.containsKey('subtitle_track_id')) {
      context.handle(
        _subtitleTrackIdMeta,
        subtitleTrackId.isAcceptableOrUnknown(
          data['subtitle_track_id']!,
          _subtitleTrackIdMeta,
        ),
      );
    }
    if (data.containsKey('subtitle_delay_ms')) {
      context.handle(
        _subtitleDelayMsMeta,
        subtitleDelayMs.isAcceptableOrUnknown(
          data['subtitle_delay_ms']!,
          _subtitleDelayMsMeta,
        ),
      );
    }
    if (data.containsKey('last_played_at')) {
      context.handle(
        _lastPlayedAtMeta,
        lastPlayedAt.isAcceptableOrUnknown(
          data['last_played_at']!,
          _lastPlayedAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_lastPlayedAtMeta);
    }
    if (data.containsKey('is_completed')) {
      context.handle(
        _isCompletedMeta,
        isCompleted.isAcceptableOrUnknown(
          data['is_completed']!,
          _isCompletedMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {contentUri};
  @override
  VideoHistory map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return VideoHistory(
      contentUri: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}content_uri'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      lastPositionMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_position_ms'],
      )!,
      durationMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_ms'],
      )!,
      savedSpeed: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}saved_speed'],
      )!,
      audioTrackId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}audio_track_id'],
      ),
      subtitleTrackId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}subtitle_track_id'],
      ),
      subtitleDelayMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}subtitle_delay_ms'],
      )!,
      lastPlayedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_played_at'],
      )!,
      isCompleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_completed'],
      )!,
    );
  }

  @override
  $VideoHistoriesTable createAlias(String alias) {
    return $VideoHistoriesTable(attachedDatabase, alias);
  }
}

class VideoHistory extends DataClass implements Insertable<VideoHistory> {
  final String contentUri;
  final String title;
  final int lastPositionMs;
  final int durationMs;
  final double savedSpeed;
  final String? audioTrackId;
  final String? subtitleTrackId;
  final int subtitleDelayMs;
  final int lastPlayedAt;
  final bool isCompleted;
  const VideoHistory({
    required this.contentUri,
    required this.title,
    required this.lastPositionMs,
    required this.durationMs,
    required this.savedSpeed,
    this.audioTrackId,
    this.subtitleTrackId,
    required this.subtitleDelayMs,
    required this.lastPlayedAt,
    required this.isCompleted,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['content_uri'] = Variable<String>(contentUri);
    map['title'] = Variable<String>(title);
    map['last_position_ms'] = Variable<int>(lastPositionMs);
    map['duration_ms'] = Variable<int>(durationMs);
    map['saved_speed'] = Variable<double>(savedSpeed);
    if (!nullToAbsent || audioTrackId != null) {
      map['audio_track_id'] = Variable<String>(audioTrackId);
    }
    if (!nullToAbsent || subtitleTrackId != null) {
      map['subtitle_track_id'] = Variable<String>(subtitleTrackId);
    }
    map['subtitle_delay_ms'] = Variable<int>(subtitleDelayMs);
    map['last_played_at'] = Variable<int>(lastPlayedAt);
    map['is_completed'] = Variable<bool>(isCompleted);
    return map;
  }

  VideoHistoriesCompanion toCompanion(bool nullToAbsent) {
    return VideoHistoriesCompanion(
      contentUri: Value(contentUri),
      title: Value(title),
      lastPositionMs: Value(lastPositionMs),
      durationMs: Value(durationMs),
      savedSpeed: Value(savedSpeed),
      audioTrackId: audioTrackId == null && nullToAbsent
          ? const Value.absent()
          : Value(audioTrackId),
      subtitleTrackId: subtitleTrackId == null && nullToAbsent
          ? const Value.absent()
          : Value(subtitleTrackId),
      subtitleDelayMs: Value(subtitleDelayMs),
      lastPlayedAt: Value(lastPlayedAt),
      isCompleted: Value(isCompleted),
    );
  }

  factory VideoHistory.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return VideoHistory(
      contentUri: serializer.fromJson<String>(json['contentUri']),
      title: serializer.fromJson<String>(json['title']),
      lastPositionMs: serializer.fromJson<int>(json['lastPositionMs']),
      durationMs: serializer.fromJson<int>(json['durationMs']),
      savedSpeed: serializer.fromJson<double>(json['savedSpeed']),
      audioTrackId: serializer.fromJson<String?>(json['audioTrackId']),
      subtitleTrackId: serializer.fromJson<String?>(json['subtitleTrackId']),
      subtitleDelayMs: serializer.fromJson<int>(json['subtitleDelayMs']),
      lastPlayedAt: serializer.fromJson<int>(json['lastPlayedAt']),
      isCompleted: serializer.fromJson<bool>(json['isCompleted']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'contentUri': serializer.toJson<String>(contentUri),
      'title': serializer.toJson<String>(title),
      'lastPositionMs': serializer.toJson<int>(lastPositionMs),
      'durationMs': serializer.toJson<int>(durationMs),
      'savedSpeed': serializer.toJson<double>(savedSpeed),
      'audioTrackId': serializer.toJson<String?>(audioTrackId),
      'subtitleTrackId': serializer.toJson<String?>(subtitleTrackId),
      'subtitleDelayMs': serializer.toJson<int>(subtitleDelayMs),
      'lastPlayedAt': serializer.toJson<int>(lastPlayedAt),
      'isCompleted': serializer.toJson<bool>(isCompleted),
    };
  }

  VideoHistory copyWith({
    String? contentUri,
    String? title,
    int? lastPositionMs,
    int? durationMs,
    double? savedSpeed,
    Value<String?> audioTrackId = const Value.absent(),
    Value<String?> subtitleTrackId = const Value.absent(),
    int? subtitleDelayMs,
    int? lastPlayedAt,
    bool? isCompleted,
  }) => VideoHistory(
    contentUri: contentUri ?? this.contentUri,
    title: title ?? this.title,
    lastPositionMs: lastPositionMs ?? this.lastPositionMs,
    durationMs: durationMs ?? this.durationMs,
    savedSpeed: savedSpeed ?? this.savedSpeed,
    audioTrackId: audioTrackId.present ? audioTrackId.value : this.audioTrackId,
    subtitleTrackId: subtitleTrackId.present
        ? subtitleTrackId.value
        : this.subtitleTrackId,
    subtitleDelayMs: subtitleDelayMs ?? this.subtitleDelayMs,
    lastPlayedAt: lastPlayedAt ?? this.lastPlayedAt,
    isCompleted: isCompleted ?? this.isCompleted,
  );
  VideoHistory copyWithCompanion(VideoHistoriesCompanion data) {
    return VideoHistory(
      contentUri: data.contentUri.present
          ? data.contentUri.value
          : this.contentUri,
      title: data.title.present ? data.title.value : this.title,
      lastPositionMs: data.lastPositionMs.present
          ? data.lastPositionMs.value
          : this.lastPositionMs,
      durationMs: data.durationMs.present
          ? data.durationMs.value
          : this.durationMs,
      savedSpeed: data.savedSpeed.present
          ? data.savedSpeed.value
          : this.savedSpeed,
      audioTrackId: data.audioTrackId.present
          ? data.audioTrackId.value
          : this.audioTrackId,
      subtitleTrackId: data.subtitleTrackId.present
          ? data.subtitleTrackId.value
          : this.subtitleTrackId,
      subtitleDelayMs: data.subtitleDelayMs.present
          ? data.subtitleDelayMs.value
          : this.subtitleDelayMs,
      lastPlayedAt: data.lastPlayedAt.present
          ? data.lastPlayedAt.value
          : this.lastPlayedAt,
      isCompleted: data.isCompleted.present
          ? data.isCompleted.value
          : this.isCompleted,
    );
  }

  @override
  String toString() {
    return (StringBuffer('VideoHistory(')
          ..write('contentUri: $contentUri, ')
          ..write('title: $title, ')
          ..write('lastPositionMs: $lastPositionMs, ')
          ..write('durationMs: $durationMs, ')
          ..write('savedSpeed: $savedSpeed, ')
          ..write('audioTrackId: $audioTrackId, ')
          ..write('subtitleTrackId: $subtitleTrackId, ')
          ..write('subtitleDelayMs: $subtitleDelayMs, ')
          ..write('lastPlayedAt: $lastPlayedAt, ')
          ..write('isCompleted: $isCompleted')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    contentUri,
    title,
    lastPositionMs,
    durationMs,
    savedSpeed,
    audioTrackId,
    subtitleTrackId,
    subtitleDelayMs,
    lastPlayedAt,
    isCompleted,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is VideoHistory &&
          other.contentUri == this.contentUri &&
          other.title == this.title &&
          other.lastPositionMs == this.lastPositionMs &&
          other.durationMs == this.durationMs &&
          other.savedSpeed == this.savedSpeed &&
          other.audioTrackId == this.audioTrackId &&
          other.subtitleTrackId == this.subtitleTrackId &&
          other.subtitleDelayMs == this.subtitleDelayMs &&
          other.lastPlayedAt == this.lastPlayedAt &&
          other.isCompleted == this.isCompleted);
}

class VideoHistoriesCompanion extends UpdateCompanion<VideoHistory> {
  final Value<String> contentUri;
  final Value<String> title;
  final Value<int> lastPositionMs;
  final Value<int> durationMs;
  final Value<double> savedSpeed;
  final Value<String?> audioTrackId;
  final Value<String?> subtitleTrackId;
  final Value<int> subtitleDelayMs;
  final Value<int> lastPlayedAt;
  final Value<bool> isCompleted;
  final Value<int> rowid;
  const VideoHistoriesCompanion({
    this.contentUri = const Value.absent(),
    this.title = const Value.absent(),
    this.lastPositionMs = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.savedSpeed = const Value.absent(),
    this.audioTrackId = const Value.absent(),
    this.subtitleTrackId = const Value.absent(),
    this.subtitleDelayMs = const Value.absent(),
    this.lastPlayedAt = const Value.absent(),
    this.isCompleted = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  VideoHistoriesCompanion.insert({
    required String contentUri,
    required String title,
    required int lastPositionMs,
    required int durationMs,
    this.savedSpeed = const Value.absent(),
    this.audioTrackId = const Value.absent(),
    this.subtitleTrackId = const Value.absent(),
    this.subtitleDelayMs = const Value.absent(),
    required int lastPlayedAt,
    this.isCompleted = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : contentUri = Value(contentUri),
       title = Value(title),
       lastPositionMs = Value(lastPositionMs),
       durationMs = Value(durationMs),
       lastPlayedAt = Value(lastPlayedAt);
  static Insertable<VideoHistory> custom({
    Expression<String>? contentUri,
    Expression<String>? title,
    Expression<int>? lastPositionMs,
    Expression<int>? durationMs,
    Expression<double>? savedSpeed,
    Expression<String>? audioTrackId,
    Expression<String>? subtitleTrackId,
    Expression<int>? subtitleDelayMs,
    Expression<int>? lastPlayedAt,
    Expression<bool>? isCompleted,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (contentUri != null) 'content_uri': contentUri,
      if (title != null) 'title': title,
      if (lastPositionMs != null) 'last_position_ms': lastPositionMs,
      if (durationMs != null) 'duration_ms': durationMs,
      if (savedSpeed != null) 'saved_speed': savedSpeed,
      if (audioTrackId != null) 'audio_track_id': audioTrackId,
      if (subtitleTrackId != null) 'subtitle_track_id': subtitleTrackId,
      if (subtitleDelayMs != null) 'subtitle_delay_ms': subtitleDelayMs,
      if (lastPlayedAt != null) 'last_played_at': lastPlayedAt,
      if (isCompleted != null) 'is_completed': isCompleted,
      if (rowid != null) 'rowid': rowid,
    });
  }

  VideoHistoriesCompanion copyWith({
    Value<String>? contentUri,
    Value<String>? title,
    Value<int>? lastPositionMs,
    Value<int>? durationMs,
    Value<double>? savedSpeed,
    Value<String?>? audioTrackId,
    Value<String?>? subtitleTrackId,
    Value<int>? subtitleDelayMs,
    Value<int>? lastPlayedAt,
    Value<bool>? isCompleted,
    Value<int>? rowid,
  }) {
    return VideoHistoriesCompanion(
      contentUri: contentUri ?? this.contentUri,
      title: title ?? this.title,
      lastPositionMs: lastPositionMs ?? this.lastPositionMs,
      durationMs: durationMs ?? this.durationMs,
      savedSpeed: savedSpeed ?? this.savedSpeed,
      audioTrackId: audioTrackId ?? this.audioTrackId,
      subtitleTrackId: subtitleTrackId ?? this.subtitleTrackId,
      subtitleDelayMs: subtitleDelayMs ?? this.subtitleDelayMs,
      lastPlayedAt: lastPlayedAt ?? this.lastPlayedAt,
      isCompleted: isCompleted ?? this.isCompleted,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (contentUri.present) {
      map['content_uri'] = Variable<String>(contentUri.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (lastPositionMs.present) {
      map['last_position_ms'] = Variable<int>(lastPositionMs.value);
    }
    if (durationMs.present) {
      map['duration_ms'] = Variable<int>(durationMs.value);
    }
    if (savedSpeed.present) {
      map['saved_speed'] = Variable<double>(savedSpeed.value);
    }
    if (audioTrackId.present) {
      map['audio_track_id'] = Variable<String>(audioTrackId.value);
    }
    if (subtitleTrackId.present) {
      map['subtitle_track_id'] = Variable<String>(subtitleTrackId.value);
    }
    if (subtitleDelayMs.present) {
      map['subtitle_delay_ms'] = Variable<int>(subtitleDelayMs.value);
    }
    if (lastPlayedAt.present) {
      map['last_played_at'] = Variable<int>(lastPlayedAt.value);
    }
    if (isCompleted.present) {
      map['is_completed'] = Variable<bool>(isCompleted.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('VideoHistoriesCompanion(')
          ..write('contentUri: $contentUri, ')
          ..write('title: $title, ')
          ..write('lastPositionMs: $lastPositionMs, ')
          ..write('durationMs: $durationMs, ')
          ..write('savedSpeed: $savedSpeed, ')
          ..write('audioTrackId: $audioTrackId, ')
          ..write('subtitleTrackId: $subtitleTrackId, ')
          ..write('subtitleDelayMs: $subtitleDelayMs, ')
          ..write('lastPlayedAt: $lastPlayedAt, ')
          ..write('isCompleted: $isCompleted, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $FolderConfigsTable extends FolderConfigs
    with TableInfo<$FolderConfigsTable, FolderConfig> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FolderConfigsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _folderIdMeta = const VerificationMeta(
    'folderId',
  );
  @override
  late final GeneratedColumn<String> folderId = GeneratedColumn<String>(
    'folder_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _folderNameMeta = const VerificationMeta(
    'folderName',
  );
  @override
  late final GeneratedColumn<String> folderName = GeneratedColumn<String>(
    'folder_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isExcludedMeta = const VerificationMeta(
    'isExcluded',
  );
  @override
  late final GeneratedColumn<bool> isExcluded = GeneratedColumn<bool>(
    'is_excluded',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_excluded" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _customSkipIntroSecMeta =
      const VerificationMeta('customSkipIntroSec');
  @override
  late final GeneratedColumn<int> customSkipIntroSec = GeneratedColumn<int>(
    'custom_skip_intro_sec',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    folderId,
    folderName,
    isExcluded,
    customSkipIntroSec,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'folder_configs';
  @override
  VerificationContext validateIntegrity(
    Insertable<FolderConfig> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('folder_id')) {
      context.handle(
        _folderIdMeta,
        folderId.isAcceptableOrUnknown(data['folder_id']!, _folderIdMeta),
      );
    } else if (isInserting) {
      context.missing(_folderIdMeta);
    }
    if (data.containsKey('folder_name')) {
      context.handle(
        _folderNameMeta,
        folderName.isAcceptableOrUnknown(data['folder_name']!, _folderNameMeta),
      );
    } else if (isInserting) {
      context.missing(_folderNameMeta);
    }
    if (data.containsKey('is_excluded')) {
      context.handle(
        _isExcludedMeta,
        isExcluded.isAcceptableOrUnknown(data['is_excluded']!, _isExcludedMeta),
      );
    }
    if (data.containsKey('custom_skip_intro_sec')) {
      context.handle(
        _customSkipIntroSecMeta,
        customSkipIntroSec.isAcceptableOrUnknown(
          data['custom_skip_intro_sec']!,
          _customSkipIntroSecMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {folderId};
  @override
  FolderConfig map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FolderConfig(
      folderId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}folder_id'],
      )!,
      folderName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}folder_name'],
      )!,
      isExcluded: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_excluded'],
      )!,
      customSkipIntroSec: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}custom_skip_intro_sec'],
      ),
    );
  }

  @override
  $FolderConfigsTable createAlias(String alias) {
    return $FolderConfigsTable(attachedDatabase, alias);
  }
}

class FolderConfig extends DataClass implements Insertable<FolderConfig> {
  final String folderId;
  final String folderName;
  final bool isExcluded;
  final int? customSkipIntroSec;
  const FolderConfig({
    required this.folderId,
    required this.folderName,
    required this.isExcluded,
    this.customSkipIntroSec,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['folder_id'] = Variable<String>(folderId);
    map['folder_name'] = Variable<String>(folderName);
    map['is_excluded'] = Variable<bool>(isExcluded);
    if (!nullToAbsent || customSkipIntroSec != null) {
      map['custom_skip_intro_sec'] = Variable<int>(customSkipIntroSec);
    }
    return map;
  }

  FolderConfigsCompanion toCompanion(bool nullToAbsent) {
    return FolderConfigsCompanion(
      folderId: Value(folderId),
      folderName: Value(folderName),
      isExcluded: Value(isExcluded),
      customSkipIntroSec: customSkipIntroSec == null && nullToAbsent
          ? const Value.absent()
          : Value(customSkipIntroSec),
    );
  }

  factory FolderConfig.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FolderConfig(
      folderId: serializer.fromJson<String>(json['folderId']),
      folderName: serializer.fromJson<String>(json['folderName']),
      isExcluded: serializer.fromJson<bool>(json['isExcluded']),
      customSkipIntroSec: serializer.fromJson<int?>(json['customSkipIntroSec']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'folderId': serializer.toJson<String>(folderId),
      'folderName': serializer.toJson<String>(folderName),
      'isExcluded': serializer.toJson<bool>(isExcluded),
      'customSkipIntroSec': serializer.toJson<int?>(customSkipIntroSec),
    };
  }

  FolderConfig copyWith({
    String? folderId,
    String? folderName,
    bool? isExcluded,
    Value<int?> customSkipIntroSec = const Value.absent(),
  }) => FolderConfig(
    folderId: folderId ?? this.folderId,
    folderName: folderName ?? this.folderName,
    isExcluded: isExcluded ?? this.isExcluded,
    customSkipIntroSec: customSkipIntroSec.present
        ? customSkipIntroSec.value
        : this.customSkipIntroSec,
  );
  FolderConfig copyWithCompanion(FolderConfigsCompanion data) {
    return FolderConfig(
      folderId: data.folderId.present ? data.folderId.value : this.folderId,
      folderName: data.folderName.present
          ? data.folderName.value
          : this.folderName,
      isExcluded: data.isExcluded.present
          ? data.isExcluded.value
          : this.isExcluded,
      customSkipIntroSec: data.customSkipIntroSec.present
          ? data.customSkipIntroSec.value
          : this.customSkipIntroSec,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FolderConfig(')
          ..write('folderId: $folderId, ')
          ..write('folderName: $folderName, ')
          ..write('isExcluded: $isExcluded, ')
          ..write('customSkipIntroSec: $customSkipIntroSec')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(folderId, folderName, isExcluded, customSkipIntroSec);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FolderConfig &&
          other.folderId == this.folderId &&
          other.folderName == this.folderName &&
          other.isExcluded == this.isExcluded &&
          other.customSkipIntroSec == this.customSkipIntroSec);
}

class FolderConfigsCompanion extends UpdateCompanion<FolderConfig> {
  final Value<String> folderId;
  final Value<String> folderName;
  final Value<bool> isExcluded;
  final Value<int?> customSkipIntroSec;
  final Value<int> rowid;
  const FolderConfigsCompanion({
    this.folderId = const Value.absent(),
    this.folderName = const Value.absent(),
    this.isExcluded = const Value.absent(),
    this.customSkipIntroSec = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FolderConfigsCompanion.insert({
    required String folderId,
    required String folderName,
    this.isExcluded = const Value.absent(),
    this.customSkipIntroSec = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : folderId = Value(folderId),
       folderName = Value(folderName);
  static Insertable<FolderConfig> custom({
    Expression<String>? folderId,
    Expression<String>? folderName,
    Expression<bool>? isExcluded,
    Expression<int>? customSkipIntroSec,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (folderId != null) 'folder_id': folderId,
      if (folderName != null) 'folder_name': folderName,
      if (isExcluded != null) 'is_excluded': isExcluded,
      if (customSkipIntroSec != null)
        'custom_skip_intro_sec': customSkipIntroSec,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FolderConfigsCompanion copyWith({
    Value<String>? folderId,
    Value<String>? folderName,
    Value<bool>? isExcluded,
    Value<int?>? customSkipIntroSec,
    Value<int>? rowid,
  }) {
    return FolderConfigsCompanion(
      folderId: folderId ?? this.folderId,
      folderName: folderName ?? this.folderName,
      isExcluded: isExcluded ?? this.isExcluded,
      customSkipIntroSec: customSkipIntroSec ?? this.customSkipIntroSec,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (folderId.present) {
      map['folder_id'] = Variable<String>(folderId.value);
    }
    if (folderName.present) {
      map['folder_name'] = Variable<String>(folderName.value);
    }
    if (isExcluded.present) {
      map['is_excluded'] = Variable<bool>(isExcluded.value);
    }
    if (customSkipIntroSec.present) {
      map['custom_skip_intro_sec'] = Variable<int>(customSkipIntroSec.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FolderConfigsCompanion(')
          ..write('folderId: $folderId, ')
          ..write('folderName: $folderName, ')
          ..write('isExcluded: $isExcluded, ')
          ..write('customSkipIntroSec: $customSkipIntroSec, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $BluetoothDelaysTable extends BluetoothDelays
    with TableInfo<$BluetoothDelaysTable, BluetoothDelay> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BluetoothDelaysTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _deviceNameMeta = const VerificationMeta(
    'deviceName',
  );
  @override
  late final GeneratedColumn<String> deviceName = GeneratedColumn<String>(
    'device_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _delayMsMeta = const VerificationMeta(
    'delayMs',
  );
  @override
  late final GeneratedColumn<int> delayMs = GeneratedColumn<int>(
    'delay_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [deviceName, delayMs];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'bluetooth_delays';
  @override
  VerificationContext validateIntegrity(
    Insertable<BluetoothDelay> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('device_name')) {
      context.handle(
        _deviceNameMeta,
        deviceName.isAcceptableOrUnknown(data['device_name']!, _deviceNameMeta),
      );
    } else if (isInserting) {
      context.missing(_deviceNameMeta);
    }
    if (data.containsKey('delay_ms')) {
      context.handle(
        _delayMsMeta,
        delayMs.isAcceptableOrUnknown(data['delay_ms']!, _delayMsMeta),
      );
    } else if (isInserting) {
      context.missing(_delayMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {deviceName};
  @override
  BluetoothDelay map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BluetoothDelay(
      deviceName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}device_name'],
      )!,
      delayMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}delay_ms'],
      )!,
    );
  }

  @override
  $BluetoothDelaysTable createAlias(String alias) {
    return $BluetoothDelaysTable(attachedDatabase, alias);
  }
}

class BluetoothDelay extends DataClass implements Insertable<BluetoothDelay> {
  final String deviceName;
  final int delayMs;
  const BluetoothDelay({required this.deviceName, required this.delayMs});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['device_name'] = Variable<String>(deviceName);
    map['delay_ms'] = Variable<int>(delayMs);
    return map;
  }

  BluetoothDelaysCompanion toCompanion(bool nullToAbsent) {
    return BluetoothDelaysCompanion(
      deviceName: Value(deviceName),
      delayMs: Value(delayMs),
    );
  }

  factory BluetoothDelay.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BluetoothDelay(
      deviceName: serializer.fromJson<String>(json['deviceName']),
      delayMs: serializer.fromJson<int>(json['delayMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'deviceName': serializer.toJson<String>(deviceName),
      'delayMs': serializer.toJson<int>(delayMs),
    };
  }

  BluetoothDelay copyWith({String? deviceName, int? delayMs}) => BluetoothDelay(
    deviceName: deviceName ?? this.deviceName,
    delayMs: delayMs ?? this.delayMs,
  );
  BluetoothDelay copyWithCompanion(BluetoothDelaysCompanion data) {
    return BluetoothDelay(
      deviceName: data.deviceName.present
          ? data.deviceName.value
          : this.deviceName,
      delayMs: data.delayMs.present ? data.delayMs.value : this.delayMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BluetoothDelay(')
          ..write('deviceName: $deviceName, ')
          ..write('delayMs: $delayMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(deviceName, delayMs);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BluetoothDelay &&
          other.deviceName == this.deviceName &&
          other.delayMs == this.delayMs);
}

class BluetoothDelaysCompanion extends UpdateCompanion<BluetoothDelay> {
  final Value<String> deviceName;
  final Value<int> delayMs;
  final Value<int> rowid;
  const BluetoothDelaysCompanion({
    this.deviceName = const Value.absent(),
    this.delayMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  BluetoothDelaysCompanion.insert({
    required String deviceName,
    required int delayMs,
    this.rowid = const Value.absent(),
  }) : deviceName = Value(deviceName),
       delayMs = Value(delayMs);
  static Insertable<BluetoothDelay> custom({
    Expression<String>? deviceName,
    Expression<int>? delayMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (deviceName != null) 'device_name': deviceName,
      if (delayMs != null) 'delay_ms': delayMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  BluetoothDelaysCompanion copyWith({
    Value<String>? deviceName,
    Value<int>? delayMs,
    Value<int>? rowid,
  }) {
    return BluetoothDelaysCompanion(
      deviceName: deviceName ?? this.deviceName,
      delayMs: delayMs ?? this.delayMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (deviceName.present) {
      map['device_name'] = Variable<String>(deviceName.value);
    }
    if (delayMs.present) {
      map['delay_ms'] = Variable<int>(delayMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BluetoothDelaysCompanion(')
          ..write('deviceName: $deviceName, ')
          ..write('delayMs: $delayMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $VideoBookmarksTable extends VideoBookmarks
    with TableInfo<$VideoBookmarksTable, VideoBookmark> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $VideoBookmarksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _contentUriMeta = const VerificationMeta(
    'contentUri',
  );
  @override
  late final GeneratedColumn<String> contentUri = GeneratedColumn<String>(
    'content_uri',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _positionMsMeta = const VerificationMeta(
    'positionMs',
  );
  @override
  late final GeneratedColumn<int> positionMs = GeneratedColumn<int>(
    'position_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _labelMeta = const VerificationMeta('label');
  @override
  late final GeneratedColumn<String> label = GeneratedColumn<String>(
    'label',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    contentUri,
    positionMs,
    label,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'video_bookmarks';
  @override
  VerificationContext validateIntegrity(
    Insertable<VideoBookmark> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('content_uri')) {
      context.handle(
        _contentUriMeta,
        contentUri.isAcceptableOrUnknown(data['content_uri']!, _contentUriMeta),
      );
    } else if (isInserting) {
      context.missing(_contentUriMeta);
    }
    if (data.containsKey('position_ms')) {
      context.handle(
        _positionMsMeta,
        positionMs.isAcceptableOrUnknown(data['position_ms']!, _positionMsMeta),
      );
    } else if (isInserting) {
      context.missing(_positionMsMeta);
    }
    if (data.containsKey('label')) {
      context.handle(
        _labelMeta,
        label.isAcceptableOrUnknown(data['label']!, _labelMeta),
      );
    } else if (isInserting) {
      context.missing(_labelMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  VideoBookmark map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return VideoBookmark(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      contentUri: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}content_uri'],
      )!,
      positionMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position_ms'],
      )!,
      label: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}label'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $VideoBookmarksTable createAlias(String alias) {
    return $VideoBookmarksTable(attachedDatabase, alias);
  }
}

class VideoBookmark extends DataClass implements Insertable<VideoBookmark> {
  final int id;
  final String contentUri;
  final int positionMs;
  final String label;
  final int createdAt;
  const VideoBookmark({
    required this.id,
    required this.contentUri,
    required this.positionMs,
    required this.label,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['content_uri'] = Variable<String>(contentUri);
    map['position_ms'] = Variable<int>(positionMs);
    map['label'] = Variable<String>(label);
    map['created_at'] = Variable<int>(createdAt);
    return map;
  }

  VideoBookmarksCompanion toCompanion(bool nullToAbsent) {
    return VideoBookmarksCompanion(
      id: Value(id),
      contentUri: Value(contentUri),
      positionMs: Value(positionMs),
      label: Value(label),
      createdAt: Value(createdAt),
    );
  }

  factory VideoBookmark.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return VideoBookmark(
      id: serializer.fromJson<int>(json['id']),
      contentUri: serializer.fromJson<String>(json['contentUri']),
      positionMs: serializer.fromJson<int>(json['positionMs']),
      label: serializer.fromJson<String>(json['label']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'contentUri': serializer.toJson<String>(contentUri),
      'positionMs': serializer.toJson<int>(positionMs),
      'label': serializer.toJson<String>(label),
      'createdAt': serializer.toJson<int>(createdAt),
    };
  }

  VideoBookmark copyWith({
    int? id,
    String? contentUri,
    int? positionMs,
    String? label,
    int? createdAt,
  }) => VideoBookmark(
    id: id ?? this.id,
    contentUri: contentUri ?? this.contentUri,
    positionMs: positionMs ?? this.positionMs,
    label: label ?? this.label,
    createdAt: createdAt ?? this.createdAt,
  );
  VideoBookmark copyWithCompanion(VideoBookmarksCompanion data) {
    return VideoBookmark(
      id: data.id.present ? data.id.value : this.id,
      contentUri: data.contentUri.present
          ? data.contentUri.value
          : this.contentUri,
      positionMs: data.positionMs.present
          ? data.positionMs.value
          : this.positionMs,
      label: data.label.present ? data.label.value : this.label,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('VideoBookmark(')
          ..write('id: $id, ')
          ..write('contentUri: $contentUri, ')
          ..write('positionMs: $positionMs, ')
          ..write('label: $label, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, contentUri, positionMs, label, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is VideoBookmark &&
          other.id == this.id &&
          other.contentUri == this.contentUri &&
          other.positionMs == this.positionMs &&
          other.label == this.label &&
          other.createdAt == this.createdAt);
}

class VideoBookmarksCompanion extends UpdateCompanion<VideoBookmark> {
  final Value<int> id;
  final Value<String> contentUri;
  final Value<int> positionMs;
  final Value<String> label;
  final Value<int> createdAt;
  const VideoBookmarksCompanion({
    this.id = const Value.absent(),
    this.contentUri = const Value.absent(),
    this.positionMs = const Value.absent(),
    this.label = const Value.absent(),
    this.createdAt = const Value.absent(),
  });
  VideoBookmarksCompanion.insert({
    this.id = const Value.absent(),
    required String contentUri,
    required int positionMs,
    required String label,
    required int createdAt,
  }) : contentUri = Value(contentUri),
       positionMs = Value(positionMs),
       label = Value(label),
       createdAt = Value(createdAt);
  static Insertable<VideoBookmark> custom({
    Expression<int>? id,
    Expression<String>? contentUri,
    Expression<int>? positionMs,
    Expression<String>? label,
    Expression<int>? createdAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (contentUri != null) 'content_uri': contentUri,
      if (positionMs != null) 'position_ms': positionMs,
      if (label != null) 'label': label,
      if (createdAt != null) 'created_at': createdAt,
    });
  }

  VideoBookmarksCompanion copyWith({
    Value<int>? id,
    Value<String>? contentUri,
    Value<int>? positionMs,
    Value<String>? label,
    Value<int>? createdAt,
  }) {
    return VideoBookmarksCompanion(
      id: id ?? this.id,
      contentUri: contentUri ?? this.contentUri,
      positionMs: positionMs ?? this.positionMs,
      label: label ?? this.label,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (contentUri.present) {
      map['content_uri'] = Variable<String>(contentUri.value);
    }
    if (positionMs.present) {
      map['position_ms'] = Variable<int>(positionMs.value);
    }
    if (label.present) {
      map['label'] = Variable<String>(label.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('VideoBookmarksCompanion(')
          ..write('id: $id, ')
          ..write('contentUri: $contentUri, ')
          ..write('positionMs: $positionMs, ')
          ..write('label: $label, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }
}

class $VaultEntriesTable extends VaultEntries
    with TableInfo<$VaultEntriesTable, VaultEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $VaultEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _contentUriMeta = const VerificationMeta(
    'contentUri',
  );
  @override
  late final GeneratedColumn<String> contentUri = GeneratedColumn<String>(
    'content_uri',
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
  static const VerificationMeta _durationMsMeta = const VerificationMeta(
    'durationMs',
  );
  @override
  late final GeneratedColumn<int> durationMs = GeneratedColumn<int>(
    'duration_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _addedAtMeta = const VerificationMeta(
    'addedAt',
  );
  @override
  late final GeneratedColumn<int> addedAt = GeneratedColumn<int>(
    'added_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    contentUri,
    title,
    durationMs,
    addedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'vault_entries';
  @override
  VerificationContext validateIntegrity(
    Insertable<VaultEntry> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('content_uri')) {
      context.handle(
        _contentUriMeta,
        contentUri.isAcceptableOrUnknown(data['content_uri']!, _contentUriMeta),
      );
    } else if (isInserting) {
      context.missing(_contentUriMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('duration_ms')) {
      context.handle(
        _durationMsMeta,
        durationMs.isAcceptableOrUnknown(data['duration_ms']!, _durationMsMeta),
      );
    } else if (isInserting) {
      context.missing(_durationMsMeta);
    }
    if (data.containsKey('added_at')) {
      context.handle(
        _addedAtMeta,
        addedAt.isAcceptableOrUnknown(data['added_at']!, _addedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_addedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {contentUri};
  @override
  VaultEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return VaultEntry(
      contentUri: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}content_uri'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      durationMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_ms'],
      )!,
      addedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}added_at'],
      )!,
    );
  }

  @override
  $VaultEntriesTable createAlias(String alias) {
    return $VaultEntriesTable(attachedDatabase, alias);
  }
}

class VaultEntry extends DataClass implements Insertable<VaultEntry> {
  final String contentUri;
  final String title;
  final int durationMs;
  final int addedAt;
  const VaultEntry({
    required this.contentUri,
    required this.title,
    required this.durationMs,
    required this.addedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['content_uri'] = Variable<String>(contentUri);
    map['title'] = Variable<String>(title);
    map['duration_ms'] = Variable<int>(durationMs);
    map['added_at'] = Variable<int>(addedAt);
    return map;
  }

  VaultEntriesCompanion toCompanion(bool nullToAbsent) {
    return VaultEntriesCompanion(
      contentUri: Value(contentUri),
      title: Value(title),
      durationMs: Value(durationMs),
      addedAt: Value(addedAt),
    );
  }

  factory VaultEntry.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return VaultEntry(
      contentUri: serializer.fromJson<String>(json['contentUri']),
      title: serializer.fromJson<String>(json['title']),
      durationMs: serializer.fromJson<int>(json['durationMs']),
      addedAt: serializer.fromJson<int>(json['addedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'contentUri': serializer.toJson<String>(contentUri),
      'title': serializer.toJson<String>(title),
      'durationMs': serializer.toJson<int>(durationMs),
      'addedAt': serializer.toJson<int>(addedAt),
    };
  }

  VaultEntry copyWith({
    String? contentUri,
    String? title,
    int? durationMs,
    int? addedAt,
  }) => VaultEntry(
    contentUri: contentUri ?? this.contentUri,
    title: title ?? this.title,
    durationMs: durationMs ?? this.durationMs,
    addedAt: addedAt ?? this.addedAt,
  );
  VaultEntry copyWithCompanion(VaultEntriesCompanion data) {
    return VaultEntry(
      contentUri: data.contentUri.present
          ? data.contentUri.value
          : this.contentUri,
      title: data.title.present ? data.title.value : this.title,
      durationMs: data.durationMs.present
          ? data.durationMs.value
          : this.durationMs,
      addedAt: data.addedAt.present ? data.addedAt.value : this.addedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('VaultEntry(')
          ..write('contentUri: $contentUri, ')
          ..write('title: $title, ')
          ..write('durationMs: $durationMs, ')
          ..write('addedAt: $addedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(contentUri, title, durationMs, addedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is VaultEntry &&
          other.contentUri == this.contentUri &&
          other.title == this.title &&
          other.durationMs == this.durationMs &&
          other.addedAt == this.addedAt);
}

class VaultEntriesCompanion extends UpdateCompanion<VaultEntry> {
  final Value<String> contentUri;
  final Value<String> title;
  final Value<int> durationMs;
  final Value<int> addedAt;
  final Value<int> rowid;
  const VaultEntriesCompanion({
    this.contentUri = const Value.absent(),
    this.title = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.addedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  VaultEntriesCompanion.insert({
    required String contentUri,
    required String title,
    required int durationMs,
    required int addedAt,
    this.rowid = const Value.absent(),
  }) : contentUri = Value(contentUri),
       title = Value(title),
       durationMs = Value(durationMs),
       addedAt = Value(addedAt);
  static Insertable<VaultEntry> custom({
    Expression<String>? contentUri,
    Expression<String>? title,
    Expression<int>? durationMs,
    Expression<int>? addedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (contentUri != null) 'content_uri': contentUri,
      if (title != null) 'title': title,
      if (durationMs != null) 'duration_ms': durationMs,
      if (addedAt != null) 'added_at': addedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  VaultEntriesCompanion copyWith({
    Value<String>? contentUri,
    Value<String>? title,
    Value<int>? durationMs,
    Value<int>? addedAt,
    Value<int>? rowid,
  }) {
    return VaultEntriesCompanion(
      contentUri: contentUri ?? this.contentUri,
      title: title ?? this.title,
      durationMs: durationMs ?? this.durationMs,
      addedAt: addedAt ?? this.addedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (contentUri.present) {
      map['content_uri'] = Variable<String>(contentUri.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (durationMs.present) {
      map['duration_ms'] = Variable<int>(durationMs.value);
    }
    if (addedAt.present) {
      map['added_at'] = Variable<int>(addedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('VaultEntriesCompanion(')
          ..write('contentUri: $contentUri, ')
          ..write('title: $title, ')
          ..write('durationMs: $durationMs, ')
          ..write('addedAt: $addedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $FavoriteVideosTable extends FavoriteVideos
    with TableInfo<$FavoriteVideosTable, FavoriteVideo> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FavoriteVideosTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _contentUriMeta = const VerificationMeta(
    'contentUri',
  );
  @override
  late final GeneratedColumn<String> contentUri = GeneratedColumn<String>(
    'content_uri',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _addedAtMeta = const VerificationMeta(
    'addedAt',
  );
  @override
  late final GeneratedColumn<int> addedAt = GeneratedColumn<int>(
    'added_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [contentUri, addedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'favorite_videos';
  @override
  VerificationContext validateIntegrity(
    Insertable<FavoriteVideo> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('content_uri')) {
      context.handle(
        _contentUriMeta,
        contentUri.isAcceptableOrUnknown(data['content_uri']!, _contentUriMeta),
      );
    } else if (isInserting) {
      context.missing(_contentUriMeta);
    }
    if (data.containsKey('added_at')) {
      context.handle(
        _addedAtMeta,
        addedAt.isAcceptableOrUnknown(data['added_at']!, _addedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_addedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {contentUri};
  @override
  FavoriteVideo map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FavoriteVideo(
      contentUri: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}content_uri'],
      )!,
      addedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}added_at'],
      )!,
    );
  }

  @override
  $FavoriteVideosTable createAlias(String alias) {
    return $FavoriteVideosTable(attachedDatabase, alias);
  }
}

class FavoriteVideo extends DataClass implements Insertable<FavoriteVideo> {
  final String contentUri;
  final int addedAt;
  const FavoriteVideo({required this.contentUri, required this.addedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['content_uri'] = Variable<String>(contentUri);
    map['added_at'] = Variable<int>(addedAt);
    return map;
  }

  FavoriteVideosCompanion toCompanion(bool nullToAbsent) {
    return FavoriteVideosCompanion(
      contentUri: Value(contentUri),
      addedAt: Value(addedAt),
    );
  }

  factory FavoriteVideo.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FavoriteVideo(
      contentUri: serializer.fromJson<String>(json['contentUri']),
      addedAt: serializer.fromJson<int>(json['addedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'contentUri': serializer.toJson<String>(contentUri),
      'addedAt': serializer.toJson<int>(addedAt),
    };
  }

  FavoriteVideo copyWith({String? contentUri, int? addedAt}) => FavoriteVideo(
    contentUri: contentUri ?? this.contentUri,
    addedAt: addedAt ?? this.addedAt,
  );
  FavoriteVideo copyWithCompanion(FavoriteVideosCompanion data) {
    return FavoriteVideo(
      contentUri: data.contentUri.present
          ? data.contentUri.value
          : this.contentUri,
      addedAt: data.addedAt.present ? data.addedAt.value : this.addedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FavoriteVideo(')
          ..write('contentUri: $contentUri, ')
          ..write('addedAt: $addedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(contentUri, addedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FavoriteVideo &&
          other.contentUri == this.contentUri &&
          other.addedAt == this.addedAt);
}

class FavoriteVideosCompanion extends UpdateCompanion<FavoriteVideo> {
  final Value<String> contentUri;
  final Value<int> addedAt;
  final Value<int> rowid;
  const FavoriteVideosCompanion({
    this.contentUri = const Value.absent(),
    this.addedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FavoriteVideosCompanion.insert({
    required String contentUri,
    required int addedAt,
    this.rowid = const Value.absent(),
  }) : contentUri = Value(contentUri),
       addedAt = Value(addedAt);
  static Insertable<FavoriteVideo> custom({
    Expression<String>? contentUri,
    Expression<int>? addedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (contentUri != null) 'content_uri': contentUri,
      if (addedAt != null) 'added_at': addedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FavoriteVideosCompanion copyWith({
    Value<String>? contentUri,
    Value<int>? addedAt,
    Value<int>? rowid,
  }) {
    return FavoriteVideosCompanion(
      contentUri: contentUri ?? this.contentUri,
      addedAt: addedAt ?? this.addedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (contentUri.present) {
      map['content_uri'] = Variable<String>(contentUri.value);
    }
    if (addedAt.present) {
      map['added_at'] = Variable<int>(addedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FavoriteVideosCompanion(')
          ..write('contentUri: $contentUri, ')
          ..write('addedAt: $addedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PlaylistsTable extends Playlists
    with TableInfo<$PlaylistsTable, Playlist> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PlaylistsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, name, createdAt, updatedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'playlists';
  @override
  VerificationContext validateIntegrity(
    Insertable<Playlist> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Playlist map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Playlist(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $PlaylistsTable createAlias(String alias) {
    return $PlaylistsTable(attachedDatabase, alias);
  }
}

class Playlist extends DataClass implements Insertable<Playlist> {
  final int id;
  final String name;
  final int createdAt;
  final int updatedAt;
  const Playlist({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['name'] = Variable<String>(name);
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  PlaylistsCompanion toCompanion(bool nullToAbsent) {
    return PlaylistsCompanion(
      id: Value(id),
      name: Value(name),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory Playlist.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Playlist(
      id: serializer.fromJson<int>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'name': serializer.toJson<String>(name),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  Playlist copyWith({int? id, String? name, int? createdAt, int? updatedAt}) =>
      Playlist(
        id: id ?? this.id,
        name: name ?? this.name,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  Playlist copyWithCompanion(PlaylistsCompanion data) {
    return Playlist(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Playlist(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, createdAt, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Playlist &&
          other.id == this.id &&
          other.name == this.name &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class PlaylistsCompanion extends UpdateCompanion<Playlist> {
  final Value<int> id;
  final Value<String> name;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  const PlaylistsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
  });
  PlaylistsCompanion.insert({
    this.id = const Value.absent(),
    required String name,
    required int createdAt,
    required int updatedAt,
  }) : name = Value(name),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<Playlist> custom({
    Expression<int>? id,
    Expression<String>? name,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
    });
  }

  PlaylistsCompanion copyWith({
    Value<int>? id,
    Value<String>? name,
    Value<int>? createdAt,
    Value<int>? updatedAt,
  }) {
    return PlaylistsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PlaylistsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }
}

class $PlaylistItemsTable extends PlaylistItems
    with TableInfo<$PlaylistItemsTable, PlaylistItem> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PlaylistItemsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _playlistIdMeta = const VerificationMeta(
    'playlistId',
  );
  @override
  late final GeneratedColumn<int> playlistId = GeneratedColumn<int>(
    'playlist_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _contentUriMeta = const VerificationMeta(
    'contentUri',
  );
  @override
  late final GeneratedColumn<String> contentUri = GeneratedColumn<String>(
    'content_uri',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _addedAtMeta = const VerificationMeta(
    'addedAt',
  );
  @override
  late final GeneratedColumn<int> addedAt = GeneratedColumn<int>(
    'added_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    playlistId,
    contentUri,
    position,
    addedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'playlist_items';
  @override
  VerificationContext validateIntegrity(
    Insertable<PlaylistItem> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('playlist_id')) {
      context.handle(
        _playlistIdMeta,
        playlistId.isAcceptableOrUnknown(data['playlist_id']!, _playlistIdMeta),
      );
    } else if (isInserting) {
      context.missing(_playlistIdMeta);
    }
    if (data.containsKey('content_uri')) {
      context.handle(
        _contentUriMeta,
        contentUri.isAcceptableOrUnknown(data['content_uri']!, _contentUriMeta),
      );
    } else if (isInserting) {
      context.missing(_contentUriMeta);
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    } else if (isInserting) {
      context.missing(_positionMeta);
    }
    if (data.containsKey('added_at')) {
      context.handle(
        _addedAtMeta,
        addedAt.isAcceptableOrUnknown(data['added_at']!, _addedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_addedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PlaylistItem map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PlaylistItem(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      playlistId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}playlist_id'],
      )!,
      contentUri: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}content_uri'],
      )!,
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
      addedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}added_at'],
      )!,
    );
  }

  @override
  $PlaylistItemsTable createAlias(String alias) {
    return $PlaylistItemsTable(attachedDatabase, alias);
  }
}

class PlaylistItem extends DataClass implements Insertable<PlaylistItem> {
  final int id;
  final int playlistId;
  final String contentUri;
  final int position;
  final int addedAt;
  const PlaylistItem({
    required this.id,
    required this.playlistId,
    required this.contentUri,
    required this.position,
    required this.addedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['playlist_id'] = Variable<int>(playlistId);
    map['content_uri'] = Variable<String>(contentUri);
    map['position'] = Variable<int>(position);
    map['added_at'] = Variable<int>(addedAt);
    return map;
  }

  PlaylistItemsCompanion toCompanion(bool nullToAbsent) {
    return PlaylistItemsCompanion(
      id: Value(id),
      playlistId: Value(playlistId),
      contentUri: Value(contentUri),
      position: Value(position),
      addedAt: Value(addedAt),
    );
  }

  factory PlaylistItem.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PlaylistItem(
      id: serializer.fromJson<int>(json['id']),
      playlistId: serializer.fromJson<int>(json['playlistId']),
      contentUri: serializer.fromJson<String>(json['contentUri']),
      position: serializer.fromJson<int>(json['position']),
      addedAt: serializer.fromJson<int>(json['addedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'playlistId': serializer.toJson<int>(playlistId),
      'contentUri': serializer.toJson<String>(contentUri),
      'position': serializer.toJson<int>(position),
      'addedAt': serializer.toJson<int>(addedAt),
    };
  }

  PlaylistItem copyWith({
    int? id,
    int? playlistId,
    String? contentUri,
    int? position,
    int? addedAt,
  }) => PlaylistItem(
    id: id ?? this.id,
    playlistId: playlistId ?? this.playlistId,
    contentUri: contentUri ?? this.contentUri,
    position: position ?? this.position,
    addedAt: addedAt ?? this.addedAt,
  );
  PlaylistItem copyWithCompanion(PlaylistItemsCompanion data) {
    return PlaylistItem(
      id: data.id.present ? data.id.value : this.id,
      playlistId: data.playlistId.present
          ? data.playlistId.value
          : this.playlistId,
      contentUri: data.contentUri.present
          ? data.contentUri.value
          : this.contentUri,
      position: data.position.present ? data.position.value : this.position,
      addedAt: data.addedAt.present ? data.addedAt.value : this.addedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PlaylistItem(')
          ..write('id: $id, ')
          ..write('playlistId: $playlistId, ')
          ..write('contentUri: $contentUri, ')
          ..write('position: $position, ')
          ..write('addedAt: $addedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, playlistId, contentUri, position, addedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PlaylistItem &&
          other.id == this.id &&
          other.playlistId == this.playlistId &&
          other.contentUri == this.contentUri &&
          other.position == this.position &&
          other.addedAt == this.addedAt);
}

class PlaylistItemsCompanion extends UpdateCompanion<PlaylistItem> {
  final Value<int> id;
  final Value<int> playlistId;
  final Value<String> contentUri;
  final Value<int> position;
  final Value<int> addedAt;
  const PlaylistItemsCompanion({
    this.id = const Value.absent(),
    this.playlistId = const Value.absent(),
    this.contentUri = const Value.absent(),
    this.position = const Value.absent(),
    this.addedAt = const Value.absent(),
  });
  PlaylistItemsCompanion.insert({
    this.id = const Value.absent(),
    required int playlistId,
    required String contentUri,
    required int position,
    required int addedAt,
  }) : playlistId = Value(playlistId),
       contentUri = Value(contentUri),
       position = Value(position),
       addedAt = Value(addedAt);
  static Insertable<PlaylistItem> custom({
    Expression<int>? id,
    Expression<int>? playlistId,
    Expression<String>? contentUri,
    Expression<int>? position,
    Expression<int>? addedAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (playlistId != null) 'playlist_id': playlistId,
      if (contentUri != null) 'content_uri': contentUri,
      if (position != null) 'position': position,
      if (addedAt != null) 'added_at': addedAt,
    });
  }

  PlaylistItemsCompanion copyWith({
    Value<int>? id,
    Value<int>? playlistId,
    Value<String>? contentUri,
    Value<int>? position,
    Value<int>? addedAt,
  }) {
    return PlaylistItemsCompanion(
      id: id ?? this.id,
      playlistId: playlistId ?? this.playlistId,
      contentUri: contentUri ?? this.contentUri,
      position: position ?? this.position,
      addedAt: addedAt ?? this.addedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (playlistId.present) {
      map['playlist_id'] = Variable<int>(playlistId.value);
    }
    if (contentUri.present) {
      map['content_uri'] = Variable<String>(contentUri.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (addedAt.present) {
      map['added_at'] = Variable<int>(addedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PlaylistItemsCompanion(')
          ..write('id: $id, ')
          ..write('playlistId: $playlistId, ')
          ..write('contentUri: $contentUri, ')
          ..write('position: $position, ')
          ..write('addedAt: $addedAt')
          ..write(')'))
        .toString();
  }
}

abstract class _$OHDatabase extends GeneratedDatabase {
  _$OHDatabase(QueryExecutor e) : super(e);
  $OHDatabaseManager get managers => $OHDatabaseManager(this);
  late final $VideoHistoriesTable videoHistories = $VideoHistoriesTable(this);
  late final $FolderConfigsTable folderConfigs = $FolderConfigsTable(this);
  late final $BluetoothDelaysTable bluetoothDelays = $BluetoothDelaysTable(
    this,
  );
  late final $VideoBookmarksTable videoBookmarks = $VideoBookmarksTable(this);
  late final $VaultEntriesTable vaultEntries = $VaultEntriesTable(this);
  late final $FavoriteVideosTable favoriteVideos = $FavoriteVideosTable(this);
  late final $PlaylistsTable playlists = $PlaylistsTable(this);
  late final $PlaylistItemsTable playlistItems = $PlaylistItemsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    videoHistories,
    folderConfigs,
    bluetoothDelays,
    videoBookmarks,
    vaultEntries,
    favoriteVideos,
    playlists,
    playlistItems,
  ];
}

typedef $$VideoHistoriesTableCreateCompanionBuilder =
    VideoHistoriesCompanion Function({
      required String contentUri,
      required String title,
      required int lastPositionMs,
      required int durationMs,
      Value<double> savedSpeed,
      Value<String?> audioTrackId,
      Value<String?> subtitleTrackId,
      Value<int> subtitleDelayMs,
      required int lastPlayedAt,
      Value<bool> isCompleted,
      Value<int> rowid,
    });
typedef $$VideoHistoriesTableUpdateCompanionBuilder =
    VideoHistoriesCompanion Function({
      Value<String> contentUri,
      Value<String> title,
      Value<int> lastPositionMs,
      Value<int> durationMs,
      Value<double> savedSpeed,
      Value<String?> audioTrackId,
      Value<String?> subtitleTrackId,
      Value<int> subtitleDelayMs,
      Value<int> lastPlayedAt,
      Value<bool> isCompleted,
      Value<int> rowid,
    });

class $$VideoHistoriesTableFilterComposer
    extends Composer<_$OHDatabase, $VideoHistoriesTable> {
  $$VideoHistoriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get contentUri => $composableBuilder(
    column: $table.contentUri,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastPositionMs => $composableBuilder(
    column: $table.lastPositionMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get savedSpeed => $composableBuilder(
    column: $table.savedSpeed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get audioTrackId => $composableBuilder(
    column: $table.audioTrackId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get subtitleTrackId => $composableBuilder(
    column: $table.subtitleTrackId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get subtitleDelayMs => $composableBuilder(
    column: $table.subtitleDelayMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastPlayedAt => $composableBuilder(
    column: $table.lastPlayedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isCompleted => $composableBuilder(
    column: $table.isCompleted,
    builder: (column) => ColumnFilters(column),
  );
}

class $$VideoHistoriesTableOrderingComposer
    extends Composer<_$OHDatabase, $VideoHistoriesTable> {
  $$VideoHistoriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get contentUri => $composableBuilder(
    column: $table.contentUri,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastPositionMs => $composableBuilder(
    column: $table.lastPositionMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get savedSpeed => $composableBuilder(
    column: $table.savedSpeed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get audioTrackId => $composableBuilder(
    column: $table.audioTrackId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get subtitleTrackId => $composableBuilder(
    column: $table.subtitleTrackId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get subtitleDelayMs => $composableBuilder(
    column: $table.subtitleDelayMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastPlayedAt => $composableBuilder(
    column: $table.lastPlayedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isCompleted => $composableBuilder(
    column: $table.isCompleted,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$VideoHistoriesTableAnnotationComposer
    extends Composer<_$OHDatabase, $VideoHistoriesTable> {
  $$VideoHistoriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get contentUri => $composableBuilder(
    column: $table.contentUri,
    builder: (column) => column,
  );

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<int> get lastPositionMs => $composableBuilder(
    column: $table.lastPositionMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => column,
  );

  GeneratedColumn<double> get savedSpeed => $composableBuilder(
    column: $table.savedSpeed,
    builder: (column) => column,
  );

  GeneratedColumn<String> get audioTrackId => $composableBuilder(
    column: $table.audioTrackId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get subtitleTrackId => $composableBuilder(
    column: $table.subtitleTrackId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get subtitleDelayMs => $composableBuilder(
    column: $table.subtitleDelayMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get lastPlayedAt => $composableBuilder(
    column: $table.lastPlayedAt,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isCompleted => $composableBuilder(
    column: $table.isCompleted,
    builder: (column) => column,
  );
}

class $$VideoHistoriesTableTableManager
    extends
        RootTableManager<
          _$OHDatabase,
          $VideoHistoriesTable,
          VideoHistory,
          $$VideoHistoriesTableFilterComposer,
          $$VideoHistoriesTableOrderingComposer,
          $$VideoHistoriesTableAnnotationComposer,
          $$VideoHistoriesTableCreateCompanionBuilder,
          $$VideoHistoriesTableUpdateCompanionBuilder,
          (
            VideoHistory,
            BaseReferences<_$OHDatabase, $VideoHistoriesTable, VideoHistory>,
          ),
          VideoHistory,
          PrefetchHooks Function()
        > {
  $$VideoHistoriesTableTableManager(_$OHDatabase db, $VideoHistoriesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$VideoHistoriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$VideoHistoriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$VideoHistoriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> contentUri = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<int> lastPositionMs = const Value.absent(),
                Value<int> durationMs = const Value.absent(),
                Value<double> savedSpeed = const Value.absent(),
                Value<String?> audioTrackId = const Value.absent(),
                Value<String?> subtitleTrackId = const Value.absent(),
                Value<int> subtitleDelayMs = const Value.absent(),
                Value<int> lastPlayedAt = const Value.absent(),
                Value<bool> isCompleted = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => VideoHistoriesCompanion(
                contentUri: contentUri,
                title: title,
                lastPositionMs: lastPositionMs,
                durationMs: durationMs,
                savedSpeed: savedSpeed,
                audioTrackId: audioTrackId,
                subtitleTrackId: subtitleTrackId,
                subtitleDelayMs: subtitleDelayMs,
                lastPlayedAt: lastPlayedAt,
                isCompleted: isCompleted,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String contentUri,
                required String title,
                required int lastPositionMs,
                required int durationMs,
                Value<double> savedSpeed = const Value.absent(),
                Value<String?> audioTrackId = const Value.absent(),
                Value<String?> subtitleTrackId = const Value.absent(),
                Value<int> subtitleDelayMs = const Value.absent(),
                required int lastPlayedAt,
                Value<bool> isCompleted = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => VideoHistoriesCompanion.insert(
                contentUri: contentUri,
                title: title,
                lastPositionMs: lastPositionMs,
                durationMs: durationMs,
                savedSpeed: savedSpeed,
                audioTrackId: audioTrackId,
                subtitleTrackId: subtitleTrackId,
                subtitleDelayMs: subtitleDelayMs,
                lastPlayedAt: lastPlayedAt,
                isCompleted: isCompleted,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$VideoHistoriesTableProcessedTableManager =
    ProcessedTableManager<
      _$OHDatabase,
      $VideoHistoriesTable,
      VideoHistory,
      $$VideoHistoriesTableFilterComposer,
      $$VideoHistoriesTableOrderingComposer,
      $$VideoHistoriesTableAnnotationComposer,
      $$VideoHistoriesTableCreateCompanionBuilder,
      $$VideoHistoriesTableUpdateCompanionBuilder,
      (
        VideoHistory,
        BaseReferences<_$OHDatabase, $VideoHistoriesTable, VideoHistory>,
      ),
      VideoHistory,
      PrefetchHooks Function()
    >;
typedef $$FolderConfigsTableCreateCompanionBuilder =
    FolderConfigsCompanion Function({
      required String folderId,
      required String folderName,
      Value<bool> isExcluded,
      Value<int?> customSkipIntroSec,
      Value<int> rowid,
    });
typedef $$FolderConfigsTableUpdateCompanionBuilder =
    FolderConfigsCompanion Function({
      Value<String> folderId,
      Value<String> folderName,
      Value<bool> isExcluded,
      Value<int?> customSkipIntroSec,
      Value<int> rowid,
    });

class $$FolderConfigsTableFilterComposer
    extends Composer<_$OHDatabase, $FolderConfigsTable> {
  $$FolderConfigsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get folderId => $composableBuilder(
    column: $table.folderId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get folderName => $composableBuilder(
    column: $table.folderName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isExcluded => $composableBuilder(
    column: $table.isExcluded,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get customSkipIntroSec => $composableBuilder(
    column: $table.customSkipIntroSec,
    builder: (column) => ColumnFilters(column),
  );
}

class $$FolderConfigsTableOrderingComposer
    extends Composer<_$OHDatabase, $FolderConfigsTable> {
  $$FolderConfigsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get folderId => $composableBuilder(
    column: $table.folderId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get folderName => $composableBuilder(
    column: $table.folderName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isExcluded => $composableBuilder(
    column: $table.isExcluded,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get customSkipIntroSec => $composableBuilder(
    column: $table.customSkipIntroSec,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$FolderConfigsTableAnnotationComposer
    extends Composer<_$OHDatabase, $FolderConfigsTable> {
  $$FolderConfigsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get folderId =>
      $composableBuilder(column: $table.folderId, builder: (column) => column);

  GeneratedColumn<String> get folderName => $composableBuilder(
    column: $table.folderName,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isExcluded => $composableBuilder(
    column: $table.isExcluded,
    builder: (column) => column,
  );

  GeneratedColumn<int> get customSkipIntroSec => $composableBuilder(
    column: $table.customSkipIntroSec,
    builder: (column) => column,
  );
}

class $$FolderConfigsTableTableManager
    extends
        RootTableManager<
          _$OHDatabase,
          $FolderConfigsTable,
          FolderConfig,
          $$FolderConfigsTableFilterComposer,
          $$FolderConfigsTableOrderingComposer,
          $$FolderConfigsTableAnnotationComposer,
          $$FolderConfigsTableCreateCompanionBuilder,
          $$FolderConfigsTableUpdateCompanionBuilder,
          (
            FolderConfig,
            BaseReferences<_$OHDatabase, $FolderConfigsTable, FolderConfig>,
          ),
          FolderConfig,
          PrefetchHooks Function()
        > {
  $$FolderConfigsTableTableManager(_$OHDatabase db, $FolderConfigsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FolderConfigsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FolderConfigsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FolderConfigsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> folderId = const Value.absent(),
                Value<String> folderName = const Value.absent(),
                Value<bool> isExcluded = const Value.absent(),
                Value<int?> customSkipIntroSec = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FolderConfigsCompanion(
                folderId: folderId,
                folderName: folderName,
                isExcluded: isExcluded,
                customSkipIntroSec: customSkipIntroSec,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String folderId,
                required String folderName,
                Value<bool> isExcluded = const Value.absent(),
                Value<int?> customSkipIntroSec = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FolderConfigsCompanion.insert(
                folderId: folderId,
                folderName: folderName,
                isExcluded: isExcluded,
                customSkipIntroSec: customSkipIntroSec,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$FolderConfigsTableProcessedTableManager =
    ProcessedTableManager<
      _$OHDatabase,
      $FolderConfigsTable,
      FolderConfig,
      $$FolderConfigsTableFilterComposer,
      $$FolderConfigsTableOrderingComposer,
      $$FolderConfigsTableAnnotationComposer,
      $$FolderConfigsTableCreateCompanionBuilder,
      $$FolderConfigsTableUpdateCompanionBuilder,
      (
        FolderConfig,
        BaseReferences<_$OHDatabase, $FolderConfigsTable, FolderConfig>,
      ),
      FolderConfig,
      PrefetchHooks Function()
    >;
typedef $$BluetoothDelaysTableCreateCompanionBuilder =
    BluetoothDelaysCompanion Function({
      required String deviceName,
      required int delayMs,
      Value<int> rowid,
    });
typedef $$BluetoothDelaysTableUpdateCompanionBuilder =
    BluetoothDelaysCompanion Function({
      Value<String> deviceName,
      Value<int> delayMs,
      Value<int> rowid,
    });

class $$BluetoothDelaysTableFilterComposer
    extends Composer<_$OHDatabase, $BluetoothDelaysTable> {
  $$BluetoothDelaysTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get deviceName => $composableBuilder(
    column: $table.deviceName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get delayMs => $composableBuilder(
    column: $table.delayMs,
    builder: (column) => ColumnFilters(column),
  );
}

class $$BluetoothDelaysTableOrderingComposer
    extends Composer<_$OHDatabase, $BluetoothDelaysTable> {
  $$BluetoothDelaysTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get deviceName => $composableBuilder(
    column: $table.deviceName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get delayMs => $composableBuilder(
    column: $table.delayMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$BluetoothDelaysTableAnnotationComposer
    extends Composer<_$OHDatabase, $BluetoothDelaysTable> {
  $$BluetoothDelaysTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get deviceName => $composableBuilder(
    column: $table.deviceName,
    builder: (column) => column,
  );

  GeneratedColumn<int> get delayMs =>
      $composableBuilder(column: $table.delayMs, builder: (column) => column);
}

class $$BluetoothDelaysTableTableManager
    extends
        RootTableManager<
          _$OHDatabase,
          $BluetoothDelaysTable,
          BluetoothDelay,
          $$BluetoothDelaysTableFilterComposer,
          $$BluetoothDelaysTableOrderingComposer,
          $$BluetoothDelaysTableAnnotationComposer,
          $$BluetoothDelaysTableCreateCompanionBuilder,
          $$BluetoothDelaysTableUpdateCompanionBuilder,
          (
            BluetoothDelay,
            BaseReferences<_$OHDatabase, $BluetoothDelaysTable, BluetoothDelay>,
          ),
          BluetoothDelay,
          PrefetchHooks Function()
        > {
  $$BluetoothDelaysTableTableManager(
    _$OHDatabase db,
    $BluetoothDelaysTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BluetoothDelaysTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BluetoothDelaysTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BluetoothDelaysTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> deviceName = const Value.absent(),
                Value<int> delayMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BluetoothDelaysCompanion(
                deviceName: deviceName,
                delayMs: delayMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String deviceName,
                required int delayMs,
                Value<int> rowid = const Value.absent(),
              }) => BluetoothDelaysCompanion.insert(
                deviceName: deviceName,
                delayMs: delayMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$BluetoothDelaysTableProcessedTableManager =
    ProcessedTableManager<
      _$OHDatabase,
      $BluetoothDelaysTable,
      BluetoothDelay,
      $$BluetoothDelaysTableFilterComposer,
      $$BluetoothDelaysTableOrderingComposer,
      $$BluetoothDelaysTableAnnotationComposer,
      $$BluetoothDelaysTableCreateCompanionBuilder,
      $$BluetoothDelaysTableUpdateCompanionBuilder,
      (
        BluetoothDelay,
        BaseReferences<_$OHDatabase, $BluetoothDelaysTable, BluetoothDelay>,
      ),
      BluetoothDelay,
      PrefetchHooks Function()
    >;
typedef $$VideoBookmarksTableCreateCompanionBuilder =
    VideoBookmarksCompanion Function({
      Value<int> id,
      required String contentUri,
      required int positionMs,
      required String label,
      required int createdAt,
    });
typedef $$VideoBookmarksTableUpdateCompanionBuilder =
    VideoBookmarksCompanion Function({
      Value<int> id,
      Value<String> contentUri,
      Value<int> positionMs,
      Value<String> label,
      Value<int> createdAt,
    });

class $$VideoBookmarksTableFilterComposer
    extends Composer<_$OHDatabase, $VideoBookmarksTable> {
  $$VideoBookmarksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get contentUri => $composableBuilder(
    column: $table.contentUri,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get positionMs => $composableBuilder(
    column: $table.positionMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get label => $composableBuilder(
    column: $table.label,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$VideoBookmarksTableOrderingComposer
    extends Composer<_$OHDatabase, $VideoBookmarksTable> {
  $$VideoBookmarksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get contentUri => $composableBuilder(
    column: $table.contentUri,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get positionMs => $composableBuilder(
    column: $table.positionMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get label => $composableBuilder(
    column: $table.label,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$VideoBookmarksTableAnnotationComposer
    extends Composer<_$OHDatabase, $VideoBookmarksTable> {
  $$VideoBookmarksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get contentUri => $composableBuilder(
    column: $table.contentUri,
    builder: (column) => column,
  );

  GeneratedColumn<int> get positionMs => $composableBuilder(
    column: $table.positionMs,
    builder: (column) => column,
  );

  GeneratedColumn<String> get label =>
      $composableBuilder(column: $table.label, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$VideoBookmarksTableTableManager
    extends
        RootTableManager<
          _$OHDatabase,
          $VideoBookmarksTable,
          VideoBookmark,
          $$VideoBookmarksTableFilterComposer,
          $$VideoBookmarksTableOrderingComposer,
          $$VideoBookmarksTableAnnotationComposer,
          $$VideoBookmarksTableCreateCompanionBuilder,
          $$VideoBookmarksTableUpdateCompanionBuilder,
          (
            VideoBookmark,
            BaseReferences<_$OHDatabase, $VideoBookmarksTable, VideoBookmark>,
          ),
          VideoBookmark,
          PrefetchHooks Function()
        > {
  $$VideoBookmarksTableTableManager(_$OHDatabase db, $VideoBookmarksTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$VideoBookmarksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$VideoBookmarksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$VideoBookmarksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> contentUri = const Value.absent(),
                Value<int> positionMs = const Value.absent(),
                Value<String> label = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
              }) => VideoBookmarksCompanion(
                id: id,
                contentUri: contentUri,
                positionMs: positionMs,
                label: label,
                createdAt: createdAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String contentUri,
                required int positionMs,
                required String label,
                required int createdAt,
              }) => VideoBookmarksCompanion.insert(
                id: id,
                contentUri: contentUri,
                positionMs: positionMs,
                label: label,
                createdAt: createdAt,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$VideoBookmarksTableProcessedTableManager =
    ProcessedTableManager<
      _$OHDatabase,
      $VideoBookmarksTable,
      VideoBookmark,
      $$VideoBookmarksTableFilterComposer,
      $$VideoBookmarksTableOrderingComposer,
      $$VideoBookmarksTableAnnotationComposer,
      $$VideoBookmarksTableCreateCompanionBuilder,
      $$VideoBookmarksTableUpdateCompanionBuilder,
      (
        VideoBookmark,
        BaseReferences<_$OHDatabase, $VideoBookmarksTable, VideoBookmark>,
      ),
      VideoBookmark,
      PrefetchHooks Function()
    >;
typedef $$VaultEntriesTableCreateCompanionBuilder =
    VaultEntriesCompanion Function({
      required String contentUri,
      required String title,
      required int durationMs,
      required int addedAt,
      Value<int> rowid,
    });
typedef $$VaultEntriesTableUpdateCompanionBuilder =
    VaultEntriesCompanion Function({
      Value<String> contentUri,
      Value<String> title,
      Value<int> durationMs,
      Value<int> addedAt,
      Value<int> rowid,
    });

class $$VaultEntriesTableFilterComposer
    extends Composer<_$OHDatabase, $VaultEntriesTable> {
  $$VaultEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get contentUri => $composableBuilder(
    column: $table.contentUri,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$VaultEntriesTableOrderingComposer
    extends Composer<_$OHDatabase, $VaultEntriesTable> {
  $$VaultEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get contentUri => $composableBuilder(
    column: $table.contentUri,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$VaultEntriesTableAnnotationComposer
    extends Composer<_$OHDatabase, $VaultEntriesTable> {
  $$VaultEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get contentUri => $composableBuilder(
    column: $table.contentUri,
    builder: (column) => column,
  );

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get addedAt =>
      $composableBuilder(column: $table.addedAt, builder: (column) => column);
}

class $$VaultEntriesTableTableManager
    extends
        RootTableManager<
          _$OHDatabase,
          $VaultEntriesTable,
          VaultEntry,
          $$VaultEntriesTableFilterComposer,
          $$VaultEntriesTableOrderingComposer,
          $$VaultEntriesTableAnnotationComposer,
          $$VaultEntriesTableCreateCompanionBuilder,
          $$VaultEntriesTableUpdateCompanionBuilder,
          (
            VaultEntry,
            BaseReferences<_$OHDatabase, $VaultEntriesTable, VaultEntry>,
          ),
          VaultEntry,
          PrefetchHooks Function()
        > {
  $$VaultEntriesTableTableManager(_$OHDatabase db, $VaultEntriesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$VaultEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$VaultEntriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$VaultEntriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> contentUri = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<int> durationMs = const Value.absent(),
                Value<int> addedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => VaultEntriesCompanion(
                contentUri: contentUri,
                title: title,
                durationMs: durationMs,
                addedAt: addedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String contentUri,
                required String title,
                required int durationMs,
                required int addedAt,
                Value<int> rowid = const Value.absent(),
              }) => VaultEntriesCompanion.insert(
                contentUri: contentUri,
                title: title,
                durationMs: durationMs,
                addedAt: addedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$VaultEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$OHDatabase,
      $VaultEntriesTable,
      VaultEntry,
      $$VaultEntriesTableFilterComposer,
      $$VaultEntriesTableOrderingComposer,
      $$VaultEntriesTableAnnotationComposer,
      $$VaultEntriesTableCreateCompanionBuilder,
      $$VaultEntriesTableUpdateCompanionBuilder,
      (
        VaultEntry,
        BaseReferences<_$OHDatabase, $VaultEntriesTable, VaultEntry>,
      ),
      VaultEntry,
      PrefetchHooks Function()
    >;
typedef $$FavoriteVideosTableCreateCompanionBuilder =
    FavoriteVideosCompanion Function({
      required String contentUri,
      required int addedAt,
      Value<int> rowid,
    });
typedef $$FavoriteVideosTableUpdateCompanionBuilder =
    FavoriteVideosCompanion Function({
      Value<String> contentUri,
      Value<int> addedAt,
      Value<int> rowid,
    });

class $$FavoriteVideosTableFilterComposer
    extends Composer<_$OHDatabase, $FavoriteVideosTable> {
  $$FavoriteVideosTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get contentUri => $composableBuilder(
    column: $table.contentUri,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$FavoriteVideosTableOrderingComposer
    extends Composer<_$OHDatabase, $FavoriteVideosTable> {
  $$FavoriteVideosTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get contentUri => $composableBuilder(
    column: $table.contentUri,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$FavoriteVideosTableAnnotationComposer
    extends Composer<_$OHDatabase, $FavoriteVideosTable> {
  $$FavoriteVideosTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get contentUri => $composableBuilder(
    column: $table.contentUri,
    builder: (column) => column,
  );

  GeneratedColumn<int> get addedAt =>
      $composableBuilder(column: $table.addedAt, builder: (column) => column);
}

class $$FavoriteVideosTableTableManager
    extends
        RootTableManager<
          _$OHDatabase,
          $FavoriteVideosTable,
          FavoriteVideo,
          $$FavoriteVideosTableFilterComposer,
          $$FavoriteVideosTableOrderingComposer,
          $$FavoriteVideosTableAnnotationComposer,
          $$FavoriteVideosTableCreateCompanionBuilder,
          $$FavoriteVideosTableUpdateCompanionBuilder,
          (
            FavoriteVideo,
            BaseReferences<_$OHDatabase, $FavoriteVideosTable, FavoriteVideo>,
          ),
          FavoriteVideo,
          PrefetchHooks Function()
        > {
  $$FavoriteVideosTableTableManager(_$OHDatabase db, $FavoriteVideosTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FavoriteVideosTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FavoriteVideosTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FavoriteVideosTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> contentUri = const Value.absent(),
                Value<int> addedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FavoriteVideosCompanion(
                contentUri: contentUri,
                addedAt: addedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String contentUri,
                required int addedAt,
                Value<int> rowid = const Value.absent(),
              }) => FavoriteVideosCompanion.insert(
                contentUri: contentUri,
                addedAt: addedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$FavoriteVideosTableProcessedTableManager =
    ProcessedTableManager<
      _$OHDatabase,
      $FavoriteVideosTable,
      FavoriteVideo,
      $$FavoriteVideosTableFilterComposer,
      $$FavoriteVideosTableOrderingComposer,
      $$FavoriteVideosTableAnnotationComposer,
      $$FavoriteVideosTableCreateCompanionBuilder,
      $$FavoriteVideosTableUpdateCompanionBuilder,
      (
        FavoriteVideo,
        BaseReferences<_$OHDatabase, $FavoriteVideosTable, FavoriteVideo>,
      ),
      FavoriteVideo,
      PrefetchHooks Function()
    >;
typedef $$PlaylistsTableCreateCompanionBuilder =
    PlaylistsCompanion Function({
      Value<int> id,
      required String name,
      required int createdAt,
      required int updatedAt,
    });
typedef $$PlaylistsTableUpdateCompanionBuilder =
    PlaylistsCompanion Function({
      Value<int> id,
      Value<String> name,
      Value<int> createdAt,
      Value<int> updatedAt,
    });

class $$PlaylistsTableFilterComposer
    extends Composer<_$OHDatabase, $PlaylistsTable> {
  $$PlaylistsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PlaylistsTableOrderingComposer
    extends Composer<_$OHDatabase, $PlaylistsTable> {
  $$PlaylistsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PlaylistsTableAnnotationComposer
    extends Composer<_$OHDatabase, $PlaylistsTable> {
  $$PlaylistsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$PlaylistsTableTableManager
    extends
        RootTableManager<
          _$OHDatabase,
          $PlaylistsTable,
          Playlist,
          $$PlaylistsTableFilterComposer,
          $$PlaylistsTableOrderingComposer,
          $$PlaylistsTableAnnotationComposer,
          $$PlaylistsTableCreateCompanionBuilder,
          $$PlaylistsTableUpdateCompanionBuilder,
          (Playlist, BaseReferences<_$OHDatabase, $PlaylistsTable, Playlist>),
          Playlist,
          PrefetchHooks Function()
        > {
  $$PlaylistsTableTableManager(_$OHDatabase db, $PlaylistsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PlaylistsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PlaylistsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PlaylistsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
              }) => PlaylistsCompanion(
                id: id,
                name: name,
                createdAt: createdAt,
                updatedAt: updatedAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String name,
                required int createdAt,
                required int updatedAt,
              }) => PlaylistsCompanion.insert(
                id: id,
                name: name,
                createdAt: createdAt,
                updatedAt: updatedAt,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PlaylistsTableProcessedTableManager =
    ProcessedTableManager<
      _$OHDatabase,
      $PlaylistsTable,
      Playlist,
      $$PlaylistsTableFilterComposer,
      $$PlaylistsTableOrderingComposer,
      $$PlaylistsTableAnnotationComposer,
      $$PlaylistsTableCreateCompanionBuilder,
      $$PlaylistsTableUpdateCompanionBuilder,
      (Playlist, BaseReferences<_$OHDatabase, $PlaylistsTable, Playlist>),
      Playlist,
      PrefetchHooks Function()
    >;
typedef $$PlaylistItemsTableCreateCompanionBuilder =
    PlaylistItemsCompanion Function({
      Value<int> id,
      required int playlistId,
      required String contentUri,
      required int position,
      required int addedAt,
    });
typedef $$PlaylistItemsTableUpdateCompanionBuilder =
    PlaylistItemsCompanion Function({
      Value<int> id,
      Value<int> playlistId,
      Value<String> contentUri,
      Value<int> position,
      Value<int> addedAt,
    });

class $$PlaylistItemsTableFilterComposer
    extends Composer<_$OHDatabase, $PlaylistItemsTable> {
  $$PlaylistItemsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get playlistId => $composableBuilder(
    column: $table.playlistId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get contentUri => $composableBuilder(
    column: $table.contentUri,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PlaylistItemsTableOrderingComposer
    extends Composer<_$OHDatabase, $PlaylistItemsTable> {
  $$PlaylistItemsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get playlistId => $composableBuilder(
    column: $table.playlistId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get contentUri => $composableBuilder(
    column: $table.contentUri,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PlaylistItemsTableAnnotationComposer
    extends Composer<_$OHDatabase, $PlaylistItemsTable> {
  $$PlaylistItemsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get playlistId => $composableBuilder(
    column: $table.playlistId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get contentUri => $composableBuilder(
    column: $table.contentUri,
    builder: (column) => column,
  );

  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  GeneratedColumn<int> get addedAt =>
      $composableBuilder(column: $table.addedAt, builder: (column) => column);
}

class $$PlaylistItemsTableTableManager
    extends
        RootTableManager<
          _$OHDatabase,
          $PlaylistItemsTable,
          PlaylistItem,
          $$PlaylistItemsTableFilterComposer,
          $$PlaylistItemsTableOrderingComposer,
          $$PlaylistItemsTableAnnotationComposer,
          $$PlaylistItemsTableCreateCompanionBuilder,
          $$PlaylistItemsTableUpdateCompanionBuilder,
          (
            PlaylistItem,
            BaseReferences<_$OHDatabase, $PlaylistItemsTable, PlaylistItem>,
          ),
          PlaylistItem,
          PrefetchHooks Function()
        > {
  $$PlaylistItemsTableTableManager(_$OHDatabase db, $PlaylistItemsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PlaylistItemsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PlaylistItemsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PlaylistItemsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> playlistId = const Value.absent(),
                Value<String> contentUri = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<int> addedAt = const Value.absent(),
              }) => PlaylistItemsCompanion(
                id: id,
                playlistId: playlistId,
                contentUri: contentUri,
                position: position,
                addedAt: addedAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int playlistId,
                required String contentUri,
                required int position,
                required int addedAt,
              }) => PlaylistItemsCompanion.insert(
                id: id,
                playlistId: playlistId,
                contentUri: contentUri,
                position: position,
                addedAt: addedAt,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PlaylistItemsTableProcessedTableManager =
    ProcessedTableManager<
      _$OHDatabase,
      $PlaylistItemsTable,
      PlaylistItem,
      $$PlaylistItemsTableFilterComposer,
      $$PlaylistItemsTableOrderingComposer,
      $$PlaylistItemsTableAnnotationComposer,
      $$PlaylistItemsTableCreateCompanionBuilder,
      $$PlaylistItemsTableUpdateCompanionBuilder,
      (
        PlaylistItem,
        BaseReferences<_$OHDatabase, $PlaylistItemsTable, PlaylistItem>,
      ),
      PlaylistItem,
      PrefetchHooks Function()
    >;

class $OHDatabaseManager {
  final _$OHDatabase _db;
  $OHDatabaseManager(this._db);
  $$VideoHistoriesTableTableManager get videoHistories =>
      $$VideoHistoriesTableTableManager(_db, _db.videoHistories);
  $$FolderConfigsTableTableManager get folderConfigs =>
      $$FolderConfigsTableTableManager(_db, _db.folderConfigs);
  $$BluetoothDelaysTableTableManager get bluetoothDelays =>
      $$BluetoothDelaysTableTableManager(_db, _db.bluetoothDelays);
  $$VideoBookmarksTableTableManager get videoBookmarks =>
      $$VideoBookmarksTableTableManager(_db, _db.videoBookmarks);
  $$VaultEntriesTableTableManager get vaultEntries =>
      $$VaultEntriesTableTableManager(_db, _db.vaultEntries);
  $$FavoriteVideosTableTableManager get favoriteVideos =>
      $$FavoriteVideosTableTableManager(_db, _db.favoriteVideos);
  $$PlaylistsTableTableManager get playlists =>
      $$PlaylistsTableTableManager(_db, _db.playlists);
  $$PlaylistItemsTableTableManager get playlistItems =>
      $$PlaylistItemsTableTableManager(_db, _db.playlistItems);
}
