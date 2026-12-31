import 'dart:async';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/localization/app_locale.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_snackbar.dart';
import '../../shop/services/shop_service.dart';
import '../../shop/widgets/shop_ui.dart';
import '../models/brio_event.dart';
import '../models/live_ring.dart';
import '../services/live_ring_service.dart';

/// Event page block (RF-008 – RF-013): likes, comments and share; the live
/// fight while the event is in progress; reviews after it is completed.
/// Shows what it already has straight away and refreshes quietly.
class EventLiveSection extends StatefulWidget {
  const EventLiveSection({super.key, required this.event});
  final BrioEvent event;

  @override
  State<EventLiveSection> createState() => _EventLiveSectionState();
}

class _EventLiveSectionState extends State<EventLiveSection> {
  static final Map<String, Map<String, dynamic>> _cache = {};
  final _shop = ShopService.instance;
  final _comment = TextEditingController();
  Map<String, dynamic>? _data;
  LiveRingResponse? _ring;
  Timer? _tick;
  bool _sending = false;

  String get _id => widget.event.eventId;
  bool get _live => widget.event.status.toUpperCase() == 'IN_PROGRESS';

  @override
  void initState() {
    super.initState();
    _data = _cache[_id];
    _load();
    if (_live) {
      _loadRing();
      _tick = Timer.periodic(const Duration(seconds: 5), (_) => _loadRing());
    }
  }

