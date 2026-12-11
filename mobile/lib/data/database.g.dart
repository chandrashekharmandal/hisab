// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'database.dart';

// ignore_for_file: type=lint
class $BanksTable extends Banks with TableInfo<$BanksTable, Bank> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BanksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'),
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
  static const VerificationMeta _accountNumberMeta = const VerificationMeta('accountNumber');
  @override
  late final GeneratedColumn<String> accountNumber = GeneratedColumn<String>(
    'account_number',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _ifscMeta = const VerificationMeta('ifsc');
  @override
  late final GeneratedColumn<String> ifsc = GeneratedColumn<String>(
    'ifsc',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _balanceMeta = const VerificationMeta('balance');
  @override
  late final GeneratedColumn<int> balance = GeneratedColumn<int>(
    'balance',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _balanceAsOfMeta = const VerificationMeta('balanceAsOf');
  @override
  late final GeneratedColumn<int> balanceAsOf = GeneratedColumn<int>(
    'balance_as_of',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta('sortOrder');
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    accountNumber,
    ifsc,
    balance,
    balanceAsOf,
    sortOrder,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'banks';
  @override
  VerificationContext validateIntegrity(Insertable<Bank> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('name')) {
      context.handle(_nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('account_number')) {
      context.handle(
        _accountNumberMeta,
        accountNumber.isAcceptableOrUnknown(data['account_number']!, _accountNumberMeta),
      );
    }
    if (data.containsKey('ifsc')) {
      context.handle(_ifscMeta, ifsc.isAcceptableOrUnknown(data['ifsc']!, _ifscMeta));
    }
    if (data.containsKey('balance')) {
      context.handle(_balanceMeta, balance.isAcceptableOrUnknown(data['balance']!, _balanceMeta));
    }
    if (data.containsKey('balance_as_of')) {
      context.handle(
        _balanceAsOfMeta,
        balanceAsOf.isAcceptableOrUnknown(data['balance_as_of']!, _balanceAsOfMeta),
      );
    } else if (isInserting) {
      context.missing(_balanceAsOfMeta);
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Bank map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Bank(
      id: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      name: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      accountNumber: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}account_number'],
      )!,
      ifsc: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}ifsc']),
      balance: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}balance'],
      )!,
      balanceAsOf: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}balance_as_of'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      )!,
    );
  }

  @override
  $BanksTable createAlias(String alias) {
    return $BanksTable(attachedDatabase, alias);
  }
}

class Bank extends DataClass implements Insertable<Bank> {
  final int id;
  final String name;
  final String accountNumber;
  final String? ifsc;
  final int balance;

  /// The balance was correct at this moment (epoch millis). SMS from before
  /// it are already included and are recorded as history only.
  final int balanceAsOf;
  final int sortOrder;
  const Bank({
    required this.id,
    required this.name,
    required this.accountNumber,
    this.ifsc,
    required this.balance,
    required this.balanceAsOf,
    required this.sortOrder,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['name'] = Variable<String>(name);
    map['account_number'] = Variable<String>(accountNumber);
    if (!nullToAbsent || ifsc != null) {
      map['ifsc'] = Variable<String>(ifsc);
    }
    map['balance'] = Variable<int>(balance);
    map['balance_as_of'] = Variable<int>(balanceAsOf);
    map['sort_order'] = Variable<int>(sortOrder);
    return map;
  }

  BanksCompanion toCompanion(bool nullToAbsent) {
    return BanksCompanion(
      id: Value(id),
      name: Value(name),
      accountNumber: Value(accountNumber),
      ifsc: ifsc == null && nullToAbsent ? const Value.absent() : Value(ifsc),
      balance: Value(balance),
      balanceAsOf: Value(balanceAsOf),
      sortOrder: Value(sortOrder),
    );
  }

  factory Bank.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Bank(
      id: serializer.fromJson<int>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      accountNumber: serializer.fromJson<String>(json['accountNumber']),
      ifsc: serializer.fromJson<String?>(json['ifsc']),
      balance: serializer.fromJson<int>(json['balance']),
      balanceAsOf: serializer.fromJson<int>(json['balanceAsOf']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'name': serializer.toJson<String>(name),
      'accountNumber': serializer.toJson<String>(accountNumber),
      'ifsc': serializer.toJson<String?>(ifsc),
      'balance': serializer.toJson<int>(balance),
      'balanceAsOf': serializer.toJson<int>(balanceAsOf),
      'sortOrder': serializer.toJson<int>(sortOrder),
    };
  }

  Bank copyWith({
    int? id,
    String? name,
    String? accountNumber,
    Value<String?> ifsc = const Value.absent(),
    int? balance,
    int? balanceAsOf,
    int? sortOrder,
  }) => Bank(
    id: id ?? this.id,
    name: name ?? this.name,
    accountNumber: accountNumber ?? this.accountNumber,
    ifsc: ifsc.present ? ifsc.value : this.ifsc,
    balance: balance ?? this.balance,
    balanceAsOf: balanceAsOf ?? this.balanceAsOf,
    sortOrder: sortOrder ?? this.sortOrder,
  );
  Bank copyWithCompanion(BanksCompanion data) {
    return Bank(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      accountNumber: data.accountNumber.present ? data.accountNumber.value : this.accountNumber,
      ifsc: data.ifsc.present ? data.ifsc.value : this.ifsc,
      balance: data.balance.present ? data.balance.value : this.balance,
      balanceAsOf: data.balanceAsOf.present ? data.balanceAsOf.value : this.balanceAsOf,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Bank(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('accountNumber: $accountNumber, ')
          ..write('ifsc: $ifsc, ')
          ..write('balance: $balance, ')
          ..write('balanceAsOf: $balanceAsOf, ')
          ..write('sortOrder: $sortOrder')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, accountNumber, ifsc, balance, balanceAsOf, sortOrder);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Bank &&
          other.id == this.id &&
          other.name == this.name &&
          other.accountNumber == this.accountNumber &&
          other.ifsc == this.ifsc &&
          other.balance == this.balance &&
          other.balanceAsOf == this.balanceAsOf &&
          other.sortOrder == this.sortOrder);
}

class BanksCompanion extends UpdateCompanion<Bank> {
  final Value<int> id;
  final Value<String> name;
  final Value<String> accountNumber;
  final Value<String?> ifsc;
  final Value<int> balance;
  final Value<int> balanceAsOf;
  final Value<int> sortOrder;
  const BanksCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.accountNumber = const Value.absent(),
    this.ifsc = const Value.absent(),
    this.balance = const Value.absent(),
    this.balanceAsOf = const Value.absent(),
    this.sortOrder = const Value.absent(),
  });
  BanksCompanion.insert({
    this.id = const Value.absent(),
    required String name,
    this.accountNumber = const Value.absent(),
    this.ifsc = const Value.absent(),
    this.balance = const Value.absent(),
    required int balanceAsOf,
    this.sortOrder = const Value.absent(),
  }) : name = Value(name),
       balanceAsOf = Value(balanceAsOf);
  static Insertable<Bank> custom({
    Expression<int>? id,
    Expression<String>? name,
    Expression<String>? accountNumber,
    Expression<String>? ifsc,
    Expression<int>? balance,
    Expression<int>? balanceAsOf,
    Expression<int>? sortOrder,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (accountNumber != null) 'account_number': accountNumber,
      if (ifsc != null) 'ifsc': ifsc,
      if (balance != null) 'balance': balance,
      if (balanceAsOf != null) 'balance_as_of': balanceAsOf,
      if (sortOrder != null) 'sort_order': sortOrder,
    });
  }

  BanksCompanion copyWith({
    Value<int>? id,
    Value<String>? name,
    Value<String>? accountNumber,
    Value<String?>? ifsc,
    Value<int>? balance,
    Value<int>? balanceAsOf,
    Value<int>? sortOrder,
  }) {
    return BanksCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      accountNumber: accountNumber ?? this.accountNumber,
      ifsc: ifsc ?? this.ifsc,
      balance: balance ?? this.balance,
      balanceAsOf: balanceAsOf ?? this.balanceAsOf,
      sortOrder: sortOrder ?? this.sortOrder,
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
    if (accountNumber.present) {
      map['account_number'] = Variable<String>(accountNumber.value);
    }
    if (ifsc.present) {
      map['ifsc'] = Variable<String>(ifsc.value);
    }
    if (balance.present) {
      map['balance'] = Variable<int>(balance.value);
    }
    if (balanceAsOf.present) {
      map['balance_as_of'] = Variable<int>(balanceAsOf.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BanksCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('accountNumber: $accountNumber, ')
          ..write('ifsc: $ifsc, ')
          ..write('balance: $balance, ')
          ..write('balanceAsOf: $balanceAsOf, ')
          ..write('sortOrder: $sortOrder')
          ..write(')'))
        .toString();
  }
}

class $CreditCardsTable extends CreditCards with TableInfo<$CreditCardsTable, CreditCard> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CreditCardsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'),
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
  static const VerificationMeta _issuerMeta = const VerificationMeta('issuer');
  @override
  late final GeneratedColumn<String> issuer = GeneratedColumn<String>(
    'issuer',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _networkMeta = const VerificationMeta('network');
  @override
  late final GeneratedColumn<String> network = GeneratedColumn<String>(
    'network',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('other'),
  );
  static const VerificationMeta _last4Meta = const VerificationMeta('last4');
  @override
  late final GeneratedColumn<String> last4 = GeneratedColumn<String>(
    'last4',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _creditLimitMeta = const VerificationMeta('creditLimit');
  @override
  late final GeneratedColumn<int> creditLimit = GeneratedColumn<int>(
    'credit_limit',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _spentMeta = const VerificationMeta('spent');
  @override
  late final GeneratedColumn<int> spent = GeneratedColumn<int>(
    'spent',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _expiryMeta = const VerificationMeta('expiry');
  @override
  late final GeneratedColumn<String> expiry = GeneratedColumn<String>(
    'expiry',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _dueDayMeta = const VerificationMeta('dueDay');
  @override
  late final GeneratedColumn<int> dueDay = GeneratedColumn<int>(
    'due_day',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _spentAsOfMeta = const VerificationMeta('spentAsOf');
  @override
  late final GeneratedColumn<int> spentAsOf = GeneratedColumn<int>(
    'spent_as_of',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta('sortOrder');
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    issuer,
    network,
    last4,
    creditLimit,
    spent,
    expiry,
    dueDay,
    spentAsOf,
    sortOrder,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'credit_cards';
  @override
  VerificationContext validateIntegrity(
    Insertable<CreditCard> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('name')) {
      context.handle(_nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('issuer')) {
      context.handle(_issuerMeta, issuer.isAcceptableOrUnknown(data['issuer']!, _issuerMeta));
    }
    if (data.containsKey('network')) {
      context.handle(_networkMeta, network.isAcceptableOrUnknown(data['network']!, _networkMeta));
    }
    if (data.containsKey('last4')) {
      context.handle(_last4Meta, last4.isAcceptableOrUnknown(data['last4']!, _last4Meta));
    }
    if (data.containsKey('credit_limit')) {
      context.handle(
        _creditLimitMeta,
        creditLimit.isAcceptableOrUnknown(data['credit_limit']!, _creditLimitMeta),
      );
    }
    if (data.containsKey('spent')) {
      context.handle(_spentMeta, spent.isAcceptableOrUnknown(data['spent']!, _spentMeta));
    }
    if (data.containsKey('expiry')) {
      context.handle(_expiryMeta, expiry.isAcceptableOrUnknown(data['expiry']!, _expiryMeta));
    }
    if (data.containsKey('due_day')) {
      context.handle(_dueDayMeta, dueDay.isAcceptableOrUnknown(data['due_day']!, _dueDayMeta));
    }
    if (data.containsKey('spent_as_of')) {
      context.handle(
        _spentAsOfMeta,
        spentAsOf.isAcceptableOrUnknown(data['spent_as_of']!, _spentAsOfMeta),
      );
    } else if (isInserting) {
      context.missing(_spentAsOfMeta);
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CreditCard map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CreditCard(
      id: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      name: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      issuer: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}issuer'],
      )!,
      network: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}network'],
      )!,
      last4: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last4'],
      )!,
      creditLimit: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}credit_limit'],
      )!,
      spent: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}spent'])!,
      expiry: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}expiry'],
      )!,
      dueDay: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}due_day'],
      ),
      spentAsOf: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}spent_as_of'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      )!,
    );
  }

  @override
  $CreditCardsTable createAlias(String alias) {
    return $CreditCardsTable(attachedDatabase, alias);
  }
}

class CreditCard extends DataClass implements Insertable<CreditCard> {
  final int id;
  final String name;

  /// Issuing bank, e.g. "HDFC Bank".
  final String issuer;

  /// visa · mastercard · rupay · amex · jcb · diners · other
  final String network;
  final String last4;
  final int creditLimit;

  /// Current unpaid spends (outstanding).
  final int spent;

  /// `MM/YY`.
  final String expiry;

  /// Day of month the bill is due, if known.
  final int? dueDay;
  final int spentAsOf;
  final int sortOrder;
  const CreditCard({
    required this.id,
    required this.name,
    required this.issuer,
    required this.network,
    required this.last4,
    required this.creditLimit,
    required this.spent,
    required this.expiry,
    this.dueDay,
    required this.spentAsOf,
    required this.sortOrder,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['name'] = Variable<String>(name);
    map['issuer'] = Variable<String>(issuer);
    map['network'] = Variable<String>(network);
    map['last4'] = Variable<String>(last4);
    map['credit_limit'] = Variable<int>(creditLimit);
    map['spent'] = Variable<int>(spent);
    map['expiry'] = Variable<String>(expiry);
    if (!nullToAbsent || dueDay != null) {
      map['due_day'] = Variable<int>(dueDay);
    }
    map['spent_as_of'] = Variable<int>(spentAsOf);
    map['sort_order'] = Variable<int>(sortOrder);
    return map;
  }

  CreditCardsCompanion toCompanion(bool nullToAbsent) {
    return CreditCardsCompanion(
      id: Value(id),
      name: Value(name),
      issuer: Value(issuer),
      network: Value(network),
      last4: Value(last4),
      creditLimit: Value(creditLimit),
      spent: Value(spent),
      expiry: Value(expiry),
      dueDay: dueDay == null && nullToAbsent ? const Value.absent() : Value(dueDay),
      spentAsOf: Value(spentAsOf),
      sortOrder: Value(sortOrder),
    );
  }

  factory CreditCard.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CreditCard(
      id: serializer.fromJson<int>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      issuer: serializer.fromJson<String>(json['issuer']),
      network: serializer.fromJson<String>(json['network']),
      last4: serializer.fromJson<String>(json['last4']),
      creditLimit: serializer.fromJson<int>(json['creditLimit']),
      spent: serializer.fromJson<int>(json['spent']),
      expiry: serializer.fromJson<String>(json['expiry']),
      dueDay: serializer.fromJson<int?>(json['dueDay']),
      spentAsOf: serializer.fromJson<int>(json['spentAsOf']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'name': serializer.toJson<String>(name),
      'issuer': serializer.toJson<String>(issuer),
      'network': serializer.toJson<String>(network),
      'last4': serializer.toJson<String>(last4),
      'creditLimit': serializer.toJson<int>(creditLimit),
      'spent': serializer.toJson<int>(spent),
      'expiry': serializer.toJson<String>(expiry),
      'dueDay': serializer.toJson<int?>(dueDay),
      'spentAsOf': serializer.toJson<int>(spentAsOf),
      'sortOrder': serializer.toJson<int>(sortOrder),
    };
  }

  CreditCard copyWith({
    int? id,
    String? name,
    String? issuer,
    String? network,
    String? last4,
    int? creditLimit,
    int? spent,
    String? expiry,
    Value<int?> dueDay = const Value.absent(),
    int? spentAsOf,
    int? sortOrder,
  }) => CreditCard(
    id: id ?? this.id,
    name: name ?? this.name,
    issuer: issuer ?? this.issuer,
    network: network ?? this.network,
    last4: last4 ?? this.last4,
    creditLimit: creditLimit ?? this.creditLimit,
    spent: spent ?? this.spent,
    expiry: expiry ?? this.expiry,
    dueDay: dueDay.present ? dueDay.value : this.dueDay,
    spentAsOf: spentAsOf ?? this.spentAsOf,
    sortOrder: sortOrder ?? this.sortOrder,
  );
  CreditCard copyWithCompanion(CreditCardsCompanion data) {
    return CreditCard(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      issuer: data.issuer.present ? data.issuer.value : this.issuer,
      network: data.network.present ? data.network.value : this.network,
      last4: data.last4.present ? data.last4.value : this.last4,
      creditLimit: data.creditLimit.present ? data.creditLimit.value : this.creditLimit,
      spent: data.spent.present ? data.spent.value : this.spent,
      expiry: data.expiry.present ? data.expiry.value : this.expiry,
      dueDay: data.dueDay.present ? data.dueDay.value : this.dueDay,
      spentAsOf: data.spentAsOf.present ? data.spentAsOf.value : this.spentAsOf,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CreditCard(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('issuer: $issuer, ')
          ..write('network: $network, ')
          ..write('last4: $last4, ')
          ..write('creditLimit: $creditLimit, ')
          ..write('spent: $spent, ')
          ..write('expiry: $expiry, ')
          ..write('dueDay: $dueDay, ')
          ..write('spentAsOf: $spentAsOf, ')
          ..write('sortOrder: $sortOrder')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    issuer,
    network,
    last4,
    creditLimit,
    spent,
    expiry,
    dueDay,
    spentAsOf,
    sortOrder,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CreditCard &&
          other.id == this.id &&
          other.name == this.name &&
          other.issuer == this.issuer &&
          other.network == this.network &&
          other.last4 == this.last4 &&
          other.creditLimit == this.creditLimit &&
          other.spent == this.spent &&
          other.expiry == this.expiry &&
          other.dueDay == this.dueDay &&
          other.spentAsOf == this.spentAsOf &&
          other.sortOrder == this.sortOrder);
}

class CreditCardsCompanion extends UpdateCompanion<CreditCard> {
  final Value<int> id;
  final Value<String> name;
  final Value<String> issuer;
  final Value<String> network;
  final Value<String> last4;
  final Value<int> creditLimit;
  final Value<int> spent;
  final Value<String> expiry;
  final Value<int?> dueDay;
  final Value<int> spentAsOf;
  final Value<int> sortOrder;
  const CreditCardsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.issuer = const Value.absent(),
    this.network = const Value.absent(),
    this.last4 = const Value.absent(),
    this.creditLimit = const Value.absent(),
    this.spent = const Value.absent(),
    this.expiry = const Value.absent(),
    this.dueDay = const Value.absent(),
    this.spentAsOf = const Value.absent(),
    this.sortOrder = const Value.absent(),
  });
  CreditCardsCompanion.insert({
    this.id = const Value.absent(),
    required String name,
    this.issuer = const Value.absent(),
    this.network = const Value.absent(),
    this.last4 = const Value.absent(),
    this.creditLimit = const Value.absent(),
    this.spent = const Value.absent(),
    this.expiry = const Value.absent(),
    this.dueDay = const Value.absent(),
    required int spentAsOf,
    this.sortOrder = const Value.absent(),
  }) : name = Value(name),
       spentAsOf = Value(spentAsOf);
  static Insertable<CreditCard> custom({
    Expression<int>? id,
    Expression<String>? name,
    Expression<String>? issuer,
    Expression<String>? network,
    Expression<String>? last4,
    Expression<int>? creditLimit,
    Expression<int>? spent,
    Expression<String>? expiry,
    Expression<int>? dueDay,
    Expression<int>? spentAsOf,
    Expression<int>? sortOrder,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (issuer != null) 'issuer': issuer,
      if (network != null) 'network': network,
      if (last4 != null) 'last4': last4,
      if (creditLimit != null) 'credit_limit': creditLimit,
      if (spent != null) 'spent': spent,
      if (expiry != null) 'expiry': expiry,
      if (dueDay != null) 'due_day': dueDay,
      if (spentAsOf != null) 'spent_as_of': spentAsOf,
      if (sortOrder != null) 'sort_order': sortOrder,
    });
  }

  CreditCardsCompanion copyWith({
    Value<int>? id,
    Value<String>? name,
    Value<String>? issuer,
    Value<String>? network,
    Value<String>? last4,
    Value<int>? creditLimit,
    Value<int>? spent,
    Value<String>? expiry,
    Value<int?>? dueDay,
    Value<int>? spentAsOf,
    Value<int>? sortOrder,
  }) {
    return CreditCardsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      issuer: issuer ?? this.issuer,
      network: network ?? this.network,
      last4: last4 ?? this.last4,
      creditLimit: creditLimit ?? this.creditLimit,
      spent: spent ?? this.spent,
      expiry: expiry ?? this.expiry,
      dueDay: dueDay ?? this.dueDay,
      spentAsOf: spentAsOf ?? this.spentAsOf,
      sortOrder: sortOrder ?? this.sortOrder,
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
    if (issuer.present) {
      map['issuer'] = Variable<String>(issuer.value);
    }
    if (network.present) {
      map['network'] = Variable<String>(network.value);
    }
    if (last4.present) {
      map['last4'] = Variable<String>(last4.value);
    }
    if (creditLimit.present) {
      map['credit_limit'] = Variable<int>(creditLimit.value);
    }
    if (spent.present) {
      map['spent'] = Variable<int>(spent.value);
    }
    if (expiry.present) {
      map['expiry'] = Variable<String>(expiry.value);
    }
    if (dueDay.present) {
      map['due_day'] = Variable<int>(dueDay.value);
    }
    if (spentAsOf.present) {
      map['spent_as_of'] = Variable<int>(spentAsOf.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CreditCardsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('issuer: $issuer, ')
          ..write('network: $network, ')
          ..write('last4: $last4, ')
          ..write('creditLimit: $creditLimit, ')
          ..write('spent: $spent, ')
          ..write('expiry: $expiry, ')
          ..write('dueDay: $dueDay, ')
          ..write('spentAsOf: $spentAsOf, ')
          ..write('sortOrder: $sortOrder')
          ..write(')'))
        .toString();
  }
}

class $FundsTable extends Funds with TableInfo<$FundsTable, Fund> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FundsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'),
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
  static const VerificationMeta _investedMeta = const VerificationMeta('invested');
  @override
  late final GeneratedColumn<int> invested = GeneratedColumn<int>(
    'invested',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _currentValueMeta = const VerificationMeta('currentValue');
  @override
  late final GeneratedColumn<int> currentValue = GeneratedColumn<int>(
    'current_value',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sipMeta = const VerificationMeta('sip');
  @override
  late final GeneratedColumn<int> sip = GeneratedColumn<int>(
    'sip',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _sipDayMeta = const VerificationMeta('sipDay');
  @override
  late final GeneratedColumn<int> sipDay = GeneratedColumn<int>(
    'sip_day',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastSipMonthMeta = const VerificationMeta('lastSipMonth');
  @override
  late final GeneratedColumn<String> lastSipMonth = GeneratedColumn<String>(
    'last_sip_month',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta('sortOrder');
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    invested,
    currentValue,
    sip,
    sipDay,
    lastSipMonth,
    sortOrder,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'funds';
  @override
  VerificationContext validateIntegrity(Insertable<Fund> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('name')) {
      context.handle(_nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('invested')) {
      context.handle(
        _investedMeta,
        invested.isAcceptableOrUnknown(data['invested']!, _investedMeta),
      );
    }
    if (data.containsKey('current_value')) {
      context.handle(
        _currentValueMeta,
        currentValue.isAcceptableOrUnknown(data['current_value']!, _currentValueMeta),
      );
    }
    if (data.containsKey('sip')) {
      context.handle(_sipMeta, sip.isAcceptableOrUnknown(data['sip']!, _sipMeta));
    }
    if (data.containsKey('sip_day')) {
      context.handle(_sipDayMeta, sipDay.isAcceptableOrUnknown(data['sip_day']!, _sipDayMeta));
    }
    if (data.containsKey('last_sip_month')) {
      context.handle(
        _lastSipMonthMeta,
        lastSipMonth.isAcceptableOrUnknown(data['last_sip_month']!, _lastSipMonthMeta),
      );
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Fund map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Fund(
      id: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      name: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      invested: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}invested'],
      )!,
      currentValue: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}current_value'],
      ),
      sip: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}sip'])!,
      sipDay: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sip_day'],
      ),
      lastSipMonth: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_sip_month'],
      ),
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      )!,
    );
  }

  @override
  $FundsTable createAlias(String alias) {
    return $FundsTable(attachedDatabase, alias);
  }
}

