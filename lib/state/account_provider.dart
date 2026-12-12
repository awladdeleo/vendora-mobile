import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/models.dart';
import '../data/repository.dart';

/// Addresses, notifications, support tickets, chats and followed stores.
class AccountProvider extends ChangeNotifier {
  final ShopRepository _repo;
  final SharedPreferences _prefs;
  AccountProvider(this._repo, this._prefs)
      : followed = (_prefs.getStringList('followed') ?? []).map(int.parse).toSet();

  List<Address> addresses = [];
  List<AppNotification> notifications = [];
  List<SupportTicket> tickets = [];
  List<Conversation> conversations = [];
  final Set<int> followed;
  bool loaded = false;

  int get unreadNotifications => notifications.where((n) => !n.read).length;
  int get unreadMessages => conversations.fold(0, (s, c) => s + c.unread);
  Address? get defaultAddress => addresses.where((a) => a.isDefault).firstOrNull ?? addresses.firstOrNull;

  Future<void> load({bool force = false}) async {
    if (loaded && !force) return;
    try {
      final r = await Future.wait([_repo.addresses(), _repo.notifications(), _repo.tickets(), _repo.conversations()]);
      addresses = r[0] as List<Address>;
      notifications = r[1] as List<AppNotification>;
      tickets = r[2] as List<SupportTicket>;
      conversations = r[3] as List<Conversation>;
      loaded = true;
    } on ApiException {
      // shown as empty lists; pull to refresh tries again
    }
    notifyListeners();
  }

  void reset() {
    addresses = [];
    notifications = [];
    tickets = [];
    conversations = [];
    loaded = false;
    notifyListeners();
  }

  Future<void> refreshNotifications() async {
    try {
      notifications = await _repo.notifications();
      notifyListeners();
    } on ApiException {
      // keep what we have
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
    n.read = true;
    notifyListeners();
    unawaited(_repo.markNotificationRead(n.id).catchError((_) {}));
  }

  void markAllRead() {
    for (final n in notifications) {
      n.read = true;
    }
    notifyListeners();
    unawaited(_repo.markAllNotificationsRead().catchError((_) {}));
  }

  void deleteNotification(AppNotification n) {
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
