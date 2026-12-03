class InasxUronProfile {
  const InasxUronProfile({
    required this.id,
    required this.idInasx,
    required this.idPub,
    required this.inx,
    required this.stamp,
    required this.flags,
    this.keywords,
    this.createdAt,
    this.updatedAt,
  });

  final int id;
  final String idInasx;
  final String idPub;
  final double inx;
  final int stamp;
  final int flags;
  final String? keywords;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory InasxUronProfile.fromMap(Map<String, dynamic> r) {
    int toInt(dynamic v, {int fallback = 0}) {
      if (v is int) return v;
      if (v is num) return v.toInt();
      return int.tryParse('${v ?? ''}') ?? fallback;
    }

    double toDouble(dynamic v, {double fallback = 0.0}) {
      if (v is double) return v;
      if (v is num) return v.toDouble();
      return double.tryParse('${v ?? ''}') ?? fallback;
    }

    DateTime? parseTs(dynamic v) {
      if (v == null || '${v}'.isEmpty) return null;
      if (v is DateTime) return v;
      return DateTime.tryParse('$v');
    }

    return InasxUronProfile(
      id: toInt(r['id']),
      idInasx: '${r['id_inasx'] ?? ''}',
      idPub: '${r['id_pub'] ?? ''}',
      inx: toDouble(r['inx']),
      stamp: toInt(r['stamp']),
      flags: toInt(r['flags'], fallback: 1),
      keywords: r['keywords']?.toString(),
      createdAt: parseTs(r['created_at']),
      updatedAt: parseTs(r['updated_at']),
    );
  }
}

class InasxMetrics {
  const InasxMetrics({
    required this.id,
    required this.emittedProof,
    required this.emittedReserve,
    required this.burned,
    required this.supply,
    required this.moved,
    required this.capUnits,
    this.updatedAt,
  });

  final int id;
  final String emittedProof;
  final String emittedReserve;
  final String burned;
  final String supply;
  final String moved;
  final String capUnits;
  final DateTime? updatedAt;

  factory InasxMetrics.fromMap(Map<String, dynamic> r) {
    return InasxMetrics(
      id: r['id'] is int ? r['id'] as int : int.tryParse('${r['id']}') ?? 1,
      emittedProof: '${r['emitted_proof'] ?? '0'}',
      emittedReserve: '${r['emitted_reserve'] ?? '0'}',
      burned: '${r['burned'] ?? '0'}',
      supply: '${r['supply'] ?? '0'}',
      moved: '${r['moved'] ?? '0'}',
      capUnits: '${r['cap_units'] ?? '0'}',
      updatedAt: r['updated_at'] != null
          ? DateTime.tryParse('${r['updated_at']}')
          : null,
    );
  }
}

class InasxExtEntry {
  const InasxExtEntry({
    required this.id,
    required this.ownerId,
    required this.txType,
    required this.amount,
    required this.peerId,
    required this.txId,
    required this.timestamp,
    this.createdAt,
  });

  final int id;
  final String ownerId;
  final String txType;
  final double amount;
  final String peerId;
  final int txId;
  final int timestamp;
  final DateTime? createdAt;

  factory InasxExtEntry.fromMap(Map<String, dynamic> r) {
    int toInt(dynamic v) {
      if (v is int) return v;
      if (v is num) return v.toInt();
      return int.tryParse('${v ?? ''}') ?? 0;
    }

    double toDouble(dynamic v) {
      if (v is double) return v;
      if (v is num) return v.toDouble();
      return double.tryParse('${v ?? ''}') ?? 0.0;
    }

    return InasxExtEntry(
      id: toInt(r['id']),
      ownerId: '${r['owner_id'] ?? ''}',
      txType: '${r['tx_type'] ?? ''}',
      amount: toDouble(r['amount']),
      peerId: '${r['peer_id'] ?? ''}',
      txId: toInt(r['tx_id']),
      timestamp: toInt(r['timestamp']),
      createdAt: r['created_at'] != null
          ? DateTime.tryParse('${r['created_at']}')
          : null,
    );
  }
}

class InasxMineEntry {
  const InasxMineEntry({
    required this.id,
    required this.targetId,
    required this.actionHash,
    required this.clientSeed,
    required this.reward,
    required this.status,
    this.createdAt,
  });

  final int id;
  final String targetId;
  final String actionHash;
  final String clientSeed;
  final double reward;
  final String status;
  final DateTime? createdAt;

  factory InasxMineEntry.fromMap(Map<String, dynamic> r) {
    int toInt(dynamic v) {
      if (v is int) return v;
      if (v is num) return v.toInt();
      return int.tryParse('${v ?? ''}') ?? 0;
    }

    double toDouble(dynamic v) {
      if (v is double) return v;
      if (v is num) return v.toDouble();
      return double.tryParse('${v ?? ''}') ?? 0.0;
    }

    return InasxMineEntry(
      id: toInt(r['id']),
      targetId: '${r['target_id'] ?? ''}',
      actionHash: '${r['action_hash'] ?? ''}',
      clientSeed: '${r['client_seed'] ?? ''}',
      reward: toDouble(r['reward']),
      status: '${r['status'] ?? 'VALIDATED'}',
      createdAt: r['created_at'] != null
          ? DateTime.tryParse('${r['created_at']}')
          : null,
    );
  }
}

class InasxSnapshot {
  const InasxSnapshot({
    this.profile,
    this.metrics,
    this.extEntries = const [],
    this.mineEntries = const [],
  });

  final InasxUronProfile? profile;
  final InasxMetrics? metrics;
  final List<InasxExtEntry> extEntries;
  final List<InasxMineEntry> mineEntries;
}
