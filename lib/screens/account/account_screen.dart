import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../data/models.dart';
import '../../state/account_provider.dart';
import '../../state/auth_provider.dart';
import '../../state/order_provider.dart';
import '../../state/wishlist_provider.dart';
import '../../widgets/common.dart';
import '../auth/login_screen.dart';
import '../auth/register_screen.dart';
import '../blog/blog_screen.dart';
import '../chat/conversations_screen.dart';
import '../compare/compare_screen.dart';
import '../coupons/coupons_screen.dart';
import '../orders/orders_screen.dart';
import '../orders/refunds_screen.dart';
import '../orders/track_order_screen.dart';
import '../pages/static_page_screen.dart';
import '../store/stores_screen.dart';
import '../support/tickets_screen.dart';
import '../wishlist/wishlist_screen.dart';
import 'addresses_screen.dart';
import 'change_password_screen.dart';
import 'edit_profile_screen.dart';
import 'notifications_screen.dart';
import 'settings_screen.dart';
import '../../widgets/app_header.dart';

class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final orders = context.watch<OrderProvider>();
    final account = context.watch<AccountProvider>();
    final wish = context.watch<WishlistProvider>();
    final user = auth.user;
    final multi = context.multiVendor;

    Future<void> guarded(Widget page) async {
      if (await ensureLoggedIn(context) && context.mounted) context.push(page);
    }

    return Scaffold(
      appBar: AppHeader(
        title: const HeaderTitle('My Account'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push(const SettingsScreen()),
          ),
        ],
      ),
      body: PullRefresh(
        onRefresh: () async {
          await Future.wait([
            context.read<AuthProvider>().refresh(),
            context.read<AccountProvider>().load(force: true),
            context.read<OrderProvider>().load(force: true),
          ]);
        },
        child: ListView(
          padding: EdgeInsets.only(
            bottom: 32 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Header(user: user),
                  const SizedBox(height: 14),
                  if (user != null)
                    Row(
                      children: [
                        _Stat(
                          '${orders.orders.length}',
                          'Orders',
                          () => context.push(const OrdersScreen()),
                          loading: orders.waiting,
                        ),
                        _Stat(
                          '${wish.count}',
                          'Wishlist',
                          () => context.push(const WishlistScreen()),
                        ),
                        if (multi)
                          _Stat(
                            '${account.followed.length}',
                            'Following',
                            () => context.push(
                              const StoresScreen(followedOnly: true),
                            ),
                          ),
                        _Stat(
                          '${account.addresses.length}',
                          'Addresses',
                          () => context.push(const AddressesScreen()),
                          loading: account.waiting,
                        ),
                      ],
                    ),
                  const SizedBox(height: 14),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 8, 14),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Text(
                                'My orders',
                                style: context.tt.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const Spacer(),
                              TextButton(
                                onPressed: () => guarded(const OrdersScreen()),
                                child: const Text('View all'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              _OrderShortcut(
                                Icons.payments_outlined,
                                'To pay',
                                orders.countWhere(
                                  (o) =>
                                      !o.paid &&
                                      o.status == OrderStatus.pending,
                                ),
                                () => guarded(
                                  const OrdersScreen(
                                    initial: OrderStatus.pending,
                                  ),
                                ),
                              ),
                              _OrderShortcut(
                                Icons.inventory_2_outlined,
                                'To ship',
                                orders.countWhere(
                                  (o) =>
                                      o.status == OrderStatus.confirmed ||
                                      o.status == OrderStatus.readyToShip,
                                ),
                                () => guarded(
                                  const OrdersScreen(
                                    initial: OrderStatus.confirmed,
                                  ),
                                ),
                              ),
                              _OrderShortcut(
                                Icons.local_shipping_outlined,
                                'Shipped',
                                orders.countWhere(
                                  (o) => o.status == OrderStatus.shipped,
                                ),
                                () => guarded(
                                  const OrdersScreen(
                                    initial: OrderStatus.shipped,
                                  ),
                                ),
                              ),
                              _OrderShortcut(
                                Icons.rate_review_outlined,
                                'To review',
                                orders.countWhere((o) => o.canReview),
                                () => guarded(
                                  const OrdersScreen(
                                    initial: OrderStatus.delivered,
                                  ),
                                ),
                              ),
                              _OrderShortcut(
                                Icons.assignment_return_outlined,
                                'Returns',
                                orders.refunds.length,
                                () => guarded(const RefundsScreen()),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  _Group('Shopping', [
                    _Item(
                      Icons.favorite_border,
                      'Wishlist',
                      () => context.push(const WishlistScreen()),
                      trailing: wish.count > 0 ? '${wish.count}' : null,
                    ),
                    _Item(
                      Icons.compare_arrows,
                      'Compare products',
                      () => context.push(const CompareScreen()),
                    ),
                    _Item(
                      Icons.confirmation_number_outlined,
                      'Coupons & vouchers',
                      () => context.push(const CouponsScreen()),
                    ),
                    if (multi)
                      _Item(
                        Icons.storefront_outlined,
                        'Followed stores',
                        () => context.push(
                          const StoresScreen(followedOnly: true),
                        ),
                      ),
                    _Item(
                      Icons.local_shipping_outlined,
                      'Track an order',
                      () => context.push(const TrackOrderScreen()),
                    ),
                  ]),
                  _Group('Account', [
                    _Item(
                      Icons.person_outline,
                      'Edit profile',
                      () => guarded(const EditProfileScreen()),
                    ),
                    _Item(
                      Icons.location_on_outlined,
                      'Address book',
                      () => guarded(const AddressesScreen()),
                    ),
                    _Item(
                      Icons.lock_outline,
                      'Change password',
                      () => guarded(const ChangePasswordScreen()),
                    ),
                    _Item(
                      Icons.notifications_none_rounded,
                      'Notifications',
                      () => guarded(const NotificationsScreen()),
                      trailing: account.unreadNotifications > 0
                          ? '${account.unreadNotifications} new'
                          : null,
                    ),
                  ]),
                  _Group('Help & support', [
                    if (multi)
                      _Item(
                        Icons.chat_bubble_outline,
                        'Messages',
                        () => guarded(const ConversationsScreen()),
                        trailing: account.unreadMessages > 0
                            ? '${account.unreadMessages}'
                            : null,
                      ),
                    _Item(
                      Icons.support_agent,
                      'Support tickets',
                      () => guarded(const TicketsScreen()),
                    ),
                    _Item(
                      Icons.help_outline,
                      'FAQ',
                      () => context.push(
                        const StaticPageScreen(page: StaticPage.faq),
                      ),
                    ),
                    _Item(
                      Icons.article_outlined,
                      'Blog',
                      () => context.push(const BlogScreen()),
                    ),
                  ]),
                  _Group('More', [
                    _Item(
                      Icons.settings_outlined,
                      'Settings',
                      () => context.push(const SettingsScreen()),
                    ),
                    _Item(
                      Icons.info_outline,
                      'About us',
                      () => context.push(
                        const StaticPageScreen(page: StaticPage.about),
                      ),
                    ),
                    _Item(
                      Icons.privacy_tip_outlined,
                      'Privacy policy',
                      () => context.push(
                        const StaticPageScreen(page: StaticPage.privacy),
                      ),
                    ),
                    _Item(
                      Icons.description_outlined,
                      'Terms & conditions',
                      () => context.push(
                        const StaticPageScreen(page: StaticPage.terms),
                      ),
                    ),
                  ]),
                  if (user != null)
                    Card(
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        leading: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: AppColors.danger.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: const Icon(
                            Icons.logout_rounded,
                            color: AppColors.danger,
                            size: 20,
                          ),
                        ),
                        title: const Text(
                          'Sign out',
                          style: TextStyle(
                            color: AppColors.danger,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          [
                            user.email,
                            user.phone,
                            user.name,
                          ].firstWhere((s) => s.isNotEmpty, orElse: () => ''),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.tt.bodySmall,
                        ),
                        trailing: const Icon(
                          Icons.chevron_right,
                          color: AppColors.danger,
                        ),
                        onTap: () async {
                          if (await confirmDialog(
                            context,
                            title: 'Sign out?',
                            message: 'You can sign back in any time.',
                            confirm: 'Sign out',
                            destructive: true,
                          )) {
                            auth.logout();
                            if (context.mounted) context.snack('Signed out');
                          }
                        },
                      ),
                    ),
                  const SizedBox(height: 16),
                  Center(
                    child: Text('Version 1.0.0', style: context.tt.bodySmall),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final User? user;
  const _Header({required this.user});
  @override
  Widget build(BuildContext context) {
    final u = user;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: AppColors.brandGradient,
        borderRadius: BorderRadius.circular(4),
      ),
      child: u == null
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Welcome',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Sign in for orders, wishlist sync and exclusive deals.',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.85)),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundBuilder: plainButton,
                          backgroundColor: Colors.white,
                          foregroundColor: AppColors.primary,
                          minimumSize: const Size(0, 44),
                        ),
                        onPressed: () => context.push(const LoginScreen()),
                        child: const Text('Sign in'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Colors.white70),
                          minimumSize: const Size(0, 44),
                        ),
                        onPressed: () => context.push(const RegisterScreen()),
                        child: const Text('Register'),
                      ),
                    ),
                  ],
                ),
              ],
            )
          : InkWell(
              onTap: () => context.push(const EditProfileScreen()),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 32,
                    backgroundColor: Colors.white,
                    child: Text(
                      u.initials,
                      style: TextStyle(
                        color: AppColors.primary,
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
                          u.name,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          u.email,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.85),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right, color: Colors.white),
                ],
              ),
            ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String value;
  final String label;
  final VoidCallback onTap;
  final bool loading;
  const _Stat(this.value, this.label, this.onTap, {this.loading = false});
  @override
  Widget build(BuildContext context) => Expanded(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: AppCard(
        padding: const EdgeInsets.symmetric(vertical: 12),
        onTap: onTap,
        child: Column(
          children: [
            loading
                ? const Padding(
                    padding: EdgeInsets.symmetric(vertical: 6),
                    child: Skeleton(width: 28, height: 16),
                  )
                : Text(
                    value,
                    style: context.tt.titleLarge?.copyWith(
                      color: context.cs.primary,
                    ),
                  ),
            Text(label, style: context.tt.bodySmall),
          ],
        ),
      ),
    ),
  );
}

