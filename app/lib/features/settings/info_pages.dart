import 'package:ajdabiya_play/app/l10n.dart';
import 'package:ajdabiya_play/core/theme/material.dart';
import 'package:ajdabiya_play/core/ui/ui.dart';
import 'package:ajdabiya_play/core/util/bi.dart';
import 'package:ajdabiya_play/shared/widgets/brand_mark.dart';
import 'package:ajdabiya_play/shared/widgets/wordmark.dart';

/// The app's version, shown on the About page and sent with support tickets.
const String kAppVersion = '1.0.0';

/// Where people write to us. Replace with the real inbox before launch.
const String kSupportEmail = 'support@ajdabiyaplay.ly';

enum InfoPage { terms, privacy, about }

class _Section {
  const _Section(this.heading, this.body);

  final Bi heading;
  final Bi body;
}

const List<_Section> _terms = <_Section>[
  _Section(
    Bi('استخدام التطبيق', 'Using the app'),
    Bi(
      'أجدابيا بلاي شبكة اجتماعية لكرة القدم ومنصة لحجز الملاعب. باستخدامك التطبيق توافق على هذه الشروط. يجب ألا يقل عمرك عن 16 عاماً، أو تستخدمه بموافقة وليّ أمرك.',
      'AjdabiyaPlay is a football social network and pitch-booking platform. By using it you agree to these terms. You must be at least 16, or use it with a parent or guardian’s consent.',
    ),
  ),
  _Section(
    Bi('حسابك', 'Your account'),
    Bi(
      'أنت مسؤول عن بيانات الدخول وعن كل ما يحدث في حسابك. أخبرنا فوراً إن شككت أن أحداً دخل إليه. حساب واحد لكل شخص.',
      'You are responsible for your sign-in details and everything done through your account. Tell us at once if you think someone else got in. One account per person.',
    ),
  ),
  _Section(
    Bi('المحتوى والسلوك', 'Content and conduct'),
    Bi(
      'انشر ما يحق لك نشره، واحترم اللاعبين الآخرين. يُمنع التنمّر والإساءة والمحتوى المضلل والنتائج المزيّفة والإعلانات المزعجة. نحذف المحتوى المخالف ونوقف الحسابات المتكررة المخالفة.',
      'Post only what you may share, and respect other players. Bullying, abuse, misleading content, fake results and spam are not allowed. We remove content that breaks these rules and suspend accounts that repeat it.',
    ),
  ),
  _Section(
    Bi('الحجز والدفع', 'Bookings and payments'),
    Bi(
      'سعر الملعب يحدده صاحبه ويظهر لك قبل التأكيد. إن ألغيت قبل الموعد بست ساعات أو أكثر يعود المبلغ كاملاً، وبعد ذلك نصفه. الدفع بالبطاقة يعالجه مزوّد دفع مرخّص ولا نحفظ رقم بطاقتك. رصيد المحفظة يُستخدم داخل التطبيق، ولا يُسحب إلا نقداً لدى فريقنا.',
      'Each owner sets the price of their pitch and you see it before you confirm. Cancel six hours or more ahead and you get everything back; later than that, half. Card payments are handled by a licensed payment provider and we never store your card number. Wallet credit is used inside the app and is paid out only in cash by our team.',
    ),
  ),
  _Section(
    Bi('المباريات والنتائج', 'Matches and results'),
    Bi(
      'تُعتمد نتيجة المباراة بعد موافقة الطرفين. عند الخلاف يراجعه فريق الدعم ويقرر. اللعب على مسؤوليتك؛ لا نشرف على المباريات ولا نتحمل الإصابات.',
      'A match result counts once both sides agree to it. If you disagree, our support team reviews it and decides. You play at your own risk; we do not supervise matches and are not liable for injuries.',
    ),
  ),
  _Section(
    Bi('التغييرات والتواصل', 'Changes and contact'),
    Bi(
      'قد نحدّث هذه الشروط، وسنخبرك بالتغييرات المهمة داخل التطبيق. للاستفسار راسلنا على $kSupportEmail.',
      'We may update these terms and will tell you about important changes in the app. Questions? Write to $kSupportEmail.',
    ),
  ),
];

const List<_Section> _privacy = <_Section>[
  _Section(
    Bi('ما نجمعه', 'What we collect'),
    Bi(
      'بيانات الحساب (الاسم والبريد والهاتف واسم المستخدم)، وملفك الرياضي (المركز والمستوى والمدينة)، وما تنشره، ورسائلك، وحجوزاتك وحركة محفظتك.',
      'Account details (name, email, phone, username), your football profile (position, level, city), what you post, your messages, your bookings and wallet activity.',
    ),
  ),
  _Section(
    Bi('كيف نستخدمه', 'How we use it'),
    Bi(
      'لتشغيل التطبيق: عرض ملفك للاعبين، واقتراح مباريات وفرق قريبة منك، ومعالجة الحجز والدفع، والرد على طلبات الدعم، وحماية المنصة من الإساءة.',
      'To run the app: show your profile to players, suggest matches and teams near you, process bookings and payments, answer support requests and keep the platform safe.',
    ),
  ),
  _Section(
    Bi('ما يراه الآخرون', 'What others can see'),
    Bi(
      'ملفك ومنشوراتك وإحصائياتك مرئية للاعبين، ويمكنك إخفاء الإحصائيات وحالة الاتصال من الخصوصية. يرى صاحب الملعب اسمك وتفاصيل حجزك فقط. لا نبيع بياناتك.',
      'Your profile, posts and stats are visible to players; you can hide stats and online status in Privacy. A venue owner sees only your name and booking details. We do not sell your data.',
    ),
  ),
  _Section(
    Bi('خياراتك', 'Your choices'),
    Bi(
      'يمكنك تعديل ملفك، وجعل حسابك خاصاً، وحظر أي لاعب، وإيقاف التنبيهات، وحذف حسابك وبياناتك من الإعدادات.',
      'You can edit your profile, make your account private, block any player, turn alerts off and delete your account and data in Settings.',
    ),
  ),
  _Section(
    Bi('أين تُحفظ وكم تبقى', 'Where it is kept'),
    Bi(
      'تُحفظ بياناتك على خوادمنا. كلمة المرور ورموز التحقق لا تُحفظ كما هي بل بصيغة لا يمكن قراءتها، ولا تصلنا أرقام البطاقات. عند حذف حسابك يُحذف اسمك ورقمك وصورك ومنشوراتك، وتبقى نتائج المباريات والسجل المالي دون اسمك.',
      'Your data is kept on our servers. Passwords and codes are stored in a form that cannot be read back, and card numbers never reach us. When you delete your account your name, number, photos and posts are removed; match results and money records stay without your name.',
    ),
  ),
];

