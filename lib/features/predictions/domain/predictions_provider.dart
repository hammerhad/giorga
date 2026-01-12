import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/services/auth_service.dart';
import '../../../shared/models/match_model.dart';
import '../../../shared/models/ticket_model.dart';

// Active matches for today
final activeMatchesProvider = StreamProvider<List<MatchModel>>((ref) {
  final firestore = ref.watch(firestoreProvider);
  final today = DateFormat('yyyy-MM-dd').format(DateTime.now());

  return firestore
      .collection('activeMatches')
      .doc(today)
      .snapshots()
      .asyncMap((doc) async {
    if (!doc.exists) return <MatchModel>[];

    final data = doc.data()!;
    final matchIds = List<String>.from(data['matchIds'] ?? []);

    if (matchIds.isEmpty) return <MatchModel>[];

    final matchDocs = await firestore
        .collection('matches')
        .where(FieldPath.documentId, whereIn: matchIds)
        .get();

    return matchDocs.docs.map((d) => MatchModel.fromFirestore(d)).toList()
      ..sort((a, b) => a.kickoffTime.compareTo(b.kickoffTime));
  });
});

// User's predictions selection state
final predictionsSelectionProvider =
    StateNotifierProvider<PredictionsSelectionNotifier, Map<String, String>>(
        (ref) {
  return PredictionsSelectionNotifier();
});

class PredictionsSelectionNotifier extends StateNotifier<Map<String, String>> {
  PredictionsSelectionNotifier() : super({});

  void select(String matchId, String prediction) {
    state = {...state, matchId: prediction};
  }

  void clear() {
    state = {};
  }
}

// Can submit check
final canSubmitTicketProvider = Provider<bool>((ref) {
  final matches = ref.watch(activeMatchesProvider).valueOrNull ?? [];
  final selections = ref.watch(predictionsSelectionProvider);
  final user = ref.watch(currentUserProvider).valueOrNull;

  if (user == null || user.dailyTicketUsed) return false;
  if (matches.isEmpty) return false;

  // Must have selection for all non-locked matches
  final unlockedMatches = matches.where((m) => !m.isLocked).toList();
  if (unlockedMatches.isEmpty) return false;

  for (final match in unlockedMatches) {
    if (!selections.containsKey(match.id)) return false;
  }

  return true;
});

// User's ticket history
final ticketHistoryProvider = StreamProvider<List<TicketModel>>((ref) {
  final firestore = ref.watch(firestoreProvider);
  final user = ref.watch(authStateProvider).valueOrNull;

  if (user == null) return Stream.value([]);

  return firestore
      .collection('tickets')
      .where('userId', isEqualTo: user.uid)
      .orderBy('submittedAt', descending: true)
      .limit(50)
      .snapshots()
      .map((snap) => snap.docs.map((d) => TicketModel.fromFirestore(d)).toList());
});

// Predictions service
final predictionsServiceProvider = Provider((ref) => PredictionsService(ref));

class PredictionsService {
  final Ref _ref;

  PredictionsService(this._ref);

  FirebaseFirestore get _firestore => _ref.read(firestoreProvider);

  Future<void> submitTicket() async {
    final user = _ref.read(currentUserProvider).valueOrNull;
    final matches = _ref.read(activeMatchesProvider).valueOrNull ?? [];
    final selections = _ref.read(predictionsSelectionProvider);

    if (user == null) throw Exception('Not authenticated');
    if (user.dailyTicketUsed) throw Exception('Daily ticket already used');

    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());

    // Build picks
    final picks = <Map<String, dynamic>>[];
    for (final match in matches) {
      final prediction = selections[match.id];
      if (prediction == null && !match.isLocked) {
        throw Exception('Missing prediction for ${match.homeTeam.name} vs ${match.awayTeam.name}');
      }
      if (prediction != null) {
        picks.add({
          'matchId': match.id,
          'prediction': prediction,
          'homeTeam': match.homeTeam.name,
          'awayTeam': match.awayTeam.name,
          'kickoffTime': Timestamp.fromDate(match.kickoffTime),
          'result': null,
          'isCorrect': null,
        });
      }
    }

    if (picks.isEmpty) throw Exception('No predictions to submit');

    // Create ticket
    final ticketRef = _firestore.collection('tickets').doc();
    final ticket = {
      'userId': user.id,
      'userDisplayName': user.displayName,
      'date': today,
      'picks': picks,
      'status': 'PENDING',
      'correctCount': null,
      'totalPicks': picks.length,
      'pointsAwarded': null,
      'submittedAt': FieldValue.serverTimestamp(),
      'settledAt': null,
    };

    // Batch write: create ticket + update user
    final batch = _firestore.batch();
    batch.set(ticketRef, ticket);
    batch.update(_firestore.collection('users').doc(user.id), {
      'dailyTicketUsed': true,
      'updatedAt': FieldValue.serverTimestamp(),
    });

    await batch.commit();

    // Clear selections
    _ref.read(predictionsSelectionProvider.notifier).clear();
  }
}
