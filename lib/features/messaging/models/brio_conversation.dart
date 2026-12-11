import '../../social/models/social_post.dart';

class BrioConversation {
  const BrioConversation({
    required this.conversationId,
    required this.participant,
    required this.updatedAt,
    this.lastMessage = '',
  });
  final String conversationId;
  final SocialAuthor participant;
  final DateTime? updatedAt;
  final String lastMessage;

  factory BrioConversation.fromJson(Map<String, dynamic> json) =>
      BrioConversation(
        conversationId: '${json['conversationId'] ?? ''}',
        participant: SocialAuthor.fromJson(
          Map<String, dynamic>.from(json['participant'] as Map? ?? const {}),
        ),
        updatedAt: DateTime.tryParse('${json['updatedAt'] ?? ''}'),
        lastMessage: '${json['lastMessage'] ?? ''}',
      );
}

class BrioMessage {
  const BrioMessage({
    required this.messageId,
    required this.messageKey,
    required this.senderUserId,
    required this.text,
    required this.createdAt,
  });
  final String messageId;
  final String messageKey;
  final String senderUserId;
  final String text;
  final DateTime? createdAt;

  factory BrioMessage.fromJson(Map<String, dynamic> json) => BrioMessage(
    messageId: '${json['messageId'] ?? ''}',
    messageKey: '${json['messageKey'] ?? ''}',
    senderUserId: '${json['senderUserId'] ?? ''}',
    text: '${json['text'] ?? ''}',
    createdAt: DateTime.tryParse('${json['createdAt'] ?? ''}'),
  );
}
