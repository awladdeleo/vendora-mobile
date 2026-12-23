import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vendora/core/theme.dart';
import 'package:vendora/data/models.dart';
import 'package:vendora/data/repository.dart';
import 'package:vendora/screens/account/notifications_screen.dart';
import 'package:vendora/state/account_provider.dart';
import 'package:vendora/state/auth_provider.dart';
import 'package:vendora/state/cart_provider.dart';
import 'package:vendora/state/catalog_provider.dart';
import 'package:vendora/state/settings_provider.dart';

import 'fake_api.dart';

/// 25 of them, newest first; every fifth is a message, the first twelve are unread.
List<Map<String, dynamic>> _many() => [
  for (var i = 0; i < 25; i++)
    {
      'id': 'n$i',
      'type': i % 5 == 4 ? 'message.received' : 'order.shipped',
      'title': 'Note $i',
      'body': '',
      'url': null,
      'read': i >= 12,
      'created_at': DateTime(2026, 12, 16, 12).subtract(Duration(hours: i)).toIso8601String(),
    },
];

void main() {
  late FakeApi fake;
  late AccountProvider account;

  Future<void> start() async {
    SharedPreferences.setMockInitialValues({});
    fake = await FakeApi.create();
    fake.notifications = _many();
    account = AccountProvider(fake.repo, await SharedPreferences.getInstance());
    await account.load();
  }

  List<String> ids(NotificationTab tab) => [for (final n in account.notificationsIn(tab)) n.id];
  List<String> expected(int count, [bool Function(int)? where]) =>
      [for (var i = 0; i < 25; i++) if (where == null || where(i)) 'n$i'].take(count).toList();

  test('ten at a time, and the badge counts them all', () async {
    await start();
    expect(ids(NotificationTab.all), expected(10));
    expect(account.unreadNotifications, 12);
    await account.loadMoreNotifications(NotificationTab.all);
    expect(ids(NotificationTab.all), expected(20));
    await account.loadMoreNotifications(NotificationTab.all);
    expect(ids(NotificationTab.all), expected(25));
    expect(account.hasMoreNotifications(NotificationTab.all), isFalse);
  });

  test('a tab pages through its own, without holes in All', () async {
    await start();
    await account.loadMoreNotifications(NotificationTab.messages);
    expect(ids(NotificationTab.messages), expected(25, (i) => i % 5 == 4));
    expect(ids(NotificationTab.all), expected(10));
    await account.loadMoreNotifications(NotificationTab.all);
    expect(ids(NotificationTab.all), expected(20));
  });

  test('new and deleted ones between two pages lose nothing', () async {
    await start();
    final gone = account.notifications[3];
    fake.notifications!.removeWhere((n) => n['id'] == gone.id);
    account.deleteNotification(gone);
    expect(account.unreadNotifications, 11);
    await account.loadMoreNotifications(NotificationTab.all);
    await account.loadMoreNotifications(NotificationTab.all);
    expect(ids(NotificationTab.all), expected(25)..remove('n3'));

    fake.notifications!.insert(0, {..._many().first, 'id': 'new', 'created_at': DateTime(2026, 12, 16, 13).toIso8601String()});
    final added = await account.refreshNotifications();
    expect(added.single.id, 'new');
    expect(ids(NotificationTab.all), ['new', ...expected(25)..remove('n3')]);
  });

  test('reading all empties Unread', () async {
    await start();
    await account.loadMoreNotifications(NotificationTab.unread);
    expect(ids(NotificationTab.unread), expected(10));
    account.markRead(account.notifications.first);
    await account.loadMoreNotifications(NotificationTab.unread);
    account.markAllRead();
    expect(ids(NotificationTab.unread), isEmpty);
    expect(account.unreadNotifications, 0);
    expect(account.hasMoreNotifications(NotificationTab.unread), isFalse);
  });

  testWidgets('Load more at the end brings the next ten', (tester) async {
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.runAsync(start);
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(MultiProvider(
      providers: [
        Provider<ShopRepository>.value(value: fake.repo),
        ChangeNotifierProvider(create: (_) => SettingsProvider(prefs, fake.repo)),
        ChangeNotifierProvider(create: (_) => AuthProvider(fake.repo, prefs)),
        ChangeNotifierProvider(create: (_) => CatalogProvider(fake.repo)),
        ChangeNotifierProvider(create: (_) => CartProvider(fake.repo, prefs)),
        ChangeNotifierProvider.value(value: account),
      ],
      child: MaterialApp(theme: AppTheme.light(), home: const NotificationsScreen()),
    ));
    await tester.pump(const Duration(milliseconds: 100));
    final list = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).last;
    await tester.scrollUntilVisible(find.text('Load more'), 300, scrollable: list);
    await tester.drag(list, const Offset(0, -300));
    await tester.pump();
    await tester.tap(find.text('Load more'));
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 200)));
    await tester.pump(const Duration(milliseconds: 100));
    expect(account.notificationsIn(NotificationTab.all), hasLength(20));
    await tester.scrollUntilVisible(find.text('Note 15'), 200, scrollable: list);
  });
}
