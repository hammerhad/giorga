import 'package:cloud_firestore/cloud_firestore.dart';

enum MatchStatus { scheduled, live, finished, postponed, cancelled }

class MatchModel {
  final String id;
  final TeamInfo homeTeam;
  final TeamInfo awayTeam;
  final LeagueInfo league;
  final DateTime kickoffTime;
  final String date;
  final MatchStatus status;
  final MatchResult? result;
  final DateTime fetchedAt;
  final DateTime? settledAt;
  final String source;

  const MatchModel({
    required this.id,
    required this.homeTeam,
    required this.awayTeam,
    required this.league,
    required this.kickoffTime,
    required this.date,
    required this.status,
    this.result,
    required this.fetchedAt,
    this.settledAt,
    required this.source,
  });

  factory MatchModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return MatchModel(
      id: doc.id,
      homeTeam: TeamInfo.fromMap(data['homeTeam']),
      awayTeam: TeamInfo.fromMap(data['awayTeam']),
      league: LeagueInfo.fromMap(data['league']),
      kickoffTime: (data['kickoffTime'] as Timestamp).toDate(),
      date: data['date'],
      status: MatchStatus.values.firstWhere(
        (e) => e.name.toUpperCase() == data['status'],
        orElse: () => MatchStatus.scheduled,
      ),
      result: data['result'] != null ? MatchResult.fromMap(data['result']) : null,
      fetchedAt: (data['fetchedAt'] as Timestamp).toDate(),
      settledAt: data['settledAt'] != null
          ? (data['settledAt'] as Timestamp).toDate()
          : null,
      source: data['source'] ?? 'football-data',
    );
  }

  Map<String, dynamic> toFirestore() => {
        'homeTeam': homeTeam.toMap(),
        'awayTeam': awayTeam.toMap(),
        'league': league.toMap(),
        'kickoffTime': Timestamp.fromDate(kickoffTime),
        'date': date,
        'status': status.name.toUpperCase(),
        'result': result?.toMap(),
        'fetchedAt': Timestamp.fromDate(fetchedAt),
        'settledAt': settledAt != null ? Timestamp.fromDate(settledAt!) : null,
        'source': source,
      };

  bool get isLocked => DateTime.now().isAfter(kickoffTime);
  bool get isFinished => status == MatchStatus.finished;
}

class TeamInfo {
  final String id;
  final String name;
  final String logo;

  const TeamInfo({
    required this.id,
    required this.name,
    required this.logo,
  });

  factory TeamInfo.fromMap(Map<String, dynamic> map) => TeamInfo(
        id: map['id']?.toString() ?? '',
        name: map['name'] ?? '',
        logo: map['logo'] ?? '',
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'logo': logo,
      };
}

class LeagueInfo {
  final String id;
  final String name;
  final String country;
  final String logo;

  const LeagueInfo({
    required this.id,
    required this.name,
    required this.country,
    required this.logo,
  });

  factory LeagueInfo.fromMap(Map<String, dynamic> map) => LeagueInfo(
        id: map['id']?.toString() ?? '',
        name: map['name'] ?? '',
        country: map['country'] ?? '',
        logo: map['logo'] ?? '',
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'country': country,
        'logo': logo,
      };
}

class MatchResult {
  final int homeScore;
  final int awayScore;
  final String winner; // '1', 'X', '2'

  const MatchResult({
    required this.homeScore,
    required this.awayScore,
    required this.winner,
  });

  factory MatchResult.fromMap(Map<String, dynamic> map) => MatchResult(
        homeScore: map['homeScore'] ?? 0,
        awayScore: map['awayScore'] ?? 0,
        winner: map['winner'] ?? 'X',
      );

  Map<String, dynamic> toMap() => {
        'homeScore': homeScore,
        'awayScore': awayScore,
        'winner': winner,
      };

  factory MatchResult.calculate(int home, int away) => MatchResult(
        homeScore: home,
        awayScore: away,
        winner: home > away ? '1' : (away > home ? '2' : 'X'),
      );
}
