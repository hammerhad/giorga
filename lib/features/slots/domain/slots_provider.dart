import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/auth_service.dart';

final slotsServiceProvider = Provider((ref) => SlotsService(ref));

class SlotsService {
  final Ref _ref;

  SlotsService(this._ref);

  FirebaseFirestore get _firestore => _ref.read(firestoreProvider);

  Future<void> decrementSpin() async {
    final user = _ref.read(currentUserProvider).valueOrNull;
    if (user == null) return;

    await _firestore.collection('users').doc(user.id).update({
      'dailySpinsRemaining': FieldValue.increment(-1),
      'stats.totalSpins': FieldValue.increment(1),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> recordWin(int amount) async {
    final user = _ref.read(currentUserProvider).valueOrNull;
    if (user == null) return;

    final batch = _firestore.batch();

    // Update user points
    batch.update(_firestore.collection('users').doc(user.id), {
      'availablePoints': FieldValue.increment(amount),
      'totalPoints': FieldValue.increment(amount),
      'slotPoints': FieldValue.increment(amount),
      'updatedAt': FieldValue.serverTimestamp(),
    });

    // Check for biggest win
    if (amount > user.stats.biggestSlotWin) {
      batch.update(_firestore.collection('users').doc(user.id), {
        'stats.biggestSlotWin': amount,
      });
    }

    // Record transaction
    batch.set(
      _firestore
          .collection('users')
          .doc(user.id)
          .collection('transactions')
          .doc(),
      {
        'type': 'SLOT_WIN',
        'amount': amount,
        'balance': user.availablePoints + amount,
        'description': 'Slot win',
        'referenceId': null,
        'createdAt': FieldValue.serverTimestamp(),
      },
    );

    await batch.commit();
  }

  Future<void> buyBonus() async {
    final user = _ref.read(currentUserProvider).valueOrNull;
    if (user == null) return;

    const bonusCost = 1000;
    if (user.availablePoints < bonusCost) {
      throw Exception('Insufficient points');
    }

    final batch = _firestore.batch();

    // Deduct points
    batch.update(_firestore.collection('users').doc(user.id), {
      'availablePoints': FieldValue.increment(-bonusCost),
      'updatedAt': FieldValue.serverTimestamp(),
    });

    // Record transaction
    batch.set(
      _firestore
          .collection('users')
          .doc(user.id)
          .collection('transactions')
          .doc(),
      {
        'type': 'BONUS_SPIN',
        'amount': -bonusCost,
        'balance': user.availablePoints - bonusCost,
        'description': 'Buy bonus - 10 free spins',
        'referenceId': null,
        'createdAt': FieldValue.serverTimestamp(),
      },
    );

    await batch.commit();
  }
}
