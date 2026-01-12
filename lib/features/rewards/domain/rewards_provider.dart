import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/auth_service.dart';

class Reward {
  final String id;
  final String name;
  final String description;
  final String imageUrl;
  final String category;
  final int pointsCost;
  final bool isActive;
  final int? stockRemaining;

  const Reward({
    required this.id,
    required this.name,
    required this.description,
    required this.imageUrl,
    required this.category,
    required this.pointsCost,
    required this.isActive,
    this.stockRemaining,
  });

  factory Reward.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return Reward(
      id: doc.id,
      name: data['name'] ?? '',
      description: data['description'] ?? '',
      imageUrl: data['imageUrl'] ?? '',
      category: data['category'] ?? 'MERCH',
      pointsCost: data['pointsCost'] ?? 0,
      isActive: data['isActive'] ?? true,
      stockRemaining: data['stockRemaining'],
    );
  }
}

final rewardsProvider = StreamProvider<List<Reward>>((ref) {
  final firestore = ref.watch(firestoreProvider);

  return firestore
      .collection('rewards')
      .where('isActive', isEqualTo: true)
      .orderBy('pointsCost')
      .snapshots()
      .map((snap) => snap.docs.map((d) => Reward.fromFirestore(d)).toList());
});

final rewardsServiceProvider = Provider((ref) => RewardsService(ref));

class RewardsService {
  final Ref _ref;

  RewardsService(this._ref);

  FirebaseFirestore get _firestore => _ref.read(firestoreProvider);

  Future<void> redeemReward(String rewardId) async {
    final user = _ref.read(currentUserProvider).valueOrNull;
    if (user == null) throw Exception('Not authenticated');

    // Get reward details
    final rewardDoc = await _firestore.collection('rewards').doc(rewardId).get();
    if (!rewardDoc.exists) throw Exception('Reward not found');

    final reward = Reward.fromFirestore(rewardDoc);

    if (!reward.isActive) throw Exception('Reward no longer available');
    if (reward.stockRemaining != null && reward.stockRemaining! <= 0) {
      throw Exception('Out of stock');
    }
    if (user.availablePoints < reward.pointsCost) {
      throw Exception('Insufficient points');
    }

    final batch = _firestore.batch();

    // Deduct points
    batch.update(_firestore.collection('users').doc(user.id), {
      'availablePoints': FieldValue.increment(-reward.pointsCost),
      'updatedAt': FieldValue.serverTimestamp(),
    });

    // Update stock if applicable
    if (reward.stockRemaining != null) {
      batch.update(_firestore.collection('rewards').doc(rewardId), {
        'stockRemaining': FieldValue.increment(-1),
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
        'type': 'REWARD_REDEMPTION',
        'amount': -reward.pointsCost,
        'balance': user.availablePoints - reward.pointsCost,
        'description': 'Redeemed: ${reward.name}',
        'referenceId': rewardId,
        'createdAt': FieldValue.serverTimestamp(),
      },
    );

    // Create redemption record
    batch.set(_firestore.collection('redemptions').doc(), {
      'userId': user.id,
      'userEmail': user.email,
      'userDisplayName': user.displayName,
      'rewardId': rewardId,
      'rewardName': reward.name,
      'pointsCost': reward.pointsCost,
      'status': 'PROCESSING',
      'createdAt': FieldValue.serverTimestamp(),
    });

    await batch.commit();
  }
}
