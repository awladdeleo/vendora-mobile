import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../data/models.dart';
import '../../state/auth_provider.dart';
import '../../state/order_provider.dart';
import '../../widgets/common.dart';

class WriteReviewScreen extends StatefulWidget {
  final Order order;
  final OrderItem item;
  const WriteReviewScreen({super.key, required this.order, required this.item});
  @override
  State<WriteReviewScreen> createState() => _WriteReviewScreenState();
}

class _WriteReviewScreenState extends State<WriteReviewScreen> {
  double _rating = 5;
  final _ctrl = TextEditingController();
  int _photos = 0;
  bool _anonymous = false;
  static const _labels = ['Terrible', 'Bad', 'Okay', 'Good', 'Excellent'];
  static const _quick = ['Great quality', 'Fast delivery', 'Value for money', 'As described', 'Well packed'];

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_ctrl.text.trim().length < 5) return context.snack('Please write a few words about the product', error: true);
    final name = _anonymous ? 'Anonymous' : (context.read<AuthProvider>().user?.name ?? 'Customer');
    await context.read<OrderProvider>().review(widget.order, widget.item, _rating, _ctrl.text.trim(), _photos, name);
    if (!mounted) return;
    context.snack('Thanks! Your review has been posted.');
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final it = widget.item;
    return Scaffold(
      appBar: AppBar(title: const Text('Write a review')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Card(
          child: ListTile(
            leading: AppImage(it.image, width: 52, height: 52, radius: 10, fit: BoxFit.contain),
            title: Text(it.name, maxLines: 2, overflow: TextOverflow.ellipsis),
          ),
        ),
        const SizedBox(height: 24),
        Center(child: Text('How would you rate it?', style: context.tt.titleMedium)),
        const SizedBox(height: 10),
        Wrap(alignment: WrapAlignment.center, children: [
          for (var i = 1; i <= 5; i++)
            IconButton(
              iconSize: 42,
              onPressed: () => setState(() => _rating = i.toDouble()),
              icon: Icon(i <= _rating ? Icons.star_rounded : Icons.star_outline_rounded, color: AppColors.star),
            ),
        ]),
        Center(child: Text(_labels[_rating.round() - 1], style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.star))),
        const SizedBox(height: 20),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final q in _quick)
            ActionChip(
              label: Text(q),
              onPressed: () {
                final t = _ctrl.text.trim();
                _ctrl.text = t.isEmpty ? q : '$t. $q';
              },
            ),
        ]),
        const SizedBox(height: 14),
        TextField(
          controller: _ctrl,
          maxLines: 5,
          maxLength: 500,
          decoration: const InputDecoration(hintText: 'Share your experience with this product…'),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 42)),
            onPressed: _photos < 5 ? () => setState(() => _photos++) : null,
            icon: const Icon(Icons.add_a_photo_outlined, size: 18),
            label: Text(_photos == 0 ? 'Add photos' : '$_photos photo(s)'),
          ),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Post anonymously'),
          value: _anonymous,
          onChanged: (v) => setState(() => _anonymous = v),
        ),
        const SizedBox(height: 20),
        AsyncButton(label: 'Submit review', onPressed: _submit),
      ]),
    );
  }
}
