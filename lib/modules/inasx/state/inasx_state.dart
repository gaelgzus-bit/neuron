import 'package:flutter/foundation.dart';

import '../models/inasx_models.dart';
import '../provider/inasx_repository.dart';

class InasxState extends ChangeNotifier {
  InasxState({required InasxRepository repository}) : _repository = repository;

  final InasxRepository _repository;

  InasxUronProfile? _profile;
  InasxMetrics? _metrics;
  List<InasxExtEntry> _extEntries = [];
  List<InasxMineEntry> _mineEntries = [];

  InasxUronProfile? get profile => _profile;
  InasxMetrics? get metrics => _metrics;
  List<InasxExtEntry> get extEntries => _extEntries;
  List<InasxMineEntry> get mineEntries => _mineEntries;

  String get idInasx => _profile?.idInasx ?? '';
  double get balance => _profile?.inx ?? 0.0;

  bool loading = false;
  String? error;

  int _selectedTab = 0;
  int get selectedTab => _selectedTab;

  void selectTab(int index) {
    if (index < 0 || index > 3 || index == _selectedTab) return;
    _selectedTab = index;
    notifyListeners();
  }

  Future<void> load() async {
    loading = true;
    error = null;
    notifyListeners();

    try {
      final snapshot = await _repository.fetchInasxSnapshot();
      _profile = snapshot.profile;
      _metrics = snapshot.metrics;
      _extEntries = snapshot.extEntries;
      _mineEntries = snapshot.mineEntries;
    } catch (e) {
      error = e.toString();
      _profile = null;
      _metrics = null;
      _extEntries = [];
      _mineEntries = [];
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> submitTransfer({
    required String peerId,
    required String amount,
    String txType = 'transfer',
  }) async {
    // FreeMarket NÃO deve usar isto. Compra = createFmOrder.
    await _repository.submitTransfer(
      idInasx: idInasx,
      peerId: peerId,
      amount: amount,
      txType: txType,
    );
    await load();
  }

  /// Compra FreeMarket: grava fm_order + moneyorder (custody) no cache.
  /// O comprador vem da sessão Inasx no PHP; buyer aqui é validação local.
  Future<Map<String, dynamic>> createFmOrder({
    required String fmExt,
    required String inasxExt,
    required String idaction,
    required String value,
    String buyer = '',
    String seller = '',
    String kind = 'objah',
    String deliverTo = '',
    String giftPost = '',
  }) async {
    final result = await _repository.createFmOrder(
      fmExt: fmExt,
      inasxExt: inasxExt,
      idaction: idaction,
      value: value,
      buyer: buyer,
      seller: seller,
      kind: kind,
      deliverTo: deliverTo,
      giftPost: giftPost,
    );
    // Saldo pode ter sido reservado via moneyorder; recarrega snapshot.
    await load();
    return result;
  }

  Future<Map<String, dynamic>> getFmOrder(String fmExt) async {
    return _repository.getFmOrder(fmExt);
  }

  Future<String> resolveIdInx(String idPub) async {
    return _repository.resolveIdInx(idPub);
  }

  Future<void> recordMine({
    required String targetId,
    required String actionHash,
    required String clientSeed,
    required String reward,
    String status = 'VALIDATED',
  }) async {
    await _repository.recordMine(
      targetId: targetId,
      actionHash: actionHash,
      clientSeed: clientSeed,
      reward: reward,
      status: status,
    );
    await load();
  }
}
