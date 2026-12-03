import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class AssignmentsScreen extends StatefulWidget {
  final String accessToken;
  const AssignmentsScreen({super.key, required this.accessToken});

  @override
  State<AssignmentsScreen> createState() => _AssignmentsScreenState();
}

class _AssignmentsScreenState extends State<AssignmentsScreen> {
  static const String baseUrl = 'http://127.0.0.1:8000';
  static const Color bg = Color(0xFF080E1C);
  static const Color panel = Color(0xFF111B30);
  static const Color panelLight = Color(0xFF192742);
  static const Color orange = Color(0xFFFF8A32);
  static const Color muted = Color(0xFF8C9BB5);
  static const Color green = Color(0xFF32D6A0);
  static const Color red = Color(0xFFFF647C);
  static const Color blue = Color(0xFF50A9FF);

  List<Map<String, dynamic>> assignments = [];
  List<Map<String, dynamic>> employees = [];
  List<Map<String, dynamic>> brands = [];
  List<Map<String, dynamic>> processes = [];
  List<Map<String, dynamic>> pods = [];
  bool loading = false;
  String? error;
  String message = '';
  String filter = 'all';

  Map<String, String> get headers => {
    'Accept': 'application/json',
    'Content-Type': 'application/json',
    'Authorization': 'Bearer ${widget.accessToken}',
  };

  Map<String, dynamic> asMap(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return Map<String, dynamic>.from(value);
    return {};
  }

  List<Map<String, dynamic>> asList(dynamic value) {
    if (value is! List) return [];
    return value.map(asMap).toList();
  }

  String itemName(List<Map<String, dynamic>> source, dynamic id, List<String> keys) {
    final found = source.where((e) => e['id']?.toString() == id?.toString()).toList();
    if (found.isEmpty) return 'ID ${id ?? '-'}';
    for (final key in keys) {
      if (found.first[key] != null) return found.first[key].toString();
    }
    return 'ID $id';
  }

  @override
  void initState() {
    super.initState();
    loadAll();
  }

  Future<List<Map<String, dynamic>>> fetchList(String path) async {
    final response = await http
        .get(Uri.parse('$baseUrl$path'), headers: headers)
        .timeout(const Duration(seconds: 20));
    if (response.statusCode != 200) {
      throw Exception('GET $path failed (${response.statusCode}): ${response.body}');
    }
    final decoded = jsonDecode(response.body);
    if (decoded is List) return asList(decoded);
    final map = asMap(decoded);
    for (final key in ['items', 'data', 'employees', 'brands', 'pods', 'processes', 'assignments']) {
      if (map[key] is List) return asList(map[key]);
    }
    return [];
  }

