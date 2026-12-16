// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'database.dart';

// ignore_for_file: type=lint
class $HalaqohTable extends Halaqoh with TableInfo<$HalaqohTable, HalaqohData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $HalaqohTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _namaMeta = const VerificationMeta('nama');
  @override
  late final GeneratedColumn<String> nama = GeneratedColumn<String>(
    'nama',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _pondokMeta = const VerificationMeta('pondok');
  @override
  late final GeneratedColumn<String> pondok = GeneratedColumn<String>(
    'pondok',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _dibuatOlehPencatatIdMeta =
      const VerificationMeta('dibuatOlehPencatatId');
  @override
  late final GeneratedColumn<String> dibuatOlehPencatatId =
      GeneratedColumn<String>(
        'dibuat_oleh_pencatat_id',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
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
  static const VerificationMeta _isArchivedMeta = const VerificationMeta(
    'isArchived',
  );
  @override
  late final GeneratedColumn<bool> isArchived = GeneratedColumn<bool>(
    'is_archived',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_archived" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _isDeletedMeta = const VerificationMeta(
    'isDeleted',
  );
  @override
  late final GeneratedColumn<bool> isDeleted = GeneratedColumn<bool>(
    'is_deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<int> deletedAt = GeneratedColumn<int>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    nama,
    pondok,
    dibuatOlehPencatatId,
    createdAt,
    updatedAt,
    isArchived,
    isDeleted,
    deletedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'halaqoh';
  @override
  VerificationContext validateIntegrity(
    Insertable<HalaqohData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('nama')) {
      context.handle(
        _namaMeta,
        nama.isAcceptableOrUnknown(data['nama']!, _namaMeta),
      );
    } else if (isInserting) {
      context.missing(_namaMeta);
    }
    if (data.containsKey('pondok')) {
      context.handle(
        _pondokMeta,
        pondok.isAcceptableOrUnknown(data['pondok']!, _pondokMeta),
      );
    }
    if (data.containsKey('dibuat_oleh_pencatat_id')) {
      context.handle(
        _dibuatOlehPencatatIdMeta,
        dibuatOlehPencatatId.isAcceptableOrUnknown(
          data['dibuat_oleh_pencatat_id']!,
          _dibuatOlehPencatatIdMeta,
        ),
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
    if (data.containsKey('is_archived')) {
      context.handle(
        _isArchivedMeta,
        isArchived.isAcceptableOrUnknown(data['is_archived']!, _isArchivedMeta),
      );
    }
    if (data.containsKey('is_deleted')) {
      context.handle(
        _isDeletedMeta,
        isDeleted.isAcceptableOrUnknown(data['is_deleted']!, _isDeletedMeta),
      );
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  HalaqohData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return HalaqohData(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      nama: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}nama'],
      )!,
      pondok: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}pondok'],
      ),
      dibuatOlehPencatatId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}dibuat_oleh_pencatat_id'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
      isArchived: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_archived'],
      )!,
      isDeleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_deleted'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}deleted_at'],
      ),
    );
  }

  @override
  $HalaqohTable createAlias(String alias) {
    return $HalaqohTable(attachedDatabase, alias);
  }
}

class HalaqohData extends DataClass implements Insertable<HalaqohData> {
  final String id;
  final String nama;

  /// Nama pondok (opsional), untuk konteks di kartu share
  final String? pondok;

  /// FK ke pencatat.id — siapa pemilik/pembuat halaqoh ini.
  /// Nullable di level tabel karena pencatat baru dibuat setelah halaqoh
  /// (lihat urutan insert di HalaqohRepository); FK sebenarnya divalidasi
  /// di layer repository, bukan lewat .references() di sini, untuk
  /// menghindari circular reference dengan tabel Pencatat.
  final String? dibuatOlehPencatatId;

  /// Unix timestamp
  final int createdAt;

  /// Unix timestamp
  final int updatedAt;

  /// Untuk arsipkan halaqoh lama tanpa hapus data
  final bool isArchived;

  /// v7 -> v8: soft-delete (fitur "Sampah"). Beda dari [isArchived] —
  /// isArchived untuk halaqoh yang memang tidak aktif lagi tapi tetap
  /// mau ditampilkan permanen di tab "Terarsip"; isDeleted untuk
  /// halaqoh yang dihapus user dan menunggu di "Sampah" sebelum
  /// auto-purge (lihat [deletedAt]). Baris dengan isDeleted=true harus
  /// selalu di-exclude dari query aktif MAUPUN arsip — Sampah adalah
  /// state ketiga, bukan bagian dari isArchived.
  final bool isDeleted;

  /// Unix timestamp saat masuk Sampah — null berarti tidak sedang
  /// dihapus. Dipakai untuk hitung mundur 30 hari masa tenggang
  /// sebelum auto-purge (hapus permanen sungguhan lewat CASCADE).
  final int? deletedAt;
  const HalaqohData({
    required this.id,
    required this.nama,
    this.pondok,
    this.dibuatOlehPencatatId,
    required this.createdAt,
    required this.updatedAt,
    required this.isArchived,
    required this.isDeleted,
    this.deletedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['nama'] = Variable<String>(nama);
    if (!nullToAbsent || pondok != null) {
      map['pondok'] = Variable<String>(pondok);
    }
    if (!nullToAbsent || dibuatOlehPencatatId != null) {
      map['dibuat_oleh_pencatat_id'] = Variable<String>(dibuatOlehPencatatId);
    }
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    map['is_archived'] = Variable<bool>(isArchived);
    map['is_deleted'] = Variable<bool>(isDeleted);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<int>(deletedAt);
    }
    return map;
  }

  HalaqohCompanion toCompanion(bool nullToAbsent) {
    return HalaqohCompanion(
      id: Value(id),
      nama: Value(nama),
      pondok: pondok == null && nullToAbsent
          ? const Value.absent()
          : Value(pondok),
      dibuatOlehPencatatId: dibuatOlehPencatatId == null && nullToAbsent
          ? const Value.absent()
          : Value(dibuatOlehPencatatId),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      isArchived: Value(isArchived),
      isDeleted: Value(isDeleted),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
    );
  }

