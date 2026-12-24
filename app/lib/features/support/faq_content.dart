import 'package:ajdabiya_play/core/util/bi.dart';
import 'package:ajdabiya_play/data/logic/booking_rules.dart';
import 'package:ajdabiya_play/data/logic/support_rules.dart';

/// The help centre's questions. The numbers come from the same constants the
/// booking rules use, so the answers cannot drift from what the app does.
final List<FaqTopic> kFaq = <FaqTopic>[
  const FaqTopic(
    id: 'account',
    title: Bi('الحساب', 'Account'),
    items: <FaqItem>[
      FaqItem(
        id: 'password',
        q: Bi('كيف أغيّر كلمة المرور؟', 'How do I change my password?'),
        a: Bi(
          'افتح الإعدادات من ملفك الشخصي ثم اختر «تغيير كلمة المرور». ستحتاج إلى كلمة مرورك الحالية.',
          'Open Settings from your profile, then choose Change password. You will need your current password.',
        ),
      ),
      FaqItem(
        id: 'forgot',
        q: Bi('نسيت كلمة المرور، ماذا أفعل؟', 'I forgot my password. What now?'),
        a: Bi(
          'من شاشة تسجيل الدخول اضغط «نسيت كلمة المرور» وأدخل بريدك أو رقم هاتفك، وسنرسل لك رمزاً لتعيين كلمة جديدة.',
          'On the sign-in screen tap Forgot password and enter your email or phone. We send you a code to set a new one.',
        ),
      ),
      FaqItem(
        id: 'profile',
        q: Bi('كيف أعدّل ملفي الرياضي؟', 'How do I edit my player profile?'),
        a: Bi(
          'من ملفك الشخصي اضغط «تعديل الملف» لتغيير اسمك ومركزك وقدمك المفضلة ومستواك ورقم قميصك.',
          'On your profile tap Edit profile to change your name, position, preferred foot, level and shirt number.',
        ),
      ),
      FaqItem(
        id: 'delete',
        q: Bi('كيف أحذف حسابي؟', 'How do I delete my account?'),
        a: Bi(
          'من الإعدادات اختر «حذف الحساب» وأكّد بكلمة المرور. أنفق رصيد محفظتك وألغِ حجوزاتك القادمة أولاً. لا يمكن التراجع بعد الحذف.',
          'In Settings choose Delete account and confirm with your password. Use up your wallet balance and cancel your coming bookings first. It cannot be undone.',
        ),
      ),
    ],
  ),
  FaqTopic(
    id: 'booking',
    title: const Bi('الحجز والدفع', 'Booking and payments'),
    items: <FaqItem>[
      const FaqItem(
        id: 'how_book',
        q: Bi('كيف أحجز ملعباً؟', 'How do I book a pitch?'),
        a: Bi(
          'من تبويب «العب» اختر ملعباً، ثم اليوم والوقت ومدة الحجز، وأكّد الدفع.',
          'In the Play tab pick a venue, then the day, the time and how long, and confirm the payment.',
        ),
      ),
      const FaqItem(
        id: 'hold',
        q: Bi('كم يبقى الموعد محجوزاً قبل أن أدفع؟', 'How long is a slot held while I pay?'),
        a: Bi(
          'نثبّت الموعد لك 5 دقائق حتى لا يحجزه غيرك، ونمددها إلى 15 دقيقة أثناء الدفع بالبطاقة. إن انتهت المدة يعود الموعد متاحاً ويمكنك اختياره من جديد.',
          'We hold the slot for 5 minutes so nobody else takes it, and up to 15 while you pay by card. After that it is open again and you can pick it again.',
        ),
      ),
      FaqItem(
        id: 'cancel',
        q: const Bi('هل أسترد مالي إذا ألغيت الحجز؟', 'Do I get my money back if I cancel?'),
        a: Bi(
          'نعم، من «حجوزاتي». الإلغاء قبل الموعد بـ ${kFullRefundWindow.inHours} ساعات أو أكثر يعيد المبلغ كاملاً، وقبل ذلك يعيد نصفه، وبعد بدء الموعد لا استرداد. يعود المبلغ إلى محفظتك.',
          'Yes, from My bookings. Cancelling ${kFullRefundWindow.inHours} hours or more before kickoff refunds everything, later than that refunds half, and after the start there is no refund. The money goes back to your wallet.',
        ),
      ),
      const FaqItem(
        id: 'topup',
        q: Bi('كيف أشحن المحفظة؟', 'How do I top up my wallet?'),
        a: Bi(
          'من «المحفظة» اضغط «شحن الرصيد» واختر المبلغ وادفع بالبطاقة. لا نحفظ رقم بطاقتك أبداً. وإن لم تكن البطاقات متاحة بعد، ادفع نقداً لفريقنا فيضيف المبلغ إلى محفظتك.',
          'In Wallet tap Top up, choose an amount and pay by card. We never store your card number. Where cards are not open yet, pay our team in cash and they add it to your wallet.',
        ),
      ),
      const FaqItem(
        id: 'failed',
        q: Bi('فشل الدفع، هل خُصم المبلغ؟', 'My payment failed. Was I charged?'),
        a: Bi(
          'لا يصل شيء إلى محفظتك ولا يُؤكّد الحجز إلا بعد أن تؤكد شركة الدفع العملية لخادمنا. إن ظهر خصم في بطاقتك دون تأكيد هنا، راسلنا برقم العملية.',
          'A booking or a top-up only counts once the payment company confirms it to our server. If your card shows a charge that never appeared here, write to us with its number.',
        ),
      ),
    ],
  ),
  const FaqTopic(
    id: 'play',
    title: Bi('المباريات والفرق', 'Matches and teams'),
    items: <FaqItem>[
      FaqItem(
        id: 'join',
        q: Bi('كيف أنضم إلى مباراة؟', 'How do I join a match?'),
        a: Bi(
          'من تبويب «العب» افتح المباريات المفتوحة، واختر مباراة تناسب وقتك ومركزك واضغط «انضمام».',
          'In the Play tab open the open matches, pick one that suits your time and position and tap Join.',
        ),
      ),
      FaqItem(
        id: 'team',
        q: Bi('كيف أنشئ فريقاً؟', 'How do I create a team?'),
        a: Bi(
          'من تبويب «العب» افتح الفرق واضغط «إنشاء فريق»، اختر الاسم والمدينة ثم ادعُ لاعبيك. تصبح أنت قائد الفريق.',
          'In the Play tab open Teams and tap Create team, choose a name and city, then invite your players. You become the captain.',
        ),
      ),
      FaqItem(
        id: 'challenge',
        q: Bi('كيف يعمل التحدي بين فريقين؟', 'How does a challenge between two teams work?'),
        a: Bi(
          'قائد فريقك يرسل التحدي إلى فريق آخر. حين يقبله قائدهم تُنشأ المباراة. بعد اللعب يسجّل أحد القائدين النتيجة ويؤكدها الآخر، وإن لم يعترض خلال 24 ساعة تُعتمد وحدها.',
          'Your captain sends the challenge to another team. When their captain accepts, the match is created. After playing, one captain records the result and the other confirms it; without an objection within 24 hours it counts by itself.',
        ),
      ),
    ],
  ),
  const FaqTopic(
    id: 'safety',
    title: Bi('الأمان والخصوصية', 'Safety and privacy'),
    items: <FaqItem>[
      FaqItem(
        id: 'report',
        q: Bi('كيف أبلّغ عن منشور أو حساب؟', 'How do I report a post or an account?'),
        a: Bi(
          'اضغط على قائمة الخيارات في المنشور أو الملف الشخصي واختر «إبلاغ» ثم السبب. بلاغك سري، ونخبرك هنا حين تبدأ المراجعة.',
          'Open the menu on the post or profile, choose Report and pick a reason. Your report is private and we tell you here when the review starts.',
        ),
      ),
      FaqItem(
        id: 'block',
        q: Bi('كيف أحظر لاعباً؟', 'How do I block a player?'),
        a: Bi(
          'من ملفه الشخصي اضغط قائمة الخيارات ثم «حظر». تختفي منشوراته من صفحتك وتتوقف المراسلة بينكما. يمكنك إلغاء الحظر من الإعدادات ← الخصوصية والأمان ← الحسابات المحظورة.',
          'On their profile open the menu and choose Block. Their posts disappear from your feed and messaging between you stops. You can undo it in Settings, Privacy and safety, Blocked accounts.',
        ),
      ),
      FaqItem(
        id: 'private',
        q: Bi('من يستطيع مراسلتي؟', 'Who can message me?'),
        a: Bi(
          'تختار ذلك من الإعدادات ← الخصوصية والأمان ← من يستطيع مراسلتي: الجميع (رسائل الغرباء تصلك كطلبات تقبلها أو تحذفها)، أو من تتابعهم فقط، أو لا أحد.',
          'Choose it in Settings, Privacy and safety, Who can message me: everyone (messages from strangers arrive as requests you accept or delete), only people you follow, or nobody.',
        ),
      ),
    ],
  ),
];
