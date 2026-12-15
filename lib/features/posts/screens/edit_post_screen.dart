import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:Highlanders/features/posts/screens/create_post_screen.dart';

Future<Map<String, dynamic>?> openEditPost(
  BuildContext context,
  Map<String, dynamic> post,
) => Navigator.of(context).push<Map<String, dynamic>>(
  MaterialPageRoute(builder: (_) => EditPostScreen(post: post)),
);

/// Uses the same caption, picker and image editor as Create Post.
class EditPostScreen extends StatelessWidget {
  const EditPostScreen({
    super.key,
    required this.post,
    this.save,
    this.savePost,
    this.upload,
  });
  final Map<String, dynamic> post;
  final Future<Map<String, dynamic>> Function(String content)? save;
  final Future<Map<String, dynamic>> Function(Map<String, dynamic>)? savePost;
  final Future<String> Function(XFile)? upload;

  @override
  Widget build(BuildContext context) => CreatePostScreen(
    initialPost: post,
    savePost:
        savePost ??
        (save == null ? null : (body) => save!(body['content'] as String)),
    upload: upload,
  );
}
