import 'package:flutter/material.dart';

import '../../../core/localization/app_locale.dart';
import '../../../core/theme/app_colors.dart';
import '../services/post_upload_controller.dart';

/// A small card at the top of the app while a post uploads in the
/// background (like Facebook): progress, then "Posted", or a clear
/// "Couldn't post" with Retry. It never blocks the screen underneath.
class PostUploadOverlay extends StatelessWidget {
  const PostUploadOverlay({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = PostUploadController.instance;
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final job = controller.current;
        final waiting = controller.jobs
            .where((j) => j.status == PostUploadStatus.posting)
            .length;
        return Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: SafeArea(
            bottom: false,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 260),
              transitionBuilder: (child, animation) => SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, -1.2),
                  end: Offset.zero,
                ).animate(
                  CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
                ),
                child: FadeTransition(opacity: animation, child: child),
              ),
              child: job == null
                  ? const SizedBox(key: ValueKey('none'), width: double.infinity)
                  : Center(
                      key: ValueKey(job.clientPostId),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 440),
                          child: _Card(job: job, more: waiting > 1 ? waiting - 1 : 0),
                        ),
                      ),
                    ),
            ),
          ),
        );
      },
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.job, required this.more});

  final PostUploadJob job;
  final int more;

  @override
  Widget build(BuildContext context) {
    final controller = PostUploadController.instance;
    final failed = job.status == PostUploadStatus.failed;
    final posted = job.status == PostUploadStatus.posted;
    final title = failed
        ? tr('Couldn\'t post', 'No se pudo publicar')
        : posted
        ? tr('Posted', 'Publicado')
        : tr('Posting…', 'Publicando…');
    final subtitle = failed
        ? tr('Your post is saved. Try again.', 'Tu publicación está guardada. Inténtalo de nuevo.')
        : posted
        ? tr('Your post is live on BRIMX.', 'Tu publicación ya está en BRIMX.')
        : more > 0
        ? tr('$more more waiting', '$more más en espera')
        : job.text.isNotEmpty
        ? job.text
        : (job.isVideo ? tr('Video', 'Video') : tr('Photo', 'Foto'));

    return Material(
      color: AppColors.white,
      elevation: 6,
      shadowColor: Colors.black.withValues(alpha: .18),
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 9, 8, 9),
            child: Row(
              children: [
                _Thumb(job: job),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: failed ? AppColors.error : AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (failed) ...[
                  TextButton(
                    onPressed: () => controller.retry(job),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.primary,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      minimumSize: const Size(0, 36),
                      textStyle: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    child: Text(tr('Retry', 'Reintentar')),
                  ),
                  IconButton(
                    tooltip: tr('Discard', 'Descartar'),
                    visualDensity: VisualDensity.compact,
                    onPressed: () => controller.discard(job),
                    icon: const Icon(
                      Icons.close_rounded,
                      size: 20,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ] else if (posted)
                  const Padding(
                    padding: EdgeInsets.only(right: 6),
                    child: Icon(
                      Icons.check_circle_rounded,
                      color: AppColors.success,
                      size: 24,
                    ),
                  )
                else
                  const Padding(
                    padding: EdgeInsets.only(right: 8),
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (!failed)
            LinearProgressIndicator(
              minHeight: 3,
              value: posted ? 1 : (job.progress <= 0 ? null : job.progress),
              backgroundColor: AppColors.divider,
              color: posted ? AppColors.success : AppColors.primary,
            ),
        ],
      ),
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb({required this.job});

  final PostUploadJob job;

  @override
  Widget build(BuildContext context) {
    final bytes = job.bytes;
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: 40,
        height: 40,
        child: job.hasImage && bytes != null
            ? Image.memory(bytes, fit: BoxFit.cover, gaplessPlayback: true)
            : ColoredBox(
                color: AppColors.primary.withValues(alpha: .08),
                child: Icon(
                  job.isVideo ? Icons.videocam_rounded : Icons.edit_note_rounded,
                  color: AppColors.primary,
                  size: 22,
                ),
              ),
      ),
    );
  }
}
