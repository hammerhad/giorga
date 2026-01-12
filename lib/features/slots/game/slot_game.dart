import 'dart:async';
import 'dart:math';
import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flame/effects.dart';
import 'package:flutter/material.dart';

import 'slot_symbols.dart';
import 'slot_engine.dart';

class SlotGame extends FlameGame {
  late SlotEngine engine;
  late List<ReelComponent> reels;

  bool isSpinning = false;
  SpinResult? lastResult;

  Function(SpinResult)? onSpinComplete;
  Function()? onSpinStart;

  static const double reelWidth = 100;
  static const double reelHeight = 300;
  static const double reelSpacing = 10;
  static const double symbolSize = 90;

  @override
  Future<void> onLoad() async {
    await super.onLoad();

    // Initialize engine with random seeds (will be replaced by server seed)
    final random = Random();
    final clientSeed = random.nextInt(999999999).toString();
    engine = SlotEngine('server_seed_placeholder', clientSeed);

    // Create background
    add(RectangleComponent(
      size: size,
      paint: Paint()..color = const Color(0xFF1A1A2E),
    ));

    // Create reels
    reels = [];
    final totalWidth = (reelWidth * 5) + (reelSpacing * 4);
    final startX = (size.x - totalWidth) / 2;
    final startY = (size.y - reelHeight) / 2;

    for (int i = 0; i < 5; i++) {
      final reel = ReelComponent(
        reelIndex: i,
        position: Vector2(
          startX + (i * (reelWidth + reelSpacing)),
          startY,
        ),
        size: Vector2(reelWidth, reelHeight),
      );
      reels.add(reel);
      add(reel);
    }

    // Initial display
    _displayInitialSymbols();
  }

  void _displayInitialSymbols() {
    for (int i = 0; i < 5; i++) {
      final strip = SlotReelConfig.getReel(i);
      final symbols = strip.getWindow(0);
      reels[i].setSymbols(symbols);
    }
  }

  Future<void> spin() async {
    if (isSpinning) return;

    isSpinning = true;
    onSpinStart?.call();

    // Start all reels spinning
    for (final reel in reels) {
      reel.startSpinning();
    }

    // Wait a moment for visual effect
    await Future.delayed(const Duration(milliseconds: 500));

    // Get result from engine
    lastResult = engine.spin();

    // Stop reels one by one with results
    for (int i = 0; i < 5; i++) {
      await Future.delayed(Duration(milliseconds: 150 + (i * 200)));
      reels[i].stopSpinning(lastResult!.grid[i]);
    }

    // Wait for last reel animation
    await Future.delayed(const Duration(milliseconds: 500));

    // Show win lines
    if (lastResult!.hasWin) {
      await _animateWinLines();
    }

    isSpinning = false;
    onSpinComplete?.call(lastResult!);
  }

  Future<void> _animateWinLines() async {
    for (final winLine in lastResult!.winLines) {
      // Highlight winning positions
      final line = SlotPaylines.getLine(winLine.lineIndex);
      for (int reelIdx = 0; reelIdx < winLine.positions.length; reelIdx++) {
        final row = line[reelIdx];
        reels[reelIdx].highlightSymbol(row);
      }
      await Future.delayed(const Duration(milliseconds: 600));

      // Clear highlights
      for (final reel in reels) {
        reel.clearHighlight();
      }
      await Future.delayed(const Duration(milliseconds: 200));
    }
  }

  void setServerSeed(String serverSeed, String clientSeed) {
    engine = SlotEngine(serverSeed, clientSeed);
  }
}

class ReelComponent extends PositionComponent {
  final int reelIndex;
  List<SymbolComponent> symbolComponents = [];
  bool _isSpinning = false;
  double _spinSpeed = 0;
  double _offset = 0;

  ReelComponent({
    required this.reelIndex,
    required super.position,
    required super.size,
  });

