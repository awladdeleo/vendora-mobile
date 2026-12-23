import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/models.dart';
import '../data/repository.dart';

/// How far one tab of the notifications has been read from the server.
class _Cursor {
  int seen = 0; // rows of this tab the server has given
  DateTime? oldest;
  bool more = true;
  bool loading = false;
}

/// Addresses, notifications, support tickets, chats and followed stores.
class AccountProvider extends ChangeNotifier {
  final ShopRepository _repo;
  final SharedPreferences _prefs;
  AccountProvider(this._repo, this._prefs)
      : followed = (_prefs.getStringList('followed') ?? []).map(int.parse).toSet();

  List<Address> addresses = [];

  /// What has been loaded so far, newest first, for every tab together.
  List<AppNotification> notifications = [];
  static const notificationsPerPage = 10;
  final Map<NotificationTab, _Cursor> _cursors = {};
  List<SupportTicket> tickets = [];
  List<Conversation> conversations = [];
  final Set<int> followed;
  bool loaded = false;
  bool loading = false;
  /// Bumped by every local change, so a slower fetch can't undo it.
  int _edits = 0;

  /// First load still running: screens show a skeleton.
  bool get waiting => loading && !loaded;

  /// Of all the customer's notifications, also those not loaded yet.
  int unreadNotifications = 0;
  int get unreadMessages => conversations.fold(0, (s, c) => s + c.unread);
  Address? get defaultAddress => addresses.where((a) => a.isDefault).firstOrNull ?? addresses.firstOrNull;

  Future<void> load({bool force = false}) async {
    if (loaded && !force) return;
    loading = true;
    Future.microtask(notifyListeners);
    try {
      final r = await Future.wait([_repo.addresses(), _repo.notifications(perPage: notificationsPerPage), _repo.tickets(), _repo.conversations()]);
      addresses = r[0] as List<Address>;
      _cursors.clear();
      notifications = [];
      _takeFirstPage(r[1] as NotificationPage);
      tickets = r[2] as List<SupportTicket>;
      conversations = r[3] as List<Conversation>;
      loaded = true;
    } on ApiException {
      // shown as empty lists; pull to refresh tries again
    }
    loading = false;
    notifyListeners();
  }

  void reset() {
    _edits++;
    addresses = [];
    notifications = [];
    unreadNotifications = 0;
    _cursors.clear();
    tickets = [];
    conversations = [];
    loaded = false;
    notifyListeners();
  }

  /// Asks the server again; returns the unread ones that were not here before.
  Future<List<AppNotification>> refreshNotifications() async {
    final edits = _edits;
    try {
      final page = await _repo.notifications(perPage: notificationsPerPage);
      // signed out, or read/deleted something while this was on the way
      if (edits != _edits) return const [];
      final known = {for (final n in notifications) n.id};
      final added = loaded ? page.items.where((n) => !n.read && !known.contains(n.id)).toList() : <AppNotification>[];
      _takeFirstPage(page);
      notifyListeners();
      return added;
    } on ApiException {
      return const []; // keep what we have
    }
  }

  /// Puts the newest page on top of what is loaded.
  void _takeFirstPage(NotificationPage page) {
    unreadNotifications = page.unread;
    final fresh = {for (final n in page.items) n.id};
    final from = page.items.lastOrNull?.date;
    // newer than this page's last one but not on it: deleted elsewhere
    final older = !page.more
        ? <AppNotification>[]
        : notifications.where((n) => !fresh.contains(n.id) && !n.date.isAfter(from!)).toList();
    final all = _cursors[NotificationTab.all];
    final joined = all != null && notifications.any((n) => fresh.contains(n.id));
    notifications = [...page.items, ...older];
    if (!joined || !page.more) {
      // the first load, or so many new ones that the loaded pages no longer follow on
      if (page.more) _cursors.updateAll((_, _) => _Cursor());
      _cursors[NotificationTab.all] = _Cursor()
        ..seen = page.items.length
        ..oldest = from
        ..more = page.more;
    }
  }

  /// The loaded notifications of a tab. One that another tab brought from
  /// further back stays out until this tab gets there.
  List<AppNotification> notificationsIn(NotificationTab tab) {
    final c = _cursors[tab];
    if (c == null) return const [];
    return notifications.where((n) => tab.matches(n) && (!c.more || c.oldest == null || !n.date.isBefore(c.oldest!))).toList();
  }

  bool hasMoreNotifications(NotificationTab tab) => _cursors[tab]?.more ?? true;
  bool loadingNotifications(NotificationTab tab) => _cursors[tab]?.loading ?? false;

