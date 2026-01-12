import 'package:cloud_firestore/cloud_firestore.dart';

class UserModel {
  final String id;
  final String email;
  final String displayName;
  final String? avatarUrl;
  final int totalPoints;
  final int availablePoints;
  final int footballPoints;
  final int slotPoints;
  final bool dailyTicketUsed;
  final int dailySpinsRemaining;
  final String lastActiveDate;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isAdmin;
  final bool isBanned;
  final UserStats stats;

  const UserModel({
    required this.id,
    required this.email,
    required this.displayName,
    this.avatarUrl,
    this.totalPoints = 0,
    this.availablePoints = 0,
    this.footballPoints = 0,
    this.slotPoints = 0,
    this.dailyTicketUsed = false,
    this.dailySpinsRemaining = 20,
    required this.lastActiveDate,
    required this.createdAt,
    required this.updatedAt,
    this.isAdmin = false,
    this.isBanned = false,
    required this.stats,
  });

  factory UserModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return UserModel(
      id: doc.id,
      email: data['email'] ?? '',
      displayName: data['displayName'] ?? '',
      avatarUrl: data['avatarUrl'],
      totalPoints: data['totalPoints'] ?? 0,
      availablePoints: data['availablePoints'] ?? 0,
      footballPoints: data['footballPoints'] ?? 0,
      slotPoints: data['slotPoints'] ?? 0,
      dailyTicketUsed: data['dailyTicketUsed'] ?? false,
      dailySpinsRemaining: data['dailySpinsRemaining'] ?? 20,
      lastActiveDate: data['lastActiveDate'] ?? '',
      createdAt: (data['createdAt'] as Timestamp).toDate(),
      updatedAt: (data['updatedAt'] as Timestamp).toDate(),
      isAdmin: data['isAdmin'] ?? false,
      isBanned: data['isBanned'] ?? false,
      stats: UserStats.fromMap(data['stats'] ?? {}),
    );
  }

  Map<String, dynamic> toFirestore() => {
        'email': email,
        'displayName': displayName,
        'avatarUrl': avatarUrl,
        'totalPoints': totalPoints,
        'availablePoints': availablePoints,
        'footballPoints': footballPoints,
        'slotPoints': slotPoints,
        'dailyTicketUsed': dailyTicketUsed,
        'dailySpinsRemaining': dailySpinsRemaining,
        'lastActiveDate': lastActiveDate,
        'createdAt': Timestamp.fromDate(createdAt),
        'updatedAt': Timestamp.fromDate(updatedAt),
        'isAdmin': isAdmin,
        'isBanned': isBanned,
        'stats': stats.toMap(),
      };

  UserModel copyWith({
    String? displayName,
    String? avatarUrl,
    int? totalPoints,
    int? availablePoints,
    int? footballPoints,
    int? slotPoints,
    bool? dailyTicketUsed,
    int? dailySpinsRemaining,
    String? lastActiveDate,
    UserStats? stats,
  }) =>
      UserModel(
        id: id,
        email: email,
        displayName: displayName ?? this.displayName,
        avatarUrl: avatarUrl ?? this.avatarUrl,
        totalPoints: totalPoints ?? this.totalPoints,
        availablePoints: availablePoints ?? this.availablePoints,
        footballPoints: footballPoints ?? this.footballPoints,
        slotPoints: slotPoints ?? this.slotPoints,
        dailyTicketUsed: dailyTicketUsed ?? this.dailyTicketUsed,
        dailySpinsRemaining: dailySpinsRemaining ?? this.dailySpinsRemaining,
        lastActiveDate: lastActiveDate ?? this.lastActiveDate,
        createdAt: createdAt,
        updatedAt: DateTime.now(),
        isAdmin: isAdmin,
        isBanned: isBanned,
        stats: stats ?? this.stats,
      );
}

class UserStats {
  final int totalPredictions;
  final int correctPredictions;
  final int totalSpins;
  final int biggestSlotWin;
  final int currentStreak;
  final int bestStreak;

  const UserStats({
    this.totalPredictions = 0,
    this.correctPredictions = 0,
    this.totalSpins = 0,
    this.biggestSlotWin = 0,
    this.currentStreak = 0,
    this.bestStreak = 0,
  });

  factory UserStats.fromMap(Map<String, dynamic> map) => UserStats(
        totalPredictions: map['totalPredictions'] ?? 0,
        correctPredictions: map['correctPredictions'] ?? 0,
        totalSpins: map['totalSpins'] ?? 0,
        biggestSlotWin: map['biggestSlotWin'] ?? 0,
        currentStreak: map['currentStreak'] ?? 0,
        bestStreak: map['bestStreak'] ?? 0,
      );

  Map<String, dynamic> toMap() => {
        'totalPredictions': totalPredictions,
        'correctPredictions': correctPredictions,
        'totalSpins': totalSpins,
        'biggestSlotWin': biggestSlotWin,
        'currentStreak': currentStreak,
        'bestStreak': bestStreak,
      };

  double get accuracy =>
      totalPredictions > 0 ? correctPredictions / totalPredictions : 0.0;
}
