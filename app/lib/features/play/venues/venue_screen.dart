import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/app/nav.dart';
import 'package:ajdabiya_play/core/theme/app_gradients.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/core/util/libya_time.dart';
import 'package:ajdabiya_play/data/models/media_file.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/features/play/booking/booking_screen.dart';
import 'package:ajdabiya_play/features/play/booking/slot_picker.dart' show SlotChoice;
import 'package:ajdabiya_play/features/play/play_labels.dart';
import 'package:ajdabiya_play/features/play/venues/venue_card.dart' show FavoriteButton;
import 'package:ajdabiya_play/features/play/venues/venue_reviews.dart';
import 'package:ajdabiya_play/shared/guest_gate.dart';
import 'package:ajdabiya_play/shared/open_link.dart';
import 'package:ajdabiya_play/shared/venue_text.dart';
import 'package:ajdabiya_play/shared/widgets/load_gate.dart';
import 'package:ajdabiya_play/shared/widgets/media_view.dart';
import 'package:ajdabiya_play/shared/widgets/photo_viewer.dart';
import 'package:ajdabiya_play/state/booking_controller.dart' show SlotInfo;
import 'package:flutter/services.dart' show Clipboard, ClipboardData, SystemUiOverlayStyle;

/// One pitch: pictures, price, hours, what it offers, who rated it, and a
/// way to book it.
class VenueScreen extends StatefulWidget {
  const VenueScreen({super.key, required this.venueId});

  final String venueId;

  @override
  State<VenueScreen> createState() => _VenueScreenState();
}

class _VenueScreenState extends State<VenueScreen> {
  static const double _headerHeight = 250;

