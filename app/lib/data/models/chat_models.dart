import 'package:ajdabiya_play/core/util/bi.dart';
import 'package:ajdabiya_play/data/models/media_file.dart';

enum ChatKind { direct, team, match, system }

/// [post] is a shared post: `refId` is the post, `text` a short fallback.
enum MessageKind { text, image, location, matchInvite, post, system }

/// [failed] stays in the conversation with a way to send it again.
enum MessageStatus { sending, failed, sent, delivered, read }

class ChatMessage {
  ChatMessage({
    required this.id,
    required this.senderId,
    required this.kind,
    required this.at,
    this.text = '',
    this.status = MessageStatus.read,
    this.textEn = '',
    this.replyToId,
    this.refId,
    this.media,
    this.clientId = '',
    this.deleted = false,
    Map<String, List<String>>? reactions,
  }) : reactions = reactions ?? <String, List<String>>{};

  /// Time-ordered: a later message has a greater id.
  final String id;

  /// Empty for a line nobody wrote ("Ali joined the match").
  final String senderId;
  final MessageKind kind;
  final DateTime at;
  final String text;

  /// System lines exist in both languages.
  final String textEn;
  MessageStatus status;
  final String? replyToId;

  /// The venue, match or post it carries.
  final String? refId;
  final MediaFile? media;

  /// Made up by this phone, so sending again after a lost connection does not
  /// write the message twice.
  final String clientId;

  /// emoji → the ids of the people who reacted.
  final Map<String, List<String>> reactions;
  final bool deleted;
}

/// Someone in a conversation, and how far their phone and they have got.
class ChatPerson {
  ChatPerson({required this.userId, this.readTo = '', this.deliveredTo = ''});

  final String userId;
  String readTo;
  String deliveredTo;
}

class ChatThread {
  ChatThread({
    required this.id,
    required this.kind,
    required this.people,
    this.latest,
    this.title,
    this.unread = 0,
    this.muted = false,
    this.pinned = false,
    this.isRequest = false,
    this.refId,
    this.typing = false,
    this.typingBy,
  });

  final String id;
  final ChatKind kind;

  /// Everyone in the thread, the signed-in user included.
  List<ChatPerson> people;

  /// The messages read so far, oldest first. Older ones come while scrolling.
  final List<ChatMessage> messages = <ChatMessage>[];
  bool opened = false;
  bool loading = false;
  bool hasOlder = false;

  /// The newest message, known from the list before the thread is opened.
  ChatMessage? latest;

  /// Team, match and system threads have a name; direct ones take the other
  /// person's.
  final Bi? title;
  int unread;
  bool muted;
  bool pinned;

  /// A message from someone you do not follow: accept or ignore.
  bool isRequest;

  /// The team or match this thread belongs to.
  final String? refId;
  bool typing;
  String? typingBy;

  Iterable<String> get participants => people.map((ChatPerson p) => p.userId);

  ChatMessage? get last => messages.isEmpty ? latest : messages.last;

  DateTime get lastAt => last?.at ?? DateTime(2000);
}