  @override
  void dispose() {
    _tick?.cancel();
    _comment.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final d = await _shop.eventSocial(_id);
      _cache[_id] = d;
      if (mounted) setState(() => _data = d);
    } catch (_) {
      // Event not open for interactions (draft, cancelled): the block stays hidden.
    }
  }

  Future<void> _loadRing() async {
    try {
      final r = await LiveRingService().getLiveRing(eventId: _id, ringId: 'ring-1');
      if (mounted) setState(() => _ring = r);
    } catch (_) {}
  }

  Future<void> _like() async {
    final d = _data;
    if (d == null) return;
    final next = d['liked'] != true;
    setState(() {
      d['liked'] = next;
      d['likes'] = ((d['likes'] as num? ?? 0) + (next ? 1 : -1)).clamp(0, 1 << 30);
    });
    try {
      final r = await _shop.likeEvent(_id, next);
      if (mounted) setState(() => d..['liked'] = r['liked']..['likes'] = r['likes']);
    } catch (e) {
      if (mounted) AppSnackbar.error(context, message: shopErrorText(e));
      _load();
    }
  }

  Future<void> _share() async {
    final e = widget.event;
    final text = tr('${e.eventName} on BRIMX. Join me there!', '${e.eventName} en BRIMX. ¡Nos vemos ahí!');
    await SharePlus.instance.share(ShareParams(text: text));
    try {
      final r = await _shop.shareEvent(_id);
      if (mounted) setState(() => _data?['shares'] = r['shares']);
    } catch (_) {}
  }

  Future<void> _send() async {
    final text = _comment.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      final r = await _shop.commentEvent(_id, text);
      _comment.clear();
      if (!mounted) return;
      FocusScope.of(context).unfocus();
      setState(() {
        final list = [Map<String, dynamic>.from(r['comment'] as Map), ...((_data?['commentList'] as List?) ?? const [])];
        _data?['commentList'] = list;
        _data?['comments'] = ((_data?['comments'] as num?) ?? 0) + 1;
      });
    } catch (e) {
      if (mounted) AppSnackbar.error(context, message: shopErrorText(e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _deleteComment(Map<String, dynamic> c) async {
    try {
      await _shop.deleteEventComment(_id, '${c['commentId']}');
      _load();
    } catch (e) {
      if (mounted) AppSnackbar.error(context, message: shopErrorText(e));
    }
  }

  Future<void> _review() async {
    final done = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _ReviewSheet(eventId: _id, eventName: widget.event.eventName),
    );
    if (done == true) _load();
  }

  Future<void> _likeReview(Map<String, dynamic> r) async {
    final next = r['liked'] != true;
    setState(() {
      r['liked'] = next;
      r['likes'] = ((r['likes'] as num? ?? 0) + (next ? 1 : -1)).clamp(0, 1 << 30);
    });
    try {
      final res = await _shop.likeReview(_id, '${r['userId']}', next);
      if (mounted) setState(() => r['likes'] = res['likes']);
    } catch (_) {
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    if (d == null) return const SizedBox.shrink();
    final comments = ((d['commentList'] as List?) ?? const []).whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList();
    final reviews = ((d['reviews'] as List?) ?? const []).whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList();
    final completed = '${d['status']}' == 'COMPLETED';
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _ActionBar(
        liked: d['liked'] == true,
        likes: (d['likes'] as num? ?? 0).toInt(),
        comments: (d['comments'] as num? ?? 0).toInt(),
        onLike: _like,
        onShare: _share,
      ),
      if (_live && _ring != null) ...[
        const SizedBox(height: 16),
        ShopSectionLabel(tr('Live fight', 'Pelea en vivo')),
        _LiveFight(ring: _ring!),
      ],
      if (completed) ...[
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: ShopSectionLabel(tr('Reviews', 'Reseñas'))),
          if (d['rating'] != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text('★ ${d['rating']} (${d['reviewCount']})',
                  style: shopText(12.5, weight: FontWeight.w700, color: ShopColors.goldDeep)),
            ),
        ]),
        if (d['canReview'] == true) ...[
          ShopButton(label: tr('Rate this event', 'Califica este evento'), icon: Icons.star_outline_rounded, gold: true, onTap: _review),
          const SizedBox(height: 10),
        ],
        if (reviews.isEmpty)
          Text(tr('No reviews yet.', 'Aún no hay reseñas.'), style: shopText(12.5, color: ShopColors.muted))
        else
          ShopCard(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 4),
            child: Column(children: [for (final r in reviews) _ReviewRow(r: r, onLike: () => _likeReview(r))]),
          ),
      ],
      const SizedBox(height: 16),
      ShopSectionLabel(tr('Comments', 'Comentarios')),
      ShopCard(
        padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
        child: Row(children: [
          Expanded(
            child: TextField(
              controller: _comment,
              maxLength: 500,
              minLines: 1,
              maxLines: 3,
              style: shopText(13.5),
              decoration: InputDecoration(
                hintText: tr('Write a comment…', 'Escribe un comentario…'),
                hintStyle: shopText(13, color: ShopColors.faint),
                border: InputBorder.none,
                counterText: '',
              ),
            ),
          ),
          IconButton(
            onPressed: _sending ? null : _send,
            icon: Container(
              width: 38,
              height: 38,
              decoration: const BoxDecoration(color: ShopColors.navy, shape: BoxShape.circle),
              child: const Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 19),
            ),
          ),
        ]),
      ),
      if (comments.isNotEmpty) ...[
        const SizedBox(height: 10),
        ShopCard(
          padding: const EdgeInsets.fromLTRB(14, 4, 6, 4),
          child: Column(children: [
            for (final c in comments) _CommentRow(c: c, onDelete: c['mine'] == true ? () => _deleteComment(c) : null),
          ]),
        ),
      ],
    ]);
  }
}

String _ago(String iso) {
  final t = DateTime.tryParse(iso)?.toLocal();
  if (t == null) return '';
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 1) return tr('now', 'ahora');
  if (d.inMinutes < 60) return '${d.inMinutes} min';
  if (d.inHours < 24) return '${d.inHours} h';
  return '${d.inDays} d';
}

String _initials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  return (parts.first[0] + (parts.length > 1 ? parts[1][0] : '')).toUpperCase();
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.name, required this.photo, this.size = 32});
  final String name;
  final String photo;
  final double size;

  @override
  Widget build(BuildContext context) => CircleAvatar(
    radius: size / 2,
    backgroundColor: ShopColors.navy,
    backgroundImage: photo.isNotEmpty ? NetworkImage(photo) : null,
    child: photo.isEmpty ? Text(_initials(name), style: shopText(size * .36, weight: FontWeight.w800, color: Colors.white)) : null,
  );
}

