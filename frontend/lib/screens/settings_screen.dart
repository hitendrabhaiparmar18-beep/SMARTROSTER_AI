import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class SettingsScreen extends StatefulWidget {
  final String accessToken;

  const SettingsScreen({
    super.key,
    required this.accessToken,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  static const String baseUrl = 'http://127.0.0.1:8000';

  static const Color background = Color(0xFF080E1C);
  static const Color surface = Color(0xFF111B30);
  static const Color surfaceLight = Color(0xFF192742);
  static const Color orange = Color(0xFFFF8A32);
  static const Color muted = Color(0xFF91A0B8);
  static const Color green = Color(0xFF32D6A0);
  static const Color red = Color(0xFFFF647C);
  static const Color blue = Color(0xFF50A9FF);

  Map<String, dynamic>? currentUser;
  List<Map<String, dynamic>> users = [];
  bool loadingProfile = false;
  bool loadingUsers = false;
  String? profileError;
  String? usersError;
  String search = '';
  String selectedRoleFilter = 'all';
  String updatingUserId = '';

  Map<String, String> get _headers => {
    'Accept': 'application/json',
    'Content-Type': 'application/json',
    'Authorization': 'Bearer ${widget.accessToken}',
  };

  Map<String, dynamic> _toMap(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return Map<String, dynamic>.from(value);
    return <String, dynamic>{};
  }

  @override
  void initState() {
    super.initState();
    _loadProfile();
    _loadUsers();
  }

  Future<void> _loadProfile() async {
    setState(() {
      loadingProfile = true;
      profileError = null;
    });

    try {
      final response = await http
          .get(Uri.parse('$baseUrl/auth/me'), headers: _headers)
          .timeout(const Duration(seconds: 20));

      final body = _toMap(jsonDecode(response.body));
      if (response.statusCode != 200) {
        throw Exception(body['detail'] ?? 'Unable to load profile.');
      }

      if (!mounted) return;
      setState(() {
        currentUser = _toMap(body['user']);
        loadingProfile = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        profileError = e.toString();
        loadingProfile = false;
      });
    }
  }

  Future<void> _loadUsers() async {
    setState(() {
      loadingUsers = true;
      usersError = null;
    });

    try {
      final response = await http
          .get(Uri.parse('$baseUrl/auth/users'), headers: _headers)
          .timeout(const Duration(seconds: 20));

      final body = _toMap(jsonDecode(response.body));
      if (response.statusCode != 200) {
        throw Exception(body['detail'] ??
            'Unable to load users. Admin access may be required.');
      }

      final list = body['users'];
      if (list is! List) {
        throw Exception('Unexpected users API response.');
      }

      if (!mounted) return;
      setState(() {
        users = list.map((item) => _toMap(item)).toList();
        loadingUsers = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        usersError = e.toString();
        loadingUsers = false;
      });
    }
  }

  Future<void> _updateRole(
      Map<String, dynamic> user,
      String newRole,
      ) async {
    final userId = (user['user_id'] ?? '').toString();
    if (userId.isEmpty) {
      _showMessage('User ID is missing.', isError: true);
      return;
    }

    setState(() => updatingUserId = userId);

    try {
      final response = await http
          .put(
        Uri.parse('$baseUrl/auth/users/$userId/role'),
        headers: _headers,
        body: jsonEncode({'role': newRole}),
      )
          .timeout(const Duration(seconds: 20));

      final body = response.body.isEmpty
          ? <String, dynamic>{}
          : _toMap(jsonDecode(response.body));

      if (response.statusCode != 200) {
        throw Exception(body['detail'] ?? 'Could not update user role.');
      }

      if (!mounted) return;
      setState(() {
        final index = users.indexWhere(
              (item) => item['user_id']?.toString() == userId,
        );
        if (index != -1) {
          users[index]['role'] = newRole;
        }
        updatingUserId = '';
      });

      _showMessage('Role updated to ${_capitalize(newRole)}.');
      _loadProfile();
    } catch (e) {
      if (!mounted) return;
      setState(() => updatingUserId = '');
      _showMessage(e.toString(), isError: true);
    }
  }

  Future<void> _confirmRoleChange(
      Map<String, dynamic> user,
      String newRole,
      ) async {
    final oldRole = (user['role'] ?? 'employee').toString();
    if (oldRole == newRole) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: surface,
        title: const Text(
          'Confirm Role Change',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        content: Text(
          'Change ${user['email']} from ${_capitalize(oldRole)} to ${_capitalize(newRole)}?',
          style: const TextStyle(color: muted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: orange,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await _updateRole(user, newRole);
    }
  }

  void _showMessage(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? red : green,
      ),
    );
  }

  String _capitalize(String value) {
    if (value.isEmpty) return value;
    return '${value[0].toUpperCase()}${value.substring(1)}';
  }

  Color _roleColor(String role) {
    switch (role.toLowerCase()) {
      case 'admin':
        return orange;
      case 'manager':
        return blue;
      default:
        return green;
    }
  }

  String _dateLabel(dynamic value) {
    if (value == null) return 'Not available';
    try {
      final date = DateTime.parse(value.toString()).toLocal();
      return '${date.day.toString().padLeft(2, '0')}/'
          '${date.month.toString().padLeft(2, '0')}/${date.year}';
    } catch (_) {
      return value.toString();
    }
  }

  @override
  Widget build(BuildContext context) {
    final myRole = (currentUser?['role'] ?? '').toString().toLowerCase();
    final isAdmin = myRole == 'admin';

    final filteredUsers = users.where((user) {
      final role = (user['role'] ?? 'employee').toString().toLowerCase();
      final email = (user['email'] ?? '').toString().toLowerCase();
      final id = (user['user_id'] ?? '').toString().toLowerCase();
      final query = search.toLowerCase();

      final roleMatches =
          selectedRoleFilter == 'all' || role == selectedRoleFilter;
      final searchMatches =
          query.isEmpty || email.contains(query) || id.contains(query);

      return roleMatches && searchMatches;
    }).toList();

    return Container(
      color: background,
      child: RefreshIndicator(
        color: orange,
        onRefresh: () async {
          await Future.wait([_loadProfile(), _loadUsers()]);
        },
        child: ListView(
          padding: const EdgeInsets.all(22),
          children: [
            Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Settings',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 23,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 5),
                      Text(
                        'Manage your account and user permissions',
                        style: TextStyle(color: muted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Refresh',
                  onPressed: () {
                    _loadProfile();
                    _loadUsers();
                  },
                  icon: const Icon(Icons.refresh, color: orange),
                ),
              ],
            ),
            const SizedBox(height: 20),
            _sectionTitle('Account Profile', Icons.account_circle_outlined),
            const SizedBox(height: 10),
            _profileCard(),
            const SizedBox(height: 22),
            _sectionTitle('User & Role Management', Icons.manage_accounts),
            const SizedBox(height: 5),
            Text(
              isAdmin
                  ? 'View registered accounts and update their access roles.'
                  : 'Only administrators can view all users and change roles.',
              style: const TextStyle(color: muted, fontSize: 11),
            ),
            const SizedBox(height: 13),
            if (!loadingProfile && currentUser != null && !isAdmin)
              _notice(
                'Admin access required',
                'Your current role is ${_capitalize(myRole)}. Sign in with an administrator account to manage user roles.',
                orange,
              )
            else if (loadingUsers)
              const Padding(
                padding: EdgeInsets.all(35),
                child: Center(
                  child: CircularProgressIndicator(color: orange),
                ),
              )
            else if (usersError != null)
                _notice(
                  'Unable to load users',
                  usersError!,
                  red,
                  action: TextButton.icon(
                    onPressed: _loadUsers,
                    icon: const Icon(Icons.refresh, size: 16),
                    label: const Text('Retry'),
                    style: TextButton.styleFrom(foregroundColor: orange),
                  ),
                )
              else ...[
                  _userSummary(),
                  const SizedBox(height: 12),
                  _userFilters(),
                  const SizedBox(height: 12),
                  if (filteredUsers.isEmpty)
                    _notice(
                      'No users found',
                      'No accounts match the selected filter or search.',
                      muted,
                    )
                  else
                    ...filteredUsers.map(_userCard),
                ],
            const SizedBox(height: 20),
            _sectionTitle('Security & Access', Icons.shield_outlined),
            const SizedBox(height: 10),
            _securityCard(),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, color: orange, size: 19),
        const SizedBox(width: 9),
        Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  Widget _profileCard() {
    if (loadingProfile && currentUser == null) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(25),
          child: CircularProgressIndicator(color: orange),
        ),
      );
    }

    if (profileError != null) {
      return _notice(
        'Profile unavailable',
        profileError!,
        red,
        action: TextButton(
          onPressed: _loadProfile,
          child: const Text('Retry', style: TextStyle(color: orange)),
        ),
      );
    }

    final email = (currentUser?['email'] ?? 'Unknown').toString();
    final role = (currentUser?['role'] ?? 'Unknown').toString();

    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: Colors.white.withOpacity(.06)),
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: orange.withOpacity(.13),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.person, color: orange, size: 27),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  email,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    _roleBadge(role),
                    const SizedBox(width: 8),
                    const Text(
                      'Signed in account',
                      style: TextStyle(color: muted, fontSize: 10),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (loadingProfile)
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: orange,
              ),
            ),
        ],
      ),
    );
  }

  Widget _userSummary() {
    final admins = users.where((u) => u['role'] == 'admin').length;
    final managers = users.where((u) => u['role'] == 'manager').length;
    final employees = users.where((u) => u['role'] == 'employee').length;

    return LayoutBuilder(
      builder: (context, constraints) {
        final count = constraints.maxWidth >= 800 ? 4 : 2;
        final width =
            (constraints.maxWidth - ((count - 1) * 9)) / count;
        final stats = [
          _StatData('Total Users', users.length, blue),
          _StatData('Admins', admins, orange),
          _StatData('Managers', managers, blue),
          _StatData('Employees', employees, green),
        ];

        return Wrap(
          spacing: 9,
          runSpacing: 9,
          children: stats
              .map(
                (stat) => SizedBox(
              width: width,
              child: Container(
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      stat.title,
                      style:
                      const TextStyle(color: muted, fontSize: 10),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      stat.value.toString(),
                      style: TextStyle(
                        color: stat.color,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          )
              .toList(),
        );
      },
    );
  }

  Widget _userFilters() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          TextField(
            onChanged: (value) => setState(() => search = value),
            style: const TextStyle(color: Colors.white, fontSize: 12),
            decoration: InputDecoration(
              hintText: 'Search by email or user ID...',
              hintStyle: const TextStyle(color: muted, fontSize: 11),
              prefixIcon:
              const Icon(Icons.search, color: muted, size: 18),
              filled: true,
              fillColor: surfaceLight,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(9),
                borderSide: BorderSide.none,
              ),
              contentPadding: EdgeInsets.zero,
            ),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: Wrap(
              spacing: 7,
              children: [
                _roleFilter('All', 'all'),
                _roleFilter('Admin', 'admin'),
                _roleFilter('Manager', 'manager'),
                _roleFilter('Employee', 'employee'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _roleFilter(String label, String value) {
    final selected = selectedRoleFilter == value;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => setState(() => selectedRoleFilter = value),
      selectedColor: orange.withOpacity(.2),
      backgroundColor: surfaceLight,
      labelStyle: TextStyle(
        color: selected ? orange : muted,
        fontSize: 10,
      ),
      side: BorderSide.none,
    );
  }

  Widget _userCard(Map<String, dynamic> user) {
    final userId = (user['user_id'] ?? '').toString();
    final email = (user['email'] ?? 'Unknown email').toString();
    final role = (user['role'] ?? 'employee').toString().toLowerCase();
    final createdAt = user['created_at'];
    final isUpdating = updatingUserId == userId;
    final myId = (currentUser?['id'] ?? '').toString();
    final isSelf = myId.isNotEmpty && myId == userId;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: Colors.white.withOpacity(.055)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundColor: blue.withOpacity(.13),
                child: const Icon(Icons.person_outline, color: blue),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      email,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Joined: ${_dateLabel(createdAt)}',
                      style:
                      const TextStyle(color: muted, fontSize: 10),
                    ),
                  ],
                ),
              ),
              _roleBadge(role),
            ],
          ),
          const SizedBox(height: 11),
          Text(
            'User ID: $userId',
            style: const TextStyle(color: muted, fontSize: 9),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Text(
                'Access Role',
                style: TextStyle(color: muted, fontSize: 11),
              ),
              const Spacer(),
              if (isSelf)
                const Text(
                  'Your account',
                  style: TextStyle(color: orange, fontSize: 10),
                ),
              const SizedBox(width: 8),
              SizedBox(
                width: 145,
                child: DropdownButtonFormField<String>(
                  value: ['admin', 'manager', 'employee'].contains(role)
                      ? role
                      : 'employee',
                  dropdownColor: surfaceLight,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                  ),
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: surfaceLight,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(9),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'admin',
                      child: Text('Admin'),
                    ),
                    DropdownMenuItem(
                      value: 'manager',
                      child: Text('Manager'),
                    ),
                    DropdownMenuItem(
                      value: 'employee',
                      child: Text('Employee'),
                    ),
                  ],
                  onChanged: isUpdating
                      ? null
                      : (value) {
                    if (value != null) {
                      _confirmRoleChange(user, value);
                    }
                  },
                ),
              ),
              if (isUpdating) ...[
                const SizedBox(width: 8),
                const SizedBox(
                  width: 15,
                  height: 15,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: orange,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _roleBadge(String role) {
    final color = _roleColor(role);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        _capitalize(role),
        style: TextStyle(
          color: color,
          fontSize: 9,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _securityCard() {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(13),
      ),
      child: const Column(
        children: [
          _SecurityRow(
            icon: Icons.verified_user_outlined,
            title: 'Role-based access control',
            subtitle: 'User permissions are enforced by the backend.',
          ),
          Divider(color: Color(0xFF26344D), height: 22),
          _SecurityRow(
            icon: Icons.lock_outline,
            title: 'Protected role updates',
            subtitle: 'Only administrator accounts can change user roles.',
          ),
          Divider(color: Color(0xFF26344D), height: 22),
          _SecurityRow(
            icon: Icons.key_outlined,
            title: 'Authenticated API requests',
            subtitle: 'Requests use your current Supabase access token.',
          ),
        ],
      ),
    );
  }

  Widget _notice(
      String title,
      String message,
      Color color, {
        Widget? action,
      }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withOpacity(.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  message,
                  style: const TextStyle(
                    color: muted,
                    fontSize: 10,
                  ),
                ),
                if (action != null) action,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatData {
  final String title;
  final int value;
  final Color color;

  const _StatData(this.title, this.value, this.color);
}

class _SecurityRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _SecurityRow({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: const Color(0xFFFF8A32), size: 20),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: const TextStyle(
                  color: Color(0xFF91A0B8),
                  fontSize: 9,
                ),
              ),
            ],
          ),
        ),
        const Icon(
          Icons.check_circle,
          color: Color(0xFF32D6A0),
          size: 17,
        ),
      ],
    );
  }
}
