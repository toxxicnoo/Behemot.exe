import 'package:flutter/material.dart';

import '../app_theme.dart';

class StatusBar extends StatelessWidget {
  const StatusBar({
    super.key,
    required this.isDark,
    required this.onThemeToggle,
    required this.onRoleSwitch,
    required this.onLogout,
    required this.showRoleActions,
  });

  final bool isDark;
  final VoidCallback onThemeToggle;
  final VoidCallback onRoleSwitch;
  final VoidCallback onLogout;
  final bool showRoleActions;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Expanded(
            child: Text(
              '09:41 · GPS',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'JetBrains Mono',
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Row(
            children: [
              IconButton(
                tooltip: isDark ? 'Svetla tema' : 'Tamna tema',
                icon: Icon(
                  isDark ? Icons.wb_sunny_outlined : Icons.brightness_4_outlined,
                  size: 16,
                  color: context.textMuted,
                ),
                onPressed: onThemeToggle,
                constraints: const BoxConstraints(),
                padding: EdgeInsets.zero,
              ),
              if (showRoleActions) ...[
                const SizedBox(width: 8),
                _MiniButton(
                  label: 'Prebaci ulogu',
                  onPressed: onRoleSwitch,
                ),
                const SizedBox(width: 8),
                _MiniButton(
                  label: 'Odjava',
                  onPressed: onLogout,
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniButton extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;

  const _MiniButton({required this.label, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onPressed,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: context.bgCard,
          border: Border.all(color: context.border),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            fontFamily: 'Plus Jakarta Sans',
          ),
        ),
      ),
    );
  }
}