class Fund extends DataClass implements Insertable<Fund> {
  final int id;
  final String name;
  final int invested;

  /// Current market value, if the user tracks it. Null → [invested].
  final int? currentValue;
  final int sip;

  /// Day of month the SIP is debited. When set, the SIP is added to
  /// [invested] automatically once a month.
  final int? sipDay;

  /// `YYYY-MM` of the last SIP added automatically or by hand.
  final String? lastSipMonth;
  final int sortOrder;
  const Fund({
    required this.id,
    required this.name,
    required this.invested,
    this.currentValue,
    required this.sip,
    this.sipDay,
    this.lastSipMonth,
    required this.sortOrder,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['name'] = Variable<String>(name);
    map['invested'] = Variable<int>(invested);
    if (!nullToAbsent || currentValue != null) {
      map['current_value'] = Variable<int>(currentValue);
    }
    map['sip'] = Variable<int>(sip);
    if (!nullToAbsent || sipDay != null) {
      map['sip_day'] = Variable<int>(sipDay);
    }
    if (!nullToAbsent || lastSipMonth != null) {
      map['last_sip_month'] = Variable<String>(lastSipMonth);
    }
    map['sort_order'] = Variable<int>(sortOrder);
    return map;
  }

  FundsCompanion toCompanion(bool nullToAbsent) {
    return FundsCompanion(
      id: Value(id),
      name: Value(name),
      invested: Value(invested),
      currentValue: currentValue == null && nullToAbsent
          ? const Value.absent()
          : Value(currentValue),
      sip: Value(sip),
      sipDay: sipDay == null && nullToAbsent ? const Value.absent() : Value(sipDay),
      lastSipMonth: lastSipMonth == null && nullToAbsent
          ? const Value.absent()
          : Value(lastSipMonth),
      sortOrder: Value(sortOrder),
    );
  }

  factory Fund.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Fund(
      id: serializer.fromJson<int>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      invested: serializer.fromJson<int>(json['invested']),
      currentValue: serializer.fromJson<int?>(json['currentValue']),
      sip: serializer.fromJson<int>(json['sip']),
      sipDay: serializer.fromJson<int?>(json['sipDay']),
      lastSipMonth: serializer.fromJson<String?>(json['lastSipMonth']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'name': serializer.toJson<String>(name),
      'invested': serializer.toJson<int>(invested),
      'currentValue': serializer.toJson<int?>(currentValue),
      'sip': serializer.toJson<int>(sip),
      'sipDay': serializer.toJson<int?>(sipDay),
      'lastSipMonth': serializer.toJson<String?>(lastSipMonth),
      'sortOrder': serializer.toJson<int>(sortOrder),
    };
  }

  Fund copyWith({
    int? id,
    String? name,
    int? invested,
    Value<int?> currentValue = const Value.absent(),
    int? sip,
    Value<int?> sipDay = const Value.absent(),
    Value<String?> lastSipMonth = const Value.absent(),
    int? sortOrder,
  }) => Fund(
    id: id ?? this.id,
    name: name ?? this.name,
    invested: invested ?? this.invested,
    currentValue: currentValue.present ? currentValue.value : this.currentValue,
    sip: sip ?? this.sip,
    sipDay: sipDay.present ? sipDay.value : this.sipDay,
    lastSipMonth: lastSipMonth.present ? lastSipMonth.value : this.lastSipMonth,
    sortOrder: sortOrder ?? this.sortOrder,
  );
  Fund copyWithCompanion(FundsCompanion data) {
    return Fund(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      invested: data.invested.present ? data.invested.value : this.invested,
      currentValue: data.currentValue.present ? data.currentValue.value : this.currentValue,
      sip: data.sip.present ? data.sip.value : this.sip,
      sipDay: data.sipDay.present ? data.sipDay.value : this.sipDay,
      lastSipMonth: data.lastSipMonth.present ? data.lastSipMonth.value : this.lastSipMonth,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Fund(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('invested: $invested, ')
          ..write('currentValue: $currentValue, ')
          ..write('sip: $sip, ')
          ..write('sipDay: $sipDay, ')
          ..write('lastSipMonth: $lastSipMonth, ')
          ..write('sortOrder: $sortOrder')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, name, invested, currentValue, sip, sipDay, lastSipMonth, sortOrder);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Fund &&
          other.id == this.id &&
          other.name == this.name &&
          other.invested == this.invested &&
          other.currentValue == this.currentValue &&
          other.sip == this.sip &&
          other.sipDay == this.sipDay &&
          other.lastSipMonth == this.lastSipMonth &&
          other.sortOrder == this.sortOrder);
}

class FundsCompanion extends UpdateCompanion<Fund> {
  final Value<int> id;
  final Value<String> name;
  final Value<int> invested;
  final Value<int?> currentValue;
  final Value<int> sip;
  final Value<int?> sipDay;
  final Value<String?> lastSipMonth;
  final Value<int> sortOrder;
  const FundsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.invested = const Value.absent(),
    this.currentValue = const Value.absent(),
    this.sip = const Value.absent(),
    this.sipDay = const Value.absent(),
    this.lastSipMonth = const Value.absent(),
    this.sortOrder = const Value.absent(),
  });
  FundsCompanion.insert({
    this.id = const Value.absent(),
    required String name,
    this.invested = const Value.absent(),
    this.currentValue = const Value.absent(),
    this.sip = const Value.absent(),
    this.sipDay = const Value.absent(),
    this.lastSipMonth = const Value.absent(),
    this.sortOrder = const Value.absent(),
  }) : name = Value(name);
  static Insertable<Fund> custom({
    Expression<int>? id,
    Expression<String>? name,
    Expression<int>? invested,
    Expression<int>? currentValue,
    Expression<int>? sip,
    Expression<int>? sipDay,
    Expression<String>? lastSipMonth,
    Expression<int>? sortOrder,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (invested != null) 'invested': invested,
      if (currentValue != null) 'current_value': currentValue,
      if (sip != null) 'sip': sip,
      if (sipDay != null) 'sip_day': sipDay,
      if (lastSipMonth != null) 'last_sip_month': lastSipMonth,
      if (sortOrder != null) 'sort_order': sortOrder,
    });
  }

  FundsCompanion copyWith({
    Value<int>? id,
    Value<String>? name,
    Value<int>? invested,
    Value<int?>? currentValue,
    Value<int>? sip,
    Value<int?>? sipDay,
    Value<String?>? lastSipMonth,
    Value<int>? sortOrder,
  }) {
    return FundsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      invested: invested ?? this.invested,
      currentValue: currentValue ?? this.currentValue,
      sip: sip ?? this.sip,
      sipDay: sipDay ?? this.sipDay,
      lastSipMonth: lastSipMonth ?? this.lastSipMonth,
      sortOrder: sortOrder ?? this.sortOrder,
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
    if (invested.present) {
      map['invested'] = Variable<int>(invested.value);
    }
    if (currentValue.present) {
      map['current_value'] = Variable<int>(currentValue.value);
    }
    if (sip.present) {
      map['sip'] = Variable<int>(sip.value);
    }
    if (sipDay.present) {
      map['sip_day'] = Variable<int>(sipDay.value);
    }
    if (lastSipMonth.present) {
      map['last_sip_month'] = Variable<String>(lastSipMonth.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FundsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('invested: $invested, ')
          ..write('currentValue: $currentValue, ')
          ..write('sip: $sip, ')
          ..write('sipDay: $sipDay, ')
          ..write('lastSipMonth: $lastSipMonth, ')
          ..write('sortOrder: $sortOrder')
          ..write(')'))
        .toString();
  }
}

class $StocksTable extends Stocks with TableInfo<$StocksTable, Stock> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $StocksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'),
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
  static const VerificationMeta _investedMeta = const VerificationMeta('invested');
  @override
  late final GeneratedColumn<int> invested = GeneratedColumn<int>(
    'invested',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _currentValueMeta = const VerificationMeta('currentValue');
  @override
  late final GeneratedColumn<int> currentValue = GeneratedColumn<int>(
    'current_value',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _quantityMeta = const VerificationMeta('quantity');
  @override
  late final GeneratedColumn<int> quantity = GeneratedColumn<int>(
    'quantity',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta('sortOrder');
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [id, name, invested, currentValue, quantity, sortOrder];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'stocks';
  @override
  VerificationContext validateIntegrity(Insertable<Stock> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('name')) {
      context.handle(_nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('invested')) {
      context.handle(
        _investedMeta,
        invested.isAcceptableOrUnknown(data['invested']!, _investedMeta),
      );
    }
    if (data.containsKey('current_value')) {
      context.handle(
        _currentValueMeta,
        currentValue.isAcceptableOrUnknown(data['current_value']!, _currentValueMeta),
      );
    }
    if (data.containsKey('quantity')) {
      context.handle(
        _quantityMeta,
        quantity.isAcceptableOrUnknown(data['quantity']!, _quantityMeta),
      );
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Stock map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Stock(
      id: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      name: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      invested: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}invested'],
      )!,
      currentValue: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}current_value'],
      ),
      quantity: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}quantity'],
      ),
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      )!,
    );
  }

  @override
  $StocksTable createAlias(String alias) {
    return $StocksTable(attachedDatabase, alias);
  }
}

class Stock extends DataClass implements Insertable<Stock> {
  final int id;
  final String name;
  final int invested;
  final int? currentValue;
  final int? quantity;
  final int sortOrder;
  const Stock({
    required this.id,
    required this.name,
    required this.invested,
    this.currentValue,
    this.quantity,
    required this.sortOrder,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['name'] = Variable<String>(name);
    map['invested'] = Variable<int>(invested);
    if (!nullToAbsent || currentValue != null) {
      map['current_value'] = Variable<int>(currentValue);
    }
    if (!nullToAbsent || quantity != null) {
      map['quantity'] = Variable<int>(quantity);
    }
    map['sort_order'] = Variable<int>(sortOrder);
    return map;
  }

  StocksCompanion toCompanion(bool nullToAbsent) {
    return StocksCompanion(
      id: Value(id),
      name: Value(name),
      invested: Value(invested),
      currentValue: currentValue == null && nullToAbsent
          ? const Value.absent()
          : Value(currentValue),
      quantity: quantity == null && nullToAbsent ? const Value.absent() : Value(quantity),
      sortOrder: Value(sortOrder),
    );
  }

  factory Stock.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Stock(
      id: serializer.fromJson<int>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      invested: serializer.fromJson<int>(json['invested']),
      currentValue: serializer.fromJson<int?>(json['currentValue']),
      quantity: serializer.fromJson<int?>(json['quantity']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'name': serializer.toJson<String>(name),
      'invested': serializer.toJson<int>(invested),
      'currentValue': serializer.toJson<int?>(currentValue),
      'quantity': serializer.toJson<int?>(quantity),
      'sortOrder': serializer.toJson<int>(sortOrder),
    };
  }

  Stock copyWith({
    int? id,
    String? name,
    int? invested,
    Value<int?> currentValue = const Value.absent(),
    Value<int?> quantity = const Value.absent(),
    int? sortOrder,
  }) => Stock(
    id: id ?? this.id,
    name: name ?? this.name,
    invested: invested ?? this.invested,
    currentValue: currentValue.present ? currentValue.value : this.currentValue,
    quantity: quantity.present ? quantity.value : this.quantity,
    sortOrder: sortOrder ?? this.sortOrder,
  );
  Stock copyWithCompanion(StocksCompanion data) {
    return Stock(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      invested: data.invested.present ? data.invested.value : this.invested,
      currentValue: data.currentValue.present ? data.currentValue.value : this.currentValue,
      quantity: data.quantity.present ? data.quantity.value : this.quantity,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Stock(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('invested: $invested, ')
          ..write('currentValue: $currentValue, ')
          ..write('quantity: $quantity, ')
          ..write('sortOrder: $sortOrder')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, invested, currentValue, quantity, sortOrder);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Stock &&
          other.id == this.id &&
          other.name == this.name &&
          other.invested == this.invested &&
          other.currentValue == this.currentValue &&
          other.quantity == this.quantity &&
          other.sortOrder == this.sortOrder);
}

class StocksCompanion extends UpdateCompanion<Stock> {
  final Value<int> id;
  final Value<String> name;
  final Value<int> invested;
  final Value<int?> currentValue;
  final Value<int?> quantity;
  final Value<int> sortOrder;
  const StocksCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.invested = const Value.absent(),
    this.currentValue = const Value.absent(),
    this.quantity = const Value.absent(),
    this.sortOrder = const Value.absent(),
  });
  StocksCompanion.insert({
    this.id = const Value.absent(),
    required String name,
    this.invested = const Value.absent(),
    this.currentValue = const Value.absent(),
    this.quantity = const Value.absent(),
    this.sortOrder = const Value.absent(),
  }) : name = Value(name);
  static Insertable<Stock> custom({
    Expression<int>? id,
    Expression<String>? name,
    Expression<int>? invested,
    Expression<int>? currentValue,
    Expression<int>? quantity,
    Expression<int>? sortOrder,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (invested != null) 'invested': invested,
      if (currentValue != null) 'current_value': currentValue,
      if (quantity != null) 'quantity': quantity,
      if (sortOrder != null) 'sort_order': sortOrder,
    });
  }

  StocksCompanion copyWith({
    Value<int>? id,
    Value<String>? name,
    Value<int>? invested,
    Value<int?>? currentValue,
    Value<int?>? quantity,
    Value<int>? sortOrder,
  }) {
    return StocksCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      invested: invested ?? this.invested,
      currentValue: currentValue ?? this.currentValue,
      quantity: quantity ?? this.quantity,
      sortOrder: sortOrder ?? this.sortOrder,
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
    if (invested.present) {
      map['invested'] = Variable<int>(invested.value);
    }
    if (currentValue.present) {
      map['current_value'] = Variable<int>(currentValue.value);
    }
    if (quantity.present) {
      map['quantity'] = Variable<int>(quantity.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('StocksCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('invested: $invested, ')
          ..write('currentValue: $currentValue, ')
          ..write('quantity: $quantity, ')
          ..write('sortOrder: $sortOrder')
          ..write(')'))
        .toString();
  }
}

class $LoansTable extends Loans with TableInfo<$LoansTable, Loan> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LoansTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'),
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
  static const VerificationMeta _lenderMeta = const VerificationMeta('lender');
  @override
  late final GeneratedColumn<String> lender = GeneratedColumn<String>(
    'lender',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _accountNumberMeta = const VerificationMeta('accountNumber');
  @override
  late final GeneratedColumn<String> accountNumber = GeneratedColumn<String>(
    'account_number',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  @override
  late final GeneratedColumn<String> type = GeneratedColumn<String>(
    'type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('personal'),
  );
  static const VerificationMeta _principalMeta = const VerificationMeta('principal');
  @override
  late final GeneratedColumn<int> principal = GeneratedColumn<int>(
    'principal',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _outstandingMeta = const VerificationMeta('outstanding');
  @override
  late final GeneratedColumn<int> outstanding = GeneratedColumn<int>(
    'outstanding',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _rateBpsMeta = const VerificationMeta('rateBps');
  @override
  late final GeneratedColumn<int> rateBps = GeneratedColumn<int>(
    'rate_bps',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _tenureMonthsMeta = const VerificationMeta('tenureMonths');
  @override
  late final GeneratedColumn<int> tenureMonths = GeneratedColumn<int>(
    'tenure_months',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _emiMeta = const VerificationMeta('emi');
  @override
  late final GeneratedColumn<int> emi = GeneratedColumn<int>(
    'emi',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _startDateMeta = const VerificationMeta('startDate');
  @override
  late final GeneratedColumn<int> startDate = GeneratedColumn<int>(
    'start_date',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _emiDayMeta = const VerificationMeta('emiDay');
  @override
  late final GeneratedColumn<int> emiDay = GeneratedColumn<int>(
    'emi_day',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastEmiMonthMeta = const VerificationMeta('lastEmiMonth');
  @override
  late final GeneratedColumn<String> lastEmiMonth = GeneratedColumn<String>(
    'last_emi_month',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _closedMeta = const VerificationMeta('closed');
  @override
  late final GeneratedColumn<bool> closed = GeneratedColumn<bool>(
    'closed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('CHECK ("closed" IN (0, 1))'),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta('sortOrder');
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    lender,
    accountNumber,
    type,
    principal,
    outstanding,
    rateBps,
    tenureMonths,
    emi,
    startDate,
    emiDay,
    lastEmiMonth,
    closed,
    sortOrder,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'loans';
  @override
  VerificationContext validateIntegrity(Insertable<Loan> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('name')) {
      context.handle(_nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('lender')) {
      context.handle(_lenderMeta, lender.isAcceptableOrUnknown(data['lender']!, _lenderMeta));
    }
    if (data.containsKey('account_number')) {
      context.handle(
        _accountNumberMeta,
        accountNumber.isAcceptableOrUnknown(data['account_number']!, _accountNumberMeta),
      );
    }
    if (data.containsKey('type')) {
      context.handle(_typeMeta, type.isAcceptableOrUnknown(data['type']!, _typeMeta));
    }
    if (data.containsKey('principal')) {
      context.handle(
        _principalMeta,
        principal.isAcceptableOrUnknown(data['principal']!, _principalMeta),
      );
    } else if (isInserting) {
      context.missing(_principalMeta);
    }
    if (data.containsKey('outstanding')) {
      context.handle(
        _outstandingMeta,
        outstanding.isAcceptableOrUnknown(data['outstanding']!, _outstandingMeta),
      );
    } else if (isInserting) {
      context.missing(_outstandingMeta);
    }
    if (data.containsKey('rate_bps')) {
      context.handle(_rateBpsMeta, rateBps.isAcceptableOrUnknown(data['rate_bps']!, _rateBpsMeta));
    } else if (isInserting) {
      context.missing(_rateBpsMeta);
    }
    if (data.containsKey('tenure_months')) {
      context.handle(
        _tenureMonthsMeta,
        tenureMonths.isAcceptableOrUnknown(data['tenure_months']!, _tenureMonthsMeta),
      );
    } else if (isInserting) {
      context.missing(_tenureMonthsMeta);
    }
    if (data.containsKey('emi')) {
      context.handle(_emiMeta, emi.isAcceptableOrUnknown(data['emi']!, _emiMeta));
    } else if (isInserting) {
      context.missing(_emiMeta);
    }
    if (data.containsKey('start_date')) {
      context.handle(
        _startDateMeta,
        startDate.isAcceptableOrUnknown(data['start_date']!, _startDateMeta),
      );
    } else if (isInserting) {
      context.missing(_startDateMeta);
    }
    if (data.containsKey('emi_day')) {
      context.handle(_emiDayMeta, emiDay.isAcceptableOrUnknown(data['emi_day']!, _emiDayMeta));
    }
    if (data.containsKey('last_emi_month')) {
      context.handle(
        _lastEmiMonthMeta,
        lastEmiMonth.isAcceptableOrUnknown(data['last_emi_month']!, _lastEmiMonthMeta),
      );
    }
    if (data.containsKey('closed')) {
      context.handle(_closedMeta, closed.isAcceptableOrUnknown(data['closed']!, _closedMeta));
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Loan map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Loan(
      id: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      name: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      lender: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}lender'],
      )!,
      accountNumber: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}account_number'],
      )!,
      type: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}type'])!,
      principal: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}principal'],
      )!,
      outstanding: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}outstanding'],
      )!,
      rateBps: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}rate_bps'],
      )!,
      tenureMonths: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}tenure_months'],
      )!,
      emi: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}emi'])!,
      startDate: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}start_date'],
      )!,
      emiDay: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}emi_day'],
      ),
      lastEmiMonth: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_emi_month'],
      ),
      closed: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}closed'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      )!,
    );
  }

  @override
  $LoansTable createAlias(String alias) {
    return $LoansTable(attachedDatabase, alias);
  }
}

class Loan extends DataClass implements Insertable<Loan> {
  final int id;
  final String name;
  final String lender;
  final String accountNumber;

  /// home · car · personal · education · gold · business · other
  final String type;
  final int principal;
  final int outstanding;

  /// Annual interest rate in hundredths of a percent: 10.50% → 1050.
  final int rateBps;
  final int tenureMonths;
  final int emi;
  final int startDate;

  /// Day of month the EMI is debited.
  final int? emiDay;

