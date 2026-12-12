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
    addresses = await _repo.addresses();
    notifications = await _repo.notifications();
    tickets = await _repo.tickets();
    conversations = await _repo.conversations();
    loaded = true;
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

  /// Re-reads lists the repository may have changed (e.g. after placing an order).
  Future<void> refreshNotifications() async {
    notifications = await _repo.notifications();
    notifyListeners();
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
    n.read = true;
    notifyListeners();
  }

  void markAllRead() {
    for (final n in notifications) {
      n.read = true;
    }
    notifyListeners();
  }

  void deleteNotification(AppNotification n) {
    notifications.remove(n);
    notifyListeners();
  }

  // Follow stores
  bool isFollowing(int vendorId) => followed.contains(vendorId);
  bool toggleFollow(int vendorId) {
    final now = !followed.contains(vendorId);
    now ? followed.add(vendorId) : followed.remove(vendorId);
    _prefs.setStringList('followed', followed.map((e) => '$e').toList());
    notifyListeners();
    return now;
  }

  // Support tickets
  Future<SupportTicket> createTicket({required String subject, required String category, required String priority, String? orderCode, required String message, required String author}) async {
    final t = await _repo.createTicket(subject: subject, category: category, priority: priority, orderCode: orderCode, message: message, author: author);
    notifyListeners();
    _awaitStaff(t);
    return t;
  }

  Future<void> replyTicket(SupportTicket t, String text, String author) async {
    await _repo.replyTicket(t, text, author);
    notifyListeners();
    _awaitStaff(t);
  }

  Future<void> _awaitStaff(SupportTicket t) async {
    final m = await _repo.awaitStaffReply(t);
    if (m != null) notifyListeners();
  }

  Future<void> setTicketStatus(SupportTicket t, TicketStatus s) async {
    await _repo.setTicketStatus(t, s);
    notifyListeners();
  }

  // Chat
  Conversation? conversationWith(int vendorId) => conversations.where((c) => c.vendorId == vendorId).firstOrNull;

  Future<Conversation> sendMessage(int vendorId, String text, {int? productId}) async {
    final c = await _repo.sendMessage(vendorId, text, productId: productId);
    if (!conversations.contains(c)) conversations = await _repo.conversations();
    notifyListeners();
    _awaitVendor(c);
    return c;
  }

  bool vendorTyping(int vendorId) => _typing.contains(vendorId);
  final Set<int> _typing = {};

  Future<void> _awaitVendor(Conversation c) async {
    _typing.add(c.vendorId);
    notifyListeners();
    await _repo.awaitVendorReply(c);
    _typing.remove(c.vendorId);
    notifyListeners();
  }

  void markConversationRead(Conversation c) {
    if (c.unread == 0) return;
    c.unread = 0;
    notifyListeners();
  }
}
