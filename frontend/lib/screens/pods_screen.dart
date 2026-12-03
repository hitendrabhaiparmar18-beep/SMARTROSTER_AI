import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class PodsScreen extends StatefulWidget {
  final String accessToken;
  const PodsScreen({super.key, required this.accessToken});

  @override
  State<PodsScreen> createState() => _PodsScreenState();
}

class _PodsScreenState extends State<PodsScreen> {
  static const String baseUrl = 'http://127.0.0.1:8000';
  static const Color bg = Color(0xFF080E1C);
  static const Color panel = Color(0xFF111B30);
  static const Color panelLight = Color(0xFF192742);
  static const Color orange = Color(0xFFFF8A32);
  static const Color muted = Color(0xFF8C9BB5);
  static const Color green = Color(0xFF32D6A0);
  static const Color red = Color(0xFFFF647C);
  static const Color blue = Color(0xFF50A9FF);

  List<Map<String, dynamic>> pods = [];
  List<Map<String, dynamic>> employees = [];
  List<Map<String, dynamic>> brands = [];
  bool loading = false;
  String? error;
  String message = '';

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

  String labelFor(Map<String, dynamic> item, List<String> keys) {
    for (final key in keys) {
      final value = item[key];
      if (value != null && value.toString().trim().isNotEmpty) {
        return value.toString();
      }
    }
    return 'ID ${item['id'] ?? '-'}';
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
    for (final key in ['items', 'data', 'employees', 'brands', 'pods', 'processes']) {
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
        fetchList('/pods/'),
        fetchList('/employees/?skip=0&limit=100'),
        fetchList('/brands/'),
      ]);
      if (!mounted) return;
      setState(() {
        pods = results[0];
        employees = results[1];
        brands = results[2];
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

  Future<void> savePod({
    Map<String, dynamic>? existing,
    required String podId,
    required String podName,
    required String description,
    required List<int> employeeIds,
    required List<int> brandIds,
    required String status,
  }) async {
    final isEdit = existing != null;
    final body = <String, dynamic>{
      'pod_name': podName.trim(),
      'description': description.trim().isEmpty ? null : description.trim(),
      'assigned_employees': employeeIds,
      'assigned_brands': brandIds,
      'status': status,
    };
    if (!isEdit) body['pod_id'] = podId.trim();

    final url = isEdit
        ? '$baseUrl/pods/${existing['id']}'
        : '$baseUrl/pods/';
    final response = isEdit
        ? await http.put(Uri.parse(url), headers: headers, body: jsonEncode(body))
        : await http.post(Uri.parse(url), headers: headers, body: jsonEncode(body));

    final data = asMap(response.body.isEmpty ? {} : jsonDecode(response.body));
    if (response.statusCode != 200 && response.statusCode != 201) {
      throw Exception(data['detail'] ?? response.body);
    }
    if (!mounted) return;
    setState(() => message = isEdit ? 'Pod updated successfully.' : 'Pod created successfully.');
    await loadAll();
  }

  Future<void> deactivatePod(Map<String, dynamic> pod) async {
    final response = await http.delete(
      Uri.parse('$baseUrl/pods/${pod['id']}'),
      headers: headers,
    );
    final data = asMap(response.body.isEmpty ? {} : jsonDecode(response.body));
    if (response.statusCode != 200) {
      throw Exception(data['detail'] ?? response.body);
    }
    if (!mounted) return;
    setState(() => message = data['message']?.toString() ?? 'Pod deactivated.');
    await loadAll();
  }

  Future<void> openPodDialog({Map<String, dynamic>? pod}) async {
    final formKey = GlobalKey<FormState>();
    final idController = TextEditingController(text: pod?['pod_id']?.toString() ?? '');
    final nameController = TextEditingController(text: pod?['pod_name']?.toString() ?? '');
    final descriptionController = TextEditingController(text: pod?['description']?.toString() ?? '');
    final selectedEmployees = <int>{
      ...((pod?['assigned_employees'] is List)
          ? (pod!['assigned_employees'] as List).whereType<num>().map((e) => e.toInt())
          : <int>[]),
    };
    final selectedBrands = <int>{
      ...((pod?['assigned_brands'] is List)
          ? (pod!['assigned_brands'] as List).whereType<num>().map((e) => e.toInt())
          : <int>[]),
    };
    String status = pod?['status']?.toString() ?? 'active';
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: panel,
          title: Text(pod == null ? 'Create Pod' : 'Edit Pod',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (pod == null)
                      TextFormField(
                        controller: idController,
                        style: const TextStyle(color: Colors.white),
                        decoration: _decoration('Pod ID'),
                        validator: (v) => v == null || v.trim().isEmpty ? 'Pod ID is required' : null,
                      ),
                    if (pod == null) const SizedBox(height: 12),
                    TextFormField(
                      controller: nameController,
                      style: const TextStyle(color: Colors.white),
                      decoration: _decoration('Pod Name'),
                      validator: (v) => v == null || v.trim().isEmpty ? 'Pod name is required' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: descriptionController,
                      style: const TextStyle(color: Colors.white),
                      maxLines: 2,
                      decoration: _decoration('Description (optional)'),
                    ),
                    const SizedBox(height: 16),
                    _dialogSection('ASSIGNED EMPLOYEES'),
                    if (employees.isEmpty)
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: Text('No employee records loaded.', style: TextStyle(color: muted, fontSize: 12)),
                      )
                    else
                      ...employees.map((e) {
                        final id = (e['id'] as num?)?.toInt();
                        if (id == null) return const SizedBox.shrink();
                        return CheckboxListTile(
                          dense: true,
                          value: selectedEmployees.contains(id),
                          activeColor: orange,
                          contentPadding: EdgeInsets.zero,
                          title: Text(labelFor(e, ['full_name', 'name', 'employee_id']),
                              style: const TextStyle(color: Colors.white, fontSize: 12)),
                          subtitle: Text('Employee ID: ${e['employee_id'] ?? id}',
                              style: const TextStyle(color: muted, fontSize: 10)),
                          onChanged: (v) => setDialogState(() {
                            v == true ? selectedEmployees.add(id) : selectedEmployees.remove(id);
                          }),
                        );
                      }),
                    const SizedBox(height: 12),
                    _dialogSection('ASSIGNED BRANDS'),
                    if (brands.isEmpty)
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: Text('No brand records loaded.', style: TextStyle(color: muted, fontSize: 12)),
                      )
                    else
                      ...brands.map((b) {
                        final id = (b['id'] as num?)?.toInt();
                        if (id == null) return const SizedBox.shrink();
                        return CheckboxListTile(
                          dense: true,
                          value: selectedBrands.contains(id),
                          activeColor: orange,
                          contentPadding: EdgeInsets.zero,
                          title: Text(labelFor(b, ['brand_name', 'name', 'client_name']),
                              style: const TextStyle(color: Colors.white, fontSize: 12)),
                          subtitle: Text('Brand ID: $id', style: const TextStyle(color: muted, fontSize: 10)),
                          onChanged: (v) => setDialogState(() {
                            v == true ? selectedBrands.add(id) : selectedBrands.remove(id);
                          }),
                        );
                      }),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      value: status,
                      dropdownColor: panelLight,
                      decoration: _decoration('Status'),
                      items: const [
                        DropdownMenuItem(value: 'active', child: Text('Active')),
                        DropdownMenuItem(value: 'inactive', child: Text('Inactive')),
                      ],
                      onChanged: (v) => setDialogState(() => status = v ?? 'active'),
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.pop(dialogContext), child: const Text('Cancel')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: orange, foregroundColor: Colors.white),
              onPressed: saving
                  ? null
                  : () async {
                if (!formKey.currentState!.validate()) return;
                setDialogState(() => saving = true);
                try {
                  await savePod(
                    existing: pod,
                    podId: idController.text,
                    podName: nameController.text,
                    description: descriptionController.text,
                    employeeIds: selectedEmployees.toList(),
                    brandIds: selectedBrands.toList(),
                    status: status,
                  );
                  if (dialogContext.mounted) Navigator.pop(dialogContext);
                } catch (e) {
                  setDialogState(() => saving = false);
                  if (mounted) _showError(e.toString());
                }
              },
              child: saving
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(pod == null ? 'Create Pod' : 'Save Changes'),
            ),
          ],
        ),
      ),
    );
    idController.dispose();
    nameController.dispose();
    descriptionController.dispose();
  }

  InputDecoration _decoration(String label) => InputDecoration(
    labelText: label,
    labelStyle: const TextStyle(color: muted),
    filled: true,
    fillColor: panelLight,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
  );

  Widget _dialogSection(String title) => Align(
    alignment: Alignment.centerLeft,
    child: Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(title, style: const TextStyle(color: muted, fontSize: 10, letterSpacing: 1, fontWeight: FontWeight.bold)),
    ),
  );

  void _showError(String text) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text), backgroundColor: red),
    );
  }

  Future<void> confirmDeactivate(Map<String, dynamic> pod) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: panel,
        title: const Text('Deactivate Pod?', style: TextStyle(color: Colors.white)),
        content: Text('Deactivate ${pod['pod_name'] ?? pod['pod_id']}?',
            style: const TextStyle(color: muted)),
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
        await deactivatePod(pod);
      } catch (e) {
        _showError(e.toString());
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: bg,
      child: RefreshIndicator(
        color: orange,
        onRefresh: loadAll,
        child: ListView(
          padding: const EdgeInsets.all(22),
          children: [
            Row(
              children: [
                const Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Pods & Teams', style: TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w800)),
                    SizedBox(height: 5),
                    Text('Create and manage workforce pods', style: TextStyle(color: muted, fontSize: 12)),
                  ]),
                ),
                IconButton(onPressed: loadAll, icon: const Icon(Icons.refresh, color: orange)),
                ElevatedButton.icon(
                  onPressed: () => openPodDialog(),
                  style: ElevatedButton.styleFrom(backgroundColor: orange, foregroundColor: Colors.white),
                  icon: const Icon(Icons.add),
                  label: const Text('Add Pod'),
                ),
              ],
            ),
            const SizedBox(height: 18),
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
            if (loading && pods.isEmpty)
              const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator(color: orange)))
            else if (pods.isEmpty)
              _emptyState()
            else
              ...pods.map(_podCard),
          ],
        ),
      ),
    );
  }

  Widget _emptyState() => Container(
    padding: const EdgeInsets.all(35),
    decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(16)),
    child: const Column(children: [
      Icon(Icons.groups_outlined, color: muted, size: 42),
      SizedBox(height: 10),
      Text('No pods found', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      SizedBox(height: 5),
      Text('Create your first pod to organize employees.', style: TextStyle(color: muted, fontSize: 12)),
    ]),
  );

  Widget _podCard(Map<String, dynamic> pod) {
    final active = (pod['status']?.toString() ?? 'active') == 'active';
    final employeeIds = pod['assigned_employees'] is List ? pod['assigned_employees'] as List : [];
    final brandIds = pod['assigned_brands'] is List ? pod['assigned_brands'] as List : [];
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: panel,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(.07)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(color: blue.withOpacity(.13), borderRadius: BorderRadius.circular(12)),
            child: const Icon(Icons.groups_rounded, color: blue),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(pod['pod_name']?.toString() ?? 'Unnamed Pod',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
              Text('Pod ID: ${pod['pod_id'] ?? pod['id']}', style: const TextStyle(color: muted, fontSize: 10)),
            ]),
          ),
          _statusChip(active ? 'ACTIVE' : 'INACTIVE', active ? green : muted),
          PopupMenuButton<String>(
            color: panelLight,
            onSelected: (value) {
              if (value == 'edit') openPodDialog(pod: pod);
              if (value == 'deactivate') confirmDeactivate(pod);
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'edit', child: Text('Edit Pod')),
              if (active) const PopupMenuItem(value: 'deactivate', child: Text('Deactivate')),
            ],
            icon: const Icon(Icons.more_vert, color: muted),
          ),
        ]),
        const SizedBox(height: 12),
        if ((pod['description'] ?? '').toString().isNotEmpty)
          Text(pod['description'].toString(), style: const TextStyle(color: muted, fontSize: 12)),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          _infoChip(Icons.people_outline, '${employeeIds.length} Employees'),
          _infoChip(Icons.business_outlined, '${brandIds.length} Brands'),
        ]),
      ]),
    );
  }

  Widget _statusChip(String text, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(color: color.withOpacity(.12), borderRadius: BorderRadius.circular(20)),
    child: Text(text, style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.bold)),
  );

  Widget _infoChip(IconData icon, String text) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
    decoration: BoxDecoration(color: panelLight, borderRadius: BorderRadius.circular(9)),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, color: muted, size: 14),
      const SizedBox(width: 6),
      Text(text, style: const TextStyle(color: muted, fontSize: 10)),
    ]),
  );
}