  /// `YYYY-MM` of the last EMI recorded.
  final String? lastEmiMonth;
  final bool closed;
  final int sortOrder;
  const Loan({
    required this.id,
    required this.name,
    required this.lender,
    required this.accountNumber,
    required this.type,
    required this.principal,
    required this.outstanding,
    required this.rateBps,
    required this.tenureMonths,
    required this.emi,
    required this.startDate,
    this.emiDay,
    this.lastEmiMonth,
    required this.closed,
    required this.sortOrder,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['name'] = Variable<String>(name);
    map['lender'] = Variable<String>(lender);
    map['account_number'] = Variable<String>(accountNumber);
    map['type'] = Variable<String>(type);
    map['principal'] = Variable<int>(principal);
    map['outstanding'] = Variable<int>(outstanding);
    map['rate_bps'] = Variable<int>(rateBps);
    map['tenure_months'] = Variable<int>(tenureMonths);
    map['emi'] = Variable<int>(emi);
    map['start_date'] = Variable<int>(startDate);
    if (!nullToAbsent || emiDay != null) {
      map['emi_day'] = Variable<int>(emiDay);
    }
    if (!nullToAbsent || lastEmiMonth != null) {
      map['last_emi_month'] = Variable<String>(lastEmiMonth);
    }
    map['closed'] = Variable<bool>(closed);
    map['sort_order'] = Variable<int>(sortOrder);
    return map;
  }

  LoansCompanion toCompanion(bool nullToAbsent) {
    return LoansCompanion(
      id: Value(id),
      name: Value(name),
      lender: Value(lender),
      accountNumber: Value(accountNumber),
      type: Value(type),
      principal: Value(principal),
      outstanding: Value(outstanding),
      rateBps: Value(rateBps),
      tenureMonths: Value(tenureMonths),
      emi: Value(emi),
      startDate: Value(startDate),
      emiDay: emiDay == null && nullToAbsent ? const Value.absent() : Value(emiDay),
      lastEmiMonth: lastEmiMonth == null && nullToAbsent
          ? const Value.absent()
          : Value(lastEmiMonth),
      closed: Value(closed),
      sortOrder: Value(sortOrder),
    );
  }

  factory Loan.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Loan(
      id: serializer.fromJson<int>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      lender: serializer.fromJson<String>(json['lender']),
      accountNumber: serializer.fromJson<String>(json['accountNumber']),
      type: serializer.fromJson<String>(json['type']),
      principal: serializer.fromJson<int>(json['principal']),
      outstanding: serializer.fromJson<int>(json['outstanding']),
      rateBps: serializer.fromJson<int>(json['rateBps']),
      tenureMonths: serializer.fromJson<int>(json['tenureMonths']),
      emi: serializer.fromJson<int>(json['emi']),
      startDate: serializer.fromJson<int>(json['startDate']),
      emiDay: serializer.fromJson<int?>(json['emiDay']),
      lastEmiMonth: serializer.fromJson<String?>(json['lastEmiMonth']),
      closed: serializer.fromJson<bool>(json['closed']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'name': serializer.toJson<String>(name),
      'lender': serializer.toJson<String>(lender),
      'accountNumber': serializer.toJson<String>(accountNumber),
      'type': serializer.toJson<String>(type),
      'principal': serializer.toJson<int>(principal),
      'outstanding': serializer.toJson<int>(outstanding),
      'rateBps': serializer.toJson<int>(rateBps),
      'tenureMonths': serializer.toJson<int>(tenureMonths),
      'emi': serializer.toJson<int>(emi),
      'startDate': serializer.toJson<int>(startDate),
      'emiDay': serializer.toJson<int?>(emiDay),
      'lastEmiMonth': serializer.toJson<String?>(lastEmiMonth),
      'closed': serializer.toJson<bool>(closed),
      'sortOrder': serializer.toJson<int>(sortOrder),
    };
  }

  Loan copyWith({
    int? id,
    String? name,
    String? lender,
    String? accountNumber,
    String? type,
    int? principal,
    int? outstanding,
    int? rateBps,
    int? tenureMonths,
    int? emi,
    int? startDate,
    Value<int?> emiDay = const Value.absent(),
    Value<String?> lastEmiMonth = const Value.absent(),
    bool? closed,
    int? sortOrder,
  }) => Loan(
    id: id ?? this.id,
    name: name ?? this.name,
    lender: lender ?? this.lender,
    accountNumber: accountNumber ?? this.accountNumber,
    type: type ?? this.type,
    principal: principal ?? this.principal,
    outstanding: outstanding ?? this.outstanding,
    rateBps: rateBps ?? this.rateBps,
    tenureMonths: tenureMonths ?? this.tenureMonths,
    emi: emi ?? this.emi,
    startDate: startDate ?? this.startDate,
    emiDay: emiDay.present ? emiDay.value : this.emiDay,
    lastEmiMonth: lastEmiMonth.present ? lastEmiMonth.value : this.lastEmiMonth,
    closed: closed ?? this.closed,
    sortOrder: sortOrder ?? this.sortOrder,
  );
  Loan copyWithCompanion(LoansCompanion data) {
    return Loan(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      lender: data.lender.present ? data.lender.value : this.lender,
      accountNumber: data.accountNumber.present ? data.accountNumber.value : this.accountNumber,
      type: data.type.present ? data.type.value : this.type,
      principal: data.principal.present ? data.principal.value : this.principal,
      outstanding: data.outstanding.present ? data.outstanding.value : this.outstanding,
      rateBps: data.rateBps.present ? data.rateBps.value : this.rateBps,
      tenureMonths: data.tenureMonths.present ? data.tenureMonths.value : this.tenureMonths,
      emi: data.emi.present ? data.emi.value : this.emi,
      startDate: data.startDate.present ? data.startDate.value : this.startDate,
      emiDay: data.emiDay.present ? data.emiDay.value : this.emiDay,
      lastEmiMonth: data.lastEmiMonth.present ? data.lastEmiMonth.value : this.lastEmiMonth,
      closed: data.closed.present ? data.closed.value : this.closed,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Loan(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('lender: $lender, ')
          ..write('accountNumber: $accountNumber, ')
          ..write('type: $type, ')
          ..write('principal: $principal, ')
          ..write('outstanding: $outstanding, ')
          ..write('rateBps: $rateBps, ')
          ..write('tenureMonths: $tenureMonths, ')
          ..write('emi: $emi, ')
          ..write('startDate: $startDate, ')
          ..write('emiDay: $emiDay, ')
          ..write('lastEmiMonth: $lastEmiMonth, ')
          ..write('closed: $closed, ')
          ..write('sortOrder: $sortOrder')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    lender,
    accountNumber,
    type,
    principal,
    outstanding,
    rateBps,
    tenureMonths,
    emi,
    startDate,
    emiDay,
    lastEmiMonth,
    closed,
    sortOrder,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Loan &&
          other.id == this.id &&
          other.name == this.name &&
          other.lender == this.lender &&
          other.accountNumber == this.accountNumber &&
          other.type == this.type &&
          other.principal == this.principal &&
          other.outstanding == this.outstanding &&
          other.rateBps == this.rateBps &&
          other.tenureMonths == this.tenureMonths &&
          other.emi == this.emi &&
          other.startDate == this.startDate &&
          other.emiDay == this.emiDay &&
          other.lastEmiMonth == this.lastEmiMonth &&
          other.closed == this.closed &&
          other.sortOrder == this.sortOrder);
}

class LoansCompanion extends UpdateCompanion<Loan> {
  final Value<int> id;
  final Value<String> name;
  final Value<String> lender;
  final Value<String> accountNumber;
  final Value<String> type;
  final Value<int> principal;
  final Value<int> outstanding;
  final Value<int> rateBps;
  final Value<int> tenureMonths;
  final Value<int> emi;
  final Value<int> startDate;
  final Value<int?> emiDay;
  final Value<String?> lastEmiMonth;
  final Value<bool> closed;
  final Value<int> sortOrder;
  const LoansCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.lender = const Value.absent(),
    this.accountNumber = const Value.absent(),
    this.type = const Value.absent(),
    this.principal = const Value.absent(),
    this.outstanding = const Value.absent(),
    this.rateBps = const Value.absent(),
    this.tenureMonths = const Value.absent(),
    this.emi = const Value.absent(),
    this.startDate = const Value.absent(),
    this.emiDay = const Value.absent(),
    this.lastEmiMonth = const Value.absent(),
    this.closed = const Value.absent(),
    this.sortOrder = const Value.absent(),
  });
  LoansCompanion.insert({
    this.id = const Value.absent(),
    required String name,
    this.lender = const Value.absent(),
    this.accountNumber = const Value.absent(),
    this.type = const Value.absent(),
    required int principal,
    required int outstanding,
    required int rateBps,
    required int tenureMonths,
    required int emi,
    required int startDate,
    this.emiDay = const Value.absent(),
    this.lastEmiMonth = const Value.absent(),
    this.closed = const Value.absent(),
    this.sortOrder = const Value.absent(),
  }) : name = Value(name),
       principal = Value(principal),
       outstanding = Value(outstanding),
       rateBps = Value(rateBps),
       tenureMonths = Value(tenureMonths),
       emi = Value(emi),
       startDate = Value(startDate);
  static Insertable<Loan> custom({
    Expression<int>? id,
    Expression<String>? name,
    Expression<String>? lender,
    Expression<String>? accountNumber,
    Expression<String>? type,
    Expression<int>? principal,
    Expression<int>? outstanding,
    Expression<int>? rateBps,
    Expression<int>? tenureMonths,
    Expression<int>? emi,
    Expression<int>? startDate,
    Expression<int>? emiDay,
    Expression<String>? lastEmiMonth,
    Expression<bool>? closed,
    Expression<int>? sortOrder,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (lender != null) 'lender': lender,
      if (accountNumber != null) 'account_number': accountNumber,
      if (type != null) 'type': type,
      if (principal != null) 'principal': principal,
      if (outstanding != null) 'outstanding': outstanding,
      if (rateBps != null) 'rate_bps': rateBps,
      if (tenureMonths != null) 'tenure_months': tenureMonths,
      if (emi != null) 'emi': emi,
      if (startDate != null) 'start_date': startDate,
      if (emiDay != null) 'emi_day': emiDay,
      if (lastEmiMonth != null) 'last_emi_month': lastEmiMonth,
      if (closed != null) 'closed': closed,
      if (sortOrder != null) 'sort_order': sortOrder,
    });
  }

  LoansCompanion copyWith({
    Value<int>? id,
    Value<String>? name,
    Value<String>? lender,
    Value<String>? accountNumber,
    Value<String>? type,
    Value<int>? principal,
    Value<int>? outstanding,
    Value<int>? rateBps,
    Value<int>? tenureMonths,
    Value<int>? emi,
    Value<int>? startDate,
    Value<int?>? emiDay,
    Value<String?>? lastEmiMonth,
    Value<bool>? closed,
    Value<int>? sortOrder,
  }) {
    return LoansCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      lender: lender ?? this.lender,
      accountNumber: accountNumber ?? this.accountNumber,
      type: type ?? this.type,
      principal: principal ?? this.principal,
      outstanding: outstanding ?? this.outstanding,
      rateBps: rateBps ?? this.rateBps,
      tenureMonths: tenureMonths ?? this.tenureMonths,
      emi: emi ?? this.emi,
      startDate: startDate ?? this.startDate,
      emiDay: emiDay ?? this.emiDay,
      lastEmiMonth: lastEmiMonth ?? this.lastEmiMonth,
      closed: closed ?? this.closed,
      sortOrder: sortOrder ?? this.sortOrder,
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
    if (lender.present) {
      map['lender'] = Variable<String>(lender.value);
    }
    if (accountNumber.present) {
      map['account_number'] = Variable<String>(accountNumber.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(type.value);
    }
    if (principal.present) {
      map['principal'] = Variable<int>(principal.value);
    }
    if (outstanding.present) {
      map['outstanding'] = Variable<int>(outstanding.value);
    }
    if (rateBps.present) {
      map['rate_bps'] = Variable<int>(rateBps.value);
    }
    if (tenureMonths.present) {
      map['tenure_months'] = Variable<int>(tenureMonths.value);
    }
    if (emi.present) {
      map['emi'] = Variable<int>(emi.value);
    }
    if (startDate.present) {
      map['start_date'] = Variable<int>(startDate.value);
    }
    if (emiDay.present) {
      map['emi_day'] = Variable<int>(emiDay.value);
    }
    if (lastEmiMonth.present) {
      map['last_emi_month'] = Variable<String>(lastEmiMonth.value);
    }
    if (closed.present) {
      map['closed'] = Variable<bool>(closed.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LoansCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('lender: $lender, ')
          ..write('accountNumber: $accountNumber, ')
          ..write('type: $type, ')
          ..write('principal: $principal, ')
          ..write('outstanding: $outstanding, ')
          ..write('rateBps: $rateBps, ')
          ..write('tenureMonths: $tenureMonths, ')
          ..write('emi: $emi, ')
          ..write('startDate: $startDate, ')
          ..write('emiDay: $emiDay, ')
          ..write('lastEmiMonth: $lastEmiMonth, ')
          ..write('closed: $closed, ')
          ..write('sortOrder: $sortOrder')
          ..write(')'))
        .toString();
  }
}

class $EntriesTable extends Entries with TableInfo<$EntriesTable, Entry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $EntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'),
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _amountMeta = const VerificationMeta('amount');
  @override
  late final GeneratedColumn<int> amount = GeneratedColumn<int>(
    'amount',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fromTypeMeta = const VerificationMeta('fromType');
  @override
  late final GeneratedColumn<String> fromType = GeneratedColumn<String>(
    'from_type',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _fromIdMeta = const VerificationMeta('fromId');
  @override
  late final GeneratedColumn<int> fromId = GeneratedColumn<int>(
    'from_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _toTypeMeta = const VerificationMeta('toType');
  @override
  late final GeneratedColumn<String> toType = GeneratedColumn<String>(
    'to_type',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _toIdMeta = const VerificationMeta('toId');
  @override
  late final GeneratedColumn<int> toId = GeneratedColumn<int>(
    'to_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _categoryMeta = const VerificationMeta('category');
  @override
  late final GeneratedColumn<String> category = GeneratedColumn<String>(
    'category',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _merchantMeta = const VerificationMeta('merchant');
  @override
  late final GeneratedColumn<String> merchant = GeneratedColumn<String>(
    'merchant',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _atMeta = const VerificationMeta('at');
  @override
  late final GeneratedColumn<int> at = GeneratedColumn<int>(
    'at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _twinnedMeta = const VerificationMeta('twinned');
  @override
  late final GeneratedColumn<bool> twinned = GeneratedColumn<bool>(
    'twinned',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('CHECK ("twinned" IN (0, 1))'),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _seenViaMeta = const VerificationMeta('seenVia');
  @override
  late final GeneratedColumn<String> seenVia = GeneratedColumn<String>(
    'seen_via',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _refMeta = const VerificationMeta('ref');
  @override
  late final GeneratedColumn<String> ref = GeneratedColumn<String>(
    'ref',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _appMeta = const VerificationMeta('app');
  @override
  late final GeneratedColumn<String> app = GeneratedColumn<String>(
    'app',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _msgHashMeta = const VerificationMeta('msgHash');
  @override
  late final GeneratedColumn<String> msgHash = GeneratedColumn<String>(
    'msg_hash',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _interestMeta = const VerificationMeta('interest');
  @override
  late final GeneratedColumn<int> interest = GeneratedColumn<int>(
    'interest',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  @override
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
    'source',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('manual'),
  );
  static const VerificationMeta _appliedMeta = const VerificationMeta('applied');
  @override
  late final GeneratedColumn<bool> applied = GeneratedColumn<bool>(
    'applied',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('CHECK ("applied" IN (0, 1))'),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _needsReviewMeta = const VerificationMeta('needsReview');
  @override
  late final GeneratedColumn<bool> needsReview = GeneratedColumn<bool>(
    'needs_review',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('CHECK ("needs_review" IN (0, 1))'),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    kind,
    amount,
    fromType,
    fromId,
    toType,
    toId,
    category,
    merchant,
    note,
    at,
    twinned,
    seenVia,
    ref,
    app,
    msgHash,
    interest,
    source,
    applied,
    needsReview,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'entries';
  @override
  VerificationContext validateIntegrity(Insertable<Entry> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('kind')) {
      context.handle(_kindMeta, kind.isAcceptableOrUnknown(data['kind']!, _kindMeta));
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('amount')) {
      context.handle(_amountMeta, amount.isAcceptableOrUnknown(data['amount']!, _amountMeta));
    } else if (isInserting) {
      context.missing(_amountMeta);
    }
    if (data.containsKey('from_type')) {
      context.handle(
        _fromTypeMeta,
        fromType.isAcceptableOrUnknown(data['from_type']!, _fromTypeMeta),
      );
    }
    if (data.containsKey('from_id')) {
      context.handle(_fromIdMeta, fromId.isAcceptableOrUnknown(data['from_id']!, _fromIdMeta));
    }
    if (data.containsKey('to_type')) {
      context.handle(_toTypeMeta, toType.isAcceptableOrUnknown(data['to_type']!, _toTypeMeta));
    }
    if (data.containsKey('to_id')) {
      context.handle(_toIdMeta, toId.isAcceptableOrUnknown(data['to_id']!, _toIdMeta));
    }
    if (data.containsKey('category')) {
      context.handle(
        _categoryMeta,
        category.isAcceptableOrUnknown(data['category']!, _categoryMeta),
      );
    } else if (isInserting) {
      context.missing(_categoryMeta);
    }
    if (data.containsKey('merchant')) {
      context.handle(
        _merchantMeta,
        merchant.isAcceptableOrUnknown(data['merchant']!, _merchantMeta),
      );
    }
    if (data.containsKey('note')) {
      context.handle(_noteMeta, note.isAcceptableOrUnknown(data['note']!, _noteMeta));
    }
    if (data.containsKey('at')) {
      context.handle(_atMeta, at.isAcceptableOrUnknown(data['at']!, _atMeta));
    } else if (isInserting) {
      context.missing(_atMeta);
    }
    if (data.containsKey('twinned')) {
      context.handle(_twinnedMeta, twinned.isAcceptableOrUnknown(data['twinned']!, _twinnedMeta));
    }
    if (data.containsKey('seen_via')) {
      context.handle(_seenViaMeta, seenVia.isAcceptableOrUnknown(data['seen_via']!, _seenViaMeta));
    }
    if (data.containsKey('ref')) {
      context.handle(_refMeta, ref.isAcceptableOrUnknown(data['ref']!, _refMeta));
    }
    if (data.containsKey('app')) {
      context.handle(_appMeta, app.isAcceptableOrUnknown(data['app']!, _appMeta));
    }
    if (data.containsKey('msg_hash')) {
      context.handle(_msgHashMeta, msgHash.isAcceptableOrUnknown(data['msg_hash']!, _msgHashMeta));
    }
    if (data.containsKey('interest')) {
      context.handle(
        _interestMeta,
        interest.isAcceptableOrUnknown(data['interest']!, _interestMeta),
      );
    }
    if (data.containsKey('source')) {
      context.handle(_sourceMeta, source.isAcceptableOrUnknown(data['source']!, _sourceMeta));
    }
    if (data.containsKey('applied')) {
      context.handle(_appliedMeta, applied.isAcceptableOrUnknown(data['applied']!, _appliedMeta));
    }
    if (data.containsKey('needs_review')) {
      context.handle(
        _needsReviewMeta,
        needsReview.isAcceptableOrUnknown(data['needs_review']!, _needsReviewMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Entry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Entry(
      id: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      kind: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}kind'])!,
      amount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}amount'],
      )!,
      fromType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}from_type'],
      ),
      fromId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}from_id'],
      ),
      toType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}to_type'],
      ),
      toId: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}to_id']),
      category: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category'],
      )!,
      merchant: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}merchant'],
      ),
      note: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}note']),
      at: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}at'])!,
      twinned: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}twinned'],
      )!,
      seenVia: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}seen_via'],
      )!,
      ref: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}ref']),
      app: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}app']),
      msgHash: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}msg_hash'],
      ),
      interest: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}interest'],
      ),
      source: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source'],
      )!,
      applied: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}applied'],
      )!,
      needsReview: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}needs_review'],
      )!,
    );
  }

  @override
  $EntriesTable createAlias(String alias) {
    return $EntriesTable(attachedDatabase, alias);
  }
}

class Entry extends DataClass implements Insertable<Entry> {
  final int id;

  /// spend · income · cardBill · transfer · invest
  final String kind;
  final int amount;

  /// bank · card · fund · stock (null = outside the app, e.g. salary payer).
  final String? fromType;
  final int? fromId;
  final String? toType;
  final int? toId;
  final String category;
  final String? merchant;
  final String? note;
  final int at;

  /// The same payment was also seen from the other source (SMS vs app
  /// notification) and was not counted twice.
  final bool twinned;

  /// Other sources this payment was also seen from, comma-separated
  /// (e.g. "notif,wa"), so a third copy is recognised too.
  final String seenVia;

  /// UPI / bank reference number from the SMS or notification. The same
  /// reference twice is always the same payment.
  final String? ref;

  /// The app this was spent in (`lib/data/apps.dart` id), decided when the
  /// message was read from its full text, or set by you. `-` = not an app.
  final String? app;

  /// Hash of the SMS this came from, to find it again on a re-scan.
  final String? msgHash;

  /// For a loan EMI: the interest part (only the rest reduces the loan).
  final int? interest;

  /// manual · sms · notif (payment apps) · app (shopping/food/travel apps) ·
  /// wa (WhatsApp) · sip
  final String source;

  /// Balances were changed by this entry (and are restored on delete).
  final bool applied;