class _ActionBar extends StatelessWidget {
  const _ActionBar({required this.liked, required this.likes, required this.comments, required this.onLike, required this.onShare});
  final bool liked;
  final int likes;
  final int comments;
  final VoidCallback onLike;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    Widget item(IconData icon, String label, VoidCallback? onTap, {Color? color}) => Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 20, color: color ?? ShopColors.navy),
            const SizedBox(width: 6),
            Text(label, maxLines: 1, style: shopText(13, weight: FontWeight.w700, color: color ?? ShopColors.ink)),
          ]),
        ),
      ),
    );
    return ShopCard(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      child: Row(children: [
        item(liked ? Icons.favorite_rounded : Icons.favorite_border_rounded, _compact(likes), onLike,
            color: liked ? AppColors.error : null),
        item(Icons.chat_bubble_outline_rounded, _compact(comments), null),
        item(Icons.reply_rounded, tr('Share', 'Compartir'), onShare),
      ]),
    );
  }

  static String _compact(int n) => n >= 1000 ? '${(n / 1000).toStringAsFixed(n >= 10000 ? 0 : 1)}k' : '$n';
}

class _LiveFight extends StatelessWidget {
  const _LiveFight({required this.ring});
  final LiveRingResponse ring;

  @override
  Widget build(BuildContext context) {
    final m = ring.currentMatch;
    final r = ring.ring;
    if (m == null) {
      return ShopCard(
        child: Text(tr('Waiting for the next fight to start.', 'Esperando que empiece la siguiente pelea.'),
            style: shopText(13, color: ShopColors.muted)),
      );
    }
    Widget side(String name, String photo, Color c, String corner) => SizedBox(
      width: 110,
      child: Column(children: [
        CircleAvatar(
          radius: 24,
          backgroundColor: c,
          backgroundImage: photo.isNotEmpty ? NetworkImage(photo) : null,
          child: photo.isEmpty ? Text(_initials(name), style: shopText(15, weight: FontWeight.w800, color: Colors.white)) : null,
        ),
        const SizedBox(height: 6),
        Text(name, maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis, style: shopText(12.5, weight: FontWeight.w700)),
        Text(corner, maxLines: 1, style: shopText(10.5, color: ShopColors.faint)),
      ]),
    );
    String nameOf(dynamic f) {
      final b = f.boxer;
      final ring = '${b.ringName}'.trim();
      return ring.isNotEmpty ? ring : '${b.fullName}';
    }
    final next = ring.nextMatch;
    return ShopCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      child: Column(children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          side(nameOf(m.fighterA), m.fighterA.boxer.profilePhotoUrl, AppColors.error, tr('Red', 'Rojo')),
          Column(children: [
            Text(tr('ROUND ${r.currentRound}', 'ROUND ${r.currentRound}'), style: shopText(11, weight: FontWeight.w700, color: ShopColors.faint)),
            Text(r.formattedRemainingTime, style: shopText(24, weight: FontWeight.w800, color: ShopColors.navy)),
            Text(r.phaseLabel, maxLines: 1, style: shopText(10.5, weight: FontWeight.w700, color: ShopColors.goldDeep)),
          ]),
          side(nameOf(m.fighterB), m.fighterB.boxer.profilePhotoUrl, ShopColors.blue, tr('Blue', 'Azul')),
        ]),
        if (next != null) ...[
          const Divider(height: 22, color: ShopColors.line),
          Row(children: [
            Text(tr('Next', 'Siguiente'), style: shopText(11.5, color: ShopColors.muted)),
            const SizedBox(width: 8),
            Expanded(
              child: Text('${nameOf(next.fighterA)} vs ${nameOf(next.fighterB)}', maxLines: 1, softWrap: false,
                  overflow: TextOverflow.ellipsis, style: shopText(12, weight: FontWeight.w700)),
            ),
          ]),
        ],
      ]),
    );
  }
}

