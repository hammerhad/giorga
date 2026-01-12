import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../shared/models/match_model.dart';

class MatchCard extends StatelessWidget {
  final MatchModel match;
  final String? selection;
  final Function(String)? onSelect;

  const MatchCard({
    super.key,
    required this.match,
    this.selection,
    this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final isLocked = match.isLocked;
    final timeFormat = DateFormat('HH:mm');

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // League header
            Row(
              children: [
                if (match.league.logo.isNotEmpty)
                  CachedNetworkImage(
                    imageUrl: match.league.logo,
                    width: 20,
                    height: 20,
                    errorWidget: (_, __, ___) => const SizedBox.shrink(),
                  ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    match.league.name,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                  ),
                ),
                Text(
                  timeFormat.format(match.kickoffTime),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Teams row
            Row(
              children: [
                // Home team
                Expanded(
                  child: _TeamColumn(
                    name: match.homeTeam.name,
                    logo: match.homeTeam.logo,
                    score: match.result?.homeScore,
                    isWinner: match.result?.winner == '1',
                  ),
                ),
                // VS / Score
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: match.isFinished
                      ? Text(
                          '${match.result?.homeScore ?? 0} - ${match.result?.awayScore ?? 0}',
                          style:
                              Theme.of(context).textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                        )
                      : Text(
                          'VS',
                          style: Theme.of(context).textTheme.bodyLarge,
                        ),
                ),
                // Away team
                Expanded(
                  child: _TeamColumn(
                    name: match.awayTeam.name,
                    logo: match.awayTeam.logo,
                    score: match.result?.awayScore,
                    isWinner: match.result?.winner == '2',
                    alignRight: true,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            // Selection buttons
            if (!match.isFinished)
              Row(
                children: [
                  _SelectionButton(
                    label: '1',
                    subtitle: 'Home',
                    isSelected: selection == '1',
                    isDisabled: isLocked || onSelect == null,
                    onTap: () => onSelect?.call('1'),
                  ),
                  const SizedBox(width: 8),
                  _SelectionButton(
                    label: 'X',
                    subtitle: 'Draw',
                    isSelected: selection == 'X',
                    isDisabled: isLocked || onSelect == null,
                    onTap: () => onSelect?.call('X'),
                  ),
                  const SizedBox(width: 8),
                  _SelectionButton(
                    label: '2',
                    subtitle: 'Away',
                    isSelected: selection == '2',
                    isDisabled: isLocked || onSelect == null,
                    onTap: () => onSelect?.call('2'),
                  ),
                ],
              ),
            if (isLocked && !match.isFinished)
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.lock,
                      size: 16,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Match started - locked',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _TeamColumn extends StatelessWidget {
  final String name;
  final String logo;
  final int? score;
  final bool isWinner;
  final bool alignRight;

  const _TeamColumn({
    required this.name,
    required this.logo,
    this.score,
    this.isWinner = false,
    this.alignRight = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment:
          alignRight ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        if (logo.isNotEmpty)
          CachedNetworkImage(
            imageUrl: logo,
            width: 40,
            height: 40,
            errorWidget: (_, __, ___) => const Icon(Icons.sports_soccer),
          )
        else
          const Icon(Icons.sports_soccer, size: 40),
        const SizedBox(height: 8),
        Text(
          name,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontWeight: isWinner ? FontWeight.bold : FontWeight.normal,
              ),
          textAlign: alignRight ? TextAlign.right : TextAlign.left,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}

class _SelectionButton extends StatelessWidget {
  final String label;
  final String subtitle;
  final bool isSelected;
  final bool isDisabled;
  final VoidCallback onTap;

  const _SelectionButton({
    required this.label,
    required this.subtitle,
    required this.isSelected,
    required this.isDisabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Material(
        color: isSelected
            ? Theme.of(context).colorScheme.primary
            : Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: isDisabled ? null : onTap,
          borderRadius: BorderRadius.circular(12),
          child: Opacity(
            opacity: isDisabled ? 0.5 : 1.0,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Column(
                children: [
                  Text(
                    label,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: isSelected
                              ? Theme.of(context).colorScheme.onPrimary
                              : null,
                        ),
                  ),
                  Text(
                    subtitle,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: isSelected
                              ? Theme.of(context)
                                  .colorScheme
                                  .onPrimary
                                  .withOpacity(0.8)
                              : Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