  @override
  Future<void> onLoad() async {
    await super.onLoad();

    // Reel background
    add(RectangleComponent(
      size: size,
      paint: Paint()..color = const Color(0xFF16213E),
    ));

    // Border
    add(RectangleComponent(
      size: size,
      paint: Paint()
        ..color = const Color(0xFF6C5CE7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    ));

    // Create symbol placeholders
    for (int i = 0; i < 3; i++) {
      final symbolComp = SymbolComponent(
        position: Vector2(5, 5 + (i * (SlotGame.symbolSize + 5))),
        size: Vector2(SlotGame.symbolSize, SlotGame.symbolSize),
      );
      symbolComponents.add(symbolComp);
      add(symbolComp);
    }
  }

  void setSymbols(List<SlotSymbol> symbols) {
    for (int i = 0; i < 3 && i < symbols.length; i++) {
      symbolComponents[i].setSymbol(symbols[i]);
    }
  }

  void startSpinning() {
    _isSpinning = true;
    _spinSpeed = 2000;
  }

  void stopSpinning(List<SlotSymbol> finalSymbols) {
    _isSpinning = false;
    _spinSpeed = 0;
    _offset = 0;

    // Set final symbols with bounce effect
    setSymbols(finalSymbols);

    for (final comp in symbolComponents) {
      comp.add(
        SequenceEffect([
          MoveByEffect(
            Vector2(0, 10),
            EffectController(duration: 0.1),
          ),
          MoveByEffect(
            Vector2(0, -10),
            EffectController(duration: 0.1),
          ),
        ]),
      );
    }
  }

  void highlightSymbol(int row) {
    if (row >= 0 && row < symbolComponents.length) {
      symbolComponents[row].highlight();
    }
  }

  void clearHighlight() {
    for (final comp in symbolComponents) {
      comp.clearHighlight();
    }
  }

  @override
  void update(double dt) {
    super.update(dt);

    if (_isSpinning) {
      _offset += _spinSpeed * dt;

      // Cycle through symbols for spinning effect
      if (_offset >= SlotGame.symbolSize) {
        _offset = 0;
        _cycleSymbols();
      }

      // Apply offset to symbol positions
      for (int i = 0; i < symbolComponents.length; i++) {
        symbolComponents[i].position.y =
            5 + (i * (SlotGame.symbolSize + 5)) - _offset;
      }
    }
  }

  void _cycleSymbols() {
    // Get random symbols during spin
    final strip = SlotReelConfig.getReel(reelIndex);
    final random = Random();
    final pos = random.nextInt(strip.length);
    setSymbols(strip.getWindow(pos));
  }
}

class SymbolComponent extends PositionComponent {
  SlotSymbol _symbol = SlotSymbol.grape;
  late RectangleComponent _background;
  late TextComponent _text;
  bool _highlighted = false;

  SymbolComponent({
    required super.position,
    required super.size,
  });

  @override
  Future<void> onLoad() async {
    await super.onLoad();

    _background = RectangleComponent(
      size: size,
      paint: Paint()..color = _symbol.color.withOpacity(0.3),
    );
    add(_background);

    _text = TextComponent(
      text: _getSymbolEmoji(),
      position: size / 2,
      anchor: Anchor.center,
      textRenderer: TextPaint(
        style: const TextStyle(fontSize: 48),
      ),
    );
    add(_text);
  }

  void setSymbol(SlotSymbol symbol) {
    _symbol = symbol;
    _background.paint.color = symbol.color.withOpacity(0.3);
    _text.text = _getSymbolEmoji();
  }

  String _getSymbolEmoji() {
    switch (_symbol) {
      case SlotSymbol.diamond:
        return '💎';
      case SlotSymbol.seven:
        return '7️⃣';
      case SlotSymbol.clover:
        return '🍀';
      case SlotSymbol.bell:
        return '🔔';
      case SlotSymbol.cherry:
        return '🍒';
      case SlotSymbol.lemon:
        return '🍋';
      case SlotSymbol.grape:
        return '🍇';
      case SlotSymbol.wild:
        return '⭐';
      case SlotSymbol.scatter:
        return '🎰';
    }
  }

  void highlight() {
    _highlighted = true;
    _background.paint.color = _symbol.color.withOpacity(0.8);
    add(
      ScaleEffect.by(
        Vector2.all(1.1),
        EffectController(
          duration: 0.2,
          reverseDuration: 0.2,
          infinite: true,
        ),
      ),
    );
  }

  void clearHighlight() {
    if (_highlighted) {
      _highlighted = false;
      _background.paint.color = _symbol.color.withOpacity(0.3);
      removeAll(children.whereType<ScaleEffect>());
      scale = Vector2.all(1);
    }
  }
}