  /// The next page of a tab. Returns what went wrong, or null.
  Future<String?> loadMoreNotifications(NotificationTab tab) async {
    final before = {for (final n in notificationsIn(tab)) n.id};
    final c = _cursors.putIfAbsent(tab, _Cursor.new);
    if (c.loading || !c.more) return null;
    c.loading = true;
    Future.microtask(notifyListeners);
    String? error;
    try {
      // A page may bring little that is new when others were added or deleted
      // meanwhile (or from a server that can't filter): then take the next one.
      for (var tries = 0; tries < 5 && c.more; tries++) {
        final page = await _repo.notifications(
          page: c.seen ~/ notificationsPerPage + 1,
          perPage: notificationsPerPage,
          tab: tab,
        );
        if (!identical(_cursors[tab], c)) return null; // signed out or reloaded
        final known = {for (final n in notifications) n.id};
        notifications = [...notifications, ...page.items.where((n) => !known.contains(n.id))]
          ..sort((a, b) => b.date.compareTo(a.date));
        c
          ..seen = (c.seen ~/ notificationsPerPage) * notificationsPerPage + page.items.length
          ..oldest = page.items.lastOrNull?.date ?? c.oldest
          ..more = page.more;
        if (notificationsIn(tab).where((n) => !before.contains(n.id)).length >= notificationsPerPage ~/ 2) break;
      }
    } on ApiException catch (e) {
      error = e.message;
    }
    c.loading = false;
    notifyListeners();
    return error;
  }

  /// One less on the server in these tabs, so the next page starts earlier.
  void _dropped(AppNotification n, Iterable<NotificationTab> tabs) {
    for (final tab in tabs) {
      final c = _cursors[tab];
      if (c != null && c.seen > 0) c.seen--;
    }
  }

  // Addresses
  Future<Address> saveAddress(Address a) async {
    final saved = await _repo.saveAddress(a);
    addresses = await _repo.addresses();
    notifyListeners();
    return saved;
  }

  Future<void> deleteAddress(String id) async {
    await _repo.deleteAddress(id);
    addresses = await _repo.addresses();
    notifyListeners();
  }

  Future<void> setDefault(String id) async {
    await _repo.setDefaultAddress(id);
    addresses = await _repo.addresses();
    notifyListeners();
  }

  // Notifications
  void markRead(AppNotification n) {
    if (n.read) return;
    _edits++;
    _dropped(n, const [NotificationTab.unread]);
    n.read = true;
    if (unreadNotifications > 0) unreadNotifications--;
    notifyListeners();
    unawaited(_repo.markNotificationRead(n.id).catchError((_) {}));
  }

  void markAllRead() {
    _edits++;
    for (final n in notifications) {
      n.read = true;
    }
    unreadNotifications = 0;
    _cursors[NotificationTab.unread] = _Cursor()..more = false;
    notifyListeners();
    unawaited(_repo.markAllNotificationsRead().catchError((_) {}));
  }

  void deleteNotification(AppNotification n) {
    _edits++;
    _dropped(n, NotificationTab.values.where((t) => t.matches(n)));
    if (!n.read && unreadNotifications > 0) unreadNotifications--;
    notifications.remove(n);
    notifyListeners();
    unawaited(_repo.deleteNotification(n.id).catchError((_) {}));
  }

  // Follow stores (kept on the device)
  bool isFollowing(int vendorId) => followed.contains(vendorId);
  bool toggleFollow(int vendorId) {
    final now = !followed.contains(vendorId);
    now ? followed.add(vendorId) : followed.remove(vendorId);
    _prefs.setStringList('followed', followed.map((e) => '$e').toList());
    notifyListeners();
    return now;
  }

  // Support tickets
  void _putTicket(SupportTicket t) {
    final i = tickets.indexWhere((x) => x.id == t.id);
    i >= 0 ? tickets[i] = t : tickets.insert(0, t);
    notifyListeners();
  }

  Future<SupportTicket> createTicket({required String subject, required String category, required String priority, String? orderCode, required String message}) async {
    final t = await _repo.createTicket(subject: subject, category: category, priority: priority, orderCode: orderCode, message: message);
    _putTicket(t);
    return t;
  }

  /// Loads the full thread.
  Future<SupportTicket> openTicket(SupportTicket t) async {
    final fresh = await _repo.ticket(t.id);
    _putTicket(fresh);
    return fresh;
  }

  Future<SupportTicket> replyTicket(SupportTicket t, String text) async {
    final fresh = await _repo.replyTicket(t, text);
    _putTicket(fresh);
    return fresh;
  }

  Future<SupportTicket> setTicketStatus(SupportTicket t, TicketStatus s) async {
    final fresh = await _repo.setTicketStatus(t, s);
    final full = fresh.messages.length >= t.messages.length ? fresh : (t..status = fresh.status);
    _putTicket(full);
    return full;
  }

  SupportTicket ticketById(String id, SupportTicket fallback) => tickets.where((t) => t.id == id).firstOrNull ?? fallback;

  // Chat
  Conversation? conversationWith(int vendorId) => conversations.where((c) => c.vendorId == vendorId).firstOrNull;

  /// Loads the full thread (and marks it read on the server).
  Future<Conversation?> openConversation(int vendorId) async {
    final c = conversationWith(vendorId);
    if (c == null) return null;
    final fresh = await _repo.conversation(c.id);
    fresh.unread = 0;
    final i = conversations.indexWhere((x) => x.id == c.id);
    if (i >= 0) conversations[i] = fresh;
    notifyListeners();
    return fresh;
  }

  Future<Conversation> sendMessage(int vendorId, String text) async {
    final existing = conversationWith(vendorId);
    final c = await _repo.sendMessage(vendorId, text, conversationKey: existing?.id);
    c.unread = 0;
    conversations
      ..removeWhere((x) => x.id == c.id)
      ..insert(0, c);
    notifyListeners();
    return c;
  }

  void markConversationRead(Conversation c) {
    if (c.unread == 0) return;
    c.unread = 0;
    notifyListeners();
  }
}
