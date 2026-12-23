import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../data/models.dart';
import '../../state/account_provider.dart';
import '../../widgets/common.dart';
import 'open_notification.dart';
import '../../widgets/app_header.dart';

/// The one gap of this page: at the sides and between everything on it.
const _gap = 12.0;

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});
  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  NotificationTab _tab = NotificationTab.all;

  /// Asks for the next ten of the open tab.
  Future<void> _more() async {
    final error = await context.read<AccountProvider>().loadMoreNotifications(
      _tab,
    );
    if (error != null && mounted) context.snack(error, error: true);
  }

  void _pick(NotificationTab tab) {
    setState(() => _tab = tab);
    final account = context.read<AccountProvider>();
    if (account.notificationsIn(tab).isEmpty) _more();
  }

  /// "Today", "Yesterday" or the date.
  static String _day(DateTime d) {
    final now = DateTime.now();
    final days = DateTime(
      now.year,
      now.month,
      now.day,
    ).difference(DateTime(d.year, d.month, d.day)).inDays;
    if (days <= 0) return 'Today';
    if (days == 1) return 'Yesterday';
    return fmtDate(d);
  }

  /// The notifications with a day heading (a String) before each new day.
  List<Object> _entries(List<AppNotification> all) {
    final out = <Object>[];
    String? last;
    for (final n in all) {
      final day = _day(n.date);
      if (day != last) out.add(last = day);
      out.add(n);
    }
    return out;
  }

  void _open(AppNotification n, AccountProvider account) {
    account.markRead(n);
    openNotification(context, n);
  }

  @override
  Widget build(BuildContext context) {
    final account = context.watch<AccountProvider>();
    final unread = account.unreadNotifications;
    final entries = _entries(account.notificationsIn(_tab));
    final more = account.hasMoreNotifications(_tab);
    final busy = account.loadingNotifications(_tab);
    return Scaffold(
      appBar: AppHeader(
        title: HeaderTitle(
          'Notifications',
          count: unread > 0 ? '$unread new' : null,
        ),
        actions: [
          if (unread > 0)
            TextButton.icon(
              onPressed: account.markAllRead,
              icon: const Icon(Icons.done_all_rounded, size: 18),
              label: const Text('Read all'),
            ),
        ],
      ),
      body: account.waiting
          ? const SkeletonList(count: 8, avatar: true, leading: 44)
          : Column(
              children: [
                if (account.notifications.isNotEmpty)
                  _Filters(selected: _tab, unread: unread, onPick: _pick),
                Expanded(
                  child: entries.isEmpty && busy
                      ? const SkeletonList(count: 8, avatar: true, leading: 44)
                      : entries.isEmpty
                      ? RefreshIndicator(
                          onRefresh: account.refreshNotifications,
                          child: ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: [
                              SizedBox(
                                height: 360,
                                child: _tab == NotificationTab.all
                                    ? const EmptyState(
                                        icon: Icons.notifications_off_outlined,
                                        title: 'All caught up',
                                        message:
                                            'New orders, offers and messages show up here.',
                                      )
                                    : EmptyState(
                                        icon: Icons.filter_list_off_rounded,
                                        title: 'Nothing here',
                                        message:
                                            'No ${_tab.label.toLowerCase()} notifications right now.',
                                      ),
                              ),
                            ],
                          ),
                        )
                      : RefreshIndicator(
                          onRefresh: account.refreshNotifications,
                          child: ListView.builder(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: EdgeInsets.fromLTRB(
                              _gap,
                              _gap,
                              _gap,
                              MediaQuery.paddingOf(context).bottom,
                            ),
                            itemCount: entries.length + (more ? 1 : 0),
                            itemBuilder: (_, i) {
                              if (i >= entries.length) {
                                return _LoadMore(busy: busy, onTap: _more);
                              }
                              final e = entries[i];
                              if (e is String) return _DayLabel(e);
                              final n = e as AppNotification;
                              return _NotificationCard(
                                key: ValueKey(n.id),
                                n: n,
                                onTap: () => _open(n, account),
                                onDelete: () => account.deleteNotification(n),
                              );
                            },
                          ),
                        ),
                ),
              ],
            ),
    );
  }
}