  final ScrollController _scroll = ScrollController();
  bool _collapsed = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    final bool collapsed = _scroll.hasClients && _scroll.offset > _headerHeight - 96;
    if (collapsed != _collapsed) {
      setState(() => _collapsed = collapsed);
    }
  }

  void _book(Venue venue, [SlotChoice? initial]) {
    if (!requireAccount(
      context,
      reason: context.t('سجّل الدخول لتحجز ملعباً.', 'Sign in to book a pitch.'),
    )) {
      return;
    }
    pushScreen<void>(context, BookingScreen(venueId: venue.id, initial: initial));
  }

  Future<void> _shareLink(Venue venue) async {
    final String done = context.t('تم نسخ رابط الملعب', 'Pitch link copied');
    await Clipboard.setData(ClipboardData(text: venueLink(context, venue.id)));
    UiToast.success(done);
  }

  Future<void> _refresh() async {
    final AppState app = context.app;
    await Future.wait(<Future<void>>[
      app.booking.loadVenue(widget.venueId),
      app.booking.loadHours(),
      app.booking.loadReviews(widget.venueId),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    Widget page(Widget body) => Scaffold(
      appBar: UiAppBar(title: context.t('الملعب', 'Pitch')),
      body: body,
    );
    return RemoteItem<Venue>(
      on: <Listenable>[app.directory],
      find: () => app.directory.venue(widget.venueId),
      load: () => app.booking.loadVenue(widget.venueId),
      skeleton: page(const CardListSkeleton(cards: 1, picture: 220)),
      gone: (BuildContext context) => page(
        UiEmpty(
          icon: Icons.stadium_outlined,
          title: context.t('لم نجد هذا الملعب', 'We could not find this pitch'),
          description: context.t(
            'ربما حُذف أو تغيّر رابطه.',
            'It may have been removed or its link changed.',
          ),
        ),
      ),
      builder: _page,
    );
  }

  Widget _page(BuildContext context, Venue venue) {
    final UiPalette p = context.ui;
    final String name = context.bi(venue.name);
    final bool open = venue.state == VenueState.active;
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          controller: _scroll,
          slivers: <Widget>[
            SliverAppBar(
              pinned: true,
              expandedHeight: _headerHeight,
              backgroundColor: p.background,
              surfaceTintColor: Colors.transparent,
              elevation: 0,
              scrolledUnderElevation: 0,
              automaticallyImplyLeading: false,
              systemOverlayStyle: _collapsed ? null : SystemUiOverlayStyle.light,
              shape: Border(bottom: BorderSide(color: _collapsed ? p.border : Colors.transparent)),
              leadingWidth: 56,
              leading: Center(
                child: _RoundButton(
                  icon: Icons.arrow_back_rounded,
                  tooltip: context.t('رجوع', 'Back'),
                  onImage: !_collapsed,
                  onTap: () => Navigator.of(context).maybePop(),
                ),
              ),
              titleSpacing: 4,
              title: AnimatedOpacity(
                opacity: _collapsed ? 1 : 0,
                duration: UiMotion.fast,
                child: Text(name, style: context.tTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
              actions: <Widget>[
                _RoundButton(
                  icon: Icons.ios_share_rounded,
                  tooltip: context.t('مشاركة الملعب', 'Share this pitch'),
                  onImage: !_collapsed,
                  onTap: () => _shareLink(venue),
                ),
                const SizedBox(width: 8),
                FavoriteButton(venueId: venue.id, onImage: !_collapsed),
                const SizedBox(width: 12),
              ],
              flexibleSpace: FlexibleSpaceBar(
                collapseMode: CollapseMode.parallax,
                background: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    _Photos(venue: venue),
                    const IgnorePointer(
                      child: DecoratedBox(decoration: BoxDecoration(gradient: AppGradients.scrimTop)),
                    ),
                    const IgnorePointer(
                      child: DecoratedBox(decoration: BoxDecoration(gradient: AppGradients.scrimBottom)),
                    ),
                    PositionedDirectional(
                      bottom: 14,
                      start: 16,
                      child: Row(
                        children: <Widget>[
                          UiBadge(venue.type.code, variant: UiBadgeVariant.secondary),
                          const SizedBox(width: 6),
                          UiBadge(context.bi(venue.surface.label), variant: UiBadgeVariant.secondary),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: UiMaxWidth(
                maxWidth: 640,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                  child: _Body(venue: venue, onBook: _book),
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: UiStickyBar(
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(context.t('السعر', 'Price'), style: context.tMutedSm),
                  Text(
                    '${context.fmtMoney(venue.pricePerHour)} ${context.t('/ساعة', '/hr')}',
                    style: context.tTitle.copyWith(color: p.primaryInk, fontWeight: FontWeight.w800),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            UiButton(
              label: open
                  ? context.t('احجز الآن', 'Book now')
                  : context.t('الحجز متوقف', 'Not taking bookings'),
              icon: open ? Icons.event_available_rounded : Icons.event_busy_rounded,
              variant: UiButtonVariant.gradient,
              size: UiButtonSize.lg,
              onPressed: open ? () => _book(venue) : null,
            ),
          ],
        ),
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.icon, required this.tooltip, required this.onTap, required this.onImage});

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  /// On the photo the disc is dark so the icon stays visible; once the bar is
  /// solid it is a quiet grey one.
  final bool onImage;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    return UiPressable(
      onTap: onTap,
      semanticLabel: tooltip,
      builder: (BuildContext context, Set<WidgetState> s) => AnimatedContainer(
        duration: UiMotion.fast,
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: onImage ? Colors.black.withValues(alpha: 0.45) : p.accent,
          shape: BoxShape.circle,
          boxShadow: s.contains(WidgetState.focused) ? p.focusRing() : null,
        ),
        child: Icon(icon, size: 20, color: onImage ? Colors.white : p.foreground),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.venue, required this.onBook});

  final Venue venue;
  final void Function(Venue venue, [SlotChoice? initial]) onBook;

  Future<void> _copyPhone(BuildContext context) async {
    final String done = context.t('تم نسخ الرقم', 'Number copied');
    await Clipboard.setData(ClipboardData(text: venue.phone));
    UiToast.success(done);
  }

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    final DateTime open = DateTime(2026, 1, 1, venue.openHour);
    // A closing hour past 24 means the small hours of the next day; DateTime
    // rolls it over by itself.
    final DateTime close = DateTime(2026, 1, 1, venue.closeHour);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(context.bi(venue.name), style: context.tH3),
        const SizedBox(height: 6),
        Row(
          children: <Widget>[
            Icon(Icons.place_outlined, size: 16, color: p.mutedForeground),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                venuePlace(context, venue, withCity: true),
                style: context.tMuted,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: <Widget>[
            StarRow(value: venue.rating, size: 17),
            const SizedBox(width: 6),
            Text(
              venue.reviewCount == 0
                  ? context.t('لا تقييمات بعد', 'Not rated yet')
                  : venue.rating.toStringAsFixed(1),
              style: venue.reviewCount == 0
                  ? context.tMutedSm
                  : context.tLabel.copyWith(fontWeight: FontWeight.w800),
            ),
            if (venue.reviewCount > 0) Text(' (${venue.reviewCount})', style: context.tMutedSm),
          ],
        ),
        const SizedBox(height: 18),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(
                child: _Stat(
                  icon: Icons.payments_outlined,
                  value: context.fmtMoney(venue.pricePerHour),
                  label: context.t('للساعة', 'per hour'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _Stat(
                  icon: Icons.groups_outlined,
                  value: venue.type.code,
                  label: context.t('${venue.type.players} لاعبين', '${venue.type.players} players'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _Stat(
                  icon: Icons.schedule_rounded,
                  value: '${context.fmtClock(open)}–${context.fmtClock(close)}',
                  label: context.t('ساعات العمل', 'open hours'),
                ),
              ),
            ],
          ),
        ),
        UiSectionHeader(
          title: context.t('مواعيد متاحة اليوم', 'Free today'),
          subtitle: context.t('حجز ساعة واحدة. اختر موعداً وأكمل.', 'One-hour slots. Pick one and carry on.'),
          padding: const EdgeInsets.fromLTRB(0, 24, 0, 10),
        ),
        _TodaySlots(venue: venue, onPick: (SlotChoice c) => onBook(venue, c), onMore: () => onBook(venue)),
        if (context.bi(venue.about).trim().isNotEmpty) ...<Widget>[
          UiSectionHeader(
            title: context.t('عن الملعب', 'About'),
            padding: const EdgeInsets.fromLTRB(0, 24, 0, 8),
          ),
          Text(context.bi(venue.about), style: context.tBody.copyWith(height: 1.6)),
        ],
        if (venue.facilities.isNotEmpty) ...<Widget>[
          UiSectionHeader(
            title: context.t('المرافق', 'Facilities'),
            padding: const EdgeInsets.fromLTRB(0, 24, 0, 10),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[for (final Facility f in venue.facilities) _FacilityTile(facility: f)],
          ),
        ],
        UiSectionHeader(
          title: context.t('الموقع والتواصل', 'Location and contact'),
          padding: const EdgeInsets.fromLTRB(0, 24, 0, 10),
        ),
        UiGroup(
          children: <Widget>[
            UiItem(
              leading: const UiIconBox(Icons.map_outlined),
              title: context.t('عرض على الخريطة', 'Show on the map'),
              subtitle: venuePlace(context, venue, withCity: true),
              trailing: Icon(Icons.open_in_new_rounded, size: 18, color: p.mutedForeground),
              onTap: () => openPitchOnMap(context, venue),
            ),
            if (venue.phone.isNotEmpty) ...<Widget>[
              UiItem(
                leading: const UiIconBox(Icons.call_outlined),
                title: context.t('اتصل بالملعب', 'Call the pitch'),
                subtitle: ltr(venue.phone),
                trailing: UiIconButton(
                  icon: Icons.content_copy_rounded,
                  tooltip: context.t('نسخ الرقم', 'Copy the number'),
                  size: UiButtonSize.sm,
                  iconColor: p.mutedForeground,
                  onPressed: () => _copyPhone(context),
                ),
                onTap: () => callPhone(context, venue.phone),
              ),
            ],
          ],
        ),
        UiSectionHeader(
          title: context.t('التقييمات', 'Reviews'),
          padding: const EdgeInsets.fromLTRB(0, 24, 0, 10),
        ),
        ReviewsSection(venue: venue),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.value, required this.label});

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    return UiCard(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Icon(icon, size: 20, color: p.primaryInk),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value, style: context.tLabel.copyWith(fontWeight: FontWeight.w800)),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: context.tMutedSm,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _FacilityTile extends StatelessWidget {
  const _FacilityTile({required this.facility});

  final Facility facility;

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(color: p.muted, borderRadius: UiRadius.rLg),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(facilityIcon(facility), size: 17, color: p.mutedForeground),
          const SizedBox(width: 8),
          Text(context.bi(facility.label), style: context.tLabel),
        ],
      ),
    );
  }
}

/// The free hours left today; tapping one starts a booking with it chosen.
class _TodaySlots extends StatelessWidget {
  const _TodaySlots({required this.venue, required this.onPick, required this.onMore});

  final Venue venue;
  final ValueChanged<SlotChoice> onPick;
  final VoidCallback onMore;

  static const int _shown = 8;
  static const int _minutes = 60;

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    return Watch(
      on: <Listenable>[app.booking],
      builder: (BuildContext context) {
        if (!app.booking.hoursLoad.ready) {
          return app.booking.hoursLoad.failure == null
              ? const UiSkeleton(height: 40, radius: 10)
              : FailureView(failure: app.booking.hoursLoad.failure!, retry: app.booking.loadHours);
        }
        final List<SlotInfo> free = app.booking
            .slotsFor(venue, clockNow(), _minutes)
            .where((SlotInfo s) => s.selectable)
            .toList();
        if (free.isEmpty) {
          return UiAlert(
            icon: Icons.event_busy_rounded,
            title: context.t('لا مواعيد متاحة اليوم', 'Nothing free today'),
            description: context.t(
              'الملعب محجوز أو أُغلق اليوم. تصفّح الأيام القادمة.',
              'The pitch is booked or closed for today. Look at the coming days.',
            ),
            action: UiButton(
              label: context.t('الأيام القادمة', 'Coming days'),
              variant: UiButtonVariant.outline,
              size: UiButtonSize.sm,
              onPressed: onMore,
            ),
          );
        }
        final List<SlotInfo> shown = free.take(_shown).toList();
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final SlotInfo s in shown)
              UiChip(
                label: context.fmtClock(s.start),
                selected: false,
                icon: Icons.schedule_rounded,
                onTap: () => onPick(SlotChoice(s.start, _minutes)),
              ),
            if (free.length > shown.length)
              UiChip(
                label: context.t('المزيد', 'More'),
                selected: false,
                icon: Icons.add_rounded,
                onTap: onMore,
              ),
          ],
        );
      },
    );
  }
}

/// The pitch's photos, swiped sideways; its drawn picture until it has any.
class _Photos extends StatefulWidget {
  const _Photos({required this.venue});

  final Venue venue;

  @override
  State<_Photos> createState() => _PhotosState();
}

class _PhotosState extends State<_Photos> {
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    final List<MediaFile> photos = widget.venue.photos;
    if (photos.isEmpty) {
      return PitchPicture(widget.venue, small: false);
    }
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        PageView.builder(
          itemCount: photos.length,
          onPageChanged: (int i) => setState(() => _page = i),
          itemBuilder: (BuildContext context, int i) => GestureDetector(
            onTap: () => openPhoto(context, file: photos[i], caption: context.bi(widget.venue.name)),
            child: MediaPicture(file: photos[i]),
          ),
        ),
        if (photos.length > 1)
          PositionedDirectional(
            bottom: 18,
            end: 16,
            child: DecoratedBox(
              decoration: const BoxDecoration(color: Color(0x99000000), borderRadius: UiRadius.rXl),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                child: Text(
                  ltr('${_page + 1} / ${photos.length}'),
                  style: context.tMutedSm.copyWith(color: const Color(0xFFFFFFFF)),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
