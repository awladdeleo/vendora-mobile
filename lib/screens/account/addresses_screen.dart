import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/utils.dart';
import '../../state/account_provider.dart';
import '../../widgets/common.dart';
import 'address_form_screen.dart';
import '../../widgets/app_header.dart';

class AddressesScreen extends StatelessWidget {
  const AddressesScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final account = context.watch<AccountProvider>();
    final list = account.addresses;
    return Scaffold(
      appBar: AppHeader(title: const Text('Address book')),
      floatingActionButton: FilledButton.icon(
        style: FilledButton.styleFrom(
          elevation: 4,
          padding: const EdgeInsets.symmetric(horizontal: 18),
        ),
        onPressed: () => context.push(const AddressFormScreen()),
        icon: const Icon(Icons.add_location_alt_outlined),
        label: const Text('Add address'),
      ),
      body: PullRefresh(
        onRefresh: () => context.read<AccountProvider>().load(force: true),
        child: account.waiting
            ? const SkeletonList(count: 3, leading: 0)
            : list.isEmpty
            ? const EmptyState(
                icon: Icons.location_off_outlined,
                title: 'No saved addresses',
                message: 'Add an address for faster checkout.',
              )
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                itemCount: list.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (_, i) {
                  final a = list[i];
                  return AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              a.label == 'Office'
                                  ? Icons.business_outlined
                                  : (a.label == 'Home'
                                        ? Icons.home_outlined
                                        : Icons.place_outlined),
                              color: context.cs.primary,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              a.label,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(width: 8),
                            if (a.isDefault)
                              StatusChip('Default', context.cs.primary),
                            const Spacer(),
                            PopupMenuButton<String>(
                              onSelected: (v) async {
                                switch (v) {
                                  case 'edit':
                                    context.push(AddressFormScreen(address: a));
                                  case 'default':
                                    await account.setDefault(a.id);
                                    if (context.mounted) {
                                      context.snack('Default address updated');
                                    }
                                  case 'delete':
                                    if (await confirmDialog(
                                      context,
                                      title: 'Delete address?',
                                      message: a.full,
                                      confirm: 'Delete',
                                      destructive: true,
                                    )) {
                                      await account.deleteAddress(a.id);
                                      if (context.mounted) {
                                        context.snack('Address deleted');
                                      }
                                    }
                                }
                              },
                              itemBuilder: (_) => [
                                const PopupMenuItem(
                                  value: 'edit',
                                  child: Text('Edit'),
                                ),
                                if (!a.isDefault)
                                  const PopupMenuItem(
                                    value: 'default',
                                    child: Text('Set as default'),
                                  ),
                                const PopupMenuItem(
                                  value: 'delete',
                                  child: Text('Delete'),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          a.contact,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          a.full,
                          style: context.tt.bodySmall?.copyWith(fontSize: 13),
                        ),
                      ],
                    ),
                  );
                },
              ),
      ),
    );
  }
}
