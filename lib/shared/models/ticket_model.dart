import 'package:cloud_firestore/cloud_firestore.dart';

enum TicketStatus { pending, settled, cancelled }

class TicketModel {
  final String id;
  final String userId;
  final String userDisplayName;
  final String date;
  final List<TicketPick> picks;
  final TicketStatus status;
  final int? correctCount;
  final int totalPicks;
  final int? pointsAwarded;
  final DateTime submittedAt;
  final DateTime? settledAt;

  const TicketModel({
    required this.id,
    required this.userId,
    required this.userDisplayName,
    required this.date,
    required this.picks,
    required this.status,
    this.correctCount,
    required this.totalPicks,
    this.pointsAwarded,
    required this.submittedAt,
    this.settledAt,
  });

  factory TicketModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final picksList = (data['picks'] as List<dynamic>?) ?? [];

    return TicketModel(
      id: doc.id,
      userId: data['userId'] ?? '',
      userDisplayName: data['userDisplayName'] ?? '',
      date: data['date'] ?? '',
      picks: picksList.map((p) => TicketPick.fromMap(p)).toList(),
      status: TicketStatus.values.firstWhere(
        (e) => e.name.toUpperCase() == data['status'],
        orElse: () => TicketStatus.pending,
      ),
      correctCount: data['correctCount'],
      totalPicks: data['totalPicks'] ?? 0,
      pointsAwarded: data['pointsAwarded'],
      submittedAt: (data['submittedAt'] as Timestamp).toDate(),
      settledAt: data['settledAt'] != null
          ? (data['settledAt'] as Timestamp).toDate()
          : null,
    );
  }

  Map<String, dynamic> toFirestore() => {
        'userId': userId,
        'userDisplayName': userDisplayName,
        'date': date,
        'picks': picks.map((p) => p.toMap()).toList(),
        'status': status.name.toUpperCase(),
        'correctCount': correctCount,
        'totalPicks': totalPicks,
        'pointsAwarded': pointsAwarded,
        'submittedAt': Timestamp.fromDate(submittedAt),
        'settledAt': settledAt != null ? Timestamp.fromDate(settledAt!) : null,
      };

  bool get isPending => status == TicketStatus.pending;
  bool get isSettled => status == TicketStatus.settled;

  double get accuracy =>
      correctCount != null && totalPicks > 0 ? correctCount! / totalPicks : 0.0;
}

class TicketPick {
  final String matchId;
  final String prediction; // '1', 'X', '2'
  final String homeTeam;
  final String awayTeam;
  final DateTime kickoffTime;
  final String? result;
  final bool? isCorrect;

  const TicketPick({
    required this.matchId,
    required this.prediction,
    required this.homeTeam,
    required this.awayTeam,
    required this.kickoffTime,
    this.result,
    this.isCorrect,
  });

  factory TicketPick.fromMap(Map<String, dynamic> map) => TicketPick(
        matchId: map['matchId'] ?? '',
        prediction: map['prediction'] ?? '',
        homeTeam: map['homeTeam'] ?? '',
        awayTeam: map['awayTeam'] ?? '',
        kickoffTime: (map['kickoffTime'] as Timestamp).toDate(),
        result: map['result'],
        isCorrect: map['isCorrect'],
      );

  Map<String, dynamic> toMap() => {
        'matchId': matchId,
        'prediction': prediction,
        'homeTeam': homeTeam,
        'awayTeam': awayTeam,
        'kickoffTime': Timestamp.fromDate(kickoffTime),
        'result': result,
        'isCorrect': isCorrect,
      };

  String get predictionDisplay {
    switch (prediction) {
      case '1':
        return homeTeam;
      case '2':
        return awayTeam;
      case 'X':
        return 'Draw';
      default:
        return prediction;
    }
  }
}
