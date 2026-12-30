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
  static const VerificationMeta _mediaTypeMeta = const VerificationMeta(
    'mediaType',
  );
  @override
  late final GeneratedColumn<String> mediaType = GeneratedColumn<String>(
    'media_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('video'),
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
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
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
    mediaType,
    folderName,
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
    if (data.containsKey('media_type')) {
      context.handle(
        _mediaTypeMeta,
        mediaType.isAcceptableOrUnknown(data['media_type']!, _mediaTypeMeta),
      );
    }
    if (data.containsKey('folder_name')) {
      context.handle(
        _folderNameMeta,
        folderName.isAcceptableOrUnknown(data['folder_name']!, _folderNameMeta),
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
      mediaType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}media_type'],
      )!,
      folderName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}folder_name'],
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
  final String mediaType;
  final String folderName;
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
    required this.mediaType,
    required this.folderName,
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
    map['media_type'] = Variable<String>(mediaType);
    map['folder_name'] = Variable<String>(folderName);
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
      mediaType: Value(mediaType),
      folderName: Value(folderName),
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
      mediaType: serializer.fromJson<String>(json['mediaType']),
      folderName: serializer.fromJson<String>(json['folderName']),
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
      'mediaType': serializer.toJson<String>(mediaType),
      'folderName': serializer.toJson<String>(folderName),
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
    String? mediaType,
    String? folderName,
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
    mediaType: mediaType ?? this.mediaType,
    folderName: folderName ?? this.folderName,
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
      mediaType: data.mediaType.present ? data.mediaType.value : this.mediaType,
      folderName: data.folderName.present
          ? data.folderName.value
          : this.folderName,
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
          ..write('isCompleted: $isCompleted, ')
          ..write('mediaType: $mediaType, ')
          ..write('folderName: $folderName')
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
    mediaType,
    folderName,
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
          other.isCompleted == this.isCompleted &&
          other.mediaType == this.mediaType &&
          other.folderName == this.folderName);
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
  final Value<String> mediaType;
  final Value<String> folderName;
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
    this.mediaType = const Value.absent(),
    this.folderName = const Value.absent(),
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
    this.mediaType = const Value.absent(),
    this.folderName = const Value.absent(),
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
    Expression<String>? mediaType,
    Expression<String>? folderName,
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
      if (mediaType != null) 'media_type': mediaType,
      if (folderName != null) 'folder_name': folderName,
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
    Value<String>? mediaType,
    Value<String>? folderName,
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
      mediaType: mediaType ?? this.mediaType,
      folderName: folderName ?? this.folderName,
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
    if (mediaType.present) {
      map['media_type'] = Variable<String>(mediaType.value);
    }
    if (folderName.present) {
      map['folder_name'] = Variable<String>(folderName.value);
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
          ..write('mediaType: $mediaType, ')
          ..write('folderName: $folderName, ')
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
  static const VerificationMeta _mediaTypeMeta = const VerificationMeta(
    'mediaType',
  );
  @override
  late final GeneratedColumn<String> mediaType = GeneratedColumn<String>(
    'media_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('video'),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    createdAt,
    updatedAt,
    mediaType,
  ];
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
    if (data.containsKey('media_type')) {
      context.handle(
        _mediaTypeMeta,
        mediaType.isAcceptableOrUnknown(data['media_type']!, _mediaTypeMeta),
      );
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
      mediaType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}media_type'],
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
  final String mediaType;
  const Playlist({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.updatedAt,
    required this.mediaType,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['name'] = Variable<String>(name);
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    map['media_type'] = Variable<String>(mediaType);
    return map;
  }

  PlaylistsCompanion toCompanion(bool nullToAbsent) {
    return PlaylistsCompanion(
      id: Value(id),
      name: Value(name),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      mediaType: Value(mediaType),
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
      mediaType: serializer.fromJson<String>(json['mediaType']),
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
      'mediaType': serializer.toJson<String>(mediaType),
    };
  }

  Playlist copyWith({
    int? id,
    String? name,
    int? createdAt,
    int? updatedAt,
    String? mediaType,
  }) => Playlist(
    id: id ?? this.id,
    name: name ?? this.name,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    mediaType: mediaType ?? this.mediaType,
  );
  Playlist copyWithCompanion(PlaylistsCompanion data) {
    return Playlist(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      mediaType: data.mediaType.present ? data.mediaType.value : this.mediaType,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Playlist(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('mediaType: $mediaType')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, createdAt, updatedAt, mediaType);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Playlist &&
          other.id == this.id &&
          other.name == this.name &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.mediaType == this.mediaType);
}

class PlaylistsCompanion extends UpdateCompanion<Playlist> {
  final Value<int> id;
  final Value<String> name;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<String> mediaType;
  const PlaylistsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.mediaType = const Value.absent(),
  });
  PlaylistsCompanion.insert({
    this.id = const Value.absent(),
    required String name,
    required int createdAt,
    required int updatedAt,
    this.mediaType = const Value.absent(),
  }) : name = Value(name),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<Playlist> custom({
    Expression<int>? id,
    Expression<String>? name,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<String>? mediaType,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (mediaType != null) 'media_type': mediaType,
    });
  }

  PlaylistsCompanion copyWith({
    Value<int>? id,
    Value<String>? name,
    Value<int>? createdAt,
    Value<int>? updatedAt,
    Value<String>? mediaType,
  }) {
    return PlaylistsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      mediaType: mediaType ?? this.mediaType,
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
    if (mediaType.present) {
      map['media_type'] = Variable<String>(mediaType.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PlaylistsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('mediaType: $mediaType')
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

class $RecycleBinItemsTable extends RecycleBinItems
    with TableInfo<$RecycleBinItemsTable, RecycleBinItem> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RecycleBinItemsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _originalUriMeta = const VerificationMeta(
    'originalUri',
  );
  @override
  late final GeneratedColumn<String> originalUri = GeneratedColumn<String>(
    'original_uri',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _originalPathMeta = const VerificationMeta(
    'originalPath',
  );
  @override
  late final GeneratedColumn<String> originalPath = GeneratedColumn<String>(
    'original_path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _originalParentPathMeta =
      const VerificationMeta('originalParentPath');
  @override
  late final GeneratedColumn<String> originalParentPath =
      GeneratedColumn<String>(
        'original_parent_path',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _originalFolderNameMeta =
      const VerificationMeta('originalFolderName');
  @override
  late final GeneratedColumn<String> originalFolderName =
      GeneratedColumn<String>(
        'original_folder_name',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _displayNameMeta = const VerificationMeta(
    'displayName',
  );
  @override
  late final GeneratedColumn<String> displayName = GeneratedColumn<String>(
    'display_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _itemTypeMeta = const VerificationMeta(
    'itemType',
  );
  @override
  late final GeneratedColumn<String> itemType = GeneratedColumn<String>(
    'item_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _mimeTypeMeta = const VerificationMeta(
    'mimeType',
  );
  @override
  late final GeneratedColumn<String> mimeType = GeneratedColumn<String>(
    'mime_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _sizeBytesMeta = const VerificationMeta(
    'sizeBytes',
  );
  @override
  late final GeneratedColumn<int> sizeBytes = GeneratedColumn<int>(
    'size_bytes',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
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
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _storageVolumeIdMeta = const VerificationMeta(
    'storageVolumeId',
  );
  @override
  late final GeneratedColumn<String> storageVolumeId = GeneratedColumn<String>(
    'storage_volume_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _storageTreeUriMeta = const VerificationMeta(
    'storageTreeUri',
  );
  @override
  late final GeneratedColumn<String> storageTreeUri = GeneratedColumn<String>(
    'storage_tree_uri',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _stagedPathMeta = const VerificationMeta(
    'stagedPath',
  );
  @override
  late final GeneratedColumn<String> stagedPath = GeneratedColumn<String>(
    'staged_path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _childManifestJsonMeta = const VerificationMeta(
    'childManifestJson',
  );
  @override
  late final GeneratedColumn<String> childManifestJson =
      GeneratedColumn<String>(
        'child_manifest_json',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant('[]'),
      );
  static const VerificationMeta _metadataSnapshotJsonMeta =
      const VerificationMeta('metadataSnapshotJson');
  @override
  late final GeneratedColumn<String> metadataSnapshotJson =
      GeneratedColumn<String>(
        'metadata_snapshot_json',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
        defaultValue: const Constant('{}'),
      );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<int> deletedAt = GeneratedColumn<int>(
    'deleted_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _expiresAtMeta = const VerificationMeta(
    'expiresAt',
  );
  @override
  late final GeneratedColumn<int> expiresAt = GeneratedColumn<int>(
    'expires_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _trashModeMeta = const VerificationMeta(
    'trashMode',
  );
  @override
  late final GeneratedColumn<String> trashMode = GeneratedColumn<String>(
    'trash_mode',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('app_staged'),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    originalUri,
    originalPath,
    originalParentPath,
    originalFolderName,
    displayName,
    itemType,
    mimeType,
    sizeBytes,
    durationMs,
    storageVolumeId,
    storageTreeUri,
    stagedPath,
    childManifestJson,
    metadataSnapshotJson,
    deletedAt,
    expiresAt,
    trashMode,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'recycle_bin_items';
  @override
  VerificationContext validateIntegrity(
    Insertable<RecycleBinItem> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('original_uri')) {
      context.handle(
        _originalUriMeta,
        originalUri.isAcceptableOrUnknown(
          data['original_uri']!,
          _originalUriMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_originalUriMeta);
    }
    if (data.containsKey('original_path')) {
      context.handle(
        _originalPathMeta,
        originalPath.isAcceptableOrUnknown(
          data['original_path']!,
          _originalPathMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_originalPathMeta);
    }
    if (data.containsKey('original_parent_path')) {
      context.handle(
        _originalParentPathMeta,
        originalParentPath.isAcceptableOrUnknown(
          data['original_parent_path']!,
          _originalParentPathMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_originalParentPathMeta);
    }
    if (data.containsKey('original_folder_name')) {
      context.handle(
        _originalFolderNameMeta,
        originalFolderName.isAcceptableOrUnknown(
          data['original_folder_name']!,
          _originalFolderNameMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_originalFolderNameMeta);
    }
    if (data.containsKey('display_name')) {
      context.handle(
        _displayNameMeta,
        displayName.isAcceptableOrUnknown(
          data['display_name']!,
          _displayNameMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_displayNameMeta);
    }
    if (data.containsKey('item_type')) {
      context.handle(
        _itemTypeMeta,
        itemType.isAcceptableOrUnknown(data['item_type']!, _itemTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_itemTypeMeta);
    }
    if (data.containsKey('mime_type')) {
      context.handle(
        _mimeTypeMeta,
        mimeType.isAcceptableOrUnknown(data['mime_type']!, _mimeTypeMeta),
      );
    }
    if (data.containsKey('size_bytes')) {
      context.handle(
        _sizeBytesMeta,
        sizeBytes.isAcceptableOrUnknown(data['size_bytes']!, _sizeBytesMeta),
      );
    }
    if (data.containsKey('duration_ms')) {
      context.handle(
        _durationMsMeta,
        durationMs.isAcceptableOrUnknown(data['duration_ms']!, _durationMsMeta),
      );
    }
    if (data.containsKey('storage_volume_id')) {
      context.handle(
        _storageVolumeIdMeta,
        storageVolumeId.isAcceptableOrUnknown(
          data['storage_volume_id']!,
          _storageVolumeIdMeta,
        ),
      );
    }
    if (data.containsKey('storage_tree_uri')) {
      context.handle(
        _storageTreeUriMeta,
        storageTreeUri.isAcceptableOrUnknown(
          data['storage_tree_uri']!,
          _storageTreeUriMeta,
        ),
      );
    }
    if (data.containsKey('staged_path')) {
      context.handle(
        _stagedPathMeta,
        stagedPath.isAcceptableOrUnknown(data['staged_path']!, _stagedPathMeta),
      );
    } else if (isInserting) {
      context.missing(_stagedPathMeta);
    }
    if (data.containsKey('child_manifest_json')) {
      context.handle(
        _childManifestJsonMeta,
        childManifestJson.isAcceptableOrUnknown(
          data['child_manifest_json']!,
          _childManifestJsonMeta,
        ),
      );
    }
    if (data.containsKey('metadata_snapshot_json')) {
      context.handle(
        _metadataSnapshotJsonMeta,
        metadataSnapshotJson.isAcceptableOrUnknown(
          data['metadata_snapshot_json']!,
          _metadataSnapshotJsonMeta,
        ),
      );
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_deletedAtMeta);
    }
    if (data.containsKey('expires_at')) {
      context.handle(
        _expiresAtMeta,
        expiresAt.isAcceptableOrUnknown(data['expires_at']!, _expiresAtMeta),
      );
    } else if (isInserting) {
      context.missing(_expiresAtMeta);
    }
    if (data.containsKey('trash_mode')) {
      context.handle(
        _trashModeMeta,
        trashMode.isAcceptableOrUnknown(data['trash_mode']!, _trashModeMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  RecycleBinItem map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RecycleBinItem(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      originalUri: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}original_uri'],
      )!,
      originalPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}original_path'],
      )!,
      originalParentPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}original_parent_path'],
      )!,
      originalFolderName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}original_folder_name'],
      )!,
      displayName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}display_name'],
      )!,
      itemType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}item_type'],
      )!,
      mimeType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}mime_type'],
      )!,
      sizeBytes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}size_bytes'],
      )!,
      durationMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_ms'],
      )!,
      storageVolumeId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}storage_volume_id'],
      )!,
      storageTreeUri: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}storage_tree_uri'],
      ),
      stagedPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}staged_path'],
      )!,
      childManifestJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}child_manifest_json'],
      )!,
      metadataSnapshotJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}metadata_snapshot_json'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}deleted_at'],
      )!,
      expiresAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}expires_at'],
      )!,
      trashMode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}trash_mode'],
      )!,
    );
  }

  @override
  $RecycleBinItemsTable createAlias(String alias) {
    return $RecycleBinItemsTable(attachedDatabase, alias);
  }
}

