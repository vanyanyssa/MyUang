import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/theme/app_theme.dart';
import '../bloc/sync/sync_cubit.dart';

/// Badge kompak untuk menampilkan status sinkronisasi lokal <-> Firebase
/// dan memicu sinkronisasi manual saat disentuh.
class SyncStatusBadge extends StatelessWidget {
  final bool compact;

  const SyncStatusBadge({super.key, this.compact = false});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SyncCubit, SyncState>(
      builder: (context, state) {
        final (color, icon) = switch (state.status) {
          SyncVisualState.synced => (AppTheme.incomeColor, Icons.cloud_done_rounded),
          SyncVisualState.syncing => (
              Theme.of(context).colorScheme.primary,
              Icons.sync_rounded,
            ),
          SyncVisualState.pending => (
              AppTheme.warningColor,
              Icons.cloud_upload_rounded,
            ),
          SyncVisualState.offline => (Colors.blueGrey, Icons.cloud_off_rounded),
          SyncVisualState.error => (
              AppTheme.expenseColor,
              Icons.sync_problem_rounded,
            ),
          SyncVisualState.localOnly => (Colors.blueGrey, Icons.storage_rounded),
        };

        return Tooltip(
          message: state.errorMessage ?? state.label,
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: state.status == SyncVisualState.syncing
                ? null
                : () => context.read<SyncCubit>().syncNow(),
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 8 : 10,
                vertical: 5,
              ),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (state.status == SyncVisualState.syncing)
                    SizedBox(
                      width: 13,
                      height: 13,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: color,
                      ),
                    )
                  else
                    Icon(icon, size: 14, color: color),
                  if (!compact) ...[
                    const SizedBox(width: 5),
                    Text(
                      state.label,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: color,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
