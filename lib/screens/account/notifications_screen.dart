import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../data/models.dart';
import '../../state/account_provider.dart';
import '../../widgets/common.dart';
import '../chat/conversations_screen.dart';
import '../flash/flash_sale_screen.dart';
import '../orders/orders_screen.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  (IconData, Color) _style(NotificationType t) => switch (t) {
        NotificationType.order => (Icons.local_shipping_outlined, AppColors.info),
        NotificationType.promo => (Icons.local_offer_outlined, AppColors.accent),
        NotificationType.message => (Icons.chat_bubble_outline, AppColors.success),
        NotificationType.system => (Icons.campaign_outlined, AppColors.primary),
      };

  @override
  Widget build(BuildContext context) {
    final account = context.watch<AccountProvider>();
    final list = account.notifications;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          if (account.unreadNotifications > 0) TextButton(onPressed: account.markAllRead, child: const Text('Mark all read')),
        ],
      ),
      body: list.isEmpty
          ? const EmptyState(icon: Icons.notifications_off_outlined, title: 'All caught up', message: 'You have no notifications right now.')
          : ListView.builder(
              itemCount: list.length,
              itemBuilder: (_, i) {
                final n = list[i];
                final (icon, color) = _style(n.type);
                return Dismissible(
                  key: ValueKey(n.id),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    color: AppColors.danger,
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 24),
                    child: const Icon(Icons.delete_outline, color: Colors.white),
                  ),
                  onDismissed: (_) => account.deleteNotification(n),
                  child: Material(
                    color: n.read ? Colors.transparent : context.cs.primary.withValues(alpha: 0.05),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                      leading: CircleAvatar(backgroundColor: color.withValues(alpha: 0.12), child: Icon(icon, color: color)),
                      title: Text(n.title, style: TextStyle(fontWeight: n.read ? FontWeight.w500 : FontWeight.w800)),
                      subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const SizedBox(height: 2),
                        Text(n.body),
                        const SizedBox(height: 4),
                        Text(timeAgo(n.date), style: context.tt.bodySmall?.copyWith(fontSize: 11)),
                      ]),
                      trailing: n.read ? null : const CircleAvatar(radius: 4, backgroundColor: AppColors.accent),
                      onTap: () {
                        account.markRead(n);
                        switch (n.type) {
                          case NotificationType.order:
                            context.push(const OrdersScreen());
                          case NotificationType.promo:
                            context.push(const FlashSalesScreen());
                          case NotificationType.message:
                            context.push(const ConversationsScreen());
                          case NotificationType.system:
                            break;
                        }
                      },
                    ),
                  ),
                );
              },
            ),
    );
  }
}
