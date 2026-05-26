import 'package:flutter/material.dart';

import '../sync.dart';

/// 상단 상태 바: peer 라벨, 연결 상태 칩, Pause/Resume 토글.
///
/// 연결 상태는 SyncClient 가 자체적으로 관리하므로 여기서는 표시만.
/// Pause/Resume 은 부모가 disconnect()/connect() 를 호출해서 처리한다.
class StatusBar extends StatelessWidget {
  const StatusBar({
    super.key,
    required this.peerLabel,
    required this.status,
    required this.onTogglePause,
  });

  final String peerLabel;
  final ConnectionStatus status;
  final VoidCallback onTogglePause;

  bool get _isLive =>
      status == ConnectionStatus.connected ||
      status == ConnectionStatus.connecting ||
      status == ConnectionStatus.reconnecting;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _PeerBadge(label: peerLabel),
        const SizedBox(width: 16),
        _ConnectionChip(status: status),
        const Spacer(),
        FilledButton.tonalIcon(
          onPressed: onTogglePause,
          icon: Icon(_isLive ? Icons.pause : Icons.play_arrow),
          label: Text(_isLive ? 'Pause sync' : 'Resume sync'),
        ),
      ],
    );
  }
}

class _PeerBadge extends StatelessWidget {
  const _PeerBadge({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primary,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        'peer $label',
        style: TextStyle(
          color: Theme.of(context).colorScheme.onPrimary,
          fontWeight: FontWeight.w600,
          fontSize: 14,
        ),
      ),
    );
  }
}

class _ConnectionChip extends StatelessWidget {
  const _ConnectionChip({required this.status});
  final ConnectionStatus status;

  @override
  Widget build(BuildContext context) {
    final (color, label) = switch (status) {
      ConnectionStatus.connected => (Colors.green, 'Connected'),
      ConnectionStatus.connecting => (Colors.orange, 'Connecting…'),
      ConnectionStatus.reconnecting => (Colors.orange, 'Reconnecting…'),
      ConnectionStatus.disconnected => (Colors.grey, 'Paused / disconnected'),
      ConnectionStatus.error => (Colors.red, 'Error'),
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Text(label, style: const TextStyle(fontSize: 14)),
      ],
    );
  }
}
