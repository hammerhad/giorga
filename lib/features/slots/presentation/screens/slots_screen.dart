import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/auth_service.dart';
import '../../domain/slots_provider.dart';
import '../../game/slot_game.dart';

class SlotsScreen extends ConsumerStatefulWidget {
  const SlotsScreen({super.key});

  @override
  ConsumerState<SlotsScreen> createState() => _SlotsScreenState();
}

class _SlotsScreenState extends ConsumerState<SlotsScreen> {
  late SlotGame _game;
  bool _isSpinning = false;
  int _lastWin = 0;

  @override
  void initState() {
    super.initState();
    _game = SlotGame();
    _game.onSpinComplete = _onSpinComplete;
    _game.onSpinStart = () => setState(() => _isSpinning = true);
  }

  void _onSpinComplete(result) {
    setState(() {
      _isSpinning = false;
      _lastWin = result.totalWin;
    });

    if (result.totalWin > 0) {
      ref.read(slotsServiceProvider).recordWin(result.totalWin);
    }

    ref.read(slotsServiceProvider).decrementSpin();

    if (result.freeSpinsTriggered) {
      _showFreeSpinsDialog(result.freeSpinsAwarded);
    }
  }

  void _showFreeSpinsDialog(int spins) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.celebration, color: Colors.amber),
            SizedBox(width: 8),
            Text('Free Spins!'),
          ],
        ),
        content: Text('You won $spins free spins!'),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Awesome!'),
          ),
        ],
      ),
    );
  }

  Future<void> _spin() async {
    final user = ref.read(currentUserProvider).valueOrNull;
    if (user == null) return;
    if (user.dailySpinsRemaining <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No spins remaining today!')),
      );
      return;
    }

    await _game.spin();
  }

  Future<void> _buyBonus() async {
    final user = ref.read(currentUserProvider).valueOrNull;
    if (user == null) return;

    const bonusCost = 1000;
    if (user.availablePoints < bonusCost) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Not enough points! Need 1000.')),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Buy Free Spins?'),
        content: const Text('Spend 1000 points for 10 free spins?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Buy'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(slotsServiceProvider).buyBonus();
      _game.engine.triggerBonusBuy();
      await _game.spin();
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider).valueOrNull;
    final spinsRemaining = user?.dailySpinsRemaining ?? 0;
    final points = user?.availablePoints ?? 0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Lucky Slots'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.star, size: 16),
                    const SizedBox(width: 4),
                    Text(
                      '$points',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // Status bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Icon(Icons.casino, size: 20),
                    const SizedBox(width: 8),
                    Text('Spins: $spinsRemaining/20'),
                  ],
                ),
                if (_lastWin > 0)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.amber,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'WIN: $_lastWin',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.black,
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // Game area
          Expanded(
            child: GameWidget(game: _game),
          ),

          // Controls
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _isSpinning ? null : _buyBonus,
                      icon: const Icon(Icons.shopping_cart),
                      label: const Text('Buy Bonus\n1000 pts'),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    flex: 2,
                    child: SizedBox(
                      height: 64,
                      child: FilledButton(
                        onPressed: _isSpinning || spinsRemaining <= 0
                            ? null
                            : _spin,
                        child: _isSpinning
                            ? const CircularProgressIndicator()
                            : const Text(
                                'SPIN',
                                style: TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
