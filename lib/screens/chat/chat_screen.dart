import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/config.dart';
import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../data/models.dart';
import '../../state/account_provider.dart';
import '../../state/catalog_provider.dart';
import '../../widgets/common.dart';
import '../product/product_detail_screen.dart';
import '../store/store_detail_screen.dart';
import '../../widgets/app_header.dart';

class ChatBubble extends StatelessWidget {
  final String text;
  final bool mine;
  final DateTime time;
  final String? author;
  const ChatBubble({
    super.key,
    required this.text,
    required this.mine,
    required this.time,
    this.author,
  });
  @override
  Widget build(BuildContext context) => Align(
    alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: context.width * 0.75 > 480 ? 480 : context.width * 0.75,
      ),
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
        decoration: BoxDecoration(
          color: mine ? context.cs.primary : context.cs.surface,
          border: mine ? null : Border.all(color: context.cs.outline),
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(4),
            topRight: const Radius.circular(4),
            bottomLeft: Radius.circular(4),
            bottomRight: Radius.circular(4),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (author != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text(
                  author!,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: context.cs.primary,
                  ),
                ),
              ),
            Text(
              text,
              style: TextStyle(
                color: mine ? Colors.white : context.cs.onSurface,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 2),
            Align(
              alignment: Alignment.bottomRight,
              child: Text(
                fmtTime(time),
                style: TextStyle(
                  fontSize: 10,
                  color: mine ? Colors.white70 : context.cs.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class ChatInput extends StatelessWidget {
  final TextEditingController controller;
  final VoidCallback onSend;
  final String hint;
  const ChatInput({
    super.key,
    required this.controller,
    required this.onSend,
    this.hint = 'Type a message…',
  });
  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Container(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
      decoration: BoxDecoration(
        color: context.cs.surface,
        border: Border(top: BorderSide(color: context.cs.outline)),
      ),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.add_photo_alternate_outlined),
            onPressed: () =>
                context.snack('Attachments will upload via the backend'),
          ),
          Expanded(
            child: TextField(
              controller: controller,
              minLines: 1,
              maxLines: 4,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => onSend(),
              decoration: InputDecoration(
                hintText: hint,
                isDense: true,
                filled: true,
                fillColor: context.cs.surfaceContainerHigh,
              ),
            ),
          ),
          const SizedBox(width: 6),
          IconButton.filled(
            onPressed: onSend,
            icon: const Icon(Icons.send_rounded),
          ),
        ],
      ),
    ),
  );
}

/// One-to-one chat with a store (multi-vendor).
class ChatScreen extends StatefulWidget {
  final Vendor vendor;
  final Product? product;
  const ChatScreen({super.key, required this.vendor, this.product});
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _ctrl = TextEditingController();
  late Product? _attached = widget.product;
  bool _loading = true; // the whole thread is loading

  @override
  void initState() {
    super.initState();
    final account = context.read<AccountProvider>();
    // load the whole thread (the list only has the last message); marks it read
    account
        .load()
        .then((_) => account.openConversation(widget.vendor.id))
        .catchError((_) => null)
        .whenComplete(() => mounted ? setState(() => _loading = false) : null);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _ctrl.text).trim();
    if (text.isEmpty) return;
    _ctrl.clear();
    final product = _attached;
    setState(() => _attached = null);
    // the chat API takes text: mention the product the customer asks about
    final body = product == null ? text : '$text\n\nAbout: ${product.name}';
    try {
      await context.read<AccountProvider>().sendMessage(widget.vendor.id, body);
    } catch (e) {
      _ctrl.text = text;
      if (mounted) context.snack(e.toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final account = context.watch<AccountProvider>();
    final cat = context.watch<CatalogProvider>().c;
    final v = widget.vendor;
    final convo = account.conversationWith(v.id);
    final msgs = convo?.messages ?? const <ChatMessage>[];

    return Scaffold(
      appBar: AppHeader(
        title: InkWell(
          onTap: () => context.push(StoreDetailScreen(vendor: v)),
          child: Row(
            children: [
              VendorLogo(v, size: 36),
              const SizedBox(width: 10),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      v.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'Replies appear here and in your notifications',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.tt.bodySmall?.copyWith(
                        fontSize: 11,
                        color: AppColors.store.onHeader.withValues(alpha: 0.9),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: _loading && msgs.length <= 1
                ? const SkeletonChat()
                : msgs.isEmpty
                ? EmptyState(
                    icon: Icons.chat_bubble_outline,
                    title: 'Say hello to ${v.name}',
                    message:
                        'Ask about stock, sizes, delivery times or bulk pricing.',
                  )
                : ListView.builder(
                    reverse: true,
                    padding: const EdgeInsets.all(16),
                    itemCount: msgs.length,
                    itemBuilder: (_, i) {
                      final m = msgs[msgs.length - 1 - i];
                      final p = m.productId == null
                          ? null
                          : cat.product(m.productId!);
                      // the chip appears once the product has been fetched
                      if (p == null && m.productId != null) {
                        final catalog = context.read<CatalogProvider>();
                        WidgetsBinding.instance.addPostFrameCallback(
                          (_) => catalog.ensure([m.productId!]),
                        );
                      }
                      return Column(
                        crossAxisAlignment: m.fromMe
                            ? CrossAxisAlignment.end
                            : CrossAxisAlignment.start,
                        children: [
                          if (p != null) _ProductChip(p),
                          ChatBubble(
                            text: m.text,
                            mine: m.fromMe,
                            time: m.date,
                          ),
                        ],
                      );
                    },
                  ),
          ),
          if (_attached != null)
            Container(
              margin: const EdgeInsets.fromLTRB(12, 0, 12, 6),
              child: Row(
                children: [
                  Expanded(child: _ProductChip(_attached!)),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(() => _attached = null),
                  ),
                ],
              ),
            ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                for (final q in [
                  'Is this in stock?',
                  'When will it ship?',
                  'Any discount for 2+ items?',
                  'Is there a warranty?',
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ActionChip(
                      label: Text(q),
                      onPressed: () => _send(q),
                    ),
                  ),
              ],
            ),
          ),
          ChatInput(controller: _ctrl, onSend: _send),
        ],
      ),
    );
  }
}

class _ProductChip extends StatelessWidget {
  final Product p;
  const _ProductChip(this.p);
  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 320),
    child: AppCard(
      padding: const EdgeInsets.all(8),
      onTap: () => context.push(ProductDetailScreen(product: p)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppImage(
            p.thumbnail,
            width: 44 * ImageShapes.product,
            height: 44,
            radius: 8,
            fit: BoxFit.cover,
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  p.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                Text(
                  context.money(p.salePrice),
                  style: TextStyle(
                    color: context.cs.primary,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
