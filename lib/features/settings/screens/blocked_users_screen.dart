import 'package:Highlanders/shared/widgets/app_snack_bar.dart';
import 'package:flutter/material.dart';

import 'package:Highlanders/core/network/network_read.dart';
import 'package:Highlanders/core/theme/brand_colors.dart';
import 'package:Highlanders/features/community/data/community_api.dart';
import 'package:Highlanders/shared/data/club_repository.dart';
import 'package:Highlanders/shared/widgets/club_header.dart';
import 'package:Highlanders/shared/widgets/club_page_body.dart';
import 'package:Highlanders/shared/widgets/user_avatar.dart';

class BlockedUsersScreen extends StatefulWidget {
  const BlockedUsersScreen({super.key});

  @override
  State<BlockedUsersScreen> createState() => _BlockedUsersScreenState();
}

class _BlockedUsersScreenState extends State<BlockedUsersScreen> {
  final _unblocking = <String>{};
  List<Map<String, dynamic>>? _people;
  bool _loadFailed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final people = await CommunityApi.instance.list('/blocked-users');
      if (mounted) setState(() => _people = people);
    } catch (_) {
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  Future<void> _unblock(Map<String, dynamic> person) async {
    final id = '${person['_id']}';
    final email = person['email'] as String;
    if (_unblocking.contains(id)) return;
    setState(() => _unblocking.add(id));
    try {
      final result = await CommunityApi.instance.request(
        '/direct/block?email=${Uri.encodeComponent(email)}',
        method: 'PUT',
        body: {'blocked': false},
      );
      if (result['blocked'] != false) throw StateError('Unblock failed');
      if (mounted) {
        setState(() => _people?.removeWhere((row) => '${row['_id']}' == id));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          AppSnackBar(
            tone: AppSnackBarTone.error,
            content: Text(userFacingError(error)),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _unblocking.remove(id));
    }
  }

  @override
  Widget build(BuildContext context) => ClubScaffold(
    appBar: const ClubHeader(title: 'Blocked users', showBack: true),
    body: _body(),
  );

  Widget _body() {
    if (_loadFailed) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Could not load blocked users.'),
            TextButton(
              onPressed: () {
                setState(() => _loadFailed = false);
                _load();
              },
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }
    final people = _people;
    if (people == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (people.isEmpty) {
      return const Center(child: Text('No blocked users.'));
    }
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: people.length,
      separatorBuilder: (_, _) => const SizedBox(height: 7),
      itemBuilder: (context, index) {
        final person = people[index];
        final id = '${person['_id']}';
        final name = '${person['full_name'] ?? 'Highlander'}';
        final photo = '${person['profile_photo'] ?? ''}';
        return Card(
          key: ValueKey(id),
          margin: EdgeInsets.zero,
          child: ListTile(
            leading: UserAvatar(
              userId: id,
              email: '${person['email']}',
              name: name,
              image: ClubRepository.mediaUrl(
                photo.isNotEmpty ? photo : person['profileImage'] ?? '',
              ),
              radius: 20,
            ),
            title: Text(
              name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            trailing: TextButton(
              onPressed: _unblocking.contains(id)
                  ? null
                  : () => _unblock(person),
              style: TextButton.styleFrom(
                foregroundColor: brandAccent,
                backgroundColor: brandAccentLight,
                shape: const StadiumBorder(),
              ),
              child: Text(_unblocking.contains(id) ? 'Unblocking…' : 'Unblock'),
            ),
          ),
        );
      },
    );
  }
}
