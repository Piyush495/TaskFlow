import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SubscriptionState {
  final String deviceId;
  final DateTime trialStart;
  final DateTime? paidThrough;

  const SubscriptionState({
    required this.deviceId,
    required this.trialStart,
    required this.paidThrough,
  });

  static const trialDuration = Duration(hours: 48);

  bool get isInTrial =>
      DateTime.now().difference(trialStart) < trialDuration;

  bool get isPaidActive {
    final paid = paidThrough;
    if (paid == null) return false;
    return !DateTime.now().isAfter(paid);
  }

  bool get isPremium => isPaidActive;

  Duration get trialRemaining {
    final end = trialStart.add(trialDuration);
    final remaining = end.difference(DateTime.now());
    return remaining.isNegative ? Duration.zero : remaining;
  }

  String userIdForPlan(SubscriptionPlan plan) {
    final now = DateTime.now();
    final mm = now.month.toString().padLeft(2, '0');
    switch (plan) {
      case SubscriptionPlan.monthly:
        return '$deviceId-${now.year}-$mm';
      case SubscriptionPlan.yearly:
        return '$deviceId-yr-${now.year}-$mm';
    }
  }
}

enum SubscriptionPlan { monthly, yearly }

class SubscriptionService {
  static const _kDeviceId = 'subscription.device_id';
  static const _kTrialStart = 'subscription.trial_start';
  static const _kPaidThrough = 'subscription.paid_through';

  Future<SubscriptionState> load() async {
    final prefs = await SharedPreferences.getInstance();

    var deviceId = prefs.getString(_kDeviceId);
    if (deviceId == null) {
      deviceId = _generateDeviceId();
      await prefs.setString(_kDeviceId, deviceId);
    }

    var trialStart = _readDate(prefs, _kTrialStart);
    if (trialStart == null) {
      trialStart = DateTime.now();
      await prefs.setString(_kTrialStart, trialStart.toIso8601String());
    }

    return SubscriptionState(
      deviceId: deviceId,
      trialStart: trialStart,
      paidThrough: _readDate(prefs, _kPaidThrough),
    );
  }

  Future<SubscriptionState> markPaid(SubscriptionPlan plan) async {
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now();
    final until = switch (plan) {
      SubscriptionPlan.monthly =>
        DateTime(now.year, now.month + 1, 0, 23, 59, 59),
      SubscriptionPlan.yearly => now.add(const Duration(days: 365)),
    };
    final existing = _readDate(prefs, _kPaidThrough);
    final newExpiry = (existing != null && existing.isAfter(until))
        ? existing
        : until;
    await prefs.setString(_kPaidThrough, newExpiry.toIso8601String());
    return load();
  }

  DateTime? _readDate(SharedPreferences prefs, String key) {
    final raw = prefs.getString(key);
    if (raw == null) return null;
    try {
      return DateTime.parse(raw);
    } catch (e) {
      debugPrint('SubscriptionService: failed to parse $key=$raw: $e');
      return null;
    }
  }

  String _generateDeviceId() {
    final r = Random.secure();
    final ms = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
    final rand =
        List.generate(12, (_) => r.nextInt(36).toRadixString(36)).join();
    return 'tf-$ms-$rand';
  }
}
