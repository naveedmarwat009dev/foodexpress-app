import 'package:flutter/material.dart';

import '../../config/app_theme.dart';
import '../../models/food.dart';
import '../../services/api_service.dart';
import '../../utils/formatters.dart';
import '../../widgets/common.dart';

/// Create or edit a menu item. Pops `true` when something changed.
class FoodFormScreen extends StatefulWidget {
  final Food? food;
  const FoodFormScreen({super.key, this.food});
  @override
  State<FoodFormScreen> createState() => _FoodFormScreenState();
}

class _FoodFormScreenState extends State<FoodFormScreen> {
  final _api = ApiService.instance;
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.food?.name);
  late final _desc = TextEditingController(text: widget.food?.description);
  late final _price = TextEditingController(text: widget.food?.price.toStringAsFixed(0));
  late final _prep = TextEditingController(text: '${widget.food?.prepTimeMins ?? 15}');
  late final _image = TextEditingController(text: widget.food?.imageUrl);
  late int? _categoryId = widget.food?.categoryId;
  late bool _veg = widget.food?.isVeg ?? false;
  late bool _spicy = widget.food?.isSpicy ?? false;
  late bool _available = widget.food?.isAvailable ?? true;
  List<Category> _categories = [];
  bool _saving = false;

  bool get _isEdit => widget.food != null;

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    try {
      final c = await _api.categories();
      if (mounted) setState(() => _categories = c);
    } catch (_) {/* chips stay empty; save shows an error */}
  }

  @override
  void dispose() {
    for (final c in [_name, _desc, _price, _prep, _image]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_categoryId == null) {
      showSnack(context, 'Please choose a category', error: true);
      return;
    }
    setState(() => _saving = true);
    final body = {
      'name': _name.text.trim(),
      'description': _desc.text.trim(),
      'price': double.parse(_price.text.trim()),
      'category_id': _categoryId,
      'image_url': _image.text.trim(),
      'prep_time_mins': int.tryParse(_prep.text.trim()) ?? 15,
      'is_veg': _veg,
      'is_spicy': _spicy,
      'is_available': _available,
    };
    try {
      if (_isEdit) {
        await _api.adminUpdateFood(widget.food!.id, body);
      } else {
        await _api.adminCreateFood(body);
      }
      if (!mounted) return;
      showSnack(context, _isEdit ? 'Dish updated' : 'Dish added to menu');
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showSnack(context, e.toString(), error: true);
    }
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete dish?'),
        content: Text('"${widget.food!.name}" will be permanently removed from the menu.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Delete', style: TextStyle(color: Colors.red))),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _api.adminDeleteFood(widget.food!.id);
      if (!mounted) return;
      showSnack(context, 'Dish deleted');
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) showSnack(context, e.toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'Edit dish' : 'New dish'),
        actions: [
          if (_isEdit)
            IconButton(
                onPressed: _delete, icon: const Icon(Icons.delete_outline, color: Colors.red)),
        ],
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            NetImage(_image.text, height: 170, radius: BorderRadius.circular(16)),
            const SizedBox(height: 14),
            TextFormField(
              controller: _image,
              decoration: const InputDecoration(
                  labelText: 'Image URL', prefixIcon: Icon(Icons.image_outlined)),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Dish name'),
              validator: (v) => (v == null || v.trim().length < 2) ? 'Required' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _desc,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Description'),
            ),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: TextFormField(
                  controller: _price,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Price (Rs.)'),
                  validator: (v) {
                    final p = double.tryParse(v?.trim() ?? '');
                    return (p == null || p <= 0) ? 'Invalid price' : null;
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextFormField(
                  controller: _prep,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Prep time (min)'),
                  validator: (v) =>
                      (int.tryParse(v?.trim() ?? '') ?? 0) <= 0 ? 'Invalid' : null,
                ),
              ),
            ]),
            const SizedBox(height: 16),
            const Text('Category', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: _categories
                  .map((c) => ChoiceChip(
                        label: Text('${c.icon} ${c.name}'),
                        selected: _categoryId == c.id,
                        onSelected: (_) => setState(() => _categoryId = c.id),
                      ))
                  .toList(),
            ),
            const SizedBox(height: 12),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Vegetarian'),
              value: _veg,
              onChanged: (v) => setState(() => _veg = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Spicy'),
              value: _spicy,
              onChanged: (v) => setState(() => _spicy = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Available for ordering'),
              value: _available,
              onChanged: (v) => setState(() => _available = v),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 52,
              child: ElevatedButton(
                onPressed: _saving ? null : _save,
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
                child: Text(_saving ? 'Saving…' : (_isEdit ? 'Save changes' : 'Add to menu')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