class _Filters extends StatelessWidget {
  final NotificationTab selected;
  final int unread;
  final ValueChanged<NotificationTab> onPick;
  const _Filters({
    required this.selected,
    required this.unread,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
    height: _gap + 34,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(_gap, _gap, _gap, 0),
      itemCount: NotificationTab.values.length,
      separatorBuilder: (_, _) => const SizedBox(width: _gap),
      itemBuilder: (_, i) {
        final s = NotificationTab.values[i];
        final on = s == selected;
        return Material(
          color: on ? null : context.cs.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(4),
            side: BorderSide(
              color: on ? Colors.transparent : context.cs.outline,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => onPick(s),
            child: Ink(
              decoration: BoxDecoration(
                gradient: on ? AppColors.headerGradient : null,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Center(
                child: Text(
                  s == NotificationTab.unread && unread > 0
                      ? '${s.label} · $unread'
                      : s.label,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: on ? AppColors.store.onHeader : context.cs.onSurface,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}

/// Ends what is loaded so far: a line across with the button on it.
class _LoadMore extends StatelessWidget {
  final bool busy;
  final VoidCallback onTap;
  const _LoadMore({required this.busy, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final line = Expanded(
      child: Container(height: 1, color: context.cs.outline),
    );
    final ink = AppColors.store.onHeader;
    return Padding(
      padding: const EdgeInsets.only(bottom: _gap),
      child: Row(
        children: [
          line,
          const SizedBox(width: _gap),
          Material(
            borderRadius: BorderRadius.circular(4),
            clipBehavior: Clip.antiAlias,
            child: Ink(
              decoration: BoxDecoration(gradient: AppColors.headerGradient),
              child: InkWell(
                onTap: busy ? null : onTap,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 11, 14, 11),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Load more',
                        style: TextStyle(
                          color: ink,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox.square(
                        dimension: 20,
                        child: Center(
                          child: IconTheme(
                            data: IconThemeData(color: ink, size: 20),
                            child: busy
                                ? const ButtonSpinner()
                                : const Icon(Icons.keyboard_arrow_down_rounded),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: _gap),
          line,
        ],
      ),
    );
  }
}

class _DayLabel extends StatelessWidget {
  final String text;
  const _DayLabel(this.text);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: _gap),
    child: Text(
      text.toUpperCase(),
      style: context.tt.bodySmall?.copyWith(
        fontSize: 11.5,
        height: 1, // no hidden space around the letters
        fontWeight: FontWeight.w800,
        letterSpacing: 0.8,
      ),
    ),
  );
}

class _NotificationCard extends StatelessWidget {
  final AppNotification n;
  final VoidCallback onTap;
  final VoidCallback onDelete;
  const _NotificationCard({
    super.key,
    required this.n,
    required this.onTap,
    required this.onDelete,
  });

  /// The icon tells the kinds apart; the colour is always the store's own.
  (IconData, String) get _style => switch (n.type) {
    NotificationType.order => (Icons.local_shipping_outlined, 'Order'),
    NotificationType.promo => (Icons.local_offer_outlined, 'Offer'),
    NotificationType.message => (Icons.chat_bubble_outline_rounded, 'Message'),
    NotificationType.system => (Icons.campaign_outlined, 'Update'),
  };

  @override
  Widget build(BuildContext context) {
    final (icon, kind) = _style;
    final color = context.cs.primary;
    return Padding(
      padding: const EdgeInsets.only(bottom: _gap),
      child: Dismissible(
        key: ValueKey('d${n.id}'),
        direction: DismissDirection.endToStart,
        onDismissed: (_) => onDelete(),
        background: Container(
          decoration: BoxDecoration(
            color: AppColors.danger,
            borderRadius: BorderRadius.circular(4),
          ),
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 22),
          child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
        ),
        child: Material(
          color: n.read
              ? context.cs.surface
              : Color.alphaBlend(
                  color.withValues(alpha: 0.06),
                  context.cs.surface,
                ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(4),
            side: BorderSide(
              color: n.read
                  ? context.cs.outline
                  : color.withValues(alpha: 0.35),
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // the unread bar down the side
                  Container(
                    width: 3,
                    color: n.read ? Colors.transparent : color,
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(_gap),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: n.read
                                  ? color.withValues(alpha: 0.1)
                                  : null,
                              gradient: n.read
                                  ? null
                                  : AppColors.headerGradient,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Icon(
                              icon,
                              color: n.read ? color : AppColors.store.onHeader,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: _gap),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      kind.toUpperCase(),
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.6,
                                        color: color,
                                      ),
                                    ),
                                    const Spacer(),
                                    Text(
                                      timeAgo(n.date),
                                      style: context.tt.bodySmall?.copyWith(
                                        fontSize: 11,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  n.title,
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: n.read
                                        ? FontWeight.w600
                                        : FontWeight.w800,
                                    height: 1.25,
                                  ),
                                ),
                                if (n.body.isNotEmpty) ...[
                                  const SizedBox(height: 3),
                                  Text(
                                    n.body,
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                    style: context.tt.bodySmall?.copyWith(
                                      fontSize: 12.5,
                                      height: 1.35,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