class _CommentRow extends StatelessWidget {
  const _CommentRow({required this.c, this.onDelete});
  final Map<String, dynamic> c;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 9),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _Avatar(name: '${c['name']}', photo: '${c['photo'] ?? ''}'),
      const SizedBox(width: 10),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text.rich(
            TextSpan(children: [
              TextSpan(text: '${c['name']}', style: shopText(12.5, weight: FontWeight.w700)),
              TextSpan(text: ' · ${_ago('${c['at']}')}', style: shopText(11, color: ShopColors.faint)),
            ]),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text('${c['text']}', style: shopText(12.5, color: ShopColors.muted, height: 1.4)),
        ]),
      ),
      if (onDelete != null)
        IconButton(
          onPressed: onDelete,
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.delete_outline_rounded, size: 18, color: ShopColors.faint),
        ),
    ]),
  );
}

class _ReviewRow extends StatelessWidget {
  const _ReviewRow({required this.r, required this.onLike});
  final Map<String, dynamic> r;
  final VoidCallback onLike;

  @override
  Widget build(BuildContext context) {
    final rating = (r['rating'] as num? ?? 0).toInt();
    final comment = '${r['comment'] ?? ''}';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _Avatar(name: '${r['name']}', photo: '${r['photo'] ?? ''}', size: 34),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Text('${r['name']}', maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis,
                    style: shopText(12.5, weight: FontWeight.w700)),
              ),
              Text(_ago('${r['at']}'), style: shopText(11, color: ShopColors.faint)),
            ]),
            const SizedBox(height: 2),
            Text('★' * rating + '☆' * (5 - rating), style: shopText(13, color: ShopColors.gold)),
            if (comment.isNotEmpty) ...[
              const SizedBox(height: 3),
              Text(comment, style: shopText(12.5, color: ShopColors.muted, height: 1.4)),
            ],
            const SizedBox(height: 4),
            InkWell(
              onTap: onLike,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(r['liked'] == true ? Icons.favorite_rounded : Icons.favorite_border_rounded, size: 15,
                    color: r['liked'] == true ? AppColors.error : ShopColors.faint),
                const SizedBox(width: 4),
                Text('${r['likes'] ?? 0}', style: shopText(11.5, color: ShopColors.muted)),
              ]),
            ),
          ]),
        ),
      ]),
    );
  }
}

/// RF-011: 1–5 stars (required) and an optional comment; one per profile.
class _ReviewSheet extends StatefulWidget {
  const _ReviewSheet({required this.eventId, required this.eventName});
  final String eventId;
  final String eventName;

  @override
  State<_ReviewSheet> createState() => _ReviewSheetState();
}

class _ReviewSheetState extends State<_ReviewSheet> {
  int _stars = 0;
  final _text = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_stars == 0) {
      AppSnackbar.error(context, message: tr('Choose 1 to 5 stars.', 'Elige de 1 a 5 estrellas.'));
      return;
    }
    setState(() => _busy = true);
    try {
      await ShopService.instance.reviewEvent(widget.eventId, _stars, _text.text.trim());
      if (!mounted) return;
      AppSnackbar.success(context, message: tr('Thanks! Your review is published.', '¡Gracias! Tu reseña está publicada.'));
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) AppSnackbar.error(context, message: shopErrorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(20, 18, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
    child: SafeArea(
      top: false,
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(tr('How was the event?', '¿Qué tal estuvo el evento?'), style: shopText(17, weight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(widget.eventName, maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis, style: shopText(12.5, color: ShopColors.muted)),
        const SizedBox(height: 16),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var i = 1; i <= 5; i++)
            IconButton(
              iconSize: 38,
              onPressed: () => setState(() => _stars = i),
              icon: Icon(i <= _stars ? Icons.star_rounded : Icons.star_outline_rounded, color: ShopColors.gold),
            ),
        ]),
        const SizedBox(height: 8),
        TextField(
          controller: _text,
          maxLength: 600,
          minLines: 3,
          maxLines: 5,
          style: shopText(13.5),
          decoration: InputDecoration(
            hintText: tr('Tell others about it (optional)', 'Cuéntales a otros (opcional)'),
            hintStyle: shopText(13, color: ShopColors.faint),
            filled: true,
            fillColor: ShopColors.page,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
          ),
        ),
        const SizedBox(height: 12),
        ShopButton(label: tr('Publish review', 'Publicar reseña'), busy: _busy, onTap: _submit),
      ]),
    ),
  );
}
