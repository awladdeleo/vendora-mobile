import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../state/account_provider.dart';
import '../../state/catalog_provider.dart';
import '../../widgets/common.dart';
import 'chat_screen.dart';

class ConversationsScreen extends StatelessWidget {
  const ConversationsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final account = context.watch<AccountProvider>();
    final cat = context.read<CatalogProvider>().c;
    final list = account.conversations;
    return Scaffold(
      appBar: AppBar(title: const Text('Messages')),
      body: list.isEmpty
          ? const EmptyState(icon: Icons.forum_outlined, title: 'No conversations', message: 'Chat with a store from any product or store page.')
          : ListView.separated(
              itemCount: list.length,
              separatorBuilder: (_, _) => const Divider(indent: 76),
              itemBuilder: (_, i) {
                final c = list[i];
                final v = cat.vendor(c.vendorId)!;
                final last = c.last;
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  leading: VendorLogo(v, size: 46),
                  title: Text(v.name, style: TextStyle(fontWeight: c.unread > 0 ? FontWeight.w800 : FontWeight.w600)),
                  subtitle: Text(
                    last == null ? '' : '${last.fromMe ? 'You: ' : ''}${last.text}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                    if (last != null) Text(timeAgo(last.date), style: context.tt.bodySmall?.copyWith(fontSize: 11)),
                    const SizedBox(height: 4),
                    if (c.unread > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(2)),
                        child: Text('${c.unread}', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
                      ),
                  ]),
                  onTap: () => context.push(ChatScreen(vendor: v)),
                );
              },
            ),
    );
  }
}