class RecycleBinItem extends DataClass implements Insertable<RecycleBinItem> {
  final String id;
  final String originalUri;
  final String originalPath;
  final String originalParentPath;
  final String originalFolderName;
  final String displayName;
  final String itemType;
  final String mimeType;
  final int sizeBytes;
  final int durationMs;
  final String storageVolumeId;
  final String? storageTreeUri;
  final String stagedPath;
  final String childManifestJson;
  final String metadataSnapshotJson;
  final int deletedAt;
  final int expiresAt;
  final String trashMode;
  const RecycleBinItem({
    required this.id,
    required this.originalUri,
    required this.originalPath,
    required this.originalParentPath,
    required this.originalFolderName,
    required this.displayName,
    required this.itemType,
    required this.mimeType,
    required this.sizeBytes,
    required this.durationMs,
    required this.storageVolumeId,
    this.storageTreeUri,
    required this.stagedPath,
    required this.childManifestJson,
    required this.metadataSnapshotJson,
    required this.deletedAt,
    required this.expiresAt,
    required this.trashMode,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['original_uri'] = Variable<String>(originalUri);
    map['original_path'] = Variable<String>(originalPath);
    map['original_parent_path'] = Variable<String>(originalParentPath);
    map['original_folder_name'] = Variable<String>(originalFolderName);
    map['display_name'] = Variable<String>(displayName);
    map['item_type'] = Variable<String>(itemType);
    map['mime_type'] = Variable<String>(mimeType);
    map['size_bytes'] = Variable<int>(sizeBytes);
    map['duration_ms'] = Variable<int>(durationMs);
    map['storage_volume_id'] = Variable<String>(storageVolumeId);
    if (!nullToAbsent || storageTreeUri != null) {
      map['storage_tree_uri'] = Variable<String>(storageTreeUri);
    }
    map['staged_path'] = Variable<String>(stagedPath);
    map['child_manifest_json'] = Variable<String>(childManifestJson);
    map['metadata_snapshot_json'] = Variable<String>(metadataSnapshotJson);
    map['deleted_at'] = Variable<int>(deletedAt);
    map['expires_at'] = Variable<int>(expiresAt);
    map['trash_mode'] = Variable<String>(trashMode);
    return map;
  }

  RecycleBinItemsCompanion toCompanion(bool nullToAbsent) {
    return RecycleBinItemsCompanion(
      id: Value(id),
      originalUri: Value(originalUri),
      originalPath: Value(originalPath),
      originalParentPath: Value(originalParentPath),
      originalFolderName: Value(originalFolderName),
      displayName: Value(displayName),
      itemType: Value(itemType),
      mimeType: Value(mimeType),
      sizeBytes: Value(sizeBytes),
      durationMs: Value(durationMs),
      storageVolumeId: Value(storageVolumeId),
      storageTreeUri: storageTreeUri == null && nullToAbsent
          ? const Value.absent()
          : Value(storageTreeUri),
      stagedPath: Value(stagedPath),
      childManifestJson: Value(childManifestJson),
      metadataSnapshotJson: Value(metadataSnapshotJson),
      deletedAt: Value(deletedAt),
      expiresAt: Value(expiresAt),
      trashMode: Value(trashMode),
    );
  }

  factory RecycleBinItem.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RecycleBinItem(
      id: serializer.fromJson<String>(json['id']),
      originalUri: serializer.fromJson<String>(json['originalUri']),
      originalPath: serializer.fromJson<String>(json['originalPath']),
      originalParentPath: serializer.fromJson<String>(
        json['originalParentPath'],
      ),
      originalFolderName: serializer.fromJson<String>(
        json['originalFolderName'],
      ),
      displayName: serializer.fromJson<String>(json['displayName']),
      itemType: serializer.fromJson<String>(json['itemType']),
      mimeType: serializer.fromJson<String>(json['mimeType']),
      sizeBytes: serializer.fromJson<int>(json['sizeBytes']),
      durationMs: serializer.fromJson<int>(json['durationMs']),
      storageVolumeId: serializer.fromJson<String>(json['storageVolumeId']),
      storageTreeUri: serializer.fromJson<String?>(json['storageTreeUri']),
      stagedPath: serializer.fromJson<String>(json['stagedPath']),
      childManifestJson: serializer.fromJson<String>(json['childManifestJson']),
      metadataSnapshotJson: serializer.fromJson<String>(
        json['metadataSnapshotJson'],
      ),
      deletedAt: serializer.fromJson<int>(json['deletedAt']),
      expiresAt: serializer.fromJson<int>(json['expiresAt']),
      trashMode: serializer.fromJson<String>(json['trashMode']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'originalUri': serializer.toJson<String>(originalUri),
      'originalPath': serializer.toJson<String>(originalPath),
      'originalParentPath': serializer.toJson<String>(originalParentPath),
      'originalFolderName': serializer.toJson<String>(originalFolderName),
      'displayName': serializer.toJson<String>(displayName),
      'itemType': serializer.toJson<String>(itemType),
      'mimeType': serializer.toJson<String>(mimeType),
      'sizeBytes': serializer.toJson<int>(sizeBytes),
      'durationMs': serializer.toJson<int>(durationMs),
      'storageVolumeId': serializer.toJson<String>(storageVolumeId),
      'storageTreeUri': serializer.toJson<String?>(storageTreeUri),
      'stagedPath': serializer.toJson<String>(stagedPath),
      'childManifestJson': serializer.toJson<String>(childManifestJson),
      'metadataSnapshotJson': serializer.toJson<String>(metadataSnapshotJson),
      'deletedAt': serializer.toJson<int>(deletedAt),
      'expiresAt': serializer.toJson<int>(expiresAt),
      'trashMode': serializer.toJson<String>(trashMode),
    };
  }

  RecycleBinItem copyWith({
    String? id,
    String? originalUri,
    String? originalPath,
    String? originalParentPath,
    String? originalFolderName,
    String? displayName,
    String? itemType,
    String? mimeType,
    int? sizeBytes,
    int? durationMs,
    String? storageVolumeId,
    Value<String?> storageTreeUri = const Value.absent(),
    String? stagedPath,
    String? childManifestJson,
    String? metadataSnapshotJson,
    int? deletedAt,
    int? expiresAt,
    String? trashMode,
  }) => RecycleBinItem(
    id: id ?? this.id,
    originalUri: originalUri ?? this.originalUri,
    originalPath: originalPath ?? this.originalPath,
    originalParentPath: originalParentPath ?? this.originalParentPath,
    originalFolderName: originalFolderName ?? this.originalFolderName,
    displayName: displayName ?? this.displayName,
    itemType: itemType ?? this.itemType,
    mimeType: mimeType ?? this.mimeType,
    sizeBytes: sizeBytes ?? this.sizeBytes,
    durationMs: durationMs ?? this.durationMs,
    storageVolumeId: storageVolumeId ?? this.storageVolumeId,
    storageTreeUri: storageTreeUri.present
        ? storageTreeUri.value
        : this.storageTreeUri,
    stagedPath: stagedPath ?? this.stagedPath,
    childManifestJson: childManifestJson ?? this.childManifestJson,
    metadataSnapshotJson: metadataSnapshotJson ?? this.metadataSnapshotJson,
    deletedAt: deletedAt ?? this.deletedAt,
    expiresAt: expiresAt ?? this.expiresAt,
    trashMode: trashMode ?? this.trashMode,
  );
  RecycleBinItem copyWithCompanion(RecycleBinItemsCompanion data) {
    return RecycleBinItem(
      id: data.id.present ? data.id.value : this.id,
      originalUri: data.originalUri.present
          ? data.originalUri.value
          : this.originalUri,
      originalPath: data.originalPath.present
          ? data.originalPath.value
          : this.originalPath,
      originalParentPath: data.originalParentPath.present
          ? data.originalParentPath.value
          : this.originalParentPath,
      originalFolderName: data.originalFolderName.present
          ? data.originalFolderName.value
          : this.originalFolderName,
      displayName: data.displayName.present
          ? data.displayName.value
          : this.displayName,
      itemType: data.itemType.present ? data.itemType.value : this.itemType,
      mimeType: data.mimeType.present ? data.mimeType.value : this.mimeType,
      sizeBytes: data.sizeBytes.present ? data.sizeBytes.value : this.sizeBytes,
      durationMs: data.durationMs.present
          ? data.durationMs.value
          : this.durationMs,
      storageVolumeId: data.storageVolumeId.present
          ? data.storageVolumeId.value
          : this.storageVolumeId,
      storageTreeUri: data.storageTreeUri.present
          ? data.storageTreeUri.value
          : this.storageTreeUri,
      stagedPath: data.stagedPath.present
          ? data.stagedPath.value
          : this.stagedPath,
      childManifestJson: data.childManifestJson.present
          ? data.childManifestJson.value
          : this.childManifestJson,
      metadataSnapshotJson: data.metadataSnapshotJson.present
          ? data.metadataSnapshotJson.value
          : this.metadataSnapshotJson,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      expiresAt: data.expiresAt.present ? data.expiresAt.value : this.expiresAt,
      trashMode: data.trashMode.present ? data.trashMode.value : this.trashMode,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RecycleBinItem(')
          ..write('id: $id, ')
          ..write('originalUri: $originalUri, ')
          ..write('originalPath: $originalPath, ')
          ..write('originalParentPath: $originalParentPath, ')
          ..write('originalFolderName: $originalFolderName, ')
          ..write('displayName: $displayName, ')
          ..write('itemType: $itemType, ')
          ..write('mimeType: $mimeType, ')
          ..write('sizeBytes: $sizeBytes, ')
          ..write('durationMs: $durationMs, ')
          ..write('storageVolumeId: $storageVolumeId, ')
          ..write('storageTreeUri: $storageTreeUri, ')
          ..write('stagedPath: $stagedPath, ')
          ..write('childManifestJson: $childManifestJson, ')
          ..write('metadataSnapshotJson: $metadataSnapshotJson, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('expiresAt: $expiresAt, ')
          ..write('trashMode: $trashMode')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    originalUri,
    originalPath,
    originalParentPath,
    originalFolderName,
    displayName,
    itemType,
    mimeType,
    sizeBytes,
    durationMs,
    storageVolumeId,
    storageTreeUri,
    stagedPath,
    childManifestJson,
    metadataSnapshotJson,
    deletedAt,
    expiresAt,
    trashMode,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RecycleBinItem &&
          other.id == this.id &&
          other.originalUri == this.originalUri &&
          other.originalPath == this.originalPath &&
          other.originalParentPath == this.originalParentPath &&
          other.originalFolderName == this.originalFolderName &&
          other.displayName == this.displayName &&
          other.itemType == this.itemType &&
          other.mimeType == this.mimeType &&
          other.sizeBytes == this.sizeBytes &&
          other.durationMs == this.durationMs &&
          other.storageVolumeId == this.storageVolumeId &&
          other.storageTreeUri == this.storageTreeUri &&
          other.stagedPath == this.stagedPath &&
          other.childManifestJson == this.childManifestJson &&
          other.metadataSnapshotJson == this.metadataSnapshotJson &&
          other.deletedAt == this.deletedAt &&
          other.expiresAt == this.expiresAt &&
          other.trashMode == this.trashMode);
}

class RecycleBinItemsCompanion extends UpdateCompanion<RecycleBinItem> {
  final Value<String> id;
  final Value<String> originalUri;
  final Value<String> originalPath;
  final Value<String> originalParentPath;
  final Value<String> originalFolderName;
  final Value<String> displayName;
  final Value<String> itemType;
  final Value<String> mimeType;
  final Value<int> sizeBytes;
  final Value<int> durationMs;
  final Value<String> storageVolumeId;
  final Value<String?> storageTreeUri;
  final Value<String> stagedPath;
  final Value<String> childManifestJson;
  final Value<String> metadataSnapshotJson;
  final Value<int> deletedAt;
  final Value<int> expiresAt;
  final Value<String> trashMode;
  final Value<int> rowid;
  const RecycleBinItemsCompanion({
    this.id = const Value.absent(),
    this.originalUri = const Value.absent(),
    this.originalPath = const Value.absent(),
    this.originalParentPath = const Value.absent(),
    this.originalFolderName = const Value.absent(),
    this.displayName = const Value.absent(),
    this.itemType = const Value.absent(),
    this.mimeType = const Value.absent(),
    this.sizeBytes = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.storageVolumeId = const Value.absent(),
    this.storageTreeUri = const Value.absent(),
    this.stagedPath = const Value.absent(),
    this.childManifestJson = const Value.absent(),
    this.metadataSnapshotJson = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.expiresAt = const Value.absent(),
    this.trashMode = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RecycleBinItemsCompanion.insert({
    required String id,
    required String originalUri,
    required String originalPath,
    required String originalParentPath,
    required String originalFolderName,
    required String displayName,
    required String itemType,
    this.mimeType = const Value.absent(),
    this.sizeBytes = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.storageVolumeId = const Value.absent(),
    this.storageTreeUri = const Value.absent(),
    required String stagedPath,
    this.childManifestJson = const Value.absent(),
    this.metadataSnapshotJson = const Value.absent(),
    required int deletedAt,
    required int expiresAt,
    this.trashMode = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       originalUri = Value(originalUri),
       originalPath = Value(originalPath),
       originalParentPath = Value(originalParentPath),
       originalFolderName = Value(originalFolderName),
       displayName = Value(displayName),
       itemType = Value(itemType),
       stagedPath = Value(stagedPath),
       deletedAt = Value(deletedAt),
       expiresAt = Value(expiresAt);
  static Insertable<RecycleBinItem> custom({
    Expression<String>? id,
    Expression<String>? originalUri,
    Expression<String>? originalPath,
    Expression<String>? originalParentPath,
    Expression<String>? originalFolderName,
    Expression<String>? displayName,
    Expression<String>? itemType,
    Expression<String>? mimeType,
    Expression<int>? sizeBytes,
    Expression<int>? durationMs,
    Expression<String>? storageVolumeId,
    Expression<String>? storageTreeUri,
    Expression<String>? stagedPath,
    Expression<String>? childManifestJson,
    Expression<String>? metadataSnapshotJson,
    Expression<int>? deletedAt,
    Expression<int>? expiresAt,
    Expression<String>? trashMode,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (originalUri != null) 'original_uri': originalUri,
      if (originalPath != null) 'original_path': originalPath,
      if (originalParentPath != null)
        'original_parent_path': originalParentPath,
      if (originalFolderName != null)
        'original_folder_name': originalFolderName,
      if (displayName != null) 'display_name': displayName,
      if (itemType != null) 'item_type': itemType,
      if (mimeType != null) 'mime_type': mimeType,
      if (sizeBytes != null) 'size_bytes': sizeBytes,
      if (durationMs != null) 'duration_ms': durationMs,
      if (storageVolumeId != null) 'storage_volume_id': storageVolumeId,
      if (storageTreeUri != null) 'storage_tree_uri': storageTreeUri,
      if (stagedPath != null) 'staged_path': stagedPath,
      if (childManifestJson != null) 'child_manifest_json': childManifestJson,
      if (metadataSnapshotJson != null)
        'metadata_snapshot_json': metadataSnapshotJson,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (expiresAt != null) 'expires_at': expiresAt,
      if (trashMode != null) 'trash_mode': trashMode,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RecycleBinItemsCompanion copyWith({
    Value<String>? id,
    Value<String>? originalUri,
    Value<String>? originalPath,
    Value<String>? originalParentPath,
    Value<String>? originalFolderName,
    Value<String>? displayName,
    Value<String>? itemType,
    Value<String>? mimeType,
    Value<int>? sizeBytes,
    Value<int>? durationMs,
    Value<String>? storageVolumeId,
    Value<String?>? storageTreeUri,
    Value<String>? stagedPath,
    Value<String>? childManifestJson,
    Value<String>? metadataSnapshotJson,
    Value<int>? deletedAt,
    Value<int>? expiresAt,
    Value<String>? trashMode,
    Value<int>? rowid,
  }) {
    return RecycleBinItemsCompanion(
      id: id ?? this.id,
      originalUri: originalUri ?? this.originalUri,
      originalPath: originalPath ?? this.originalPath,
      originalParentPath: originalParentPath ?? this.originalParentPath,
      originalFolderName: originalFolderName ?? this.originalFolderName,
      displayName: displayName ?? this.displayName,
      itemType: itemType ?? this.itemType,
      mimeType: mimeType ?? this.mimeType,
      sizeBytes: sizeBytes ?? this.sizeBytes,
      durationMs: durationMs ?? this.durationMs,
      storageVolumeId: storageVolumeId ?? this.storageVolumeId,
      storageTreeUri: storageTreeUri ?? this.storageTreeUri,
      stagedPath: stagedPath ?? this.stagedPath,
      childManifestJson: childManifestJson ?? this.childManifestJson,
      metadataSnapshotJson: metadataSnapshotJson ?? this.metadataSnapshotJson,
      deletedAt: deletedAt ?? this.deletedAt,
      expiresAt: expiresAt ?? this.expiresAt,
      trashMode: trashMode ?? this.trashMode,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (originalUri.present) {
      map['original_uri'] = Variable<String>(originalUri.value);
    }
    if (originalPath.present) {
      map['original_path'] = Variable<String>(originalPath.value);
    }
    if (originalParentPath.present) {
      map['original_parent_path'] = Variable<String>(originalParentPath.value);
    }
    if (originalFolderName.present) {
      map['original_folder_name'] = Variable<String>(originalFolderName.value);
    }
    if (displayName.present) {
      map['display_name'] = Variable<String>(displayName.value);
    }
    if (itemType.present) {
      map['item_type'] = Variable<String>(itemType.value);
    }
    if (mimeType.present) {
      map['mime_type'] = Variable<String>(mimeType.value);
    }
    if (sizeBytes.present) {
      map['size_bytes'] = Variable<int>(sizeBytes.value);
    }
    if (durationMs.present) {
      map['duration_ms'] = Variable<int>(durationMs.value);
    }
    if (storageVolumeId.present) {
      map['storage_volume_id'] = Variable<String>(storageVolumeId.value);
    }
    if (storageTreeUri.present) {
      map['storage_tree_uri'] = Variable<String>(storageTreeUri.value);
    }
    if (stagedPath.present) {
      map['staged_path'] = Variable<String>(stagedPath.value);
    }
    if (childManifestJson.present) {
      map['child_manifest_json'] = Variable<String>(childManifestJson.value);
    }
    if (metadataSnapshotJson.present) {
      map['metadata_snapshot_json'] = Variable<String>(
        metadataSnapshotJson.value,
      );
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<int>(deletedAt.value);
    }
    if (expiresAt.present) {
      map['expires_at'] = Variable<int>(expiresAt.value);
    }
    if (trashMode.present) {
      map['trash_mode'] = Variable<String>(trashMode.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RecycleBinItemsCompanion(')
          ..write('id: $id, ')
          ..write('originalUri: $originalUri, ')
          ..write('originalPath: $originalPath, ')
          ..write('originalParentPath: $originalParentPath, ')
          ..write('originalFolderName: $originalFolderName, ')
          ..write('displayName: $displayName, ')
          ..write('itemType: $itemType, ')
          ..write('mimeType: $mimeType, ')
          ..write('sizeBytes: $sizeBytes, ')
          ..write('durationMs: $durationMs, ')
          ..write('storageVolumeId: $storageVolumeId, ')
          ..write('storageTreeUri: $storageTreeUri, ')
          ..write('stagedPath: $stagedPath, ')
          ..write('childManifestJson: $childManifestJson, ')
          ..write('metadataSnapshotJson: $metadataSnapshotJson, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('expiresAt: $expiresAt, ')
          ..write('trashMode: $trashMode, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ExternalStorageGrantsTable extends ExternalStorageGrants
    with TableInfo<$ExternalStorageGrantsTable, ExternalStorageGrant> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ExternalStorageGrantsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _treeUriMeta = const VerificationMeta(
    'treeUri',
  );
  @override
  late final GeneratedColumn<String> treeUri = GeneratedColumn<String>(
    'tree_uri',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _volumeUuidMeta = const VerificationMeta(
    'volumeUuid',
  );
  @override
  late final GeneratedColumn<String> volumeUuid = GeneratedColumn<String>(
    'volume_uuid',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _displayNameMeta = const VerificationMeta(
    'displayName',
  );
  @override
  late final GeneratedColumn<String> displayName = GeneratedColumn<String>(
    'display_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _storageTypeMeta = const VerificationMeta(
    'storageType',
  );
  @override
  late final GeneratedColumn<String> storageType = GeneratedColumn<String>(
    'storage_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('external'),
  );
  static const VerificationMeta _totalBytesMeta = const VerificationMeta(
    'totalBytes',
  );
  @override
  late final GeneratedColumn<int> totalBytes = GeneratedColumn<int>(
    'total_bytes',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _availableBytesMeta = const VerificationMeta(
    'availableBytes',
  );
  @override
  late final GeneratedColumn<int> availableBytes = GeneratedColumn<int>(
    'available_bytes',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _lastConnectedAtMeta = const VerificationMeta(
    'lastConnectedAt',
  );
  @override
  late final GeneratedColumn<int> lastConnectedAt = GeneratedColumn<int>(
    'last_connected_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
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
    treeUri,
    volumeUuid,
    displayName,
    storageType,
    totalBytes,
    availableBytes,
    lastConnectedAt,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'external_storage_grants';
  @override
  VerificationContext validateIntegrity(
    Insertable<ExternalStorageGrant> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('tree_uri')) {
      context.handle(
        _treeUriMeta,
        treeUri.isAcceptableOrUnknown(data['tree_uri']!, _treeUriMeta),
      );
    } else if (isInserting) {
      context.missing(_treeUriMeta);
    }
    if (data.containsKey('volume_uuid')) {
      context.handle(
        _volumeUuidMeta,
        volumeUuid.isAcceptableOrUnknown(data['volume_uuid']!, _volumeUuidMeta),
      );
    }
    if (data.containsKey('display_name')) {
      context.handle(
        _displayNameMeta,
        displayName.isAcceptableOrUnknown(
          data['display_name']!,
          _displayNameMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_displayNameMeta);
    }
    if (data.containsKey('storage_type')) {
      context.handle(
        _storageTypeMeta,
        storageType.isAcceptableOrUnknown(
          data['storage_type']!,
          _storageTypeMeta,
        ),
      );
    }
    if (data.containsKey('total_bytes')) {
      context.handle(
        _totalBytesMeta,
        totalBytes.isAcceptableOrUnknown(data['total_bytes']!, _totalBytesMeta),
      );
    }
    if (data.containsKey('available_bytes')) {
      context.handle(
        _availableBytesMeta,
        availableBytes.isAcceptableOrUnknown(
          data['available_bytes']!,
          _availableBytesMeta,
        ),
      );
    }
    if (data.containsKey('last_connected_at')) {
      context.handle(
        _lastConnectedAtMeta,
        lastConnectedAt.isAcceptableOrUnknown(
          data['last_connected_at']!,
          _lastConnectedAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_lastConnectedAtMeta);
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
  Set<GeneratedColumn> get $primaryKey => {treeUri};
  @override
  ExternalStorageGrant map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ExternalStorageGrant(
      treeUri: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}tree_uri'],
      )!,
      volumeUuid: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}volume_uuid'],
      )!,
      displayName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}display_name'],
      )!,
      storageType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}storage_type'],
      )!,
      totalBytes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}total_bytes'],
      )!,
      availableBytes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}available_bytes'],
      )!,
      lastConnectedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_connected_at'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $ExternalStorageGrantsTable createAlias(String alias) {
    return $ExternalStorageGrantsTable(attachedDatabase, alias);
  }
}

class ExternalStorageGrant extends DataClass
    implements Insertable<ExternalStorageGrant> {
  final String treeUri;
  final String volumeUuid;
  final String displayName;
  final String storageType;
  final int totalBytes;
  final int availableBytes;
  final int lastConnectedAt;
  final int createdAt;
  const ExternalStorageGrant({
    required this.treeUri,
    required this.volumeUuid,
    required this.displayName,
    required this.storageType,
    required this.totalBytes,
    required this.availableBytes,
    required this.lastConnectedAt,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['tree_uri'] = Variable<String>(treeUri);
    map['volume_uuid'] = Variable<String>(volumeUuid);
    map['display_name'] = Variable<String>(displayName);
    map['storage_type'] = Variable<String>(storageType);
    map['total_bytes'] = Variable<int>(totalBytes);
    map['available_bytes'] = Variable<int>(availableBytes);
    map['last_connected_at'] = Variable<int>(lastConnectedAt);
    map['created_at'] = Variable<int>(createdAt);
    return map;
  }

  ExternalStorageGrantsCompanion toCompanion(bool nullToAbsent) {
    return ExternalStorageGrantsCompanion(
      treeUri: Value(treeUri),
      volumeUuid: Value(volumeUuid),
      displayName: Value(displayName),
      storageType: Value(storageType),
      totalBytes: Value(totalBytes),
      availableBytes: Value(availableBytes),
      lastConnectedAt: Value(lastConnectedAt),
      createdAt: Value(createdAt),
    );
  }

  factory ExternalStorageGrant.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ExternalStorageGrant(
      treeUri: serializer.fromJson<String>(json['treeUri']),
      volumeUuid: serializer.fromJson<String>(json['volumeUuid']),
      displayName: serializer.fromJson<String>(json['displayName']),
      storageType: serializer.fromJson<String>(json['storageType']),
      totalBytes: serializer.fromJson<int>(json['totalBytes']),
      availableBytes: serializer.fromJson<int>(json['availableBytes']),
      lastConnectedAt: serializer.fromJson<int>(json['lastConnectedAt']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'treeUri': serializer.toJson<String>(treeUri),
      'volumeUuid': serializer.toJson<String>(volumeUuid),
      'displayName': serializer.toJson<String>(displayName),
      'storageType': serializer.toJson<String>(storageType),
      'totalBytes': serializer.toJson<int>(totalBytes),
      'availableBytes': serializer.toJson<int>(availableBytes),
      'lastConnectedAt': serializer.toJson<int>(lastConnectedAt),
      'createdAt': serializer.toJson<int>(createdAt),
    };
  }

  ExternalStorageGrant copyWith({
    String? treeUri,
    String? volumeUuid,
    String? displayName,
    String? storageType,
    int? totalBytes,
    int? availableBytes,
    int? lastConnectedAt,
    int? createdAt,
  }) => ExternalStorageGrant(
    treeUri: treeUri ?? this.treeUri,
    volumeUuid: volumeUuid ?? this.volumeUuid,
    displayName: displayName ?? this.displayName,
    storageType: storageType ?? this.storageType,
    totalBytes: totalBytes ?? this.totalBytes,
    availableBytes: availableBytes ?? this.availableBytes,
    lastConnectedAt: lastConnectedAt ?? this.lastConnectedAt,
    createdAt: createdAt ?? this.createdAt,
  );
  ExternalStorageGrant copyWithCompanion(ExternalStorageGrantsCompanion data) {
    return ExternalStorageGrant(
      treeUri: data.treeUri.present ? data.treeUri.value : this.treeUri,
      volumeUuid: data.volumeUuid.present
          ? data.volumeUuid.value
          : this.volumeUuid,
      displayName: data.displayName.present
          ? data.displayName.value
          : this.displayName,
      storageType: data.storageType.present
          ? data.storageType.value
          : this.storageType,
      totalBytes: data.totalBytes.present
          ? data.totalBytes.value
          : this.totalBytes,
      availableBytes: data.availableBytes.present
          ? data.availableBytes.value
          : this.availableBytes,
      lastConnectedAt: data.lastConnectedAt.present
          ? data.lastConnectedAt.value
          : this.lastConnectedAt,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ExternalStorageGrant(')
          ..write('treeUri: $treeUri, ')
          ..write('volumeUuid: $volumeUuid, ')
          ..write('displayName: $displayName, ')
          ..write('storageType: $storageType, ')
          ..write('totalBytes: $totalBytes, ')
          ..write('availableBytes: $availableBytes, ')
          ..write('lastConnectedAt: $lastConnectedAt, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    treeUri,
    volumeUuid,
    displayName,
    storageType,
    totalBytes,
    availableBytes,
    lastConnectedAt,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ExternalStorageGrant &&
          other.treeUri == this.treeUri &&
          other.volumeUuid == this.volumeUuid &&
          other.displayName == this.displayName &&
          other.storageType == this.storageType &&
          other.totalBytes == this.totalBytes &&
          other.availableBytes == this.availableBytes &&
          other.lastConnectedAt == this.lastConnectedAt &&
          other.createdAt == this.createdAt);
}

class ExternalStorageGrantsCompanion
    extends UpdateCompanion<ExternalStorageGrant> {
  final Value<String> treeUri;
  final Value<String> volumeUuid;
  final Value<String> displayName;
  final Value<String> storageType;
  final Value<int> totalBytes;
  final Value<int> availableBytes;
  final Value<int> lastConnectedAt;
  final Value<int> createdAt;
  final Value<int> rowid;
  const ExternalStorageGrantsCompanion({
    this.treeUri = const Value.absent(),
    this.volumeUuid = const Value.absent(),
    this.displayName = const Value.absent(),
    this.storageType = const Value.absent(),
    this.totalBytes = const Value.absent(),
    this.availableBytes = const Value.absent(),
    this.lastConnectedAt = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ExternalStorageGrantsCompanion.insert({
    required String treeUri,
    this.volumeUuid = const Value.absent(),
    required String displayName,
    this.storageType = const Value.absent(),
    this.totalBytes = const Value.absent(),
    this.availableBytes = const Value.absent(),
    required int lastConnectedAt,
    required int createdAt,
    this.rowid = const Value.absent(),
  }) : treeUri = Value(treeUri),
       displayName = Value(displayName),
       lastConnectedAt = Value(lastConnectedAt),
       createdAt = Value(createdAt);
  static Insertable<ExternalStorageGrant> custom({
    Expression<String>? treeUri,
    Expression<String>? volumeUuid,
    Expression<String>? displayName,
    Expression<String>? storageType,
    Expression<int>? totalBytes,
    Expression<int>? availableBytes,
    Expression<int>? lastConnectedAt,
    Expression<int>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (treeUri != null) 'tree_uri': treeUri,
      if (volumeUuid != null) 'volume_uuid': volumeUuid,
      if (displayName != null) 'display_name': displayName,
      if (storageType != null) 'storage_type': storageType,
      if (totalBytes != null) 'total_bytes': totalBytes,
      if (availableBytes != null) 'available_bytes': availableBytes,
      if (lastConnectedAt != null) 'last_connected_at': lastConnectedAt,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ExternalStorageGrantsCompanion copyWith({
    Value<String>? treeUri,
    Value<String>? volumeUuid,
    Value<String>? displayName,
    Value<String>? storageType,
    Value<int>? totalBytes,
    Value<int>? availableBytes,
    Value<int>? lastConnectedAt,
    Value<int>? createdAt,
    Value<int>? rowid,
  }) {
    return ExternalStorageGrantsCompanion(
      treeUri: treeUri ?? this.treeUri,
      volumeUuid: volumeUuid ?? this.volumeUuid,
      displayName: displayName ?? this.displayName,
      storageType: storageType ?? this.storageType,
      totalBytes: totalBytes ?? this.totalBytes,
      availableBytes: availableBytes ?? this.availableBytes,
      lastConnectedAt: lastConnectedAt ?? this.lastConnectedAt,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (treeUri.present) {
      map['tree_uri'] = Variable<String>(treeUri.value);
    }
    if (volumeUuid.present) {
      map['volume_uuid'] = Variable<String>(volumeUuid.value);
    }
    if (displayName.present) {
      map['display_name'] = Variable<String>(displayName.value);
    }
    if (storageType.present) {
      map['storage_type'] = Variable<String>(storageType.value);
    }
    if (totalBytes.present) {
      map['total_bytes'] = Variable<int>(totalBytes.value);
    }
    if (availableBytes.present) {
      map['available_bytes'] = Variable<int>(availableBytes.value);
    }
    if (lastConnectedAt.present) {
      map['last_connected_at'] = Variable<int>(lastConnectedAt.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ExternalStorageGrantsCompanion(')
          ..write('treeUri: $treeUri, ')
          ..write('volumeUuid: $volumeUuid, ')
          ..write('displayName: $displayName, ')
          ..write('storageType: $storageType, ')
          ..write('totalBytes: $totalBytes, ')
          ..write('availableBytes: $availableBytes, ')
          ..write('lastConnectedAt: $lastConnectedAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AudioFolderConfigsTable extends AudioFolderConfigs
    with TableInfo<$AudioFolderConfigsTable, AudioFolderConfig> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AudioFolderConfigsTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _folderPathMeta = const VerificationMeta(
    'folderPath',
  );
  @override
  late final GeneratedColumn<String> folderPath = GeneratedColumn<String>(
    'folder_path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _isIncludedMeta = const VerificationMeta(
    'isIncluded',
  );
  @override
  late final GeneratedColumn<bool> isIncluded = GeneratedColumn<bool>(
    'is_included',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_included" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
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
  static const VerificationMeta _customSpeedMeta = const VerificationMeta(
    'customSpeed',
  );
  @override
  late final GeneratedColumn<double> customSpeed = GeneratedColumn<double>(
    'custom_speed',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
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
  List<GeneratedColumn> get $columns => [
    folderId,
    folderName,
    folderPath,
    isIncluded,
    isExcluded,
    customSpeed,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'audio_folder_configs';
  @override
  VerificationContext validateIntegrity(
    Insertable<AudioFolderConfig> instance, {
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
    if (data.containsKey('folder_path')) {
      context.handle(
        _folderPathMeta,
        folderPath.isAcceptableOrUnknown(data['folder_path']!, _folderPathMeta),
      );
    }
    if (data.containsKey('is_included')) {
      context.handle(
        _isIncludedMeta,
        isIncluded.isAcceptableOrUnknown(data['is_included']!, _isIncludedMeta),
      );
    }
    if (data.containsKey('is_excluded')) {
      context.handle(
        _isExcludedMeta,
        isExcluded.isAcceptableOrUnknown(data['is_excluded']!, _isExcludedMeta),
      );
    }
    if (data.containsKey('custom_speed')) {
      context.handle(
        _customSpeedMeta,
        customSpeed.isAcceptableOrUnknown(
          data['custom_speed']!,
          _customSpeedMeta,
        ),
      );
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
  Set<GeneratedColumn> get $primaryKey => {folderId};
  @override
  AudioFolderConfig map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AudioFolderConfig(
      folderId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}folder_id'],
      )!,
      folderName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}folder_name'],
      )!,
      folderPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}folder_path'],
      )!,
      isIncluded: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_included'],
      )!,
      isExcluded: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_excluded'],
      )!,
      customSpeed: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}custom_speed'],
      ),
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $AudioFolderConfigsTable createAlias(String alias) {
    return $AudioFolderConfigsTable(attachedDatabase, alias);
  }
}

class AudioFolderConfig extends DataClass
    implements Insertable<AudioFolderConfig> {
  final String folderId;
  final String folderName;
  final String folderPath;
  final bool isIncluded;
  final bool isExcluded;
  final double? customSpeed;
  final int updatedAt;
  const AudioFolderConfig({
    required this.folderId,
    required this.folderName,
    required this.folderPath,
    required this.isIncluded,
    required this.isExcluded,
    this.customSpeed,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['folder_id'] = Variable<String>(folderId);
    map['folder_name'] = Variable<String>(folderName);
    map['folder_path'] = Variable<String>(folderPath);
    map['is_included'] = Variable<bool>(isIncluded);
    map['is_excluded'] = Variable<bool>(isExcluded);
    if (!nullToAbsent || customSpeed != null) {
      map['custom_speed'] = Variable<double>(customSpeed);
    }
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  AudioFolderConfigsCompanion toCompanion(bool nullToAbsent) {
    return AudioFolderConfigsCompanion(
      folderId: Value(folderId),
      folderName: Value(folderName),
      folderPath: Value(folderPath),
      isIncluded: Value(isIncluded),
      isExcluded: Value(isExcluded),
      customSpeed: customSpeed == null && nullToAbsent
          ? const Value.absent()
          : Value(customSpeed),
      updatedAt: Value(updatedAt),
    );
  }

  factory AudioFolderConfig.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AudioFolderConfig(
      folderId: serializer.fromJson<String>(json['folderId']),
      folderName: serializer.fromJson<String>(json['folderName']),
      folderPath: serializer.fromJson<String>(json['folderPath']),
      isIncluded: serializer.fromJson<bool>(json['isIncluded']),
      isExcluded: serializer.fromJson<bool>(json['isExcluded']),
      customSpeed: serializer.fromJson<double?>(json['customSpeed']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'folderId': serializer.toJson<String>(folderId),
      'folderName': serializer.toJson<String>(folderName),
      'folderPath': serializer.toJson<String>(folderPath),
      'isIncluded': serializer.toJson<bool>(isIncluded),
      'isExcluded': serializer.toJson<bool>(isExcluded),
      'customSpeed': serializer.toJson<double?>(customSpeed),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  AudioFolderConfig copyWith({
    String? folderId,
    String? folderName,
    String? folderPath,
    bool? isIncluded,
    bool? isExcluded,
    Value<double?> customSpeed = const Value.absent(),
    int? updatedAt,
  }) => AudioFolderConfig(
    folderId: folderId ?? this.folderId,
    folderName: folderName ?? this.folderName,
    folderPath: folderPath ?? this.folderPath,
    isIncluded: isIncluded ?? this.isIncluded,
    isExcluded: isExcluded ?? this.isExcluded,
    customSpeed: customSpeed.present ? customSpeed.value : this.customSpeed,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  AudioFolderConfig copyWithCompanion(AudioFolderConfigsCompanion data) {
    return AudioFolderConfig(
      folderId: data.folderId.present ? data.folderId.value : this.folderId,
      folderName: data.folderName.present
          ? data.folderName.value
          : this.folderName,
      folderPath: data.folderPath.present
          ? data.folderPath.value
          : this.folderPath,
      isIncluded: data.isIncluded.present
          ? data.isIncluded.value
          : this.isIncluded,
      isExcluded: data.isExcluded.present
          ? data.isExcluded.value
          : this.isExcluded,
      customSpeed: data.customSpeed.present
          ? data.customSpeed.value
          : this.customSpeed,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AudioFolderConfig(')
          ..write('folderId: $folderId, ')
          ..write('folderName: $folderName, ')
          ..write('folderPath: $folderPath, ')
          ..write('isIncluded: $isIncluded, ')
          ..write('isExcluded: $isExcluded, ')
          ..write('customSpeed: $customSpeed, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    folderId,
    folderName,
    folderPath,
    isIncluded,
    isExcluded,
    customSpeed,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AudioFolderConfig &&
          other.folderId == this.folderId &&
          other.folderName == this.folderName &&
          other.folderPath == this.folderPath &&
          other.isIncluded == this.isIncluded &&
          other.isExcluded == this.isExcluded &&
          other.customSpeed == this.customSpeed &&
          other.updatedAt == this.updatedAt);
}

class AudioFolderConfigsCompanion extends UpdateCompanion<AudioFolderConfig> {
  final Value<String> folderId;
  final Value<String> folderName;
  final Value<String> folderPath;
  final Value<bool> isIncluded;
  final Value<bool> isExcluded;
  final Value<double?> customSpeed;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const AudioFolderConfigsCompanion({
    this.folderId = const Value.absent(),
    this.folderName = const Value.absent(),
    this.folderPath = const Value.absent(),
    this.isIncluded = const Value.absent(),
    this.isExcluded = const Value.absent(),
    this.customSpeed = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AudioFolderConfigsCompanion.insert({
    required String folderId,
    required String folderName,
    this.folderPath = const Value.absent(),
    this.isIncluded = const Value.absent(),
    this.isExcluded = const Value.absent(),
    this.customSpeed = const Value.absent(),
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : folderId = Value(folderId),
       folderName = Value(folderName),
       updatedAt = Value(updatedAt);
  static Insertable<AudioFolderConfig> custom({
    Expression<String>? folderId,
    Expression<String>? folderName,
    Expression<String>? folderPath,
    Expression<bool>? isIncluded,
    Expression<bool>? isExcluded,
    Expression<double>? customSpeed,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (folderId != null) 'folder_id': folderId,
      if (folderName != null) 'folder_name': folderName,
      if (folderPath != null) 'folder_path': folderPath,
      if (isIncluded != null) 'is_included': isIncluded,
      if (isExcluded != null) 'is_excluded': isExcluded,
      if (customSpeed != null) 'custom_speed': customSpeed,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AudioFolderConfigsCompanion copyWith({
    Value<String>? folderId,
    Value<String>? folderName,
    Value<String>? folderPath,
    Value<bool>? isIncluded,
    Value<bool>? isExcluded,
    Value<double?>? customSpeed,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return AudioFolderConfigsCompanion(
      folderId: folderId ?? this.folderId,
      folderName: folderName ?? this.folderName,
      folderPath: folderPath ?? this.folderPath,
      isIncluded: isIncluded ?? this.isIncluded,
      isExcluded: isExcluded ?? this.isExcluded,
      customSpeed: customSpeed ?? this.customSpeed,
      updatedAt: updatedAt ?? this.updatedAt,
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
    if (folderPath.present) {
      map['folder_path'] = Variable<String>(folderPath.value);
    }
    if (isIncluded.present) {
      map['is_included'] = Variable<bool>(isIncluded.value);
    }
    if (isExcluded.present) {
      map['is_excluded'] = Variable<bool>(isExcluded.value);
    }
    if (customSpeed.present) {
      map['custom_speed'] = Variable<double>(customSpeed.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AudioFolderConfigsCompanion(')
          ..write('folderId: $folderId, ')
          ..write('folderName: $folderName, ')
          ..write('folderPath: $folderPath, ')
          ..write('isIncluded: $isIncluded, ')
          ..write('isExcluded: $isExcluded, ')
          ..write('customSpeed: $customSpeed, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $BackgroundTasksTable extends BackgroundTasks
    with TableInfo<$BackgroundTasksTable, BackgroundTask> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BackgroundTasksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  @override
  late final GeneratedColumn<String> type = GeneratedColumn<String>(
    'type',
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
  static const VerificationMeta _inputUriMeta = const VerificationMeta(
    'inputUri',
  );
  @override
  late final GeneratedColumn<String> inputUri = GeneratedColumn<String>(
    'input_uri',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _progressMeta = const VerificationMeta(
    'progress',
  );
  @override
  late final GeneratedColumn<double> progress = GeneratedColumn<double>(
    'progress',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0.0),
  );
  static const VerificationMeta _bytesProcessedMeta = const VerificationMeta(
    'bytesProcessed',
  );
  @override
  late final GeneratedColumn<int> bytesProcessed = GeneratedColumn<int>(
    'bytes_processed',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _totalBytesMeta = const VerificationMeta(
    'totalBytes',
  );
  @override
  late final GeneratedColumn<int> totalBytes = GeneratedColumn<int>(
    'total_bytes',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _speedBytesPerSecMeta = const VerificationMeta(
    'speedBytesPerSec',
  );
  @override
  late final GeneratedColumn<int> speedBytesPerSec = GeneratedColumn<int>(
    'speed_bytes_per_sec',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _etaMsMeta = const VerificationMeta('etaMs');
  @override
  late final GeneratedColumn<int> etaMs = GeneratedColumn<int>(
    'eta_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _outputPathMeta = const VerificationMeta(
    'outputPath',
  );
  @override
  late final GeneratedColumn<String> outputPath = GeneratedColumn<String>(
    'output_path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _outputUriMeta = const VerificationMeta(
    'outputUri',
  );
  @override
  late final GeneratedColumn<String> outputUri = GeneratedColumn<String>(
    'output_uri',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _errorMessageMeta = const VerificationMeta(
    'errorMessage',
  );
  @override
  late final GeneratedColumn<String> errorMessage = GeneratedColumn<String>(
    'error_message',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _canRetryMeta = const VerificationMeta(
    'canRetry',
  );
  @override
  late final GeneratedColumn<bool> canRetry = GeneratedColumn<bool>(
    'can_retry',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("can_retry" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _canPauseMeta = const VerificationMeta(
    'canPause',
  );
  @override
  late final GeneratedColumn<bool> canPause = GeneratedColumn<bool>(
    'can_pause',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("can_pause" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _metadataJsonMeta = const VerificationMeta(
    'metadataJson',
  );
  @override
  late final GeneratedColumn<String> metadataJson = GeneratedColumn<String>(
    'metadata_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('{}'),
  );
  static const VerificationMeta _startedAtMeta = const VerificationMeta(
    'startedAt',
  );
  @override
  late final GeneratedColumn<int> startedAt = GeneratedColumn<int>(
    'started_at',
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
  List<GeneratedColumn> get $columns => [
    id,
    type,
    title,
    inputUri,
    status,
    progress,
    bytesProcessed,
    totalBytes,
    speedBytesPerSec,
    etaMs,
    outputPath,
    outputUri,
    errorMessage,
    canRetry,
    canPause,
    metadataJson,
    startedAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'background_tasks';
  @override
  VerificationContext validateIntegrity(
    Insertable<BackgroundTask> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('type')) {
      context.handle(
        _typeMeta,
        type.isAcceptableOrUnknown(data['type']!, _typeMeta),
      );
    } else if (isInserting) {
      context.missing(_typeMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('input_uri')) {
      context.handle(
        _inputUriMeta,
        inputUri.isAcceptableOrUnknown(data['input_uri']!, _inputUriMeta),
      );
    } else if (isInserting) {
      context.missing(_inputUriMeta);
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('progress')) {
      context.handle(
        _progressMeta,
        progress.isAcceptableOrUnknown(data['progress']!, _progressMeta),
      );
    }
    if (data.containsKey('bytes_processed')) {
      context.handle(
        _bytesProcessedMeta,
        bytesProcessed.isAcceptableOrUnknown(
          data['bytes_processed']!,
          _bytesProcessedMeta,
        ),
      );
    }
    if (data.containsKey('total_bytes')) {
      context.handle(
        _totalBytesMeta,
        totalBytes.isAcceptableOrUnknown(data['total_bytes']!, _totalBytesMeta),
      );
    }
    if (data.containsKey('speed_bytes_per_sec')) {
      context.handle(
        _speedBytesPerSecMeta,
        speedBytesPerSec.isAcceptableOrUnknown(
          data['speed_bytes_per_sec']!,
          _speedBytesPerSecMeta,
        ),
      );
    }
    if (data.containsKey('eta_ms')) {
      context.handle(
        _etaMsMeta,
        etaMs.isAcceptableOrUnknown(data['eta_ms']!, _etaMsMeta),
      );
    }
    if (data.containsKey('output_path')) {
      context.handle(
        _outputPathMeta,
        outputPath.isAcceptableOrUnknown(data['output_path']!, _outputPathMeta),
      );
    }
    if (data.containsKey('output_uri')) {
      context.handle(
        _outputUriMeta,
        outputUri.isAcceptableOrUnknown(data['output_uri']!, _outputUriMeta),
      );
    }
    if (data.containsKey('error_message')) {
      context.handle(
        _errorMessageMeta,
        errorMessage.isAcceptableOrUnknown(
          data['error_message']!,
          _errorMessageMeta,
        ),
      );
    }
    if (data.containsKey('can_retry')) {
      context.handle(
        _canRetryMeta,
        canRetry.isAcceptableOrUnknown(data['can_retry']!, _canRetryMeta),
      );
    }
    if (data.containsKey('can_pause')) {
      context.handle(
        _canPauseMeta,
        canPause.isAcceptableOrUnknown(data['can_pause']!, _canPauseMeta),
      );
    }
    if (data.containsKey('metadata_json')) {
      context.handle(
        _metadataJsonMeta,
        metadataJson.isAcceptableOrUnknown(
          data['metadata_json']!,
          _metadataJsonMeta,
        ),
      );
    }
    if (data.containsKey('started_at')) {
      context.handle(
        _startedAtMeta,
        startedAt.isAcceptableOrUnknown(data['started_at']!, _startedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_startedAtMeta);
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
  BackgroundTask map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BackgroundTask(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      type: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}type'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      inputUri: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}input_uri'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      progress: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}progress'],
      )!,
      bytesProcessed: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}bytes_processed'],
      )!,
      totalBytes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}total_bytes'],
      )!,
      speedBytesPerSec: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}speed_bytes_per_sec'],
      )!,
      etaMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}eta_ms'],
      )!,
      outputPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}output_path'],
      )!,
      outputUri: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}output_uri'],
      )!,
      errorMessage: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}error_message'],
      ),
      canRetry: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}can_retry'],
      )!,
      canPause: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}can_pause'],
      )!,
      metadataJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}metadata_json'],
      )!,
      startedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}started_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $BackgroundTasksTable createAlias(String alias) {
    return $BackgroundTasksTable(attachedDatabase, alias);
  }
}

class BackgroundTask extends DataClass implements Insertable<BackgroundTask> {
  final String id;
  final String type;
  final String title;
  final String inputUri;
  final String status;
  final double progress;
  final int bytesProcessed;
  final int totalBytes;
  final int speedBytesPerSec;
  final int etaMs;
  final String outputPath;
  final String outputUri;
  final String? errorMessage;
  final bool canRetry;
  final bool canPause;
  final String metadataJson;
  final int startedAt;
  final int updatedAt;
  const BackgroundTask({
    required this.id,
    required this.type,
    required this.title,
    required this.inputUri,
    required this.status,
    required this.progress,
    required this.bytesProcessed,
    required this.totalBytes,
    required this.speedBytesPerSec,
    required this.etaMs,
    required this.outputPath,
    required this.outputUri,
    this.errorMessage,
    required this.canRetry,
    required this.canPause,
    required this.metadataJson,
    required this.startedAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['type'] = Variable<String>(type);
    map['title'] = Variable<String>(title);
    map['input_uri'] = Variable<String>(inputUri);
    map['status'] = Variable<String>(status);
    map['progress'] = Variable<double>(progress);
    map['bytes_processed'] = Variable<int>(bytesProcessed);
    map['total_bytes'] = Variable<int>(totalBytes);
    map['speed_bytes_per_sec'] = Variable<int>(speedBytesPerSec);
    map['eta_ms'] = Variable<int>(etaMs);
    map['output_path'] = Variable<String>(outputPath);
    map['output_uri'] = Variable<String>(outputUri);
    if (!nullToAbsent || errorMessage != null) {
      map['error_message'] = Variable<String>(errorMessage);
    }
    map['can_retry'] = Variable<bool>(canRetry);
    map['can_pause'] = Variable<bool>(canPause);
    map['metadata_json'] = Variable<String>(metadataJson);
    map['started_at'] = Variable<int>(startedAt);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  BackgroundTasksCompanion toCompanion(bool nullToAbsent) {
    return BackgroundTasksCompanion(
      id: Value(id),
      type: Value(type),
      title: Value(title),
      inputUri: Value(inputUri),
      status: Value(status),
      progress: Value(progress),
      bytesProcessed: Value(bytesProcessed),
      totalBytes: Value(totalBytes),
      speedBytesPerSec: Value(speedBytesPerSec),
      etaMs: Value(etaMs),
      outputPath: Value(outputPath),
      outputUri: Value(outputUri),
      errorMessage: errorMessage == null && nullToAbsent
          ? const Value.absent()
          : Value(errorMessage),
      canRetry: Value(canRetry),
      canPause: Value(canPause),
      metadataJson: Value(metadataJson),
      startedAt: Value(startedAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory BackgroundTask.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BackgroundTask(
      id: serializer.fromJson<String>(json['id']),
      type: serializer.fromJson<String>(json['type']),
      title: serializer.fromJson<String>(json['title']),
      inputUri: serializer.fromJson<String>(json['inputUri']),
      status: serializer.fromJson<String>(json['status']),
      progress: serializer.fromJson<double>(json['progress']),
      bytesProcessed: serializer.fromJson<int>(json['bytesProcessed']),
      totalBytes: serializer.fromJson<int>(json['totalBytes']),
      speedBytesPerSec: serializer.fromJson<int>(json['speedBytesPerSec']),
      etaMs: serializer.fromJson<int>(json['etaMs']),
      outputPath: serializer.fromJson<String>(json['outputPath']),
      outputUri: serializer.fromJson<String>(json['outputUri']),
      errorMessage: serializer.fromJson<String?>(json['errorMessage']),
      canRetry: serializer.fromJson<bool>(json['canRetry']),
      canPause: serializer.fromJson<bool>(json['canPause']),
      metadataJson: serializer.fromJson<String>(json['metadataJson']),
      startedAt: serializer.fromJson<int>(json['startedAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'type': serializer.toJson<String>(type),
      'title': serializer.toJson<String>(title),
      'inputUri': serializer.toJson<String>(inputUri),
      'status': serializer.toJson<String>(status),
      'progress': serializer.toJson<double>(progress),
      'bytesProcessed': serializer.toJson<int>(bytesProcessed),
      'totalBytes': serializer.toJson<int>(totalBytes),
      'speedBytesPerSec': serializer.toJson<int>(speedBytesPerSec),
      'etaMs': serializer.toJson<int>(etaMs),
      'outputPath': serializer.toJson<String>(outputPath),
      'outputUri': serializer.toJson<String>(outputUri),
      'errorMessage': serializer.toJson<String?>(errorMessage),
      'canRetry': serializer.toJson<bool>(canRetry),
      'canPause': serializer.toJson<bool>(canPause),
      'metadataJson': serializer.toJson<String>(metadataJson),
      'startedAt': serializer.toJson<int>(startedAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  BackgroundTask copyWith({
    String? id,
    String? type,
    String? title,
    String? inputUri,
    String? status,
    double? progress,
    int? bytesProcessed,
    int? totalBytes,
    int? speedBytesPerSec,
    int? etaMs,
    String? outputPath,
    String? outputUri,
    Value<String?> errorMessage = const Value.absent(),
    bool? canRetry,
    bool? canPause,
    String? metadataJson,
    int? startedAt,
    int? updatedAt,
  }) => BackgroundTask(
    id: id ?? this.id,
    type: type ?? this.type,
    title: title ?? this.title,
    inputUri: inputUri ?? this.inputUri,
    status: status ?? this.status,
    progress: progress ?? this.progress,
    bytesProcessed: bytesProcessed ?? this.bytesProcessed,
    totalBytes: totalBytes ?? this.totalBytes,
    speedBytesPerSec: speedBytesPerSec ?? this.speedBytesPerSec,
    etaMs: etaMs ?? this.etaMs,
    outputPath: outputPath ?? this.outputPath,
    outputUri: outputUri ?? this.outputUri,
    errorMessage: errorMessage.present ? errorMessage.value : this.errorMessage,
    canRetry: canRetry ?? this.canRetry,
    canPause: canPause ?? this.canPause,
    metadataJson: metadataJson ?? this.metadataJson,
    startedAt: startedAt ?? this.startedAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  BackgroundTask copyWithCompanion(BackgroundTasksCompanion data) {
    return BackgroundTask(
      id: data.id.present ? data.id.value : this.id,
      type: data.type.present ? data.type.value : this.type,
      title: data.title.present ? data.title.value : this.title,
      inputUri: data.inputUri.present ? data.inputUri.value : this.inputUri,
      status: data.status.present ? data.status.value : this.status,
      progress: data.progress.present ? data.progress.value : this.progress,
      bytesProcessed: data.bytesProcessed.present
          ? data.bytesProcessed.value
          : this.bytesProcessed,
      totalBytes: data.totalBytes.present
          ? data.totalBytes.value
          : this.totalBytes,
      speedBytesPerSec: data.speedBytesPerSec.present
          ? data.speedBytesPerSec.value
          : this.speedBytesPerSec,
      etaMs: data.etaMs.present ? data.etaMs.value : this.etaMs,
      outputPath: data.outputPath.present
          ? data.outputPath.value
          : this.outputPath,
      outputUri: data.outputUri.present ? data.outputUri.value : this.outputUri,
      errorMessage: data.errorMessage.present
          ? data.errorMessage.value
          : this.errorMessage,
      canRetry: data.canRetry.present ? data.canRetry.value : this.canRetry,
      canPause: data.canPause.present ? data.canPause.value : this.canPause,
      metadataJson: data.metadataJson.present
          ? data.metadataJson.value
          : this.metadataJson,
      startedAt: data.startedAt.present ? data.startedAt.value : this.startedAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BackgroundTask(')
          ..write('id: $id, ')
          ..write('type: $type, ')
          ..write('title: $title, ')
          ..write('inputUri: $inputUri, ')
          ..write('status: $status, ')
          ..write('progress: $progress, ')
          ..write('bytesProcessed: $bytesProcessed, ')
          ..write('totalBytes: $totalBytes, ')
          ..write('speedBytesPerSec: $speedBytesPerSec, ')
          ..write('etaMs: $etaMs, ')
          ..write('outputPath: $outputPath, ')
          ..write('outputUri: $outputUri, ')
          ..write('errorMessage: $errorMessage, ')
          ..write('canRetry: $canRetry, ')
          ..write('canPause: $canPause, ')
          ..write('metadataJson: $metadataJson, ')
          ..write('startedAt: $startedAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    type,
    title,
    inputUri,
    status,
    progress,
    bytesProcessed,
    totalBytes,
    speedBytesPerSec,
    etaMs,
    outputPath,
    outputUri,
    errorMessage,
    canRetry,
    canPause,
    metadataJson,
    startedAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BackgroundTask &&
          other.id == this.id &&
          other.type == this.type &&
          other.title == this.title &&
          other.inputUri == this.inputUri &&
          other.status == this.status &&
          other.progress == this.progress &&
          other.bytesProcessed == this.bytesProcessed &&
          other.totalBytes == this.totalBytes &&
          other.speedBytesPerSec == this.speedBytesPerSec &&
          other.etaMs == this.etaMs &&
          other.outputPath == this.outputPath &&
          other.outputUri == this.outputUri &&
          other.errorMessage == this.errorMessage &&
          other.canRetry == this.canRetry &&
          other.canPause == this.canPause &&
          other.metadataJson == this.metadataJson &&
          other.startedAt == this.startedAt &&
          other.updatedAt == this.updatedAt);
}

class BackgroundTasksCompanion extends UpdateCompanion<BackgroundTask> {
  final Value<String> id;
  final Value<String> type;
  final Value<String> title;
  final Value<String> inputUri;
  final Value<String> status;
  final Value<double> progress;
  final Value<int> bytesProcessed;
  final Value<int> totalBytes;
  final Value<int> speedBytesPerSec;
  final Value<int> etaMs;
  final Value<String> outputPath;
  final Value<String> outputUri;
  final Value<String?> errorMessage;
  final Value<bool> canRetry;
  final Value<bool> canPause;
  final Value<String> metadataJson;
  final Value<int> startedAt;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const BackgroundTasksCompanion({
    this.id = const Value.absent(),
    this.type = const Value.absent(),
    this.title = const Value.absent(),
    this.inputUri = const Value.absent(),
    this.status = const Value.absent(),
    this.progress = const Value.absent(),
    this.bytesProcessed = const Value.absent(),
    this.totalBytes = const Value.absent(),
    this.speedBytesPerSec = const Value.absent(),
    this.etaMs = const Value.absent(),
    this.outputPath = const Value.absent(),
    this.outputUri = const Value.absent(),
    this.errorMessage = const Value.absent(),
    this.canRetry = const Value.absent(),
    this.canPause = const Value.absent(),
    this.metadataJson = const Value.absent(),
    this.startedAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  BackgroundTasksCompanion.insert({
    required String id,
    required String type,
    required String title,
    required String inputUri,
    required String status,
    this.progress = const Value.absent(),
    this.bytesProcessed = const Value.absent(),
    this.totalBytes = const Value.absent(),
    this.speedBytesPerSec = const Value.absent(),
    this.etaMs = const Value.absent(),
    this.outputPath = const Value.absent(),
    this.outputUri = const Value.absent(),
    this.errorMessage = const Value.absent(),
    this.canRetry = const Value.absent(),
    this.canPause = const Value.absent(),
    this.metadataJson = const Value.absent(),
    required int startedAt,
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       type = Value(type),
       title = Value(title),
       inputUri = Value(inputUri),
       status = Value(status),
       startedAt = Value(startedAt),
       updatedAt = Value(updatedAt);
  static Insertable<BackgroundTask> custom({
    Expression<String>? id,
    Expression<String>? type,
    Expression<String>? title,
    Expression<String>? inputUri,
    Expression<String>? status,
    Expression<double>? progress,
    Expression<int>? bytesProcessed,
    Expression<int>? totalBytes,
    Expression<int>? speedBytesPerSec,
    Expression<int>? etaMs,
    Expression<String>? outputPath,
    Expression<String>? outputUri,
    Expression<String>? errorMessage,
    Expression<bool>? canRetry,
    Expression<bool>? canPause,
    Expression<String>? metadataJson,
    Expression<int>? startedAt,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (type != null) 'type': type,
      if (title != null) 'title': title,
      if (inputUri != null) 'input_uri': inputUri,
      if (status != null) 'status': status,
      if (progress != null) 'progress': progress,
      if (bytesProcessed != null) 'bytes_processed': bytesProcessed,
      if (totalBytes != null) 'total_bytes': totalBytes,
      if (speedBytesPerSec != null) 'speed_bytes_per_sec': speedBytesPerSec,
      if (etaMs != null) 'eta_ms': etaMs,
      if (outputPath != null) 'output_path': outputPath,
      if (outputUri != null) 'output_uri': outputUri,
      if (errorMessage != null) 'error_message': errorMessage,
      if (canRetry != null) 'can_retry': canRetry,
      if (canPause != null) 'can_pause': canPause,
      if (metadataJson != null) 'metadata_json': metadataJson,
      if (startedAt != null) 'started_at': startedAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  BackgroundTasksCompanion copyWith({
    Value<String>? id,
    Value<String>? type,
    Value<String>? title,
    Value<String>? inputUri,
    Value<String>? status,
    Value<double>? progress,
    Value<int>? bytesProcessed,
    Value<int>? totalBytes,
    Value<int>? speedBytesPerSec,
    Value<int>? etaMs,
    Value<String>? outputPath,
    Value<String>? outputUri,
    Value<String?>? errorMessage,
    Value<bool>? canRetry,
    Value<bool>? canPause,
    Value<String>? metadataJson,
    Value<int>? startedAt,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return BackgroundTasksCompanion(
      id: id ?? this.id,
      type: type ?? this.type,
      title: title ?? this.title,
      inputUri: inputUri ?? this.inputUri,
      status: status ?? this.status,
      progress: progress ?? this.progress,
      bytesProcessed: bytesProcessed ?? this.bytesProcessed,
      totalBytes: totalBytes ?? this.totalBytes,
      speedBytesPerSec: speedBytesPerSec ?? this.speedBytesPerSec,
      etaMs: etaMs ?? this.etaMs,
      outputPath: outputPath ?? this.outputPath,
      outputUri: outputUri ?? this.outputUri,
      errorMessage: errorMessage ?? this.errorMessage,
      canRetry: canRetry ?? this.canRetry,
      canPause: canPause ?? this.canPause,
      metadataJson: metadataJson ?? this.metadataJson,
      startedAt: startedAt ?? this.startedAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(type.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (inputUri.present) {
      map['input_uri'] = Variable<String>(inputUri.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (progress.present) {
      map['progress'] = Variable<double>(progress.value);
    }
    if (bytesProcessed.present) {
      map['bytes_processed'] = Variable<int>(bytesProcessed.value);
    }
    if (totalBytes.present) {
      map['total_bytes'] = Variable<int>(totalBytes.value);
    }
    if (speedBytesPerSec.present) {
      map['speed_bytes_per_sec'] = Variable<int>(speedBytesPerSec.value);
    }
    if (etaMs.present) {
      map['eta_ms'] = Variable<int>(etaMs.value);
    }
    if (outputPath.present) {
      map['output_path'] = Variable<String>(outputPath.value);
    }
    if (outputUri.present) {
      map['output_uri'] = Variable<String>(outputUri.value);
    }
    if (errorMessage.present) {
      map['error_message'] = Variable<String>(errorMessage.value);
    }
    if (canRetry.present) {
      map['can_retry'] = Variable<bool>(canRetry.value);
    }
    if (canPause.present) {
      map['can_pause'] = Variable<bool>(canPause.value);
    }
    if (metadataJson.present) {
      map['metadata_json'] = Variable<String>(metadataJson.value);
    }
    if (startedAt.present) {
      map['started_at'] = Variable<int>(startedAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BackgroundTasksCompanion(')
          ..write('id: $id, ')
          ..write('type: $type, ')
          ..write('title: $title, ')
          ..write('inputUri: $inputUri, ')
          ..write('status: $status, ')
          ..write('progress: $progress, ')
          ..write('bytesProcessed: $bytesProcessed, ')
          ..write('totalBytes: $totalBytes, ')
          ..write('speedBytesPerSec: $speedBytesPerSec, ')
          ..write('etaMs: $etaMs, ')
          ..write('outputPath: $outputPath, ')
          ..write('outputUri: $outputUri, ')
          ..write('errorMessage: $errorMessage, ')
          ..write('canRetry: $canRetry, ')
          ..write('canPause: $canPause, ')
          ..write('metadataJson: $metadataJson, ')
          ..write('startedAt: $startedAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $MediaTranscriptsTable extends MediaTranscripts
    with TableInfo<$MediaTranscriptsTable, MediaTranscript> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MediaTranscriptsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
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
  static const VerificationMeta _mediaTitleMeta = const VerificationMeta(
    'mediaTitle',
  );
  @override
  late final GeneratedColumn<String> mediaTitle = GeneratedColumn<String>(
    'media_title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _languageModeMeta = const VerificationMeta(
    'languageMode',
  );
  @override
  late final GeneratedColumn<String> languageMode = GeneratedColumn<String>(
    'language_mode',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _modelIdMeta = const VerificationMeta(
    'modelId',
  );
  @override
  late final GeneratedColumn<String> modelId = GeneratedColumn<String>(
    'model_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fullTextMeta = const VerificationMeta(
    'fullText',
  );
  @override
  late final GeneratedColumn<String> fullText = GeneratedColumn<String>(
    'full_text',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _segmentsJsonMeta = const VerificationMeta(
    'segmentsJson',
  );
  @override
  late final GeneratedColumn<String> segmentsJson = GeneratedColumn<String>(
    'segments_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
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
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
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
  List<GeneratedColumn> get $columns => [
    id,
    contentUri,
    mediaTitle,
    languageMode,
    modelId,
    fullText,
    segmentsJson,
    durationMs,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'media_transcripts';
  @override
  VerificationContext validateIntegrity(
    Insertable<MediaTranscript> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('content_uri')) {
      context.handle(
        _contentUriMeta,
        contentUri.isAcceptableOrUnknown(data['content_uri']!, _contentUriMeta),
      );
    } else if (isInserting) {
      context.missing(_contentUriMeta);
    }
    if (data.containsKey('media_title')) {
      context.handle(
        _mediaTitleMeta,
        mediaTitle.isAcceptableOrUnknown(data['media_title']!, _mediaTitleMeta),
      );
    } else if (isInserting) {
      context.missing(_mediaTitleMeta);
    }
    if (data.containsKey('language_mode')) {
      context.handle(
        _languageModeMeta,
        languageMode.isAcceptableOrUnknown(
          data['language_mode']!,
          _languageModeMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_languageModeMeta);
    }
    if (data.containsKey('model_id')) {
      context.handle(
        _modelIdMeta,
        modelId.isAcceptableOrUnknown(data['model_id']!, _modelIdMeta),
      );
    } else if (isInserting) {
      context.missing(_modelIdMeta);
    }
    if (data.containsKey('full_text')) {
      context.handle(
        _fullTextMeta,
        fullText.isAcceptableOrUnknown(data['full_text']!, _fullTextMeta),
      );
    } else if (isInserting) {
      context.missing(_fullTextMeta);
    }
    if (data.containsKey('segments_json')) {
      context.handle(
        _segmentsJsonMeta,
        segmentsJson.isAcceptableOrUnknown(
          data['segments_json']!,
          _segmentsJsonMeta,
        ),
      );
    }
    if (data.containsKey('duration_ms')) {
      context.handle(
        _durationMsMeta,
        durationMs.isAcceptableOrUnknown(data['duration_ms']!, _durationMsMeta),
      );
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
  MediaTranscript map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MediaTranscript(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      contentUri: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}content_uri'],
      )!,
      mediaTitle: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}media_title'],
      )!,
      languageMode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}language_mode'],
      )!,
      modelId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}model_id'],
      )!,
      fullText: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}full_text'],
      )!,
      segmentsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}segments_json'],
      )!,
      durationMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_ms'],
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
  $MediaTranscriptsTable createAlias(String alias) {
    return $MediaTranscriptsTable(attachedDatabase, alias);
  }
}

class MediaTranscript extends DataClass implements Insertable<MediaTranscript> {
  final String id;
  final String contentUri;
  final String mediaTitle;
  final String languageMode;
  final String modelId;
  final String fullText;
  final String segmentsJson;
  final int durationMs;
  final int createdAt;
  final int updatedAt;
  const MediaTranscript({
    required this.id,
    required this.contentUri,
    required this.mediaTitle,
    required this.languageMode,
    required this.modelId,
    required this.fullText,
    required this.segmentsJson,
    required this.durationMs,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['content_uri'] = Variable<String>(contentUri);
    map['media_title'] = Variable<String>(mediaTitle);
    map['language_mode'] = Variable<String>(languageMode);
    map['model_id'] = Variable<String>(modelId);
    map['full_text'] = Variable<String>(fullText);
    map['segments_json'] = Variable<String>(segmentsJson);
    map['duration_ms'] = Variable<int>(durationMs);
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  MediaTranscriptsCompanion toCompanion(bool nullToAbsent) {
    return MediaTranscriptsCompanion(
      id: Value(id),
      contentUri: Value(contentUri),
      mediaTitle: Value(mediaTitle),
      languageMode: Value(languageMode),
      modelId: Value(modelId),
      fullText: Value(fullText),
      segmentsJson: Value(segmentsJson),
      durationMs: Value(durationMs),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory MediaTranscript.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MediaTranscript(
      id: serializer.fromJson<String>(json['id']),
      contentUri: serializer.fromJson<String>(json['contentUri']),
      mediaTitle: serializer.fromJson<String>(json['mediaTitle']),
      languageMode: serializer.fromJson<String>(json['languageMode']),
      modelId: serializer.fromJson<String>(json['modelId']),
      fullText: serializer.fromJson<String>(json['fullText']),
      segmentsJson: serializer.fromJson<String>(json['segmentsJson']),
      durationMs: serializer.fromJson<int>(json['durationMs']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'contentUri': serializer.toJson<String>(contentUri),
      'mediaTitle': serializer.toJson<String>(mediaTitle),
      'languageMode': serializer.toJson<String>(languageMode),
      'modelId': serializer.toJson<String>(modelId),
      'fullText': serializer.toJson<String>(fullText),
      'segmentsJson': serializer.toJson<String>(segmentsJson),
      'durationMs': serializer.toJson<int>(durationMs),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  MediaTranscript copyWith({
    String? id,
    String? contentUri,
    String? mediaTitle,
    String? languageMode,
    String? modelId,
    String? fullText,
    String? segmentsJson,
    int? durationMs,
    int? createdAt,
    int? updatedAt,
  }) => MediaTranscript(
    id: id ?? this.id,
    contentUri: contentUri ?? this.contentUri,
    mediaTitle: mediaTitle ?? this.mediaTitle,
    languageMode: languageMode ?? this.languageMode,
    modelId: modelId ?? this.modelId,
    fullText: fullText ?? this.fullText,
    segmentsJson: segmentsJson ?? this.segmentsJson,
    durationMs: durationMs ?? this.durationMs,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  MediaTranscript copyWithCompanion(MediaTranscriptsCompanion data) {
    return MediaTranscript(
      id: data.id.present ? data.id.value : this.id,
      contentUri: data.contentUri.present
          ? data.contentUri.value
          : this.contentUri,
      mediaTitle: data.mediaTitle.present
          ? data.mediaTitle.value
          : this.mediaTitle,
      languageMode: data.languageMode.present
          ? data.languageMode.value
          : this.languageMode,
      modelId: data.modelId.present ? data.modelId.value : this.modelId,
      fullText: data.fullText.present ? data.fullText.value : this.fullText,
      segmentsJson: data.segmentsJson.present
          ? data.segmentsJson.value
          : this.segmentsJson,
      durationMs: data.durationMs.present
          ? data.durationMs.value
          : this.durationMs,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MediaTranscript(')
          ..write('id: $id, ')
          ..write('contentUri: $contentUri, ')
          ..write('mediaTitle: $mediaTitle, ')
          ..write('languageMode: $languageMode, ')
          ..write('modelId: $modelId, ')
          ..write('fullText: $fullText, ')
          ..write('segmentsJson: $segmentsJson, ')
          ..write('durationMs: $durationMs, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    contentUri,
    mediaTitle,
    languageMode,
    modelId,
    fullText,
    segmentsJson,
    durationMs,
    createdAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MediaTranscript &&
          other.id == this.id &&
          other.contentUri == this.contentUri &&
          other.mediaTitle == this.mediaTitle &&
          other.languageMode == this.languageMode &&
          other.modelId == this.modelId &&
          other.fullText == this.fullText &&
          other.segmentsJson == this.segmentsJson &&
          other.durationMs == this.durationMs &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class MediaTranscriptsCompanion extends UpdateCompanion<MediaTranscript> {
  final Value<String> id;
  final Value<String> contentUri;
  final Value<String> mediaTitle;
  final Value<String> languageMode;
  final Value<String> modelId;
  final Value<String> fullText;
  final Value<String> segmentsJson;
  final Value<int> durationMs;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const MediaTranscriptsCompanion({
    this.id = const Value.absent(),
    this.contentUri = const Value.absent(),
    this.mediaTitle = const Value.absent(),
    this.languageMode = const Value.absent(),
    this.modelId = const Value.absent(),
    this.fullText = const Value.absent(),
    this.segmentsJson = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MediaTranscriptsCompanion.insert({
    required String id,
    required String contentUri,
    required String mediaTitle,
    required String languageMode,
    required String modelId,
    required String fullText,
    this.segmentsJson = const Value.absent(),
    this.durationMs = const Value.absent(),
    required int createdAt,
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       contentUri = Value(contentUri),
       mediaTitle = Value(mediaTitle),
       languageMode = Value(languageMode),
       modelId = Value(modelId),
       fullText = Value(fullText),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<MediaTranscript> custom({
    Expression<String>? id,
    Expression<String>? contentUri,
    Expression<String>? mediaTitle,
    Expression<String>? languageMode,
    Expression<String>? modelId,
    Expression<String>? fullText,
    Expression<String>? segmentsJson,
    Expression<int>? durationMs,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (contentUri != null) 'content_uri': contentUri,
      if (mediaTitle != null) 'media_title': mediaTitle,
      if (languageMode != null) 'language_mode': languageMode,
      if (modelId != null) 'model_id': modelId,
      if (fullText != null) 'full_text': fullText,
      if (segmentsJson != null) 'segments_json': segmentsJson,
      if (durationMs != null) 'duration_ms': durationMs,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MediaTranscriptsCompanion copyWith({
    Value<String>? id,
    Value<String>? contentUri,
    Value<String>? mediaTitle,
    Value<String>? languageMode,
    Value<String>? modelId,
    Value<String>? fullText,
    Value<String>? segmentsJson,
    Value<int>? durationMs,
    Value<int>? createdAt,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return MediaTranscriptsCompanion(
      id: id ?? this.id,
      contentUri: contentUri ?? this.contentUri,
      mediaTitle: mediaTitle ?? this.mediaTitle,
      languageMode: languageMode ?? this.languageMode,
      modelId: modelId ?? this.modelId,
      fullText: fullText ?? this.fullText,
      segmentsJson: segmentsJson ?? this.segmentsJson,
      durationMs: durationMs ?? this.durationMs,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (contentUri.present) {
      map['content_uri'] = Variable<String>(contentUri.value);
    }
    if (mediaTitle.present) {
      map['media_title'] = Variable<String>(mediaTitle.value);
    }
    if (languageMode.present) {
      map['language_mode'] = Variable<String>(languageMode.value);
    }
    if (modelId.present) {
      map['model_id'] = Variable<String>(modelId.value);
    }
    if (fullText.present) {
      map['full_text'] = Variable<String>(fullText.value);
    }
    if (segmentsJson.present) {
      map['segments_json'] = Variable<String>(segmentsJson.value);
    }
    if (durationMs.present) {
      map['duration_ms'] = Variable<int>(durationMs.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MediaTranscriptsCompanion(')
          ..write('id: $id, ')
          ..write('contentUri: $contentUri, ')
          ..write('mediaTitle: $mediaTitle, ')
          ..write('languageMode: $languageMode, ')
          ..write('modelId: $modelId, ')
          ..write('fullText: $fullText, ')
          ..write('segmentsJson: $segmentsJson, ')
          ..write('durationMs: $durationMs, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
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
  late final $RecycleBinItemsTable recycleBinItems = $RecycleBinItemsTable(
    this,
  );
  late final $ExternalStorageGrantsTable externalStorageGrants =
      $ExternalStorageGrantsTable(this);
  late final $AudioFolderConfigsTable audioFolderConfigs =
      $AudioFolderConfigsTable(this);
  late final $BackgroundTasksTable backgroundTasks = $BackgroundTasksTable(
    this,
  );
  late final $MediaTranscriptsTable mediaTranscripts = $MediaTranscriptsTable(
    this,
  );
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
    recycleBinItems,
    externalStorageGrants,
    audioFolderConfigs,
    backgroundTasks,
    mediaTranscripts,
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
      Value<String> mediaType,
      Value<String> folderName,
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
      Value<String> mediaType,
      Value<String> folderName,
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

  ColumnFilters<String> get mediaType => $composableBuilder(
    column: $table.mediaType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get folderName => $composableBuilder(
    column: $table.folderName,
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

  ColumnOrderings<String> get mediaType => $composableBuilder(
    column: $table.mediaType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get folderName => $composableBuilder(
    column: $table.folderName,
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

  GeneratedColumn<String> get mediaType =>
      $composableBuilder(column: $table.mediaType, builder: (column) => column);

  GeneratedColumn<String> get folderName => $composableBuilder(
    column: $table.folderName,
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
                Value<String> mediaType = const Value.absent(),
                Value<String> folderName = const Value.absent(),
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
                mediaType: mediaType,
                folderName: folderName,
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
                Value<String> mediaType = const Value.absent(),
                Value<String> folderName = const Value.absent(),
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
                mediaType: mediaType,
                folderName: folderName,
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
      Value<String> mediaType,
    });
typedef $$PlaylistsTableUpdateCompanionBuilder =
    PlaylistsCompanion Function({
      Value<int> id,
      Value<String> name,
      Value<int> createdAt,
      Value<int> updatedAt,
      Value<String> mediaType,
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

  ColumnFilters<String> get mediaType => $composableBuilder(
    column: $table.mediaType,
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

  ColumnOrderings<String> get mediaType => $composableBuilder(
    column: $table.mediaType,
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

  GeneratedColumn<String> get mediaType =>
      $composableBuilder(column: $table.mediaType, builder: (column) => column);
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
                Value<String> mediaType = const Value.absent(),
              }) => PlaylistsCompanion(
                id: id,
                name: name,
                createdAt: createdAt,
                updatedAt: updatedAt,
                mediaType: mediaType,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String name,
                required int createdAt,
                required int updatedAt,
                Value<String> mediaType = const Value.absent(),
              }) => PlaylistsCompanion.insert(
                id: id,
                name: name,
                createdAt: createdAt,
                updatedAt: updatedAt,
                mediaType: mediaType,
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
typedef $$RecycleBinItemsTableCreateCompanionBuilder =
    RecycleBinItemsCompanion Function({
      required String id,
      required String originalUri,
      required String originalPath,
      required String originalParentPath,
      required String originalFolderName,
      required String displayName,
      required String itemType,
      Value<String> mimeType,
      Value<int> sizeBytes,
      Value<int> durationMs,
      Value<String> storageVolumeId,
      Value<String?> storageTreeUri,
      required String stagedPath,
      Value<String> childManifestJson,
      Value<String> metadataSnapshotJson,
      required int deletedAt,
      required int expiresAt,
      Value<String> trashMode,
      Value<int> rowid,
    });
typedef $$RecycleBinItemsTableUpdateCompanionBuilder =
    RecycleBinItemsCompanion Function({
      Value<String> id,
      Value<String> originalUri,
      Value<String> originalPath,
      Value<String> originalParentPath,
      Value<String> originalFolderName,
      Value<String> displayName,
      Value<String> itemType,
      Value<String> mimeType,
      Value<int> sizeBytes,
      Value<int> durationMs,
      Value<String> storageVolumeId,
      Value<String?> storageTreeUri,
      Value<String> stagedPath,
      Value<String> childManifestJson,
      Value<String> metadataSnapshotJson,
      Value<int> deletedAt,
      Value<int> expiresAt,
      Value<String> trashMode,
      Value<int> rowid,
    });

class $$RecycleBinItemsTableFilterComposer
    extends Composer<_$OHDatabase, $RecycleBinItemsTable> {
  $$RecycleBinItemsTableFilterComposer({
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

  ColumnFilters<String> get originalUri => $composableBuilder(
    column: $table.originalUri,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get originalPath => $composableBuilder(
    column: $table.originalPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get originalParentPath => $composableBuilder(
    column: $table.originalParentPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get originalFolderName => $composableBuilder(
    column: $table.originalFolderName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get displayName => $composableBuilder(
    column: $table.displayName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get itemType => $composableBuilder(
    column: $table.itemType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get mimeType => $composableBuilder(
    column: $table.mimeType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sizeBytes => $composableBuilder(
    column: $table.sizeBytes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get storageVolumeId => $composableBuilder(
    column: $table.storageVolumeId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get storageTreeUri => $composableBuilder(
    column: $table.storageTreeUri,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get stagedPath => $composableBuilder(
    column: $table.stagedPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get childManifestJson => $composableBuilder(
    column: $table.childManifestJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get metadataSnapshotJson => $composableBuilder(
    column: $table.metadataSnapshotJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get expiresAt => $composableBuilder(
    column: $table.expiresAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get trashMode => $composableBuilder(
    column: $table.trashMode,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RecycleBinItemsTableOrderingComposer
    extends Composer<_$OHDatabase, $RecycleBinItemsTable> {
  $$RecycleBinItemsTableOrderingComposer({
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

  ColumnOrderings<String> get originalUri => $composableBuilder(
    column: $table.originalUri,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get originalPath => $composableBuilder(
    column: $table.originalPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get originalParentPath => $composableBuilder(
    column: $table.originalParentPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get originalFolderName => $composableBuilder(
    column: $table.originalFolderName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get displayName => $composableBuilder(
    column: $table.displayName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get itemType => $composableBuilder(
    column: $table.itemType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mimeType => $composableBuilder(
    column: $table.mimeType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sizeBytes => $composableBuilder(
    column: $table.sizeBytes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get storageVolumeId => $composableBuilder(
    column: $table.storageVolumeId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get storageTreeUri => $composableBuilder(
    column: $table.storageTreeUri,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get stagedPath => $composableBuilder(
    column: $table.stagedPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get childManifestJson => $composableBuilder(
    column: $table.childManifestJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get metadataSnapshotJson => $composableBuilder(
    column: $table.metadataSnapshotJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get expiresAt => $composableBuilder(
    column: $table.expiresAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get trashMode => $composableBuilder(
    column: $table.trashMode,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RecycleBinItemsTableAnnotationComposer
    extends Composer<_$OHDatabase, $RecycleBinItemsTable> {
  $$RecycleBinItemsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get originalUri => $composableBuilder(
    column: $table.originalUri,
    builder: (column) => column,
  );

  GeneratedColumn<String> get originalPath => $composableBuilder(
    column: $table.originalPath,
    builder: (column) => column,
  );

  GeneratedColumn<String> get originalParentPath => $composableBuilder(
    column: $table.originalParentPath,
    builder: (column) => column,
  );

  GeneratedColumn<String> get originalFolderName => $composableBuilder(
    column: $table.originalFolderName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get displayName => $composableBuilder(
    column: $table.displayName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get itemType =>
      $composableBuilder(column: $table.itemType, builder: (column) => column);

  GeneratedColumn<String> get mimeType =>
      $composableBuilder(column: $table.mimeType, builder: (column) => column);

  GeneratedColumn<int> get sizeBytes =>
      $composableBuilder(column: $table.sizeBytes, builder: (column) => column);

  GeneratedColumn<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => column,
  );

  GeneratedColumn<String> get storageVolumeId => $composableBuilder(
    column: $table.storageVolumeId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get storageTreeUri => $composableBuilder(
    column: $table.storageTreeUri,
    builder: (column) => column,
  );

  GeneratedColumn<String> get stagedPath => $composableBuilder(
    column: $table.stagedPath,
    builder: (column) => column,
  );

  GeneratedColumn<String> get childManifestJson => $composableBuilder(
    column: $table.childManifestJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get metadataSnapshotJson => $composableBuilder(
    column: $table.metadataSnapshotJson,
    builder: (column) => column,
  );

  GeneratedColumn<int> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<int> get expiresAt =>
      $composableBuilder(column: $table.expiresAt, builder: (column) => column);

  GeneratedColumn<String> get trashMode =>
      $composableBuilder(column: $table.trashMode, builder: (column) => column);
}

class $$RecycleBinItemsTableTableManager
    extends
        RootTableManager<
          _$OHDatabase,
          $RecycleBinItemsTable,
          RecycleBinItem,
          $$RecycleBinItemsTableFilterComposer,
          $$RecycleBinItemsTableOrderingComposer,
          $$RecycleBinItemsTableAnnotationComposer,
          $$RecycleBinItemsTableCreateCompanionBuilder,
          $$RecycleBinItemsTableUpdateCompanionBuilder,
          (
            RecycleBinItem,
            BaseReferences<_$OHDatabase, $RecycleBinItemsTable, RecycleBinItem>,
          ),
          RecycleBinItem,
          PrefetchHooks Function()
        > {
  $$RecycleBinItemsTableTableManager(
    _$OHDatabase db,
    $RecycleBinItemsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RecycleBinItemsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RecycleBinItemsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RecycleBinItemsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> originalUri = const Value.absent(),
                Value<String> originalPath = const Value.absent(),
                Value<String> originalParentPath = const Value.absent(),
                Value<String> originalFolderName = const Value.absent(),
                Value<String> displayName = const Value.absent(),
                Value<String> itemType = const Value.absent(),
                Value<String> mimeType = const Value.absent(),
                Value<int> sizeBytes = const Value.absent(),
                Value<int> durationMs = const Value.absent(),
                Value<String> storageVolumeId = const Value.absent(),
                Value<String?> storageTreeUri = const Value.absent(),
                Value<String> stagedPath = const Value.absent(),
                Value<String> childManifestJson = const Value.absent(),
                Value<String> metadataSnapshotJson = const Value.absent(),
                Value<int> deletedAt = const Value.absent(),
                Value<int> expiresAt = const Value.absent(),
                Value<String> trashMode = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RecycleBinItemsCompanion(
                id: id,
                originalUri: originalUri,
                originalPath: originalPath,
                originalParentPath: originalParentPath,
                originalFolderName: originalFolderName,
                displayName: displayName,
                itemType: itemType,
                mimeType: mimeType,
                sizeBytes: sizeBytes,
                durationMs: durationMs,
                storageVolumeId: storageVolumeId,
                storageTreeUri: storageTreeUri,
                stagedPath: stagedPath,
                childManifestJson: childManifestJson,
                metadataSnapshotJson: metadataSnapshotJson,
                deletedAt: deletedAt,
                expiresAt: expiresAt,
                trashMode: trashMode,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String originalUri,
                required String originalPath,
                required String originalParentPath,
                required String originalFolderName,
                required String displayName,
                required String itemType,
                Value<String> mimeType = const Value.absent(),
                Value<int> sizeBytes = const Value.absent(),
                Value<int> durationMs = const Value.absent(),
                Value<String> storageVolumeId = const Value.absent(),
                Value<String?> storageTreeUri = const Value.absent(),
                required String stagedPath,
                Value<String> childManifestJson = const Value.absent(),
                Value<String> metadataSnapshotJson = const Value.absent(),
                required int deletedAt,
                required int expiresAt,
                Value<String> trashMode = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RecycleBinItemsCompanion.insert(
                id: id,
                originalUri: originalUri,
                originalPath: originalPath,
                originalParentPath: originalParentPath,
                originalFolderName: originalFolderName,
                displayName: displayName,
                itemType: itemType,
                mimeType: mimeType,
                sizeBytes: sizeBytes,
                durationMs: durationMs,
                storageVolumeId: storageVolumeId,
                storageTreeUri: storageTreeUri,
                stagedPath: stagedPath,
                childManifestJson: childManifestJson,
                metadataSnapshotJson: metadataSnapshotJson,
                deletedAt: deletedAt,
                expiresAt: expiresAt,
                trashMode: trashMode,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RecycleBinItemsTableProcessedTableManager =
    ProcessedTableManager<
      _$OHDatabase,
      $RecycleBinItemsTable,
      RecycleBinItem,
      $$RecycleBinItemsTableFilterComposer,
      $$RecycleBinItemsTableOrderingComposer,
      $$RecycleBinItemsTableAnnotationComposer,
      $$RecycleBinItemsTableCreateCompanionBuilder,
      $$RecycleBinItemsTableUpdateCompanionBuilder,
      (
        RecycleBinItem,
        BaseReferences<_$OHDatabase, $RecycleBinItemsTable, RecycleBinItem>,
      ),
      RecycleBinItem,
      PrefetchHooks Function()
    >;
typedef $$ExternalStorageGrantsTableCreateCompanionBuilder =
    ExternalStorageGrantsCompanion Function({
      required String treeUri,
      Value<String> volumeUuid,
      required String displayName,
      Value<String> storageType,
      Value<int> totalBytes,
      Value<int> availableBytes,
      required int lastConnectedAt,
      required int createdAt,
      Value<int> rowid,
    });
typedef $$ExternalStorageGrantsTableUpdateCompanionBuilder =
    ExternalStorageGrantsCompanion Function({
      Value<String> treeUri,
      Value<String> volumeUuid,
      Value<String> displayName,
      Value<String> storageType,
      Value<int> totalBytes,
      Value<int> availableBytes,
      Value<int> lastConnectedAt,
      Value<int> createdAt,
      Value<int> rowid,
    });

class $$ExternalStorageGrantsTableFilterComposer
    extends Composer<_$OHDatabase, $ExternalStorageGrantsTable> {
  $$ExternalStorageGrantsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get treeUri => $composableBuilder(
    column: $table.treeUri,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get volumeUuid => $composableBuilder(
    column: $table.volumeUuid,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get displayName => $composableBuilder(
    column: $table.displayName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get storageType => $composableBuilder(
    column: $table.storageType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get totalBytes => $composableBuilder(
    column: $table.totalBytes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get availableBytes => $composableBuilder(
    column: $table.availableBytes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastConnectedAt => $composableBuilder(
    column: $table.lastConnectedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ExternalStorageGrantsTableOrderingComposer
    extends Composer<_$OHDatabase, $ExternalStorageGrantsTable> {
  $$ExternalStorageGrantsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get treeUri => $composableBuilder(
    column: $table.treeUri,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get volumeUuid => $composableBuilder(
    column: $table.volumeUuid,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get displayName => $composableBuilder(
    column: $table.displayName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get storageType => $composableBuilder(
    column: $table.storageType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get totalBytes => $composableBuilder(
    column: $table.totalBytes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get availableBytes => $composableBuilder(
    column: $table.availableBytes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastConnectedAt => $composableBuilder(
    column: $table.lastConnectedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ExternalStorageGrantsTableAnnotationComposer
    extends Composer<_$OHDatabase, $ExternalStorageGrantsTable> {
  $$ExternalStorageGrantsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get treeUri =>
      $composableBuilder(column: $table.treeUri, builder: (column) => column);

  GeneratedColumn<String> get volumeUuid => $composableBuilder(
    column: $table.volumeUuid,
    builder: (column) => column,
  );

  GeneratedColumn<String> get displayName => $composableBuilder(
    column: $table.displayName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get storageType => $composableBuilder(
    column: $table.storageType,
    builder: (column) => column,
  );

  GeneratedColumn<int> get totalBytes => $composableBuilder(
    column: $table.totalBytes,
    builder: (column) => column,
  );

  GeneratedColumn<int> get availableBytes => $composableBuilder(
    column: $table.availableBytes,
    builder: (column) => column,
  );

  GeneratedColumn<int> get lastConnectedAt => $composableBuilder(
    column: $table.lastConnectedAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$ExternalStorageGrantsTableTableManager
    extends
        RootTableManager<
          _$OHDatabase,
          $ExternalStorageGrantsTable,
          ExternalStorageGrant,
          $$ExternalStorageGrantsTableFilterComposer,
          $$ExternalStorageGrantsTableOrderingComposer,
          $$ExternalStorageGrantsTableAnnotationComposer,
          $$ExternalStorageGrantsTableCreateCompanionBuilder,
          $$ExternalStorageGrantsTableUpdateCompanionBuilder,
          (
            ExternalStorageGrant,
            BaseReferences<
              _$OHDatabase,
              $ExternalStorageGrantsTable,
              ExternalStorageGrant
            >,
          ),
          ExternalStorageGrant,
          PrefetchHooks Function()
        > {
  $$ExternalStorageGrantsTableTableManager(
    _$OHDatabase db,
    $ExternalStorageGrantsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ExternalStorageGrantsTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$ExternalStorageGrantsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$ExternalStorageGrantsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> treeUri = const Value.absent(),
                Value<String> volumeUuid = const Value.absent(),
                Value<String> displayName = const Value.absent(),
                Value<String> storageType = const Value.absent(),
                Value<int> totalBytes = const Value.absent(),
                Value<int> availableBytes = const Value.absent(),
                Value<int> lastConnectedAt = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ExternalStorageGrantsCompanion(
                treeUri: treeUri,
                volumeUuid: volumeUuid,
                displayName: displayName,
                storageType: storageType,
                totalBytes: totalBytes,
                availableBytes: availableBytes,
                lastConnectedAt: lastConnectedAt,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String treeUri,
                Value<String> volumeUuid = const Value.absent(),
                required String displayName,
                Value<String> storageType = const Value.absent(),
                Value<int> totalBytes = const Value.absent(),
                Value<int> availableBytes = const Value.absent(),
                required int lastConnectedAt,
                required int createdAt,
                Value<int> rowid = const Value.absent(),
              }) => ExternalStorageGrantsCompanion.insert(
                treeUri: treeUri,
                volumeUuid: volumeUuid,
                displayName: displayName,
                storageType: storageType,
                totalBytes: totalBytes,
                availableBytes: availableBytes,
                lastConnectedAt: lastConnectedAt,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ExternalStorageGrantsTableProcessedTableManager =
    ProcessedTableManager<
      _$OHDatabase,
      $ExternalStorageGrantsTable,
      ExternalStorageGrant,
      $$ExternalStorageGrantsTableFilterComposer,
      $$ExternalStorageGrantsTableOrderingComposer,
      $$ExternalStorageGrantsTableAnnotationComposer,
      $$ExternalStorageGrantsTableCreateCompanionBuilder,
      $$ExternalStorageGrantsTableUpdateCompanionBuilder,
      (
        ExternalStorageGrant,
        BaseReferences<
          _$OHDatabase,
          $ExternalStorageGrantsTable,
          ExternalStorageGrant
        >,
      ),
      ExternalStorageGrant,
      PrefetchHooks Function()
    >;
typedef $$AudioFolderConfigsTableCreateCompanionBuilder =
    AudioFolderConfigsCompanion Function({
      required String folderId,
      required String folderName,
      Value<String> folderPath,
      Value<bool> isIncluded,
      Value<bool> isExcluded,
      Value<double?> customSpeed,
      required int updatedAt,
      Value<int> rowid,
    });
typedef $$AudioFolderConfigsTableUpdateCompanionBuilder =
    AudioFolderConfigsCompanion Function({
      Value<String> folderId,
      Value<String> folderName,
      Value<String> folderPath,
      Value<bool> isIncluded,
      Value<bool> isExcluded,
      Value<double?> customSpeed,
      Value<int> updatedAt,
      Value<int> rowid,
    });

class $$AudioFolderConfigsTableFilterComposer
    extends Composer<_$OHDatabase, $AudioFolderConfigsTable> {
  $$AudioFolderConfigsTableFilterComposer({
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

  ColumnFilters<String> get folderPath => $composableBuilder(
    column: $table.folderPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isIncluded => $composableBuilder(
    column: $table.isIncluded,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isExcluded => $composableBuilder(
    column: $table.isExcluded,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get customSpeed => $composableBuilder(
    column: $table.customSpeed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AudioFolderConfigsTableOrderingComposer
    extends Composer<_$OHDatabase, $AudioFolderConfigsTable> {
  $$AudioFolderConfigsTableOrderingComposer({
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

  ColumnOrderings<String> get folderPath => $composableBuilder(
    column: $table.folderPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isIncluded => $composableBuilder(
    column: $table.isIncluded,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isExcluded => $composableBuilder(
    column: $table.isExcluded,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get customSpeed => $composableBuilder(
    column: $table.customSpeed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AudioFolderConfigsTableAnnotationComposer
    extends Composer<_$OHDatabase, $AudioFolderConfigsTable> {
  $$AudioFolderConfigsTableAnnotationComposer({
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

  GeneratedColumn<String> get folderPath => $composableBuilder(
    column: $table.folderPath,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isIncluded => $composableBuilder(
    column: $table.isIncluded,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isExcluded => $composableBuilder(
    column: $table.isExcluded,
    builder: (column) => column,
  );

  GeneratedColumn<double> get customSpeed => $composableBuilder(
    column: $table.customSpeed,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$AudioFolderConfigsTableTableManager
    extends
        RootTableManager<
          _$OHDatabase,
          $AudioFolderConfigsTable,
          AudioFolderConfig,
          $$AudioFolderConfigsTableFilterComposer,
          $$AudioFolderConfigsTableOrderingComposer,
          $$AudioFolderConfigsTableAnnotationComposer,
          $$AudioFolderConfigsTableCreateCompanionBuilder,
          $$AudioFolderConfigsTableUpdateCompanionBuilder,
          (
            AudioFolderConfig,
            BaseReferences<
              _$OHDatabase,
              $AudioFolderConfigsTable,
              AudioFolderConfig
            >,
          ),
          AudioFolderConfig,
          PrefetchHooks Function()
        > {
  $$AudioFolderConfigsTableTableManager(
    _$OHDatabase db,
    $AudioFolderConfigsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AudioFolderConfigsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AudioFolderConfigsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AudioFolderConfigsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> folderId = const Value.absent(),
                Value<String> folderName = const Value.absent(),
                Value<String> folderPath = const Value.absent(),
                Value<bool> isIncluded = const Value.absent(),
                Value<bool> isExcluded = const Value.absent(),
                Value<double?> customSpeed = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AudioFolderConfigsCompanion(
                folderId: folderId,
                folderName: folderName,
                folderPath: folderPath,
                isIncluded: isIncluded,
                isExcluded: isExcluded,
                customSpeed: customSpeed,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String folderId,
                required String folderName,
                Value<String> folderPath = const Value.absent(),
                Value<bool> isIncluded = const Value.absent(),
                Value<bool> isExcluded = const Value.absent(),
                Value<double?> customSpeed = const Value.absent(),
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => AudioFolderConfigsCompanion.insert(
                folderId: folderId,
                folderName: folderName,
                folderPath: folderPath,
                isIncluded: isIncluded,
                isExcluded: isExcluded,
                customSpeed: customSpeed,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AudioFolderConfigsTableProcessedTableManager =
    ProcessedTableManager<
      _$OHDatabase,
      $AudioFolderConfigsTable,
      AudioFolderConfig,
      $$AudioFolderConfigsTableFilterComposer,
      $$AudioFolderConfigsTableOrderingComposer,
      $$AudioFolderConfigsTableAnnotationComposer,
      $$AudioFolderConfigsTableCreateCompanionBuilder,
      $$AudioFolderConfigsTableUpdateCompanionBuilder,
      (
        AudioFolderConfig,
        BaseReferences<
          _$OHDatabase,
          $AudioFolderConfigsTable,
          AudioFolderConfig
        >,
      ),
      AudioFolderConfig,
      PrefetchHooks Function()
    >;
typedef $$BackgroundTasksTableCreateCompanionBuilder =
    BackgroundTasksCompanion Function({
      required String id,
      required String type,
      required String title,
      required String inputUri,
      required String status,
      Value<double> progress,
      Value<int> bytesProcessed,
      Value<int> totalBytes,
      Value<int> speedBytesPerSec,
      Value<int> etaMs,
      Value<String> outputPath,
      Value<String> outputUri,
      Value<String?> errorMessage,
      Value<bool> canRetry,
      Value<bool> canPause,
      Value<String> metadataJson,
      required int startedAt,
      required int updatedAt,
      Value<int> rowid,
    });
typedef $$BackgroundTasksTableUpdateCompanionBuilder =
    BackgroundTasksCompanion Function({
      Value<String> id,
      Value<String> type,
      Value<String> title,
      Value<String> inputUri,
      Value<String> status,
      Value<double> progress,
      Value<int> bytesProcessed,
      Value<int> totalBytes,
      Value<int> speedBytesPerSec,
      Value<int> etaMs,
      Value<String> outputPath,
      Value<String> outputUri,
      Value<String?> errorMessage,
      Value<bool> canRetry,
      Value<bool> canPause,
      Value<String> metadataJson,
      Value<int> startedAt,
      Value<int> updatedAt,
      Value<int> rowid,
    });

class $$BackgroundTasksTableFilterComposer
    extends Composer<_$OHDatabase, $BackgroundTasksTable> {
  $$BackgroundTasksTableFilterComposer({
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

  ColumnFilters<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get inputUri => $composableBuilder(
    column: $table.inputUri,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get progress => $composableBuilder(
    column: $table.progress,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get bytesProcessed => $composableBuilder(
    column: $table.bytesProcessed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get totalBytes => $composableBuilder(
    column: $table.totalBytes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get speedBytesPerSec => $composableBuilder(
    column: $table.speedBytesPerSec,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get etaMs => $composableBuilder(
    column: $table.etaMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get outputPath => $composableBuilder(
    column: $table.outputPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get outputUri => $composableBuilder(
    column: $table.outputUri,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get errorMessage => $composableBuilder(
    column: $table.errorMessage,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get canRetry => $composableBuilder(
    column: $table.canRetry,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get canPause => $composableBuilder(
    column: $table.canPause,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get metadataJson => $composableBuilder(
    column: $table.metadataJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$BackgroundTasksTableOrderingComposer
    extends Composer<_$OHDatabase, $BackgroundTasksTable> {
  $$BackgroundTasksTableOrderingComposer({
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

  ColumnOrderings<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get inputUri => $composableBuilder(
    column: $table.inputUri,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get progress => $composableBuilder(
    column: $table.progress,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get bytesProcessed => $composableBuilder(
    column: $table.bytesProcessed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get totalBytes => $composableBuilder(
    column: $table.totalBytes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get speedBytesPerSec => $composableBuilder(
    column: $table.speedBytesPerSec,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get etaMs => $composableBuilder(
    column: $table.etaMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get outputPath => $composableBuilder(
    column: $table.outputPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get outputUri => $composableBuilder(
    column: $table.outputUri,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get errorMessage => $composableBuilder(
    column: $table.errorMessage,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get canRetry => $composableBuilder(
    column: $table.canRetry,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get canPause => $composableBuilder(
    column: $table.canPause,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get metadataJson => $composableBuilder(
    column: $table.metadataJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$BackgroundTasksTableAnnotationComposer
    extends Composer<_$OHDatabase, $BackgroundTasksTable> {
  $$BackgroundTasksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get inputUri =>
      $composableBuilder(column: $table.inputUri, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<double> get progress =>
      $composableBuilder(column: $table.progress, builder: (column) => column);

  GeneratedColumn<int> get bytesProcessed => $composableBuilder(
    column: $table.bytesProcessed,
    builder: (column) => column,
  );

  GeneratedColumn<int> get totalBytes => $composableBuilder(
    column: $table.totalBytes,
    builder: (column) => column,
  );

  GeneratedColumn<int> get speedBytesPerSec => $composableBuilder(
    column: $table.speedBytesPerSec,
    builder: (column) => column,
  );

  GeneratedColumn<int> get etaMs =>
      $composableBuilder(column: $table.etaMs, builder: (column) => column);

  GeneratedColumn<String> get outputPath => $composableBuilder(
    column: $table.outputPath,
    builder: (column) => column,
  );

  GeneratedColumn<String> get outputUri =>
      $composableBuilder(column: $table.outputUri, builder: (column) => column);

  GeneratedColumn<String> get errorMessage => $composableBuilder(
    column: $table.errorMessage,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get canRetry =>
      $composableBuilder(column: $table.canRetry, builder: (column) => column);

  GeneratedColumn<bool> get canPause =>
      $composableBuilder(column: $table.canPause, builder: (column) => column);

  GeneratedColumn<String> get metadataJson => $composableBuilder(
    column: $table.metadataJson,
    builder: (column) => column,
  );

  GeneratedColumn<int> get startedAt =>
      $composableBuilder(column: $table.startedAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$BackgroundTasksTableTableManager
    extends
        RootTableManager<
          _$OHDatabase,
          $BackgroundTasksTable,
          BackgroundTask,
          $$BackgroundTasksTableFilterComposer,
          $$BackgroundTasksTableOrderingComposer,
          $$BackgroundTasksTableAnnotationComposer,
          $$BackgroundTasksTableCreateCompanionBuilder,
          $$BackgroundTasksTableUpdateCompanionBuilder,
          (
            BackgroundTask,
            BaseReferences<_$OHDatabase, $BackgroundTasksTable, BackgroundTask>,
          ),
          BackgroundTask,
          PrefetchHooks Function()
        > {
  $$BackgroundTasksTableTableManager(
    _$OHDatabase db,
    $BackgroundTasksTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BackgroundTasksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BackgroundTasksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BackgroundTasksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> type = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> inputUri = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<double> progress = const Value.absent(),
                Value<int> bytesProcessed = const Value.absent(),
                Value<int> totalBytes = const Value.absent(),
                Value<int> speedBytesPerSec = const Value.absent(),
                Value<int> etaMs = const Value.absent(),
                Value<String> outputPath = const Value.absent(),
                Value<String> outputUri = const Value.absent(),
                Value<String?> errorMessage = const Value.absent(),
                Value<bool> canRetry = const Value.absent(),
                Value<bool> canPause = const Value.absent(),
                Value<String> metadataJson = const Value.absent(),
                Value<int> startedAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BackgroundTasksCompanion(
                id: id,
                type: type,
                title: title,
                inputUri: inputUri,
                status: status,
                progress: progress,
                bytesProcessed: bytesProcessed,
                totalBytes: totalBytes,
                speedBytesPerSec: speedBytesPerSec,
                etaMs: etaMs,
                outputPath: outputPath,
                outputUri: outputUri,
                errorMessage: errorMessage,
                canRetry: canRetry,
                canPause: canPause,
                metadataJson: metadataJson,
                startedAt: startedAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String type,
                required String title,
                required String inputUri,
                required String status,
                Value<double> progress = const Value.absent(),
                Value<int> bytesProcessed = const Value.absent(),
                Value<int> totalBytes = const Value.absent(),
                Value<int> speedBytesPerSec = const Value.absent(),
                Value<int> etaMs = const Value.absent(),
                Value<String> outputPath = const Value.absent(),
                Value<String> outputUri = const Value.absent(),
                Value<String?> errorMessage = const Value.absent(),
                Value<bool> canRetry = const Value.absent(),
                Value<bool> canPause = const Value.absent(),
                Value<String> metadataJson = const Value.absent(),
                required int startedAt,
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => BackgroundTasksCompanion.insert(
                id: id,
                type: type,
                title: title,
                inputUri: inputUri,
                status: status,
                progress: progress,
                bytesProcessed: bytesProcessed,
                totalBytes: totalBytes,
                speedBytesPerSec: speedBytesPerSec,
                etaMs: etaMs,
                outputPath: outputPath,
                outputUri: outputUri,
                errorMessage: errorMessage,
                canRetry: canRetry,
                canPause: canPause,
                metadataJson: metadataJson,
                startedAt: startedAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$BackgroundTasksTableProcessedTableManager =
    ProcessedTableManager<
      _$OHDatabase,
      $BackgroundTasksTable,
      BackgroundTask,
      $$BackgroundTasksTableFilterComposer,
      $$BackgroundTasksTableOrderingComposer,
      $$BackgroundTasksTableAnnotationComposer,
      $$BackgroundTasksTableCreateCompanionBuilder,
      $$BackgroundTasksTableUpdateCompanionBuilder,
      (
        BackgroundTask,
        BaseReferences<_$OHDatabase, $BackgroundTasksTable, BackgroundTask>,
      ),
      BackgroundTask,
      PrefetchHooks Function()
    >;
typedef $$MediaTranscriptsTableCreateCompanionBuilder =
    MediaTranscriptsCompanion Function({
      required String id,
      required String contentUri,
      required String mediaTitle,
      required String languageMode,
      required String modelId,
      required String fullText,
      Value<String> segmentsJson,
      Value<int> durationMs,
      required int createdAt,
      required int updatedAt,
      Value<int> rowid,
    });
typedef $$MediaTranscriptsTableUpdateCompanionBuilder =
    MediaTranscriptsCompanion Function({
      Value<String> id,
      Value<String> contentUri,
      Value<String> mediaTitle,
      Value<String> languageMode,
      Value<String> modelId,
      Value<String> fullText,
      Value<String> segmentsJson,
      Value<int> durationMs,
      Value<int> createdAt,
      Value<int> updatedAt,
      Value<int> rowid,
    });

class $$MediaTranscriptsTableFilterComposer
    extends Composer<_$OHDatabase, $MediaTranscriptsTable> {
  $$MediaTranscriptsTableFilterComposer({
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

  ColumnFilters<String> get contentUri => $composableBuilder(
    column: $table.contentUri,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get mediaTitle => $composableBuilder(
    column: $table.mediaTitle,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get languageMode => $composableBuilder(
    column: $table.languageMode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get modelId => $composableBuilder(
    column: $table.modelId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fullText => $composableBuilder(
    column: $table.fullText,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get segmentsJson => $composableBuilder(
    column: $table.segmentsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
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

class $$MediaTranscriptsTableOrderingComposer
    extends Composer<_$OHDatabase, $MediaTranscriptsTable> {
  $$MediaTranscriptsTableOrderingComposer({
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

  ColumnOrderings<String> get contentUri => $composableBuilder(
    column: $table.contentUri,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mediaTitle => $composableBuilder(
    column: $table.mediaTitle,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get languageMode => $composableBuilder(
    column: $table.languageMode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get modelId => $composableBuilder(
    column: $table.modelId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fullText => $composableBuilder(
    column: $table.fullText,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get segmentsJson => $composableBuilder(
    column: $table.segmentsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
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

class $$MediaTranscriptsTableAnnotationComposer
    extends Composer<_$OHDatabase, $MediaTranscriptsTable> {
  $$MediaTranscriptsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get contentUri => $composableBuilder(
    column: $table.contentUri,
    builder: (column) => column,
  );

  GeneratedColumn<String> get mediaTitle => $composableBuilder(
    column: $table.mediaTitle,
    builder: (column) => column,
  );

  GeneratedColumn<String> get languageMode => $composableBuilder(
    column: $table.languageMode,
    builder: (column) => column,
  );

  GeneratedColumn<String> get modelId =>
      $composableBuilder(column: $table.modelId, builder: (column) => column);

  GeneratedColumn<String> get fullText =>
      $composableBuilder(column: $table.fullText, builder: (column) => column);

  GeneratedColumn<String> get segmentsJson => $composableBuilder(
    column: $table.segmentsJson,
    builder: (column) => column,
  );

  GeneratedColumn<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$MediaTranscriptsTableTableManager
    extends
        RootTableManager<
          _$OHDatabase,
          $MediaTranscriptsTable,
          MediaTranscript,
          $$MediaTranscriptsTableFilterComposer,
          $$MediaTranscriptsTableOrderingComposer,
          $$MediaTranscriptsTableAnnotationComposer,
          $$MediaTranscriptsTableCreateCompanionBuilder,
          $$MediaTranscriptsTableUpdateCompanionBuilder,
          (
            MediaTranscript,
            BaseReferences<
              _$OHDatabase,
              $MediaTranscriptsTable,
              MediaTranscript
            >,
          ),
          MediaTranscript,
          PrefetchHooks Function()
        > {
  $$MediaTranscriptsTableTableManager(
    _$OHDatabase db,
    $MediaTranscriptsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MediaTranscriptsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MediaTranscriptsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MediaTranscriptsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> contentUri = const Value.absent(),
                Value<String> mediaTitle = const Value.absent(),
                Value<String> languageMode = const Value.absent(),
                Value<String> modelId = const Value.absent(),
                Value<String> fullText = const Value.absent(),
                Value<String> segmentsJson = const Value.absent(),
                Value<int> durationMs = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MediaTranscriptsCompanion(
                id: id,
                contentUri: contentUri,
                mediaTitle: mediaTitle,
                languageMode: languageMode,
                modelId: modelId,
                fullText: fullText,
                segmentsJson: segmentsJson,
                durationMs: durationMs,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String contentUri,
                required String mediaTitle,
                required String languageMode,
                required String modelId,
                required String fullText,
                Value<String> segmentsJson = const Value.absent(),
                Value<int> durationMs = const Value.absent(),
                required int createdAt,
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => MediaTranscriptsCompanion.insert(
                id: id,
                contentUri: contentUri,
                mediaTitle: mediaTitle,
                languageMode: languageMode,
                modelId: modelId,
                fullText: fullText,
                segmentsJson: segmentsJson,
                durationMs: durationMs,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$MediaTranscriptsTableProcessedTableManager =
    ProcessedTableManager<
      _$OHDatabase,
      $MediaTranscriptsTable,
      MediaTranscript,
      $$MediaTranscriptsTableFilterComposer,
      $$MediaTranscriptsTableOrderingComposer,
      $$MediaTranscriptsTableAnnotationComposer,
      $$MediaTranscriptsTableCreateCompanionBuilder,
      $$MediaTranscriptsTableUpdateCompanionBuilder,
      (
        MediaTranscript,
        BaseReferences<_$OHDatabase, $MediaTranscriptsTable, MediaTranscript>,
      ),
      MediaTranscript,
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
  $$RecycleBinItemsTableTableManager get recycleBinItems =>
      $$RecycleBinItemsTableTableManager(_db, _db.recycleBinItems);
  $$ExternalStorageGrantsTableTableManager get externalStorageGrants =>
      $$ExternalStorageGrantsTableTableManager(_db, _db.externalStorageGrants);
  $$AudioFolderConfigsTableTableManager get audioFolderConfigs =>
      $$AudioFolderConfigsTableTableManager(_db, _db.audioFolderConfigs);
  $$BackgroundTasksTableTableManager get backgroundTasks =>
      $$BackgroundTasksTableTableManager(_db, _db.backgroundTasks);
  $$MediaTranscriptsTableTableManager get mediaTranscripts =>
      $$MediaTranscriptsTableTableManager(_db, _db.mediaTranscripts);
}
