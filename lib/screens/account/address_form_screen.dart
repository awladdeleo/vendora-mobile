import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/utils.dart';
import '../../data/models.dart';
import '../../state/account_provider.dart';
import '../../state/auth_provider.dart';
import '../../widgets/common.dart';
import '../../widgets/app_header.dart';

/// Add or edit an address. Pops with the saved [Address].
class AddressFormScreen extends StatefulWidget {
  final Address? address;
  const AddressFormScreen({super.key, this.address});
  @override
  State<AddressFormScreen> createState() => _AddressFormScreenState();
}

class _AddressFormScreenState extends State<AddressFormScreen> {
  final _form = GlobalKey<FormState>();
  late final a = widget.address;
  late final _name = TextEditingController(
    text: a?.name ?? context.read<AuthProvider>().user?.name ?? '',
  );
  late final _phone = TextEditingController(
    text: a?.phone ?? context.read<AuthProvider>().user?.phone ?? '',
  );
  late final _line1 = TextEditingController(text: a?.line1 ?? '');
  late final _area = TextEditingController(text: a?.area ?? '');
  late final _city = TextEditingController(text: a?.city ?? 'Dhaka');
  late final _zip = TextEditingController(text: a?.zip ?? '');
  late String _country = a?.country ?? 'Bangladesh';
  late String _label = a?.label ?? 'Home';
  late bool _default = a?.isDefault ?? false;

  @override
  void dispose() {
    for (final c in [_name, _phone, _line1, _area, _city, _zip]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final saved = await context.read<AccountProvider>().saveAddress(
      Address(
        id: a?.id ?? '',
        label: _label,
        name: _name.text.trim(),
        phone: _phone.text.trim(),
        line1: _line1.text.trim(),
        area: _area.text.trim(),
        city: _city.text.trim(),
        zip: _zip.text.trim(),
        country: _country,
        isDefault: _default,
      ),
    );
    if (!mounted) return;
    context.snack(a == null ? 'Address added' : 'Address updated');
    context.pop(saved);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppHeader(title: Text(a == null ? 'New address' : 'Edit address')),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text('Label', style: context.tt.titleSmall),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final l in ['Home', 'Office', 'Other'])
                    ChoiceChip(
                      avatar: Icon(
                        l == 'Home'
                            ? Icons.home_outlined
                            : (l == 'Office'
                                  ? Icons.business_outlined
                                  : Icons.place_outlined),
                        size: 18,
                      ),
                      label: Text(l),
                      selected: _label == l,
                      onSelected: (_) => setState(() => _label = l),
                    ),
                ],
              ),
              const SizedBox(height: 18),
              TextFormField(
                controller: _name,
                decoration: const InputDecoration(labelText: 'Recipient name'),
                validator: (v) => validateRequired(v, 'Name'),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Phone'),
                validator: validatePhone,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _line1,
                decoration: const InputDecoration(
                  labelText: 'House, road, block',
                ),
                validator: (v) => validateRequired(v, 'Address'),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _area,
                decoration: const InputDecoration(labelText: 'Area / Thana'),
                validator: (v) => validateRequired(v, 'Area'),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _city,
                      decoration: const InputDecoration(labelText: 'City'),
                      validator: (v) => validateRequired(v, 'City'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _zip,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Postcode'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: _country,
                decoration: const InputDecoration(labelText: 'Country'),
                items: [
                  for (final c in [
                    'Bangladesh',
                    'India',
                    'Pakistan',
                    'Nepal',
                    'United States',
                    'United Kingdom',
                  ])
                    DropdownMenuItem(value: c, child: Text(c)),
                ],
                onChanged: (v) => setState(() => _country = v!),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Set as default address'),
                value: _default,
                onChanged: (v) => setState(() => _default = v),
              ),
              const SizedBox(height: 20),
              AsyncButton(label: 'Save address', onPressed: _save),
            ],
          ),
        ),
      ),
    ),
  );
}
