import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/utils.dart';
import '../../data/models.dart';
import '../../state/account_provider.dart';
import '../../widgets/common.dart';
import '../chat/chat_screen.dart';
import 'tickets_screen.dart';
import '../../widgets/app_header.dart';

class TicketDetailScreen extends StatefulWidget {
  final SupportTicket ticket;
  const TicketDetailScreen({super.key, required this.ticket});
  @override
  State<TicketDetailScreen> createState() => _TicketDetailScreenState();
}

class _TicketDetailScreenState extends State<TicketDetailScreen> {
  final _ctrl = TextEditingController();
  bool _loading = true; // the whole thread is loading

  @override
  void initState() {
    super.initState();
    // the list only carries the last message: load the whole thread
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context
          .read<AccountProvider>()
          .openTicket(widget.ticket)
          .catchError((_) => widget.ticket)
          .whenComplete(
            () => mounted ? setState(() => _loading = false) : null,
          );
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty) return;
    _ctrl.clear();
    final account = context.read<AccountProvider>();
    try {
      await account.replyTicket(
        account.ticketById(widget.ticket.id, widget.ticket),
        text,
      );
    } catch (e) {
      _ctrl.text = text;
      if (mounted) context.snack(e.toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final account = context.watch<AccountProvider>();
    final t = account.ticketById(widget.ticket.id, widget.ticket);
    final (label, color) = ticketStyle(t.status);
    final closed = t.status == TicketStatus.closed;
    return Scaffold(
      appBar: AppHeader(
        title: Text(t.number.isEmpty ? 'Ticket' : t.number),
        actions: [
          TextButton(
            onPressed: () async {
              await account.setTicketStatus(
                t,
                closed ? TicketStatus.open : TicketStatus.closed,
              );
              if (context.mounted) {
                context.snack(closed ? 'Ticket reopened' : 'Ticket closed');
              }
            },
            child: Text(closed ? 'Reopen' : 'Close ticket'),
          ),
        ],
      ),
      body: PullRefresh(
        onRefresh: () async {
          await context
              .read<AccountProvider>()
              .openTicket(widget.ticket)
              .catchError((_) => widget.ticket);
        },
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              color: context.cs.surface,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t.subject,
                    style: context.tt.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      StatusChip(label, color),
                      StatusChip(t.category, context.cs.primary),
                      StatusChip(
                        '${t.priority} priority',
                        context.cs.onSurfaceVariant,
                      ),
                      if (t.orderCode != null)
                        StatusChip(
                          t.orderCode!,
                          context.cs.onSurfaceVariant,
                          icon: Icons.receipt_long_outlined,
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Opened ${fmtDateTime(t.createdAt)}',
                    style: context.tt.bodySmall,
                  ),
                ],
              ),
            ),
            const Divider(),
            Expanded(
              child: _loading && t.messages.length <= 1
                  ? const SkeletonChat()
                  : ListView.builder(
                      reverse: true,
                      padding: const EdgeInsets.all(16),
                      itemCount: t.messages.length,
                      itemBuilder: (_, i) {
                        final m = t.messages[t.messages.length - 1 - i];
                        return ChatBubble(
                          text: m.text,
                          mine: !m.fromStaff,
                          time: m.date,
                          author: m.fromStaff ? m.author : null,
                        );
                      },
                    ),
            ),
            if (closed)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                color: context.cs.surfaceContainerHigh,
                child: const SafeArea(
                  top: false,
                  child: Text(
                    'This ticket is closed. Reopen it to send a new message.',
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            else
              ChatInput(
                controller: _ctrl,
                onSend: _send,
                hint: 'Write a reply…',
              ),
          ],
        ),
      ),
    );
  }
}
