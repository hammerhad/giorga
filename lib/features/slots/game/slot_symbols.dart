import 'dart:ui';

enum SlotSymbol {
  diamond(0, 'Diamond', 5, [50, 100, 500], Color(0xFF00D9FF)),
  seven(1, 'Seven', 8, [25, 50, 200], Color(0xFFFF0000)),
  clover(2, 'Clover', 12, [15, 30, 100], Color(0xFF00FF00)),
  bell(3, 'Bell', 15, [10, 20, 75], Color(0xFFFFD700)),
  cherry(4, 'Cherry', 18, [5, 10, 50], Color(0xFFFF1744)),
  lemon(5, 'Lemon', 20, [3, 5, 25], Color(0xFFFFEB3B)),
  grape(6, 'Grape', 22, [2, 3, 15], Color(0xFF9C27B0)),
  wild(7, 'Wild', 6, [0, 0, 1000], Color(0xFFFF9800)),
  scatter(8, 'Scatter', 4, [0, 0, 0], Color(0xFFE91E63));

  final int id;
  final String name;
  final int weight;
  final List<int> payouts; // [3-match, 4-match, 5-match]
  final Color color;

  const SlotSymbol(this.id, this.name, this.weight, this.payouts, this.color);

  bool get isWild => this == SlotSymbol.wild;
  bool get isScatter => this == SlotSymbol.scatter;

  int getPayout(int count) {
    if (count < 3 || count > 5) return 0;
    return payouts[count - 3];
  }

  static SlotSymbol fromId(int id) {
    return SlotSymbol.values.firstWhere(
      (s) => s.id == id,
      orElse: () => SlotSymbol.grape,
    );
  }
}

class SlotPaylines {
  // 10 paylines for 5x3 grid
  // Each inner list contains row indices for each reel (0=top, 1=middle, 2=bottom)
  static const List<List<int>> lines = [
    [1, 1, 1, 1, 1], // Line 1: Middle row
    [0, 0, 0, 0, 0], // Line 2: Top row
    [2, 2, 2, 2, 2], // Line 3: Bottom row
    [0, 1, 2, 1, 0], // Line 4: V shape
    [2, 1, 0, 1, 2], // Line 5: ^ shape
    [1, 0, 0, 0, 1], // Line 6: Top dip
    [1, 2, 2, 2, 1], // Line 7: Bottom dip
    [0, 0, 1, 2, 2], // Line 8: Diagonal down
    [2, 2, 1, 0, 0], // Line 9: Diagonal up
    [1, 0, 1, 0, 1], // Line 10: Zigzag
  ];

  static List<int> getLine(int lineIndex) {
    if (lineIndex < 0 || lineIndex >= lines.length) {
      return lines[0];
    }
    return lines[lineIndex];
  }
}

class ReelStrip {
  final List<SlotSymbol> symbols;

  ReelStrip(this.symbols);

  // Generate weighted reel strip
  factory ReelStrip.generate(Map<SlotSymbol, int> weights) {
    final List<SlotSymbol> strip = [];

    for (final entry in weights.entries) {
      for (int i = 0; i < entry.value; i++) {
        strip.add(entry.key);
      }
    }

    // Shuffle for variety
    strip.shuffle();
    return ReelStrip(strip);
  }

  SlotSymbol getSymbol(int position) {
    return symbols[position % symbols.length];
  }

  int get length => symbols.length;

  // Get visible window of 3 symbols
  List<SlotSymbol> getWindow(int position) {
    return [
      getSymbol(position),
      getSymbol(position + 1),
      getSymbol(position + 2),
    ];
  }
}

class SlotReelConfig {
  static final List<ReelStrip> reelStrips = [
    // Reel 1: No wilds
    ReelStrip.generate({
      SlotSymbol.diamond: 3,
      SlotSymbol.seven: 6,
      SlotSymbol.clover: 10,
      SlotSymbol.bell: 14,
      SlotSymbol.cherry: 17,
      SlotSymbol.lemon: 20,
      SlotSymbol.grape: 24,
      SlotSymbol.scatter: 6,
    }),
    // Reel 2: With wilds
    ReelStrip.generate({
      SlotSymbol.diamond: 4,
      SlotSymbol.seven: 7,
      SlotSymbol.clover: 11,
      SlotSymbol.bell: 14,
      SlotSymbol.cherry: 17,
      SlotSymbol.lemon: 19,
      SlotSymbol.grape: 22,
      SlotSymbol.wild: 4,
      SlotSymbol.scatter: 2,
    }),
    // Reel 3: With wilds
    ReelStrip.generate({
      SlotSymbol.diamond: 5,
      SlotSymbol.seven: 8,
      SlotSymbol.clover: 12,
      SlotSymbol.bell: 15,
      SlotSymbol.cherry: 18,
      SlotSymbol.lemon: 18,
      SlotSymbol.grape: 18,
      SlotSymbol.wild: 4,
      SlotSymbol.scatter: 2,
    }),
    // Reel 4: With wilds
    ReelStrip.generate({
      SlotSymbol.diamond: 4,
      SlotSymbol.seven: 7,
      SlotSymbol.clover: 11,
      SlotSymbol.bell: 14,
      SlotSymbol.cherry: 17,
      SlotSymbol.lemon: 19,
      SlotSymbol.grape: 22,
      SlotSymbol.wild: 4,
      SlotSymbol.scatter: 2,
    }),
    // Reel 5: No wilds
    ReelStrip.generate({
      SlotSymbol.diamond: 3,
      SlotSymbol.seven: 6,
      SlotSymbol.clover: 10,
      SlotSymbol.bell: 14,
      SlotSymbol.cherry: 17,
      SlotSymbol.lemon: 20,
      SlotSymbol.grape: 24,
      SlotSymbol.scatter: 6,
    }),
  ];

  static ReelStrip getReel(int index) {
    return reelStrips[index.clamp(0, 4)];
  }
}
