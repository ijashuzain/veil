import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:veil/src/core/config/app_environment.dart';
import 'package:veil/src/core/providers/ad_providers.dart';
import 'package:veil/src/core/router/app_router.dart';
import 'package:veil/src/core/theme/veil_theme.dart';
import 'package:veil/src/features/auth/repository/user_profile_repository.dart';
import 'package:veil/src/features/auth/utils/auth_display_name.dart';
import 'package:veil/src/features/auth/view_model/premium_view_model/premium_view_model.dart';
import 'package:veil/src/features/auth/view_model/auth_view_model/auth_view_model.dart';
import 'package:veil/src/features/letterboxd/view/letterboxd_import_export_sheet.dart';
import 'package:veil/src/features/social/models/user_profile_summary.dart';
import 'package:veil/src/features/social/models/user_relationship.dart';
import 'package:veil/src/features/social/repository/social_repository.dart';
import 'package:veil/src/features/social/view_model/social_library_view_model/social_library_view_model.dart';
import 'package:veil/src/shared/components/veil_sheet.dart';
import 'package:veil/src/shared/components/veil_toast.dart';
import 'package:veil/src/shared/layout/adaptive_content.dart';
import 'package:veil/src/shared/layout/veil_breakpoints.dart';

class ProfileView extends ConsumerStatefulWidget {
  const ProfileView({super.key});

  @override
  ConsumerState<ProfileView> createState() => _ProfileViewState();
}

