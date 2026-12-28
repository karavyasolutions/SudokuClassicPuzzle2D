import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

/// Coin rules in one place.
class CoinRules {
  /// Coins credited once per account (new players, and existing players once).
  static const int welcomeBonus = 50;

  /// Coins spent for each new hint.
  static const int hintCost = 10;

  /// How many transactions are kept on the device (oldest are dropped first).
  static const int historyLimit = 200;
}

/// Why the balance changed.
enum CoinTxType {
  welcomeBonus('Welcome bonus'),
  hint('Hint used'),
  rewardedAd('Rewarded ad'),

  /// No longer given. Kept so old entries still show in the coin history.
  puzzleReward('Puzzle solved'),

  reset('Statistics reset');

  const CoinTxType(this.label);
  final String label;
}

/// One change to the coin balance.
class CoinTransaction {
  const CoinTransaction({
    required this.id,
    required this.type,
    required this.amount,
    required this.balanceBefore,
    required this.balanceAfter,
    required this.at,
  });

  /// Unique id (time-based + random), ready to send to a server later.
  final String id;
  final CoinTxType type;

  /// Signed change: +50, -10, +10 ...
  final int amount;
  final int balanceBefore;
  final int balanceAfter;
  final DateTime at;

  Map<String, dynamic> toJson() => {
    'id': id,
    'type': type.name,
    'amount': amount,
    'before': balanceBefore,
    'after': balanceAfter,
    'at': at.toIso8601String(),
  };

  static CoinTransaction? fromJson(Map<String, dynamic> j) {
    final type = CoinTxType.values.where((t) => t.name == j['type']).firstOrNull;
    final at = DateTime.tryParse(j['at'] as String? ?? '');
    if (type == null || at == null) return null;
    return CoinTransaction(
      id: j['id'] as String? ?? '',
      type: type,
      amount: (j['amount'] as num?)?.toInt() ?? 0,
      balanceBefore: (j['before'] as num?)?.toInt() ?? 0,
      balanceAfter: (j['after'] as num?)?.toInt() ?? 0,
      at: at,
    );
  }
}

/// The player's coin balance and its history, saved on the device.
///
/// Every change goes through [credit] or [trySpend], so the balance can never
/// go negative and every change is recorded. There is no backend yet: when one
/// is added, these two methods are the place to call it (the server should be
/// the one that decides rewards; a balance kept on the phone can be tampered
/// with).
class CoinWallet {
  CoinWallet(this._prefs);

  static const _kBalance = 'coins';
  static const _kHistory = 'coinHistory';
  static const _kWelcomeGiven = 'coinWelcomeBonusGiven';

  final SharedPreferences _prefs;
  final Random _rng = Random();

  int _balance = 0;
  final List<CoinTransaction> _history = [];

  int get balance => _balance;

  /// Newest first.
  List<CoinTransaction> get history => List.unmodifiable(_history.reversed);

  bool canAfford(int cost) => cost >= 0 && _balance >= cost;

  /// Reads the saved balance and history, then grants the welcome bonus if
  /// this account has never had it (existing balances are kept and topped up).
  void load() {
    _balance = max(0, _prefs.getInt(_kBalance) ?? 0);
    _history.clear();
    try {
      final raw = _prefs.getString(_kHistory);
      if (raw != null) {
        for (final x in jsonDecode(raw) as List) {
          final tx = CoinTransaction.fromJson((x as Map).cast<String, dynamic>());
          if (tx != null) _history.add(tx);
        }
      }
    } catch (_) {
      // A damaged history must never block the game or the balance.
    }
    if (!(_prefs.getBool(_kWelcomeGiven) ?? false)) {
      // Flag first, so a crash right after can never grant it twice.
      _prefs.setBool(_kWelcomeGiven, true);
      credit(CoinRules.welcomeBonus, CoinTxType.welcomeBonus);
    }
  }

  /// Adds [amount] (> 0) coins. Returns the transaction, or null if ignored.
  /// Only a confirmed rewarded ad (and the one-time welcome bonus) may add
  /// coins; any other reason is refused.
  CoinTransaction? credit(int amount, CoinTxType type) {
    if (amount <= 0) return null;
    if (type != CoinTxType.rewardedAd && type != CoinTxType.welcomeBonus) return null;
    return _apply(amount, type);
  }

  /// Takes [cost] coins only if the balance covers it. Returns null (and
  /// changes nothing) when it does not, so the balance never goes negative.
  CoinTransaction? trySpend(int cost, CoinTxType type) {
    if (cost <= 0 || !canAfford(cost)) return null;
    return _apply(-cost, type);
  }

  /// Sets the balance to zero (used by "Reset statistics"); recorded too.
  void resetToZero() {
    if (_balance == 0) return;
    _apply(-_balance, CoinTxType.reset);
  }

  CoinTransaction _apply(int delta, CoinTxType type) {
    final before = _balance;
    final after = max(0, before + delta);
    _balance = after;
    final now = DateTime.now();
    final tx = CoinTransaction(
      id: '${now.microsecondsSinceEpoch.toRadixString(36)}-${_rng.nextInt(1 << 32).toRadixString(36)}',
      type: type,
      amount: after - before,
      balanceBefore: before,
      balanceAfter: after,
      at: now,
    );
    _history.add(tx);
    if (_history.length > CoinRules.historyLimit) {
      _history.removeRange(0, _history.length - CoinRules.historyLimit);
    }
    _prefs.setInt(_kBalance, _balance);
    _prefs.setString(_kHistory, jsonEncode([for (final t in _history) t.toJson()]));
    return tx;
  }
}