  /// Captured from SMS but no account matched yet.
  final bool needsReview;
  const Entry({
    required this.id,
    required this.kind,
    required this.amount,
    this.fromType,
    this.fromId,
    this.toType,
    this.toId,
    required this.category,
    this.merchant,
    this.note,
    required this.at,
    required this.twinned,
    required this.seenVia,
    this.ref,
    this.app,
    this.msgHash,
    this.interest,
    required this.source,
    required this.applied,
    required this.needsReview,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['kind'] = Variable<String>(kind);
    map['amount'] = Variable<int>(amount);
    if (!nullToAbsent || fromType != null) {
      map['from_type'] = Variable<String>(fromType);
    }
    if (!nullToAbsent || fromId != null) {
      map['from_id'] = Variable<int>(fromId);
    }
    if (!nullToAbsent || toType != null) {
      map['to_type'] = Variable<String>(toType);
    }
    if (!nullToAbsent || toId != null) {
      map['to_id'] = Variable<int>(toId);
    }
    map['category'] = Variable<String>(category);
    if (!nullToAbsent || merchant != null) {
      map['merchant'] = Variable<String>(merchant);
    }
    if (!nullToAbsent || note != null) {
      map['note'] = Variable<String>(note);
    }
    map['at'] = Variable<int>(at);
    map['twinned'] = Variable<bool>(twinned);
    map['seen_via'] = Variable<String>(seenVia);
    if (!nullToAbsent || ref != null) {
      map['ref'] = Variable<String>(ref);
    }
    if (!nullToAbsent || app != null) {
      map['app'] = Variable<String>(app);
    }
    if (!nullToAbsent || msgHash != null) {
      map['msg_hash'] = Variable<String>(msgHash);
    }
    if (!nullToAbsent || interest != null) {
      map['interest'] = Variable<int>(interest);
    }
    map['source'] = Variable<String>(source);
    map['applied'] = Variable<bool>(applied);
    map['needs_review'] = Variable<bool>(needsReview);
    return map;
  }

  EntriesCompanion toCompanion(bool nullToAbsent) {
    return EntriesCompanion(
      id: Value(id),
      kind: Value(kind),
      amount: Value(amount),
      fromType: fromType == null && nullToAbsent ? const Value.absent() : Value(fromType),
      fromId: fromId == null && nullToAbsent ? const Value.absent() : Value(fromId),
      toType: toType == null && nullToAbsent ? const Value.absent() : Value(toType),
      toId: toId == null && nullToAbsent ? const Value.absent() : Value(toId),
      category: Value(category),
      merchant: merchant == null && nullToAbsent ? const Value.absent() : Value(merchant),
      note: note == null && nullToAbsent ? const Value.absent() : Value(note),
      at: Value(at),
      twinned: Value(twinned),
      seenVia: Value(seenVia),
      ref: ref == null && nullToAbsent ? const Value.absent() : Value(ref),
      app: app == null && nullToAbsent ? const Value.absent() : Value(app),
      msgHash: msgHash == null && nullToAbsent ? const Value.absent() : Value(msgHash),
      interest: interest == null && nullToAbsent ? const Value.absent() : Value(interest),
      source: Value(source),
      applied: Value(applied),
      needsReview: Value(needsReview),
    );
  }

  factory Entry.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Entry(
      id: serializer.fromJson<int>(json['id']),
      kind: serializer.fromJson<String>(json['kind']),
      amount: serializer.fromJson<int>(json['amount']),
      fromType: serializer.fromJson<String?>(json['fromType']),
      fromId: serializer.fromJson<int?>(json['fromId']),
      toType: serializer.fromJson<String?>(json['toType']),
      toId: serializer.fromJson<int?>(json['toId']),
      category: serializer.fromJson<String>(json['category']),
      merchant: serializer.fromJson<String?>(json['merchant']),
      note: serializer.fromJson<String?>(json['note']),
      at: serializer.fromJson<int>(json['at']),
      twinned: serializer.fromJson<bool>(json['twinned']),
      seenVia: serializer.fromJson<String>(json['seenVia']),
      ref: serializer.fromJson<String?>(json['ref']),
      app: serializer.fromJson<String?>(json['app']),
      msgHash: serializer.fromJson<String?>(json['msgHash']),
      interest: serializer.fromJson<int?>(json['interest']),
      source: serializer.fromJson<String>(json['source']),
      applied: serializer.fromJson<bool>(json['applied']),
      needsReview: serializer.fromJson<bool>(json['needsReview']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'kind': serializer.toJson<String>(kind),
      'amount': serializer.toJson<int>(amount),
      'fromType': serializer.toJson<String?>(fromType),
      'fromId': serializer.toJson<int?>(fromId),
      'toType': serializer.toJson<String?>(toType),
      'toId': serializer.toJson<int?>(toId),
      'category': serializer.toJson<String>(category),
      'merchant': serializer.toJson<String?>(merchant),
      'note': serializer.toJson<String?>(note),
      'at': serializer.toJson<int>(at),
      'twinned': serializer.toJson<bool>(twinned),
      'seenVia': serializer.toJson<String>(seenVia),
      'ref': serializer.toJson<String?>(ref),
      'app': serializer.toJson<String?>(app),
      'msgHash': serializer.toJson<String?>(msgHash),
      'interest': serializer.toJson<int?>(interest),
      'source': serializer.toJson<String>(source),
      'applied': serializer.toJson<bool>(applied),
      'needsReview': serializer.toJson<bool>(needsReview),
    };
  }

  Entry copyWith({
    int? id,
    String? kind,
    int? amount,
    Value<String?> fromType = const Value.absent(),
    Value<int?> fromId = const Value.absent(),
    Value<String?> toType = const Value.absent(),
    Value<int?> toId = const Value.absent(),
    String? category,
    Value<String?> merchant = const Value.absent(),
    Value<String?> note = const Value.absent(),
    int? at,
    bool? twinned,
    String? seenVia,
    Value<String?> ref = const Value.absent(),
    Value<String?> app = const Value.absent(),
    Value<String?> msgHash = const Value.absent(),
    Value<int?> interest = const Value.absent(),
    String? source,
    bool? applied,
    bool? needsReview,
  }) => Entry(
    id: id ?? this.id,
    kind: kind ?? this.kind,
    amount: amount ?? this.amount,
    fromType: fromType.present ? fromType.value : this.fromType,
    fromId: fromId.present ? fromId.value : this.fromId,
    toType: toType.present ? toType.value : this.toType,
    toId: toId.present ? toId.value : this.toId,
    category: category ?? this.category,
    merchant: merchant.present ? merchant.value : this.merchant,
    note: note.present ? note.value : this.note,
    at: at ?? this.at,
    twinned: twinned ?? this.twinned,
    seenVia: seenVia ?? this.seenVia,
    ref: ref.present ? ref.value : this.ref,
    app: app.present ? app.value : this.app,
    msgHash: msgHash.present ? msgHash.value : this.msgHash,
    interest: interest.present ? interest.value : this.interest,
    source: source ?? this.source,
    applied: applied ?? this.applied,
    needsReview: needsReview ?? this.needsReview,
  );
  Entry copyWithCompanion(EntriesCompanion data) {
    return Entry(
      id: data.id.present ? data.id.value : this.id,
      kind: data.kind.present ? data.kind.value : this.kind,
      amount: data.amount.present ? data.amount.value : this.amount,
      fromType: data.fromType.present ? data.fromType.value : this.fromType,
      fromId: data.fromId.present ? data.fromId.value : this.fromId,
      toType: data.toType.present ? data.toType.value : this.toType,
      toId: data.toId.present ? data.toId.value : this.toId,
      category: data.category.present ? data.category.value : this.category,
      merchant: data.merchant.present ? data.merchant.value : this.merchant,
      note: data.note.present ? data.note.value : this.note,
      at: data.at.present ? data.at.value : this.at,
      twinned: data.twinned.present ? data.twinned.value : this.twinned,
      seenVia: data.seenVia.present ? data.seenVia.value : this.seenVia,
      ref: data.ref.present ? data.ref.value : this.ref,
      app: data.app.present ? data.app.value : this.app,
      msgHash: data.msgHash.present ? data.msgHash.value : this.msgHash,
      interest: data.interest.present ? data.interest.value : this.interest,
      source: data.source.present ? data.source.value : this.source,
      applied: data.applied.present ? data.applied.value : this.applied,
      needsReview: data.needsReview.present ? data.needsReview.value : this.needsReview,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Entry(')
          ..write('id: $id, ')
          ..write('kind: $kind, ')
          ..write('amount: $amount, ')
          ..write('fromType: $fromType, ')
          ..write('fromId: $fromId, ')
          ..write('toType: $toType, ')
          ..write('toId: $toId, ')
          ..write('category: $category, ')
          ..write('merchant: $merchant, ')
          ..write('note: $note, ')
          ..write('at: $at, ')
          ..write('twinned: $twinned, ')
          ..write('seenVia: $seenVia, ')
          ..write('ref: $ref, ')
          ..write('app: $app, ')
          ..write('msgHash: $msgHash, ')
          ..write('interest: $interest, ')
          ..write('source: $source, ')
          ..write('applied: $applied, ')
          ..write('needsReview: $needsReview')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    kind,
    amount,
    fromType,
    fromId,
    toType,
    toId,
    category,
    merchant,
    note,
    at,
    twinned,
    seenVia,
    ref,
    app,
    msgHash,
    interest,
    source,
    applied,
    needsReview,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Entry &&
          other.id == this.id &&
          other.kind == this.kind &&
          other.amount == this.amount &&
          other.fromType == this.fromType &&
          other.fromId == this.fromId &&
          other.toType == this.toType &&
          other.toId == this.toId &&
          other.category == this.category &&
          other.merchant == this.merchant &&
          other.note == this.note &&
          other.at == this.at &&
          other.twinned == this.twinned &&
          other.seenVia == this.seenVia &&
          other.ref == this.ref &&
          other.app == this.app &&
          other.msgHash == this.msgHash &&
          other.interest == this.interest &&
          other.source == this.source &&
          other.applied == this.applied &&
          other.needsReview == this.needsReview);
}

class EntriesCompanion extends UpdateCompanion<Entry> {
  final Value<int> id;
  final Value<String> kind;
  final Value<int> amount;
  final Value<String?> fromType;
  final Value<int?> fromId;
  final Value<String?> toType;
  final Value<int?> toId;
  final Value<String> category;
  final Value<String?> merchant;
  final Value<String?> note;
  final Value<int> at;
  final Value<bool> twinned;
  final Value<String> seenVia;
  final Value<String?> ref;
  final Value<String?> app;
  final Value<String?> msgHash;
  final Value<int?> interest;
  final Value<String> source;
  final Value<bool> applied;
  final Value<bool> needsReview;
  const EntriesCompanion({
    this.id = const Value.absent(),
    this.kind = const Value.absent(),
    this.amount = const Value.absent(),
    this.fromType = const Value.absent(),
    this.fromId = const Value.absent(),
    this.toType = const Value.absent(),
    this.toId = const Value.absent(),
    this.category = const Value.absent(),
    this.merchant = const Value.absent(),
    this.note = const Value.absent(),
    this.at = const Value.absent(),
    this.twinned = const Value.absent(),
    this.seenVia = const Value.absent(),
    this.ref = const Value.absent(),
    this.app = const Value.absent(),
    this.msgHash = const Value.absent(),
    this.interest = const Value.absent(),
    this.source = const Value.absent(),
    this.applied = const Value.absent(),
    this.needsReview = const Value.absent(),
  });
  EntriesCompanion.insert({
    this.id = const Value.absent(),
    required String kind,
    required int amount,
    this.fromType = const Value.absent(),
    this.fromId = const Value.absent(),
    this.toType = const Value.absent(),
    this.toId = const Value.absent(),
    required String category,
    this.merchant = const Value.absent(),
    this.note = const Value.absent(),
    required int at,
    this.twinned = const Value.absent(),
    this.seenVia = const Value.absent(),
    this.ref = const Value.absent(),
    this.app = const Value.absent(),
    this.msgHash = const Value.absent(),
    this.interest = const Value.absent(),
    this.source = const Value.absent(),
    this.applied = const Value.absent(),
    this.needsReview = const Value.absent(),
  }) : kind = Value(kind),
       amount = Value(amount),
       category = Value(category),
       at = Value(at);
  static Insertable<Entry> custom({
    Expression<int>? id,
    Expression<String>? kind,
    Expression<int>? amount,
    Expression<String>? fromType,
    Expression<int>? fromId,
    Expression<String>? toType,
    Expression<int>? toId,
    Expression<String>? category,
    Expression<String>? merchant,
    Expression<String>? note,
    Expression<int>? at,
    Expression<bool>? twinned,
    Expression<String>? seenVia,
    Expression<String>? ref,
    Expression<String>? app,
    Expression<String>? msgHash,
    Expression<int>? interest,
    Expression<String>? source,
    Expression<bool>? applied,
    Expression<bool>? needsReview,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (kind != null) 'kind': kind,
      if (amount != null) 'amount': amount,
      if (fromType != null) 'from_type': fromType,
      if (fromId != null) 'from_id': fromId,
      if (toType != null) 'to_type': toType,
      if (toId != null) 'to_id': toId,
      if (category != null) 'category': category,
      if (merchant != null) 'merchant': merchant,
      if (note != null) 'note': note,
      if (at != null) 'at': at,
      if (twinned != null) 'twinned': twinned,
      if (seenVia != null) 'seen_via': seenVia,
      if (ref != null) 'ref': ref,
      if (app != null) 'app': app,
      if (msgHash != null) 'msg_hash': msgHash,
      if (interest != null) 'interest': interest,
      if (source != null) 'source': source,
      if (applied != null) 'applied': applied,
      if (needsReview != null) 'needs_review': needsReview,
    });
  }

  EntriesCompanion copyWith({
    Value<int>? id,
    Value<String>? kind,
    Value<int>? amount,
    Value<String?>? fromType,
    Value<int?>? fromId,
    Value<String?>? toType,
    Value<int?>? toId,
    Value<String>? category,
    Value<String?>? merchant,
    Value<String?>? note,
    Value<int>? at,
    Value<bool>? twinned,
    Value<String>? seenVia,
    Value<String?>? ref,
    Value<String?>? app,
    Value<String?>? msgHash,
    Value<int?>? interest,
    Value<String>? source,
    Value<bool>? applied,
    Value<bool>? needsReview,
  }) {
    return EntriesCompanion(
      id: id ?? this.id,
      kind: kind ?? this.kind,
      amount: amount ?? this.amount,
      fromType: fromType ?? this.fromType,
      fromId: fromId ?? this.fromId,
      toType: toType ?? this.toType,
      toId: toId ?? this.toId,
      category: category ?? this.category,
      merchant: merchant ?? this.merchant,
      note: note ?? this.note,
      at: at ?? this.at,
      twinned: twinned ?? this.twinned,
      seenVia: seenVia ?? this.seenVia,
      ref: ref ?? this.ref,
      app: app ?? this.app,
      msgHash: msgHash ?? this.msgHash,
      interest: interest ?? this.interest,
      source: source ?? this.source,
      applied: applied ?? this.applied,
      needsReview: needsReview ?? this.needsReview,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (amount.present) {
      map['amount'] = Variable<int>(amount.value);
    }
    if (fromType.present) {
      map['from_type'] = Variable<String>(fromType.value);
    }
    if (fromId.present) {
      map['from_id'] = Variable<int>(fromId.value);
    }
    if (toType.present) {
      map['to_type'] = Variable<String>(toType.value);
    }
    if (toId.present) {
      map['to_id'] = Variable<int>(toId.value);
    }
    if (category.present) {
      map['category'] = Variable<String>(category.value);
    }
    if (merchant.present) {
      map['merchant'] = Variable<String>(merchant.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (at.present) {
      map['at'] = Variable<int>(at.value);
    }
    if (twinned.present) {
      map['twinned'] = Variable<bool>(twinned.value);
    }
    if (seenVia.present) {
      map['seen_via'] = Variable<String>(seenVia.value);
    }
    if (ref.present) {
      map['ref'] = Variable<String>(ref.value);
    }
    if (app.present) {
      map['app'] = Variable<String>(app.value);
    }
    if (msgHash.present) {
      map['msg_hash'] = Variable<String>(msgHash.value);
    }
    if (interest.present) {
      map['interest'] = Variable<int>(interest.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    if (applied.present) {
      map['applied'] = Variable<bool>(applied.value);
    }
    if (needsReview.present) {
      map['needs_review'] = Variable<bool>(needsReview.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('EntriesCompanion(')
          ..write('id: $id, ')
          ..write('kind: $kind, ')
          ..write('amount: $amount, ')
          ..write('fromType: $fromType, ')
          ..write('fromId: $fromId, ')
          ..write('toType: $toType, ')
          ..write('toId: $toId, ')
          ..write('category: $category, ')
          ..write('merchant: $merchant, ')
          ..write('note: $note, ')
          ..write('at: $at, ')
          ..write('twinned: $twinned, ')
          ..write('seenVia: $seenVia, ')
          ..write('ref: $ref, ')
          ..write('app: $app, ')
          ..write('msgHash: $msgHash, ')
          ..write('interest: $interest, ')
          ..write('source: $source, ')
          ..write('applied: $applied, ')
          ..write('needsReview: $needsReview')
          ..write(')'))
        .toString();
  }
}

class $SeenSmsTable extends SeenSms with TableInfo<$SeenSmsTable, SeenSm> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SeenSmsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _hashMeta = const VerificationMeta('hash');
  @override
  late final GeneratedColumn<String> hash = GeneratedColumn<String>(
    'hash',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _atMeta = const VerificationMeta('at');
  @override
  late final GeneratedColumn<int> at = GeneratedColumn<int>(
    'at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [hash, at];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'seen_sms';
  @override
  VerificationContext validateIntegrity(Insertable<SeenSm> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('hash')) {
      context.handle(_hashMeta, hash.isAcceptableOrUnknown(data['hash']!, _hashMeta));
    } else if (isInserting) {
      context.missing(_hashMeta);
    }
    if (data.containsKey('at')) {
      context.handle(_atMeta, at.isAcceptableOrUnknown(data['at']!, _atMeta));
    } else if (isInserting) {
      context.missing(_atMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {hash};
  @override
  SeenSm map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SeenSm(
      hash: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}hash'])!,
      at: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}at'])!,
    );
  }

  @override
  $SeenSmsTable createAlias(String alias) {
    return $SeenSmsTable(attachedDatabase, alias);
  }
}

class SeenSm extends DataClass implements Insertable<SeenSm> {
  final String hash;
  final int at;
  const SeenSm({required this.hash, required this.at});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['hash'] = Variable<String>(hash);
    map['at'] = Variable<int>(at);
    return map;
  }

  SeenSmsCompanion toCompanion(bool nullToAbsent) {
    return SeenSmsCompanion(hash: Value(hash), at: Value(at));
  }

  factory SeenSm.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SeenSm(
      hash: serializer.fromJson<String>(json['hash']),
      at: serializer.fromJson<int>(json['at']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'hash': serializer.toJson<String>(hash),
      'at': serializer.toJson<int>(at),
    };
  }

  SeenSm copyWith({String? hash, int? at}) => SeenSm(hash: hash ?? this.hash, at: at ?? this.at);
  SeenSm copyWithCompanion(SeenSmsCompanion data) {
    return SeenSm(
      hash: data.hash.present ? data.hash.value : this.hash,
      at: data.at.present ? data.at.value : this.at,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SeenSm(')
          ..write('hash: $hash, ')
          ..write('at: $at')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(hash, at);
  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is SeenSm && other.hash == this.hash && other.at == this.at);
}

class SeenSmsCompanion extends UpdateCompanion<SeenSm> {
  final Value<String> hash;
  final Value<int> at;
  final Value<int> rowid;
  const SeenSmsCompanion({
    this.hash = const Value.absent(),
    this.at = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SeenSmsCompanion.insert({
    required String hash,
    required int at,
    this.rowid = const Value.absent(),
  }) : hash = Value(hash),
       at = Value(at);
  static Insertable<SeenSm> custom({
    Expression<String>? hash,
    Expression<int>? at,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (hash != null) 'hash': hash,
      if (at != null) 'at': at,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SeenSmsCompanion copyWith({Value<String>? hash, Value<int>? at, Value<int>? rowid}) {
    return SeenSmsCompanion(hash: hash ?? this.hash, at: at ?? this.at, rowid: rowid ?? this.rowid);
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (hash.present) {
      map['hash'] = Variable<String>(hash.value);
    }
    if (at.present) {
      map['at'] = Variable<int>(at.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SeenSmsCompanion(')
          ..write('hash: $hash, ')
          ..write('at: $at, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PrefsTable extends Prefs with TableInfo<$PrefsTable, Pref> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PrefsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'prefs';
  @override
  VerificationContext validateIntegrity(Insertable<Pref> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(_keyMeta, key.isAcceptableOrUnknown(data['key']!, _keyMeta));
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value')) {
      context.handle(_valueMeta, value.isAcceptableOrUnknown(data['value']!, _valueMeta));
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  Pref map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Pref(
      key: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}key'])!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
    );
  }

  @override
  $PrefsTable createAlias(String alias) {
    return $PrefsTable(attachedDatabase, alias);
  }
}

class Pref extends DataClass implements Insertable<Pref> {
  final String key;
  final String value;
  const Pref({required this.key, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    return map;
  }

  PrefsCompanion toCompanion(bool nullToAbsent) {
    return PrefsCompanion(key: Value(key), value: Value(value));
  }

  factory Pref.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Pref(
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'value': serializer.toJson<String>(value),
    };
  }

  Pref copyWith({String? key, String? value}) =>
      Pref(key: key ?? this.key, value: value ?? this.value);
  Pref copyWithCompanion(PrefsCompanion data) {
    return Pref(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Pref(')
          ..write('key: $key, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Pref && other.key == this.key && other.value == this.value);
}

class PrefsCompanion extends UpdateCompanion<Pref> {
  final Value<String> key;
  final Value<String> value;
  final Value<int> rowid;
  const PrefsCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PrefsCompanion.insert({
    required String key,
    required String value,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       value = Value(value);
  static Insertable<Pref> custom({
    Expression<String>? key,
    Expression<String>? value,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PrefsCompanion copyWith({Value<String>? key, Value<String>? value, Value<int>? rowid}) {
    return PrefsCompanion(
      key: key ?? this.key,
      value: value ?? this.value,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PrefsCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PeopleTable extends People with TableInfo<$PeopleTable, Person> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PeopleTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'),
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
  static const VerificationMeta _phoneMeta = const VerificationMeta('phone');
  @override
  late final GeneratedColumn<String> phone = GeneratedColumn<String>(
    'phone',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isMeMeta = const VerificationMeta('isMe');
  @override
  late final GeneratedColumn<bool> isMe = GeneratedColumn<bool>(
    'is_me',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('CHECK ("is_me" IN (0, 1))'),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _archivedMeta = const VerificationMeta('archived');
  @override
  late final GeneratedColumn<bool> archived = GeneratedColumn<bool>(
    'archived',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('CHECK ("archived" IN (0, 1))'),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [id, name, phone, note, isMe, archived];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'people';
  @override
  VerificationContext validateIntegrity(Insertable<Person> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('name')) {
      context.handle(_nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('phone')) {
      context.handle(_phoneMeta, phone.isAcceptableOrUnknown(data['phone']!, _phoneMeta));
    }
    if (data.containsKey('note')) {
      context.handle(_noteMeta, note.isAcceptableOrUnknown(data['note']!, _noteMeta));
    }
    if (data.containsKey('is_me')) {
      context.handle(_isMeMeta, isMe.isAcceptableOrUnknown(data['is_me']!, _isMeMeta));
    }
    if (data.containsKey('archived')) {
      context.handle(
        _archivedMeta,
        archived.isAcceptableOrUnknown(data['archived']!, _archivedMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Person map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Person(
      id: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      name: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      phone: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}phone'],
      )!,
      note: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}note']),
      isMe: attachedDatabase.typeMapping.read(DriftSqlType.bool, data['${effectivePrefix}is_me'])!,
      archived: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}archived'],
      )!,
    );
  }

  @override
  $PeopleTable createAlias(String alias) {
    return $PeopleTable(attachedDatabase, alias);
  }
}

class Person extends DataClass implements Insertable<Person> {
  final int id;
  final String name;
  final String phone;
  final String? note;
  final bool isMe;
  final bool archived;
  const Person({
    required this.id,
    required this.name,
    required this.phone,
    this.note,
    required this.isMe,
    required this.archived,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['name'] = Variable<String>(name);
    map['phone'] = Variable<String>(phone);
    if (!nullToAbsent || note != null) {
      map['note'] = Variable<String>(note);
    }
    map['is_me'] = Variable<bool>(isMe);
    map['archived'] = Variable<bool>(archived);
    return map;
  }

  PeopleCompanion toCompanion(bool nullToAbsent) {
    return PeopleCompanion(
      id: Value(id),
      name: Value(name),
      phone: Value(phone),
      note: note == null && nullToAbsent ? const Value.absent() : Value(note),
      isMe: Value(isMe),
      archived: Value(archived),
    );
  }

  factory Person.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Person(
      id: serializer.fromJson<int>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      phone: serializer.fromJson<String>(json['phone']),
      note: serializer.fromJson<String?>(json['note']),
      isMe: serializer.fromJson<bool>(json['isMe']),
      archived: serializer.fromJson<bool>(json['archived']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'name': serializer.toJson<String>(name),
      'phone': serializer.toJson<String>(phone),
      'note': serializer.toJson<String?>(note),
      'isMe': serializer.toJson<bool>(isMe),
      'archived': serializer.toJson<bool>(archived),
    };
  }

  Person copyWith({
    int? id,
    String? name,
    String? phone,
    Value<String?> note = const Value.absent(),
    bool? isMe,
    bool? archived,
  }) => Person(
    id: id ?? this.id,
    name: name ?? this.name,
    phone: phone ?? this.phone,
    note: note.present ? note.value : this.note,
    isMe: isMe ?? this.isMe,
    archived: archived ?? this.archived,
  );
  Person copyWithCompanion(PeopleCompanion data) {
    return Person(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      phone: data.phone.present ? data.phone.value : this.phone,
      note: data.note.present ? data.note.value : this.note,
      isMe: data.isMe.present ? data.isMe.value : this.isMe,
      archived: data.archived.present ? data.archived.value : this.archived,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Person(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('phone: $phone, ')
          ..write('note: $note, ')
          ..write('isMe: $isMe, ')
          ..write('archived: $archived')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, phone, note, isMe, archived);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Person &&
          other.id == this.id &&
          other.name == this.name &&
          other.phone == this.phone &&
          other.note == this.note &&
          other.isMe == this.isMe &&
          other.archived == this.archived);
}

class PeopleCompanion extends UpdateCompanion<Person> {
  final Value<int> id;
  final Value<String> name;
  final Value<String> phone;
  final Value<String?> note;
  final Value<bool> isMe;
  final Value<bool> archived;
  const PeopleCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.phone = const Value.absent(),
    this.note = const Value.absent(),
    this.isMe = const Value.absent(),
    this.archived = const Value.absent(),
  });
  PeopleCompanion.insert({
    this.id = const Value.absent(),
    required String name,
    this.phone = const Value.absent(),
    this.note = const Value.absent(),
    this.isMe = const Value.absent(),
    this.archived = const Value.absent(),
  }) : name = Value(name);
  static Insertable<Person> custom({
    Expression<int>? id,
    Expression<String>? name,
    Expression<String>? phone,
    Expression<String>? note,
    Expression<bool>? isMe,
    Expression<bool>? archived,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (phone != null) 'phone': phone,
      if (note != null) 'note': note,
      if (isMe != null) 'is_me': isMe,
      if (archived != null) 'archived': archived,
    });
  }

  PeopleCompanion copyWith({
    Value<int>? id,
    Value<String>? name,
    Value<String>? phone,
    Value<String?>? note,
    Value<bool>? isMe,
    Value<bool>? archived,
  }) {
    return PeopleCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      note: note ?? this.note,
      isMe: isMe ?? this.isMe,
      archived: archived ?? this.archived,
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
    if (phone.present) {
      map['phone'] = Variable<String>(phone.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (isMe.present) {
      map['is_me'] = Variable<bool>(isMe.value);
    }
    if (archived.present) {
      map['archived'] = Variable<bool>(archived.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PeopleCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('phone: $phone, ')
          ..write('note: $note, ')
          ..write('isMe: $isMe, ')
          ..write('archived: $archived')
          ..write(')'))
        .toString();
  }
}

class $SplitGroupsTable extends SplitGroups with TableInfo<$SplitGroupsTable, SplitGroup> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SplitGroupsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'),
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
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('other'),
  );
  static const VerificationMeta _simplifyMeta = const VerificationMeta('simplify');
  @override
  late final GeneratedColumn<bool> simplify = GeneratedColumn<bool>(
    'simplify',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('CHECK ("simplify" IN (0, 1))'),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _archivedMeta = const VerificationMeta('archived');
  @override
  late final GeneratedColumn<bool> archived = GeneratedColumn<bool>(
    'archived',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('CHECK ("archived" IN (0, 1))'),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, name, kind, simplify, archived, createdAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'split_groups';
  @override
  VerificationContext validateIntegrity(
    Insertable<SplitGroup> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('name')) {
      context.handle(_nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(_kindMeta, kind.isAcceptableOrUnknown(data['kind']!, _kindMeta));
    }
    if (data.containsKey('simplify')) {
      context.handle(
        _simplifyMeta,
        simplify.isAcceptableOrUnknown(data['simplify']!, _simplifyMeta),
      );
    }
    if (data.containsKey('archived')) {
      context.handle(
        _archivedMeta,
        archived.isAcceptableOrUnknown(data['archived']!, _archivedMeta),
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
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SplitGroup map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SplitGroup(
      id: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      name: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      kind: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}kind'])!,
      simplify: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}simplify'],
      )!,
      archived: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}archived'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $SplitGroupsTable createAlias(String alias) {
    return $SplitGroupsTable(attachedDatabase, alias);
  }
}

class SplitGroup extends DataClass implements Insertable<SplitGroup> {
  final int id;
  final String name;

  /// trip · home · couple · friends · work · other
  final String kind;

  /// Suggest the fewest payments to settle the group.
  final bool simplify;
  final bool archived;
  final int createdAt;
  const SplitGroup({
    required this.id,
    required this.name,
    required this.kind,
    required this.simplify,
    required this.archived,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['name'] = Variable<String>(name);
    map['kind'] = Variable<String>(kind);
    map['simplify'] = Variable<bool>(simplify);
    map['archived'] = Variable<bool>(archived);
    map['created_at'] = Variable<int>(createdAt);
    return map;
  }

  SplitGroupsCompanion toCompanion(bool nullToAbsent) {
    return SplitGroupsCompanion(
      id: Value(id),
      name: Value(name),
      kind: Value(kind),
      simplify: Value(simplify),
      archived: Value(archived),
      createdAt: Value(createdAt),
    );
  }

  factory SplitGroup.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SplitGroup(
      id: serializer.fromJson<int>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      kind: serializer.fromJson<String>(json['kind']),
      simplify: serializer.fromJson<bool>(json['simplify']),
      archived: serializer.fromJson<bool>(json['archived']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'name': serializer.toJson<String>(name),
      'kind': serializer.toJson<String>(kind),
      'simplify': serializer.toJson<bool>(simplify),
      'archived': serializer.toJson<bool>(archived),
      'createdAt': serializer.toJson<int>(createdAt),
    };
  }

  SplitGroup copyWith({
    int? id,
    String? name,
    String? kind,
    bool? simplify,
    bool? archived,
    int? createdAt,
  }) => SplitGroup(
    id: id ?? this.id,
    name: name ?? this.name,
    kind: kind ?? this.kind,
    simplify: simplify ?? this.simplify,
    archived: archived ?? this.archived,
    createdAt: createdAt ?? this.createdAt,
  );
  SplitGroup copyWithCompanion(SplitGroupsCompanion data) {
    return SplitGroup(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      kind: data.kind.present ? data.kind.value : this.kind,
      simplify: data.simplify.present ? data.simplify.value : this.simplify,
      archived: data.archived.present ? data.archived.value : this.archived,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SplitGroup(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('kind: $kind, ')
          ..write('simplify: $simplify, ')
          ..write('archived: $archived, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, kind, simplify, archived, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SplitGroup &&
          other.id == this.id &&
          other.name == this.name &&
          other.kind == this.kind &&
          other.simplify == this.simplify &&
          other.archived == this.archived &&
          other.createdAt == this.createdAt);
}

class SplitGroupsCompanion extends UpdateCompanion<SplitGroup> {
  final Value<int> id;
  final Value<String> name;
  final Value<String> kind;
  final Value<bool> simplify;
  final Value<bool> archived;
  final Value<int> createdAt;
  const SplitGroupsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.kind = const Value.absent(),
    this.simplify = const Value.absent(),
    this.archived = const Value.absent(),
    this.createdAt = const Value.absent(),
  });
  SplitGroupsCompanion.insert({
    this.id = const Value.absent(),
    required String name,
    this.kind = const Value.absent(),
    this.simplify = const Value.absent(),
    this.archived = const Value.absent(),
    required int createdAt,
  }) : name = Value(name),
       createdAt = Value(createdAt);
  static Insertable<SplitGroup> custom({
    Expression<int>? id,
    Expression<String>? name,
    Expression<String>? kind,
    Expression<bool>? simplify,
    Expression<bool>? archived,
    Expression<int>? createdAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (kind != null) 'kind': kind,
      if (simplify != null) 'simplify': simplify,
      if (archived != null) 'archived': archived,
      if (createdAt != null) 'created_at': createdAt,
    });
  }

  SplitGroupsCompanion copyWith({
    Value<int>? id,
    Value<String>? name,
    Value<String>? kind,
    Value<bool>? simplify,
    Value<bool>? archived,
    Value<int>? createdAt,
  }) {
    return SplitGroupsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      kind: kind ?? this.kind,
      simplify: simplify ?? this.simplify,
      archived: archived ?? this.archived,
      createdAt: createdAt ?? this.createdAt,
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
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (simplify.present) {
      map['simplify'] = Variable<bool>(simplify.value);
    }
    if (archived.present) {
      map['archived'] = Variable<bool>(archived.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SplitGroupsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('kind: $kind, ')
          ..write('simplify: $simplify, ')
          ..write('archived: $archived, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }
}

class $GroupMembersTable extends GroupMembers with TableInfo<$GroupMembersTable, GroupMember> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $GroupMembersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _groupIdMeta = const VerificationMeta('groupId');
  @override
  late final GeneratedColumn<int> groupId = GeneratedColumn<int>(
    'group_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _personIdMeta = const VerificationMeta('personId');
  @override
  late final GeneratedColumn<int> personId = GeneratedColumn<int>(
    'person_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [groupId, personId];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'group_members';
  @override
  VerificationContext validateIntegrity(
    Insertable<GroupMember> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('group_id')) {
      context.handle(_groupIdMeta, groupId.isAcceptableOrUnknown(data['group_id']!, _groupIdMeta));
    } else if (isInserting) {
      context.missing(_groupIdMeta);
    }
    if (data.containsKey('person_id')) {
      context.handle(
        _personIdMeta,
        personId.isAcceptableOrUnknown(data['person_id']!, _personIdMeta),
      );
    } else if (isInserting) {
      context.missing(_personIdMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {groupId, personId};
  @override
  GroupMember map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return GroupMember(
      groupId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}group_id'],
      )!,
      personId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}person_id'],
      )!,
    );
  }

  @override
  $GroupMembersTable createAlias(String alias) {
    return $GroupMembersTable(attachedDatabase, alias);
  }
}

class GroupMember extends DataClass implements Insertable<GroupMember> {
  final int groupId;
  final int personId;
  const GroupMember({required this.groupId, required this.personId});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['group_id'] = Variable<int>(groupId);
    map['person_id'] = Variable<int>(personId);
    return map;
  }

  GroupMembersCompanion toCompanion(bool nullToAbsent) {
    return GroupMembersCompanion(groupId: Value(groupId), personId: Value(personId));
  }

  factory GroupMember.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return GroupMember(
      groupId: serializer.fromJson<int>(json['groupId']),
      personId: serializer.fromJson<int>(json['personId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'groupId': serializer.toJson<int>(groupId),
      'personId': serializer.toJson<int>(personId),
    };
  }

  GroupMember copyWith({int? groupId, int? personId}) =>
      GroupMember(groupId: groupId ?? this.groupId, personId: personId ?? this.personId);
  GroupMember copyWithCompanion(GroupMembersCompanion data) {
    return GroupMember(
      groupId: data.groupId.present ? data.groupId.value : this.groupId,
      personId: data.personId.present ? data.personId.value : this.personId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('GroupMember(')
          ..write('groupId: $groupId, ')
          ..write('personId: $personId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(groupId, personId);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is GroupMember && other.groupId == this.groupId && other.personId == this.personId);
}

class GroupMembersCompanion extends UpdateCompanion<GroupMember> {
  final Value<int> groupId;
  final Value<int> personId;
  final Value<int> rowid;
  const GroupMembersCompanion({
    this.groupId = const Value.absent(),
    this.personId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  GroupMembersCompanion.insert({
    required int groupId,
    required int personId,
    this.rowid = const Value.absent(),
  }) : groupId = Value(groupId),
       personId = Value(personId);
  static Insertable<GroupMember> custom({
    Expression<int>? groupId,
    Expression<int>? personId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (groupId != null) 'group_id': groupId,
      if (personId != null) 'person_id': personId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  GroupMembersCompanion copyWith({Value<int>? groupId, Value<int>? personId, Value<int>? rowid}) {
    return GroupMembersCompanion(
      groupId: groupId ?? this.groupId,
      personId: personId ?? this.personId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (groupId.present) {
      map['group_id'] = Variable<int>(groupId.value);
    }
    if (personId.present) {
      map['person_id'] = Variable<int>(personId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('GroupMembersCompanion(')
          ..write('groupId: $groupId, ')
          ..write('personId: $personId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SplitBillsTable extends SplitBills with TableInfo<$SplitBillsTable, SplitBill> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SplitBillsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'),
  );
  static const VerificationMeta _groupIdMeta = const VerificationMeta('groupId');
  @override
  late final GeneratedColumn<int> groupId = GeneratedColumn<int>(
    'group_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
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
  static const VerificationMeta _amountMeta = const VerificationMeta('amount');
  @override
  late final GeneratedColumn<int> amount = GeneratedColumn<int>(
    'amount',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _categoryMeta = const VerificationMeta('category');
  @override
  late final GeneratedColumn<String> category = GeneratedColumn<String>(
    'category',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('other'),
  );
  static const VerificationMeta _methodMeta = const VerificationMeta('method');
  @override
  late final GeneratedColumn<String> method = GeneratedColumn<String>(
    'method',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('equal'),
  );
  static const VerificationMeta _atMeta = const VerificationMeta('at');
  @override
  late final GeneratedColumn<int> at = GeneratedColumn<int>(
    'at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _dueAtMeta = const VerificationMeta('dueAt');
  @override
  late final GeneratedColumn<int> dueAt = GeneratedColumn<int>(
    'due_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _entryIdMeta = const VerificationMeta('entryId');
  @override
  late final GeneratedColumn<int> entryId = GeneratedColumn<int>(
    'entry_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    groupId,
    kind,
    title,
    amount,
    category,
    method,
    at,
    note,
    dueAt,
    entryId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'split_bills';
  @override
  VerificationContext validateIntegrity(
    Insertable<SplitBill> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('group_id')) {
      context.handle(_groupIdMeta, groupId.isAcceptableOrUnknown(data['group_id']!, _groupIdMeta));
    }
    if (data.containsKey('kind')) {
      context.handle(_kindMeta, kind.isAcceptableOrUnknown(data['kind']!, _kindMeta));
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('title')) {
      context.handle(_titleMeta, title.isAcceptableOrUnknown(data['title']!, _titleMeta));
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('amount')) {
      context.handle(_amountMeta, amount.isAcceptableOrUnknown(data['amount']!, _amountMeta));
    } else if (isInserting) {
      context.missing(_amountMeta);
    }
    if (data.containsKey('category')) {
      context.handle(
        _categoryMeta,
        category.isAcceptableOrUnknown(data['category']!, _categoryMeta),
      );
    }
    if (data.containsKey('method')) {
      context.handle(_methodMeta, method.isAcceptableOrUnknown(data['method']!, _methodMeta));
    }
    if (data.containsKey('at')) {
      context.handle(_atMeta, at.isAcceptableOrUnknown(data['at']!, _atMeta));
    } else if (isInserting) {
      context.missing(_atMeta);
    }
    if (data.containsKey('note')) {
      context.handle(_noteMeta, note.isAcceptableOrUnknown(data['note']!, _noteMeta));
    }
    if (data.containsKey('due_at')) {
      context.handle(_dueAtMeta, dueAt.isAcceptableOrUnknown(data['due_at']!, _dueAtMeta));
    }
    if (data.containsKey('entry_id')) {
      context.handle(_entryIdMeta, entryId.isAcceptableOrUnknown(data['entry_id']!, _entryIdMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SplitBill map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SplitBill(
      id: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      groupId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}group_id'],
      ),
      kind: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}kind'])!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      amount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}amount'],
      )!,
      category: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category'],
      )!,
      method: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}method'],
      )!,
      at: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}at'])!,
      note: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}note']),
      dueAt: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}due_at']),
      entryId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}entry_id'],
      ),
    );
  }

  @override
  $SplitBillsTable createAlias(String alias) {
    return $SplitBillsTable(attachedDatabase, alias);
  }
}

class SplitBill extends DataClass implements Insertable<SplitBill> {
  final int id;
  final int? groupId;

  /// expense · payment · lend
  final String kind;
  final String title;
  final int amount;
  final String category;

  /// equal · exact · percent · shares · adjust
  final String method;
  final int at;
  final String? note;

  /// For money lent/borrowed: when it should be returned.
  final int? dueAt;

  /// The entry in your own accounts this created, if any.
  final int? entryId;
  const SplitBill({
    required this.id,
    this.groupId,
    required this.kind,
    required this.title,
    required this.amount,
    required this.category,
    required this.method,
    required this.at,
    this.note,
    this.dueAt,
    this.entryId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    if (!nullToAbsent || groupId != null) {
      map['group_id'] = Variable<int>(groupId);
    }
    map['kind'] = Variable<String>(kind);
    map['title'] = Variable<String>(title);
    map['amount'] = Variable<int>(amount);
    map['category'] = Variable<String>(category);
    map['method'] = Variable<String>(method);
    map['at'] = Variable<int>(at);
    if (!nullToAbsent || note != null) {
      map['note'] = Variable<String>(note);
    }
    if (!nullToAbsent || dueAt != null) {
      map['due_at'] = Variable<int>(dueAt);
    }
    if (!nullToAbsent || entryId != null) {
      map['entry_id'] = Variable<int>(entryId);
    }
    return map;
  }

  SplitBillsCompanion toCompanion(bool nullToAbsent) {
    return SplitBillsCompanion(
      id: Value(id),
      groupId: groupId == null && nullToAbsent ? const Value.absent() : Value(groupId),
      kind: Value(kind),
      title: Value(title),
      amount: Value(amount),
      category: Value(category),
      method: Value(method),
      at: Value(at),
      note: note == null && nullToAbsent ? const Value.absent() : Value(note),
      dueAt: dueAt == null && nullToAbsent ? const Value.absent() : Value(dueAt),
      entryId: entryId == null && nullToAbsent ? const Value.absent() : Value(entryId),
    );
  }

  factory SplitBill.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SplitBill(
      id: serializer.fromJson<int>(json['id']),
      groupId: serializer.fromJson<int?>(json['groupId']),
      kind: serializer.fromJson<String>(json['kind']),
      title: serializer.fromJson<String>(json['title']),
      amount: serializer.fromJson<int>(json['amount']),
      category: serializer.fromJson<String>(json['category']),
      method: serializer.fromJson<String>(json['method']),
      at: serializer.fromJson<int>(json['at']),
      note: serializer.fromJson<String?>(json['note']),
      dueAt: serializer.fromJson<int?>(json['dueAt']),
      entryId: serializer.fromJson<int?>(json['entryId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'groupId': serializer.toJson<int?>(groupId),
      'kind': serializer.toJson<String>(kind),
      'title': serializer.toJson<String>(title),
      'amount': serializer.toJson<int>(amount),
      'category': serializer.toJson<String>(category),
      'method': serializer.toJson<String>(method),
      'at': serializer.toJson<int>(at),
      'note': serializer.toJson<String?>(note),
      'dueAt': serializer.toJson<int?>(dueAt),
      'entryId': serializer.toJson<int?>(entryId),
    };
  }

  SplitBill copyWith({
    int? id,
    Value<int?> groupId = const Value.absent(),
    String? kind,
    String? title,
    int? amount,
    String? category,
    String? method,
    int? at,
    Value<String?> note = const Value.absent(),
    Value<int?> dueAt = const Value.absent(),
    Value<int?> entryId = const Value.absent(),
  }) => SplitBill(
    id: id ?? this.id,
    groupId: groupId.present ? groupId.value : this.groupId,
    kind: kind ?? this.kind,
    title: title ?? this.title,
    amount: amount ?? this.amount,
    category: category ?? this.category,
    method: method ?? this.method,
    at: at ?? this.at,
    note: note.present ? note.value : this.note,
    dueAt: dueAt.present ? dueAt.value : this.dueAt,
    entryId: entryId.present ? entryId.value : this.entryId,
  );
  SplitBill copyWithCompanion(SplitBillsCompanion data) {
    return SplitBill(
      id: data.id.present ? data.id.value : this.id,
      groupId: data.groupId.present ? data.groupId.value : this.groupId,
      kind: data.kind.present ? data.kind.value : this.kind,
      title: data.title.present ? data.title.value : this.title,
      amount: data.amount.present ? data.amount.value : this.amount,
      category: data.category.present ? data.category.value : this.category,
      method: data.method.present ? data.method.value : this.method,
      at: data.at.present ? data.at.value : this.at,
      note: data.note.present ? data.note.value : this.note,
      dueAt: data.dueAt.present ? data.dueAt.value : this.dueAt,
      entryId: data.entryId.present ? data.entryId.value : this.entryId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SplitBill(')
          ..write('id: $id, ')
          ..write('groupId: $groupId, ')
          ..write('kind: $kind, ')
          ..write('title: $title, ')
          ..write('amount: $amount, ')
          ..write('category: $category, ')
          ..write('method: $method, ')
          ..write('at: $at, ')
          ..write('note: $note, ')
          ..write('dueAt: $dueAt, ')
          ..write('entryId: $entryId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, groupId, kind, title, amount, category, method, at, note, dueAt, entryId);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SplitBill &&
          other.id == this.id &&
          other.groupId == this.groupId &&
          other.kind == this.kind &&
          other.title == this.title &&
          other.amount == this.amount &&
          other.category == this.category &&
          other.method == this.method &&
          other.at == this.at &&
          other.note == this.note &&
          other.dueAt == this.dueAt &&
          other.entryId == this.entryId);
}

class SplitBillsCompanion extends UpdateCompanion<SplitBill> {
  final Value<int> id;
  final Value<int?> groupId;
  final Value<String> kind;
  final Value<String> title;
  final Value<int> amount;
  final Value<String> category;
  final Value<String> method;
  final Value<int> at;
  final Value<String?> note;
  final Value<int?> dueAt;
  final Value<int?> entryId;
  const SplitBillsCompanion({
    this.id = const Value.absent(),
    this.groupId = const Value.absent(),
    this.kind = const Value.absent(),
    this.title = const Value.absent(),
    this.amount = const Value.absent(),
    this.category = const Value.absent(),
    this.method = const Value.absent(),
    this.at = const Value.absent(),
    this.note = const Value.absent(),
    this.dueAt = const Value.absent(),
    this.entryId = const Value.absent(),
  });
  SplitBillsCompanion.insert({
    this.id = const Value.absent(),
    this.groupId = const Value.absent(),
    required String kind,
    required String title,
    required int amount,
    this.category = const Value.absent(),
    this.method = const Value.absent(),
    required int at,
    this.note = const Value.absent(),
    this.dueAt = const Value.absent(),
    this.entryId = const Value.absent(),
  }) : kind = Value(kind),
       title = Value(title),
       amount = Value(amount),
       at = Value(at);
  static Insertable<SplitBill> custom({
    Expression<int>? id,
    Expression<int>? groupId,
    Expression<String>? kind,
    Expression<String>? title,
    Expression<int>? amount,
    Expression<String>? category,
    Expression<String>? method,
    Expression<int>? at,
    Expression<String>? note,
    Expression<int>? dueAt,
    Expression<int>? entryId,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (groupId != null) 'group_id': groupId,
      if (kind != null) 'kind': kind,
      if (title != null) 'title': title,
      if (amount != null) 'amount': amount,
      if (category != null) 'category': category,
      if (method != null) 'method': method,
      if (at != null) 'at': at,
      if (note != null) 'note': note,
      if (dueAt != null) 'due_at': dueAt,
      if (entryId != null) 'entry_id': entryId,
    });
  }

  SplitBillsCompanion copyWith({
    Value<int>? id,
    Value<int?>? groupId,
    Value<String>? kind,
    Value<String>? title,
    Value<int>? amount,
    Value<String>? category,
    Value<String>? method,
    Value<int>? at,
    Value<String?>? note,
    Value<int?>? dueAt,
    Value<int?>? entryId,
  }) {
    return SplitBillsCompanion(
      id: id ?? this.id,
      groupId: groupId ?? this.groupId,
      kind: kind ?? this.kind,
      title: title ?? this.title,
      amount: amount ?? this.amount,
      category: category ?? this.category,
      method: method ?? this.method,
      at: at ?? this.at,
      note: note ?? this.note,
      dueAt: dueAt ?? this.dueAt,
      entryId: entryId ?? this.entryId,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (groupId.present) {
      map['group_id'] = Variable<int>(groupId.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (amount.present) {
      map['amount'] = Variable<int>(amount.value);
    }
    if (category.present) {
      map['category'] = Variable<String>(category.value);
    }
    if (method.present) {
      map['method'] = Variable<String>(method.value);
    }
    if (at.present) {
      map['at'] = Variable<int>(at.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (dueAt.present) {
      map['due_at'] = Variable<int>(dueAt.value);
    }
    if (entryId.present) {
      map['entry_id'] = Variable<int>(entryId.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SplitBillsCompanion(')
          ..write('id: $id, ')
          ..write('groupId: $groupId, ')
          ..write('kind: $kind, ')
          ..write('title: $title, ')
          ..write('amount: $amount, ')
          ..write('category: $category, ')
          ..write('method: $method, ')
          ..write('at: $at, ')
          ..write('note: $note, ')
          ..write('dueAt: $dueAt, ')
          ..write('entryId: $entryId')
          ..write(')'))
        .toString();
  }
}

class $SplitSharesTable extends SplitShares with TableInfo<$SplitSharesTable, SplitShare> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SplitSharesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _billIdMeta = const VerificationMeta('billId');
  @override
  late final GeneratedColumn<int> billId = GeneratedColumn<int>(
    'bill_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _personIdMeta = const VerificationMeta('personId');
  @override
  late final GeneratedColumn<int> personId = GeneratedColumn<int>(
    'person_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _paidMeta = const VerificationMeta('paid');
  @override
  late final GeneratedColumn<int> paid = GeneratedColumn<int>(
    'paid',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _owedMeta = const VerificationMeta('owed');
  @override
  late final GeneratedColumn<int> owed = GeneratedColumn<int>(
    'owed',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _inputMeta = const VerificationMeta('input');
  @override
  late final GeneratedColumn<int> input = GeneratedColumn<int>(
    'input',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [billId, personId, paid, owed, input];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'split_shares';
  @override
  VerificationContext validateIntegrity(
    Insertable<SplitShare> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('bill_id')) {
      context.handle(_billIdMeta, billId.isAcceptableOrUnknown(data['bill_id']!, _billIdMeta));
    } else if (isInserting) {
      context.missing(_billIdMeta);
    }
    if (data.containsKey('person_id')) {
      context.handle(
        _personIdMeta,
        personId.isAcceptableOrUnknown(data['person_id']!, _personIdMeta),
      );
    } else if (isInserting) {
      context.missing(_personIdMeta);
    }
    if (data.containsKey('paid')) {
      context.handle(_paidMeta, paid.isAcceptableOrUnknown(data['paid']!, _paidMeta));
    }
    if (data.containsKey('owed')) {
      context.handle(_owedMeta, owed.isAcceptableOrUnknown(data['owed']!, _owedMeta));
    }
    if (data.containsKey('input')) {
      context.handle(_inputMeta, input.isAcceptableOrUnknown(data['input']!, _inputMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {billId, personId};
  @override
  SplitShare map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SplitShare(
      billId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}bill_id'],
      )!,
      personId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}person_id'],
      )!,
      paid: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}paid'])!,
      owed: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}owed'])!,
      input: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}input']),
    );
  }

  @override
  $SplitSharesTable createAlias(String alias) {
    return $SplitSharesTable(attachedDatabase, alias);
  }
}

class SplitShare extends DataClass implements Insertable<SplitShare> {
  final int billId;
  final int personId;
  final int paid;
  final int owed;

  /// What was typed for the split method: exact paise, percent in
  /// hundredths, number of shares, or adjustment paise.
  final int? input;
  const SplitShare({
    required this.billId,
    required this.personId,
    required this.paid,
    required this.owed,
    this.input,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['bill_id'] = Variable<int>(billId);
    map['person_id'] = Variable<int>(personId);
    map['paid'] = Variable<int>(paid);
    map['owed'] = Variable<int>(owed);
    if (!nullToAbsent || input != null) {
      map['input'] = Variable<int>(input);
    }
    return map;
  }

  SplitSharesCompanion toCompanion(bool nullToAbsent) {
    return SplitSharesCompanion(
      billId: Value(billId),
      personId: Value(personId),
      paid: Value(paid),
      owed: Value(owed),
      input: input == null && nullToAbsent ? const Value.absent() : Value(input),
    );
  }

  factory SplitShare.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SplitShare(
      billId: serializer.fromJson<int>(json['billId']),
      personId: serializer.fromJson<int>(json['personId']),
      paid: serializer.fromJson<int>(json['paid']),
      owed: serializer.fromJson<int>(json['owed']),
      input: serializer.fromJson<int?>(json['input']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'billId': serializer.toJson<int>(billId),
      'personId': serializer.toJson<int>(personId),
      'paid': serializer.toJson<int>(paid),
      'owed': serializer.toJson<int>(owed),
      'input': serializer.toJson<int?>(input),
    };
  }

  SplitShare copyWith({
    int? billId,
    int? personId,
    int? paid,
    int? owed,
    Value<int?> input = const Value.absent(),
  }) => SplitShare(
    billId: billId ?? this.billId,
    personId: personId ?? this.personId,
    paid: paid ?? this.paid,
    owed: owed ?? this.owed,
    input: input.present ? input.value : this.input,
  );
  SplitShare copyWithCompanion(SplitSharesCompanion data) {
    return SplitShare(
      billId: data.billId.present ? data.billId.value : this.billId,
      personId: data.personId.present ? data.personId.value : this.personId,
      paid: data.paid.present ? data.paid.value : this.paid,
      owed: data.owed.present ? data.owed.value : this.owed,
      input: data.input.present ? data.input.value : this.input,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SplitShare(')
          ..write('billId: $billId, ')
          ..write('personId: $personId, ')
          ..write('paid: $paid, ')
          ..write('owed: $owed, ')
          ..write('input: $input')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(billId, personId, paid, owed, input);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SplitShare &&
          other.billId == this.billId &&
          other.personId == this.personId &&
          other.paid == this.paid &&
          other.owed == this.owed &&
          other.input == this.input);
}

class SplitSharesCompanion extends UpdateCompanion<SplitShare> {
  final Value<int> billId;
  final Value<int> personId;
  final Value<int> paid;
  final Value<int> owed;
  final Value<int?> input;
  final Value<int> rowid;
  const SplitSharesCompanion({
    this.billId = const Value.absent(),
    this.personId = const Value.absent(),
    this.paid = const Value.absent(),
    this.owed = const Value.absent(),
    this.input = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SplitSharesCompanion.insert({
    required int billId,
    required int personId,
    this.paid = const Value.absent(),
    this.owed = const Value.absent(),
    this.input = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : billId = Value(billId),
       personId = Value(personId);
  static Insertable<SplitShare> custom({
    Expression<int>? billId,
    Expression<int>? personId,
    Expression<int>? paid,
    Expression<int>? owed,
    Expression<int>? input,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (billId != null) 'bill_id': billId,
      if (personId != null) 'person_id': personId,
      if (paid != null) 'paid': paid,
      if (owed != null) 'owed': owed,
      if (input != null) 'input': input,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SplitSharesCompanion copyWith({
    Value<int>? billId,
    Value<int>? personId,
    Value<int>? paid,
    Value<int>? owed,
    Value<int?>? input,
    Value<int>? rowid,
  }) {
    return SplitSharesCompanion(
      billId: billId ?? this.billId,
      personId: personId ?? this.personId,
      paid: paid ?? this.paid,
      owed: owed ?? this.owed,
      input: input ?? this.input,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (billId.present) {
      map['bill_id'] = Variable<int>(billId.value);
    }
    if (personId.present) {
      map['person_id'] = Variable<int>(personId.value);
    }
    if (paid.present) {
      map['paid'] = Variable<int>(paid.value);
    }
    if (owed.present) {
      map['owed'] = Variable<int>(owed.value);
    }
    if (input.present) {
      map['input'] = Variable<int>(input.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SplitSharesCompanion(')
          ..write('billId: $billId, ')
          ..write('personId: $personId, ')
          ..write('paid: $paid, ')
          ..write('owed: $owed, ')
          ..write('input: $input, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $BanksTable banks = $BanksTable(this);
  late final $CreditCardsTable creditCards = $CreditCardsTable(this);
  late final $FundsTable funds = $FundsTable(this);
  late final $StocksTable stocks = $StocksTable(this);
  late final $LoansTable loans = $LoansTable(this);
  late final $EntriesTable entries = $EntriesTable(this);
  late final $SeenSmsTable seenSms = $SeenSmsTable(this);
  late final $PrefsTable prefs = $PrefsTable(this);
  late final $PeopleTable people = $PeopleTable(this);
  late final $SplitGroupsTable splitGroups = $SplitGroupsTable(this);
  late final $GroupMembersTable groupMembers = $GroupMembersTable(this);
  late final $SplitBillsTable splitBills = $SplitBillsTable(this);
  late final $SplitSharesTable splitShares = $SplitSharesTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    banks,
    creditCards,
    funds,
    stocks,
    loans,
    entries,
    seenSms,
    prefs,
    people,
    splitGroups,
    groupMembers,
    splitBills,
    splitShares,
  ];
}

typedef $$BanksTableCreateCompanionBuilder = BanksCompanion Function({
  Value<int> id,
  required String name,
  Value<String> accountNumber,
  Value<String?> ifsc,
  Value<int> balance,
  required int balanceAsOf,
  Value<int> sortOrder,
});
typedef $$BanksTableUpdateCompanionBuilder = BanksCompanion Function({
  Value<int> id,
  Value<String> name,
  Value<String> accountNumber,
  Value<String?> ifsc,
  Value<int> balance,
  Value<int> balanceAsOf,
  Value<int> sortOrder,
});

class $$BanksTableFilterComposer extends Composer<_$AppDatabase, $BanksTable> {
  $$BanksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get accountNumber =>
      $composableBuilder(column: $table.accountNumber, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get ifsc =>
      $composableBuilder(column: $table.ifsc, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get balance =>
      $composableBuilder(column: $table.balance, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get balanceAsOf =>
      $composableBuilder(column: $table.balanceAsOf, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => ColumnFilters(column));
}

class $$BanksTableOrderingComposer extends Composer<_$AppDatabase, $BanksTable> {
  $$BanksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get accountNumber => $composableBuilder(
    column: $table.accountNumber,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ifsc =>
      $composableBuilder(column: $table.ifsc, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get balance =>
      $composableBuilder(column: $table.balance, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get balanceAsOf =>
      $composableBuilder(column: $table.balanceAsOf, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => ColumnOrderings(column));
}

class $$BanksTableAnnotationComposer extends Composer<_$AppDatabase, $BanksTable> {
  $$BanksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id => $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get accountNumber =>
      $composableBuilder(column: $table.accountNumber, builder: (column) => column);

  GeneratedColumn<String> get ifsc =>
      $composableBuilder(column: $table.ifsc, builder: (column) => column);

  GeneratedColumn<int> get balance =>
      $composableBuilder(column: $table.balance, builder: (column) => column);

  GeneratedColumn<int> get balanceAsOf =>
      $composableBuilder(column: $table.balanceAsOf, builder: (column) => column);

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);
}

class $$BanksTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $BanksTable,
          Bank,
          $$BanksTableFilterComposer,
          $$BanksTableOrderingComposer,
          $$BanksTableAnnotationComposer,
          $$BanksTableCreateCompanionBuilder,
          $$BanksTableUpdateCompanionBuilder,
          (Bank, BaseReferences<_$AppDatabase, $BanksTable, Bank>),
          Bank,
          PrefetchHooks Function()
        > {
  $$BanksTableTableManager(_$AppDatabase db, $BanksTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$BanksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$BanksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () => $$BanksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> accountNumber = const Value.absent(),
                Value<String?> ifsc = const Value.absent(),
                Value<int> balance = const Value.absent(),
                Value<int> balanceAsOf = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
              }) => BanksCompanion(
                id: id,
                name: name,
                accountNumber: accountNumber,
                ifsc: ifsc,
                balance: balance,
                balanceAsOf: balanceAsOf,
                sortOrder: sortOrder,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String name,
                Value<String> accountNumber = const Value.absent(),
                Value<String?> ifsc = const Value.absent(),
                Value<int> balance = const Value.absent(),
                required int balanceAsOf,
                Value<int> sortOrder = const Value.absent(),
              }) => BanksCompanion.insert(
                id: id,
                name: name,
                accountNumber: accountNumber,
                ifsc: ifsc,
                balance: balance,
                balanceAsOf: balanceAsOf,
                sortOrder: sortOrder,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$BanksTable, Bank>(table),
                  BaseReferences<_$AppDatabase, $BanksTable, Bank>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$BanksTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $BanksTable,
      Bank,
      $$BanksTableFilterComposer,
      $$BanksTableOrderingComposer,
      $$BanksTableAnnotationComposer,
      $$BanksTableCreateCompanionBuilder,
      $$BanksTableUpdateCompanionBuilder,
      (Bank, BaseReferences<_$AppDatabase, $BanksTable, Bank>),
      Bank,
      PrefetchHooks Function()
    >;
typedef $$CreditCardsTableCreateCompanionBuilder = CreditCardsCompanion Function({
  Value<int> id,
  required String name,
  Value<String> issuer,
  Value<String> network,
  Value<String> last4,
  Value<int> creditLimit,
  Value<int> spent,
  Value<String> expiry,
  Value<int?> dueDay,
  required int spentAsOf,
  Value<int> sortOrder,
});
typedef $$CreditCardsTableUpdateCompanionBuilder = CreditCardsCompanion Function({
  Value<int> id,
  Value<String> name,
  Value<String> issuer,
  Value<String> network,
  Value<String> last4,
  Value<int> creditLimit,
  Value<int> spent,
  Value<String> expiry,
  Value<int?> dueDay,
  Value<int> spentAsOf,
  Value<int> sortOrder,
});

class $$CreditCardsTableFilterComposer extends Composer<_$AppDatabase, $CreditCardsTable> {
  $$CreditCardsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get issuer =>
      $composableBuilder(column: $table.issuer, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get network =>
      $composableBuilder(column: $table.network, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get last4 =>
      $composableBuilder(column: $table.last4, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get creditLimit =>
      $composableBuilder(column: $table.creditLimit, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get spent =>
      $composableBuilder(column: $table.spent, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get expiry =>
      $composableBuilder(column: $table.expiry, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get dueDay =>
      $composableBuilder(column: $table.dueDay, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get spentAsOf =>
      $composableBuilder(column: $table.spentAsOf, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => ColumnFilters(column));
}

class $$CreditCardsTableOrderingComposer extends Composer<_$AppDatabase, $CreditCardsTable> {
  $$CreditCardsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get issuer =>
      $composableBuilder(column: $table.issuer, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get network =>
      $composableBuilder(column: $table.network, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get last4 =>
      $composableBuilder(column: $table.last4, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get creditLimit =>
      $composableBuilder(column: $table.creditLimit, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get spent =>
      $composableBuilder(column: $table.spent, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get expiry =>
      $composableBuilder(column: $table.expiry, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get dueDay =>
      $composableBuilder(column: $table.dueDay, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get spentAsOf =>
      $composableBuilder(column: $table.spentAsOf, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => ColumnOrderings(column));
}

class $$CreditCardsTableAnnotationComposer extends Composer<_$AppDatabase, $CreditCardsTable> {
  $$CreditCardsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id => $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get issuer =>
      $composableBuilder(column: $table.issuer, builder: (column) => column);

  GeneratedColumn<String> get network =>
      $composableBuilder(column: $table.network, builder: (column) => column);

  GeneratedColumn<String> get last4 =>
      $composableBuilder(column: $table.last4, builder: (column) => column);

  GeneratedColumn<int> get creditLimit =>
      $composableBuilder(column: $table.creditLimit, builder: (column) => column);

  GeneratedColumn<int> get spent =>
      $composableBuilder(column: $table.spent, builder: (column) => column);

  GeneratedColumn<String> get expiry =>
      $composableBuilder(column: $table.expiry, builder: (column) => column);

  GeneratedColumn<int> get dueDay =>
      $composableBuilder(column: $table.dueDay, builder: (column) => column);

  GeneratedColumn<int> get spentAsOf =>
      $composableBuilder(column: $table.spentAsOf, builder: (column) => column);

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);
}

class $$CreditCardsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CreditCardsTable,
          CreditCard,
          $$CreditCardsTableFilterComposer,
          $$CreditCardsTableOrderingComposer,
          $$CreditCardsTableAnnotationComposer,
          $$CreditCardsTableCreateCompanionBuilder,
          $$CreditCardsTableUpdateCompanionBuilder,
          (CreditCard, BaseReferences<_$AppDatabase, $CreditCardsTable, CreditCard>),
          CreditCard,
          PrefetchHooks Function()
        > {
  $$CreditCardsTableTableManager(_$AppDatabase db, $CreditCardsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$CreditCardsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$CreditCardsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CreditCardsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> issuer = const Value.absent(),
                Value<String> network = const Value.absent(),
                Value<String> last4 = const Value.absent(),
                Value<int> creditLimit = const Value.absent(),
                Value<int> spent = const Value.absent(),
                Value<String> expiry = const Value.absent(),
                Value<int?> dueDay = const Value.absent(),
                Value<int> spentAsOf = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
              }) => CreditCardsCompanion(
                id: id,
                name: name,
                issuer: issuer,
                network: network,
                last4: last4,
                creditLimit: creditLimit,
                spent: spent,
                expiry: expiry,
                dueDay: dueDay,
                spentAsOf: spentAsOf,
                sortOrder: sortOrder,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String name,
                Value<String> issuer = const Value.absent(),
                Value<String> network = const Value.absent(),
                Value<String> last4 = const Value.absent(),
                Value<int> creditLimit = const Value.absent(),
                Value<int> spent = const Value.absent(),
                Value<String> expiry = const Value.absent(),
                Value<int?> dueDay = const Value.absent(),
                required int spentAsOf,
                Value<int> sortOrder = const Value.absent(),
              }) => CreditCardsCompanion.insert(
                id: id,
                name: name,
                issuer: issuer,
                network: network,
                last4: last4,
                creditLimit: creditLimit,
                spent: spent,
                expiry: expiry,
                dueDay: dueDay,
                spentAsOf: spentAsOf,
                sortOrder: sortOrder,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CreditCardsTable, CreditCard>(table),
                  BaseReferences<_$AppDatabase, $CreditCardsTable, CreditCard>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CreditCardsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CreditCardsTable,
      CreditCard,
      $$CreditCardsTableFilterComposer,
      $$CreditCardsTableOrderingComposer,
      $$CreditCardsTableAnnotationComposer,
      $$CreditCardsTableCreateCompanionBuilder,
      $$CreditCardsTableUpdateCompanionBuilder,
      (CreditCard, BaseReferences<_$AppDatabase, $CreditCardsTable, CreditCard>),
      CreditCard,
      PrefetchHooks Function()
    >;
typedef $$FundsTableCreateCompanionBuilder = FundsCompanion Function({
  Value<int> id,
  required String name,
  Value<int> invested,
  Value<int?> currentValue,
  Value<int> sip,
  Value<int?> sipDay,
  Value<String?> lastSipMonth,
  Value<int> sortOrder,
});
typedef $$FundsTableUpdateCompanionBuilder = FundsCompanion Function({
  Value<int> id,
  Value<String> name,
  Value<int> invested,
  Value<int?> currentValue,
  Value<int> sip,
  Value<int?> sipDay,
  Value<String?> lastSipMonth,
  Value<int> sortOrder,
});

class $$FundsTableFilterComposer extends Composer<_$AppDatabase, $FundsTable> {
  $$FundsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get invested =>
      $composableBuilder(column: $table.invested, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get currentValue =>
      $composableBuilder(column: $table.currentValue, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get sip =>
      $composableBuilder(column: $table.sip, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get sipDay =>
      $composableBuilder(column: $table.sipDay, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get lastSipMonth =>
      $composableBuilder(column: $table.lastSipMonth, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => ColumnFilters(column));
}

class $$FundsTableOrderingComposer extends Composer<_$AppDatabase, $FundsTable> {
  $$FundsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get invested =>
      $composableBuilder(column: $table.invested, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get currentValue =>
      $composableBuilder(column: $table.currentValue, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get sip =>
      $composableBuilder(column: $table.sip, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get sipDay =>
      $composableBuilder(column: $table.sipDay, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get lastSipMonth =>
      $composableBuilder(column: $table.lastSipMonth, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => ColumnOrderings(column));
}

class $$FundsTableAnnotationComposer extends Composer<_$AppDatabase, $FundsTable> {
  $$FundsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id => $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<int> get invested =>
      $composableBuilder(column: $table.invested, builder: (column) => column);

  GeneratedColumn<int> get currentValue =>
      $composableBuilder(column: $table.currentValue, builder: (column) => column);

  GeneratedColumn<int> get sip =>
      $composableBuilder(column: $table.sip, builder: (column) => column);

  GeneratedColumn<int> get sipDay =>
      $composableBuilder(column: $table.sipDay, builder: (column) => column);

  GeneratedColumn<String> get lastSipMonth =>
      $composableBuilder(column: $table.lastSipMonth, builder: (column) => column);

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);
}

class $$FundsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $FundsTable,
          Fund,
          $$FundsTableFilterComposer,
          $$FundsTableOrderingComposer,
          $$FundsTableAnnotationComposer,
          $$FundsTableCreateCompanionBuilder,
          $$FundsTableUpdateCompanionBuilder,
          (Fund, BaseReferences<_$AppDatabase, $FundsTable, Fund>),
          Fund,
          PrefetchHooks Function()
        > {
  $$FundsTableTableManager(_$AppDatabase db, $FundsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$FundsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$FundsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () => $$FundsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<int> invested = const Value.absent(),
                Value<int?> currentValue = const Value.absent(),
                Value<int> sip = const Value.absent(),
                Value<int?> sipDay = const Value.absent(),
                Value<String?> lastSipMonth = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
              }) => FundsCompanion(
                id: id,
                name: name,
                invested: invested,
                currentValue: currentValue,
                sip: sip,
                sipDay: sipDay,
                lastSipMonth: lastSipMonth,
                sortOrder: sortOrder,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String name,
                Value<int> invested = const Value.absent(),
                Value<int?> currentValue = const Value.absent(),
                Value<int> sip = const Value.absent(),
                Value<int?> sipDay = const Value.absent(),
                Value<String?> lastSipMonth = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
              }) => FundsCompanion.insert(
                id: id,
                name: name,
                invested: invested,
                currentValue: currentValue,
                sip: sip,
                sipDay: sipDay,
                lastSipMonth: lastSipMonth,
                sortOrder: sortOrder,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$FundsTable, Fund>(table),
                  BaseReferences<_$AppDatabase, $FundsTable, Fund>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$FundsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $FundsTable,
      Fund,
      $$FundsTableFilterComposer,
      $$FundsTableOrderingComposer,
      $$FundsTableAnnotationComposer,
      $$FundsTableCreateCompanionBuilder,
      $$FundsTableUpdateCompanionBuilder,
      (Fund, BaseReferences<_$AppDatabase, $FundsTable, Fund>),
      Fund,
      PrefetchHooks Function()
    >;
typedef $$StocksTableCreateCompanionBuilder = StocksCompanion Function({
  Value<int> id,
  required String name,
  Value<int> invested,
  Value<int?> currentValue,
  Value<int?> quantity,
  Value<int> sortOrder,
});
typedef $$StocksTableUpdateCompanionBuilder = StocksCompanion Function({
  Value<int> id,
  Value<String> name,
  Value<int> invested,
  Value<int?> currentValue,
  Value<int?> quantity,
  Value<int> sortOrder,
});

class $$StocksTableFilterComposer extends Composer<_$AppDatabase, $StocksTable> {
  $$StocksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get invested =>
      $composableBuilder(column: $table.invested, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get currentValue =>
      $composableBuilder(column: $table.currentValue, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get quantity =>
      $composableBuilder(column: $table.quantity, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => ColumnFilters(column));
}

class $$StocksTableOrderingComposer extends Composer<_$AppDatabase, $StocksTable> {
  $$StocksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get invested =>
      $composableBuilder(column: $table.invested, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get currentValue =>
      $composableBuilder(column: $table.currentValue, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get quantity =>
      $composableBuilder(column: $table.quantity, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => ColumnOrderings(column));
}

class $$StocksTableAnnotationComposer extends Composer<_$AppDatabase, $StocksTable> {
  $$StocksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id => $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<int> get invested =>
      $composableBuilder(column: $table.invested, builder: (column) => column);

  GeneratedColumn<int> get currentValue =>
      $composableBuilder(column: $table.currentValue, builder: (column) => column);

  GeneratedColumn<int> get quantity =>
      $composableBuilder(column: $table.quantity, builder: (column) => column);

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);
}

class $$StocksTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $StocksTable,
          Stock,
          $$StocksTableFilterComposer,
          $$StocksTableOrderingComposer,
          $$StocksTableAnnotationComposer,
          $$StocksTableCreateCompanionBuilder,
          $$StocksTableUpdateCompanionBuilder,
          (Stock, BaseReferences<_$AppDatabase, $StocksTable, Stock>),
          Stock,
          PrefetchHooks Function()
        > {
  $$StocksTableTableManager(_$AppDatabase db, $StocksTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$StocksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$StocksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$StocksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<int> invested = const Value.absent(),
                Value<int?> currentValue = const Value.absent(),
                Value<int?> quantity = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
              }) => StocksCompanion(
                id: id,
                name: name,
                invested: invested,
                currentValue: currentValue,
                quantity: quantity,
                sortOrder: sortOrder,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String name,
                Value<int> invested = const Value.absent(),
                Value<int?> currentValue = const Value.absent(),
                Value<int?> quantity = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
              }) => StocksCompanion.insert(
                id: id,
                name: name,
                invested: invested,
                currentValue: currentValue,
                quantity: quantity,
                sortOrder: sortOrder,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$StocksTable, Stock>(table),
                  BaseReferences<_$AppDatabase, $StocksTable, Stock>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$StocksTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $StocksTable,
      Stock,
      $$StocksTableFilterComposer,
      $$StocksTableOrderingComposer,
      $$StocksTableAnnotationComposer,
      $$StocksTableCreateCompanionBuilder,
      $$StocksTableUpdateCompanionBuilder,
      (Stock, BaseReferences<_$AppDatabase, $StocksTable, Stock>),
      Stock,
      PrefetchHooks Function()
    >;
typedef $$LoansTableCreateCompanionBuilder = LoansCompanion Function({
  Value<int> id,
  required String name,
  Value<String> lender,
  Value<String> accountNumber,
  Value<String> type,
  required int principal,
  required int outstanding,
  required int rateBps,
  required int tenureMonths,
  required int emi,
  required int startDate,
  Value<int?> emiDay,
  Value<String?> lastEmiMonth,
  Value<bool> closed,
  Value<int> sortOrder,
});
typedef $$LoansTableUpdateCompanionBuilder = LoansCompanion Function({
  Value<int> id,
  Value<String> name,
  Value<String> lender,
  Value<String> accountNumber,
  Value<String> type,
  Value<int> principal,
  Value<int> outstanding,
  Value<int> rateBps,
  Value<int> tenureMonths,
  Value<int> emi,
  Value<int> startDate,
  Value<int?> emiDay,
  Value<String?> lastEmiMonth,
  Value<bool> closed,
  Value<int> sortOrder,
});

class $$LoansTableFilterComposer extends Composer<_$AppDatabase, $LoansTable> {
  $$LoansTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get lender =>
      $composableBuilder(column: $table.lender, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get accountNumber =>
      $composableBuilder(column: $table.accountNumber, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get principal =>
      $composableBuilder(column: $table.principal, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get outstanding =>
      $composableBuilder(column: $table.outstanding, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get rateBps =>
      $composableBuilder(column: $table.rateBps, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get tenureMonths =>
      $composableBuilder(column: $table.tenureMonths, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get emi =>
      $composableBuilder(column: $table.emi, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get startDate =>
      $composableBuilder(column: $table.startDate, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get emiDay =>
      $composableBuilder(column: $table.emiDay, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get lastEmiMonth =>
      $composableBuilder(column: $table.lastEmiMonth, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get closed =>
      $composableBuilder(column: $table.closed, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => ColumnFilters(column));
}

class $$LoansTableOrderingComposer extends Composer<_$AppDatabase, $LoansTable> {
  $$LoansTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get lender =>
      $composableBuilder(column: $table.lender, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get accountNumber => $composableBuilder(
    column: $table.accountNumber,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get principal =>
      $composableBuilder(column: $table.principal, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get outstanding =>
      $composableBuilder(column: $table.outstanding, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get rateBps =>
      $composableBuilder(column: $table.rateBps, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get tenureMonths =>
      $composableBuilder(column: $table.tenureMonths, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get emi =>
      $composableBuilder(column: $table.emi, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get startDate =>
      $composableBuilder(column: $table.startDate, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get emiDay =>
      $composableBuilder(column: $table.emiDay, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get lastEmiMonth =>
      $composableBuilder(column: $table.lastEmiMonth, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get closed =>
      $composableBuilder(column: $table.closed, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => ColumnOrderings(column));
}

class $$LoansTableAnnotationComposer extends Composer<_$AppDatabase, $LoansTable> {
  $$LoansTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id => $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get lender =>
      $composableBuilder(column: $table.lender, builder: (column) => column);

  GeneratedColumn<String> get accountNumber =>
      $composableBuilder(column: $table.accountNumber, builder: (column) => column);

  GeneratedColumn<String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<int> get principal =>
      $composableBuilder(column: $table.principal, builder: (column) => column);

  GeneratedColumn<int> get outstanding =>
      $composableBuilder(column: $table.outstanding, builder: (column) => column);

  GeneratedColumn<int> get rateBps =>
      $composableBuilder(column: $table.rateBps, builder: (column) => column);

  GeneratedColumn<int> get tenureMonths =>
      $composableBuilder(column: $table.tenureMonths, builder: (column) => column);

  GeneratedColumn<int> get emi =>
      $composableBuilder(column: $table.emi, builder: (column) => column);

  GeneratedColumn<int> get startDate =>
      $composableBuilder(column: $table.startDate, builder: (column) => column);

  GeneratedColumn<int> get emiDay =>
      $composableBuilder(column: $table.emiDay, builder: (column) => column);

  GeneratedColumn<String> get lastEmiMonth =>
      $composableBuilder(column: $table.lastEmiMonth, builder: (column) => column);

  GeneratedColumn<bool> get closed =>
      $composableBuilder(column: $table.closed, builder: (column) => column);

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);
}

class $$LoansTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LoansTable,
          Loan,
          $$LoansTableFilterComposer,
          $$LoansTableOrderingComposer,
          $$LoansTableAnnotationComposer,
          $$LoansTableCreateCompanionBuilder,
          $$LoansTableUpdateCompanionBuilder,
          (Loan, BaseReferences<_$AppDatabase, $LoansTable, Loan>),
          Loan,
          PrefetchHooks Function()
        > {
  $$LoansTableTableManager(_$AppDatabase db, $LoansTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$LoansTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$LoansTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () => $$LoansTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> lender = const Value.absent(),
                Value<String> accountNumber = const Value.absent(),
                Value<String> type = const Value.absent(),
                Value<int> principal = const Value.absent(),
                Value<int> outstanding = const Value.absent(),
                Value<int> rateBps = const Value.absent(),
                Value<int> tenureMonths = const Value.absent(),
                Value<int> emi = const Value.absent(),
                Value<int> startDate = const Value.absent(),
                Value<int?> emiDay = const Value.absent(),
                Value<String?> lastEmiMonth = const Value.absent(),
                Value<bool> closed = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
              }) => LoansCompanion(
                id: id,
                name: name,
                lender: lender,
                accountNumber: accountNumber,
                type: type,
                principal: principal,
                outstanding: outstanding,
                rateBps: rateBps,
                tenureMonths: tenureMonths,
                emi: emi,
                startDate: startDate,
                emiDay: emiDay,
                lastEmiMonth: lastEmiMonth,
                closed: closed,
                sortOrder: sortOrder,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String name,
                Value<String> lender = const Value.absent(),
                Value<String> accountNumber = const Value.absent(),
                Value<String> type = const Value.absent(),
                required int principal,
                required int outstanding,
                required int rateBps,
                required int tenureMonths,
                required int emi,
                required int startDate,
                Value<int?> emiDay = const Value.absent(),
                Value<String?> lastEmiMonth = const Value.absent(),
                Value<bool> closed = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
              }) => LoansCompanion.insert(
                id: id,
                name: name,
                lender: lender,
                accountNumber: accountNumber,
                type: type,
                principal: principal,
                outstanding: outstanding,
                rateBps: rateBps,
                tenureMonths: tenureMonths,
                emi: emi,
                startDate: startDate,
                emiDay: emiDay,
                lastEmiMonth: lastEmiMonth,
                closed: closed,
                sortOrder: sortOrder,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LoansTable, Loan>(table),
                  BaseReferences<_$AppDatabase, $LoansTable, Loan>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LoansTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LoansTable,
      Loan,
      $$LoansTableFilterComposer,
      $$LoansTableOrderingComposer,
      $$LoansTableAnnotationComposer,
      $$LoansTableCreateCompanionBuilder,
      $$LoansTableUpdateCompanionBuilder,
      (Loan, BaseReferences<_$AppDatabase, $LoansTable, Loan>),
      Loan,
      PrefetchHooks Function()
    >;
typedef $$EntriesTableCreateCompanionBuilder = EntriesCompanion Function({
  Value<int> id,
  required String kind,
  required int amount,
  Value<String?> fromType,
  Value<int?> fromId,
  Value<String?> toType,
  Value<int?> toId,
  required String category,
  Value<String?> merchant,
  Value<String?> note,
  required int at,
  Value<bool> twinned,
  Value<String> seenVia,
  Value<String?> ref,
  Value<String?> app,
  Value<String?> msgHash,
  Value<int?> interest,
  Value<String> source,
  Value<bool> applied,
  Value<bool> needsReview,
});
typedef $$EntriesTableUpdateCompanionBuilder = EntriesCompanion Function({
  Value<int> id,
  Value<String> kind,
  Value<int> amount,
  Value<String?> fromType,
  Value<int?> fromId,
  Value<String?> toType,
  Value<int?> toId,
  Value<String> category,
  Value<String?> merchant,
  Value<String?> note,
  Value<int> at,
  Value<bool> twinned,
  Value<String> seenVia,
  Value<String?> ref,
  Value<String?> app,
  Value<String?> msgHash,
  Value<int?> interest,
  Value<String> source,
  Value<bool> applied,
  Value<bool> needsReview,
});

class $$EntriesTableFilterComposer extends Composer<_$AppDatabase, $EntriesTable> {
  $$EntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get amount =>
      $composableBuilder(column: $table.amount, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get fromType =>
      $composableBuilder(column: $table.fromType, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get fromId =>
      $composableBuilder(column: $table.fromId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get toType =>
      $composableBuilder(column: $table.toType, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get toId =>
      $composableBuilder(column: $table.toId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get merchant =>
      $composableBuilder(column: $table.merchant, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get at =>
      $composableBuilder(column: $table.at, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get twinned =>
      $composableBuilder(column: $table.twinned, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get seenVia =>
      $composableBuilder(column: $table.seenVia, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get ref =>
      $composableBuilder(column: $table.ref, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get app =>
      $composableBuilder(column: $table.app, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get msgHash =>
      $composableBuilder(column: $table.msgHash, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get interest =>
      $composableBuilder(column: $table.interest, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get applied =>
      $composableBuilder(column: $table.applied, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get needsReview =>
      $composableBuilder(column: $table.needsReview, builder: (column) => ColumnFilters(column));
}

class $$EntriesTableOrderingComposer extends Composer<_$AppDatabase, $EntriesTable> {
  $$EntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get amount =>
      $composableBuilder(column: $table.amount, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get fromType =>
      $composableBuilder(column: $table.fromType, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get fromId =>
      $composableBuilder(column: $table.fromId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get toType =>
      $composableBuilder(column: $table.toType, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get toId =>
      $composableBuilder(column: $table.toId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get merchant =>
      $composableBuilder(column: $table.merchant, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get at =>
      $composableBuilder(column: $table.at, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get twinned =>
      $composableBuilder(column: $table.twinned, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get seenVia =>
      $composableBuilder(column: $table.seenVia, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get ref =>
      $composableBuilder(column: $table.ref, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get app =>
      $composableBuilder(column: $table.app, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get msgHash =>
      $composableBuilder(column: $table.msgHash, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get interest =>
      $composableBuilder(column: $table.interest, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get applied =>
      $composableBuilder(column: $table.applied, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get needsReview =>
      $composableBuilder(column: $table.needsReview, builder: (column) => ColumnOrderings(column));
}

class $$EntriesTableAnnotationComposer extends Composer<_$AppDatabase, $EntriesTable> {
  $$EntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id => $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<int> get amount =>
      $composableBuilder(column: $table.amount, builder: (column) => column);

  GeneratedColumn<String> get fromType =>
      $composableBuilder(column: $table.fromType, builder: (column) => column);

  GeneratedColumn<int> get fromId =>
      $composableBuilder(column: $table.fromId, builder: (column) => column);

  GeneratedColumn<String> get toType =>
      $composableBuilder(column: $table.toType, builder: (column) => column);

  GeneratedColumn<int> get toId =>
      $composableBuilder(column: $table.toId, builder: (column) => column);

  GeneratedColumn<String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);

  GeneratedColumn<String> get merchant =>
      $composableBuilder(column: $table.merchant, builder: (column) => column);

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);

  GeneratedColumn<int> get at => $composableBuilder(column: $table.at, builder: (column) => column);

  GeneratedColumn<bool> get twinned =>
      $composableBuilder(column: $table.twinned, builder: (column) => column);

  GeneratedColumn<String> get seenVia =>
      $composableBuilder(column: $table.seenVia, builder: (column) => column);

  GeneratedColumn<String> get ref =>
      $composableBuilder(column: $table.ref, builder: (column) => column);

  GeneratedColumn<String> get app =>
      $composableBuilder(column: $table.app, builder: (column) => column);

  GeneratedColumn<String> get msgHash =>
      $composableBuilder(column: $table.msgHash, builder: (column) => column);

  GeneratedColumn<int> get interest =>
      $composableBuilder(column: $table.interest, builder: (column) => column);

  GeneratedColumn<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);

  GeneratedColumn<bool> get applied =>
      $composableBuilder(column: $table.applied, builder: (column) => column);

  GeneratedColumn<bool> get needsReview =>
      $composableBuilder(column: $table.needsReview, builder: (column) => column);
}

class $$EntriesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $EntriesTable,
          Entry,
          $$EntriesTableFilterComposer,
          $$EntriesTableOrderingComposer,
          $$EntriesTableAnnotationComposer,
          $$EntriesTableCreateCompanionBuilder,
          $$EntriesTableUpdateCompanionBuilder,
          (Entry, BaseReferences<_$AppDatabase, $EntriesTable, Entry>),
          Entry,
          PrefetchHooks Function()
        > {
  $$EntriesTableTableManager(_$AppDatabase db, $EntriesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$EntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$EntriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$EntriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<int> amount = const Value.absent(),
                Value<String?> fromType = const Value.absent(),
                Value<int?> fromId = const Value.absent(),
                Value<String?> toType = const Value.absent(),
                Value<int?> toId = const Value.absent(),
                Value<String> category = const Value.absent(),
                Value<String?> merchant = const Value.absent(),
                Value<String?> note = const Value.absent(),
                Value<int> at = const Value.absent(),
                Value<bool> twinned = const Value.absent(),
                Value<String> seenVia = const Value.absent(),
                Value<String?> ref = const Value.absent(),
                Value<String?> app = const Value.absent(),
                Value<String?> msgHash = const Value.absent(),
                Value<int?> interest = const Value.absent(),
                Value<String> source = const Value.absent(),
                Value<bool> applied = const Value.absent(),
                Value<bool> needsReview = const Value.absent(),
              }) => EntriesCompanion(
                id: id,
                kind: kind,
                amount: amount,
                fromType: fromType,
                fromId: fromId,
                toType: toType,
                toId: toId,
                category: category,
                merchant: merchant,
                note: note,
                at: at,
                twinned: twinned,
                seenVia: seenVia,
                ref: ref,
                app: app,
                msgHash: msgHash,
                interest: interest,
                source: source,
                applied: applied,
                needsReview: needsReview,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String kind,
                required int amount,
                Value<String?> fromType = const Value.absent(),
                Value<int?> fromId = const Value.absent(),
                Value<String?> toType = const Value.absent(),
                Value<int?> toId = const Value.absent(),
                required String category,
                Value<String?> merchant = const Value.absent(),
                Value<String?> note = const Value.absent(),
                required int at,
                Value<bool> twinned = const Value.absent(),
                Value<String> seenVia = const Value.absent(),
                Value<String?> ref = const Value.absent(),
                Value<String?> app = const Value.absent(),
                Value<String?> msgHash = const Value.absent(),
                Value<int?> interest = const Value.absent(),
                Value<String> source = const Value.absent(),
                Value<bool> applied = const Value.absent(),
                Value<bool> needsReview = const Value.absent(),
              }) => EntriesCompanion.insert(
                id: id,
                kind: kind,
                amount: amount,
                fromType: fromType,
                fromId: fromId,
                toType: toType,
                toId: toId,
                category: category,
                merchant: merchant,
                note: note,
                at: at,
                twinned: twinned,
                seenVia: seenVia,
                ref: ref,
                app: app,
                msgHash: msgHash,
                interest: interest,
                source: source,
                applied: applied,
                needsReview: needsReview,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$EntriesTable, Entry>(table),
                  BaseReferences<_$AppDatabase, $EntriesTable, Entry>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$EntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $EntriesTable,
      Entry,
      $$EntriesTableFilterComposer,
      $$EntriesTableOrderingComposer,
      $$EntriesTableAnnotationComposer,
      $$EntriesTableCreateCompanionBuilder,
      $$EntriesTableUpdateCompanionBuilder,
      (Entry, BaseReferences<_$AppDatabase, $EntriesTable, Entry>),
      Entry,
      PrefetchHooks Function()
    >;
typedef $$SeenSmsTableCreateCompanionBuilder = SeenSmsCompanion Function({
  required String hash,
  required int at,
  Value<int> rowid,
});
typedef $$SeenSmsTableUpdateCompanionBuilder = SeenSmsCompanion Function({
  Value<String> hash,
  Value<int> at,
  Value<int> rowid,
});

class $$SeenSmsTableFilterComposer extends Composer<_$AppDatabase, $SeenSmsTable> {
  $$SeenSmsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get hash =>
      $composableBuilder(column: $table.hash, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get at =>
      $composableBuilder(column: $table.at, builder: (column) => ColumnFilters(column));
}

class $$SeenSmsTableOrderingComposer extends Composer<_$AppDatabase, $SeenSmsTable> {
  $$SeenSmsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get hash =>
      $composableBuilder(column: $table.hash, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get at =>
      $composableBuilder(column: $table.at, builder: (column) => ColumnOrderings(column));
}

class $$SeenSmsTableAnnotationComposer extends Composer<_$AppDatabase, $SeenSmsTable> {
  $$SeenSmsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get hash =>
      $composableBuilder(column: $table.hash, builder: (column) => column);

  GeneratedColumn<int> get at => $composableBuilder(column: $table.at, builder: (column) => column);
}

class $$SeenSmsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SeenSmsTable,
          SeenSm,
          $$SeenSmsTableFilterComposer,
          $$SeenSmsTableOrderingComposer,
          $$SeenSmsTableAnnotationComposer,
          $$SeenSmsTableCreateCompanionBuilder,
          $$SeenSmsTableUpdateCompanionBuilder,
          (SeenSm, BaseReferences<_$AppDatabase, $SeenSmsTable, SeenSm>),
          SeenSm,
          PrefetchHooks Function()
        > {
  $$SeenSmsTableTableManager(_$AppDatabase db, $SeenSmsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$SeenSmsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$SeenSmsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SeenSmsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> hash = const Value.absent(),
            Value<int> at = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => SeenSmsCompanion(hash: hash, at: at, rowid: rowid),
          createCompanionCallback: ({
            required String hash,
            required int at,
            Value<int> rowid = const Value.absent(),
          }) => SeenSmsCompanion.insert(hash: hash, at: at, rowid: rowid),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SeenSmsTable, SeenSm>(table),
                  BaseReferences<_$AppDatabase, $SeenSmsTable, SeenSm>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SeenSmsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SeenSmsTable,
      SeenSm,
      $$SeenSmsTableFilterComposer,
      $$SeenSmsTableOrderingComposer,
      $$SeenSmsTableAnnotationComposer,
      $$SeenSmsTableCreateCompanionBuilder,
      $$SeenSmsTableUpdateCompanionBuilder,
      (SeenSm, BaseReferences<_$AppDatabase, $SeenSmsTable, SeenSm>),
      SeenSm,
      PrefetchHooks Function()
    >;
typedef $$PrefsTableCreateCompanionBuilder = PrefsCompanion Function({
  required String key,
  required String value,
  Value<int> rowid,
});
typedef $$PrefsTableUpdateCompanionBuilder = PrefsCompanion Function({
  Value<String> key,
  Value<String> value,
  Value<int> rowid,
});

class $$PrefsTableFilterComposer extends Composer<_$AppDatabase, $PrefsTable> {
  $$PrefsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => ColumnFilters(column));
}

class $$PrefsTableOrderingComposer extends Composer<_$AppDatabase, $PrefsTable> {
  $$PrefsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => ColumnOrderings(column));
}

class $$PrefsTableAnnotationComposer extends Composer<_$AppDatabase, $PrefsTable> {
  $$PrefsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);
}

class $$PrefsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PrefsTable,
          Pref,
          $$PrefsTableFilterComposer,
          $$PrefsTableOrderingComposer,
          $$PrefsTableAnnotationComposer,
          $$PrefsTableCreateCompanionBuilder,
          $$PrefsTableUpdateCompanionBuilder,
          (Pref, BaseReferences<_$AppDatabase, $PrefsTable, Pref>),
          Pref,
          PrefetchHooks Function()
        > {
  $$PrefsTableTableManager(_$AppDatabase db, $PrefsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$PrefsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$PrefsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () => $$PrefsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> key = const Value.absent(),
            Value<String> value = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => PrefsCompanion(key: key, value: value, rowid: rowid),
          createCompanionCallback: ({
            required String key,
            required String value,
            Value<int> rowid = const Value.absent(),
          }) => PrefsCompanion.insert(key: key, value: value, rowid: rowid),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PrefsTable, Pref>(table),
                  BaseReferences<_$AppDatabase, $PrefsTable, Pref>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PrefsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PrefsTable,
      Pref,
      $$PrefsTableFilterComposer,
      $$PrefsTableOrderingComposer,
      $$PrefsTableAnnotationComposer,
      $$PrefsTableCreateCompanionBuilder,
      $$PrefsTableUpdateCompanionBuilder,
      (Pref, BaseReferences<_$AppDatabase, $PrefsTable, Pref>),
      Pref,
      PrefetchHooks Function()
    >;
typedef $$PeopleTableCreateCompanionBuilder = PeopleCompanion Function({
  Value<int> id,
  required String name,
  Value<String> phone,
  Value<String?> note,
  Value<bool> isMe,
  Value<bool> archived,
});
typedef $$PeopleTableUpdateCompanionBuilder = PeopleCompanion Function({
  Value<int> id,
  Value<String> name,
  Value<String> phone,
  Value<String?> note,
  Value<bool> isMe,
  Value<bool> archived,
});

class $$PeopleTableFilterComposer extends Composer<_$AppDatabase, $PeopleTable> {
  $$PeopleTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get phone =>
      $composableBuilder(column: $table.phone, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get isMe =>
      $composableBuilder(column: $table.isMe, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get archived =>
      $composableBuilder(column: $table.archived, builder: (column) => ColumnFilters(column));
}

class $$PeopleTableOrderingComposer extends Composer<_$AppDatabase, $PeopleTable> {
  $$PeopleTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get phone =>
      $composableBuilder(column: $table.phone, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get isMe =>
      $composableBuilder(column: $table.isMe, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get archived =>
      $composableBuilder(column: $table.archived, builder: (column) => ColumnOrderings(column));
}

class $$PeopleTableAnnotationComposer extends Composer<_$AppDatabase, $PeopleTable> {
  $$PeopleTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id => $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get phone =>
      $composableBuilder(column: $table.phone, builder: (column) => column);

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);

  GeneratedColumn<bool> get isMe =>
      $composableBuilder(column: $table.isMe, builder: (column) => column);

  GeneratedColumn<bool> get archived =>
      $composableBuilder(column: $table.archived, builder: (column) => column);
}

class $$PeopleTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PeopleTable,
          Person,
          $$PeopleTableFilterComposer,
          $$PeopleTableOrderingComposer,
          $$PeopleTableAnnotationComposer,
          $$PeopleTableCreateCompanionBuilder,
          $$PeopleTableUpdateCompanionBuilder,
          (Person, BaseReferences<_$AppDatabase, $PeopleTable, Person>),
          Person,
          PrefetchHooks Function()
        > {
  $$PeopleTableTableManager(_$AppDatabase db, $PeopleTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$PeopleTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$PeopleTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PeopleTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> phone = const Value.absent(),
                Value<String?> note = const Value.absent(),
                Value<bool> isMe = const Value.absent(),
                Value<bool> archived = const Value.absent(),
              }) => PeopleCompanion(
                id: id,
                name: name,
                phone: phone,
                note: note,
                isMe: isMe,
                archived: archived,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String name,
                Value<String> phone = const Value.absent(),
                Value<String?> note = const Value.absent(),
                Value<bool> isMe = const Value.absent(),
                Value<bool> archived = const Value.absent(),
              }) => PeopleCompanion.insert(
                id: id,
                name: name,
                phone: phone,
                note: note,
                isMe: isMe,
                archived: archived,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PeopleTable, Person>(table),
                  BaseReferences<_$AppDatabase, $PeopleTable, Person>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PeopleTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PeopleTable,
      Person,
      $$PeopleTableFilterComposer,
      $$PeopleTableOrderingComposer,
      $$PeopleTableAnnotationComposer,
      $$PeopleTableCreateCompanionBuilder,
      $$PeopleTableUpdateCompanionBuilder,
      (Person, BaseReferences<_$AppDatabase, $PeopleTable, Person>),
      Person,
      PrefetchHooks Function()
    >;
typedef $$SplitGroupsTableCreateCompanionBuilder = SplitGroupsCompanion Function({
  Value<int> id,
  required String name,
  Value<String> kind,
  Value<bool> simplify,
  Value<bool> archived,
  required int createdAt,
});
typedef $$SplitGroupsTableUpdateCompanionBuilder = SplitGroupsCompanion Function({
  Value<int> id,
  Value<String> name,
  Value<String> kind,
  Value<bool> simplify,
  Value<bool> archived,
  Value<int> createdAt,
});

class $$SplitGroupsTableFilterComposer extends Composer<_$AppDatabase, $SplitGroupsTable> {
  $$SplitGroupsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get simplify =>
      $composableBuilder(column: $table.simplify, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get archived =>
      $composableBuilder(column: $table.archived, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => ColumnFilters(column));
}

class $$SplitGroupsTableOrderingComposer extends Composer<_$AppDatabase, $SplitGroupsTable> {
  $$SplitGroupsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get simplify =>
      $composableBuilder(column: $table.simplify, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get archived =>
      $composableBuilder(column: $table.archived, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => ColumnOrderings(column));
}

class $$SplitGroupsTableAnnotationComposer extends Composer<_$AppDatabase, $SplitGroupsTable> {
  $$SplitGroupsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id => $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<bool> get simplify =>
      $composableBuilder(column: $table.simplify, builder: (column) => column);

  GeneratedColumn<bool> get archived =>
      $composableBuilder(column: $table.archived, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$SplitGroupsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SplitGroupsTable,
          SplitGroup,
          $$SplitGroupsTableFilterComposer,
          $$SplitGroupsTableOrderingComposer,
          $$SplitGroupsTableAnnotationComposer,
          $$SplitGroupsTableCreateCompanionBuilder,
          $$SplitGroupsTableUpdateCompanionBuilder,
          (SplitGroup, BaseReferences<_$AppDatabase, $SplitGroupsTable, SplitGroup>),
          SplitGroup,
          PrefetchHooks Function()
        > {
  $$SplitGroupsTableTableManager(_$AppDatabase db, $SplitGroupsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$SplitGroupsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$SplitGroupsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SplitGroupsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<bool> simplify = const Value.absent(),
                Value<bool> archived = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
              }) => SplitGroupsCompanion(
                id: id,
                name: name,
                kind: kind,
                simplify: simplify,
                archived: archived,
                createdAt: createdAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String name,
                Value<String> kind = const Value.absent(),
                Value<bool> simplify = const Value.absent(),
                Value<bool> archived = const Value.absent(),
                required int createdAt,
              }) => SplitGroupsCompanion.insert(
                id: id,
                name: name,
                kind: kind,
                simplify: simplify,
                archived: archived,
                createdAt: createdAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SplitGroupsTable, SplitGroup>(table),
                  BaseReferences<_$AppDatabase, $SplitGroupsTable, SplitGroup>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SplitGroupsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SplitGroupsTable,
      SplitGroup,
      $$SplitGroupsTableFilterComposer,
      $$SplitGroupsTableOrderingComposer,
      $$SplitGroupsTableAnnotationComposer,
      $$SplitGroupsTableCreateCompanionBuilder,
      $$SplitGroupsTableUpdateCompanionBuilder,
      (SplitGroup, BaseReferences<_$AppDatabase, $SplitGroupsTable, SplitGroup>),
      SplitGroup,
      PrefetchHooks Function()
    >;
typedef $$GroupMembersTableCreateCompanionBuilder = GroupMembersCompanion Function({
  required int groupId,
  required int personId,
  Value<int> rowid,
});
typedef $$GroupMembersTableUpdateCompanionBuilder = GroupMembersCompanion Function({
  Value<int> groupId,
  Value<int> personId,
  Value<int> rowid,
});

class $$GroupMembersTableFilterComposer extends Composer<_$AppDatabase, $GroupMembersTable> {
  $$GroupMembersTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get groupId =>
      $composableBuilder(column: $table.groupId, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get personId =>
      $composableBuilder(column: $table.personId, builder: (column) => ColumnFilters(column));
}

class $$GroupMembersTableOrderingComposer extends Composer<_$AppDatabase, $GroupMembersTable> {
  $$GroupMembersTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get groupId =>
      $composableBuilder(column: $table.groupId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get personId =>
      $composableBuilder(column: $table.personId, builder: (column) => ColumnOrderings(column));
}

class $$GroupMembersTableAnnotationComposer extends Composer<_$AppDatabase, $GroupMembersTable> {
  $$GroupMembersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get groupId =>
      $composableBuilder(column: $table.groupId, builder: (column) => column);

  GeneratedColumn<int> get personId =>
      $composableBuilder(column: $table.personId, builder: (column) => column);
}

class $$GroupMembersTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $GroupMembersTable,
          GroupMember,
          $$GroupMembersTableFilterComposer,
          $$GroupMembersTableOrderingComposer,
          $$GroupMembersTableAnnotationComposer,
          $$GroupMembersTableCreateCompanionBuilder,
          $$GroupMembersTableUpdateCompanionBuilder,
          (GroupMember, BaseReferences<_$AppDatabase, $GroupMembersTable, GroupMember>),
          GroupMember,
          PrefetchHooks Function()
        > {
  $$GroupMembersTableTableManager(_$AppDatabase db, $GroupMembersTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$GroupMembersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$GroupMembersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$GroupMembersTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> groupId = const Value.absent(),
            Value<int> personId = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => GroupMembersCompanion(groupId: groupId, personId: personId, rowid: rowid),
          createCompanionCallback: ({
            required int groupId,
            required int personId,
            Value<int> rowid = const Value.absent(),
          }) => GroupMembersCompanion.insert(groupId: groupId, personId: personId, rowid: rowid),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$GroupMembersTable, GroupMember>(table),
                  BaseReferences<_$AppDatabase, $GroupMembersTable, GroupMember>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$GroupMembersTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $GroupMembersTable,
      GroupMember,
      $$GroupMembersTableFilterComposer,
      $$GroupMembersTableOrderingComposer,
      $$GroupMembersTableAnnotationComposer,
      $$GroupMembersTableCreateCompanionBuilder,
      $$GroupMembersTableUpdateCompanionBuilder,
      (GroupMember, BaseReferences<_$AppDatabase, $GroupMembersTable, GroupMember>),
      GroupMember,
      PrefetchHooks Function()
    >;
typedef $$SplitBillsTableCreateCompanionBuilder = SplitBillsCompanion Function({
  Value<int> id,
  Value<int?> groupId,
  required String kind,
  required String title,
  required int amount,
  Value<String> category,
  Value<String> method,
  required int at,
  Value<String?> note,
  Value<int?> dueAt,
  Value<int?> entryId,
});
typedef $$SplitBillsTableUpdateCompanionBuilder = SplitBillsCompanion Function({
  Value<int> id,
  Value<int?> groupId,
  Value<String> kind,
  Value<String> title,
  Value<int> amount,
  Value<String> category,
  Value<String> method,
  Value<int> at,
  Value<String?> note,
  Value<int?> dueAt,
  Value<int?> entryId,
});

class $$SplitBillsTableFilterComposer extends Composer<_$AppDatabase, $SplitBillsTable> {
  $$SplitBillsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get groupId =>
      $composableBuilder(column: $table.groupId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get amount =>
      $composableBuilder(column: $table.amount, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get method =>
      $composableBuilder(column: $table.method, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get at =>
      $composableBuilder(column: $table.at, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get dueAt =>
      $composableBuilder(column: $table.dueAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get entryId =>
      $composableBuilder(column: $table.entryId, builder: (column) => ColumnFilters(column));
}

class $$SplitBillsTableOrderingComposer extends Composer<_$AppDatabase, $SplitBillsTable> {
  $$SplitBillsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get groupId =>
      $composableBuilder(column: $table.groupId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get amount =>
      $composableBuilder(column: $table.amount, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get method =>
      $composableBuilder(column: $table.method, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get at =>
      $composableBuilder(column: $table.at, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get dueAt =>
      $composableBuilder(column: $table.dueAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get entryId =>
      $composableBuilder(column: $table.entryId, builder: (column) => ColumnOrderings(column));
}

class $$SplitBillsTableAnnotationComposer extends Composer<_$AppDatabase, $SplitBillsTable> {
  $$SplitBillsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id => $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get groupId =>
      $composableBuilder(column: $table.groupId, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<int> get amount =>
      $composableBuilder(column: $table.amount, builder: (column) => column);

  GeneratedColumn<String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);

  GeneratedColumn<String> get method =>
      $composableBuilder(column: $table.method, builder: (column) => column);

  GeneratedColumn<int> get at => $composableBuilder(column: $table.at, builder: (column) => column);

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);

  GeneratedColumn<int> get dueAt =>
      $composableBuilder(column: $table.dueAt, builder: (column) => column);

  GeneratedColumn<int> get entryId =>
      $composableBuilder(column: $table.entryId, builder: (column) => column);
}

class $$SplitBillsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SplitBillsTable,
          SplitBill,
          $$SplitBillsTableFilterComposer,
          $$SplitBillsTableOrderingComposer,
          $$SplitBillsTableAnnotationComposer,
          $$SplitBillsTableCreateCompanionBuilder,
          $$SplitBillsTableUpdateCompanionBuilder,
          (SplitBill, BaseReferences<_$AppDatabase, $SplitBillsTable, SplitBill>),
          SplitBill,
          PrefetchHooks Function()
        > {
  $$SplitBillsTableTableManager(_$AppDatabase db, $SplitBillsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$SplitBillsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$SplitBillsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SplitBillsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int?> groupId = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<int> amount = const Value.absent(),
                Value<String> category = const Value.absent(),
                Value<String> method = const Value.absent(),
                Value<int> at = const Value.absent(),
                Value<String?> note = const Value.absent(),
                Value<int?> dueAt = const Value.absent(),
                Value<int?> entryId = const Value.absent(),
              }) => SplitBillsCompanion(
                id: id,
                groupId: groupId,
                kind: kind,
                title: title,
                amount: amount,
                category: category,
                method: method,
                at: at,
                note: note,
                dueAt: dueAt,
                entryId: entryId,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int?> groupId = const Value.absent(),
                required String kind,
                required String title,
                required int amount,
                Value<String> category = const Value.absent(),
                Value<String> method = const Value.absent(),
                required int at,
                Value<String?> note = const Value.absent(),
                Value<int?> dueAt = const Value.absent(),
                Value<int?> entryId = const Value.absent(),
              }) => SplitBillsCompanion.insert(
                id: id,
                groupId: groupId,
                kind: kind,
                title: title,
                amount: amount,
                category: category,
                method: method,
                at: at,
                note: note,
                dueAt: dueAt,
                entryId: entryId,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SplitBillsTable, SplitBill>(table),
                  BaseReferences<_$AppDatabase, $SplitBillsTable, SplitBill>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SplitBillsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SplitBillsTable,
      SplitBill,
      $$SplitBillsTableFilterComposer,
      $$SplitBillsTableOrderingComposer,
      $$SplitBillsTableAnnotationComposer,
      $$SplitBillsTableCreateCompanionBuilder,
      $$SplitBillsTableUpdateCompanionBuilder,
      (SplitBill, BaseReferences<_$AppDatabase, $SplitBillsTable, SplitBill>),
      SplitBill,
      PrefetchHooks Function()
    >;
typedef $$SplitSharesTableCreateCompanionBuilder = SplitSharesCompanion Function({
  required int billId,
  required int personId,
  Value<int> paid,
  Value<int> owed,
  Value<int?> input,
  Value<int> rowid,
});
typedef $$SplitSharesTableUpdateCompanionBuilder = SplitSharesCompanion Function({
  Value<int> billId,
  Value<int> personId,
  Value<int> paid,
  Value<int> owed,
  Value<int?> input,
  Value<int> rowid,
});

class $$SplitSharesTableFilterComposer extends Composer<_$AppDatabase, $SplitSharesTable> {
  $$SplitSharesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get billId =>
      $composableBuilder(column: $table.billId, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get personId =>
      $composableBuilder(column: $table.personId, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get paid =>
      $composableBuilder(column: $table.paid, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get owed =>
      $composableBuilder(column: $table.owed, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get input =>
      $composableBuilder(column: $table.input, builder: (column) => ColumnFilters(column));
}

class $$SplitSharesTableOrderingComposer extends Composer<_$AppDatabase, $SplitSharesTable> {
  $$SplitSharesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get billId =>
      $composableBuilder(column: $table.billId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get personId =>
      $composableBuilder(column: $table.personId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get paid =>
      $composableBuilder(column: $table.paid, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get owed =>
      $composableBuilder(column: $table.owed, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get input =>
      $composableBuilder(column: $table.input, builder: (column) => ColumnOrderings(column));
}

class $$SplitSharesTableAnnotationComposer extends Composer<_$AppDatabase, $SplitSharesTable> {
  $$SplitSharesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get billId =>
      $composableBuilder(column: $table.billId, builder: (column) => column);

  GeneratedColumn<int> get personId =>
      $composableBuilder(column: $table.personId, builder: (column) => column);

  GeneratedColumn<int> get paid =>
      $composableBuilder(column: $table.paid, builder: (column) => column);

  GeneratedColumn<int> get owed =>
      $composableBuilder(column: $table.owed, builder: (column) => column);

  GeneratedColumn<int> get input =>
      $composableBuilder(column: $table.input, builder: (column) => column);
}

class $$SplitSharesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SplitSharesTable,
          SplitShare,
          $$SplitSharesTableFilterComposer,
          $$SplitSharesTableOrderingComposer,
          $$SplitSharesTableAnnotationComposer,
          $$SplitSharesTableCreateCompanionBuilder,
          $$SplitSharesTableUpdateCompanionBuilder,
          (SplitShare, BaseReferences<_$AppDatabase, $SplitSharesTable, SplitShare>),
          SplitShare,
          PrefetchHooks Function()
        > {
  $$SplitSharesTableTableManager(_$AppDatabase db, $SplitSharesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$SplitSharesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$SplitSharesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SplitSharesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> billId = const Value.absent(),
                Value<int> personId = const Value.absent(),
                Value<int> paid = const Value.absent(),
                Value<int> owed = const Value.absent(),
                Value<int?> input = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SplitSharesCompanion(
                billId: billId,
                personId: personId,
                paid: paid,
                owed: owed,
                input: input,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required int billId,
                required int personId,
                Value<int> paid = const Value.absent(),
                Value<int> owed = const Value.absent(),
                Value<int?> input = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SplitSharesCompanion.insert(
                billId: billId,
                personId: personId,
                paid: paid,
                owed: owed,
                input: input,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SplitSharesTable, SplitShare>(table),
                  BaseReferences<_$AppDatabase, $SplitSharesTable, SplitShare>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SplitSharesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SplitSharesTable,
      SplitShare,
      $$SplitSharesTableFilterComposer,
      $$SplitSharesTableOrderingComposer,
      $$SplitSharesTableAnnotationComposer,
      $$SplitSharesTableCreateCompanionBuilder,
      $$SplitSharesTableUpdateCompanionBuilder,
      (SplitShare, BaseReferences<_$AppDatabase, $SplitSharesTable, SplitShare>),
      SplitShare,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$BanksTableTableManager get banks => $$BanksTableTableManager(_db, _db.banks);
  $$CreditCardsTableTableManager get creditCards =>
      $$CreditCardsTableTableManager(_db, _db.creditCards);
  $$FundsTableTableManager get funds => $$FundsTableTableManager(_db, _db.funds);
  $$StocksTableTableManager get stocks => $$StocksTableTableManager(_db, _db.stocks);
  $$LoansTableTableManager get loans => $$LoansTableTableManager(_db, _db.loans);
  $$EntriesTableTableManager get entries => $$EntriesTableTableManager(_db, _db.entries);
  $$SeenSmsTableTableManager get seenSms => $$SeenSmsTableTableManager(_db, _db.seenSms);
  $$PrefsTableTableManager get prefs => $$PrefsTableTableManager(_db, _db.prefs);
  $$PeopleTableTableManager get people => $$PeopleTableTableManager(_db, _db.people);
  $$SplitGroupsTableTableManager get splitGroups =>
      $$SplitGroupsTableTableManager(_db, _db.splitGroups);
  $$GroupMembersTableTableManager get groupMembers =>
      $$GroupMembersTableTableManager(_db, _db.groupMembers);
  $$SplitBillsTableTableManager get splitBills =>
      $$SplitBillsTableTableManager(_db, _db.splitBills);
  $$SplitSharesTableTableManager get splitShares =>
      $$SplitSharesTableTableManager(_db, _db.splitShares);
}
