import 'package:flutter/material.dart';

import '../../core/utils.dart';
import '../../data/models.dart';
import '../chat/conversations_screen.dart';
import '../flash/flash_sale_screen.dart';
import '../orders/order_detail_screen.dart';
import '../orders/orders_screen.dart';
import '../orders/refund_detail_screen.dart';

/// The page a notification is about, from the list, the pop-up or a push;
/// null when it only informs.
Widget? notificationPage(AppNotification n) {
  final code = n.orderCode;
  if (code != null) return OrderDetailScreen.byCode(code);
  if (n.event.startsWith('refund.')) {
    final id = n.refundId;
    return id.isEmpty
        ? RefundDetailScreen.about('${n.title}\n${n.body}')
        : RefundDetailScreen.byId(id);
  }
  return switch (n.type) {
    NotificationType.order => const OrdersScreen(),
    NotificationType.promo => const FlashSalesScreen(),
    NotificationType.message => const ConversationsScreen(),
    NotificationType.system => null,
  };
}

void openNotification(BuildContext context, AppNotification n) {
  final page = notificationPage(n);
  if (page != null) context.push(page);
}