class _ProfileViewState extends ConsumerState<ProfileView> {
  var _following = <UserProfileSummary>[];
  var _followers = <UserProfileSummary>[];

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadFollows);
  }

  @override
  Widget build(BuildContext context) {
    final social = ref.watch(socialLibraryViewModelProvider);
    final auth = ref.watch(authViewModelProvider);
    final authVm = ref.read(authViewModelProvider.notifier);
    final isPremium = ref.watch(currentUserIsPremiumProvider).value ?? false;
    final privacyOptionsRequired = ref.watch(
      adControllerProvider.select((state) => state.privacyOptionsRequired),
    );

    return Scaffold(
      backgroundColor: VeilColors.bg0,
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          0,
          VeilLayout.pageTopPadding(context),
          0,
          28,
        ),
        child: AdaptiveContent(
          maxWidth: VeilLayout.readableMaxWidth(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Profile',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 18),
              _ProfileHeader(
                displayName: authDisplayName(auth.user),
                handle: auth.user?.email ?? '@veil',
                watched: social.diary.length,
                favorites: social.favorites.length,
                following: _following.length,
                followers: _followers.length,
                onFollowingTap: () => _openMembersPage(
                  title: 'Following',
                  users: _following,
                  reloadUsers: () async {
                    await _loadFollows();
                    return _following;
                  },
                  emptyText: 'Not following anyone yet',
                ),
                onFollowersTap: () => _openMembersPage(
                  title: 'Followers',
                  users: _followers,
                  reloadUsers: () async {
                    await _loadFollows();
                    return _followers;
                  },
                  emptyText: 'No followers yet',
                ),
              ),
              const SizedBox(height: 16),
              _SettingsSection(
                children: [
                  _SettingsRow(
                    icon: Icons.import_export_rounded,
                    label: 'Letterboxd Import/Export',
                    onTap: _openLetterboxdTools,
                  ),
                  if (isPremium)
                    _SettingsRow(
                      key: const ValueKey('gift-premium-row'),
                      icon: Icons.workspace_premium_rounded,
                      label: 'Give Premium Access',
                      onTap: _openGrantPremiumSheet,
                    ),
                ],
              ),
              const SizedBox(height: 12),
              _SettingsSection(
                children: [
                  _SettingsRow(
                    icon: Icons.support_agent_rounded,
                    label: 'Support & Safety',
                    onTap: () => _openExternalUrl(AppEnvironment.supportUrl),
                  ),
                  if (privacyOptionsRequired)
                    _SettingsRow(
                      key: const ValueKey('privacy-choices-row'),
                      icon: Icons.tune_rounded,
                      label: 'Privacy choices',
                      onTap: () => unawaited(
                        ref
                            .read(adControllerProvider.notifier)
                            .showPrivacyOptions(),
                      ),
                    ),
                  _SettingsRow(
                    icon: Icons.privacy_tip_outlined,
                    label: 'Privacy Policy',
                    onTap: () =>
                        _openExternalUrl(AppEnvironment.privacyPolicyUrl),
                  ),
                  _SettingsRow(
                    icon: Icons.description_outlined,
                    label: 'Terms and Conditions',
                    onTap: () =>
                        _openExternalUrl(AppEnvironment.termsAndConditionsUrl),
                  ),
                  _SettingsRow(
                    key: const ValueKey('delete-account-row'),
                    icon: Icons.delete_forever_rounded,
                    label: 'Delete Account',
                    destructive: true,
                    onTap: () => _deleteAccount(authVm),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () async {
                    await authVm.signOut();
                    if (context.mounted) const OnboardingRoute().go(context);
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: VeilColors.red,
                    side: BorderSide(
                      color: VeilColors.red.withValues(alpha: .45),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        VeilTheme.controlRadius,
                      ),
                    ),
                  ),
                  child: const Text(
                    'Sign out',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _loadFollows() async {
    final repository = ref.read(socialRepositoryProvider);
    final userId = repository.currentUserId;
    final followingIds = await repository.following(userId);
    final followersIds = await repository.followers(userId);
    final following = await repository.userProfilesForIds(followingIds);
    final followers = await repository.userProfilesForIds(followersIds);
    if (!mounted) return;
    setState(() {
      _following = following;
      _followers = followers;
    });
  }

  void _openLetterboxdTools() {
    showVeilBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: VeilColors.bg1,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      clipBehavior: Clip.antiAlias,
      builder: (_) => const LetterboxdImportExportSheet(),
    );
  }

  void _openGrantPremiumSheet() {
    showVeilBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: VeilColors.bg1,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      clipBehavior: Clip.antiAlias,
      builder: (_) => const _GrantPremiumSheet(),
    );
  }

  void _openMembersPage({
    required String title,
    required List<UserProfileSummary> users,
    required Future<List<UserProfileSummary>> Function() reloadUsers,
    required String emptyText,
  }) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _ProfileMembersPage(
          title: title,
          users: users,
          reloadUsers: reloadUsers,
          emptyText: emptyText,
        ),
      ),
    );
  }

  Future<void> _openExternalUrl(String url) async {
    try {
      final opened = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
      if (!mounted || opened) return;
      showVeilToast(context, 'Could not open that page right now.');
    } catch (_) {
      if (!mounted) return;
      showVeilToast(context, 'Could not open that page right now.');
    }
  }

  Future<void> _deleteAccount(AuthViewModel authVm) async {
    final reason = await showVeilBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: VeilColors.bg1,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      clipBehavior: Clip.antiAlias,
      builder: (_) => _DeleteAccountReasonSheet(
        onLearnMoreTap: () =>
            _openExternalUrl(AppEnvironment.accountDeletionUrl),
      ),
    );
    if (!mounted || reason == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: VeilColors.panel,
          title: const Text('Delete account?'),
          content: const Text(
            'Your profile will be removed from discovery and your private library activity will be deleted. Public reviews, comments, and reactions may stay visible as Deleted user.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              key: const ValueKey('confirm-delete-account'),
              style: FilledButton.styleFrom(backgroundColor: VeilColors.red),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Delete account'),
            ),
          ],
        );
      },
    );
    if (!mounted || confirmed != true) return;

    try {
      await ref
          .read(socialLibraryViewModelProvider.notifier)
          .deleteCurrentAccount(reason: reason);
      await authVm.signOut();
      if (!mounted) return;
      try {
        const OnboardingRoute().go(context);
      } catch (_) {
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).popUntil((route) => route.isFirst);
        }
      }
    } catch (error) {
      if (!mounted) return;
      showVeilToast(context, 'Could not delete account. Please try again.');
    }
  }
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({
    required this.displayName,
    required this.handle,
    required this.watched,
    required this.favorites,
    required this.following,
    required this.followers,
    required this.onFollowingTap,
    required this.onFollowersTap,
  });

  final String displayName;
  final String handle;
  final int watched;
  final int favorites;
  final int following;
  final int followers;
  final VoidCallback onFollowingTap;
  final VoidCallback onFollowersTap;

  @override
  Widget build(BuildContext context) {
    final initial = displayName.isEmpty
        ? 'V'
        : displayName.substring(0, 1).toUpperCase();
    return DecoratedBox(
      decoration: BoxDecoration(
        color: VeilColors.panel.withValues(alpha: .88),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: VeilColors.hairlineStrong),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: VeilColors.panelRaised,
                  child: Text(
                    initial,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        handle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: VeilColors.text3,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            const Divider(color: VeilColors.hairline),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _Stat(number: '$watched', label: 'Watched'),
                ),
                Expanded(
                  child: _Stat(number: '$favorites', label: 'Favorites'),
                ),
                Expanded(
                  child: _Stat(
                    number: '$following',
                    label: 'Following',
                    onTap: onFollowingTap,
                  ),
                ),
                Expanded(
                  child: _Stat(
                    number: '$followers',
                    label: 'Followers',
                    onTap: onFollowersTap,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingsSection extends StatelessWidget {
  const _SettingsSection({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: VeilColors.panel.withValues(alpha: .84),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: VeilColors.hairlineStrong),
      ),
      child: Column(
        children: [
          for (final entry in children.indexed) ...[
            entry.$2,
            if (entry.$1 != children.length - 1)
              const Divider(height: 1, color: VeilColors.hairline),
          ],
        ],
      ),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.destructive = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final color = destructive ? VeilColors.red : Colors.white;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Row(
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: destructive ? VeilColors.red : VeilColors.text3,
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileMembersPage extends StatefulWidget {
  const _ProfileMembersPage({
    required this.title,
    required this.users,
    required this.reloadUsers,
    required this.emptyText,
  });

  final String title;
  final List<UserProfileSummary> users;
  final Future<List<UserProfileSummary>> Function() reloadUsers;
  final String emptyText;

  @override
  State<_ProfileMembersPage> createState() => _ProfileMembersPageState();
}

class _ProfileMembersPageState extends State<_ProfileMembersPage> {
  late List<UserProfileSummary> _users;

  @override
  void initState() {
    super.initState();
    _users = widget.users;
  }

  Future<void> _reload() async {
    final users = await widget.reloadUsers();
    if (!mounted) return;
    setState(() => _users = users);
  }

  @override
  Widget build(BuildContext context) {
    final countLabel = _users.length == 1
        ? '1 member'
        : '${_users.length} members';
    return Scaffold(
      backgroundColor: VeilColors.bg1,
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          0,
          VeilLayout.pageTopPadding(context),
          0,
          28,
        ),
        child: AdaptiveContent(
          maxWidth: VeilLayout.readableMaxWidth(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _PageHeader(title: widget.title, subtitle: countLabel),
              const SizedBox(height: 18),
              _MemberList(
                users: _users,
                emptyText: widget.emptyText,
                onRelationshipChanged: _reload,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PageHeader extends StatelessWidget {
  const _PageHeader({required this.title, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        IconButton(
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.chevron_left_rounded),
          color: Colors.white,
          style: IconButton.styleFrom(
            backgroundColor: VeilColors.panel,
            side: const BorderSide(color: VeilColors.hairline),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 3),
                Text(
                  subtitle!,
                  style: const TextStyle(
                    color: VeilColors.text3,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _DeleteAccountReasonSheet extends StatefulWidget {
  const _DeleteAccountReasonSheet({required this.onLearnMoreTap});

  final VoidCallback onLearnMoreTap;

  @override
  State<_DeleteAccountReasonSheet> createState() =>
      _DeleteAccountReasonSheetState();
}

class _DeleteAccountReasonSheetState extends State<_DeleteAccountReasonSheet> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          18,
          20,
          MediaQuery.viewInsetsOf(context).bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Delete account',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                  color: Colors.white,
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Text(
              'Tell us why you are leaving.',
              style: TextStyle(color: VeilColors.text3, fontSize: 13),
            ),
            const SizedBox(height: 6),
            TextButton(
              onPressed: widget.onLearnMoreTap,
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                alignment: Alignment.centerLeft,
              ),
              child: const Text(
                'See what happens when you delete your account',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('delete-account-reason'),
              controller: _controller,
              minLines: 3,
              maxLines: 5,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Reason',
                hintStyle: const TextStyle(color: VeilColors.text3),
                filled: true,
                fillColor: VeilColors.bg2,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: VeilColors.hairline),
                ),
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () {
                  final reason = _controller.text.trim();
                  if (reason.isEmpty) return;
                  Navigator.of(context).pop(reason);
                },
                style: FilledButton.styleFrom(
                  backgroundColor: VeilColors.red,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                child: const Text('Continue'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GrantPremiumSheet extends ConsumerStatefulWidget {
  const _GrantPremiumSheet();

  @override
  ConsumerState<_GrantPremiumSheet> createState() => _GrantPremiumSheetState();
}

class _GrantPremiumSheetState extends ConsumerState<_GrantPremiumSheet> {
  static final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  final _controller = TextEditingController();
  var _submitting = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _controller.text.trim();
    if (!_emailPattern.hasMatch(email)) {
      setState(() => _error = 'Enter a valid email address.');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final result = await ref
          .read(userProfileRepositoryProvider)
          .grantPremiumByEmail(email);
      if (!mounted) return;
      switch (result) {
        case 'granted':
          Navigator.of(context).pop();
          showVeilToast(context, 'Premium enabled for $email.');
          return;
        case 'already_premium':
          _error = 'This user already has premium.';
        case 'self':
          _error = 'You already have premium.';
        default:
          _error = 'No registered user found with that email.';
      }
    } catch (_) {
      if (!mounted) return;
      _error = 'Could not give premium access. Please try again.';
    }
    setState(() => _submitting = false);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          18,
          20,
          MediaQuery.viewInsetsOf(context).bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Give Premium Access',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                  color: Colors.white,
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Enter the email of a registered Veil user to enable premium for them.',
              style: TextStyle(color: VeilColors.text3, fontSize: 13),
            ),
            const SizedBox(height: 14),
            TextField(
              key: const ValueKey('gift-premium-email'),
              controller: _controller,
              enabled: !_submitting,
              autofocus: true,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Email',
                hintStyle: const TextStyle(color: VeilColors.text3),
                errorText: _error,
                filled: true,
                fillColor: VeilColors.bg2,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: VeilColors.hairline),
                ),
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _submitting ? null : _submit,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                child: _submitting
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Give Premium'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MemberList extends StatelessWidget {
  const _MemberList({
    required this.users,
    required this.emptyText,
    required this.onRelationshipChanged,
  });

  final List<UserProfileSummary> users;
  final String emptyText;
  final Future<void> Function() onRelationshipChanged;

  @override
  Widget build(BuildContext context) {
    if (users.isEmpty) {
      return _EmptyPanel(text: emptyText);
    }
    return Column(
      children: [
        for (final user in users)
          _MemberRow(
            key: ValueKey(user.userId),
            user: user,
            onRelationshipChanged: onRelationshipChanged,
          ),
      ],
    );
  }
}

class _MemberRow extends ConsumerStatefulWidget {
  const _MemberRow({
    super.key,
    required this.user,
    required this.onRelationshipChanged,
  });

  final UserProfileSummary user;
  final Future<void> Function() onRelationshipChanged;

  @override
  ConsumerState<_MemberRow> createState() => _MemberRowState();
}

class _MemberRowState extends ConsumerState<_MemberRow> {
  UserRelationship? _relationship;
  var _loading = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadRelationship);
  }

  @override
  void didUpdateWidget(covariant _MemberRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.user.userId != widget.user.userId) {
      _relationship = null;
      Future.microtask(_loadRelationship);
    }
  }

  Future<void> _loadRelationship() async {
    final relationship = await ref
        .read(socialRepositoryProvider)
        .relationshipWith(widget.user.userId);
    if (!mounted) return;
    setState(() => _relationship = relationship);
  }

  Future<void> _runAction() async {
    final relationship = _relationship;
    if (relationship == null || _loading) return;
    setState(() => _loading = true);
    final repository = ref.read(socialRepositoryProvider);
    switch (relationship.status) {
      case UserRelationshipStatus.requested:
        await repository.cancelFollowRequest(widget.user.userId);
        break;
      case UserRelationshipStatus.following:
      case UserRelationshipStatus.friends:
        await repository.unfollowUser(widget.user.userId);
        break;
      case UserRelationshipStatus.incomingRequest:
        final requestId = relationship.incomingRequest?.id;
        if (requestId != null && requestId.isNotEmpty) {
          await repository.acceptFollowRequest(requestId);
        }
        break;
      case UserRelationshipStatus.none:
      case UserRelationshipStatus.followsMe:
        await repository.followUser(
          widget.user.userId,
          recipientDisplayName: widget.user.displayName,
        );
        break;
      case UserRelationshipStatus.self:
      case UserRelationshipStatus.blocked:
        break;
    }
    await _loadRelationship();
    await widget.onRelationshipChanged();
    if (!mounted) return;
    setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final relationship = _relationship;
    final label = _relationshipActionLabel(relationship?.status);
    final showAction =
        relationship != null &&
        relationship.status != UserRelationshipStatus.self &&
        relationship.status != UserRelationshipStatus.blocked;
    return InkWell(
      onTap: () => UserProfileRoute(
        id: widget.user.userId,
        displayName: widget.user.displayName,
      ).push(context),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: VeilColors.panel,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: VeilColors.hairline),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: VeilColors.red.withValues(alpha: .18),
              child: const Icon(Icons.person_rounded, color: Colors.white),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.user.displayName.trim().isEmpty
                        ? _displayName(widget.user.userId)
                        : widget.user.displayName,
                    style: const TextStyle(fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _displayName(widget.user.userId),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: VeilColors.text3,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            if (showAction)
              TextButton(
                onPressed: _loading ? null : _runAction,
                child: Text(label),
              ),
          ],
        ),
      ),
    );
  }
}

String _relationshipActionLabel(UserRelationshipStatus? status) {
  return switch (status) {
    UserRelationshipStatus.requested => 'Requested',
    UserRelationshipStatus.followsMe => 'Follow Back',
    UserRelationshipStatus.following => 'Following',
    UserRelationshipStatus.friends => 'Friends',
    UserRelationshipStatus.incomingRequest => 'Accept',
    UserRelationshipStatus.blocked => 'Blocked',
    UserRelationshipStatus.self => 'You',
    UserRelationshipStatus.none || null => 'Follow',
  };
}

class _EmptyPanel extends StatelessWidget {
  const _EmptyPanel({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: VeilColors.panel,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: VeilColors.hairline),
      ),
      child: Text(
        text,
        style: const TextStyle(color: VeilColors.text3, fontSize: 12),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.number, required this.label, this.onTap});

  final String number;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          children: [
            Text(
              number,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: VeilColors.text4, fontSize: 10),
            ),
          ],
        ),
      ),
    );
  }
}

String _displayName(String userId) {
  final count = userId.length < 8 ? userId.length : 8;
  return '@${userId.substring(0, count)}';
}
