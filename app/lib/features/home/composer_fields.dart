import 'dart:async';

import 'package:ajdabiya_play/app/app_state.dart';
import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/app_colors.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/core/util/libya_time.dart';
import 'package:ajdabiya_play/data/models/play_models.dart';
import 'package:ajdabiya_play/data/models/user_models.dart';
import 'package:ajdabiya_play/shared/widgets/media_art.dart';
import 'package:ajdabiya_play/state/app_core.dart' show OutgoingFile;

/// The fields of a "player wanted" post.
class RecruitDraft {
  PlayPosition position = PlayPosition.mid;
  int spots = 2;

  /// 0 is today.
  int dayOffset = 1;
  int hour = 20;
  String? venueId;
  int price = 10;

  /// When the match starts, or null if the hour is not set yet.
  DateTime when(DateTime now) {
    final DateTime day = DateTime(now.year, now.month, now.day + dayOffset);
    return DateTime(day.year, day.month, day.day, hour);
  }
}

/// The fields of a result post.
class ResultDraft {
  String? teamA;
  String? teamB;
  int scoreA = 0;
  int scoreB = 0;
  String? mvpId;
  String? venueId;
}

/// The fields of a poll: two to four options and how long it stays open.
class PollDraft {
  PollDraft() : options = <TextEditingController>[TextEditingController(), TextEditingController()];

  final List<TextEditingController> options;
  int days = 1;

  static const int maxOptions = 4;

  List<String> get filled =>
      options.map((TextEditingController c) => c.text.trim()).where((String t) => t.isNotEmpty).toList();

  bool get hasDuplicates {
    final List<String> list = filled.map((String t) => t.toLowerCase()).toList();
    return list.toSet().length != list.length;
  }

  void dispose() {
    for (final TextEditingController c in options) {
      c.dispose();
    }
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(text, style: context.tLabel),
  );
}

// ------------------------------------------------------------------ media ----

/// The photo or clip of a post: a frame to tap, then what was chosen.
class MediaField extends StatelessWidget {
  const MediaField({
    super.key,
    required this.clip,
    required this.file,
    required this.cover,
    required this.onPick,
    required this.onRemove,
    required this.onCover,
  });

  /// A clip instead of a photo.
  final bool clip;
  final OutgoingFile? file;

  /// The drawn picture that covers a clip until it plays.
  final int cover;
  final VoidCallback onPick;
  final VoidCallback onRemove;
  final ValueChanged<int> onCover;

  Widget _frame(BuildContext context, Widget child) => Container(
    decoration: BoxDecoration(
      borderRadius: UiRadius.rXl,
      border: Border.all(color: context.ui.border),
      color: context.ui.subtle,
    ),
    child: ClipRRect(
      borderRadius: UiRadius.rXl,
      child: AspectRatio(aspectRatio: 1.25, child: child),
    ),
  );

