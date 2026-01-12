import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';

import 'slot_symbols.dart';

class SlotRNG {
  final String _seed;
  int _nonce = 0;

  SlotRNG(String serverSeed, String clientSeed)
      : _seed = _generateSeed(serverSeed, clientSeed);

  static String _generateSeed(String serverSeed, String clientSeed) {
    final combined = '$serverSeed:$clientSeed';
    return sha256.convert(utf8.encode(combined)).toString();
  }

  String _getHash(String input) {
    return sha256.convert(utf8.encode(input)).toString();
  }

  int _generateNumber(int reelIndex, int max) {
    final hash = _getHash('$_seed:$_nonce:$reelIndex');
    final num = int.parse(hash.substring(0, 8), radix: 16);
    return num % max;
  }

  List<int> generateReelPositions() {
    _nonce++;
    return List.generate(5, (i) {
      final strip = SlotReelConfig.getReel(i);
      return _generateNumber(i, strip.length);
    });
  }

  void reset() {
    _nonce = 0;
  }
}

class SpinResult {
  final List<List<SlotSymbol>> grid; // 5 reels x 3 rows
  final List<WinLine> winLines;
  final int totalWin;
  final int scatterCount;
  final bool freeSpinsTriggered;
  final int freeSpinsAwarded;

  const SpinResult({
    required this.grid,
    required this.winLines,
    required this.totalWin,
    required this.scatterCount,
    required this.freeSpinsTriggered,
    required this.freeSpinsAwarded,
  });

  bool get hasWin => totalWin > 0;
  bool get isBigWin => totalWin >= 500;
  bool get isMegaWin => totalWin >= 2000;
}

class WinLine {
  final int lineIndex;
  final SlotSymbol symbol;
  final int matchCount;
  final int payout;
  final List<int> positions; // Reel indices that matched

  const WinLine({
    required this.lineIndex,
    required this.symbol,
    required this.matchCount,
    required this.payout,
    required this.positions,
  });
}

class SlotEngine {
  static const int baseMultiplier = 10;
  static const Map<int, int> freeSpinsTable = {
    3: 10,
    4: 15,
    5: 25,
  };

  final SlotRNG _rng;
  bool _inFreeSpins = false;
  int _freeSpinsRemaining = 0;
  int _freeSpinsMultiplier = 2;

  SlotEngine(String serverSeed, String clientSeed)
      : _rng = SlotRNG(serverSeed, clientSeed);

  bool get inFreeSpins => _inFreeSpins;
  int get freeSpinsRemaining => _freeSpinsRemaining;

  SpinResult spin({bool isFreeSpinMode = false}) {
    // Generate reel positions
    final positions = _rng.generateReelPositions();

    // Build grid (5 reels x 3 rows)
    final grid = <List<SlotSymbol>>[];
    for (int reel = 0; reel < 5; reel++) {
      final strip = SlotReelConfig.getReel(reel);
      grid.add(strip.getWindow(positions[reel]));
    }

    // Count scatters
    int scatterCount = 0;
    for (final reel in grid) {
      for (final symbol in reel) {
        if (symbol.isScatter) scatterCount++;
      }
    }

    // Evaluate paylines
    final winLines = _evaluatePaylines(grid, isFreeSpinMode);

    // Calculate total win
    int totalWin = winLines.fold(0, (sum, line) => sum + line.payout);

    // Apply free spins multiplier
    if (isFreeSpinMode) {
      totalWin *= _freeSpinsMultiplier;
    }

    // Check for free spins trigger
    final freeSpinsTriggered = scatterCount >= 3;
    final freeSpinsAwarded = freeSpinsTable[scatterCount] ?? 0;

    if (freeSpinsTriggered) {
      _freeSpinsRemaining += freeSpinsAwarded;
      _inFreeSpins = true;
    }

    // Decrement free spins if in mode
    if (isFreeSpinMode && _freeSpinsRemaining > 0) {
      _freeSpinsRemaining--;
      if (_freeSpinsRemaining == 0) {
        _inFreeSpins = false;
      }
    }

    return SpinResult(
      grid: grid,
      winLines: winLines,
      totalWin: totalWin,
      scatterCount: scatterCount,
      freeSpinsTriggered: freeSpinsTriggered,
      freeSpinsAwarded: freeSpinsAwarded,
    );
  }

  List<WinLine> _evaluatePaylines(List<List<SlotSymbol>> grid, bool expandWilds) {
    final winLines = <WinLine>[];

    for (int lineIdx = 0; lineIdx < SlotPaylines.lines.length; lineIdx++) {
      final line = SlotPaylines.getLine(lineIdx);

      // Get symbols on this payline
      final symbols = <SlotSymbol>[];
      for (int reel = 0; reel < 5; reel++) {
        final row = line[reel];
        symbols.add(grid[reel][row]);
      }

      // Evaluate line for wins
      final winLine = _evaluateLine(lineIdx, symbols, expandWilds);
      if (winLine != null) {
        winLines.add(winLine);
      }
    }

    return winLines;
  }

  WinLine? _evaluateLine(int lineIndex, List<SlotSymbol> symbols, bool expandWilds) {
    // Find the first non-wild symbol (left to right)
    SlotSymbol? paySymbol;
    for (final symbol in symbols) {
      if (!symbol.isWild && !symbol.isScatter) {
        paySymbol = symbol;
        break;
      }
    }

    // If all wilds (or wilds + scatters), use wild as pay symbol
    if (paySymbol == null) {
      final hasWild = symbols.any((s) => s.isWild);
      if (hasWild) {
        paySymbol = SlotSymbol.wild;
      } else {
        return null; // No winning combination
      }
    }

    // Count consecutive matches from left
    int matchCount = 0;
    final positions = <int>[];

    for (int i = 0; i < symbols.length; i++) {
      final symbol = symbols[i];
      if (symbol == paySymbol || symbol.isWild) {
        matchCount++;
        positions.add(i);
      } else {
        break; // Chain broken
      }
    }

    // Minimum 3 matches for a win
    if (matchCount < 3) {
      return null;
    }

    final payout = paySymbol.getPayout(matchCount) * baseMultiplier;

    if (payout == 0) return null;

    return WinLine(
      lineIndex: lineIndex,
      symbol: paySymbol,
      matchCount: matchCount,
      payout: payout,
      positions: positions,
    );
  }

  void triggerBonusBuy() {
    _freeSpinsRemaining = 10;
    _inFreeSpins = true;
  }

  void resetFreeSpins() {
    _freeSpinsRemaining = 0;
    _inFreeSpins = false;
  }
}

class SlotSession {
  final String odId;
  final String odUserId;
  final int dailySpinsUsed;
  final int totalWon;
  final List<SpinResult> history;

  const SlotSession({
    required this.odId,
    required this.odUserId,
    this.dailySpinsUsed = 0,
    this.totalWon = 0,
    this.history = const [],
  });

  SlotSession copyWith({
    int? dailySpinsUsed,
    int? totalWon,
    List<SpinResult>? history,
  }) =>
      SlotSession(
        odId: odId,
        odUserId: odUserId,
        dailySpinsUsed: dailySpinsUsed ?? this.dailySpinsUsed,
        totalWon: totalWon ?? this.totalWon,
        history: history ?? this.history,
      );
}
