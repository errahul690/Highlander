import 'package:Highlanders/shared/widgets/app_snack_bar.dart';
import 'package:flutter/material.dart';

import 'package:Highlanders/features/community/data/community_api.dart';
import 'package:Highlanders/core/network/network_read.dart';
import 'package:Highlanders/features/chat/screens/chat_screen.dart';
import 'package:Highlanders/features/support/data/support_hub_repository.dart';
import 'package:Highlanders/shared/widgets/header_action_icon.dart';

class CustomerSupportButton extends StatefulWidget {
  const CustomerSupportButton({super.key});
  @override
  State<CustomerSupportButton> createState() => _CustomerSupportButtonState();
}

class _CustomerSupportButtonState extends State<CustomerSupportButton> {
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    SupportHubRepository.instance.addListener(_onName);
  }

  @override
  void dispose() {
    SupportHubRepository.instance.removeListener(_onName);
    super.dispose();
  }

  void _onName() {
    if (mounted) setState(() {});
  }

  Future<void> _open() async {
    setState(() => _loading = true);
    try {
      final contact = await CommunityApi.instance.request('/support-contact');
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ChatScreen(
            title: SupportHubRepository.instance.name,
            isCare: true,
            recipientEmail: '${contact['email']}',
          ),
        ),
      );
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          AppSnackBar(
            tone: AppSnackBarTone.error,
            content: Text(userFacingError(error)),
          ),
        );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const actionWidth = 30.0;
    return IconButton(
      key: const ValueKey('header-customer-support'),
      tooltip: SupportHubRepository.instance.name,
      constraints: BoxConstraints.tightFor(width: actionWidth, height: 40),
      style: IconButton.styleFrom(
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        minimumSize: Size(actionWidth, 40),
        padding: EdgeInsets.zero,
      ),
      padding: EdgeInsets.zero,
      onPressed: _loading ? null : _open,
      icon: _loading
          ? const SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white,
              ),
            )
          : const ClubHeaderIcon(icon: Icons.headset_mic_outlined),
    );
  }
}
