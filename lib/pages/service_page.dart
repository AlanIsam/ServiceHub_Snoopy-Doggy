import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../services/ai_service.dart';
import '../validators.dart';
import 'ai_page.dart';

// Icons are stored by name so Firestore never holds raw code points.
const serviceIcons = {
  'build': Icons.build_outlined,
  'school': Icons.school_outlined,
  'health': Icons.favorite_outline,
  'food': Icons.restaurant_outlined,
  'transport': Icons.directions_car_outlined,
  'design': Icons.palette_outlined,
};

class ServicePage extends StatefulWidget {
  const ServicePage({
    super.key,
    required this.auth,
    required this.db,
    required this.ai,
  });

  final FirebaseAuth auth;
  final FirebaseFirestore db;
  final AiService ai;

  @override
  State<ServicePage> createState() => _ServicePageState();
}

class _ServicePageState extends State<ServicePage> {
  CollectionReference<Map<String, dynamic>> get _services =>
      widget.db.collection('services');

  void _show(String msg) => ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(SnackBar(content: Text(msg)));

  Future<void> _logout() async {
    await widget.auth.signOut();
    if (!mounted) return;
    // Drop every page above AuthGate; its authStateChanges() stream now
    // shows HomePage, so Back cannot return here.
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  /// Create when [doc] is null, otherwise update it.
  Future<void> _openServiceForm([
    DocumentSnapshot<Map<String, dynamic>>? doc,
  ]) async {
    final values = await showDialog<Map<String, String>>(
      context: context,
      builder: (_) => ServiceForm(data: doc?.data() ?? {}, isNew: doc == null),
    );
    if (values == null) return;

    try {
      if (doc == null) {
        await _services.add({
          ...values,
          'createdBy': widget.auth.currentUser?.uid,
          'createdAt': FieldValue.serverTimestamp(),
        });
        _show('Service added');
      } else {
        await doc.reference.update(values);
        _show('Service updated');
      }
    } on FirebaseException catch (e) {
      _show('Could not save: ${e.message ?? e.code}');
    }
  }

  Future<void> _deleteService(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete service?'),
        content: Text('"${doc.data()?['title']}" will be removed.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (yes != true) return;
    try {
      await doc.reference.delete();
      _show('Service deleted');
    } on FirebaseException catch (e) {
      _show('Could not delete: ${e.message ?? e.code}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final email = widget.auth.currentUser?.email ?? '';
    return Scaffold(
      appBar: AppBar(
        title: const Text('Services'),
        actions: [
          IconButton(
            icon: const Icon(Icons.auto_awesome),
            tooltip: 'Ask AI',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => AiPage(ai: widget.ai)),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Logout',
            onPressed: _logout,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: accent,
        foregroundColor: Colors.white,
        onPressed: _openServiceForm,
        icon: const Icon(Icons.add),
        label: const Text('Add Service'),
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: brand,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: accent,
                  child: Text(
                    email.isEmpty ? '?' : email[0].toUpperCase(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Signed in as',
                        style: TextStyle(color: Colors.white70),
                      ),
                      Text(
                        email,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: _services.orderBy('createdAt').snapshots(),
              builder: (context, snap) {
                if (snap.hasError) {
                  return Center(child: Text('Error: ${snap.error}'));
                }
                if (!snap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final docs = snap.data!.docs;
                if (docs.isEmpty) {
                  return const Center(
                    child: Text('No services yet. Tap "Add Service".'),
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                  itemCount: docs.length,
                  itemBuilder: (context, i) {
                    final doc = docs[i];
                    final s = doc.data();
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: brand.withValues(alpha: 0.12),
                          child: Icon(
                            serviceIcons[s['icon']] ??
                                Icons.miscellaneous_services,
                            color: brand,
                          ),
                        ),
                        title: Text(s['title'] as String? ?? ''),
                        subtitle: Text(s['description'] as String? ?? ''),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Edit',
                              icon: const Icon(Icons.edit_outlined),
                              onPressed: () => _openServiceForm(doc),
                            ),
                            IconButton(
                              tooltip: 'Delete',
                              icon: const Icon(
                                Icons.delete_outline,
                                color: Colors.red,
                              ),
                              onPressed: () => _deleteService(doc),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Add/Edit dialog. Owns its controllers so they outlive the close animation.
/// Pops the new values, or null on Cancel.
class ServiceForm extends StatefulWidget {
  const ServiceForm({super.key, required this.data, required this.isNew});

  final Map<String, dynamic> data;
  final bool isNew;

  @override
  State<ServiceForm> createState() => _ServiceFormState();
}

class _ServiceFormState extends State<ServiceForm> {
  final _formKey = GlobalKey<FormState>();
  late final _title = TextEditingController(
    text: widget.data['title'] as String?,
  );
  late final _description = TextEditingController(
    text: widget.data['description'] as String?,
  );
  late String _icon = serviceIcons.containsKey(widget.data['icon'])
      ? widget.data['icon'] as String
      : serviceIcons.keys.first;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.isNew ? 'Add Service' : 'Edit Service'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              key: const Key('serviceTitle'),
              controller: _title,
              decoration: const InputDecoration(labelText: 'Title'),
              validator: (v) => validateRequired(v, 'Title'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('serviceDescription'),
              controller: _description,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Description'),
              validator: (v) => validateRequired(v, 'Description'),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _icon,
              decoration: const InputDecoration(labelText: 'Icon'),
              items: [
                for (final e in serviceIcons.entries)
                  DropdownMenuItem(
                    value: e.key,
                    child: Row(
                      children: [
                        Icon(e.value, color: brand),
                        const SizedBox(width: 10),
                        Text(e.key),
                      ],
                    ),
                  ),
              ],
              onChanged: (v) => _icon = v!,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(88, 44)),
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            Navigator.pop(context, {
              'title': _title.text.trim(),
              'description': _description.text.trim(),
              'icon': _icon,
            });
          },
          child: Text(widget.isNew ? 'Add' : 'Update'),
        ),
      ],
    );
  }
}