  factory HalaqohData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return HalaqohData(
      id: serializer.fromJson<String>(json['id']),
      nama: serializer.fromJson<String>(json['nama']),
      pondok: serializer.fromJson<String?>(json['pondok']),
      dibuatOlehPencatatId: serializer.fromJson<String?>(
        json['dibuatOlehPencatatId'],
      ),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
      isArchived: serializer.fromJson<bool>(json['isArchived']),
      isDeleted: serializer.fromJson<bool>(json['isDeleted']),
      deletedAt: serializer.fromJson<int?>(json['deletedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'nama': serializer.toJson<String>(nama),
      'pondok': serializer.toJson<String?>(pondok),
      'dibuatOlehPencatatId': serializer.toJson<String?>(dibuatOlehPencatatId),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
      'isArchived': serializer.toJson<bool>(isArchived),
      'isDeleted': serializer.toJson<bool>(isDeleted),
      'deletedAt': serializer.toJson<int?>(deletedAt),
    };
  }

  HalaqohData copyWith({
    String? id,
    String? nama,
    Value<String?> pondok = const Value.absent(),
    Value<String?> dibuatOlehPencatatId = const Value.absent(),
    int? createdAt,
    int? updatedAt,
    bool? isArchived,
    bool? isDeleted,
    Value<int?> deletedAt = const Value.absent(),
  }) => HalaqohData(
    id: id ?? this.id,
    nama: nama ?? this.nama,
    pondok: pondok.present ? pondok.value : this.pondok,
    dibuatOlehPencatatId: dibuatOlehPencatatId.present
        ? dibuatOlehPencatatId.value
        : this.dibuatOlehPencatatId,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    isArchived: isArchived ?? this.isArchived,
    isDeleted: isDeleted ?? this.isDeleted,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
  );
  HalaqohData copyWithCompanion(HalaqohCompanion data) {
    return HalaqohData(
      id: data.id.present ? data.id.value : this.id,
      nama: data.nama.present ? data.nama.value : this.nama,
      pondok: data.pondok.present ? data.pondok.value : this.pondok,
      dibuatOlehPencatatId: data.dibuatOlehPencatatId.present
          ? data.dibuatOlehPencatatId.value
          : this.dibuatOlehPencatatId,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      isArchived: data.isArchived.present
          ? data.isArchived.value
          : this.isArchived,
      isDeleted: data.isDeleted.present ? data.isDeleted.value : this.isDeleted,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('HalaqohData(')
          ..write('id: $id, ')
          ..write('nama: $nama, ')
          ..write('pondok: $pondok, ')
          ..write('dibuatOlehPencatatId: $dibuatOlehPencatatId, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('isArchived: $isArchived, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('deletedAt: $deletedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    nama,
    pondok,
    dibuatOlehPencatatId,
    createdAt,
    updatedAt,
    isArchived,
    isDeleted,
    deletedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is HalaqohData &&
          other.id == this.id &&
          other.nama == this.nama &&
          other.pondok == this.pondok &&
          other.dibuatOlehPencatatId == this.dibuatOlehPencatatId &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.isArchived == this.isArchived &&
          other.isDeleted == this.isDeleted &&
          other.deletedAt == this.deletedAt);
}

class HalaqohCompanion extends UpdateCompanion<HalaqohData> {
  final Value<String> id;
  final Value<String> nama;
  final Value<String?> pondok;
  final Value<String?> dibuatOlehPencatatId;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<bool> isArchived;
  final Value<bool> isDeleted;
  final Value<int?> deletedAt;
  final Value<int> rowid;
  const HalaqohCompanion({
    this.id = const Value.absent(),
    this.nama = const Value.absent(),
    this.pondok = const Value.absent(),
    this.dibuatOlehPencatatId = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.isArchived = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  HalaqohCompanion.insert({
    required String id,
    required String nama,
    this.pondok = const Value.absent(),
    this.dibuatOlehPencatatId = const Value.absent(),
    required int createdAt,
    required int updatedAt,
    this.isArchived = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       nama = Value(nama),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<HalaqohData> custom({
    Expression<String>? id,
    Expression<String>? nama,
    Expression<String>? pondok,
    Expression<String>? dibuatOlehPencatatId,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<bool>? isArchived,
    Expression<bool>? isDeleted,
    Expression<int>? deletedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (nama != null) 'nama': nama,
      if (pondok != null) 'pondok': pondok,
      if (dibuatOlehPencatatId != null)
        'dibuat_oleh_pencatat_id': dibuatOlehPencatatId,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (isArchived != null) 'is_archived': isArchived,
      if (isDeleted != null) 'is_deleted': isDeleted,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  HalaqohCompanion copyWith({
    Value<String>? id,
    Value<String>? nama,
    Value<String?>? pondok,
    Value<String?>? dibuatOlehPencatatId,
    Value<int>? createdAt,
    Value<int>? updatedAt,
    Value<bool>? isArchived,
    Value<bool>? isDeleted,
    Value<int?>? deletedAt,
    Value<int>? rowid,
  }) {
    return HalaqohCompanion(
      id: id ?? this.id,
      nama: nama ?? this.nama,
      pondok: pondok ?? this.pondok,
      dibuatOlehPencatatId: dibuatOlehPencatatId ?? this.dibuatOlehPencatatId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isArchived: isArchived ?? this.isArchived,
      isDeleted: isDeleted ?? this.isDeleted,
      deletedAt: deletedAt ?? this.deletedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (nama.present) {
      map['nama'] = Variable<String>(nama.value);
    }
    if (pondok.present) {
      map['pondok'] = Variable<String>(pondok.value);
    }
    if (dibuatOlehPencatatId.present) {
      map['dibuat_oleh_pencatat_id'] = Variable<String>(
        dibuatOlehPencatatId.value,
      );
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (isArchived.present) {
      map['is_archived'] = Variable<bool>(isArchived.value);
    }
    if (isDeleted.present) {
      map['is_deleted'] = Variable<bool>(isDeleted.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<int>(deletedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('HalaqohCompanion(')
          ..write('id: $id, ')
          ..write('nama: $nama, ')
          ..write('pondok: $pondok, ')
          ..write('dibuatOlehPencatatId: $dibuatOlehPencatatId, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('isArchived: $isArchived, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PencatatTable extends Pencatat
    with TableInfo<$PencatatTable, PencatatData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PencatatTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _halaqohIdMeta = const VerificationMeta(
    'halaqohId',
  );
  @override
  late final GeneratedColumn<String> halaqohId = GeneratedColumn<String>(
    'halaqoh_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _namaMeta = const VerificationMeta('nama');
  @override
  late final GeneratedColumn<String> nama = GeneratedColumn<String>(
    'nama',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _peranMeta = const VerificationMeta('peran');
  @override
  late final GeneratedColumn<String> peran = GeneratedColumn<String>(
    'peran',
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
  List<GeneratedColumn> get $columns => [
    id,
    halaqohId,
    nama,
    peran,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'pencatat';
  @override
  VerificationContext validateIntegrity(
    Insertable<PencatatData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('halaqoh_id')) {
      context.handle(
        _halaqohIdMeta,
        halaqohId.isAcceptableOrUnknown(data['halaqoh_id']!, _halaqohIdMeta),
      );
    } else if (isInserting) {
      context.missing(_halaqohIdMeta);
    }
    if (data.containsKey('nama')) {
      context.handle(
        _namaMeta,
        nama.isAcceptableOrUnknown(data['nama']!, _namaMeta),
      );
    } else if (isInserting) {
      context.missing(_namaMeta);
    }
    if (data.containsKey('peran')) {
      context.handle(
        _peranMeta,
        peran.isAcceptableOrUnknown(data['peran']!, _peranMeta),
      );
    } else if (isInserting) {
      context.missing(_peranMeta);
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
  PencatatData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PencatatData(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      halaqohId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}halaqoh_id'],
      )!,
      nama: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}nama'],
      )!,
      peran: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}peran'],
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
  $PencatatTable createAlias(String alias) {
    return $PencatatTable(attachedDatabase, alias);
  }
}

class PencatatData extends DataClass implements Insertable<PencatatData> {
  final String id;
  final String halaqohId;
  final String nama;

  /// 'utama' atau 'badal'
  final String peran;

  /// Unix timestamp
  final int createdAt;

  /// Unix timestamp — dasar resolve konflik saat merge (last-write-wins)
  final int updatedAt;
  const PencatatData({
    required this.id,
    required this.halaqohId,
    required this.nama,
    required this.peran,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['halaqoh_id'] = Variable<String>(halaqohId);
    map['nama'] = Variable<String>(nama);
    map['peran'] = Variable<String>(peran);
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  PencatatCompanion toCompanion(bool nullToAbsent) {
    return PencatatCompanion(
      id: Value(id),
      halaqohId: Value(halaqohId),
      nama: Value(nama),
      peran: Value(peran),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory PencatatData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PencatatData(
      id: serializer.fromJson<String>(json['id']),
      halaqohId: serializer.fromJson<String>(json['halaqohId']),
      nama: serializer.fromJson<String>(json['nama']),
      peran: serializer.fromJson<String>(json['peran']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'halaqohId': serializer.toJson<String>(halaqohId),
      'nama': serializer.toJson<String>(nama),
      'peran': serializer.toJson<String>(peran),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  PencatatData copyWith({
    String? id,
    String? halaqohId,
    String? nama,
    String? peran,
    int? createdAt,
    int? updatedAt,
  }) => PencatatData(
    id: id ?? this.id,
    halaqohId: halaqohId ?? this.halaqohId,
    nama: nama ?? this.nama,
    peran: peran ?? this.peran,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  PencatatData copyWithCompanion(PencatatCompanion data) {
    return PencatatData(
      id: data.id.present ? data.id.value : this.id,
      halaqohId: data.halaqohId.present ? data.halaqohId.value : this.halaqohId,
      nama: data.nama.present ? data.nama.value : this.nama,
      peran: data.peran.present ? data.peran.value : this.peran,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PencatatData(')
          ..write('id: $id, ')
          ..write('halaqohId: $halaqohId, ')
          ..write('nama: $nama, ')
          ..write('peran: $peran, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, halaqohId, nama, peran, createdAt, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PencatatData &&
          other.id == this.id &&
          other.halaqohId == this.halaqohId &&
          other.nama == this.nama &&
          other.peran == this.peran &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class PencatatCompanion extends UpdateCompanion<PencatatData> {
  final Value<String> id;
  final Value<String> halaqohId;
  final Value<String> nama;
  final Value<String> peran;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const PencatatCompanion({
    this.id = const Value.absent(),
    this.halaqohId = const Value.absent(),
    this.nama = const Value.absent(),
    this.peran = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PencatatCompanion.insert({
    required String id,
    required String halaqohId,
    required String nama,
    required String peran,
    required int createdAt,
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       halaqohId = Value(halaqohId),
       nama = Value(nama),
       peran = Value(peran),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<PencatatData> custom({
    Expression<String>? id,
    Expression<String>? halaqohId,
    Expression<String>? nama,
    Expression<String>? peran,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (halaqohId != null) 'halaqoh_id': halaqohId,
      if (nama != null) 'nama': nama,
      if (peran != null) 'peran': peran,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PencatatCompanion copyWith({
    Value<String>? id,
    Value<String>? halaqohId,
    Value<String>? nama,
    Value<String>? peran,
    Value<int>? createdAt,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return PencatatCompanion(
      id: id ?? this.id,
      halaqohId: halaqohId ?? this.halaqohId,
      nama: nama ?? this.nama,
      peran: peran ?? this.peran,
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
    if (halaqohId.present) {
      map['halaqoh_id'] = Variable<String>(halaqohId.value);
    }
    if (nama.present) {
      map['nama'] = Variable<String>(nama.value);
    }
    if (peran.present) {
      map['peran'] = Variable<String>(peran.value);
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
    return (StringBuffer('PencatatCompanion(')
          ..write('id: $id, ')
          ..write('halaqohId: $halaqohId, ')
          ..write('nama: $nama, ')
          ..write('peran: $peran, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SantriTable extends Santri with TableInfo<$SantriTable, SantriData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SantriTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _halaqohIdMeta = const VerificationMeta(
    'halaqohId',
  );
  @override
  late final GeneratedColumn<String> halaqohId = GeneratedColumn<String>(
    'halaqoh_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _namaMeta = const VerificationMeta('nama');
  @override
  late final GeneratedColumn<String> nama = GeneratedColumn<String>(
    'nama',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _kelasMeta = const VerificationMeta('kelas');
  @override
  late final GeneratedColumn<String> kelas = GeneratedColumn<String>(
    'kelas',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _fotoPathMeta = const VerificationMeta(
    'fotoPath',
  );
  @override
  late final GeneratedColumn<String> fotoPath = GeneratedColumn<String>(
    'foto_path',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _noWaWaliMeta = const VerificationMeta(
    'noWaWali',
  );
  @override
  late final GeneratedColumn<String> noWaWali = GeneratedColumn<String>(
    'no_wa_wali',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _namaWaliMeta = const VerificationMeta(
    'namaWali',
  );
  @override
  late final GeneratedColumn<String> namaWali = GeneratedColumn<String>(
    'nama_wali',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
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
  static const VerificationMeta _isArchivedMeta = const VerificationMeta(
    'isArchived',
  );
  @override
  late final GeneratedColumn<bool> isArchived = GeneratedColumn<bool>(
    'is_archived',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_archived" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _isDeletedMeta = const VerificationMeta(
    'isDeleted',
  );
  @override
  late final GeneratedColumn<bool> isDeleted = GeneratedColumn<bool>(
    'is_deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _deletedAtMeta = const VerificationMeta(
    'deletedAt',
  );
  @override
  late final GeneratedColumn<int> deletedAt = GeneratedColumn<int>(
    'deleted_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _deletedBatchIdMeta = const VerificationMeta(
    'deletedBatchId',
  );
  @override
  late final GeneratedColumn<String> deletedBatchId = GeneratedColumn<String>(
    'deleted_batch_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    halaqohId,
    nama,
    kelas,
    fotoPath,
    noWaWali,
    namaWali,
    createdAt,
    updatedAt,
    isArchived,
    isDeleted,
    deletedAt,
    deletedBatchId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'santri';
  @override
  VerificationContext validateIntegrity(
    Insertable<SantriData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('halaqoh_id')) {
      context.handle(
        _halaqohIdMeta,
        halaqohId.isAcceptableOrUnknown(data['halaqoh_id']!, _halaqohIdMeta),
      );
    } else if (isInserting) {
      context.missing(_halaqohIdMeta);
    }
    if (data.containsKey('nama')) {
      context.handle(
        _namaMeta,
        nama.isAcceptableOrUnknown(data['nama']!, _namaMeta),
      );
    } else if (isInserting) {
      context.missing(_namaMeta);
    }
    if (data.containsKey('kelas')) {
      context.handle(
        _kelasMeta,
        kelas.isAcceptableOrUnknown(data['kelas']!, _kelasMeta),
      );
    }
    if (data.containsKey('foto_path')) {
      context.handle(
        _fotoPathMeta,
        fotoPath.isAcceptableOrUnknown(data['foto_path']!, _fotoPathMeta),
      );
    }
    if (data.containsKey('no_wa_wali')) {
      context.handle(
        _noWaWaliMeta,
        noWaWali.isAcceptableOrUnknown(data['no_wa_wali']!, _noWaWaliMeta),
      );
    }
    if (data.containsKey('nama_wali')) {
      context.handle(
        _namaWaliMeta,
        namaWali.isAcceptableOrUnknown(data['nama_wali']!, _namaWaliMeta),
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
    if (data.containsKey('is_archived')) {
      context.handle(
        _isArchivedMeta,
        isArchived.isAcceptableOrUnknown(data['is_archived']!, _isArchivedMeta),
      );
    }
    if (data.containsKey('is_deleted')) {
      context.handle(
        _isDeletedMeta,
        isDeleted.isAcceptableOrUnknown(data['is_deleted']!, _isDeletedMeta),
      );
    }
    if (data.containsKey('deleted_at')) {
      context.handle(
        _deletedAtMeta,
        deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta),
      );
    }
    if (data.containsKey('deleted_batch_id')) {
      context.handle(
        _deletedBatchIdMeta,
        deletedBatchId.isAcceptableOrUnknown(
          data['deleted_batch_id']!,
          _deletedBatchIdMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SantriData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SantriData(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      halaqohId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}halaqoh_id'],
      )!,
      nama: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}nama'],
      )!,
      kelas: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kelas'],
      ),
      fotoPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}foto_path'],
      ),
      noWaWali: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}no_wa_wali'],
      ),
      namaWali: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}nama_wali'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at'],
      )!,
      isArchived: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_archived'],
      )!,
      isDeleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_deleted'],
      )!,
      deletedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}deleted_at'],
      ),
      deletedBatchId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}deleted_batch_id'],
      ),
    );
  }

  @override
  $SantriTable createAlias(String alias) {
    return $SantriTable(attachedDatabase, alias);
  }
}

class SantriData extends DataClass implements Insertable<SantriData> {
  final String id;
  final String halaqohId;
  final String nama;
  final String? kelas;

  /// Path lokal file foto profil
  final String? fotoPath;

  /// Nomor WA wali santri (format 62812xxxxxxx) — nullable, lihat
  /// catatan di atas kolom [kelas].
  final String? noWaWali;

  /// Nama wali, untuk personalisasi pesan share — nullable, lihat
  /// catatan di atas kolom [kelas].
  final String? namaWali;

  /// Unix timestamp
  final int createdAt;

  /// Unix timestamp
  final int updatedAt;

  /// Santri lulus/pindah, arsip tanpa hapus riwayat
  final bool isArchived;

  /// v7 -> v8: soft-delete (fitur "Sampah") — lihat catatan lengkap di
  /// [Halaqoh.isDeleted]. Untuk santri, isDeleted juga otomatis
  /// bernilai true saat halaqoh induknya masuk Sampah (satu paket) —
  /// lihat HalaqohRepository.pindahkanKeSampah. Query list santri (aktif
  /// maupun arsip) harus selalu exclude isDeleted=true.
  final bool isDeleted;

  /// Unix timestamp saat masuk Sampah — null berarti tidak sedang
  /// dihapus.
  final int? deletedAt;

  /// v8 -> v9: penanda "satu paket" saat santri ikut ter-Sampah
  /// BERSAMAAN dengan halaqoh induknya (satu UUID acak dibuat sekali per
  /// operasi [HalaqohDao.tandaiDihapus], ditulis ke semua santri yang
  /// ikut ter-update dalam operasi itu) — null berarti santri ini
  /// dihapus sendiri (independen dari halaqoh).
  ///
  /// Sebelumnya "satu paket" dideteksi dari `deletedAt` yang kebetulan
  /// sama persis dengan `deletedAt` halaqoh — TAPI `AppTimestamp.now()`
  /// beresolusi 1 detik, jadi dua operasi hapus terpisah (mis. santri
  /// dihapus sendiri, lalu halaqohnya dihapus sepersekian detik
  /// kemudian) bisa menghasilkan `deletedAt` yang SAMA secara kebetulan,
  /// membuat santri independen ikut salah terpulihkan saat halaqoh
  /// dipulihkan. UUID acak di sini tidak bergantung resolusi clock sama
  /// sekali, jadi tidak bisa collide secara kebetulan. Lihat
  /// [SantriDao.tandaiDihapusByHalaqoh] dan
  /// [SantriDao.pulihkanDariSampahByHalaqoh].
  final String? deletedBatchId;
  const SantriData({
    required this.id,
    required this.halaqohId,
    required this.nama,
    this.kelas,
    this.fotoPath,
    this.noWaWali,
    this.namaWali,
    required this.createdAt,
    required this.updatedAt,
    required this.isArchived,
    required this.isDeleted,
    this.deletedAt,
    this.deletedBatchId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['halaqoh_id'] = Variable<String>(halaqohId);
    map['nama'] = Variable<String>(nama);
    if (!nullToAbsent || kelas != null) {
      map['kelas'] = Variable<String>(kelas);
    }
    if (!nullToAbsent || fotoPath != null) {
      map['foto_path'] = Variable<String>(fotoPath);
    }
    if (!nullToAbsent || noWaWali != null) {
      map['no_wa_wali'] = Variable<String>(noWaWali);
    }
    if (!nullToAbsent || namaWali != null) {
      map['nama_wali'] = Variable<String>(namaWali);
    }
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    map['is_archived'] = Variable<bool>(isArchived);
    map['is_deleted'] = Variable<bool>(isDeleted);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<int>(deletedAt);
    }
    if (!nullToAbsent || deletedBatchId != null) {
      map['deleted_batch_id'] = Variable<String>(deletedBatchId);
    }
    return map;
  }

  SantriCompanion toCompanion(bool nullToAbsent) {
    return SantriCompanion(
      id: Value(id),
      halaqohId: Value(halaqohId),
      nama: Value(nama),
      kelas: kelas == null && nullToAbsent
          ? const Value.absent()
          : Value(kelas),
      fotoPath: fotoPath == null && nullToAbsent
          ? const Value.absent()
          : Value(fotoPath),
      noWaWali: noWaWali == null && nullToAbsent
          ? const Value.absent()
          : Value(noWaWali),
      namaWali: namaWali == null && nullToAbsent
          ? const Value.absent()
          : Value(namaWali),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      isArchived: Value(isArchived),
      isDeleted: Value(isDeleted),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
      deletedBatchId: deletedBatchId == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedBatchId),
    );
  }

  factory SantriData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SantriData(
      id: serializer.fromJson<String>(json['id']),
      halaqohId: serializer.fromJson<String>(json['halaqohId']),
      nama: serializer.fromJson<String>(json['nama']),
      kelas: serializer.fromJson<String?>(json['kelas']),
      fotoPath: serializer.fromJson<String?>(json['fotoPath']),
      noWaWali: serializer.fromJson<String?>(json['noWaWali']),
      namaWali: serializer.fromJson<String?>(json['namaWali']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
      isArchived: serializer.fromJson<bool>(json['isArchived']),
      isDeleted: serializer.fromJson<bool>(json['isDeleted']),
      deletedAt: serializer.fromJson<int?>(json['deletedAt']),
      deletedBatchId: serializer.fromJson<String?>(json['deletedBatchId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'halaqohId': serializer.toJson<String>(halaqohId),
      'nama': serializer.toJson<String>(nama),
      'kelas': serializer.toJson<String?>(kelas),
      'fotoPath': serializer.toJson<String?>(fotoPath),
      'noWaWali': serializer.toJson<String?>(noWaWali),
      'namaWali': serializer.toJson<String?>(namaWali),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
      'isArchived': serializer.toJson<bool>(isArchived),
      'isDeleted': serializer.toJson<bool>(isDeleted),
      'deletedAt': serializer.toJson<int?>(deletedAt),
      'deletedBatchId': serializer.toJson<String?>(deletedBatchId),
    };
  }

  SantriData copyWith({
    String? id,
    String? halaqohId,
    String? nama,
    Value<String?> kelas = const Value.absent(),
    Value<String?> fotoPath = const Value.absent(),
    Value<String?> noWaWali = const Value.absent(),
    Value<String?> namaWali = const Value.absent(),
    int? createdAt,
    int? updatedAt,
    bool? isArchived,
    bool? isDeleted,
    Value<int?> deletedAt = const Value.absent(),
    Value<String?> deletedBatchId = const Value.absent(),
  }) => SantriData(
    id: id ?? this.id,
    halaqohId: halaqohId ?? this.halaqohId,
    nama: nama ?? this.nama,
    kelas: kelas.present ? kelas.value : this.kelas,
    fotoPath: fotoPath.present ? fotoPath.value : this.fotoPath,
    noWaWali: noWaWali.present ? noWaWali.value : this.noWaWali,
    namaWali: namaWali.present ? namaWali.value : this.namaWali,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    isArchived: isArchived ?? this.isArchived,
    isDeleted: isDeleted ?? this.isDeleted,
    deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
    deletedBatchId: deletedBatchId.present
        ? deletedBatchId.value
        : this.deletedBatchId,
  );
  SantriData copyWithCompanion(SantriCompanion data) {
    return SantriData(
      id: data.id.present ? data.id.value : this.id,
      halaqohId: data.halaqohId.present ? data.halaqohId.value : this.halaqohId,
      nama: data.nama.present ? data.nama.value : this.nama,
      kelas: data.kelas.present ? data.kelas.value : this.kelas,
      fotoPath: data.fotoPath.present ? data.fotoPath.value : this.fotoPath,
      noWaWali: data.noWaWali.present ? data.noWaWali.value : this.noWaWali,
      namaWali: data.namaWali.present ? data.namaWali.value : this.namaWali,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      isArchived: data.isArchived.present
          ? data.isArchived.value
          : this.isArchived,
      isDeleted: data.isDeleted.present ? data.isDeleted.value : this.isDeleted,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      deletedBatchId: data.deletedBatchId.present
          ? data.deletedBatchId.value
          : this.deletedBatchId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SantriData(')
          ..write('id: $id, ')
          ..write('halaqohId: $halaqohId, ')
          ..write('nama: $nama, ')
          ..write('kelas: $kelas, ')
          ..write('fotoPath: $fotoPath, ')
          ..write('noWaWali: $noWaWali, ')
          ..write('namaWali: $namaWali, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('isArchived: $isArchived, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('deletedBatchId: $deletedBatchId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    halaqohId,
    nama,
    kelas,
    fotoPath,
    noWaWali,
    namaWali,
    createdAt,
    updatedAt,
    isArchived,
    isDeleted,
    deletedAt,
    deletedBatchId,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SantriData &&
          other.id == this.id &&
          other.halaqohId == this.halaqohId &&
          other.nama == this.nama &&
          other.kelas == this.kelas &&
          other.fotoPath == this.fotoPath &&
          other.noWaWali == this.noWaWali &&
          other.namaWali == this.namaWali &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.isArchived == this.isArchived &&
          other.isDeleted == this.isDeleted &&
          other.deletedAt == this.deletedAt &&
          other.deletedBatchId == this.deletedBatchId);
}

class SantriCompanion extends UpdateCompanion<SantriData> {
  final Value<String> id;
  final Value<String> halaqohId;
  final Value<String> nama;
  final Value<String?> kelas;
  final Value<String?> fotoPath;
  final Value<String?> noWaWali;
  final Value<String?> namaWali;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<bool> isArchived;
  final Value<bool> isDeleted;
  final Value<int?> deletedAt;
  final Value<String?> deletedBatchId;
  final Value<int> rowid;
  const SantriCompanion({
    this.id = const Value.absent(),
    this.halaqohId = const Value.absent(),
    this.nama = const Value.absent(),
    this.kelas = const Value.absent(),
    this.fotoPath = const Value.absent(),
    this.noWaWali = const Value.absent(),
    this.namaWali = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.isArchived = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.deletedBatchId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SantriCompanion.insert({
    required String id,
    required String halaqohId,
    required String nama,
    this.kelas = const Value.absent(),
    this.fotoPath = const Value.absent(),
    this.noWaWali = const Value.absent(),
    this.namaWali = const Value.absent(),
    required int createdAt,
    required int updatedAt,
    this.isArchived = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.deletedBatchId = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       halaqohId = Value(halaqohId),
       nama = Value(nama),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<SantriData> custom({
    Expression<String>? id,
    Expression<String>? halaqohId,
    Expression<String>? nama,
    Expression<String>? kelas,
    Expression<String>? fotoPath,
    Expression<String>? noWaWali,
    Expression<String>? namaWali,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<bool>? isArchived,
    Expression<bool>? isDeleted,
    Expression<int>? deletedAt,
    Expression<String>? deletedBatchId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (halaqohId != null) 'halaqoh_id': halaqohId,
      if (nama != null) 'nama': nama,
      if (kelas != null) 'kelas': kelas,
      if (fotoPath != null) 'foto_path': fotoPath,
      if (noWaWali != null) 'no_wa_wali': noWaWali,
      if (namaWali != null) 'nama_wali': namaWali,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (isArchived != null) 'is_archived': isArchived,
      if (isDeleted != null) 'is_deleted': isDeleted,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (deletedBatchId != null) 'deleted_batch_id': deletedBatchId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SantriCompanion copyWith({
    Value<String>? id,
    Value<String>? halaqohId,
    Value<String>? nama,
    Value<String?>? kelas,
    Value<String?>? fotoPath,
    Value<String?>? noWaWali,
    Value<String?>? namaWali,
    Value<int>? createdAt,
    Value<int>? updatedAt,
    Value<bool>? isArchived,
    Value<bool>? isDeleted,
    Value<int?>? deletedAt,
    Value<String?>? deletedBatchId,
    Value<int>? rowid,
  }) {
    return SantriCompanion(
      id: id ?? this.id,
      halaqohId: halaqohId ?? this.halaqohId,
      nama: nama ?? this.nama,
      kelas: kelas ?? this.kelas,
      fotoPath: fotoPath ?? this.fotoPath,
      noWaWali: noWaWali ?? this.noWaWali,
      namaWali: namaWali ?? this.namaWali,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isArchived: isArchived ?? this.isArchived,
      isDeleted: isDeleted ?? this.isDeleted,
      deletedAt: deletedAt ?? this.deletedAt,
      deletedBatchId: deletedBatchId ?? this.deletedBatchId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (halaqohId.present) {
      map['halaqoh_id'] = Variable<String>(halaqohId.value);
    }
    if (nama.present) {
      map['nama'] = Variable<String>(nama.value);
    }
    if (kelas.present) {
      map['kelas'] = Variable<String>(kelas.value);
    }
    if (fotoPath.present) {
      map['foto_path'] = Variable<String>(fotoPath.value);
    }
    if (noWaWali.present) {
      map['no_wa_wali'] = Variable<String>(noWaWali.value);
    }
    if (namaWali.present) {
      map['nama_wali'] = Variable<String>(namaWali.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (isArchived.present) {
      map['is_archived'] = Variable<bool>(isArchived.value);
    }
    if (isDeleted.present) {
      map['is_deleted'] = Variable<bool>(isDeleted.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<int>(deletedAt.value);
    }
    if (deletedBatchId.present) {
      map['deleted_batch_id'] = Variable<String>(deletedBatchId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SantriCompanion(')
          ..write('id: $id, ')
          ..write('halaqohId: $halaqohId, ')
          ..write('nama: $nama, ')
          ..write('kelas: $kelas, ')
          ..write('fotoPath: $fotoPath, ')
          ..write('noWaWali: $noWaWali, ')
          ..write('namaWali: $namaWali, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('isArchived: $isArchived, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('deletedBatchId: $deletedBatchId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SetoranEntryTable extends SetoranEntry
    with TableInfo<$SetoranEntryTable, SetoranEntryData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SetoranEntryTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _santriIdMeta = const VerificationMeta(
    'santriId',
  );
  @override
  late final GeneratedColumn<String> santriId = GeneratedColumn<String>(
    'santri_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _halaqohIdMeta = const VerificationMeta(
    'halaqohId',
  );
  @override
  late final GeneratedColumn<String> halaqohId = GeneratedColumn<String>(
    'halaqoh_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dicatatOlehPencatatIdMeta =
      const VerificationMeta('dicatatOlehPencatatId');
  @override
  late final GeneratedColumn<String> dicatatOlehPencatatId =
      GeneratedColumn<String>(
        'dicatat_oleh_pencatat_id',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _jenisMeta = const VerificationMeta('jenis');
  @override
  late final GeneratedColumn<String> jenis = GeneratedColumn<String>(
    'jenis',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL CHECK (jenis IN (\'ziyadah\', \'murojaah\'))',
  );
  static const VerificationMeta _tipeInputMeta = const VerificationMeta(
    'tipeInput',
  );
  @override
  late final GeneratedColumn<String> tipeInput = GeneratedColumn<String>(
    'tipe_input',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints:
        'NOT NULL CHECK (tipe_input IN (\'per_ayat\', \'per_halaman\'))',
  );
  static const VerificationMeta _cakupanMeta = const VerificationMeta(
    'cakupan',
  );
  @override
  late final GeneratedColumn<String> cakupan = GeneratedColumn<String>(
    'cakupan',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints:
        'CHECK (cakupan IS NULL OR cakupan IN (\'surah\', \'juz\'))',
  );
  static const VerificationMeta _surahMeta = const VerificationMeta('surah');
  @override
  late final GeneratedColumn<String> surah = GeneratedColumn<String>(
    'surah',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _surahNoDariMeta = const VerificationMeta(
    'surahNoDari',
  );
  @override
  late final GeneratedColumn<int> surahNoDari = GeneratedColumn<int>(
    'surah_no_dari',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _surahNoSampaiMeta = const VerificationMeta(
    'surahNoSampai',
  );
  @override
  late final GeneratedColumn<int> surahNoSampai = GeneratedColumn<int>(
    'surah_no_sampai',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ayatDariMeta = const VerificationMeta(
    'ayatDari',
  );
  @override
  late final GeneratedColumn<int> ayatDari = GeneratedColumn<int>(
    'ayat_dari',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ayatSampaiMeta = const VerificationMeta(
    'ayatSampai',
  );
  @override
  late final GeneratedColumn<int> ayatSampai = GeneratedColumn<int>(
    'ayat_sampai',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _juzMeta = const VerificationMeta('juz');
  @override
  late final GeneratedColumn<int> juz = GeneratedColumn<int>(
    'juz',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _juzSampaiMeta = const VerificationMeta(
    'juzSampai',
  );
  @override
  late final GeneratedColumn<int> juzSampai = GeneratedColumn<int>(
    'juz_sampai',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _penuhMeta = const VerificationMeta('penuh');
  @override
  late final GeneratedColumn<bool> penuh = GeneratedColumn<bool>(
    'penuh',
    aliasedName,
    true,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("penuh" IN (0, 1))',
    ),
  );
  static const VerificationMeta _halamanDariMeta = const VerificationMeta(
    'halamanDari',
  );
  @override
  late final GeneratedColumn<int> halamanDari = GeneratedColumn<int>(
    'halaman_dari',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _halamanSampaiMeta = const VerificationMeta(
    'halamanSampai',
  );
  @override
  late final GeneratedColumn<int> halamanSampai = GeneratedColumn<int>(
    'halaman_sampai',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _penilaianMeta = const VerificationMeta(
    'penilaian',
  );
  @override
  late final GeneratedColumn<String> penilaian = GeneratedColumn<String>(
    'penilaian',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints:
        'NOT NULL CHECK (penilaian IN (\'lancar\', \'ada_diulang\', \'perlu_diulang\'))',
  );
  static const VerificationMeta _catatanMeta = const VerificationMeta(
    'catatan',
  );
  @override
  late final GeneratedColumn<String> catatan = GeneratedColumn<String>(
    'catatan',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _tanggalMeta = const VerificationMeta(
    'tanggal',
  );
  @override
  late final GeneratedColumn<int> tanggal = GeneratedColumn<int>(
    'tanggal',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _mediaPathMeta = const VerificationMeta(
    'mediaPath',
  );
  @override
  late final GeneratedColumn<String> mediaPath = GeneratedColumn<String>(
    'media_path',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _mediaTypeMeta = const VerificationMeta(
    'mediaType',
  );
  @override
  late final GeneratedColumn<String> mediaType = GeneratedColumn<String>(
    'media_type',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints:
        'CHECK (media_type IS NULL OR media_type IN (\'foto\', \'video\'))',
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
    santriId,
    halaqohId,
    dicatatOlehPencatatId,
    jenis,
    tipeInput,
    cakupan,
    surah,
    surahNoDari,
    surahNoSampai,
    ayatDari,
    ayatSampai,
    juz,
    juzSampai,
    penuh,
    halamanDari,
    halamanSampai,
    penilaian,
    catatan,
    tanggal,
    mediaPath,
    mediaType,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'setoran_entry';
  @override
  VerificationContext validateIntegrity(
    Insertable<SetoranEntryData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('santri_id')) {
      context.handle(
        _santriIdMeta,
        santriId.isAcceptableOrUnknown(data['santri_id']!, _santriIdMeta),
      );
    } else if (isInserting) {
      context.missing(_santriIdMeta);
    }
    if (data.containsKey('halaqoh_id')) {
      context.handle(
        _halaqohIdMeta,
        halaqohId.isAcceptableOrUnknown(data['halaqoh_id']!, _halaqohIdMeta),
      );
    } else if (isInserting) {
      context.missing(_halaqohIdMeta);
    }
    if (data.containsKey('dicatat_oleh_pencatat_id')) {
      context.handle(
        _dicatatOlehPencatatIdMeta,
        dicatatOlehPencatatId.isAcceptableOrUnknown(
          data['dicatat_oleh_pencatat_id']!,
          _dicatatOlehPencatatIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_dicatatOlehPencatatIdMeta);
    }
    if (data.containsKey('jenis')) {
      context.handle(
        _jenisMeta,
        jenis.isAcceptableOrUnknown(data['jenis']!, _jenisMeta),
      );
    } else if (isInserting) {
      context.missing(_jenisMeta);
    }
    if (data.containsKey('tipe_input')) {
      context.handle(
        _tipeInputMeta,
        tipeInput.isAcceptableOrUnknown(data['tipe_input']!, _tipeInputMeta),
      );
    } else if (isInserting) {
      context.missing(_tipeInputMeta);
    }
    if (data.containsKey('cakupan')) {
      context.handle(
        _cakupanMeta,
        cakupan.isAcceptableOrUnknown(data['cakupan']!, _cakupanMeta),
      );
    }
    if (data.containsKey('surah')) {
      context.handle(
        _surahMeta,
        surah.isAcceptableOrUnknown(data['surah']!, _surahMeta),
      );
    }
    if (data.containsKey('surah_no_dari')) {
      context.handle(
        _surahNoDariMeta,
        surahNoDari.isAcceptableOrUnknown(
          data['surah_no_dari']!,
          _surahNoDariMeta,
        ),
      );
    }
    if (data.containsKey('surah_no_sampai')) {
      context.handle(
        _surahNoSampaiMeta,
        surahNoSampai.isAcceptableOrUnknown(
          data['surah_no_sampai']!,
          _surahNoSampaiMeta,
        ),
      );
    }
    if (data.containsKey('ayat_dari')) {
      context.handle(
        _ayatDariMeta,
        ayatDari.isAcceptableOrUnknown(data['ayat_dari']!, _ayatDariMeta),
      );
    }
    if (data.containsKey('ayat_sampai')) {
      context.handle(
        _ayatSampaiMeta,
        ayatSampai.isAcceptableOrUnknown(data['ayat_sampai']!, _ayatSampaiMeta),
      );
    }
    if (data.containsKey('juz')) {
      context.handle(
        _juzMeta,
        juz.isAcceptableOrUnknown(data['juz']!, _juzMeta),
      );
    }
    if (data.containsKey('juz_sampai')) {
      context.handle(
        _juzSampaiMeta,
        juzSampai.isAcceptableOrUnknown(data['juz_sampai']!, _juzSampaiMeta),
      );
    }
    if (data.containsKey('penuh')) {
      context.handle(
        _penuhMeta,
        penuh.isAcceptableOrUnknown(data['penuh']!, _penuhMeta),
      );
    }
    if (data.containsKey('halaman_dari')) {
      context.handle(
        _halamanDariMeta,
        halamanDari.isAcceptableOrUnknown(
          data['halaman_dari']!,
          _halamanDariMeta,
        ),
      );
    }
    if (data.containsKey('halaman_sampai')) {
      context.handle(
        _halamanSampaiMeta,
        halamanSampai.isAcceptableOrUnknown(
          data['halaman_sampai']!,
          _halamanSampaiMeta,
        ),
      );
    }
    if (data.containsKey('penilaian')) {
      context.handle(
        _penilaianMeta,
        penilaian.isAcceptableOrUnknown(data['penilaian']!, _penilaianMeta),
      );
    } else if (isInserting) {
      context.missing(_penilaianMeta);
    }
    if (data.containsKey('catatan')) {
      context.handle(
        _catatanMeta,
        catatan.isAcceptableOrUnknown(data['catatan']!, _catatanMeta),
      );
    }
    if (data.containsKey('tanggal')) {
      context.handle(
        _tanggalMeta,
        tanggal.isAcceptableOrUnknown(data['tanggal']!, _tanggalMeta),
      );
    } else if (isInserting) {
      context.missing(_tanggalMeta);
    }
    if (data.containsKey('media_path')) {
      context.handle(
        _mediaPathMeta,
        mediaPath.isAcceptableOrUnknown(data['media_path']!, _mediaPathMeta),
      );
    }
    if (data.containsKey('media_type')) {
      context.handle(
        _mediaTypeMeta,
        mediaType.isAcceptableOrUnknown(data['media_type']!, _mediaTypeMeta),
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
  SetoranEntryData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SetoranEntryData(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      santriId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}santri_id'],
      )!,
      halaqohId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}halaqoh_id'],
      )!,
      dicatatOlehPencatatId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}dicatat_oleh_pencatat_id'],
      )!,
      jenis: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}jenis'],
      )!,
      tipeInput: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}tipe_input'],
      )!,
      cakupan: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cakupan'],
      ),
      surah: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}surah'],
      ),
      surahNoDari: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}surah_no_dari'],
      ),
      surahNoSampai: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}surah_no_sampai'],
      ),
      ayatDari: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}ayat_dari'],
      ),
      ayatSampai: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}ayat_sampai'],
      ),
      juz: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}juz'],
      ),
      juzSampai: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}juz_sampai'],
      ),
      penuh: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}penuh'],
      ),
      halamanDari: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}halaman_dari'],
      ),
      halamanSampai: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}halaman_sampai'],
      ),
      penilaian: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}penilaian'],
      )!,
      catatan: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}catatan'],
      ),
      tanggal: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}tanggal'],
      )!,
      mediaPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}media_path'],
      ),
      mediaType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}media_type'],
      ),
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
  $SetoranEntryTable createAlias(String alias) {
    return $SetoranEntryTable(attachedDatabase, alias);
  }
}

class SetoranEntryData extends DataClass
    implements Insertable<SetoranEntryData> {
  final String id;
  final String santriId;

  /// Denormalisasi sengaja — mempercepat query rekap per halaqoh tanpa join.
  final String halaqohId;
  final String dicatatOlehPencatatId;

  /// 'ziyadah' atau 'murojaah'
  final String jenis;

  /// 'per_ayat' atau 'per_halaman' — SATUAN hitung yang dipakai
  /// (menentukan apakah ayatDari/ayatSampai atau halamanDari/
  /// halamanSampai yang terisi). Sejak kolom [cakupan] ditambahkan,
  /// `tipeInput` TIDAK LAGI merangkap penanda "Surah vs Juz" — itu
  /// murni tanggung jawab [cakupan] sekarang, supaya satuan (ayat/
  /// halaman) dan cakupan (surah/juz) bisa independen 4 kombinasi:
  /// Surah+Ayat, Surah+Halaman, Juz+Ayat, Juz+Halaman. Lihat catatan
  /// desain di [cakupan] untuk kenapa perubahan ini dibuat.
  final String tipeInput;

  /// 'surah' atau 'juz' — CAKUPAN yang dipakai (menentukan apakah
  /// [surah] atau [juz]/[juzSampai] yang terisi), independen dari
  /// [tipeInput] (satuan). Ditambahkan supaya pencatat bisa memilih
  /// "Surah + Halaman" atau "Juz + Ayat" (dulu mustahil — versi lama
  /// mengunci Surah selalu dengan Ayat dan Juz selalu dengan Halaman
  /// lewat satu flag `tipeInput` yang merangkap dua keputusan
  /// sekaligus). Kolom baru ini nullable murni untuk kompatibilitas
  /// migrasi (SQLite tidak bisa ADD COLUMN NOT NULL tanpa DEFAULT pada
  /// tabel berisi data) — lihat migrasi v9->v10 di database.dart yang
  /// membackfill semua baris lama dari `tipeInput` sebelum kolom ini
  /// dipakai aplikasi, jadi secara PRAKTIK kolom ini selalu terisi
  /// begitu baris keluar dari `catatSetoran` (SetoranRepository
  /// memvalidasi `cakupan` wajib ada sebelum insert).
  final String? cakupan;

  /// Diisi kalau cakupan = 'surah'. Teks BEBAS (bukan enum/FK) —
  /// tetap SATU-SATUNYA sumber kebenaran untuk cakupan surah (lihat
  /// [surahNoDari]/[surahNoSampai] di bawah untuk kenapa dua kolom
  /// baru itu TIDAK menggantikan field ini).
  final String? surah;

  /// Nomor surah (1-114, urutan mushaf) PELENGKAP dari [surah] —
  /// ditambahkan migrasi v10->v11 supaya rekap/statistik per-surah
  /// bisa query angka alih-alih parsing teks bebas yang rawan variasi
  /// ejaan ("Al-An'am" vs "Al An'am" vs "Al Anam", lihat audit mapping
  /// Qur'an). Backfill dari [surah] via normalisasi deterministik
  /// (lihat migrasi v10->v11 di database.dart) — kalau tidak ada
  /// kecocokan persis setelah normalisasi, dibiarkan NULL (lebih baik
  /// data kurang lengkap daripada nomor surah salah yang mencemari
  /// rekap).
  ///
  /// SENGAJA nullable dan BUKAN sumber kebenaran baru — [surah] (teks)
  /// tetap yang ditulis/dibaca form (`_SurahAutocompleteField`), field
  /// ini murni derivasi untuk query/lookup yang butuh angka. Karena
  /// [surah] bisa berisi RENTANG dalam satu teks ("Al-Baqarah -
  /// Ali 'Imran" — lihat `_SurahAutocompleteField` di
  /// form_setoran_screen.dart), disimpan sebagai DUA kolom
  /// (surahNoDari/surahNoSampai) mengikuti pola [juz]/[juzSampai] di
  /// bawah — bukan satu kolom `surahNo` yang tidak bisa merepresentasikan
  /// rentang lintas-surah.
  final int? surahNoDari;

  /// Nomor surah akhir kalau [surah] berisi rentang lintas-surah
  /// (mis. "Al-Anfal - At-Taubah" -> surahNoDari=8, surahNoSampai=9).
  /// NULL kalau [surah] cuma satu surah (TIDAK di-duplikasi dari
  /// [surahNoDari] — pola sama dengan [juzSampai]: null berarti "sama
  /// dengan *Dari", cek eksplisit di kode pemakai, lihat [_formatJuz]
  /// di rekap_kertas.dart sebagai contoh pola null-check yang sama).
  final int? surahNoSampai;

  /// Diisi kalau tipeInput = 'per_ayat'
  final int? ayatDari;
  final int? ayatSampai;

  /// Diisi kalau cakupan = 'juz'. `juz` berfungsi sebagai "Juz Dari"
  /// — kalau setoran mencakup rentang juz (mis. "1 - 4"), `juzSampai`
  /// diisi juz akhir; kalau cuma satu juz, `juzSampai` dibiarkan NULL.
  /// Pola ini sengaja dibuat konsisten dengan halamanDari/halamanSampai
  /// di bawah, bukan disimpan sebagai teks bebas ("1 - 4") — supaya
  /// tetap query-able sebagai angka untuk rekap/laporan.
  ///
  /// Lihat juga [penuh] — menandai apakah rentang juz ini dicatat
  /// secara PENUH atau SEBAGIAN.
  final int? juz;
  final int? juzSampai;

  /// Diisi kalau tipeInput = 'per_halaman' (satuan Halaman), berlaku
  /// untuk KEDUA cakupan (Surah maupun Juz) — digeneralisasi dari
  /// sebelumnya yang khusus cakupan='juz' saja, supaya kombinasi
  /// Surah+Halaman juga bisa menandai "surah ini sudah dicatat penuh
  /// satu surah" tanpa pencatat perlu tahu/mengetik batas halamannya
  /// sendiri.
  ///
  /// True kalau setoran mencakup juz/rentang juz ([juz]-[juzSampai])
  /// ATAU surah/rentang surah ([surah]) SECARA PENUH —
  /// [halamanDari]/[halamanSampai] dalam kasus ini adalah TURUNAN
  /// DETERMINISTIK dari batas resmi (lihat
  /// QuranMappingService.juzRangeBoundary untuk cakupan Juz,
  /// QuranMappingService.surahRangeBoundary untuk cakupan Surah), bukan
  /// input manual. False kalau SEBAGIAN — [halamanDari]/[halamanSampai]
  /// adalah INPUT SADAR pencatat, divalidasi berada di dalam batas
  /// juz/surah terkait (lihat SetoranRepository.catatSetoran, langkah
  /// validasi repository).
  ///
  /// SENGAJA tidak ada auto-konversi antara true/false berdasarkan
  /// kebetulan halaman sama dengan batas juz/surah — field ini
  /// merepresentasikan NIAT pencatat (dia secara eksplisit centang
  /// "penuh" atau tidak), bukan hasil inferensi dari rentang halaman.
  /// Kalau pencatat pilih "sebagian" tapi kebetulan mengisi halaman
  /// yang persis sama dengan batas penuh, field ini TETAP false — itu
  /// keputusan desain sadar, bukan bug.
  ///
  /// Nullable secara SKEMA untuk kompatibilitas migrasi (SQLite ADD
  /// COLUMN pada tabel berisi data), tapi SECARA PRAKTIK selalu terisi
  /// begitu baris keluar dari `catatSetoran` untuk satuan Halaman
  /// (lihat pola yang sama seperti [cakupan], yang juga nullable di
  /// skema tapi wajib diisi lewat repository).
  ///
  /// Tidak relevan (biarkan NULL) kalau tipeInput != 'per_halaman'
  /// (satuan Ayat) — "penuh"/"sebagian" tidak berarti apa-apa untuk
  /// satuan ayat, terlepas dari cakupannya.
  final bool? penuh;

  /// Diisi kalau tipeInput = 'per_halaman'
  final int? halamanDari;
  final int? halamanSampai;

  /// 'lancar', 'ada_diulang', 'perlu_diulang'
  final String penilaian;

  /// Catatan tambahan bebas
  final String? catatan;

  /// Unix timestamp tanggal setoran (bisa beda dari createdAt kalau
  /// input telat)
  final int tanggal;

  /// Path lokal file foto/video
  final String? mediaPath;

  /// 'foto' atau 'video'
  final String? mediaType;

  /// Unix timestamp
  final int createdAt;

  /// Unix timestamp — dasar resolve konflik saat merge
  final int updatedAt;
  const SetoranEntryData({
    required this.id,
    required this.santriId,
    required this.halaqohId,
    required this.dicatatOlehPencatatId,
    required this.jenis,
    required this.tipeInput,
    this.cakupan,
    this.surah,
    this.surahNoDari,
    this.surahNoSampai,
    this.ayatDari,
    this.ayatSampai,
    this.juz,
    this.juzSampai,
    this.penuh,
    this.halamanDari,
    this.halamanSampai,
    required this.penilaian,
    this.catatan,
    required this.tanggal,
    this.mediaPath,
    this.mediaType,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['santri_id'] = Variable<String>(santriId);
    map['halaqoh_id'] = Variable<String>(halaqohId);
    map['dicatat_oleh_pencatat_id'] = Variable<String>(dicatatOlehPencatatId);
    map['jenis'] = Variable<String>(jenis);
    map['tipe_input'] = Variable<String>(tipeInput);
    if (!nullToAbsent || cakupan != null) {
      map['cakupan'] = Variable<String>(cakupan);
    }
    if (!nullToAbsent || surah != null) {
      map['surah'] = Variable<String>(surah);
    }
    if (!nullToAbsent || surahNoDari != null) {
      map['surah_no_dari'] = Variable<int>(surahNoDari);
    }
    if (!nullToAbsent || surahNoSampai != null) {
      map['surah_no_sampai'] = Variable<int>(surahNoSampai);
    }
    if (!nullToAbsent || ayatDari != null) {
      map['ayat_dari'] = Variable<int>(ayatDari);
    }
    if (!nullToAbsent || ayatSampai != null) {
      map['ayat_sampai'] = Variable<int>(ayatSampai);
    }
    if (!nullToAbsent || juz != null) {
      map['juz'] = Variable<int>(juz);
    }
    if (!nullToAbsent || juzSampai != null) {
      map['juz_sampai'] = Variable<int>(juzSampai);
    }
    if (!nullToAbsent || penuh != null) {
      map['penuh'] = Variable<bool>(penuh);
    }
    if (!nullToAbsent || halamanDari != null) {
      map['halaman_dari'] = Variable<int>(halamanDari);
    }
    if (!nullToAbsent || halamanSampai != null) {
      map['halaman_sampai'] = Variable<int>(halamanSampai);
    }
    map['penilaian'] = Variable<String>(penilaian);
    if (!nullToAbsent || catatan != null) {
      map['catatan'] = Variable<String>(catatan);
    }
    map['tanggal'] = Variable<int>(tanggal);
    if (!nullToAbsent || mediaPath != null) {
      map['media_path'] = Variable<String>(mediaPath);
    }
    if (!nullToAbsent || mediaType != null) {
      map['media_type'] = Variable<String>(mediaType);
    }
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  SetoranEntryCompanion toCompanion(bool nullToAbsent) {
    return SetoranEntryCompanion(
      id: Value(id),
      santriId: Value(santriId),
      halaqohId: Value(halaqohId),
      dicatatOlehPencatatId: Value(dicatatOlehPencatatId),
      jenis: Value(jenis),
      tipeInput: Value(tipeInput),
      cakupan: cakupan == null && nullToAbsent
          ? const Value.absent()
          : Value(cakupan),
      surah: surah == null && nullToAbsent
          ? const Value.absent()
          : Value(surah),
      surahNoDari: surahNoDari == null && nullToAbsent
          ? const Value.absent()
          : Value(surahNoDari),
      surahNoSampai: surahNoSampai == null && nullToAbsent
          ? const Value.absent()
          : Value(surahNoSampai),
      ayatDari: ayatDari == null && nullToAbsent
          ? const Value.absent()
          : Value(ayatDari),
      ayatSampai: ayatSampai == null && nullToAbsent
          ? const Value.absent()
          : Value(ayatSampai),
      juz: juz == null && nullToAbsent ? const Value.absent() : Value(juz),
      juzSampai: juzSampai == null && nullToAbsent
          ? const Value.absent()
          : Value(juzSampai),
      penuh: penuh == null && nullToAbsent
          ? const Value.absent()
          : Value(penuh),
      halamanDari: halamanDari == null && nullToAbsent
          ? const Value.absent()
          : Value(halamanDari),
      halamanSampai: halamanSampai == null && nullToAbsent
          ? const Value.absent()
          : Value(halamanSampai),
      penilaian: Value(penilaian),
      catatan: catatan == null && nullToAbsent
          ? const Value.absent()
          : Value(catatan),
      tanggal: Value(tanggal),
      mediaPath: mediaPath == null && nullToAbsent
          ? const Value.absent()
          : Value(mediaPath),
      mediaType: mediaType == null && nullToAbsent
          ? const Value.absent()
          : Value(mediaType),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory SetoranEntryData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SetoranEntryData(
      id: serializer.fromJson<String>(json['id']),
      santriId: serializer.fromJson<String>(json['santriId']),
      halaqohId: serializer.fromJson<String>(json['halaqohId']),
      dicatatOlehPencatatId: serializer.fromJson<String>(
        json['dicatatOlehPencatatId'],
      ),
      jenis: serializer.fromJson<String>(json['jenis']),
      tipeInput: serializer.fromJson<String>(json['tipeInput']),
      cakupan: serializer.fromJson<String?>(json['cakupan']),
      surah: serializer.fromJson<String?>(json['surah']),
      surahNoDari: serializer.fromJson<int?>(json['surahNoDari']),
      surahNoSampai: serializer.fromJson<int?>(json['surahNoSampai']),
      ayatDari: serializer.fromJson<int?>(json['ayatDari']),
      ayatSampai: serializer.fromJson<int?>(json['ayatSampai']),
      juz: serializer.fromJson<int?>(json['juz']),
      juzSampai: serializer.fromJson<int?>(json['juzSampai']),
      penuh: serializer.fromJson<bool?>(json['penuh']),
      halamanDari: serializer.fromJson<int?>(json['halamanDari']),
      halamanSampai: serializer.fromJson<int?>(json['halamanSampai']),
      penilaian: serializer.fromJson<String>(json['penilaian']),
      catatan: serializer.fromJson<String?>(json['catatan']),
      tanggal: serializer.fromJson<int>(json['tanggal']),
      mediaPath: serializer.fromJson<String?>(json['mediaPath']),
      mediaType: serializer.fromJson<String?>(json['mediaType']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'santriId': serializer.toJson<String>(santriId),
      'halaqohId': serializer.toJson<String>(halaqohId),
      'dicatatOlehPencatatId': serializer.toJson<String>(dicatatOlehPencatatId),
      'jenis': serializer.toJson<String>(jenis),
      'tipeInput': serializer.toJson<String>(tipeInput),
      'cakupan': serializer.toJson<String?>(cakupan),
      'surah': serializer.toJson<String?>(surah),
      'surahNoDari': serializer.toJson<int?>(surahNoDari),
      'surahNoSampai': serializer.toJson<int?>(surahNoSampai),
      'ayatDari': serializer.toJson<int?>(ayatDari),
      'ayatSampai': serializer.toJson<int?>(ayatSampai),
      'juz': serializer.toJson<int?>(juz),
      'juzSampai': serializer.toJson<int?>(juzSampai),
      'penuh': serializer.toJson<bool?>(penuh),
      'halamanDari': serializer.toJson<int?>(halamanDari),
      'halamanSampai': serializer.toJson<int?>(halamanSampai),
      'penilaian': serializer.toJson<String>(penilaian),
      'catatan': serializer.toJson<String?>(catatan),
      'tanggal': serializer.toJson<int>(tanggal),
      'mediaPath': serializer.toJson<String?>(mediaPath),
      'mediaType': serializer.toJson<String?>(mediaType),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  SetoranEntryData copyWith({
    String? id,
    String? santriId,
    String? halaqohId,
    String? dicatatOlehPencatatId,
    String? jenis,
    String? tipeInput,
    Value<String?> cakupan = const Value.absent(),
    Value<String?> surah = const Value.absent(),
    Value<int?> surahNoDari = const Value.absent(),
    Value<int?> surahNoSampai = const Value.absent(),
    Value<int?> ayatDari = const Value.absent(),
    Value<int?> ayatSampai = const Value.absent(),
    Value<int?> juz = const Value.absent(),
    Value<int?> juzSampai = const Value.absent(),
    Value<bool?> penuh = const Value.absent(),
    Value<int?> halamanDari = const Value.absent(),
    Value<int?> halamanSampai = const Value.absent(),
    String? penilaian,
    Value<String?> catatan = const Value.absent(),
    int? tanggal,
    Value<String?> mediaPath = const Value.absent(),
    Value<String?> mediaType = const Value.absent(),
    int? createdAt,
    int? updatedAt,
  }) => SetoranEntryData(
    id: id ?? this.id,
    santriId: santriId ?? this.santriId,
    halaqohId: halaqohId ?? this.halaqohId,
    dicatatOlehPencatatId: dicatatOlehPencatatId ?? this.dicatatOlehPencatatId,
    jenis: jenis ?? this.jenis,
    tipeInput: tipeInput ?? this.tipeInput,
    cakupan: cakupan.present ? cakupan.value : this.cakupan,
    surah: surah.present ? surah.value : this.surah,
    surahNoDari: surahNoDari.present ? surahNoDari.value : this.surahNoDari,
    surahNoSampai: surahNoSampai.present
        ? surahNoSampai.value
        : this.surahNoSampai,
    ayatDari: ayatDari.present ? ayatDari.value : this.ayatDari,
    ayatSampai: ayatSampai.present ? ayatSampai.value : this.ayatSampai,
    juz: juz.present ? juz.value : this.juz,
    juzSampai: juzSampai.present ? juzSampai.value : this.juzSampai,
    penuh: penuh.present ? penuh.value : this.penuh,
    halamanDari: halamanDari.present ? halamanDari.value : this.halamanDari,
    halamanSampai: halamanSampai.present
        ? halamanSampai.value
        : this.halamanSampai,
    penilaian: penilaian ?? this.penilaian,
    catatan: catatan.present ? catatan.value : this.catatan,
    tanggal: tanggal ?? this.tanggal,
    mediaPath: mediaPath.present ? mediaPath.value : this.mediaPath,
    mediaType: mediaType.present ? mediaType.value : this.mediaType,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  SetoranEntryData copyWithCompanion(SetoranEntryCompanion data) {
    return SetoranEntryData(
      id: data.id.present ? data.id.value : this.id,
      santriId: data.santriId.present ? data.santriId.value : this.santriId,
      halaqohId: data.halaqohId.present ? data.halaqohId.value : this.halaqohId,
      dicatatOlehPencatatId: data.dicatatOlehPencatatId.present
          ? data.dicatatOlehPencatatId.value
          : this.dicatatOlehPencatatId,
      jenis: data.jenis.present ? data.jenis.value : this.jenis,
      tipeInput: data.tipeInput.present ? data.tipeInput.value : this.tipeInput,
      cakupan: data.cakupan.present ? data.cakupan.value : this.cakupan,
      surah: data.surah.present ? data.surah.value : this.surah,
      surahNoDari: data.surahNoDari.present
          ? data.surahNoDari.value
          : this.surahNoDari,
      surahNoSampai: data.surahNoSampai.present
          ? data.surahNoSampai.value
          : this.surahNoSampai,
      ayatDari: data.ayatDari.present ? data.ayatDari.value : this.ayatDari,
      ayatSampai: data.ayatSampai.present
          ? data.ayatSampai.value
          : this.ayatSampai,
      juz: data.juz.present ? data.juz.value : this.juz,
      juzSampai: data.juzSampai.present ? data.juzSampai.value : this.juzSampai,
      penuh: data.penuh.present ? data.penuh.value : this.penuh,
      halamanDari: data.halamanDari.present
          ? data.halamanDari.value
          : this.halamanDari,
      halamanSampai: data.halamanSampai.present
          ? data.halamanSampai.value
          : this.halamanSampai,
      penilaian: data.penilaian.present ? data.penilaian.value : this.penilaian,
      catatan: data.catatan.present ? data.catatan.value : this.catatan,
      tanggal: data.tanggal.present ? data.tanggal.value : this.tanggal,
      mediaPath: data.mediaPath.present ? data.mediaPath.value : this.mediaPath,
      mediaType: data.mediaType.present ? data.mediaType.value : this.mediaType,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SetoranEntryData(')
          ..write('id: $id, ')
          ..write('santriId: $santriId, ')
          ..write('halaqohId: $halaqohId, ')
          ..write('dicatatOlehPencatatId: $dicatatOlehPencatatId, ')
          ..write('jenis: $jenis, ')
          ..write('tipeInput: $tipeInput, ')
          ..write('cakupan: $cakupan, ')
          ..write('surah: $surah, ')
          ..write('surahNoDari: $surahNoDari, ')
          ..write('surahNoSampai: $surahNoSampai, ')
          ..write('ayatDari: $ayatDari, ')
          ..write('ayatSampai: $ayatSampai, ')
          ..write('juz: $juz, ')
          ..write('juzSampai: $juzSampai, ')
          ..write('penuh: $penuh, ')
          ..write('halamanDari: $halamanDari, ')
          ..write('halamanSampai: $halamanSampai, ')
          ..write('penilaian: $penilaian, ')
          ..write('catatan: $catatan, ')
          ..write('tanggal: $tanggal, ')
          ..write('mediaPath: $mediaPath, ')
          ..write('mediaType: $mediaType, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    santriId,
    halaqohId,
    dicatatOlehPencatatId,
    jenis,
    tipeInput,
    cakupan,
    surah,
    surahNoDari,
    surahNoSampai,
    ayatDari,
    ayatSampai,
    juz,
    juzSampai,
    penuh,
    halamanDari,
    halamanSampai,
    penilaian,
    catatan,
    tanggal,
    mediaPath,
    mediaType,
    createdAt,
    updatedAt,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SetoranEntryData &&
          other.id == this.id &&
          other.santriId == this.santriId &&
          other.halaqohId == this.halaqohId &&
          other.dicatatOlehPencatatId == this.dicatatOlehPencatatId &&
          other.jenis == this.jenis &&
          other.tipeInput == this.tipeInput &&
          other.cakupan == this.cakupan &&
          other.surah == this.surah &&
          other.surahNoDari == this.surahNoDari &&
          other.surahNoSampai == this.surahNoSampai &&
          other.ayatDari == this.ayatDari &&
          other.ayatSampai == this.ayatSampai &&
          other.juz == this.juz &&
          other.juzSampai == this.juzSampai &&
          other.penuh == this.penuh &&
          other.halamanDari == this.halamanDari &&
          other.halamanSampai == this.halamanSampai &&
          other.penilaian == this.penilaian &&
          other.catatan == this.catatan &&
          other.tanggal == this.tanggal &&
          other.mediaPath == this.mediaPath &&
          other.mediaType == this.mediaType &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class SetoranEntryCompanion extends UpdateCompanion<SetoranEntryData> {
  final Value<String> id;
  final Value<String> santriId;
  final Value<String> halaqohId;
  final Value<String> dicatatOlehPencatatId;
  final Value<String> jenis;
  final Value<String> tipeInput;
  final Value<String?> cakupan;
  final Value<String?> surah;
  final Value<int?> surahNoDari;
  final Value<int?> surahNoSampai;
  final Value<int?> ayatDari;
  final Value<int?> ayatSampai;
  final Value<int?> juz;
  final Value<int?> juzSampai;
  final Value<bool?> penuh;
  final Value<int?> halamanDari;
  final Value<int?> halamanSampai;
  final Value<String> penilaian;
  final Value<String?> catatan;
  final Value<int> tanggal;
  final Value<String?> mediaPath;
  final Value<String?> mediaType;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const SetoranEntryCompanion({
    this.id = const Value.absent(),
    this.santriId = const Value.absent(),
    this.halaqohId = const Value.absent(),
    this.dicatatOlehPencatatId = const Value.absent(),
    this.jenis = const Value.absent(),
    this.tipeInput = const Value.absent(),
    this.cakupan = const Value.absent(),
    this.surah = const Value.absent(),
    this.surahNoDari = const Value.absent(),
    this.surahNoSampai = const Value.absent(),
    this.ayatDari = const Value.absent(),
    this.ayatSampai = const Value.absent(),
    this.juz = const Value.absent(),
    this.juzSampai = const Value.absent(),
    this.penuh = const Value.absent(),
    this.halamanDari = const Value.absent(),
    this.halamanSampai = const Value.absent(),
    this.penilaian = const Value.absent(),
    this.catatan = const Value.absent(),
    this.tanggal = const Value.absent(),
    this.mediaPath = const Value.absent(),
    this.mediaType = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SetoranEntryCompanion.insert({
    required String id,
    required String santriId,
    required String halaqohId,
    required String dicatatOlehPencatatId,
    required String jenis,
    required String tipeInput,
    this.cakupan = const Value.absent(),
    this.surah = const Value.absent(),
    this.surahNoDari = const Value.absent(),
    this.surahNoSampai = const Value.absent(),
    this.ayatDari = const Value.absent(),
    this.ayatSampai = const Value.absent(),
    this.juz = const Value.absent(),
    this.juzSampai = const Value.absent(),
    this.penuh = const Value.absent(),
    this.halamanDari = const Value.absent(),
    this.halamanSampai = const Value.absent(),
    required String penilaian,
    this.catatan = const Value.absent(),
    required int tanggal,
    this.mediaPath = const Value.absent(),
    this.mediaType = const Value.absent(),
    required int createdAt,
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       santriId = Value(santriId),
       halaqohId = Value(halaqohId),
       dicatatOlehPencatatId = Value(dicatatOlehPencatatId),
       jenis = Value(jenis),
       tipeInput = Value(tipeInput),
       penilaian = Value(penilaian),
       tanggal = Value(tanggal),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<SetoranEntryData> custom({
    Expression<String>? id,
    Expression<String>? santriId,
    Expression<String>? halaqohId,
    Expression<String>? dicatatOlehPencatatId,
    Expression<String>? jenis,
    Expression<String>? tipeInput,
    Expression<String>? cakupan,
    Expression<String>? surah,
    Expression<int>? surahNoDari,
    Expression<int>? surahNoSampai,
    Expression<int>? ayatDari,
    Expression<int>? ayatSampai,
    Expression<int>? juz,
    Expression<int>? juzSampai,
    Expression<bool>? penuh,
    Expression<int>? halamanDari,
    Expression<int>? halamanSampai,
    Expression<String>? penilaian,
    Expression<String>? catatan,
    Expression<int>? tanggal,
    Expression<String>? mediaPath,
    Expression<String>? mediaType,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (santriId != null) 'santri_id': santriId,
      if (halaqohId != null) 'halaqoh_id': halaqohId,
      if (dicatatOlehPencatatId != null)
        'dicatat_oleh_pencatat_id': dicatatOlehPencatatId,
      if (jenis != null) 'jenis': jenis,
      if (tipeInput != null) 'tipe_input': tipeInput,
      if (cakupan != null) 'cakupan': cakupan,
      if (surah != null) 'surah': surah,
      if (surahNoDari != null) 'surah_no_dari': surahNoDari,
      if (surahNoSampai != null) 'surah_no_sampai': surahNoSampai,
      if (ayatDari != null) 'ayat_dari': ayatDari,
      if (ayatSampai != null) 'ayat_sampai': ayatSampai,
      if (juz != null) 'juz': juz,
      if (juzSampai != null) 'juz_sampai': juzSampai,
      if (penuh != null) 'penuh': penuh,
      if (halamanDari != null) 'halaman_dari': halamanDari,
      if (halamanSampai != null) 'halaman_sampai': halamanSampai,
      if (penilaian != null) 'penilaian': penilaian,
      if (catatan != null) 'catatan': catatan,
      if (tanggal != null) 'tanggal': tanggal,
      if (mediaPath != null) 'media_path': mediaPath,
      if (mediaType != null) 'media_type': mediaType,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SetoranEntryCompanion copyWith({
    Value<String>? id,
    Value<String>? santriId,
    Value<String>? halaqohId,
    Value<String>? dicatatOlehPencatatId,
    Value<String>? jenis,
    Value<String>? tipeInput,
    Value<String?>? cakupan,
    Value<String?>? surah,
    Value<int?>? surahNoDari,
    Value<int?>? surahNoSampai,
    Value<int?>? ayatDari,
    Value<int?>? ayatSampai,
    Value<int?>? juz,
    Value<int?>? juzSampai,
    Value<bool?>? penuh,
    Value<int?>? halamanDari,
    Value<int?>? halamanSampai,
    Value<String>? penilaian,
    Value<String?>? catatan,
    Value<int>? tanggal,
    Value<String?>? mediaPath,
    Value<String?>? mediaType,
    Value<int>? createdAt,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return SetoranEntryCompanion(
      id: id ?? this.id,
      santriId: santriId ?? this.santriId,
      halaqohId: halaqohId ?? this.halaqohId,
      dicatatOlehPencatatId:
          dicatatOlehPencatatId ?? this.dicatatOlehPencatatId,
      jenis: jenis ?? this.jenis,
      tipeInput: tipeInput ?? this.tipeInput,
      cakupan: cakupan ?? this.cakupan,
      surah: surah ?? this.surah,
      surahNoDari: surahNoDari ?? this.surahNoDari,
      surahNoSampai: surahNoSampai ?? this.surahNoSampai,
      ayatDari: ayatDari ?? this.ayatDari,
      ayatSampai: ayatSampai ?? this.ayatSampai,
      juz: juz ?? this.juz,
      juzSampai: juzSampai ?? this.juzSampai,
      penuh: penuh ?? this.penuh,
      halamanDari: halamanDari ?? this.halamanDari,
      halamanSampai: halamanSampai ?? this.halamanSampai,
      penilaian: penilaian ?? this.penilaian,
      catatan: catatan ?? this.catatan,
      tanggal: tanggal ?? this.tanggal,
      mediaPath: mediaPath ?? this.mediaPath,
      mediaType: mediaType ?? this.mediaType,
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
    if (santriId.present) {
      map['santri_id'] = Variable<String>(santriId.value);
    }
    if (halaqohId.present) {
      map['halaqoh_id'] = Variable<String>(halaqohId.value);
    }
    if (dicatatOlehPencatatId.present) {
      map['dicatat_oleh_pencatat_id'] = Variable<String>(
        dicatatOlehPencatatId.value,
      );
    }
    if (jenis.present) {
      map['jenis'] = Variable<String>(jenis.value);
    }
    if (tipeInput.present) {
      map['tipe_input'] = Variable<String>(tipeInput.value);
    }
    if (cakupan.present) {
      map['cakupan'] = Variable<String>(cakupan.value);
    }
    if (surah.present) {
      map['surah'] = Variable<String>(surah.value);
    }
    if (surahNoDari.present) {
      map['surah_no_dari'] = Variable<int>(surahNoDari.value);
    }
    if (surahNoSampai.present) {
      map['surah_no_sampai'] = Variable<int>(surahNoSampai.value);
    }
    if (ayatDari.present) {
      map['ayat_dari'] = Variable<int>(ayatDari.value);
    }
    if (ayatSampai.present) {
      map['ayat_sampai'] = Variable<int>(ayatSampai.value);
    }
    if (juz.present) {
      map['juz'] = Variable<int>(juz.value);
    }
    if (juzSampai.present) {
      map['juz_sampai'] = Variable<int>(juzSampai.value);
    }
    if (penuh.present) {
      map['penuh'] = Variable<bool>(penuh.value);
    }
    if (halamanDari.present) {
      map['halaman_dari'] = Variable<int>(halamanDari.value);
    }
    if (halamanSampai.present) {
      map['halaman_sampai'] = Variable<int>(halamanSampai.value);
    }
    if (penilaian.present) {
      map['penilaian'] = Variable<String>(penilaian.value);
    }
    if (catatan.present) {
      map['catatan'] = Variable<String>(catatan.value);
    }
    if (tanggal.present) {
      map['tanggal'] = Variable<int>(tanggal.value);
    }
    if (mediaPath.present) {
      map['media_path'] = Variable<String>(mediaPath.value);
    }
    if (mediaType.present) {
      map['media_type'] = Variable<String>(mediaType.value);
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
    return (StringBuffer('SetoranEntryCompanion(')
          ..write('id: $id, ')
          ..write('santriId: $santriId, ')
          ..write('halaqohId: $halaqohId, ')
          ..write('dicatatOlehPencatatId: $dicatatOlehPencatatId, ')
          ..write('jenis: $jenis, ')
          ..write('tipeInput: $tipeInput, ')
          ..write('cakupan: $cakupan, ')
          ..write('surah: $surah, ')
          ..write('surahNoDari: $surahNoDari, ')
          ..write('surahNoSampai: $surahNoSampai, ')
          ..write('ayatDari: $ayatDari, ')
          ..write('ayatSampai: $ayatSampai, ')
          ..write('juz: $juz, ')
          ..write('juzSampai: $juzSampai, ')
          ..write('penuh: $penuh, ')
          ..write('halamanDari: $halamanDari, ')
          ..write('halamanSampai: $halamanSampai, ')
          ..write('penilaian: $penilaian, ')
          ..write('catatan: $catatan, ')
          ..write('tanggal: $tanggal, ')
          ..write('mediaPath: $mediaPath, ')
          ..write('mediaType: $mediaType, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $BackupLogTable extends BackupLog
    with TableInfo<$BackupLogTable, BackupLogData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BackupLogTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _timestampMeta = const VerificationMeta(
    'timestamp',
  );
  @override
  late final GeneratedColumn<int> timestamp = GeneratedColumn<int>(
    'timestamp',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _jenisMeta = const VerificationMeta('jenis');
  @override
  late final GeneratedColumn<String> jenis = GeneratedColumn<String>(
    'jenis',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    $customConstraints: 'NOT NULL CHECK (jenis IN (\'backup\', \'restore\'))',
    defaultValue: const Constant('backup'),
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints: 'NOT NULL CHECK (status IN (\'sukses\', \'gagal\'))',
  );
  static const VerificationMeta _jumlahRecordMeta = const VerificationMeta(
    'jumlahRecord',
  );
  @override
  late final GeneratedColumn<int> jumlahRecord = GeneratedColumn<int>(
    'jumlah_record',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _driveFileIdMeta = const VerificationMeta(
    'driveFileId',
  );
  @override
  late final GeneratedColumn<String> driveFileId = GeneratedColumn<String>(
    'drive_file_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _durasiMsMeta = const VerificationMeta(
    'durasiMs',
  );
  @override
  late final GeneratedColumn<int> durasiMs = GeneratedColumn<int>(
    'durasi_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ukuranBytesMeta = const VerificationMeta(
    'ukuranBytes',
  );
  @override
  late final GeneratedColumn<int> ukuranBytes = GeneratedColumn<int>(
    'ukuran_bytes',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    timestamp,
    jenis,
    status,
    jumlahRecord,
    driveFileId,
    durasiMs,
    ukuranBytes,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'backup_log';
  @override
  VerificationContext validateIntegrity(
    Insertable<BackupLogData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('timestamp')) {
      context.handle(
        _timestampMeta,
        timestamp.isAcceptableOrUnknown(data['timestamp']!, _timestampMeta),
      );
    } else if (isInserting) {
      context.missing(_timestampMeta);
    }
    if (data.containsKey('jenis')) {
      context.handle(
        _jenisMeta,
        jenis.isAcceptableOrUnknown(data['jenis']!, _jenisMeta),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('jumlah_record')) {
      context.handle(
        _jumlahRecordMeta,
        jumlahRecord.isAcceptableOrUnknown(
          data['jumlah_record']!,
          _jumlahRecordMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_jumlahRecordMeta);
    }
    if (data.containsKey('drive_file_id')) {
      context.handle(
        _driveFileIdMeta,
        driveFileId.isAcceptableOrUnknown(
          data['drive_file_id']!,
          _driveFileIdMeta,
        ),
      );
    }
    if (data.containsKey('durasi_ms')) {
      context.handle(
        _durasiMsMeta,
        durasiMs.isAcceptableOrUnknown(data['durasi_ms']!, _durasiMsMeta),
      );
    }
    if (data.containsKey('ukuran_bytes')) {
      context.handle(
        _ukuranBytesMeta,
        ukuranBytes.isAcceptableOrUnknown(
          data['ukuran_bytes']!,
          _ukuranBytesMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  BackupLogData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BackupLogData(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      timestamp: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}timestamp'],
      )!,
      jenis: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}jenis'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      jumlahRecord: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}jumlah_record'],
      )!,
      driveFileId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}drive_file_id'],
      ),
      durasiMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}durasi_ms'],
      ),
      ukuranBytes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}ukuran_bytes'],
      ),
    );
  }

  @override
  $BackupLogTable createAlias(String alias) {
    return $BackupLogTable(attachedDatabase, alias);
  }
}

class BackupLogData extends DataClass implements Insertable<BackupLogData> {
  final String id;

  /// Kapan backup/restore terjadi (Unix timestamp)
  final int timestamp;

  /// 'backup' atau 'restore'.
  ///
  /// Kolom ditambahkan di migrasi v13 (lihat AppDatabase.migration,
  /// `from < 13`) — sebelum ini tabel HANYA mencatat backup, restore
  /// (operasi paling berisiko di seluruh fitur ini: menghapus SEMUA
  /// data lokal lalu ganti dengan data dari Drive) tidak punya jejak
  /// audit sama sekali. Default `'backup'` dipakai untuk baris lama
  /// lewat migrasi supaya CHECK constraint tetap terpenuhi dan makna
  /// historisnya tetap benar (baris lama memang seluruhnya backup).
  final String jenis;

  /// 'sukses' atau 'gagal'
  final String status;

  /// Jumlah total record yang di-backup/di-restore saat itu
  final int jumlahRecord;

  /// ID file di Google Drive App Folder. Untuk baris `jenis = 'backup'`,
  /// dipakai untuk restore nanti; untuk baris `jenis = 'restore'`,
  /// dicatat sebagai referensi file mana yang jadi sumber pemulihan.
  final String? driveFileId;

  /// Durasi proses backup/restore dalam milidetik, dari mulai sampai
  /// selesai (sukses maupun gagal). Nullable — kolom ditambahkan di
  /// migrasi v14 (lihat AppDatabase.migration, `from < 14`), baris
  /// lama tidak punya data ini dan TIDAK ditebak (beda dari durasi
  /// sungguhan yang bisa menyesatkan kalau diisi angka pura-pura).
  ///
  /// Temuan 11 (audit): tanpa metrik ini, laporan pengguna pesantren
  /// ("backup saya lama sekali") sulit dibedakan dari "gagal karena
  /// auth" hanya lewat status+jumlahRecord yang sudah ada.
  final int? durasiMs;

  /// Ukuran total file yang diunggah/diunduh (bytes) — untuk backup:
  /// gabungan JSON snapshot + zip foto (kalau ada); untuk restore:
  /// JSON snapshot yang diunduh + zip foto (kalau ada). Nullable
  /// dengan alasan yang sama seperti [durasiMs] — kolom baru migrasi
  /// v14, baris lama tidak punya data ini.
  final int? ukuranBytes;
  const BackupLogData({
    required this.id,
    required this.timestamp,
    required this.jenis,
    required this.status,
    required this.jumlahRecord,
    this.driveFileId,
    this.durasiMs,
    this.ukuranBytes,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['timestamp'] = Variable<int>(timestamp);
    map['jenis'] = Variable<String>(jenis);
    map['status'] = Variable<String>(status);
    map['jumlah_record'] = Variable<int>(jumlahRecord);
    if (!nullToAbsent || driveFileId != null) {
      map['drive_file_id'] = Variable<String>(driveFileId);
    }
    if (!nullToAbsent || durasiMs != null) {
      map['durasi_ms'] = Variable<int>(durasiMs);
    }
    if (!nullToAbsent || ukuranBytes != null) {
      map['ukuran_bytes'] = Variable<int>(ukuranBytes);
    }
    return map;
  }

  BackupLogCompanion toCompanion(bool nullToAbsent) {
    return BackupLogCompanion(
      id: Value(id),
      timestamp: Value(timestamp),
      jenis: Value(jenis),
      status: Value(status),
      jumlahRecord: Value(jumlahRecord),
      driveFileId: driveFileId == null && nullToAbsent
          ? const Value.absent()
          : Value(driveFileId),
      durasiMs: durasiMs == null && nullToAbsent
          ? const Value.absent()
          : Value(durasiMs),
      ukuranBytes: ukuranBytes == null && nullToAbsent
          ? const Value.absent()
          : Value(ukuranBytes),
    );
  }

  factory BackupLogData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BackupLogData(
      id: serializer.fromJson<String>(json['id']),
      timestamp: serializer.fromJson<int>(json['timestamp']),
      jenis: serializer.fromJson<String>(json['jenis']),
      status: serializer.fromJson<String>(json['status']),
      jumlahRecord: serializer.fromJson<int>(json['jumlahRecord']),
      driveFileId: serializer.fromJson<String?>(json['driveFileId']),
      durasiMs: serializer.fromJson<int?>(json['durasiMs']),
      ukuranBytes: serializer.fromJson<int?>(json['ukuranBytes']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'timestamp': serializer.toJson<int>(timestamp),
      'jenis': serializer.toJson<String>(jenis),
      'status': serializer.toJson<String>(status),
      'jumlahRecord': serializer.toJson<int>(jumlahRecord),
      'driveFileId': serializer.toJson<String?>(driveFileId),
      'durasiMs': serializer.toJson<int?>(durasiMs),
      'ukuranBytes': serializer.toJson<int?>(ukuranBytes),
    };
  }

  BackupLogData copyWith({
    String? id,
    int? timestamp,
    String? jenis,
    String? status,
    int? jumlahRecord,
    Value<String?> driveFileId = const Value.absent(),
    Value<int?> durasiMs = const Value.absent(),
    Value<int?> ukuranBytes = const Value.absent(),
  }) => BackupLogData(
    id: id ?? this.id,
    timestamp: timestamp ?? this.timestamp,
    jenis: jenis ?? this.jenis,
    status: status ?? this.status,
    jumlahRecord: jumlahRecord ?? this.jumlahRecord,
    driveFileId: driveFileId.present ? driveFileId.value : this.driveFileId,
    durasiMs: durasiMs.present ? durasiMs.value : this.durasiMs,
    ukuranBytes: ukuranBytes.present ? ukuranBytes.value : this.ukuranBytes,
  );
  BackupLogData copyWithCompanion(BackupLogCompanion data) {
    return BackupLogData(
      id: data.id.present ? data.id.value : this.id,
      timestamp: data.timestamp.present ? data.timestamp.value : this.timestamp,
      jenis: data.jenis.present ? data.jenis.value : this.jenis,
      status: data.status.present ? data.status.value : this.status,
      jumlahRecord: data.jumlahRecord.present
          ? data.jumlahRecord.value
          : this.jumlahRecord,
      driveFileId: data.driveFileId.present
          ? data.driveFileId.value
          : this.driveFileId,
      durasiMs: data.durasiMs.present ? data.durasiMs.value : this.durasiMs,
      ukuranBytes: data.ukuranBytes.present
          ? data.ukuranBytes.value
          : this.ukuranBytes,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BackupLogData(')
          ..write('id: $id, ')
          ..write('timestamp: $timestamp, ')
          ..write('jenis: $jenis, ')
          ..write('status: $status, ')
          ..write('jumlahRecord: $jumlahRecord, ')
          ..write('driveFileId: $driveFileId, ')
          ..write('durasiMs: $durasiMs, ')
          ..write('ukuranBytes: $ukuranBytes')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    timestamp,
    jenis,
    status,
    jumlahRecord,
    driveFileId,
    durasiMs,
    ukuranBytes,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BackupLogData &&
          other.id == this.id &&
          other.timestamp == this.timestamp &&
          other.jenis == this.jenis &&
          other.status == this.status &&
          other.jumlahRecord == this.jumlahRecord &&
          other.driveFileId == this.driveFileId &&
          other.durasiMs == this.durasiMs &&
          other.ukuranBytes == this.ukuranBytes);
}

class BackupLogCompanion extends UpdateCompanion<BackupLogData> {
  final Value<String> id;
  final Value<int> timestamp;
  final Value<String> jenis;
  final Value<String> status;
  final Value<int> jumlahRecord;
  final Value<String?> driveFileId;
  final Value<int?> durasiMs;
  final Value<int?> ukuranBytes;
  final Value<int> rowid;
  const BackupLogCompanion({
    this.id = const Value.absent(),
    this.timestamp = const Value.absent(),
    this.jenis = const Value.absent(),
    this.status = const Value.absent(),
    this.jumlahRecord = const Value.absent(),
    this.driveFileId = const Value.absent(),
    this.durasiMs = const Value.absent(),
    this.ukuranBytes = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  BackupLogCompanion.insert({
    required String id,
    required int timestamp,
    this.jenis = const Value.absent(),
    required String status,
    required int jumlahRecord,
    this.driveFileId = const Value.absent(),
    this.durasiMs = const Value.absent(),
    this.ukuranBytes = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       timestamp = Value(timestamp),
       status = Value(status),
       jumlahRecord = Value(jumlahRecord);
  static Insertable<BackupLogData> custom({
    Expression<String>? id,
    Expression<int>? timestamp,
    Expression<String>? jenis,
    Expression<String>? status,
    Expression<int>? jumlahRecord,
    Expression<String>? driveFileId,
    Expression<int>? durasiMs,
    Expression<int>? ukuranBytes,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (timestamp != null) 'timestamp': timestamp,
      if (jenis != null) 'jenis': jenis,
      if (status != null) 'status': status,
      if (jumlahRecord != null) 'jumlah_record': jumlahRecord,
      if (driveFileId != null) 'drive_file_id': driveFileId,
      if (durasiMs != null) 'durasi_ms': durasiMs,
      if (ukuranBytes != null) 'ukuran_bytes': ukuranBytes,
      if (rowid != null) 'rowid': rowid,
    });
  }

  BackupLogCompanion copyWith({
    Value<String>? id,
    Value<int>? timestamp,
    Value<String>? jenis,
    Value<String>? status,
    Value<int>? jumlahRecord,
    Value<String?>? driveFileId,
    Value<int?>? durasiMs,
    Value<int?>? ukuranBytes,
    Value<int>? rowid,
  }) {
    return BackupLogCompanion(
      id: id ?? this.id,
      timestamp: timestamp ?? this.timestamp,
      jenis: jenis ?? this.jenis,
      status: status ?? this.status,
      jumlahRecord: jumlahRecord ?? this.jumlahRecord,
      driveFileId: driveFileId ?? this.driveFileId,
      durasiMs: durasiMs ?? this.durasiMs,
      ukuranBytes: ukuranBytes ?? this.ukuranBytes,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (timestamp.present) {
      map['timestamp'] = Variable<int>(timestamp.value);
    }
    if (jenis.present) {
      map['jenis'] = Variable<String>(jenis.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (jumlahRecord.present) {
      map['jumlah_record'] = Variable<int>(jumlahRecord.value);
    }
    if (driveFileId.present) {
      map['drive_file_id'] = Variable<String>(driveFileId.value);
    }
    if (durasiMs.present) {
      map['durasi_ms'] = Variable<int>(durasiMs.value);
    }
    if (ukuranBytes.present) {
      map['ukuran_bytes'] = Variable<int>(ukuranBytes.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BackupLogCompanion(')
          ..write('id: $id, ')
          ..write('timestamp: $timestamp, ')
          ..write('jenis: $jenis, ')
          ..write('status: $status, ')
          ..write('jumlahRecord: $jumlahRecord, ')
          ..write('driveFileId: $driveFileId, ')
          ..write('durasiMs: $durasiMs, ')
          ..write('ukuranBytes: $ukuranBytes, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $KehadiranTable extends Kehadiran
    with TableInfo<$KehadiranTable, KehadiranData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $KehadiranTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _santriIdMeta = const VerificationMeta(
    'santriId',
  );
  @override
  late final GeneratedColumn<String> santriId = GeneratedColumn<String>(
    'santri_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _halaqohIdMeta = const VerificationMeta(
    'halaqohId',
  );
  @override
  late final GeneratedColumn<String> halaqohId = GeneratedColumn<String>(
    'halaqoh_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _tanggalMeta = const VerificationMeta(
    'tanggal',
  );
  @override
  late final GeneratedColumn<int> tanggal = GeneratedColumn<int>(
    'tanggal',
    aliasedName,
    false,
    type: DriftSqlType.int,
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
    $customConstraints:
        'NOT NULL CHECK (status IN (\'izin\', \'sakit\', \'alpa\'))',
  );
  static const VerificationMeta _catatanMeta = const VerificationMeta(
    'catatan',
  );
  @override
  late final GeneratedColumn<String> catatan = GeneratedColumn<String>(
    'catatan',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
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
    santriId,
    halaqohId,
    tanggal,
    status,
    catatan,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'kehadiran';
  @override
  VerificationContext validateIntegrity(
    Insertable<KehadiranData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('santri_id')) {
      context.handle(
        _santriIdMeta,
        santriId.isAcceptableOrUnknown(data['santri_id']!, _santriIdMeta),
      );
    } else if (isInserting) {
      context.missing(_santriIdMeta);
    }
    if (data.containsKey('halaqoh_id')) {
      context.handle(
        _halaqohIdMeta,
        halaqohId.isAcceptableOrUnknown(data['halaqoh_id']!, _halaqohIdMeta),
      );
    } else if (isInserting) {
      context.missing(_halaqohIdMeta);
    }
    if (data.containsKey('tanggal')) {
      context.handle(
        _tanggalMeta,
        tanggal.isAcceptableOrUnknown(data['tanggal']!, _tanggalMeta),
      );
    } else if (isInserting) {
      context.missing(_tanggalMeta);
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('catatan')) {
      context.handle(
        _catatanMeta,
        catatan.isAcceptableOrUnknown(data['catatan']!, _catatanMeta),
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
  KehadiranData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return KehadiranData(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      santriId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}santri_id'],
      )!,
      halaqohId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}halaqoh_id'],
      )!,
      tanggal: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}tanggal'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      catatan: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}catatan'],
      ),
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
  $KehadiranTable createAlias(String alias) {
    return $KehadiranTable(attachedDatabase, alias);
  }
}

class KehadiranData extends DataClass implements Insertable<KehadiranData> {
  final String id;
  final String santriId;

  /// Denormalisasi sengaja — sama seperti SetoranEntry.halaqohId,
  /// mempercepat query rekap per halaqoh tanpa join.
  final String halaqohId;

  /// Unix timestamp (detik) — tanggal ketidakhadiran, bukan tanggal
  /// input (lihat AppTimestamp).
  final int tanggal;

  /// 'izin', 'sakit', atau 'alpa'
  final String status;

  /// Catatan tambahan, opsional (mis. alasan izin).
  final String? catatan;

  /// Unix timestamp
  final int createdAt;

  /// Unix timestamp — dasar resolve konflik saat merge
  final int updatedAt;
  const KehadiranData({
    required this.id,
    required this.santriId,
    required this.halaqohId,
    required this.tanggal,
    required this.status,
    this.catatan,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['santri_id'] = Variable<String>(santriId);
    map['halaqoh_id'] = Variable<String>(halaqohId);
    map['tanggal'] = Variable<int>(tanggal);
    map['status'] = Variable<String>(status);
    if (!nullToAbsent || catatan != null) {
      map['catatan'] = Variable<String>(catatan);
    }
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  KehadiranCompanion toCompanion(bool nullToAbsent) {
    return KehadiranCompanion(
      id: Value(id),
      santriId: Value(santriId),
      halaqohId: Value(halaqohId),
      tanggal: Value(tanggal),
      status: Value(status),
      catatan: catatan == null && nullToAbsent
          ? const Value.absent()
          : Value(catatan),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory KehadiranData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return KehadiranData(
      id: serializer.fromJson<String>(json['id']),
      santriId: serializer.fromJson<String>(json['santriId']),
      halaqohId: serializer.fromJson<String>(json['halaqohId']),
      tanggal: serializer.fromJson<int>(json['tanggal']),
      status: serializer.fromJson<String>(json['status']),
      catatan: serializer.fromJson<String?>(json['catatan']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'santriId': serializer.toJson<String>(santriId),
      'halaqohId': serializer.toJson<String>(halaqohId),
      'tanggal': serializer.toJson<int>(tanggal),
      'status': serializer.toJson<String>(status),
      'catatan': serializer.toJson<String?>(catatan),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  KehadiranData copyWith({
    String? id,
    String? santriId,
    String? halaqohId,
    int? tanggal,
    String? status,
    Value<String?> catatan = const Value.absent(),
    int? createdAt,
    int? updatedAt,
  }) => KehadiranData(
    id: id ?? this.id,
    santriId: santriId ?? this.santriId,
    halaqohId: halaqohId ?? this.halaqohId,
    tanggal: tanggal ?? this.tanggal,
    status: status ?? this.status,
    catatan: catatan.present ? catatan.value : this.catatan,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  KehadiranData copyWithCompanion(KehadiranCompanion data) {
    return KehadiranData(
      id: data.id.present ? data.id.value : this.id,
      santriId: data.santriId.present ? data.santriId.value : this.santriId,
      halaqohId: data.halaqohId.present ? data.halaqohId.value : this.halaqohId,
      tanggal: data.tanggal.present ? data.tanggal.value : this.tanggal,
      status: data.status.present ? data.status.value : this.status,
      catatan: data.catatan.present ? data.catatan.value : this.catatan,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('KehadiranData(')
          ..write('id: $id, ')
          ..write('santriId: $santriId, ')
          ..write('halaqohId: $halaqohId, ')
          ..write('tanggal: $tanggal, ')
          ..write('status: $status, ')
          ..write('catatan: $catatan, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    santriId,
    halaqohId,
    tanggal,
    status,
    catatan,
    createdAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is KehadiranData &&
          other.id == this.id &&
          other.santriId == this.santriId &&
          other.halaqohId == this.halaqohId &&
          other.tanggal == this.tanggal &&
          other.status == this.status &&
          other.catatan == this.catatan &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class KehadiranCompanion extends UpdateCompanion<KehadiranData> {
  final Value<String> id;
  final Value<String> santriId;
  final Value<String> halaqohId;
  final Value<int> tanggal;
  final Value<String> status;
  final Value<String?> catatan;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const KehadiranCompanion({
    this.id = const Value.absent(),
    this.santriId = const Value.absent(),
    this.halaqohId = const Value.absent(),
    this.tanggal = const Value.absent(),
    this.status = const Value.absent(),
    this.catatan = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  KehadiranCompanion.insert({
    required String id,
    required String santriId,
    required String halaqohId,
    required int tanggal,
    required String status,
    this.catatan = const Value.absent(),
    required int createdAt,
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       santriId = Value(santriId),
       halaqohId = Value(halaqohId),
       tanggal = Value(tanggal),
       status = Value(status),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<KehadiranData> custom({
    Expression<String>? id,
    Expression<String>? santriId,
    Expression<String>? halaqohId,
    Expression<int>? tanggal,
    Expression<String>? status,
    Expression<String>? catatan,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (santriId != null) 'santri_id': santriId,
      if (halaqohId != null) 'halaqoh_id': halaqohId,
      if (tanggal != null) 'tanggal': tanggal,
      if (status != null) 'status': status,
      if (catatan != null) 'catatan': catatan,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  KehadiranCompanion copyWith({
    Value<String>? id,
    Value<String>? santriId,
    Value<String>? halaqohId,
    Value<int>? tanggal,
    Value<String>? status,
    Value<String?>? catatan,
    Value<int>? createdAt,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return KehadiranCompanion(
      id: id ?? this.id,
      santriId: santriId ?? this.santriId,
      halaqohId: halaqohId ?? this.halaqohId,
      tanggal: tanggal ?? this.tanggal,
      status: status ?? this.status,
      catatan: catatan ?? this.catatan,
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
    if (santriId.present) {
      map['santri_id'] = Variable<String>(santriId.value);
    }
    if (halaqohId.present) {
      map['halaqoh_id'] = Variable<String>(halaqohId.value);
    }
    if (tanggal.present) {
      map['tanggal'] = Variable<int>(tanggal.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (catatan.present) {
      map['catatan'] = Variable<String>(catatan.value);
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
    return (StringBuffer('KehadiranCompanion(')
          ..write('id: $id, ')
          ..write('santriId: $santriId, ')
          ..write('halaqohId: $halaqohId, ')
          ..write('tanggal: $tanggal, ')
          ..write('status: $status, ')
          ..write('catatan: $catatan, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $UjianKenaikanTable extends UjianKenaikan
    with TableInfo<$UjianKenaikanTable, UjianKenaikanData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $UjianKenaikanTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _santriIdMeta = const VerificationMeta(
    'santriId',
  );
  @override
  late final GeneratedColumn<String> santriId = GeneratedColumn<String>(
    'santri_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _halaqohIdMeta = const VerificationMeta(
    'halaqohId',
  );
  @override
  late final GeneratedColumn<String> halaqohId = GeneratedColumn<String>(
    'halaqoh_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _cakupanMeta = const VerificationMeta(
    'cakupan',
  );
  @override
  late final GeneratedColumn<String> cakupan = GeneratedColumn<String>(
    'cakupan',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _jenisTesMeta = const VerificationMeta(
    'jenisTes',
  );
  @override
  late final GeneratedColumn<String> jenisTes = GeneratedColumn<String>(
    'jenis_tes',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _hasilMeta = const VerificationMeta('hasil');
  @override
  late final GeneratedColumn<String> hasil = GeneratedColumn<String>(
    'hasil',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    $customConstraints:
        'NOT NULL CHECK (hasil IN (\'lulus\', \'tidak_lulus\'))',
  );
  static const VerificationMeta _catatanMeta = const VerificationMeta(
    'catatan',
  );
  @override
  late final GeneratedColumn<String> catatan = GeneratedColumn<String>(
    'catatan',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _tanggalMeta = const VerificationMeta(
    'tanggal',
  );
  @override
  late final GeneratedColumn<int> tanggal = GeneratedColumn<int>(
    'tanggal',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dicatatOlehPencatatIdMeta =
      const VerificationMeta('dicatatOlehPencatatId');
  @override
  late final GeneratedColumn<String> dicatatOlehPencatatId =
      GeneratedColumn<String>(
        'dicatat_oleh_pencatat_id',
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
  List<GeneratedColumn> get $columns => [
    id,
    santriId,
    halaqohId,
    cakupan,
    jenisTes,
    hasil,
    catatan,
    tanggal,
    dicatatOlehPencatatId,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'ujian_kenaikan';
  @override
  VerificationContext validateIntegrity(
    Insertable<UjianKenaikanData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('santri_id')) {
      context.handle(
        _santriIdMeta,
        santriId.isAcceptableOrUnknown(data['santri_id']!, _santriIdMeta),
      );
    } else if (isInserting) {
      context.missing(_santriIdMeta);
    }
    if (data.containsKey('halaqoh_id')) {
      context.handle(
        _halaqohIdMeta,
        halaqohId.isAcceptableOrUnknown(data['halaqoh_id']!, _halaqohIdMeta),
      );
    } else if (isInserting) {
      context.missing(_halaqohIdMeta);
    }
    if (data.containsKey('cakupan')) {
      context.handle(
        _cakupanMeta,
        cakupan.isAcceptableOrUnknown(data['cakupan']!, _cakupanMeta),
      );
    } else if (isInserting) {
      context.missing(_cakupanMeta);
    }
    if (data.containsKey('jenis_tes')) {
      context.handle(
        _jenisTesMeta,
        jenisTes.isAcceptableOrUnknown(data['jenis_tes']!, _jenisTesMeta),
      );
    } else if (isInserting) {
      context.missing(_jenisTesMeta);
    }
    if (data.containsKey('hasil')) {
      context.handle(
        _hasilMeta,
        hasil.isAcceptableOrUnknown(data['hasil']!, _hasilMeta),
      );
    } else if (isInserting) {
      context.missing(_hasilMeta);
    }
    if (data.containsKey('catatan')) {
      context.handle(
        _catatanMeta,
        catatan.isAcceptableOrUnknown(data['catatan']!, _catatanMeta),
      );
    }
    if (data.containsKey('tanggal')) {
      context.handle(
        _tanggalMeta,
        tanggal.isAcceptableOrUnknown(data['tanggal']!, _tanggalMeta),
      );
    } else if (isInserting) {
      context.missing(_tanggalMeta);
    }
    if (data.containsKey('dicatat_oleh_pencatat_id')) {
      context.handle(
        _dicatatOlehPencatatIdMeta,
        dicatatOlehPencatatId.isAcceptableOrUnknown(
          data['dicatat_oleh_pencatat_id']!,
          _dicatatOlehPencatatIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_dicatatOlehPencatatIdMeta);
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
  UjianKenaikanData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return UjianKenaikanData(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      santriId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}santri_id'],
      )!,
      halaqohId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}halaqoh_id'],
      )!,
      cakupan: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cakupan'],
      )!,
      jenisTes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}jenis_tes'],
      )!,
      hasil: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}hasil'],
      )!,
      catatan: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}catatan'],
      ),
      tanggal: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}tanggal'],
      )!,
      dicatatOlehPencatatId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}dicatat_oleh_pencatat_id'],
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
  $UjianKenaikanTable createAlias(String alias) {
    return $UjianKenaikanTable(attachedDatabase, alias);
  }
}

class UjianKenaikanData extends DataClass
    implements Insertable<UjianKenaikanData> {
  final String id;
  final String santriId;

  /// Denormalisasi sengaja — sama seperti SetoranEntry.halaqohId dan
  /// Kehadiran.halaqohId, mempercepat query per halaqoh tanpa join.
  final String halaqohId;

  /// Cakupan yang diuji — TEKS BEBAS ("Juz 5", "Al-Mulk", "Ayat 1-100
  /// Al-Baqarah", dst). Sengaja tidak distrukturkan jadi `int juz`
  /// karena cakupan tes bervariasi antar metode pondok: ada yang per
  /// juz, ada yang per surah, ada yang per rentang ayat. Memaksakan
  /// satu struktur numerik akan salah merepresentasikan cakupan yang
  /// sebenarnya diuji pencatat.
  final String cakupan;

  /// Jenis tes — TEKS BEBAS ("Tasmi'", "Tanya Jawab", dst), pencatat
  /// ketik sendiri tanpa daftar baku, karena jenis tes juga bervariasi
  /// antar pondok/ustadz.
  final String jenisTes;

  /// 'lulus' atau 'tidak_lulus'
  final String hasil;

  /// Catatan tambahan, opsional (mis. alasan tidak lulus, evaluasi
  /// ustadz).
  final String? catatan;

  /// Unix timestamp (detik) — tanggal ujian dilaksanakan.
  final int tanggal;
  final String dicatatOlehPencatatId;

  /// Unix timestamp
  final int createdAt;

  /// Unix timestamp — dasar resolve konflik saat merge
  final int updatedAt;
  const UjianKenaikanData({
    required this.id,
    required this.santriId,
    required this.halaqohId,
    required this.cakupan,
    required this.jenisTes,
    required this.hasil,
    this.catatan,
    required this.tanggal,
    required this.dicatatOlehPencatatId,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['santri_id'] = Variable<String>(santriId);
    map['halaqoh_id'] = Variable<String>(halaqohId);
    map['cakupan'] = Variable<String>(cakupan);
    map['jenis_tes'] = Variable<String>(jenisTes);
    map['hasil'] = Variable<String>(hasil);
    if (!nullToAbsent || catatan != null) {
      map['catatan'] = Variable<String>(catatan);
    }
    map['tanggal'] = Variable<int>(tanggal);
    map['dicatat_oleh_pencatat_id'] = Variable<String>(dicatatOlehPencatatId);
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  UjianKenaikanCompanion toCompanion(bool nullToAbsent) {
    return UjianKenaikanCompanion(
      id: Value(id),
      santriId: Value(santriId),
      halaqohId: Value(halaqohId),
      cakupan: Value(cakupan),
      jenisTes: Value(jenisTes),
      hasil: Value(hasil),
      catatan: catatan == null && nullToAbsent
          ? const Value.absent()
          : Value(catatan),
      tanggal: Value(tanggal),
      dicatatOlehPencatatId: Value(dicatatOlehPencatatId),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory UjianKenaikanData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return UjianKenaikanData(
      id: serializer.fromJson<String>(json['id']),
      santriId: serializer.fromJson<String>(json['santriId']),
      halaqohId: serializer.fromJson<String>(json['halaqohId']),
      cakupan: serializer.fromJson<String>(json['cakupan']),
      jenisTes: serializer.fromJson<String>(json['jenisTes']),
      hasil: serializer.fromJson<String>(json['hasil']),
      catatan: serializer.fromJson<String?>(json['catatan']),
      tanggal: serializer.fromJson<int>(json['tanggal']),
      dicatatOlehPencatatId: serializer.fromJson<String>(
        json['dicatatOlehPencatatId'],
      ),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'santriId': serializer.toJson<String>(santriId),
      'halaqohId': serializer.toJson<String>(halaqohId),
      'cakupan': serializer.toJson<String>(cakupan),
      'jenisTes': serializer.toJson<String>(jenisTes),
      'hasil': serializer.toJson<String>(hasil),
      'catatan': serializer.toJson<String?>(catatan),
      'tanggal': serializer.toJson<int>(tanggal),
      'dicatatOlehPencatatId': serializer.toJson<String>(dicatatOlehPencatatId),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  UjianKenaikanData copyWith({
    String? id,
    String? santriId,
    String? halaqohId,
    String? cakupan,
    String? jenisTes,
    String? hasil,
    Value<String?> catatan = const Value.absent(),
    int? tanggal,
    String? dicatatOlehPencatatId,
    int? createdAt,
    int? updatedAt,
  }) => UjianKenaikanData(
    id: id ?? this.id,
    santriId: santriId ?? this.santriId,
    halaqohId: halaqohId ?? this.halaqohId,
    cakupan: cakupan ?? this.cakupan,
    jenisTes: jenisTes ?? this.jenisTes,
    hasil: hasil ?? this.hasil,
    catatan: catatan.present ? catatan.value : this.catatan,
    tanggal: tanggal ?? this.tanggal,
    dicatatOlehPencatatId: dicatatOlehPencatatId ?? this.dicatatOlehPencatatId,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  UjianKenaikanData copyWithCompanion(UjianKenaikanCompanion data) {
    return UjianKenaikanData(
      id: data.id.present ? data.id.value : this.id,
      santriId: data.santriId.present ? data.santriId.value : this.santriId,
      halaqohId: data.halaqohId.present ? data.halaqohId.value : this.halaqohId,
      cakupan: data.cakupan.present ? data.cakupan.value : this.cakupan,
      jenisTes: data.jenisTes.present ? data.jenisTes.value : this.jenisTes,
      hasil: data.hasil.present ? data.hasil.value : this.hasil,
      catatan: data.catatan.present ? data.catatan.value : this.catatan,
      tanggal: data.tanggal.present ? data.tanggal.value : this.tanggal,
      dicatatOlehPencatatId: data.dicatatOlehPencatatId.present
          ? data.dicatatOlehPencatatId.value
          : this.dicatatOlehPencatatId,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('UjianKenaikanData(')
          ..write('id: $id, ')
          ..write('santriId: $santriId, ')
          ..write('halaqohId: $halaqohId, ')
          ..write('cakupan: $cakupan, ')
          ..write('jenisTes: $jenisTes, ')
          ..write('hasil: $hasil, ')
          ..write('catatan: $catatan, ')
          ..write('tanggal: $tanggal, ')
          ..write('dicatatOlehPencatatId: $dicatatOlehPencatatId, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    santriId,
    halaqohId,
    cakupan,
    jenisTes,
    hasil,
    catatan,
    tanggal,
    dicatatOlehPencatatId,
    createdAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is UjianKenaikanData &&
          other.id == this.id &&
          other.santriId == this.santriId &&
          other.halaqohId == this.halaqohId &&
          other.cakupan == this.cakupan &&
          other.jenisTes == this.jenisTes &&
          other.hasil == this.hasil &&
          other.catatan == this.catatan &&
          other.tanggal == this.tanggal &&
          other.dicatatOlehPencatatId == this.dicatatOlehPencatatId &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class UjianKenaikanCompanion extends UpdateCompanion<UjianKenaikanData> {
  final Value<String> id;
  final Value<String> santriId;
  final Value<String> halaqohId;
  final Value<String> cakupan;
  final Value<String> jenisTes;
  final Value<String> hasil;
  final Value<String?> catatan;
  final Value<int> tanggal;
  final Value<String> dicatatOlehPencatatId;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const UjianKenaikanCompanion({
    this.id = const Value.absent(),
    this.santriId = const Value.absent(),
    this.halaqohId = const Value.absent(),
    this.cakupan = const Value.absent(),
    this.jenisTes = const Value.absent(),
    this.hasil = const Value.absent(),
    this.catatan = const Value.absent(),
    this.tanggal = const Value.absent(),
    this.dicatatOlehPencatatId = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  UjianKenaikanCompanion.insert({
    required String id,
    required String santriId,
    required String halaqohId,
    required String cakupan,
    required String jenisTes,
    required String hasil,
    this.catatan = const Value.absent(),
    required int tanggal,
    required String dicatatOlehPencatatId,
    required int createdAt,
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       santriId = Value(santriId),
       halaqohId = Value(halaqohId),
       cakupan = Value(cakupan),
       jenisTes = Value(jenisTes),
       hasil = Value(hasil),
       tanggal = Value(tanggal),
       dicatatOlehPencatatId = Value(dicatatOlehPencatatId),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<UjianKenaikanData> custom({
    Expression<String>? id,
    Expression<String>? santriId,
    Expression<String>? halaqohId,
    Expression<String>? cakupan,
    Expression<String>? jenisTes,
    Expression<String>? hasil,
    Expression<String>? catatan,
    Expression<int>? tanggal,
    Expression<String>? dicatatOlehPencatatId,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (santriId != null) 'santri_id': santriId,
      if (halaqohId != null) 'halaqoh_id': halaqohId,
      if (cakupan != null) 'cakupan': cakupan,
      if (jenisTes != null) 'jenis_tes': jenisTes,
      if (hasil != null) 'hasil': hasil,
      if (catatan != null) 'catatan': catatan,
      if (tanggal != null) 'tanggal': tanggal,
      if (dicatatOlehPencatatId != null)
        'dicatat_oleh_pencatat_id': dicatatOlehPencatatId,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  UjianKenaikanCompanion copyWith({
    Value<String>? id,
    Value<String>? santriId,
    Value<String>? halaqohId,
    Value<String>? cakupan,
    Value<String>? jenisTes,
    Value<String>? hasil,
    Value<String?>? catatan,
    Value<int>? tanggal,
    Value<String>? dicatatOlehPencatatId,
    Value<int>? createdAt,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return UjianKenaikanCompanion(
      id: id ?? this.id,
      santriId: santriId ?? this.santriId,
      halaqohId: halaqohId ?? this.halaqohId,
      cakupan: cakupan ?? this.cakupan,
      jenisTes: jenisTes ?? this.jenisTes,
      hasil: hasil ?? this.hasil,
      catatan: catatan ?? this.catatan,
      tanggal: tanggal ?? this.tanggal,
      dicatatOlehPencatatId:
          dicatatOlehPencatatId ?? this.dicatatOlehPencatatId,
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
    if (santriId.present) {
      map['santri_id'] = Variable<String>(santriId.value);
    }
    if (halaqohId.present) {
      map['halaqoh_id'] = Variable<String>(halaqohId.value);
    }
    if (cakupan.present) {
      map['cakupan'] = Variable<String>(cakupan.value);
    }
    if (jenisTes.present) {
      map['jenis_tes'] = Variable<String>(jenisTes.value);
    }
    if (hasil.present) {
      map['hasil'] = Variable<String>(hasil.value);
    }
    if (catatan.present) {
      map['catatan'] = Variable<String>(catatan.value);
    }
    if (tanggal.present) {
      map['tanggal'] = Variable<int>(tanggal.value);
    }
    if (dicatatOlehPencatatId.present) {
      map['dicatat_oleh_pencatat_id'] = Variable<String>(
        dicatatOlehPencatatId.value,
      );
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
    return (StringBuffer('UjianKenaikanCompanion(')
          ..write('id: $id, ')
          ..write('santriId: $santriId, ')
          ..write('halaqohId: $halaqohId, ')
          ..write('cakupan: $cakupan, ')
          ..write('jenisTes: $jenisTes, ')
          ..write('hasil: $hasil, ')
          ..write('catatan: $catatan, ')
          ..write('tanggal: $tanggal, ')
          ..write('dicatatOlehPencatatId: $dicatatOlehPencatatId, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LiburTable extends Libur with TableInfo<$LiburTable, LiburData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LiburTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _halaqohIdMeta = const VerificationMeta(
    'halaqohId',
  );
  @override
  late final GeneratedColumn<String> halaqohId = GeneratedColumn<String>(
    'halaqoh_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _santriIdMeta = const VerificationMeta(
    'santriId',
  );
  @override
  late final GeneratedColumn<String> santriId = GeneratedColumn<String>(
    'santri_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _tipeMeta = const VerificationMeta('tipe');
  @override
  late final GeneratedColumn<int> tipe = GeneratedColumn<int>(
    'tipe',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _hariDalamMingguMeta = const VerificationMeta(
    'hariDalamMinggu',
  );
  @override
  late final GeneratedColumn<int> hariDalamMinggu = GeneratedColumn<int>(
    'hari_dalam_minggu',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _tanggalMulaiMeta = const VerificationMeta(
    'tanggalMulai',
  );
  @override
  late final GeneratedColumn<int> tanggalMulai = GeneratedColumn<int>(
    'tanggal_mulai',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _tanggalSelesaiMeta = const VerificationMeta(
    'tanggalSelesai',
  );
  @override
  late final GeneratedColumn<int> tanggalSelesai = GeneratedColumn<int>(
    'tanggal_selesai',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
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
    halaqohId,
    santriId,
    tipe,
    hariDalamMinggu,
    tanggalMulai,
    tanggalSelesai,
    label,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'libur';
  @override
  VerificationContext validateIntegrity(
    Insertable<LiburData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('halaqoh_id')) {
      context.handle(
        _halaqohIdMeta,
        halaqohId.isAcceptableOrUnknown(data['halaqoh_id']!, _halaqohIdMeta),
      );
    } else if (isInserting) {
      context.missing(_halaqohIdMeta);
    }
    if (data.containsKey('santri_id')) {
      context.handle(
        _santriIdMeta,
        santriId.isAcceptableOrUnknown(data['santri_id']!, _santriIdMeta),
      );
    }
    if (data.containsKey('tipe')) {
      context.handle(
        _tipeMeta,
        tipe.isAcceptableOrUnknown(data['tipe']!, _tipeMeta),
      );
    }
    if (data.containsKey('hari_dalam_minggu')) {
      context.handle(
        _hariDalamMingguMeta,
        hariDalamMinggu.isAcceptableOrUnknown(
          data['hari_dalam_minggu']!,
          _hariDalamMingguMeta,
        ),
      );
    }
    if (data.containsKey('tanggal_mulai')) {
      context.handle(
        _tanggalMulaiMeta,
        tanggalMulai.isAcceptableOrUnknown(
          data['tanggal_mulai']!,
          _tanggalMulaiMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_tanggalMulaiMeta);
    }
    if (data.containsKey('tanggal_selesai')) {
      context.handle(
        _tanggalSelesaiMeta,
        tanggalSelesai.isAcceptableOrUnknown(
          data['tanggal_selesai']!,
          _tanggalSelesaiMeta,
        ),
      );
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
  LiburData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LiburData(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      halaqohId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}halaqoh_id'],
      )!,
      santriId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}santri_id'],
      ),
      tipe: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}tipe'],
      )!,
      hariDalamMinggu: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}hari_dalam_minggu'],
      ),
      tanggalMulai: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}tanggal_mulai'],
      )!,
      tanggalSelesai: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}tanggal_selesai'],
      ),
      label: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}label'],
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
  $LiburTable createAlias(String alias) {
    return $LiburTable(attachedDatabase, alias);
  }
}

class LiburData extends DataClass implements Insertable<LiburData> {
  final String id;

  /// FK ke halaqoh.id — libur selalu terikat satu halaqoh (bahkan
  /// untuk libur personal), supaya query rekap per-halaqoh yang sudah
  /// ada polanya (denormalisasi halaqoh_id, lihat catatan di
  /// SetoranEntry/Kehadiran) tetap konsisten dan tidak perlu join ke
  /// Santri untuk libur global.
  final String halaqohId;

  /// NULL = libur global (seluruh halaqoh). Diisi = libur personal,
  /// hanya berlaku untuk santri ini.
  final String? santriId;

  /// 0 = RENTANG TANGGAL (default, perilaku asli tabel ini) — satu
  /// baris mewakili satu blok tanggal mulai—selesai yang eksplisit,
  /// mis. libur Idul Fitri atau santri pulang kampung.
  ///
  /// 1 = BERULANG MINGGUAN — satu baris mewakili SATU HARI dalam
  /// seminggu (lihat [hariDalamMinggu]) yang berulang terus selama
  /// aturan ini aktif, mis. "tiap Jumat libur" di pondok yang memang
  /// punya jadwal libur mingguan tetap. Sengaja satu kolom tipe pada
  /// tabel yang sama (bukan tabel terpisah `LiburMingguan`) — mengikuti
  /// pola nullable `santriId` di atas: satu tabel, makna berbeda lewat
  /// diskriminator, supaya seluruh query "apakah tanggal X libur"
  /// (LiburDao.adaLiburPadaTanggal dkk.) tetap cukup satu WHERE
  /// terhadap satu tabel, bukan union dua tabel.
  final int tipe;

  /// Hanya diisi kalau [tipe] = 1 (berulang mingguan). Nilai 1=Senin
  /// s.d. 7=Minggu — sama persis dengan konvensi `DateTime.weekday`
  /// bawaan Dart, supaya konversi tanggal→hari di layer DAO/repository
  /// tidak perlu tabel mapping sendiri. NULL kalau [tipe] = 0.
  final int? hariDalamMinggu;

  /// Unix timestamp (detik) — awal hari pertama libur berlaku,
  /// inklusif. Untuk [tipe] = 0: awal rentang tanggal. Untuk
  /// [tipe] = 1: sejak kapan aturan mingguan ini mulai berlaku (mis.
  /// Jumat SEBELUM tanggal ini bukan libur, meski hari-nya cocok).
  final int tanggalMulai;

  /// Unix timestamp (detik), NULLABLE. Untuk [tipe] = 0: akhir hari
  /// terakhir libur, inklusif — WAJIB diisi (divalidasi di
  /// LiburRepository, bukan di skema, karena SQLite tidak punya NOT
  /// NULL bersyarat per-nilai kolom lain). Untuk libur satu hari, sama
  /// dengan tanggalMulai.
  ///
  /// Untuk [tipe] = 1: kapan aturan mingguan ini BERHENTI berlaku.
  /// NULL berarti TANPA BATAS — terus berulang sampai baris ini
  /// dihapus/diedit manual. Ini kebalikan dari [tipe] = 0 (yang
  /// tanggalSelesai-nya selalu punya nilai konkret): kasus paling
  /// umum untuk libur mingguan ("libur Jumat") memang tidak
  /// direncanakan berakhir, jadi NULL dipilih sebagai default form,
  /// bukan dipaksa isi tanggal yang belum tentu diketahui user.
  final int? tanggalSelesai;

  /// Alasan/label libur (mis. "Libur Jumat", "Libur Idul Fitri",
  /// "Pulang kampung"). Tidak nullable — beda dengan Kehadiran.catatan
  /// yang opsional, label di sini yang ditampilkan di kalender/rekap
  /// sebagai pengganti baris kosong, jadi perlu selalu ada.
  final String label;

  /// Unix timestamp
  final int createdAt;

  /// Unix timestamp — dasar resolve konflik saat merge
  final int updatedAt;
  const LiburData({
    required this.id,
    required this.halaqohId,
    this.santriId,
    required this.tipe,
    this.hariDalamMinggu,
    required this.tanggalMulai,
    this.tanggalSelesai,
    required this.label,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['halaqoh_id'] = Variable<String>(halaqohId);
    if (!nullToAbsent || santriId != null) {
      map['santri_id'] = Variable<String>(santriId);
    }
    map['tipe'] = Variable<int>(tipe);
    if (!nullToAbsent || hariDalamMinggu != null) {
      map['hari_dalam_minggu'] = Variable<int>(hariDalamMinggu);
    }
    map['tanggal_mulai'] = Variable<int>(tanggalMulai);
    if (!nullToAbsent || tanggalSelesai != null) {
      map['tanggal_selesai'] = Variable<int>(tanggalSelesai);
    }
    map['label'] = Variable<String>(label);
    map['created_at'] = Variable<int>(createdAt);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  LiburCompanion toCompanion(bool nullToAbsent) {
    return LiburCompanion(
      id: Value(id),
      halaqohId: Value(halaqohId),
      santriId: santriId == null && nullToAbsent
          ? const Value.absent()
          : Value(santriId),
      tipe: Value(tipe),
      hariDalamMinggu: hariDalamMinggu == null && nullToAbsent
          ? const Value.absent()
          : Value(hariDalamMinggu),
      tanggalMulai: Value(tanggalMulai),
      tanggalSelesai: tanggalSelesai == null && nullToAbsent
          ? const Value.absent()
          : Value(tanggalSelesai),
      label: Value(label),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory LiburData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LiburData(
      id: serializer.fromJson<String>(json['id']),
      halaqohId: serializer.fromJson<String>(json['halaqohId']),
      santriId: serializer.fromJson<String?>(json['santriId']),
      tipe: serializer.fromJson<int>(json['tipe']),
      hariDalamMinggu: serializer.fromJson<int?>(json['hariDalamMinggu']),
      tanggalMulai: serializer.fromJson<int>(json['tanggalMulai']),
      tanggalSelesai: serializer.fromJson<int?>(json['tanggalSelesai']),
      label: serializer.fromJson<String>(json['label']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'halaqohId': serializer.toJson<String>(halaqohId),
      'santriId': serializer.toJson<String?>(santriId),
      'tipe': serializer.toJson<int>(tipe),
      'hariDalamMinggu': serializer.toJson<int?>(hariDalamMinggu),
      'tanggalMulai': serializer.toJson<int>(tanggalMulai),
      'tanggalSelesai': serializer.toJson<int?>(tanggalSelesai),
      'label': serializer.toJson<String>(label),
      'createdAt': serializer.toJson<int>(createdAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  LiburData copyWith({
    String? id,
    String? halaqohId,
    Value<String?> santriId = const Value.absent(),
    int? tipe,
    Value<int?> hariDalamMinggu = const Value.absent(),
    int? tanggalMulai,
    Value<int?> tanggalSelesai = const Value.absent(),
    String? label,
    int? createdAt,
    int? updatedAt,
  }) => LiburData(
    id: id ?? this.id,
    halaqohId: halaqohId ?? this.halaqohId,
    santriId: santriId.present ? santriId.value : this.santriId,
    tipe: tipe ?? this.tipe,
    hariDalamMinggu: hariDalamMinggu.present
        ? hariDalamMinggu.value
        : this.hariDalamMinggu,
    tanggalMulai: tanggalMulai ?? this.tanggalMulai,
    tanggalSelesai: tanggalSelesai.present
        ? tanggalSelesai.value
        : this.tanggalSelesai,
    label: label ?? this.label,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  LiburData copyWithCompanion(LiburCompanion data) {
    return LiburData(
      id: data.id.present ? data.id.value : this.id,
      halaqohId: data.halaqohId.present ? data.halaqohId.value : this.halaqohId,
      santriId: data.santriId.present ? data.santriId.value : this.santriId,
      tipe: data.tipe.present ? data.tipe.value : this.tipe,
      hariDalamMinggu: data.hariDalamMinggu.present
          ? data.hariDalamMinggu.value
          : this.hariDalamMinggu,
      tanggalMulai: data.tanggalMulai.present
          ? data.tanggalMulai.value
          : this.tanggalMulai,
      tanggalSelesai: data.tanggalSelesai.present
          ? data.tanggalSelesai.value
          : this.tanggalSelesai,
      label: data.label.present ? data.label.value : this.label,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LiburData(')
          ..write('id: $id, ')
          ..write('halaqohId: $halaqohId, ')
          ..write('santriId: $santriId, ')
          ..write('tipe: $tipe, ')
          ..write('hariDalamMinggu: $hariDalamMinggu, ')
          ..write('tanggalMulai: $tanggalMulai, ')
          ..write('tanggalSelesai: $tanggalSelesai, ')
          ..write('label: $label, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    halaqohId,
    santriId,
    tipe,
    hariDalamMinggu,
    tanggalMulai,
    tanggalSelesai,
    label,
    createdAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LiburData &&
          other.id == this.id &&
          other.halaqohId == this.halaqohId &&
          other.santriId == this.santriId &&
          other.tipe == this.tipe &&
          other.hariDalamMinggu == this.hariDalamMinggu &&
          other.tanggalMulai == this.tanggalMulai &&
          other.tanggalSelesai == this.tanggalSelesai &&
          other.label == this.label &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class LiburCompanion extends UpdateCompanion<LiburData> {
  final Value<String> id;
  final Value<String> halaqohId;
  final Value<String?> santriId;
  final Value<int> tipe;
  final Value<int?> hariDalamMinggu;
  final Value<int> tanggalMulai;
  final Value<int?> tanggalSelesai;
  final Value<String> label;
  final Value<int> createdAt;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const LiburCompanion({
    this.id = const Value.absent(),
    this.halaqohId = const Value.absent(),
    this.santriId = const Value.absent(),
    this.tipe = const Value.absent(),
    this.hariDalamMinggu = const Value.absent(),
    this.tanggalMulai = const Value.absent(),
    this.tanggalSelesai = const Value.absent(),
    this.label = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LiburCompanion.insert({
    required String id,
    required String halaqohId,
    this.santriId = const Value.absent(),
    this.tipe = const Value.absent(),
    this.hariDalamMinggu = const Value.absent(),
    required int tanggalMulai,
    this.tanggalSelesai = const Value.absent(),
    required String label,
    required int createdAt,
    required int updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       halaqohId = Value(halaqohId),
       tanggalMulai = Value(tanggalMulai),
       label = Value(label),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<LiburData> custom({
    Expression<String>? id,
    Expression<String>? halaqohId,
    Expression<String>? santriId,
    Expression<int>? tipe,
    Expression<int>? hariDalamMinggu,
    Expression<int>? tanggalMulai,
    Expression<int>? tanggalSelesai,
    Expression<String>? label,
    Expression<int>? createdAt,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (halaqohId != null) 'halaqoh_id': halaqohId,
      if (santriId != null) 'santri_id': santriId,
      if (tipe != null) 'tipe': tipe,
      if (hariDalamMinggu != null) 'hari_dalam_minggu': hariDalamMinggu,
      if (tanggalMulai != null) 'tanggal_mulai': tanggalMulai,
      if (tanggalSelesai != null) 'tanggal_selesai': tanggalSelesai,
      if (label != null) 'label': label,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LiburCompanion copyWith({
    Value<String>? id,
    Value<String>? halaqohId,
    Value<String?>? santriId,
    Value<int>? tipe,
    Value<int?>? hariDalamMinggu,
    Value<int>? tanggalMulai,
    Value<int?>? tanggalSelesai,
    Value<String>? label,
    Value<int>? createdAt,
    Value<int>? updatedAt,
    Value<int>? rowid,
  }) {
    return LiburCompanion(
      id: id ?? this.id,
      halaqohId: halaqohId ?? this.halaqohId,
      santriId: santriId ?? this.santriId,
      tipe: tipe ?? this.tipe,
      hariDalamMinggu: hariDalamMinggu ?? this.hariDalamMinggu,
      tanggalMulai: tanggalMulai ?? this.tanggalMulai,
      tanggalSelesai: tanggalSelesai ?? this.tanggalSelesai,
      label: label ?? this.label,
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
    if (halaqohId.present) {
      map['halaqoh_id'] = Variable<String>(halaqohId.value);
    }
    if (santriId.present) {
      map['santri_id'] = Variable<String>(santriId.value);
    }
    if (tipe.present) {
      map['tipe'] = Variable<int>(tipe.value);
    }
    if (hariDalamMinggu.present) {
      map['hari_dalam_minggu'] = Variable<int>(hariDalamMinggu.value);
    }
    if (tanggalMulai.present) {
      map['tanggal_mulai'] = Variable<int>(tanggalMulai.value);
    }
    if (tanggalSelesai.present) {
      map['tanggal_selesai'] = Variable<int>(tanggalSelesai.value);
    }
    if (label.present) {
      map['label'] = Variable<String>(label.value);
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
    return (StringBuffer('LiburCompanion(')
          ..write('id: $id, ')
          ..write('halaqohId: $halaqohId, ')
          ..write('santriId: $santriId, ')
          ..write('tipe: $tipe, ')
          ..write('hariDalamMinggu: $hariDalamMinggu, ')
          ..write('tanggalMulai: $tanggalMulai, ')
          ..write('tanggalSelesai: $tanggalSelesai, ')
          ..write('label: $label, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $HalaqohTable halaqoh = $HalaqohTable(this);
  late final $PencatatTable pencatat = $PencatatTable(this);
  late final $SantriTable santri = $SantriTable(this);
  late final $SetoranEntryTable setoranEntry = $SetoranEntryTable(this);
  late final $BackupLogTable backupLog = $BackupLogTable(this);
  late final $KehadiranTable kehadiran = $KehadiranTable(this);
  late final $UjianKenaikanTable ujianKenaikan = $UjianKenaikanTable(this);
  late final $LiburTable libur = $LiburTable(this);
  late final PencatatDao pencatatDao = PencatatDao(this as AppDatabase);
  late final HalaqohDao halaqohDao = HalaqohDao(this as AppDatabase);
  late final SantriDao santriDao = SantriDao(this as AppDatabase);
  late final SetoranEntryDao setoranEntryDao = SetoranEntryDao(
    this as AppDatabase,
  );
  late final BackupLogDao backupLogDao = BackupLogDao(this as AppDatabase);
  late final KehadiranDao kehadiranDao = KehadiranDao(this as AppDatabase);
  late final UjianKenaikanDao ujianKenaikanDao = UjianKenaikanDao(
    this as AppDatabase,
  );
  late final LiburDao liburDao = LiburDao(this as AppDatabase);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    halaqoh,
    pencatat,
    santri,
    setoranEntry,
    backupLog,
    kehadiran,
    ujianKenaikan,
    libur,
  ];
}

typedef $$HalaqohTableCreateCompanionBuilder =
    HalaqohCompanion Function({
      required String id,
      required String nama,
      Value<String?> pondok,
      Value<String?> dibuatOlehPencatatId,
      required int createdAt,
      required int updatedAt,
      Value<bool> isArchived,
      Value<bool> isDeleted,
      Value<int?> deletedAt,
      Value<int> rowid,
    });
typedef $$HalaqohTableUpdateCompanionBuilder =
    HalaqohCompanion Function({
      Value<String> id,
      Value<String> nama,
      Value<String?> pondok,
      Value<String?> dibuatOlehPencatatId,
      Value<int> createdAt,
      Value<int> updatedAt,
      Value<bool> isArchived,
      Value<bool> isDeleted,
      Value<int?> deletedAt,
      Value<int> rowid,
    });

class $$HalaqohTableFilterComposer
    extends Composer<_$AppDatabase, $HalaqohTable> {
  $$HalaqohTableFilterComposer({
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

  ColumnFilters<String> get nama => $composableBuilder(
    column: $table.nama,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get pondok => $composableBuilder(
    column: $table.pondok,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dibuatOlehPencatatId => $composableBuilder(
    column: $table.dibuatOlehPencatatId,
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

  ColumnFilters<bool> get isArchived => $composableBuilder(
    column: $table.isArchived,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$HalaqohTableOrderingComposer
    extends Composer<_$AppDatabase, $HalaqohTable> {
  $$HalaqohTableOrderingComposer({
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

  ColumnOrderings<String> get nama => $composableBuilder(
    column: $table.nama,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get pondok => $composableBuilder(
    column: $table.pondok,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dibuatOlehPencatatId => $composableBuilder(
    column: $table.dibuatOlehPencatatId,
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

  ColumnOrderings<bool> get isArchived => $composableBuilder(
    column: $table.isArchived,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$HalaqohTableAnnotationComposer
    extends Composer<_$AppDatabase, $HalaqohTable> {
  $$HalaqohTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get nama =>
      $composableBuilder(column: $table.nama, builder: (column) => column);

  GeneratedColumn<String> get pondok =>
      $composableBuilder(column: $table.pondok, builder: (column) => column);

  GeneratedColumn<String> get dibuatOlehPencatatId => $composableBuilder(
    column: $table.dibuatOlehPencatatId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<bool> get isArchived => $composableBuilder(
    column: $table.isArchived,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isDeleted =>
      $composableBuilder(column: $table.isDeleted, builder: (column) => column);

  GeneratedColumn<int> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);
}

class $$HalaqohTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $HalaqohTable,
          HalaqohData,
          $$HalaqohTableFilterComposer,
          $$HalaqohTableOrderingComposer,
          $$HalaqohTableAnnotationComposer,
          $$HalaqohTableCreateCompanionBuilder,
          $$HalaqohTableUpdateCompanionBuilder,
          (
            HalaqohData,
            BaseReferences<_$AppDatabase, $HalaqohTable, HalaqohData>,
          ),
          HalaqohData,
          PrefetchHooks Function()
        > {
  $$HalaqohTableTableManager(_$AppDatabase db, $HalaqohTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$HalaqohTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$HalaqohTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$HalaqohTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> nama = const Value.absent(),
                Value<String?> pondok = const Value.absent(),
                Value<String?> dibuatOlehPencatatId = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<bool> isArchived = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<int?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => HalaqohCompanion(
                id: id,
                nama: nama,
                pondok: pondok,
                dibuatOlehPencatatId: dibuatOlehPencatatId,
                createdAt: createdAt,
                updatedAt: updatedAt,
                isArchived: isArchived,
                isDeleted: isDeleted,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String nama,
                Value<String?> pondok = const Value.absent(),
                Value<String?> dibuatOlehPencatatId = const Value.absent(),
                required int createdAt,
                required int updatedAt,
                Value<bool> isArchived = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<int?> deletedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => HalaqohCompanion.insert(
                id: id,
                nama: nama,
                pondok: pondok,
                dibuatOlehPencatatId: dibuatOlehPencatatId,
                createdAt: createdAt,
                updatedAt: updatedAt,
                isArchived: isArchived,
                isDeleted: isDeleted,
                deletedAt: deletedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$HalaqohTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $HalaqohTable,
      HalaqohData,
      $$HalaqohTableFilterComposer,
      $$HalaqohTableOrderingComposer,
      $$HalaqohTableAnnotationComposer,
      $$HalaqohTableCreateCompanionBuilder,
      $$HalaqohTableUpdateCompanionBuilder,
      (HalaqohData, BaseReferences<_$AppDatabase, $HalaqohTable, HalaqohData>),
      HalaqohData,
      PrefetchHooks Function()
    >;
typedef $$PencatatTableCreateCompanionBuilder =
    PencatatCompanion Function({
      required String id,
      required String halaqohId,
      required String nama,
      required String peran,
      required int createdAt,
      required int updatedAt,
      Value<int> rowid,
    });
typedef $$PencatatTableUpdateCompanionBuilder =
    PencatatCompanion Function({
      Value<String> id,
      Value<String> halaqohId,
      Value<String> nama,
      Value<String> peran,
      Value<int> createdAt,
      Value<int> updatedAt,
      Value<int> rowid,
    });

class $$PencatatTableFilterComposer
    extends Composer<_$AppDatabase, $PencatatTable> {
  $$PencatatTableFilterComposer({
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

  ColumnFilters<String> get halaqohId => $composableBuilder(
    column: $table.halaqohId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nama => $composableBuilder(
    column: $table.nama,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get peran => $composableBuilder(
    column: $table.peran,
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

class $$PencatatTableOrderingComposer
    extends Composer<_$AppDatabase, $PencatatTable> {
  $$PencatatTableOrderingComposer({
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

  ColumnOrderings<String> get halaqohId => $composableBuilder(
    column: $table.halaqohId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nama => $composableBuilder(
    column: $table.nama,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get peran => $composableBuilder(
    column: $table.peran,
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

class $$PencatatTableAnnotationComposer
    extends Composer<_$AppDatabase, $PencatatTable> {
  $$PencatatTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get halaqohId =>
      $composableBuilder(column: $table.halaqohId, builder: (column) => column);

  GeneratedColumn<String> get nama =>
      $composableBuilder(column: $table.nama, builder: (column) => column);

  GeneratedColumn<String> get peran =>
      $composableBuilder(column: $table.peran, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$PencatatTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PencatatTable,
          PencatatData,
          $$PencatatTableFilterComposer,
          $$PencatatTableOrderingComposer,
          $$PencatatTableAnnotationComposer,
          $$PencatatTableCreateCompanionBuilder,
          $$PencatatTableUpdateCompanionBuilder,
          (
            PencatatData,
            BaseReferences<_$AppDatabase, $PencatatTable, PencatatData>,
          ),
          PencatatData,
          PrefetchHooks Function()
        > {
  $$PencatatTableTableManager(_$AppDatabase db, $PencatatTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PencatatTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PencatatTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PencatatTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> halaqohId = const Value.absent(),
                Value<String> nama = const Value.absent(),
                Value<String> peran = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PencatatCompanion(
                id: id,
                halaqohId: halaqohId,
                nama: nama,
                peran: peran,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String halaqohId,
                required String nama,
                required String peran,
                required int createdAt,
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => PencatatCompanion.insert(
                id: id,
                halaqohId: halaqohId,
                nama: nama,
                peran: peran,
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

typedef $$PencatatTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PencatatTable,
      PencatatData,
      $$PencatatTableFilterComposer,
      $$PencatatTableOrderingComposer,
      $$PencatatTableAnnotationComposer,
      $$PencatatTableCreateCompanionBuilder,
      $$PencatatTableUpdateCompanionBuilder,
      (
        PencatatData,
        BaseReferences<_$AppDatabase, $PencatatTable, PencatatData>,
      ),
      PencatatData,
      PrefetchHooks Function()
    >;
typedef $$SantriTableCreateCompanionBuilder =
    SantriCompanion Function({
      required String id,
      required String halaqohId,
      required String nama,
      Value<String?> kelas,
      Value<String?> fotoPath,
      Value<String?> noWaWali,
      Value<String?> namaWali,
      required int createdAt,
      required int updatedAt,
      Value<bool> isArchived,
      Value<bool> isDeleted,
      Value<int?> deletedAt,
      Value<String?> deletedBatchId,
      Value<int> rowid,
    });
typedef $$SantriTableUpdateCompanionBuilder =
    SantriCompanion Function({
      Value<String> id,
      Value<String> halaqohId,
      Value<String> nama,
      Value<String?> kelas,
      Value<String?> fotoPath,
      Value<String?> noWaWali,
      Value<String?> namaWali,
      Value<int> createdAt,
      Value<int> updatedAt,
      Value<bool> isArchived,
      Value<bool> isDeleted,
      Value<int?> deletedAt,
      Value<String?> deletedBatchId,
      Value<int> rowid,
    });

class $$SantriTableFilterComposer
    extends Composer<_$AppDatabase, $SantriTable> {
  $$SantriTableFilterComposer({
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

  ColumnFilters<String> get halaqohId => $composableBuilder(
    column: $table.halaqohId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nama => $composableBuilder(
    column: $table.nama,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kelas => $composableBuilder(
    column: $table.kelas,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fotoPath => $composableBuilder(
    column: $table.fotoPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get noWaWali => $composableBuilder(
    column: $table.noWaWali,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get namaWali => $composableBuilder(
    column: $table.namaWali,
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

  ColumnFilters<bool> get isArchived => $composableBuilder(
    column: $table.isArchived,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get deletedBatchId => $composableBuilder(
    column: $table.deletedBatchId,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SantriTableOrderingComposer
    extends Composer<_$AppDatabase, $SantriTable> {
  $$SantriTableOrderingComposer({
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

  ColumnOrderings<String> get halaqohId => $composableBuilder(
    column: $table.halaqohId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nama => $composableBuilder(
    column: $table.nama,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kelas => $composableBuilder(
    column: $table.kelas,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fotoPath => $composableBuilder(
    column: $table.fotoPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get noWaWali => $composableBuilder(
    column: $table.noWaWali,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get namaWali => $composableBuilder(
    column: $table.namaWali,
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

  ColumnOrderings<bool> get isArchived => $composableBuilder(
    column: $table.isArchived,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get deletedAt => $composableBuilder(
    column: $table.deletedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get deletedBatchId => $composableBuilder(
    column: $table.deletedBatchId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SantriTableAnnotationComposer
    extends Composer<_$AppDatabase, $SantriTable> {
  $$SantriTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get halaqohId =>
      $composableBuilder(column: $table.halaqohId, builder: (column) => column);

  GeneratedColumn<String> get nama =>
      $composableBuilder(column: $table.nama, builder: (column) => column);

  GeneratedColumn<String> get kelas =>
      $composableBuilder(column: $table.kelas, builder: (column) => column);

  GeneratedColumn<String> get fotoPath =>
      $composableBuilder(column: $table.fotoPath, builder: (column) => column);

  GeneratedColumn<String> get noWaWali =>
      $composableBuilder(column: $table.noWaWali, builder: (column) => column);

  GeneratedColumn<String> get namaWali =>
      $composableBuilder(column: $table.namaWali, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<bool> get isArchived => $composableBuilder(
    column: $table.isArchived,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isDeleted =>
      $composableBuilder(column: $table.isDeleted, builder: (column) => column);

  GeneratedColumn<int> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<String> get deletedBatchId => $composableBuilder(
    column: $table.deletedBatchId,
    builder: (column) => column,
  );
}

class $$SantriTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SantriTable,
          SantriData,
          $$SantriTableFilterComposer,
          $$SantriTableOrderingComposer,
          $$SantriTableAnnotationComposer,
          $$SantriTableCreateCompanionBuilder,
          $$SantriTableUpdateCompanionBuilder,
          (SantriData, BaseReferences<_$AppDatabase, $SantriTable, SantriData>),
          SantriData,
          PrefetchHooks Function()
        > {
  $$SantriTableTableManager(_$AppDatabase db, $SantriTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SantriTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SantriTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SantriTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> halaqohId = const Value.absent(),
                Value<String> nama = const Value.absent(),
                Value<String?> kelas = const Value.absent(),
                Value<String?> fotoPath = const Value.absent(),
                Value<String?> noWaWali = const Value.absent(),
                Value<String?> namaWali = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<bool> isArchived = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<int?> deletedAt = const Value.absent(),
                Value<String?> deletedBatchId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SantriCompanion(
                id: id,
                halaqohId: halaqohId,
                nama: nama,
                kelas: kelas,
                fotoPath: fotoPath,
                noWaWali: noWaWali,
                namaWali: namaWali,
                createdAt: createdAt,
                updatedAt: updatedAt,
                isArchived: isArchived,
                isDeleted: isDeleted,
                deletedAt: deletedAt,
                deletedBatchId: deletedBatchId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String halaqohId,
                required String nama,
                Value<String?> kelas = const Value.absent(),
                Value<String?> fotoPath = const Value.absent(),
                Value<String?> noWaWali = const Value.absent(),
                Value<String?> namaWali = const Value.absent(),
                required int createdAt,
                required int updatedAt,
                Value<bool> isArchived = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<int?> deletedAt = const Value.absent(),
                Value<String?> deletedBatchId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SantriCompanion.insert(
                id: id,
                halaqohId: halaqohId,
                nama: nama,
                kelas: kelas,
                fotoPath: fotoPath,
                noWaWali: noWaWali,
                namaWali: namaWali,
                createdAt: createdAt,
                updatedAt: updatedAt,
                isArchived: isArchived,
                isDeleted: isDeleted,
                deletedAt: deletedAt,
                deletedBatchId: deletedBatchId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SantriTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SantriTable,
      SantriData,
      $$SantriTableFilterComposer,
      $$SantriTableOrderingComposer,
      $$SantriTableAnnotationComposer,
      $$SantriTableCreateCompanionBuilder,
      $$SantriTableUpdateCompanionBuilder,
      (SantriData, BaseReferences<_$AppDatabase, $SantriTable, SantriData>),
      SantriData,
      PrefetchHooks Function()
    >;
typedef $$SetoranEntryTableCreateCompanionBuilder =
    SetoranEntryCompanion Function({
      required String id,
      required String santriId,
      required String halaqohId,
      required String dicatatOlehPencatatId,
      required String jenis,
      required String tipeInput,
      Value<String?> cakupan,
      Value<String?> surah,
      Value<int?> surahNoDari,
      Value<int?> surahNoSampai,
      Value<int?> ayatDari,
      Value<int?> ayatSampai,
      Value<int?> juz,
      Value<int?> juzSampai,
      Value<bool?> penuh,
      Value<int?> halamanDari,
      Value<int?> halamanSampai,
      required String penilaian,
      Value<String?> catatan,
      required int tanggal,
      Value<String?> mediaPath,
      Value<String?> mediaType,
      required int createdAt,
      required int updatedAt,
      Value<int> rowid,
    });
typedef $$SetoranEntryTableUpdateCompanionBuilder =
    SetoranEntryCompanion Function({
      Value<String> id,
      Value<String> santriId,
      Value<String> halaqohId,
      Value<String> dicatatOlehPencatatId,
      Value<String> jenis,
      Value<String> tipeInput,
      Value<String?> cakupan,
      Value<String?> surah,
      Value<int?> surahNoDari,
      Value<int?> surahNoSampai,
      Value<int?> ayatDari,
      Value<int?> ayatSampai,
      Value<int?> juz,
      Value<int?> juzSampai,
      Value<bool?> penuh,
      Value<int?> halamanDari,
      Value<int?> halamanSampai,
      Value<String> penilaian,
      Value<String?> catatan,
      Value<int> tanggal,
      Value<String?> mediaPath,
      Value<String?> mediaType,
      Value<int> createdAt,
      Value<int> updatedAt,
      Value<int> rowid,
    });

class $$SetoranEntryTableFilterComposer
    extends Composer<_$AppDatabase, $SetoranEntryTable> {
  $$SetoranEntryTableFilterComposer({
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

  ColumnFilters<String> get santriId => $composableBuilder(
    column: $table.santriId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get halaqohId => $composableBuilder(
    column: $table.halaqohId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dicatatOlehPencatatId => $composableBuilder(
    column: $table.dicatatOlehPencatatId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get jenis => $composableBuilder(
    column: $table.jenis,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get tipeInput => $composableBuilder(
    column: $table.tipeInput,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get cakupan => $composableBuilder(
    column: $table.cakupan,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get surah => $composableBuilder(
    column: $table.surah,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get surahNoDari => $composableBuilder(
    column: $table.surahNoDari,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get surahNoSampai => $composableBuilder(
    column: $table.surahNoSampai,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get ayatDari => $composableBuilder(
    column: $table.ayatDari,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get ayatSampai => $composableBuilder(
    column: $table.ayatSampai,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get juz => $composableBuilder(
    column: $table.juz,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get juzSampai => $composableBuilder(
    column: $table.juzSampai,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get penuh => $composableBuilder(
    column: $table.penuh,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get halamanDari => $composableBuilder(
    column: $table.halamanDari,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get halamanSampai => $composableBuilder(
    column: $table.halamanSampai,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get penilaian => $composableBuilder(
    column: $table.penilaian,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get catatan => $composableBuilder(
    column: $table.catatan,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get tanggal => $composableBuilder(
    column: $table.tanggal,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get mediaPath => $composableBuilder(
    column: $table.mediaPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get mediaType => $composableBuilder(
    column: $table.mediaType,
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

class $$SetoranEntryTableOrderingComposer
    extends Composer<_$AppDatabase, $SetoranEntryTable> {
  $$SetoranEntryTableOrderingComposer({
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

  ColumnOrderings<String> get santriId => $composableBuilder(
    column: $table.santriId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get halaqohId => $composableBuilder(
    column: $table.halaqohId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dicatatOlehPencatatId => $composableBuilder(
    column: $table.dicatatOlehPencatatId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get jenis => $composableBuilder(
    column: $table.jenis,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get tipeInput => $composableBuilder(
    column: $table.tipeInput,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get cakupan => $composableBuilder(
    column: $table.cakupan,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get surah => $composableBuilder(
    column: $table.surah,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get surahNoDari => $composableBuilder(
    column: $table.surahNoDari,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get surahNoSampai => $composableBuilder(
    column: $table.surahNoSampai,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get ayatDari => $composableBuilder(
    column: $table.ayatDari,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get ayatSampai => $composableBuilder(
    column: $table.ayatSampai,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get juz => $composableBuilder(
    column: $table.juz,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get juzSampai => $composableBuilder(
    column: $table.juzSampai,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get penuh => $composableBuilder(
    column: $table.penuh,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get halamanDari => $composableBuilder(
    column: $table.halamanDari,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get halamanSampai => $composableBuilder(
    column: $table.halamanSampai,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get penilaian => $composableBuilder(
    column: $table.penilaian,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get catatan => $composableBuilder(
    column: $table.catatan,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get tanggal => $composableBuilder(
    column: $table.tanggal,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mediaPath => $composableBuilder(
    column: $table.mediaPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mediaType => $composableBuilder(
    column: $table.mediaType,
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

class $$SetoranEntryTableAnnotationComposer
    extends Composer<_$AppDatabase, $SetoranEntryTable> {
  $$SetoranEntryTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get santriId =>
      $composableBuilder(column: $table.santriId, builder: (column) => column);

  GeneratedColumn<String> get halaqohId =>
      $composableBuilder(column: $table.halaqohId, builder: (column) => column);

  GeneratedColumn<String> get dicatatOlehPencatatId => $composableBuilder(
    column: $table.dicatatOlehPencatatId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get jenis =>
      $composableBuilder(column: $table.jenis, builder: (column) => column);

  GeneratedColumn<String> get tipeInput =>
      $composableBuilder(column: $table.tipeInput, builder: (column) => column);

  GeneratedColumn<String> get cakupan =>
      $composableBuilder(column: $table.cakupan, builder: (column) => column);

  GeneratedColumn<String> get surah =>
      $composableBuilder(column: $table.surah, builder: (column) => column);

  GeneratedColumn<int> get surahNoDari => $composableBuilder(
    column: $table.surahNoDari,
    builder: (column) => column,
  );

  GeneratedColumn<int> get surahNoSampai => $composableBuilder(
    column: $table.surahNoSampai,
    builder: (column) => column,
  );

  GeneratedColumn<int> get ayatDari =>
      $composableBuilder(column: $table.ayatDari, builder: (column) => column);

  GeneratedColumn<int> get ayatSampai => $composableBuilder(
    column: $table.ayatSampai,
    builder: (column) => column,
  );

  GeneratedColumn<int> get juz =>
      $composableBuilder(column: $table.juz, builder: (column) => column);

  GeneratedColumn<int> get juzSampai =>
      $composableBuilder(column: $table.juzSampai, builder: (column) => column);

  GeneratedColumn<bool> get penuh =>
      $composableBuilder(column: $table.penuh, builder: (column) => column);

  GeneratedColumn<int> get halamanDari => $composableBuilder(
    column: $table.halamanDari,
    builder: (column) => column,
  );

  GeneratedColumn<int> get halamanSampai => $composableBuilder(
    column: $table.halamanSampai,
    builder: (column) => column,
  );

  GeneratedColumn<String> get penilaian =>
      $composableBuilder(column: $table.penilaian, builder: (column) => column);

  GeneratedColumn<String> get catatan =>
      $composableBuilder(column: $table.catatan, builder: (column) => column);

  GeneratedColumn<int> get tanggal =>
      $composableBuilder(column: $table.tanggal, builder: (column) => column);

  GeneratedColumn<String> get mediaPath =>
      $composableBuilder(column: $table.mediaPath, builder: (column) => column);

  GeneratedColumn<String> get mediaType =>
      $composableBuilder(column: $table.mediaType, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$SetoranEntryTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SetoranEntryTable,
          SetoranEntryData,
          $$SetoranEntryTableFilterComposer,
          $$SetoranEntryTableOrderingComposer,
          $$SetoranEntryTableAnnotationComposer,
          $$SetoranEntryTableCreateCompanionBuilder,
          $$SetoranEntryTableUpdateCompanionBuilder,
          (
            SetoranEntryData,
            BaseReferences<_$AppDatabase, $SetoranEntryTable, SetoranEntryData>,
          ),
          SetoranEntryData,
          PrefetchHooks Function()
        > {
  $$SetoranEntryTableTableManager(_$AppDatabase db, $SetoranEntryTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SetoranEntryTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SetoranEntryTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SetoranEntryTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> santriId = const Value.absent(),
                Value<String> halaqohId = const Value.absent(),
                Value<String> dicatatOlehPencatatId = const Value.absent(),
                Value<String> jenis = const Value.absent(),
                Value<String> tipeInput = const Value.absent(),
                Value<String?> cakupan = const Value.absent(),
                Value<String?> surah = const Value.absent(),
                Value<int?> surahNoDari = const Value.absent(),
                Value<int?> surahNoSampai = const Value.absent(),
                Value<int?> ayatDari = const Value.absent(),
                Value<int?> ayatSampai = const Value.absent(),
                Value<int?> juz = const Value.absent(),
                Value<int?> juzSampai = const Value.absent(),
                Value<bool?> penuh = const Value.absent(),
                Value<int?> halamanDari = const Value.absent(),
                Value<int?> halamanSampai = const Value.absent(),
                Value<String> penilaian = const Value.absent(),
                Value<String?> catatan = const Value.absent(),
                Value<int> tanggal = const Value.absent(),
                Value<String?> mediaPath = const Value.absent(),
                Value<String?> mediaType = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SetoranEntryCompanion(
                id: id,
                santriId: santriId,
                halaqohId: halaqohId,
                dicatatOlehPencatatId: dicatatOlehPencatatId,
                jenis: jenis,
                tipeInput: tipeInput,
                cakupan: cakupan,
                surah: surah,
                surahNoDari: surahNoDari,
                surahNoSampai: surahNoSampai,
                ayatDari: ayatDari,
                ayatSampai: ayatSampai,
                juz: juz,
                juzSampai: juzSampai,
                penuh: penuh,
                halamanDari: halamanDari,
                halamanSampai: halamanSampai,
                penilaian: penilaian,
                catatan: catatan,
                tanggal: tanggal,
                mediaPath: mediaPath,
                mediaType: mediaType,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String santriId,
                required String halaqohId,
                required String dicatatOlehPencatatId,
                required String jenis,
                required String tipeInput,
                Value<String?> cakupan = const Value.absent(),
                Value<String?> surah = const Value.absent(),
                Value<int?> surahNoDari = const Value.absent(),
                Value<int?> surahNoSampai = const Value.absent(),
                Value<int?> ayatDari = const Value.absent(),
                Value<int?> ayatSampai = const Value.absent(),
                Value<int?> juz = const Value.absent(),
                Value<int?> juzSampai = const Value.absent(),
                Value<bool?> penuh = const Value.absent(),
                Value<int?> halamanDari = const Value.absent(),
                Value<int?> halamanSampai = const Value.absent(),
                required String penilaian,
                Value<String?> catatan = const Value.absent(),
                required int tanggal,
                Value<String?> mediaPath = const Value.absent(),
                Value<String?> mediaType = const Value.absent(),
                required int createdAt,
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => SetoranEntryCompanion.insert(
                id: id,
                santriId: santriId,
                halaqohId: halaqohId,
                dicatatOlehPencatatId: dicatatOlehPencatatId,
                jenis: jenis,
                tipeInput: tipeInput,
                cakupan: cakupan,
                surah: surah,
                surahNoDari: surahNoDari,
                surahNoSampai: surahNoSampai,
                ayatDari: ayatDari,
                ayatSampai: ayatSampai,
                juz: juz,
                juzSampai: juzSampai,
                penuh: penuh,
                halamanDari: halamanDari,
                halamanSampai: halamanSampai,
                penilaian: penilaian,
                catatan: catatan,
                tanggal: tanggal,
                mediaPath: mediaPath,
                mediaType: mediaType,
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

typedef $$SetoranEntryTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SetoranEntryTable,
      SetoranEntryData,
      $$SetoranEntryTableFilterComposer,
      $$SetoranEntryTableOrderingComposer,
      $$SetoranEntryTableAnnotationComposer,
      $$SetoranEntryTableCreateCompanionBuilder,
      $$SetoranEntryTableUpdateCompanionBuilder,
      (
        SetoranEntryData,
        BaseReferences<_$AppDatabase, $SetoranEntryTable, SetoranEntryData>,
      ),
      SetoranEntryData,
      PrefetchHooks Function()
    >;
typedef $$BackupLogTableCreateCompanionBuilder =
    BackupLogCompanion Function({
      required String id,
      required int timestamp,
      Value<String> jenis,
      required String status,
      required int jumlahRecord,
      Value<String?> driveFileId,
      Value<int?> durasiMs,
      Value<int?> ukuranBytes,
      Value<int> rowid,
    });
typedef $$BackupLogTableUpdateCompanionBuilder =
    BackupLogCompanion Function({
      Value<String> id,
      Value<int> timestamp,
      Value<String> jenis,
      Value<String> status,
      Value<int> jumlahRecord,
      Value<String?> driveFileId,
      Value<int?> durasiMs,
      Value<int?> ukuranBytes,
      Value<int> rowid,
    });

class $$BackupLogTableFilterComposer
    extends Composer<_$AppDatabase, $BackupLogTable> {
  $$BackupLogTableFilterComposer({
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

  ColumnFilters<int> get timestamp => $composableBuilder(
    column: $table.timestamp,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get jenis => $composableBuilder(
    column: $table.jenis,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get jumlahRecord => $composableBuilder(
    column: $table.jumlahRecord,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get driveFileId => $composableBuilder(
    column: $table.driveFileId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durasiMs => $composableBuilder(
    column: $table.durasiMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get ukuranBytes => $composableBuilder(
    column: $table.ukuranBytes,
    builder: (column) => ColumnFilters(column),
  );
}

class $$BackupLogTableOrderingComposer
    extends Composer<_$AppDatabase, $BackupLogTable> {
  $$BackupLogTableOrderingComposer({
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

  ColumnOrderings<int> get timestamp => $composableBuilder(
    column: $table.timestamp,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get jenis => $composableBuilder(
    column: $table.jenis,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get jumlahRecord => $composableBuilder(
    column: $table.jumlahRecord,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get driveFileId => $composableBuilder(
    column: $table.driveFileId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durasiMs => $composableBuilder(
    column: $table.durasiMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get ukuranBytes => $composableBuilder(
    column: $table.ukuranBytes,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$BackupLogTableAnnotationComposer
    extends Composer<_$AppDatabase, $BackupLogTable> {
  $$BackupLogTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get timestamp =>
      $composableBuilder(column: $table.timestamp, builder: (column) => column);

  GeneratedColumn<String> get jenis =>
      $composableBuilder(column: $table.jenis, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<int> get jumlahRecord => $composableBuilder(
    column: $table.jumlahRecord,
    builder: (column) => column,
  );

  GeneratedColumn<String> get driveFileId => $composableBuilder(
    column: $table.driveFileId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get durasiMs =>
      $composableBuilder(column: $table.durasiMs, builder: (column) => column);

  GeneratedColumn<int> get ukuranBytes => $composableBuilder(
    column: $table.ukuranBytes,
    builder: (column) => column,
  );
}

class $$BackupLogTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $BackupLogTable,
          BackupLogData,
          $$BackupLogTableFilterComposer,
          $$BackupLogTableOrderingComposer,
          $$BackupLogTableAnnotationComposer,
          $$BackupLogTableCreateCompanionBuilder,
          $$BackupLogTableUpdateCompanionBuilder,
          (
            BackupLogData,
            BaseReferences<_$AppDatabase, $BackupLogTable, BackupLogData>,
          ),
          BackupLogData,
          PrefetchHooks Function()
        > {
  $$BackupLogTableTableManager(_$AppDatabase db, $BackupLogTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BackupLogTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BackupLogTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BackupLogTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<int> timestamp = const Value.absent(),
                Value<String> jenis = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<int> jumlahRecord = const Value.absent(),
                Value<String?> driveFileId = const Value.absent(),
                Value<int?> durasiMs = const Value.absent(),
                Value<int?> ukuranBytes = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BackupLogCompanion(
                id: id,
                timestamp: timestamp,
                jenis: jenis,
                status: status,
                jumlahRecord: jumlahRecord,
                driveFileId: driveFileId,
                durasiMs: durasiMs,
                ukuranBytes: ukuranBytes,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required int timestamp,
                Value<String> jenis = const Value.absent(),
                required String status,
                required int jumlahRecord,
                Value<String?> driveFileId = const Value.absent(),
                Value<int?> durasiMs = const Value.absent(),
                Value<int?> ukuranBytes = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BackupLogCompanion.insert(
                id: id,
                timestamp: timestamp,
                jenis: jenis,
                status: status,
                jumlahRecord: jumlahRecord,
                driveFileId: driveFileId,
                durasiMs: durasiMs,
                ukuranBytes: ukuranBytes,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$BackupLogTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $BackupLogTable,
      BackupLogData,
      $$BackupLogTableFilterComposer,
      $$BackupLogTableOrderingComposer,
      $$BackupLogTableAnnotationComposer,
      $$BackupLogTableCreateCompanionBuilder,
      $$BackupLogTableUpdateCompanionBuilder,
      (
        BackupLogData,
        BaseReferences<_$AppDatabase, $BackupLogTable, BackupLogData>,
      ),
      BackupLogData,
      PrefetchHooks Function()
    >;
typedef $$KehadiranTableCreateCompanionBuilder =
    KehadiranCompanion Function({
      required String id,
      required String santriId,
      required String halaqohId,
      required int tanggal,
      required String status,
      Value<String?> catatan,
      required int createdAt,
      required int updatedAt,
      Value<int> rowid,
    });
typedef $$KehadiranTableUpdateCompanionBuilder =
    KehadiranCompanion Function({
      Value<String> id,
      Value<String> santriId,
      Value<String> halaqohId,
      Value<int> tanggal,
      Value<String> status,
      Value<String?> catatan,
      Value<int> createdAt,
      Value<int> updatedAt,
      Value<int> rowid,
    });

class $$KehadiranTableFilterComposer
    extends Composer<_$AppDatabase, $KehadiranTable> {
  $$KehadiranTableFilterComposer({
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

  ColumnFilters<String> get santriId => $composableBuilder(
    column: $table.santriId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get halaqohId => $composableBuilder(
    column: $table.halaqohId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get tanggal => $composableBuilder(
    column: $table.tanggal,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get catatan => $composableBuilder(
    column: $table.catatan,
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

class $$KehadiranTableOrderingComposer
    extends Composer<_$AppDatabase, $KehadiranTable> {
  $$KehadiranTableOrderingComposer({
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

  ColumnOrderings<String> get santriId => $composableBuilder(
    column: $table.santriId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get halaqohId => $composableBuilder(
    column: $table.halaqohId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get tanggal => $composableBuilder(
    column: $table.tanggal,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get catatan => $composableBuilder(
    column: $table.catatan,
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

class $$KehadiranTableAnnotationComposer
    extends Composer<_$AppDatabase, $KehadiranTable> {
  $$KehadiranTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get santriId =>
      $composableBuilder(column: $table.santriId, builder: (column) => column);

  GeneratedColumn<String> get halaqohId =>
      $composableBuilder(column: $table.halaqohId, builder: (column) => column);

  GeneratedColumn<int> get tanggal =>
      $composableBuilder(column: $table.tanggal, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get catatan =>
      $composableBuilder(column: $table.catatan, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$KehadiranTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $KehadiranTable,
          KehadiranData,
          $$KehadiranTableFilterComposer,
          $$KehadiranTableOrderingComposer,
          $$KehadiranTableAnnotationComposer,
          $$KehadiranTableCreateCompanionBuilder,
          $$KehadiranTableUpdateCompanionBuilder,
          (
            KehadiranData,
            BaseReferences<_$AppDatabase, $KehadiranTable, KehadiranData>,
          ),
          KehadiranData,
          PrefetchHooks Function()
        > {
  $$KehadiranTableTableManager(_$AppDatabase db, $KehadiranTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$KehadiranTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$KehadiranTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$KehadiranTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> santriId = const Value.absent(),
                Value<String> halaqohId = const Value.absent(),
                Value<int> tanggal = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String?> catatan = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => KehadiranCompanion(
                id: id,
                santriId: santriId,
                halaqohId: halaqohId,
                tanggal: tanggal,
                status: status,
                catatan: catatan,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String santriId,
                required String halaqohId,
                required int tanggal,
                required String status,
                Value<String?> catatan = const Value.absent(),
                required int createdAt,
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => KehadiranCompanion.insert(
                id: id,
                santriId: santriId,
                halaqohId: halaqohId,
                tanggal: tanggal,
                status: status,
                catatan: catatan,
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

typedef $$KehadiranTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $KehadiranTable,
      KehadiranData,
      $$KehadiranTableFilterComposer,
      $$KehadiranTableOrderingComposer,
      $$KehadiranTableAnnotationComposer,
      $$KehadiranTableCreateCompanionBuilder,
      $$KehadiranTableUpdateCompanionBuilder,
      (
        KehadiranData,
        BaseReferences<_$AppDatabase, $KehadiranTable, KehadiranData>,
      ),
      KehadiranData,
      PrefetchHooks Function()
    >;
typedef $$UjianKenaikanTableCreateCompanionBuilder =
    UjianKenaikanCompanion Function({
      required String id,
      required String santriId,
      required String halaqohId,
      required String cakupan,
      required String jenisTes,
      required String hasil,
      Value<String?> catatan,
      required int tanggal,
      required String dicatatOlehPencatatId,
      required int createdAt,
      required int updatedAt,
      Value<int> rowid,
    });
typedef $$UjianKenaikanTableUpdateCompanionBuilder =
    UjianKenaikanCompanion Function({
      Value<String> id,
      Value<String> santriId,
      Value<String> halaqohId,
      Value<String> cakupan,
      Value<String> jenisTes,
      Value<String> hasil,
      Value<String?> catatan,
      Value<int> tanggal,
      Value<String> dicatatOlehPencatatId,
      Value<int> createdAt,
      Value<int> updatedAt,
      Value<int> rowid,
    });

class $$UjianKenaikanTableFilterComposer
    extends Composer<_$AppDatabase, $UjianKenaikanTable> {
  $$UjianKenaikanTableFilterComposer({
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

  ColumnFilters<String> get santriId => $composableBuilder(
    column: $table.santriId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get halaqohId => $composableBuilder(
    column: $table.halaqohId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get cakupan => $composableBuilder(
    column: $table.cakupan,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get jenisTes => $composableBuilder(
    column: $table.jenisTes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get hasil => $composableBuilder(
    column: $table.hasil,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get catatan => $composableBuilder(
    column: $table.catatan,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get tanggal => $composableBuilder(
    column: $table.tanggal,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dicatatOlehPencatatId => $composableBuilder(
    column: $table.dicatatOlehPencatatId,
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

class $$UjianKenaikanTableOrderingComposer
    extends Composer<_$AppDatabase, $UjianKenaikanTable> {
  $$UjianKenaikanTableOrderingComposer({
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

  ColumnOrderings<String> get santriId => $composableBuilder(
    column: $table.santriId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get halaqohId => $composableBuilder(
    column: $table.halaqohId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get cakupan => $composableBuilder(
    column: $table.cakupan,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get jenisTes => $composableBuilder(
    column: $table.jenisTes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get hasil => $composableBuilder(
    column: $table.hasil,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get catatan => $composableBuilder(
    column: $table.catatan,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get tanggal => $composableBuilder(
    column: $table.tanggal,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dicatatOlehPencatatId => $composableBuilder(
    column: $table.dicatatOlehPencatatId,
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

class $$UjianKenaikanTableAnnotationComposer
    extends Composer<_$AppDatabase, $UjianKenaikanTable> {
  $$UjianKenaikanTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get santriId =>
      $composableBuilder(column: $table.santriId, builder: (column) => column);

  GeneratedColumn<String> get halaqohId =>
      $composableBuilder(column: $table.halaqohId, builder: (column) => column);

  GeneratedColumn<String> get cakupan =>
      $composableBuilder(column: $table.cakupan, builder: (column) => column);

  GeneratedColumn<String> get jenisTes =>
      $composableBuilder(column: $table.jenisTes, builder: (column) => column);

  GeneratedColumn<String> get hasil =>
      $composableBuilder(column: $table.hasil, builder: (column) => column);

  GeneratedColumn<String> get catatan =>
      $composableBuilder(column: $table.catatan, builder: (column) => column);

  GeneratedColumn<int> get tanggal =>
      $composableBuilder(column: $table.tanggal, builder: (column) => column);

  GeneratedColumn<String> get dicatatOlehPencatatId => $composableBuilder(
    column: $table.dicatatOlehPencatatId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$UjianKenaikanTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $UjianKenaikanTable,
          UjianKenaikanData,
          $$UjianKenaikanTableFilterComposer,
          $$UjianKenaikanTableOrderingComposer,
          $$UjianKenaikanTableAnnotationComposer,
          $$UjianKenaikanTableCreateCompanionBuilder,
          $$UjianKenaikanTableUpdateCompanionBuilder,
          (
            UjianKenaikanData,
            BaseReferences<
              _$AppDatabase,
              $UjianKenaikanTable,
              UjianKenaikanData
            >,
          ),
          UjianKenaikanData,
          PrefetchHooks Function()
        > {
  $$UjianKenaikanTableTableManager(_$AppDatabase db, $UjianKenaikanTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$UjianKenaikanTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$UjianKenaikanTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$UjianKenaikanTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> santriId = const Value.absent(),
                Value<String> halaqohId = const Value.absent(),
                Value<String> cakupan = const Value.absent(),
                Value<String> jenisTes = const Value.absent(),
                Value<String> hasil = const Value.absent(),
                Value<String?> catatan = const Value.absent(),
                Value<int> tanggal = const Value.absent(),
                Value<String> dicatatOlehPencatatId = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => UjianKenaikanCompanion(
                id: id,
                santriId: santriId,
                halaqohId: halaqohId,
                cakupan: cakupan,
                jenisTes: jenisTes,
                hasil: hasil,
                catatan: catatan,
                tanggal: tanggal,
                dicatatOlehPencatatId: dicatatOlehPencatatId,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String santriId,
                required String halaqohId,
                required String cakupan,
                required String jenisTes,
                required String hasil,
                Value<String?> catatan = const Value.absent(),
                required int tanggal,
                required String dicatatOlehPencatatId,
                required int createdAt,
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => UjianKenaikanCompanion.insert(
                id: id,
                santriId: santriId,
                halaqohId: halaqohId,
                cakupan: cakupan,
                jenisTes: jenisTes,
                hasil: hasil,
                catatan: catatan,
                tanggal: tanggal,
                dicatatOlehPencatatId: dicatatOlehPencatatId,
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

typedef $$UjianKenaikanTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $UjianKenaikanTable,
      UjianKenaikanData,
      $$UjianKenaikanTableFilterComposer,
      $$UjianKenaikanTableOrderingComposer,
      $$UjianKenaikanTableAnnotationComposer,
      $$UjianKenaikanTableCreateCompanionBuilder,
      $$UjianKenaikanTableUpdateCompanionBuilder,
      (
        UjianKenaikanData,
        BaseReferences<_$AppDatabase, $UjianKenaikanTable, UjianKenaikanData>,
      ),
      UjianKenaikanData,
      PrefetchHooks Function()
    >;
typedef $$LiburTableCreateCompanionBuilder =
    LiburCompanion Function({
      required String id,
      required String halaqohId,
      Value<String?> santriId,
      Value<int> tipe,
      Value<int?> hariDalamMinggu,
      required int tanggalMulai,
      Value<int?> tanggalSelesai,
      required String label,
      required int createdAt,
      required int updatedAt,
      Value<int> rowid,
    });
typedef $$LiburTableUpdateCompanionBuilder =
    LiburCompanion Function({
      Value<String> id,
      Value<String> halaqohId,
      Value<String?> santriId,
      Value<int> tipe,
      Value<int?> hariDalamMinggu,
      Value<int> tanggalMulai,
      Value<int?> tanggalSelesai,
      Value<String> label,
      Value<int> createdAt,
      Value<int> updatedAt,
      Value<int> rowid,
    });

class $$LiburTableFilterComposer extends Composer<_$AppDatabase, $LiburTable> {
  $$LiburTableFilterComposer({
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

  ColumnFilters<String> get halaqohId => $composableBuilder(
    column: $table.halaqohId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get santriId => $composableBuilder(
    column: $table.santriId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get tipe => $composableBuilder(
    column: $table.tipe,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get hariDalamMinggu => $composableBuilder(
    column: $table.hariDalamMinggu,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get tanggalMulai => $composableBuilder(
    column: $table.tanggalMulai,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get tanggalSelesai => $composableBuilder(
    column: $table.tanggalSelesai,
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

  ColumnFilters<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LiburTableOrderingComposer
    extends Composer<_$AppDatabase, $LiburTable> {
  $$LiburTableOrderingComposer({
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

  ColumnOrderings<String> get halaqohId => $composableBuilder(
    column: $table.halaqohId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get santriId => $composableBuilder(
    column: $table.santriId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get tipe => $composableBuilder(
    column: $table.tipe,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get hariDalamMinggu => $composableBuilder(
    column: $table.hariDalamMinggu,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get tanggalMulai => $composableBuilder(
    column: $table.tanggalMulai,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get tanggalSelesai => $composableBuilder(
    column: $table.tanggalSelesai,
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

  ColumnOrderings<int> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LiburTableAnnotationComposer
    extends Composer<_$AppDatabase, $LiburTable> {
  $$LiburTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get halaqohId =>
      $composableBuilder(column: $table.halaqohId, builder: (column) => column);

  GeneratedColumn<String> get santriId =>
      $composableBuilder(column: $table.santriId, builder: (column) => column);

  GeneratedColumn<int> get tipe =>
      $composableBuilder(column: $table.tipe, builder: (column) => column);

  GeneratedColumn<int> get hariDalamMinggu => $composableBuilder(
    column: $table.hariDalamMinggu,
    builder: (column) => column,
  );

  GeneratedColumn<int> get tanggalMulai => $composableBuilder(
    column: $table.tanggalMulai,
    builder: (column) => column,
  );

  GeneratedColumn<int> get tanggalSelesai => $composableBuilder(
    column: $table.tanggalSelesai,
    builder: (column) => column,
  );

  GeneratedColumn<String> get label =>
      $composableBuilder(column: $table.label, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$LiburTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LiburTable,
          LiburData,
          $$LiburTableFilterComposer,
          $$LiburTableOrderingComposer,
          $$LiburTableAnnotationComposer,
          $$LiburTableCreateCompanionBuilder,
          $$LiburTableUpdateCompanionBuilder,
          (LiburData, BaseReferences<_$AppDatabase, $LiburTable, LiburData>),
          LiburData,
          PrefetchHooks Function()
        > {
  $$LiburTableTableManager(_$AppDatabase db, $LiburTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LiburTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LiburTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LiburTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> halaqohId = const Value.absent(),
                Value<String?> santriId = const Value.absent(),
                Value<int> tipe = const Value.absent(),
                Value<int?> hariDalamMinggu = const Value.absent(),
                Value<int> tanggalMulai = const Value.absent(),
                Value<int?> tanggalSelesai = const Value.absent(),
                Value<String> label = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
                Value<int> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LiburCompanion(
                id: id,
                halaqohId: halaqohId,
                santriId: santriId,
                tipe: tipe,
                hariDalamMinggu: hariDalamMinggu,
                tanggalMulai: tanggalMulai,
                tanggalSelesai: tanggalSelesai,
                label: label,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String halaqohId,
                Value<String?> santriId = const Value.absent(),
                Value<int> tipe = const Value.absent(),
                Value<int?> hariDalamMinggu = const Value.absent(),
                required int tanggalMulai,
                Value<int?> tanggalSelesai = const Value.absent(),
                required String label,
                required int createdAt,
                required int updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => LiburCompanion.insert(
                id: id,
                halaqohId: halaqohId,
                santriId: santriId,
                tipe: tipe,
                hariDalamMinggu: hariDalamMinggu,
                tanggalMulai: tanggalMulai,
                tanggalSelesai: tanggalSelesai,
                label: label,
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

typedef $$LiburTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LiburTable,
      LiburData,
      $$LiburTableFilterComposer,
      $$LiburTableOrderingComposer,
      $$LiburTableAnnotationComposer,
      $$LiburTableCreateCompanionBuilder,
      $$LiburTableUpdateCompanionBuilder,
      (LiburData, BaseReferences<_$AppDatabase, $LiburTable, LiburData>),
      LiburData,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$HalaqohTableTableManager get halaqoh =>
      $$HalaqohTableTableManager(_db, _db.halaqoh);
  $$PencatatTableTableManager get pencatat =>
      $$PencatatTableTableManager(_db, _db.pencatat);
  $$SantriTableTableManager get santri =>
      $$SantriTableTableManager(_db, _db.santri);
  $$SetoranEntryTableTableManager get setoranEntry =>
      $$SetoranEntryTableTableManager(_db, _db.setoranEntry);
  $$BackupLogTableTableManager get backupLog =>
      $$BackupLogTableTableManager(_db, _db.backupLog);
  $$KehadiranTableTableManager get kehadiran =>
      $$KehadiranTableTableManager(_db, _db.kehadiran);
  $$UjianKenaikanTableTableManager get ujianKenaikan =>
      $$UjianKenaikanTableTableManager(_db, _db.ujianKenaikan);
  $$LiburTableTableManager get libur =>
      $$LiburTableTableManager(_db, _db.libur);
}