  Future<void> loadAll() async {
    if (!mounted) return;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final results = await Future.wait([
        fetchList('/assignments/?skip=0&limit=100'),
        fetchList('/employees/?skip=0&limit=100'),
        fetchList('/brands/'),
        fetchList('/processes/'),
        fetchList('/pods/'),
      ]);
      if (!mounted) return;
      setState(() {
        assignments = results[0];
        employees = results[1];
        brands = results[2];
        processes = results[3];
        pods = results[4];
        loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        loading = false;
        error = e.toString();
      });
    }
  }

  Future<void> createAssignment({
    required int employeeId,
    required int brandId,
    required int processId,
    int? podId,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/assignments/'),
      headers: headers,
      body: jsonEncode({
        'employee_id': employeeId,
        'brand_id': brandId,
        'process_id': processId,
        'pod_id': podId,
      }),
    );
    final data = asMap(response.body.isEmpty ? {} : jsonDecode(response.body));
    if (response.statusCode != 200 && response.statusCode != 201) {
      throw Exception(data['detail'] ?? response.body);
    }
    if (!mounted) return;
    setState(() => message = 'Assignment created successfully.');
    await loadAll();
  }

  Future<void> updateAssignment(int id, {int? podId, required String status}) async {
    final response = await http.put(
      Uri.parse('$baseUrl/assignments/$id'),
      headers: headers,
      body: jsonEncode({'pod_id': podId, 'status': status}),
    );
    final data = asMap(response.body.isEmpty ? {} : jsonDecode(response.body));
    if (response.statusCode != 200) {
      throw Exception(data['detail'] ?? response.body);
    }
    if (!mounted) return;
    setState(() => message = 'Assignment updated successfully.');
    await loadAll();
  }

  Future<void> deactivateAssignment(Map<String, dynamic> assignment) async {
    final response = await http.delete(
      Uri.parse('$baseUrl/assignments/${assignment['id']}'),
      headers: headers,
    );
    final data = asMap(response.body.isEmpty ? {} : jsonDecode(response.body));
    if (response.statusCode != 200) throw Exception(data['detail'] ?? response.body);
    if (!mounted) return;
    setState(() => message = data['message']?.toString() ?? 'Assignment deactivated.');
    await loadAll();
  }

  InputDecoration decoration(String label) => InputDecoration(
    labelText: label,
    labelStyle: const TextStyle(color: muted),
    filled: true,
    fillColor: panelLight,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
  );

  Future<void> openCreateDialog() async {
    int? employeeId;
    int? brandId;
    int? processId;
    int? podId;
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: panel,
          title: const Text('Create Assignment', style: TextStyle(color: Colors.white)),
          content: SizedBox(
            width: 500,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                DropdownButtonFormField<int>(
                  value: employeeId,
                  dropdownColor: panelLight,
                  decoration: decoration('Employee *'),
                  items: employees
                      .where((e) => e['id'] != null)
                      .map((e) => DropdownMenuItem<int>(
                    value: (e['id'] as num).toInt(),
                    child: Text('${e['full_name'] ?? e['name'] ?? e['employee_id']} (ID ${e['id']})'),
                  ))
                      .toList(),
                  onChanged: (v) => setDialogState(() => employeeId = v),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  value: brandId,
                  dropdownColor: panelLight,
                  decoration: decoration('Brand *'),
                  items: brands
                      .where((e) => e['id'] != null)
                      .map((e) => DropdownMenuItem<int>(
                    value: (e['id'] as num).toInt(),
                    child: Text('${e['brand_name'] ?? e['name'] ?? 'Brand'} (ID ${e['id']})'),
                  ))
                      .toList(),
                  onChanged: (v) => setDialogState(() {
                    brandId = v;
                    processId = null;
                  }),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  value: processId,
                  dropdownColor: panelLight,
                  decoration: decoration('Process *'),
                  items: processes
                      .where((e) => e['id'] != null &&
                      (brandId == null || e['brand_id']?.toString() == brandId.toString()))
                      .map((e) => DropdownMenuItem<int>(
                    value: (e['id'] as num).toInt(),
                    child: Text('${e['process_name'] ?? e['name'] ?? 'Process'} (ID ${e['id']})'),
                  ))
                      .toList(),
                  onChanged: brandId == null ? null : (v) => setDialogState(() => processId = v),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int?>(
                  value: podId,
                  dropdownColor: panelLight,
                  decoration: decoration('Pod (optional)'),
                  items: [
                    const DropdownMenuItem<int?>(value: null, child: Text('No Pod')),
                    ...pods.where((e) => e['id'] != null && (e['status'] ?? 'active') == 'active').map(
                          (e) => DropdownMenuItem<int?>(
                        value: (e['id'] as num).toInt(),
                        child: Text('${e['pod_name'] ?? e['pod_id']} (ID ${e['id']})'),
                      ),
                    ),
                  ],
                  onChanged: (v) => setDialogState(() => podId = v),
                ),
              ]),
            ),
          ),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.pop(dialogContext), child: const Text('Cancel')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: orange, foregroundColor: Colors.white),
              onPressed: saving
                  ? null
                  : () async {
                if (employeeId == null || brandId == null || processId == null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Select employee, brand and process.')),
                  );
                  return;
                }
                setDialogState(() => saving = true);
                try {
                  await createAssignment(
                    employeeId: employeeId!,
                    brandId: brandId!,
                    processId: processId!,
                    podId: podId,
                  );
                  if (dialogContext.mounted) Navigator.pop(dialogContext);
                } catch (e) {
                  setDialogState(() => saving = false);
                  if (mounted) _showError(e.toString());
                }
              },
              child: saving
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Create Assignment'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> openEditDialog(Map<String, dynamic> assignment) async {
    int? podId = (assignment['pod_id'] as num?)?.toInt();
    String status = assignment['status']?.toString() ?? 'active';
    bool saving = false;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: panel,
          title: const Text('Edit Assignment', style: TextStyle(color: Colors.white)),
          content: SizedBox(
            width: 420,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              DropdownButtonFormField<int?>(
                value: podId,
                dropdownColor: panelLight,
                decoration: decoration('Pod'),
                items: [
                  const DropdownMenuItem<int?>(value: null, child: Text('No Pod')),
                  ...pods.where((e) => e['id'] != null && (e['status'] ?? 'active') == 'active').map(
                        (e) => DropdownMenuItem<int?>(
                      value: (e['id'] as num).toInt(),
                      child: Text('${e['pod_name'] ?? e['pod_id']}'),
                    ),
                  ),
                ],
                onChanged: (v) => setDialogState(() => podId = v),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: status,
                dropdownColor: panelLight,
                decoration: decoration('Status'),
                items: const [
                  DropdownMenuItem(value: 'active', child: Text('Active')),
                  DropdownMenuItem(value: 'inactive', child: Text('Inactive')),
                ],
                onChanged: (v) => setDialogState(() => status = v ?? 'active'),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.pop(dialogContext), child: const Text('Cancel')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: orange, foregroundColor: Colors.white),
              onPressed: saving
                  ? null
                  : () async {
                setDialogState(() => saving = true);
                try {
                  await updateAssignment((assignment['id'] as num).toInt(), podId: podId, status: status);
                  if (dialogContext.mounted) Navigator.pop(dialogContext);
                } catch (e) {
                  setDialogState(() => saving = false);
                  if (mounted) _showError(e.toString());
                }
              },
              child: saving
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Save Changes'),
            ),
          ],
        ),
      ),
    );
  }

  void _showError(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text), backgroundColor: red));
  }

  Future<void> confirmDeactivate(Map<String, dynamic> assignment) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: panel,
        title: const Text('Deactivate Assignment?', style: TextStyle(color: Colors.white)),
        content: const Text('This assignment will be marked inactive.', style: TextStyle(color: muted)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Deactivate'),
          ),
        ],
      ),
    );
    if (yes == true) {
      try {
        await deactivateAssignment(assignment);
      } catch (e) {
        _showError(e.toString());
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = assignments.where((a) {
      if (filter == 'all') return true;
      return (a['status']?.toString() ?? 'active') == filter;
    }).toList();

    return Container(
      color: bg,
      child: RefreshIndicator(
        color: orange,
        onRefresh: loadAll,
        child: ListView(
          padding: const EdgeInsets.all(22),
          children: [
            Row(children: [
              const Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Assignments', style: TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w800)),
                  SizedBox(height: 5),
                  Text('Manage employee, brand, process and pod allocation', style: TextStyle(color: muted, fontSize: 12)),
                ]),
              ),
              IconButton(onPressed: loadAll, icon: const Icon(Icons.refresh, color: orange)),
              ElevatedButton.icon(
                onPressed: openCreateDialog,
                style: ElevatedButton.styleFrom(backgroundColor: orange, foregroundColor: Colors.white),
                icon: const Icon(Icons.add),
                label: const Text('New Assignment'),
              ),
            ]),
            const SizedBox(height: 16),
            if (message.isNotEmpty)
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(color: green.withOpacity(.1), borderRadius: BorderRadius.circular(10)),
                child: Text(message, style: const TextStyle(color: green)),
              ),
            if (error != null)
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(color: red.withOpacity(.1), borderRadius: BorderRadius.circular(10)),
                child: Text(error!, style: const TextStyle(color: red)),
              ),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(12)),
              child: Wrap(spacing: 8, children: [
                _filterChip('All', 'all'),
                _filterChip('Active', 'active'),
                _filterChip('Inactive', 'inactive'),
              ]),
            ),
            const SizedBox(height: 14),
            if (loading && assignments.isEmpty)
              const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator(color: orange)))
            else if (filtered.isEmpty)
              Container(
                padding: const EdgeInsets.all(35),
                decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(16)),
                child: const Column(children: [
                  Icon(Icons.assignment_outlined, color: muted, size: 42),
                  SizedBox(height: 10),
                  Text('No assignments found', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                ]),
              )
            else
              ...filtered.map(_assignmentCard),
          ],
        ),
      ),
    );
  }

  Widget _filterChip(String title, String value) => ChoiceChip(
    label: Text(title),
    selected: filter == value,
    selectedColor: orange.withOpacity(.2),
    backgroundColor: panelLight,
    labelStyle: TextStyle(color: filter == value ? orange : muted, fontSize: 11),
    onSelected: (_) => setState(() => filter = value),
  );

  Widget _assignmentCard(Map<String, dynamic> item) {
    final active = (item['status']?.toString() ?? 'active') == 'active';
    final employeeId = item['employee_id'];
    final brandId = item['brand_id'];
    final processId = item['process_id'];
    final podId = item['pod_id'];
    return Container(
      margin: const EdgeInsets.only(bottom: 11),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: panel,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: Colors.white.withOpacity(.07)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const CircleAvatar(
            backgroundColor: Color(0xFF20385B),
            child: Icon(Icons.assignment_ind_outlined, color: blue),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(itemName(employees, employeeId, ['full_name', 'name', 'employee_id']),
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
              Text('Assignment #${item['id']} • Employee ID: $employeeId',
                  style: const TextStyle(color: muted, fontSize: 10)),
            ]),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
            decoration: BoxDecoration(
              color: (active ? green : muted).withOpacity(.12),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(active ? 'ACTIVE' : 'INACTIVE',
                style: TextStyle(color: active ? green : muted, fontSize: 9, fontWeight: FontWeight.bold)),
          ),
          PopupMenuButton<String>(
            color: panelLight,
            onSelected: (v) {
              if (v == 'edit') openEditDialog(item);
              if (v == 'deactivate') confirmDeactivate(item);
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'edit', child: Text('Edit Assignment')),
              if (active) const PopupMenuItem(value: 'deactivate', child: Text('Deactivate')),
            ],
            icon: const Icon(Icons.more_vert, color: muted),
          ),
        ]),
        const SizedBox(height: 13),
        Wrap(spacing: 8, runSpacing: 8, children: [
          _detailChip(Icons.business_outlined, itemName(brands, brandId, ['brand_name', 'name', 'client_name'])),
          _detailChip(Icons.account_tree_outlined, itemName(processes, processId, ['process_name', 'name'])),
          _detailChip(Icons.groups_outlined, itemName(pods, podId, ['pod_name', 'pod_id'])),
        ]),
      ]),
    );
  }

  Widget _detailChip(IconData icon, String value) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
    decoration: BoxDecoration(color: panelLight, borderRadius: BorderRadius.circular(9)),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, color: orange, size: 13),
      const SizedBox(width: 6),
      Text(value, style: const TextStyle(color: muted, fontSize: 10)),
    ]),
  );
}
