import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/app/nav.dart';
import 'package:ajdabiya_play/core/theme/app_colors.dart';
import 'package:ajdabiya_play/core/theme/app_gradients.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/core/util/libya_time.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/shared/guest_gate.dart';
import 'package:ajdabiya_play/shared/venue_text.dart';
import 'package:ajdabiya_play/shared/widgets/media_view.dart';
import 'package:ajdabiya_play/shared/widgets/status_chip.dart';

/// The heart that saves a pitch. Guests are asked to sign in first.
class FavoriteButton extends StatelessWidget {
  const FavoriteButton({super.key, required this.venueId, this.onImage = true});

  final String venueId;

  /// On a photo the heart sits on a dark disc so it stays visible.
  final bool onImage;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final AppColors c = context.appColors;
    return Watch(
      on: <Listenable>[app.booking, app.directory],
      builder: (BuildContext context) {
        final bool saved = app.booking.isFavorite(venueId);
        final String label = saved
            ? context.t('إزالة من المفضلة', 'Remove from favourites')
            : context.t('إضافة إلى المفضلة', 'Add to favourites');
        return UiPressable(
          onTap: () {
            if (!requireAccount(
              context,
              reason: context.t(
                'سجّل الدخول لتحفظ ملاعبك المفضلة.',
                'Sign in to save your favourite pitches.',
              ),
            )) {
              return;
            }
            app.booking.toggleFavorite(venueId);
          },
          semanticLabel: label,
          builder: (BuildContext context, Set<WidgetState> s) => Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: onImage ? Colors.black.withValues(alpha: 0.45) : context.ui.accent,
              shape: BoxShape.circle,
              boxShadow: s.contains(WidgetState.focused) ? context.ui.focusRing() : null,
            ),
            child: Icon(
              saved ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              size: 20,
              color: saved ? c.like : (onImage ? Colors.white : context.ui.foreground),
            ),
          ),
        );
      },
    );
  }
}

/// A pitch in the list: picture, name, price, rating and today's free hours.
class VenueCard extends StatelessWidget {
  const VenueCard({super.key, required this.venue});

  final Venue venue;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final UiPalette p = context.ui;
    final AppColors c = context.appColors;
    return Watch(
      on: <Listenable>[app.booking],
      builder: (BuildContext context) {
        final int free = app.booking.freeSlots(venue, clockNow());
        final bool known = app.booking.hoursLoad.ready;
        final String name = context.bi(venue.name);
        return UiCard(
          clip: true,
          padding: EdgeInsets.zero,
          onTap: () => openVenue(context, venue.id),
          semanticLabel: '$name, ${context.fmtMoney(venue.pricePerHour)} ${context.t('للساعة', 'per hour')}',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              AspectRatio(
                aspectRatio: 16 / 8,
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    PitchPicture(venue, small: false),
                    const DecoratedBox(decoration: BoxDecoration(gradient: AppGradients.scrimBottom)),
                    PositionedDirectional(top: 8, end: 8, child: FavoriteButton(venueId: venue.id)),
                    PositionedDirectional(
                      bottom: 10,
                      start: 12,
                      child: Row(
                        children: <Widget>[
                          UiBadge(venue.type.code, variant: UiBadgeVariant.secondary, dense: true),
                          const SizedBox(width: 6),
                          UiBadge(
                            context.bi(venue.surface.label),
                            variant: UiBadgeVariant.secondary,
                            dense: true,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            name,
                            style: context.tTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          context.fmtMoney(venue.pricePerHour),
                          style: context.tTitle.copyWith(color: p.primaryInk, fontWeight: FontWeight.w800),
                        ),
                        Text(' ${context.t('/ساعة', '/hr')}', style: context.tMutedSm),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: <Widget>[
                        Icon(Icons.place_outlined, size: 15, color: p.mutedForeground),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            venuePlace(context, venue),
                            style: context.tMutedSm,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: <Widget>[
                        Icon(
                          Icons.star_rounded,
                          size: 17,
                          color: venue.reviewCount == 0 ? p.mutedForeground : c.rating,
                        ),
                        const SizedBox(width: 3),
                        if (venue.reviewCount == 0)
                          Text(context.t('جديد', 'New'), style: context.tMutedSm)
                        else ...<Widget>[
                          Text(
                            venue.rating.toStringAsFixed(1),
                            style: context.tLabel.copyWith(fontWeight: FontWeight.w800),
                          ),
                          Text(' (${venue.reviewCount})', style: context.tMutedSm),
                        ],
                        const Spacer(),
                        Flexible(
                          child: !known
                              ? const SizedBox.shrink()
                              : free > 0
                              ? StatusChip(
                                  status: c.success,
                                  icon: Icons.schedule_rounded,
                                  label: context.countOf(
                                    free,
                                    ar: ('موعد اليوم', 'موعدان اليوم', 'مواعيد اليوم', 'موعداً اليوم'),
                                    en: ('slot today', 'slots today'),
                                  ),
                                )
                              : NeutralChip(
                                  icon: Icons.event_busy_rounded,
                                  label: context.t('لا مواعيد اليوم', 'No slots today'),
                                ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
