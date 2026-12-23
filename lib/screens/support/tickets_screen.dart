import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../widgets/paged.dart';
import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../data/models.dart';
import '../../state/account_provider.dart';
import '../../widgets/common.dart';
import 'ticket_create_screen.dart';
import 'ticket_detail_screen.dart';
import '../../widgets/app_header.dart';

(String, Color) ticketStyle(TicketStatus s) => switch (s) {
  TicketStatus.open => ('Open', AppColors.warning),
  TicketStatus.answered => ('Answered', AppColors.info),
  TicketStatus.closed => ('Closed', AppColors.lightMuted),
};

class TicketsScreen extends StatelessWidget {
  const TicketsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final account = context.watch<AccountProvider>();
    final tickets = account.tickets;
    return Scaffold(
      appBar: AppHeader(title: const Text('Support tickets')),
      floatingActionButton: FilledButton.icon(
        style: FilledButton.styleFrom(
          elevation: 4,
          padding: const EdgeInsets.symmetric(horizontal: 18),
        ),
        onPressed: () => context.push(const TicketCreateScreen()),
        icon: const Icon(Icons.add_comment_outlined),
        label: const Text('New ticket'),
      ),
      body: PullRefresh(
        onRefresh: () => context.read<AccountProvider>().load(force: true),
        child: account.waiting
            ? const SkeletonList(count: 4, leading: 0)
            : tickets.isEmpty
            ? const EmptyState(
                icon: Icons.support_agent,
                title: 'No tickets yet',
                message:
                    'Need help with an order or payment? Open a ticket and our team will reply.',
              )
            : Paged(
                total: tickets.length,
                size: 10,
                builder: (context, shown) => ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                  itemCount: shown + (shown < tickets.length ? 1 : 0),
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (_, i) {
                    if (i >= shown) return const PageLoader();
                    final t = tickets[i];
                    final (label, color) = ticketStyle(t.status);
                    return AppCard(
                      onTap: () => context.push(TicketDetailScreen(ticket: t)),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  t.number.isEmpty ? t.id : t.number,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: context.tt.bodySmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: StatusChip(
                                  t.category,
                                  context.cs.primary,
                                ),
                              ),
                              const Spacer(),
                              StatusChip(label, color),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            t.subject,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            t.messages.last.text,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: context.tt.bodySmall,
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Icon(
                                Icons.flag_outlined,
                                size: 14,
                                color: t.priority == 'High'
                                    ? AppColors.danger
                                    : context.cs.onSurfaceVariant,
                              ),
                              Expanded(
                                child: Text(
                                  ' ${t.priority} priority',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: context.tt.bodySmall,
                                ),
                              ),
                              Text(
                                timeAgo(t.messages.last.date),
                                style: context.tt.bodySmall,
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
      ),
    );
  }
}