class _OrderShortcut extends StatelessWidget {
  final IconData icon;
  final String label;
  final int count;
  final VoidCallback onTap;
  const _OrderShortcut(this.icon, this.label, this.count, this.onTap);
  @override
  Widget build(BuildContext context) => Expanded(
    child: InkWell(
      borderRadius: BorderRadius.circular(4),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          children: [
            CountBadge(
              count: count,
              child: Icon(icon, color: context.cs.primary, size: 26),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Item {
  final IconData icon;
  final String title;
  final VoidCallback onTap;
  final String? trailing;
  const _Item(this.icon, this.title, this.onTap, {this.trailing});
}

class _Group extends StatelessWidget {
  final String title;
  final List<_Item> items;
  const _Group(this.title, this.items);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            title.toUpperCase(),
            style: context.tt.bodySmall?.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
            ),
          ),
        ),
        Card(
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (final (i, it) in items.indexed) ...[
                ListTile(
                  leading: Icon(it.icon),
                  title: Text(
                    it.title,
                    style: const TextStyle(fontWeight: FontWeight.w500),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (it.trailing != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.sale,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            it.trailing!,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      const Icon(Icons.chevron_right),
                    ],
                  ),
                  onTap: it.onTap,
                ),
                if (i < items.length - 1) const Divider(indent: 56),
              ],
            ],
          ),
        ),
      ],
    ),
  );
}