  String _about(BuildContext context, OutgoingFile f) {
    final int bytes = f.bytes.lengthInBytes;
    final String small = '${(bytes / 1024).ceil()}';
    final String big = (bytes / (1024 * 1024)).toStringAsFixed(1);
    return <String>[
      if (f.seconds > 0) '${f.seconds ~/ 60}:${(f.seconds % 60).toString().padLeft(2, '0')}',
      if (bytes < 1024 * 1024) context.t('$small ك.ب', '$small KB') else context.t('$big م.ب', '$big MB'),
    ].join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final UiPalette p = context.ui;
    final OutgoingFile? f = file;
    if (f == null) {
      return UiPressable(
        onTap: onPick,
        semanticLabel: clip
            ? context.t('اختر مقطعاً', 'Choose a clip')
            : context.t('اختر صورة', 'Choose a photo'),
        builder: (BuildContext context, Set<WidgetState> s) => _frame(
          context,
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              UiIconBox(clip ? Icons.video_library_outlined : Icons.add_photo_alternate_outlined, size: 56),
              const SizedBox(height: 12),
              Text(
                clip ? context.t('اختر مقطعاً', 'Choose a clip') : context.t('اختر صورة', 'Choose a photo'),
                style: context.tSubtitle,
              ),
              const SizedBox(height: 4),
              Text(
                clip
                    ? context.t('حتى دقيقة أو 60 ميغابايت', 'Up to a minute or 60 MB')
                    : context.t('من المعرض أو الكاميرا', 'From the gallery or the camera'),
                style: context.tMutedSm,
              ),
            ],
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _frame(
          context,
          clip
              ? Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    MediaArt(variant: cover),
                    const Center(
                      child: Icon(Icons.play_circle_fill_rounded, size: 64, color: Color(0xE6FFFFFF)),
                    ),
                  ],
                )
              : Image.memory(f.bytes, fit: BoxFit.cover, width: double.infinity, height: double.infinity),
        ),
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            Icon(Icons.check_circle_rounded, size: 18, color: context.appColors.success.color),
            const SizedBox(width: 8),
            Expanded(child: Text(ltr(_about(context, f)), style: context.tMutedSm)),
            UiButton(
              label: context.t('تغيير', 'Change'),
              variant: UiButtonVariant.outline,
              size: UiButtonSize.sm,
              onPressed: onPick,
            ),
            const SizedBox(width: 8),
            UiIconButton(
              icon: Icons.delete_outline_rounded,
              tooltip: context.t('إزالة', 'Remove'),
              size: UiButtonSize.sm,
              onPressed: onRemove,
            ),
          ],
        ),
        if (clip) ...<Widget>[
          const SizedBox(height: 14),
          _Label(context.t('غلاف المقطع', 'Cover')),
          SizedBox(
            height: 60,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: kMediaArtVariants,
              separatorBuilder: (BuildContext context, int i) => const SizedBox(width: 8),
              itemBuilder: (BuildContext context, int i) => UiPressable(
                onTap: () => onCover(i),
                selected: cover == i,
                semanticLabel: context.t('غلاف ${i + 1}', 'Cover ${i + 1}'),
                builder: (BuildContext context, Set<WidgetState> s) => Container(
                  width: 60,
                  decoration: BoxDecoration(
                    borderRadius: UiRadius.rLg,
                    border: Border.all(
                      color: cover == i ? p.primaryInk : p.border,
                      width: cover == i ? 2.5 : 1,
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(UiRadius.lg - 1),
                    child: MediaArt(variant: i),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------- recruit ----

/// Position, squad size, day and hour, pitch and price.
class RecruitFields extends StatelessWidget {
  const RecruitFields({super.key, required this.draft, required this.onChanged});

  final RecruitDraft draft;
  final VoidCallback onChanged;

  /// The hours you can pick for the chosen pitch and day.
  List<int> _hours(Venue? venue, DateTime now) {
    final int open = venue?.openHour ?? 8;
    final int close = venue?.closeHour ?? 24;
    final int from = draft.dayOffset == 0 ? (now.hour + 1 > open ? now.hour + 1 : open) : open;
    return <int>[for (int h = from; h < close; h++) h];
  }

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final DateTime now = clockNow();
    final Venue? venue = draft.venueId == null ? null : app.directory.venue(draft.venueId!);
    final List<int> hours = _hours(venue, now);
    if (hours.isNotEmpty && !hours.contains(draft.hour)) {
      draft.hour = hours.contains(20) ? 20 : hours.first;
    }
    final List<int> days = <int>[for (int d = (now.hour >= 22 ? 1 : 0); d < 7; d++) d];
    if (!days.contains(draft.dayOffset)) {
      draft.dayOffset = days.first;
    }
    String dayLabel(int d) {
      if (d == 0) {
        return context.t('اليوم', 'Today');
      }
      if (d == 1) {
        return context.t('غداً', 'Tomorrow');
      }
      return context.fmtWeekday(DateTime(now.year, now.month, now.day + d));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        UiSelect<PlayPosition>(
          label: context.t('المركز المطلوب', 'Position needed'),
          leadingIcon: Icons.shield_outlined,
          sheetTitle: context.t('المركز', 'Position'),
          value: draft.position,
          options: <UiSelectOption<PlayPosition>>[
            for (final PlayPosition pos in PlayPosition.values)
              UiSelectOption<PlayPosition>(value: pos, label: context.bi(pos.label), subtitle: pos.code),
          ],
          onChanged: (PlayPosition v) {
            draft.position = v;
            onChanged();
          },
        ),
        const SizedBox(height: 16),
        Row(
          children: <Widget>[
            Expanded(child: Text(context.t('عدد اللاعبين المطلوب', 'Players needed'), style: context.tLabel)),
            UiStepper(
              value: draft.spots,
              min: 1,
              max: 10,
              onChanged: (int v) {
                draft.spots = v;
                onChanged();
              },
              decrementLabel: context.t('إنقاص', 'Decrease'),
              incrementLabel: context.t('زيادة', 'Increase'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        UiSelect<String>(
          label: context.t('الملعب', 'Pitch'),
          leadingIcon: Icons.stadium_outlined,
          sheetTitle: context.t('اختر الملعب', 'Choose a pitch'),
          searchHint: context.t('ابحث عن ملعب', 'Search pitches'),
          hint: context.t('اختر ملعباً', 'Choose a pitch'),
          value: draft.venueId,
          options: <UiSelectOption<String>>[
            for (final Venue v in app.directory.venues)
              UiSelectOption<String>(
                value: v.id,
                label: context.bi(v.name),
                subtitle: '${context.bi(v.district)} · ${v.type.code} · ${context.fmtMoney(v.pricePerHour)}',
              ),
          ],
          onChanged: (String id) {
            draft.venueId = id;
            final Venue? v = app.directory.venue(id);
            if (v != null) {
              // A fair split of the hour between everyone on the pitch.
              draft.price = (v.pricePerHour / v.type.players).ceil();
            }
            onChanged();
          },
        ),
        const SizedBox(height: 16),
        _Label(context.t('اليوم', 'Day')),
        UiChipRow<int>(
          padding: EdgeInsets.zero,
          values: days,
          selected: draft.dayOffset,
          labelOf: dayLabel,
          onSelected: (int d) {
            draft.dayOffset = d;
            onChanged();
          },
        ),
        const SizedBox(height: 16),
        UiSelect<int>(
          label: context.t('الساعة', 'Kick-off'),
          leadingIcon: Icons.schedule_rounded,
          sheetTitle: context.t('اختر الساعة', 'Choose a time'),
          hint: context.t('لا ساعات متاحة', 'No times left'),
          enabled: hours.isNotEmpty,
          value: hours.contains(draft.hour) ? draft.hour : null,
          options: <UiSelectOption<int>>[
            for (final int h in hours)
              UiSelectOption<int>(value: h, label: context.fmtClock(DateTime(2000, 1, 1, h))),
          ],
          onChanged: (int h) {
            draft.hour = h;
            onChanged();
          },
        ),
        if (venue != null) ...<Widget>[
          const SizedBox(height: 6),
          Text(
            context.t(
              'ساعات عمل الملعب: ${context.fmtClock(DateTime(2000, 1, 1, venue.openHour))} – ${context.fmtClock(DateTime(2000, 1, 1, venue.closeHour))}',
              'Open ${context.fmtClock(DateTime(2000, 1, 1, venue.openHour))} – ${context.fmtClock(DateTime(2000, 1, 1, venue.closeHour))}',
            ),
            style: context.tMutedSm,
          ),
        ],
        const SizedBox(height: 16),
        Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(context.t('السعر لكل لاعب', 'Price per player'), style: context.tLabel),
                  Text(
                    draft.price == 0
                        ? context.t('مجاناً', 'Free')
                        : context.t('يُدفع في الملعب', 'Paid at the pitch'),
                    style: context.tMutedSm,
                  ),
                ],
              ),
            ),
            UiStepper(
              value: draft.price,
              min: 0,
              max: 100,
              onChanged: (int v) {
                draft.price = v;
                onChanged();
              },
              format: context.fmtMoney,
              decrementLabel: context.t('إنقاص', 'Decrease'),
              incrementLabel: context.t('زيادة', 'Increase'),
            ),
          ],
        ),
      ],
    );
  }
}

// ----------------------------------------------------------------- result ----

/// Two teams, the score, the best player and where it was played.
class ResultFields extends StatelessWidget {
  const ResultFields({super.key, required this.draft, required this.onChanged});

  final ResultDraft draft;
  final VoidCallback onChanged;

  /// The list of teams names only captains; the player of the match may be
  /// anyone.
  void _bringSquad(AppState app, String teamId) =>
      unawaited(app.teams.loadTeam(teamId).then((_) => onChanged()));

  @override
  Widget build(BuildContext context) {
    final AppState app = context.app;
    final List<Team> teams = app.teams.teams;
    final Team? a = app.teams.byId(draft.teamA);
    final Team? b = app.teams.byId(draft.teamB);
    final bool same = draft.teamA != null && draft.teamA == draft.teamB;
    final List<UserProfile> candidates = <UserProfile>[
      for (final Team t in <Team?>[a, b].whereType<Team>())
        for (final TeamMember m in t.members)
          if (app.directory.find(m.userId) != null) app.directory.user(m.userId),
    ];

    List<UiSelectOption<String>> teamOptions() => <UiSelectOption<String>>[
      for (final Team t in teams) UiSelectOption<String>(value: t.id, label: context.bi(t.name)),
    ];

    Widget score(String? teamId, int value, ValueChanged<int> set) {
      final Team? t = app.teams.byId(teamId);
      return Expanded(
        child: Column(
          children: <Widget>[
            Text(
              t == null ? '—' : context.bi(t.name),
              style: context.tMutedSm,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 6),
            UiStepper(
              value: value,
              max: 30,
              onChanged: set,
              decrementLabel: context.t('إنقاص', 'Decrease'),
              incrementLabel: context.t('زيادة', 'Increase'),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        UiSelect<String>(
          label: context.t('الفريق الأول', 'First team'),
          leadingIcon: Icons.groups_2_outlined,
          sheetTitle: context.t('اختر الفريق', 'Choose a team'),
          searchHint: context.t('ابحث عن فريق', 'Search teams'),
          hint: context.t('اختر فريقاً', 'Choose a team'),
          value: draft.teamA,
          options: teamOptions(),
          onChanged: (String id) {
            draft.teamA = id;
            draft.mvpId = null;
            onChanged();
            _bringSquad(app, id);
          },
        ),
        const SizedBox(height: 12),
        UiSelect<String>(
          label: context.t('الفريق الثاني', 'Second team'),
          leadingIcon: Icons.groups_2_outlined,
          sheetTitle: context.t('اختر الفريق', 'Choose a team'),
          searchHint: context.t('ابحث عن فريق', 'Search teams'),
          hint: context.t('اختر فريقاً', 'Choose a team'),
          value: draft.teamB,
          errorText: same ? context.t('اختر فريقاً مختلفاً.', 'Pick a different team.') : null,
          options: teamOptions(),
          onChanged: (String id) {
            draft.teamB = id;
            draft.mvpId = null;
            onChanged();
            _bringSquad(app, id);
          },
        ),
        const SizedBox(height: 16),
        _Label(context.t('النتيجة', 'Final score')),
        Row(
          children: <Widget>[
            score(draft.teamA, draft.scoreA, (int v) {
              draft.scoreA = v;
              onChanged();
            }),
            const SizedBox(width: 8),
            score(draft.teamB, draft.scoreB, (int v) {
              draft.scoreB = v;
              onChanged();
            }),
          ],
        ),
        const SizedBox(height: 16),
        UiSelect<String>(
          label: context.t('نجم المباراة (اختياري)', 'Player of the match (optional)'),
          leadingIcon: Icons.star_outline_rounded,
          sheetTitle: context.t('نجم المباراة', 'Player of the match'),
          hint: candidates.isEmpty
              ? context.t('اختر الفريقين أولاً', 'Pick the teams first')
              : context.t('بدون', 'None'),
          enabled: candidates.isNotEmpty,
          value: draft.mvpId,
          options: <UiSelectOption<String>>[
            UiSelectOption<String>(value: '', label: context.t('بدون', 'None')),
            for (final UserProfile u in candidates)
              UiSelectOption<String>(
                value: u.id,
                label: u.displayName(arabic: context.isArabic),
                subtitle: '@${u.username}',
              ),
          ],
          onChanged: (String id) {
            draft.mvpId = id.isEmpty ? null : id;
            onChanged();
          },
        ),
        const SizedBox(height: 12),
        UiSelect<String>(
          label: context.t('الملعب (اختياري)', 'Pitch (optional)'),
          leadingIcon: Icons.stadium_outlined,
          sheetTitle: context.t('اختر الملعب', 'Choose a pitch'),
          searchHint: context.t('ابحث عن ملعب', 'Search pitches'),
          hint: context.t('بدون', 'None'),
          value: draft.venueId,
          options: <UiSelectOption<String>>[
            UiSelectOption<String>(value: '', label: context.t('بدون', 'None')),
            for (final Venue v in app.directory.venues)
              UiSelectOption<String>(
                value: v.id,
                label: context.bi(v.name),
                subtitle: context.bi(v.district),
              ),
          ],
          onChanged: (String id) {
            draft.venueId = id.isEmpty ? null : id;
            onChanged();
          },
        ),
      ],
    );
  }
}

// ------------------------------------------------------------------- poll ----

/// Two to four options and how many days the poll stays open.
class PollFields extends StatelessWidget {
  const PollFields({super.key, required this.draft, required this.onChanged});

  final PollDraft draft;
  final VoidCallback onChanged;

  String _daysLabel(BuildContext context, int d) {
    if (context.isArabic) {
      return d == 1 ? 'يوم' : (d == 3 ? '3 أيام' : '$d أيام');
    }
    return d == 1 ? '1 day' : '$d days';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (int i = 0; i < draft.options.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: UiTextField(
              controller: draft.options[i],
              label: context.t('الخيار ${i + 1}', 'Option ${i + 1}'),
              maxLength: 40,
              onChanged: (String _) => onChanged(),
              trailing: draft.options.length > 2
                  ? UiIconButton(
                      icon: Icons.close_rounded,
                      tooltip: context.t('حذف الخيار', 'Remove option'),
                      size: UiButtonSize.sm,
                      onPressed: () {
                        draft.options.removeAt(i).dispose();
                        onChanged();
                      },
                    )
                  : null,
            ),
          ),
        if (draft.options.length < PollDraft.maxOptions)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: UiButton(
              label: context.t('إضافة خيار', 'Add option'),
              icon: Icons.add_rounded,
              variant: UiButtonVariant.outline,
              size: UiButtonSize.sm,
              onPressed: () {
                draft.options.add(TextEditingController());
                onChanged();
              },
            ),
          ),
        if (draft.hasDuplicates) ...<Widget>[
          const SizedBox(height: 8),
          Text(
            context.t('بعض الخيارات مكررة.', 'Some options are the same.'),
            style: context.tMutedSm.copyWith(color: context.ui.destructive),
          ),
        ],
        const SizedBox(height: 16),
        _Label(context.t('مدة التصويت', 'Poll length')),
        UiChipRow<int>(
          padding: EdgeInsets.zero,
          values: const <int>[1, 3, 7],
          selected: draft.days,
          labelOf: (int d) => _daysLabel(context, d),
          onSelected: (int d) {
            draft.days = d;
            onChanged();
          },
        ),
      ],
    );
  }
}
