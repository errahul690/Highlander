/// Local selection stays local until the user presses Send in the preview.
class ChatMediaDraft {
  ChatMediaDraft(this.picked, {this.caption = ''});

  final Map<String, dynamic> picked;
  String caption;
  Map<String, dynamic>? uploaded;
  bool sent = false;
}

class ChatMediaSendQueue {
  ChatMediaSendQueue(List<Map<String, dynamic>> picked, {String caption = ''})
    : items = [
        for (var index = 0; index < picked.length; index++)
          ChatMediaDraft(picked[index], caption: index == 0 ? caption : ''),
      ];

  final List<ChatMediaDraft> items;
  bool _sending = false;
  int get sentCount => items.where((item) => item.sent).length;
  int get remaining => items.length - sentCount;

  Future<void> send({
    required Future<Map<String, dynamic>> Function(Map<String, dynamic>) upload,
    required Future<void> Function(Map<String, dynamic>, String) deliver,
    required void Function() onProgress,
  }) async {
    if (_sending) return;
    _sending = true;
    try {
      for (final item in items) {
        if (item.sent) continue;
        item.uploaded ??= await upload(item.picked);
        await deliver(item.uploaded!, item.caption.trim());
        item.sent = true;
        onProgress();
      }
    } finally {
      _sending = false;
    }
  }
}
