import 'package:flutter/material.dart';
import 'package:shoeclean/pages/admin/register_page.dart';
import 'package:shoeclean/services/api.dart';

class AdminPage extends StatefulWidget {
  const AdminPage({super.key});

  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> {
  static const _red = Color(0xFF8B0000);

  List<dynamic> users = [];
  bool loading = true;
  int? myId;

  @override
  void initState() {
    super.initState();
    fetchUsers();
    ApiService.getUserId().then((id) {
      if (mounted) setState(() => myId = id);
    });
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> fetchUsers() async {
    setState(() => loading = true);
    try {
      final res = await ApiService.get('/users');
      if (!mounted) return;
      setState(() => users = res['data'] ?? []);
    } catch (e) {
      if (!mounted) return;
      _snack(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _openRegister() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const RegisterPage()),
    );
    fetchUsers();
  }

  String _roleLabel(String role) {
    switch (role) {
      case 'admin':
        return 'Admin';
      case 'washer':
        return 'Washer';
      default:
        return 'Kasir';
    }
  }

  Future<void> _changeRole(Map user) async {
    const allowed = ['kasir', 'washer'];
    final current = user['role'].toString();
    String? selected = allowed.contains(current) ? current : null;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: Text('Change role of ${user['username']}'),
          content: DropdownButtonFormField<String>(
            initialValue: selected,
            hint: const Text('Select a new role'),
            decoration: const InputDecoration(labelText: 'Role'),
            items: const [
              DropdownMenuItem(value: 'kasir', child: Text('Kasir')),
              DropdownMenuItem(value: 'washer', child: Text('Washer')),
            ],
            onChanged: (value) {
              if (value != null) setLocal(() => selected = value);
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: selected == null
                  ? null
                  : () => Navigator.pop(context, true),
              style: TextButton.styleFrom(foregroundColor: _red),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    final newRole = selected;
    if (confirmed != true || newRole == null || newRole == user['role']) return;

    try {
      await ApiService.put('/users/${user['id_user']}/role', {'role': newRole});
      if (!mounted) return;
      _snack('Role of ${user['username']} changed to ${_roleLabel(newRole)}');
      fetchUsers();
    } catch (e) {
      if (!mounted) return;
      _snack(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> _deleteUser(Map user) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete account'),
        content: Text(
          'Delete account "${user['username']}"? Order history handled by this account is kept.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: _red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    try {
      await ApiService.delete('/users/${user['id_user']}');
      if (!mounted) return;
      _snack('Account ${user['username']} deleted');
      fetchUsers();
    } catch (e) {
      if (!mounted) return;
      _snack(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  Widget _userCard(Map user) {
    final username = (user['username'] ?? '-').toString();
    final role = (user['role'] ?? 'kasir').toString();
    final isMe = user['id_user'] == myId;
    final avatar = (user['avatar'] ?? '').toString();

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: _red,
            backgroundImage: avatar.isNotEmpty ? NetworkImage(avatar) : null,
            child: avatar.isEmpty
                ? Text(
                    username.isNotEmpty ? username[0].toUpperCase() : '?',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  )
                : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isMe ? '$username (You)' : username,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                Text(
                  (user['email'] ?? '-').toString(),
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.grey, fontSize: 13),
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: role == 'admin'
                        ? _red.withValues(alpha: 0.1)
                        : Colors.grey.shade200,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    _roleLabel(role),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: role == 'admin' ? _red : Colors.black87,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (!isMe)
            PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'role') _changeRole(user);
                if (value == 'delete') _deleteUser(user);
              },
              itemBuilder: (context) => const [
                PopupMenuItem(value: 'role', child: Text('Change role')),
                PopupMenuItem(value: 'delete', child: Text('Delete account')),
              ],
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text(
          'Staff Management',
          style: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
      ),
      body: RefreshIndicator(
        onRefresh: fetchUsers,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: _red,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: _openRegister,
              icon: const Icon(Icons.person_add),
              label: const Text(
                'Register New Staff Account',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Staff List (${users.length})',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w900,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 12),
            if (loading)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator(color: _red)),
              )
            else if (users.isEmpty)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(
                  child: Text(
                    'No staff yet.',
                    style: TextStyle(color: Colors.grey),
                  ),
                ),
              )
            else
              ...users.map((user) => _userCard(user)),
          ],
        ),
      ),
    );
  }
}
