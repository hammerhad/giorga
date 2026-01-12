import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/services/auth_service.dart';

enum LeaderboardType { daily, weekly, allTime }

class LeaderboardEntry {
  final int rank;
  final String odUserId;
  final String displayName;
  final String? avatarUrl;
  final int footballPoints;
  final int slotPoints;
  final int totalPoints;

  const LeaderboardEntry({
    required this.rank,
    required this.odUserId,
    required this.displayName,
    this.avatarUrl,
    required this.footballPoints,
    required this.slotPoints,
    required this.totalPoints,
  });

  String get odId => odUserId;
  String get userId => odUserId;

  factory LeaderboardEntry.fromMap(Map<String, dynamic> map, int rank) {
    return LeaderboardEntry(
      rank: rank,
      odUserId: map['userId'] ?? '',
      displayName: map['displayName'] ?? '',
      avatarUrl: map['avatarUrl'],
      footballPoints: map['footballPoints'] ?? 0,
      slotPoints: map['slotPoints'] ?? 0,
      totalPoints: map['totalPoints'] ?? 0,
    );
  }
}

final leaderboardProvider = StreamProvider.family<List<LeaderboardEntry>, LeaderboardType>((ref, type) {
  final firestore = ref.watch(firestoreProvider);

  String docId;
  switch (type) {
    case LeaderboardType.daily:
      docId = 'daily_${DateFormat('yyyyMMdd').format(DateTime.now())}';
      break;
    case LeaderboardType.weekly:
      final now = DateTime.now();
      final weekNumber = ((now.difference(DateTime(now.year, 1, 1)).inDays) / 7).ceil();
      docId = 'weekly_${now.year}${weekNumber.toString().padLeft(2, '0')}';
      break;
    case LeaderboardType.allTime:
      docId = 'alltime';
      break;
  }

  return firestore
      .collection('leaderboards')
      .doc(docId)
      .snapshots()
      .map((doc) {
    if (!doc.exists) return <LeaderboardEntry>[];

    final data = doc.data()!;
    final entries = data['entries'] as List<dynamic>? ?? [];

    return entries.asMap().entries.map((entry) {
      return LeaderboardEntry.fromMap(
        entry.value as Map<String, dynamic>,
        entry.key + 1,
      );
    }).toList();
  });
});
