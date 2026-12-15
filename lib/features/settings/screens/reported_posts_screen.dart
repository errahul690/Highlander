import 'package:flutter/material.dart';
import 'package:Highlanders/core/theme/brand_colors.dart';
import 'package:Highlanders/features/posts/data/posts_api.dart';
import 'package:Highlanders/shared/widgets/club_header.dart';
import 'package:Highlanders/shared/widgets/club_page_body.dart';

class ReportedPostsScreen extends StatefulWidget {
  const ReportedPostsScreen({super.key});

  @override
  State<ReportedPostsScreen> createState() => _ReportedPostsScreenState();
}

class _ReportedPostsScreenState extends State<ReportedPostsScreen> {
  late Future<List<Map<String, dynamic>>> _reports;

  @override
  void initState() {
    super.initState();
    _reports = PostsApi.instance.listMyReports();
  }

  Future<void> _refresh() async {
    final next = PostsApi.instance.listMyReports();
    setState(() => _reports = next);
    await next;
  }

  String _status(String value) => switch (value) {
    'reviewed' => 'Reviewed',
    'dismissed' => 'Closed',
    _ => 'Under review',
  };

  Color _statusColor(String value) => switch (value) {
    'reviewed' => const Color(0xFF197245),
    'dismissed' => const Color(0xFF777E89),
    _ => brandAccent,
  };

  @override
  Widget build(BuildContext context) => ClubScaffold(
    backgroundColor: const Color(0xFFF7F8FA),
    appBar: const ClubHeader(title: 'Reported Posts', showBack: true),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: _reports,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Could not load your reports.'),
                TextButton(onPressed: _refresh, child: const Text('Try again')),
              ],
            ),
          );
        }
        final reports = snapshot.data ?? const [];
        if (reports.isEmpty) {
          return const Center(child: Text('You have not reported any posts.'));
        }
        return RefreshIndicator(
          onRefresh: _refresh,
          child: ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: reports.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final report = reports[index];
              final status = '${report['status'] ?? 'pending'}';
              final content = '${report['post_content'] ?? ''}'.trim();
              final author = '${report['post_author_name'] ?? 'Highlander'}';
              final isBlock = report['report_type'] == 'report_and_block';
              return Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE8EAF0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Post by $author',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: _statusColor(status).withValues(alpha: .1),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            _status(status),
                            style: TextStyle(
                              color: _statusColor(status),
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (content.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(content, maxLines: 4, overflow: TextOverflow.ellipsis),
                    ],
                    const SizedBox(height: 8),
                    Text(
                      isBlock ? 'Reported and blocked' : 'Reported post',
                      style: const TextStyle(
                        color: Color(0xFF7B8290),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    ),
  );
}
