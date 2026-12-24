import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/app_colors.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/shared/failure_text.dart';
import 'package:ajdabiya_play/shared/widgets/load_gate.dart';
import 'package:ajdabiya_play/state/booking_controller.dart' show ReviewList;
import 'package:ajdabiya_play/state/outcome.dart';

/// Five stars, filled up to [value]. Pass [onChanged] to make them tappable.
class StarRow extends StatelessWidget {
  const StarRow({super.key, required this.value, this.size = 16, this.onChanged});

  final double value;
  final double size;
  final ValueChanged<int>? onChanged;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.appColors;
    final UiPalette p = context.ui;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (int i = 1; i <= 5; i++)
          Semantics(
            label: onChanged == null ? null : context.t('$i من 5', '$i of 5'),
            child: UiPressable(
              onTap: onChanged == null ? null : () => onChanged!(i),
              builder: (BuildContext context, Set<WidgetState> s) => Padding(
                padding: EdgeInsets.all(onChanged == null ? 0 : 4),
                child: Icon(
                  value >= i - 0.25
                      ? Icons.star_rounded
                      : (value >= i - 0.75 ? Icons.star_half_rounded : Icons.star_border_rounded),
                  size: size,
                  color: value >= i - 0.75 ? c.rating : p.mutedForeground,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// The reviews of a pitch: the score, the latest few, and a way to add one.
class ReviewsSection extends StatelessWidget {
  const ReviewsSection({super.key, required this.venue});

  final Venue venue;

  static const int _preview = 3;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    Future<void> load() => app.booking.loadReviews(venue.id);
    return LoadOnce(
      load: load,
      child: Watch(
        on: <Listenable>[app.booking, app.directory],
        builder: (BuildContext context) {
          final ReviewList list = app.booking.reviewsOf(venue.id);
          final List<VenueReview> reviews = list.reviews;
          final Venue now = app.directory.venue(venue.id) ?? venue;
          final double rating = now.rating;
          final int count = now.reviewCount;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Text(
                    count == 0 ? '—' : rating.toStringAsFixed(1),
                    style: context.tH3.copyWith(fontSize: 34, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        StarRow(value: rating, size: 18),
                        const SizedBox(height: 2),
                        Text(
                          context.countOf(
                            count,
                            ar: ('تقييم', 'تقييمان', 'تقييمات', 'تقييماً'),
                            en: ('review', 'reviews'),
                          ),
                          style: context.tMutedSm,
                        ),
                      ],
                    ),
                  ),
                  if (list.canReview)
                    UiButton(
                      label: context.t('قيّم الملعب', 'Rate this pitch'),
                      icon: Icons.rate_review_outlined,
                      variant: UiButtonVariant.outline,
                      size: UiButtonSize.sm,
                      onPressed: () => showReviewSheet(context, venue),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              if (!list.ready)
                list.failure == null
                    ? const ListSkeleton(rows: 2, padding: EdgeInsets.zero)
                    : FailureView(failure: list.failure!, retry: load)
              else if (reviews.isEmpty)
                Text(
                  context.t(
                    'لا تقييمات مكتوبة بعد. يمكن لمن لعب في الملعب أن يقيّمه.',
                    'No written reviews yet. Anyone who played here can rate it.',
                  ),
                  style: context.tMuted,
                )
              else ...<Widget>[
                UiGroup(
                  children: <Widget>[
                    for (final VenueReview r in reviews.take(_preview)) _ReviewTile(review: r),
                  ],
                ),
                if (reviews.length > _preview)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: UiButton(
                      label: context.t(
                        'عرض كل التقييمات (${reviews.length})',
                        'See all reviews (${reviews.length})',
                      ),
                      variant: UiButtonVariant.ghost,
                      size: UiButtonSize.sm,
                      onPressed: () => showUiSheet<void>(
                        context,
                        title: context.t('كل التقييمات', 'All reviews'),
                        builder: (BuildContext ctx) => UiGroup(
                          children: <Widget>[for (final VenueReview r in reviews) _ReviewTile(review: r)],
                        ),
                      ),
                    ),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _ReviewTile extends StatelessWidget {
  const _ReviewTile({required this.review});

  final VenueReview review;

  @override
  Widget build(BuildContext context) {
    final UserProfile u = context.app.directory.user(review.userId);
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              UiAvatar(
                name: u.displayName(arabic: context.isArabic),
                photo: u.photo,
                seed: u.id,
                size: 34,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      u.displayName(arabic: context.isArabic),
                      style: context.tLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(context.fmtAgo(review.at), style: context.tMutedSm),
                  ],
                ),
              ),
              StarRow(value: review.stars.toDouble(), size: 15),
            ],
          ),
          if (review.text.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            Text(review.text, style: context.tBody.copyWith(height: 1.5)),
          ],
        ],
      ),
    );
  }
}

/// Stars and a few words about a pitch the person has played at.
Future<void> showReviewSheet(BuildContext context, Venue venue) {
  return showUiSheet<void>(
    context,
    title: context.t('قيّم ${context.bi(venue.name)}', 'Rate ${context.bi(venue.name)}'),
    builder: (BuildContext ctx) => _ReviewForm(venue: venue),
  );
}

class _ReviewForm extends StatefulWidget {
  const _ReviewForm({required this.venue});

  final Venue venue;

  @override
  State<_ReviewForm> createState() => _ReviewFormState();
}

class _ReviewFormState extends State<_ReviewForm> {
  final TextEditingController _text = TextEditingController();
  int _stars = 0;
  bool _busy = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final String done = context.t('شكراً على تقييمك', 'Thanks for your review');
    setState(() => _busy = true);
    final Outcome<void> r = await context.app.booking.addReview(widget.venue.id, _stars, _text.text);
    if (!mounted) {
      return;
    }
    setState(() => _busy = false);
    if (!showFailure(context, r)) {
      Navigator.of(context).pop();
      UiToast.success(done);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const SizedBox(height: 4),
        Center(
          child: StarRow(
            value: _stars.toDouble(),
            size: 38,
            onChanged: (int v) => setState(() => _stars = v),
          ),
        ),
        const SizedBox(height: 14),
        UiTextField(
          controller: _text,
          label: context.t('تعليقك (اختياري)', 'Your comment (optional)'),
          hint: context.t('كيف كانت الأرضية والإضاءة والخدمة؟', 'How were the surface, lights and service?'),
          minLines: 3,
          maxLines: 5,
          maxLength: 300,
          showCounter: true,
        ),
        const SizedBox(height: 16),
        UiButton(
          label: context.t('نشر التقييم', 'Post review'),
          size: UiButtonSize.lg,
          expand: true,
          loading: _busy,
          onPressed: _stars == 0 ? null : _send,
        ),
      ],
    );
  }
}