/// Terms, Privacy or About, as a readable page.
class InfoPageScreen extends StatelessWidget {
  const InfoPageScreen({super.key, required this.page});

  final InfoPage page;

  @override
  Widget build(BuildContext context) {
    final String title = switch (page) {
      InfoPage.terms => context.t('شروط الاستخدام', 'Terms of use'),
      InfoPage.privacy => context.t('سياسة الخصوصية', 'Privacy policy'),
      InfoPage.about => context.t('عن أجدابيا بلاي', 'About AjdabiyaPlay'),
    };
    return Scaffold(
      appBar: UiAppBar(title: title),
      body: UiMaxWidth(
        maxWidth: 640,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
          children: switch (page) {
            InfoPage.terms => _legal(context, _terms),
            InfoPage.privacy => _legal(context, _privacy),
            InfoPage.about => _about(context),
          },
        ),
      ),
    );
  }

  List<Widget> _legal(BuildContext context, List<_Section> sections) {
    return <Widget>[
      UiAlert(
        variant: UiAlertVariant.warning,
        icon: Icons.gavel_rounded,
        title: context.t('مسودة', 'Draft'),
        description: context.t(
          'يراجع محامٍ هذا النص قبل الإطلاق الفعلي.',
          'A lawyer must review this text before the real launch.',
        ),
      ),
      const SizedBox(height: 8),
      for (int i = 0; i < sections.length; i++) ...<Widget>[
        Padding(
          padding: const EdgeInsets.only(top: 20, bottom: 6),
          child: Text('${i + 1}. ${context.bi(sections[i].heading)}', style: context.tTitle),
        ),
        Text(context.bi(sections[i].body), style: context.tBody.copyWith(height: 1.7)),
      ],
    ];
  }

  List<Widget> _about(BuildContext context) {
    final UiPalette p = context.ui;
    Widget feature(IconData icon, String ar, String en) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 20, color: p.primaryInk),
          const SizedBox(width: 12),
          Expanded(child: Text(context.t(ar, en), style: context.tBody)),
        ],
      ),
    );
    return <Widget>[
      const SizedBox(height: 8),
      const Center(child: BrandMark(size: 76)),
      const SizedBox(height: 14),
      const Center(child: Wordmark(fontSize: 30)),
      const SizedBox(height: 6),
      Center(child: Text(context.t('الإصدار $kAppVersion', 'Version $kAppVersion'), style: context.tMuted)),
      const SizedBox(height: 20),
      Text(
        context.t(
          'نجمع لاعبي كرة القدم في مكان واحد: تعرّف على لاعبين، كوّن فريقك، احجز ملعبك، وسجّل نتائج مبارياتك. بدأنا من أجدابيا، ونكبر مدينة بعد مدينة.',
          'We bring football players together: meet players, build your team, book your pitch and record your match results. We started in Ajdabiya and grow city by city.',
        ),
        style: context.tBody.copyWith(height: 1.7),
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: 20),
      UiCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Column(
          children: <Widget>[
            feature(
              Icons.dynamic_feed_rounded,
              'منشورات وقصص ورسائل بين اللاعبين',
              'Posts, stories and messages between players',
            ),
            feature(
              Icons.stadium_outlined,
              'حجز الملاعب بلا حجز مزدوج',
              'Book pitches without double bookings',
            ),
            feature(
              Icons.groups_rounded,
              'فرق ومباريات وتحديات وبطولات',
              'Teams, matches, challenges and tournaments',
            ),
            feature(
              Icons.emoji_events_outlined,
              'بطاقة لاعب وإحصائيات وشارات',
              'A player card, stats and badges',
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      UiGroup(
        children: <Widget>[
          UiItem(
            leading: Icon(Icons.mail_outline_rounded, size: 20, color: p.mutedForeground),
            title: context.t('تواصل معنا', 'Contact us'),
            subtitle: kSupportEmail,
          ),
          UiItem(
            leading: Icon(Icons.description_outlined, size: 20, color: p.mutedForeground),
            title: context.t('تراخيص المصادر المفتوحة', 'Open-source licences'),
            showChevron: true,
            onTap: () => showLicensePage(
              context: context,
              applicationName: 'AjdabiyaPlay',
              applicationVersion: kAppVersion,
            ),
          ),
        ],
      ),
      const SizedBox(height: 20),
      Center(
        child: Text(
          context.t('صُنع بحب في أجدابيا، ليبيا ⚽', 'Made with love in Ajdabiya, Libya ⚽'),
          style: context.tMutedSm,
        ),
      ),
    ];
  }
}
