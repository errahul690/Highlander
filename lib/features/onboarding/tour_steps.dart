import 'package:flutter/material.dart';

import 'package:Highlanders/core/session/session.dart';
import 'package:Highlanders/shared/widgets/spotlight_tour.dart';

/// Huddles tab: its three tabs and search, then what chats can do.
List<TourStep> huddlesTourSteps({
  required List<GlobalKey> tabKeys,
  required GlobalKey searchKey,
}) => [
  const TourStep(
    icon: Icons.forum_rounded,
    title: 'Welcome to Huddles',
    body:
        'Your home for every conversation with fellow Highlanders. '
        'Here’s a quick look around. It takes less than a minute.',
  ),
  TourStep(
    target: tabKeys[0],
    icon: Icons.campaign_rounded,
    title: 'Huddles',
    body:
        'Official fan rooms made by the club. Join one to talk about '
        'matches, tickets and away days with everyone.',
  ),
  TourStep(
    target: tabKeys[1],
    icon: Icons.chat_bubble_rounded,
    title: 'Chats',
    body:
        'Private one-to-one chats with your friends. The badge shows how '
        'many messages you haven’t read yet.',
  ),
  TourStep(
    target: tabKeys[2],
    icon: Icons.groups_rounded,
    title: 'Groups',
    body:
        'Make your own group, add friends and give it a name and a '
        'photo. Admins choose who can post and add people.',
  ),
  TourStep(
    target: searchKey,
    icon: Icons.search_rounded,
    title: 'Search',
    body: 'Find any huddle, chat or group in a second.',
  ),
  const TourStep(
    icon: Icons.auto_awesome_rounded,
    title: 'Chat superpowers',
    body: 'Inside any chat you can also:',
    features: [
      (Icons.schedule_send_rounded, 'Schedule a message: long-press Send.'),
      (Icons.timelapse_rounded, 'Turn on disappearing messages.'),
      (Icons.photo_library_rounded, 'Send photo albums, then crop or rotate.'),
      (Icons.reply_rounded, 'Reply, forward, star or pin any message.'),
      (Icons.translate_rounded, 'Translate messages into your language.'),
      (Icons.info_outline_rounded, 'Tap a name for contact or group info.'),
    ],
  ),
];

/// Feed: what the feed shows, posting, the header buttons and every tab
/// of the bottom bar. Targets use keys those widgets already carry.
List<TourStep> feedTourSteps() => [
  TourStep(
    icon: Icons.waving_hand_rounded,
    title: switch (Session.name.trim()) {
      '' => 'Welcome!',
      final name => 'Welcome, $name!',
    },
    body:
        'This is your feed: club news, match moments and posts from '
        'fans, all in one place. Let’s take a quick tour.',
  ),
  const TourStep(
    icon: Icons.dynamic_feed_rounded,
    title: 'What’s on your feed',
    body: 'Scroll down to find:',
    features: [
      (Icons.sports_soccer_rounded, 'Live match cards and recent results.'),
      (Icons.amp_stories_rounded, 'Matchday stories: tap one to watch.'),
      (Icons.campaign_rounded, 'Club announcements and fan polls.'),
      (Icons.favorite_rounded, 'Fan posts to like, comment on and share.'),
    ],
  ),
  const TourStep(
    targetKey: ValueKey('feed-post-action'),
    icon: Icons.add_circle_rounded,
    title: 'Create a post',
    body:
        'On the feed, tap here to share photos, videos or your thoughts '
        'with every Highlander. From other tabs it brings you back here.',
  ),
  const TourStep(
    targetKey: ValueKey('header-search'),
    icon: Icons.search_rounded,
    title: 'Search',
    body: 'Find people, huddles, groups and posts.',
  ),
  const TourStep(
    targetKey: ValueKey('header-customer-support'),
    icon: Icons.headset_mic_outlined,
    title: 'Support',
    body: 'Chat with the support team for help with the app or your account.',
  ),
  const TourStep(
    targetKey: ValueKey('header-notifications'),
    icon: Icons.notifications_rounded,
    title: 'Notifications',
    body: 'Likes, comments, new followers and match alerts land here.',
  ),
  const TourStep(
    targetKey: ValueKey('nav-friends'),
    icon: Icons.people_alt_rounded,
    title: 'Friends',
    body: 'Find fans to follow and see who follows you.',
  ),
  const TourStep(
    targetKey: ValueKey('nav-huddles'),
    icon: Icons.forum_rounded,
    title: 'Huddles',
    body: 'Official fan rooms, private chats and your own groups.',
  ),
  const TourStep(
    targetKey: ValueKey('nav-explore'),
    icon: Icons.explore_rounded,
    title: 'Explore',
    body:
        'The squad, fixtures and results, grounds, the photo gallery and more.',
  ),
  const TourStep(
    targetKey: ValueKey('nav-profile'),
    icon: Icons.person_rounded,
    title: 'Your profile',
    body:
        'Your posts, photos and followers. Edit your profile and open '
        'Settings from here.',
  ),
];

/// Settings: each section, ending with log out.
List<TourStep> settingsTourSteps() => const [
  TourStep(
    icon: Icons.settings_rounded,
    title: 'Your settings',
    body:
        'Control who can reach you and what others see. Here’s what each '
        'option does.',
  ),
  TourStep(
    targetKey: ValueKey('settings-chat'),
    icon: Icons.chat_bubble_rounded,
    title: 'Chat Settings',
    body:
        'Choose who can message you, show or hide when you’re online, and '
        'decide which media downloads by itself.',
  ),
  TourStep(
    targetKey: ValueKey('settings-groups'),
    icon: Icons.groups_rounded,
    title: 'Group Settings',
    body: 'Decide whether people can add you to groups or must invite you.',
  ),
  TourStep(
    targetKey: ValueKey('settings-follow'),
    icon: Icons.manage_accounts_rounded,
    title: 'Follow Settings',
    body:
        'Make your profile private so you approve each new follower '
        'yourself.',
  ),
  TourStep(
    targetKey: ValueKey('settings-follow-requests'),
    icon: Icons.person_add_alt_1_rounded,
    title: 'Follow Requests',
    body: 'Accept or decline fans who asked to follow you.',
  ),
  TourStep(
    targetKey: ValueKey('settings-blocked'),
    icon: Icons.block_rounded,
    title: 'Blocked users',
    body: 'See everyone you’ve blocked and unblock them any time.',
  ),
  TourStep(
    targetKey: ValueKey('settings-legal'),
    icon: Icons.privacy_tip_rounded,
    title: 'Terms & privacy',
    body: 'Read how Highlanders works and how your data is used.',
  ),
  TourStep(
    targetKey: ValueKey('logout-button'),
    icon: Icons.logout_rounded,
    title: 'Log out',
    body: 'Sign out of this phone. Your account and chats stay safe.',
  ),
];
