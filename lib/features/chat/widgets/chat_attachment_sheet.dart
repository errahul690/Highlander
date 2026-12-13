import 'package:flutter/material.dart';

enum ChatAttachmentChoice {
  gallery('Gallery', Icons.photo_library_outlined, Color(0xFF287BC1)),
  document('Document', Icons.description_outlined, Color(0xFF8152B2)),
  audio('Audio', Icons.headphones_outlined, Color(0xFFF06A3D)),
  camera('Camera', Icons.photo_camera_outlined, Color(0xFF19806D));

  const ChatAttachmentChoice(this.label, this.icon, this.color);
  final String label;
  final IconData icon;
  final Color color;
}

class ChatAttachmentSheet extends StatelessWidget {
  const ChatAttachmentSheet({super.key, required this.onAction});

  final ValueChanged<ChatAttachmentChoice> onAction;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 13),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.outlineVariant,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(height: 18),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: ChatAttachmentChoice.values.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 4,
                mainAxisExtent: 100,
                crossAxisSpacing: 8,
              ),
              itemBuilder: (context, index) {
                final item = ChatAttachmentChoice.values[index];
                return InkWell(
                  key: ValueKey('chat-attach-${item.name}'),
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => onAction(item),
                  child: Column(
                    children: [
                      Container(
                        width: 58,
                        height: 58,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: item.color.withValues(alpha: .08),
                          border: Border.all(
                            color: Theme.of(context).dividerColor,
                          ),
                        ),
                        child: Icon(item.icon, color: item.color, size: 28),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        item.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    ),
  );
}
