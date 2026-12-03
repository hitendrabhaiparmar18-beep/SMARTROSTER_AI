import 'dart:convert';
import 'dart:html' as html;

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class LeaveManagementScreen extends StatefulWidget {
  final String accessToken;
  const LeaveManagementScreen({super.key, required this.accessToken});

  @override
  State<LeaveManagementScreen> createState() => _LeaveManagementScreenState();
}

class _LeaveManagementScreenState extends State<LeaveManagementScreen> {
  static const String baseUrl = 'http://127.0.0.1:8000';
  static const Color bg = Color(0xFF080E1C);
  static const Color panel = Color(0xFF111B30);
  static const Color panelLight = Color(0xFF192742);
  static const Color orange = Color(0xFFFF8A32);
  static const Color muted = Color(0xFF8C9BB5);
  static const Color green = Color(0xFF32D6A0);
  static const Color red = Color(0xFFFF647C);
  static const Color blue = Color(0xFF50A9FF);

  static const List<String> leaveTypes = [
    'casual', 'sick', 'emergency', 'earned', 'unpaid', 'other'
  ];

  List<Map<String, dynamic>> leaves = [];
  List<Map<String, dynamic>> employees = [];
  bool loading = false;
  String? error;
  String filter = 'all';
  String search = '';
  String selectedModule = 'Leave';
  List<Map<String, dynamic>> compOffs = [];
  List<Map<String, dynamic>> calendars = [];
  List<Map<String, dynamic>> weeklyOffs = [];
  List<Map<String, dynamic>> holidays = [];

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

  @override
  void initState() {
    super.initState();
    loadAll();
  }

  Future<List<Map<String, dynamic>>> fetchList(String path) async {
    final response = await http.get(Uri.parse('$baseUrl$path'), headers: headers)
        .timeout(const Duration(seconds: 20));
    if (response.statusCode != 200) {
      throw Exception('$path failed (${response.statusCode}): ${response.body}');
    }
    final decoded = jsonDecode(response.body);
    if (decoded is List) return asList(decoded);
    final map = asMap(decoded);
    for (final key in ['data', 'items', 'employees', 'leave_requests']) {
      if (map[key] is List) return asList(map[key]);
    }
    return [];
  }

  Future<List<Map<String, dynamic>>> fetchOptional(String path) async {
    try {
      return await fetchList(path);
    } catch (_) {
      return [];
    }
  }

  Future<void> loadAll() async {
    if (!mounted) return;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final results = await Future.wait([
        fetchList('/leave-requests/'),
        fetchList('/employees/?skip=0&limit=100'),
        fetchOptional('/comp-offs/'),
        fetchOptional('/operating-calendars/'),
        fetchOptional('/weekly-offs/'),
        fetchOptional('/public-holidays/'),
      ]);
      if (!mounted) return;
      setState(() {
        leaves = results[0];
        employees = results[1];
        compOffs = results[2];
        calendars = results[3];
        weeklyOffs = results[4];
        holidays = results[5];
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

  String employeeName(dynamic id) {
    final found = employees.where((e) => e['id']?.toString() == id?.toString()).toList();
    if (found.isEmpty) return 'Employee #$id';
    return (found.first['full_name'] ?? found.first['name'] ?? found.first['employee_id'] ?? 'Employee #$id').toString();
  }

  Future<Map<String, dynamic>> sendJson(String method, String path, Map<String, dynamic> body) async {
    final uri = Uri.parse('$baseUrl$path');
    late http.Response response;
    if (method == 'POST') {
      response = await http.post(uri, headers: headers, body: jsonEncode(body));
    } else {
      response = await http.put(uri, headers: headers, body: jsonEncode(body));
    }
    final decoded = response.body.isEmpty ? <String, dynamic>{} : asMap(jsonDecode(response.body));
    if (response.statusCode != 200 && response.statusCode != 201) {
      throw Exception(decoded['detail'] ?? response.body);
    }
    return decoded;
  }

  Future<void> submitLeave({
    required int employeeId,
    required String type,
    required DateTime start,
    required DateTime end,
    required String reason,
  }) async {
    await sendJson('POST', '/leave-requests/', {
      'employee_id': employeeId,
      'leave_type': type,
      'start_date': _dateString(start),
      'end_date': _dateString(end),
      'status': 'pending',
      'reason': reason.trim().isEmpty ? null : reason.trim(),
    });
    await loadAll();
  }

  Future<void> updateLeave(Map<String, dynamic> leave, Map<String, dynamic> updates) async {
    await sendJson('PUT', '/leave-requests/${leave['id']}', updates);
    await loadAll();
  }

  Future<void> deactivateLeave(Map<String, dynamic> leave) async {
    final response = await http.delete(
      Uri.parse('$baseUrl/leave-requests/${leave['id']}'),
      headers: headers,
    );
    final decoded = response.body.isEmpty ? <String, dynamic>{} : asMap(jsonDecode(response.body));
    if (response.statusCode != 200) {
      throw Exception(decoded['detail'] ?? response.body);
    }
    await loadAll();
  }

  String _dateString(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Color statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'approved':
        return green;
      case 'pending':
        return orange;
      case 'rejected':
        return red;
      default:
        return muted;
    }
  }

  Future<void> openApplyDialog() async {
    if (employees.isEmpty) {
      _showError('No employees found. Add an employee first.');
      return;
    }

    int? employeeId;
    String type = 'casual';
    DateTime? startDate;
    DateTime? endDate;
    final reasonController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: panel,
          title: const Text('Apply for Leave', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  DropdownButtonFormField<int>(
                    value: employeeId,
                    dropdownColor: panelLight,
                    decoration: _decoration('Employee *'),
                    items: employees.where((e) => e['id'] != null && (e['employment_status'] ?? 'active') == 'active')
                        .map((e) => DropdownMenuItem<int>(
                      value: (e['id'] as num).toInt(),
                      child: Text('${e['full_name'] ?? e['name'] ?? e['employee_id']} (ID ${e['id']})'),
                    )).toList(),
                    validator: (v) => v == null ? 'Select an employee' : null,
                    onChanged: (v) => setDialogState(() => employeeId = v),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: type,
                    dropdownColor: panelLight,
                    decoration: _decoration('Leave Type'),
                    items: leaveTypes.map((t) => DropdownMenuItem(value: t, child: Text(_capitalize(t)))).toList(),
                    onChanged: (v) => setDialogState(() => type = v ?? 'casual'),
                  ),
                  const SizedBox(height: 12),
                  _dateField(
                    label: 'Start Date *',
                    value: startDate,
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: startDate ?? DateTime.now(),
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2100),
                        builder: (context, child) => Theme(
                          data: Theme.of(context).copyWith(
                            colorScheme: const ColorScheme.dark(primary: orange, surface: panel, onSurface: Colors.white),
                          ),
                          child: child!,
                        ),
                      );
                      if (picked != null) setDialogState(() {
                        startDate = picked;
                        if (endDate != null && endDate!.isBefore(picked)) endDate = picked;
                      });
                    },
                  ),
                  const SizedBox(height: 12),
                  _dateField(
                    label: 'End Date *',
                    value: endDate,
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: endDate ?? startDate ?? DateTime.now(),
                        firstDate: startDate ?? DateTime(2020),
                        lastDate: DateTime(2100),
                        builder: (context, child) => Theme(
                          data: Theme.of(context).copyWith(
                            colorScheme: const ColorScheme.dark(primary: orange, surface: panel, onSurface: Colors.white),
                          ),
                          child: child!,
                        ),
                      );
                      if (picked != null) setDialogState(() => endDate = picked);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: reasonController,
                    maxLines: 3,
                    style: const TextStyle(color: Colors.white),
                    decoration: _decoration('Reason (optional)'),
                  ),
                  if (startDate != null && endDate != null && endDate!.isBefore(startDate!))
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text('End date cannot be before start date.', style: TextStyle(color: red, fontSize: 11)),
                      ),
                    ),
                ]),
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.pop(dialogContext), child: const Text('Cancel')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: orange, foregroundColor: Colors.white),
              onPressed: saving ? null : () async {
                if (!formKey.currentState!.validate()) return;
                if (startDate == null || endDate == null) {
                  _showError('Select both start and end dates.');
                  return;
                }
                if (endDate!.isBefore(startDate!)) {
                  _showError('End date cannot be before start date.');
                  return;
                }
                setDialogState(() => saving = true);
                try {
                  await submitLeave(
                    employeeId: employeeId!,
                    type: type,
                    start: startDate!,
                    end: endDate!,
                    reason: reasonController.text,
                  );
                  if (dialogContext.mounted) Navigator.pop(dialogContext);
                  if (mounted) _showSuccess('Leave request submitted.');
                } catch (e) {
                  setDialogState(() => saving = false);
                  if (mounted) _showError(e.toString());
                }
              },
              child: saving
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Submit Request'),
            ),
          ],
        ),
      ),
    );
    reasonController.dispose();
  }

  Future<void> changeStatus(Map<String, dynamic> leave, String status) async {
    try {
      await updateLeave(leave, {'status': status});
      if (mounted) _showSuccess('Leave marked $status.');
    } catch (e) {
      _showError(e.toString());
    }
  }

  Future<void> confirmDeactivate(Map<String, dynamic> leave) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: panel,
        title: const Text('Deactivate Leave Request?', style: TextStyle(color: Colors.white)),
        content: const Text('This request will be marked inactive, not permanently deleted.',
            style: TextStyle(color: muted)),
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
        await deactivateLeave(leave);
        if (mounted) _showSuccess('Leave request deactivated.');
      } catch (e) {
        _showError(e.toString());
      }
    }
  }

  InputDecoration _decoration(String label) => InputDecoration(
    labelText: label,
    labelStyle: const TextStyle(color: muted),
    filled: true,
    fillColor: panelLight,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
  );

  Widget _dateField({required String label, required DateTime? value, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: InputDecorator(
        decoration: _decoration(label),
        child: Row(children: [
          Expanded(
            child: Text(
              value == null ? 'Select date' : _dateString(value),
              style: TextStyle(color: value == null ? muted : Colors.white),
            ),
          ),
          const Icon(Icons.calendar_month, color: orange, size: 18),
        ]),
      ),
    );
  }

  static String _capitalize(String value) =>
      value.isEmpty ? value : '${value[0].toUpperCase()}${value.substring(1)}';

  void _showError(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text), backgroundColor: red));
  }

  void _showSuccess(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text), backgroundColor: green));
  }

  void _openExport() {
    html.window.open('$baseUrl/reports/leaves/csv', '_blank');
  }

  @override
  Widget build(BuildContext context) {
    final activeLeaves = leaves.where((l) => l['is_active'] != false).toList();
    final pending = activeLeaves.where((l) => l['status'] == 'pending').length;
    final approved = activeLeaves.where((l) => l['status'] == 'approved').length;
    final rejected = activeLeaves.where((l) => l['status'] == 'rejected').length;

    final visible = activeLeaves.where((leave) {
      final status = (leave['status'] ?? 'pending').toString().toLowerCase();
      final matchesFilter = filter == 'all' || status == filter;
      final query = search.toLowerCase();
      final matchesSearch = query.isEmpty ||
          employeeName(leave['employee_id']).toLowerCase().contains(query) ||
          leave['employee_id'].toString().contains(query) ||
          (leave['leave_type'] ?? '').toString().toLowerCase().contains(query);
      return matchesFilter && matchesSearch;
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
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(selectedModule == 'Leave' ? 'Leave Management' : selectedModule,
                      style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 5),
                  Text(_moduleSubtitle(),
                      style: const TextStyle(color: muted, fontSize: 12)),
                ]),
              ),
              IconButton(onPressed: loadAll, icon: const Icon(Icons.refresh, color: orange)),
              OutlinedButton.icon(
                onPressed: _openExport,
                style: OutlinedButton.styleFrom(foregroundColor: orange, side: BorderSide(color: orange.withOpacity(.5))),
                icon: const Icon(Icons.download, size: 17),
                label: const Text('Export CSV'),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                onPressed: openApplyDialog,
                style: ElevatedButton.styleFrom(backgroundColor: orange, foregroundColor: Colors.white),
                icon: const Icon(Icons.add),
                label: const Text('Apply Leave'),
              ),
            ]),
            const SizedBox(height: 16),
            _moduleNavigation(),
            const SizedBox(height: 16),
            if (selectedModule == 'Leave') ...[
              if (error != null) _message(error!, red),
              if (loading && leaves.isEmpty)
                const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator(color: orange))),
              _summaryGrid([
                _Summary('Total Requests', activeLeaves.length.toString(), Icons.event_note_outlined, blue),
                _Summary('Pending', pending.toString(), Icons.pending_actions, orange),
                _Summary('Approved', approved.toString(), Icons.event_available_outlined, green),
                _Summary('Rejected', rejected.toString(), Icons.event_busy_outlined, red),
              ]),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(13)),
                child: Column(children: [
                  TextField(
                    onChanged: (v) => setState(() => search = v),
                    style: const TextStyle(color: Colors.white, fontSize: 12),
                    decoration: InputDecoration(
                      hintText: 'Search employee or leave type...',
                      hintStyle: const TextStyle(color: muted, fontSize: 12),
                      prefixIcon: const Icon(Icons.search, color: muted, size: 18),
                      filled: true,
                      fillColor: panelLight,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Wrap(spacing: 8, children: [
                      _filterChip('All', 'all'),
                      _filterChip('Pending', 'pending'),
                      _filterChip('Approved', 'approved'),
                      _filterChip('Rejected', 'rejected'),
                    ]),
                  ),
                ]),
              ),
              const SizedBox(height: 14),
              if (visible.isEmpty && !loading)
                Container(
                  padding: const EdgeInsets.all(35),
                  decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(15)),
                  child: const Column(children: [
                    Icon(Icons.event_available_outlined, color: muted, size: 42),
                    SizedBox(height: 10),
                    Text('No leave requests found', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                    SizedBox(height: 5),
                    Text('Try another filter or submit a new leave request.',
                        style: TextStyle(color: muted, fontSize: 11)),
                  ]),
                )
              else
                ...visible.map(_leaveCard),
            ],
            if (selectedModule == 'Comp-Off') _buildCompOffPanel(),
            if (selectedModule == 'Calendar') _buildCalendarPanel(),
            if (selectedModule == 'Weekly Off') _buildWeeklyOffPanel(),
            if (selectedModule == 'Holidays') _buildHolidayPanel(),
          ],
        ),
      ),
    );
  }


  String _moduleSubtitle() {
    switch (selectedModule) {
      case 'Comp-Off': return 'Track earned compensatory days and approvals';
      case 'Calendar': return 'Configure brand and process operating schedules';
      case 'Weekly Off': return 'Manage employee weekly-off rules';
      case 'Holidays': return 'Maintain public, national and company holidays';
      default: return 'Review employee leave requests and manage approvals';
    }
  }

  Widget _moduleNavigation() {
    const modules = ['Leave', 'Comp-Off', 'Calendar', 'Weekly Off', 'Holidays'];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: modules.map((name) => Padding(
          padding: const EdgeInsets.only(right: 8),
          child: ChoiceChip(
            label: Text(name),
            selected: selectedModule == name,
            selectedColor: orange.withOpacity(.2),
            backgroundColor: panel,
            labelStyle: TextStyle(
              color: selectedModule == name ? orange : muted,
              fontWeight: FontWeight.w600,
              fontSize: 11,
            ),
            onSelected: (_) => setState(() => selectedModule = name),
          ),
        )).toList(),
      ),
    );
  }

  int _toInt(dynamic value) => int.tryParse(value?.toString() ?? '') ?? 0;

  Future<void> _deleteRecord(String path, String successMessage) async {
    try {
      final response = await http.delete(Uri.parse('$baseUrl$path'), headers: headers);
      if (response.statusCode != 200) {
        final body = response.body.isEmpty ? 'Request failed' : response.body;
        throw Exception(body);
      }
      await loadAll();
      if (mounted) _showSuccess(successMessage);
    } catch (e) {
      if (mounted) _showError(e.toString());
    }
  }

  Future<void> _updateRecord(String path, Map<String, dynamic> body, String message) async {
    try {
      await sendJson('PUT', path, body);
      await loadAll();
      if (mounted) _showSuccess(message);
    } catch (e) {
      if (mounted) _showError(e.toString());
    }
  }

  Widget _panelHeader(String title, String subtitle, VoidCallback onAdd) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(14)),
      child: Row(children: [
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15)),
          const SizedBox(height: 4),
          Text(subtitle, style: const TextStyle(color: muted, fontSize: 11)),
        ])),
        ElevatedButton.icon(
          onPressed: onAdd,
          style: ElevatedButton.styleFrom(backgroundColor: orange, foregroundColor: Colors.white),
          icon: const Icon(Icons.add, size: 16),
          label: const Text('Add New'),
        ),
      ]),
    );
  }

  Widget _recordCard({
    required String title,
    required String subtitle,
    required List<String> details,
    required List<Widget> actions,
    Color accent = blue,
  }) {
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: panel,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: Colors.white.withOpacity(.05)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
            const SizedBox(height: 4),
            Text(subtitle, style: const TextStyle(color: muted, fontSize: 10)),
          ])),
          ...actions,
        ]),
        if (details.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(spacing: 7, runSpacing: 7, children: details.map((d) => _detailChip(Icons.info_outline, d)).toList()),
        ],
      ]),
    );
  }

  Widget _buildCompOffPanel() {
    final active = compOffs.where((e) => e['is_active'] != false).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _panelHeader('Comp-Off Management', 'Create, review and track compensatory leave', _showCompOffDialog),
      const SizedBox(height: 12),
      _summaryGrid([
        _Summary('Total', active.length.toString(), Icons.event_note, blue),
        _Summary('Pending', active.where((e) => e['status'] == 'pending').length.toString(), Icons.pending_actions, orange),
        _Summary('Approved', active.where((e) => e['status'] == 'approved').length.toString(), Icons.check_circle_outline, green),
        _Summary('Used', active.where((e) => e['status'] == 'used').length.toString(), Icons.event_available, muted),
      ]),
      if (active.isEmpty) _message('No comp-off records found.', muted),
      ...active.map((e) => _recordCard(
        title: employeeName(e['employee_id']),
        subtitle: 'Comp-Off #${e['id']} • ${_capitalize((e['status'] ?? 'pending').toString())}',
        details: [
          'Earned: ${e['earned_date'] ?? '-'}',
          'Comp-off: ${e['comp_off_date'] ?? '-'}',
          if ((e['reason'] ?? '').toString().isNotEmpty) 'Reason: ${e['reason']}',
        ],
        accent: statusColor((e['status'] ?? '').toString()),
        actions: [
          PopupMenuButton<String>(
            color: panelLight,
            icon: const Icon(Icons.more_vert, color: muted),
            onSelected: (v) {
              if (v == 'approved' || v == 'rejected' || v == 'used' || v == 'pending') {
                _updateRecord('/comp-offs/${e['id']}', {'status': v}, 'Comp-off marked $v.');
              } else if (v == 'delete') {
                _deleteRecord('/comp-offs/${e['id']}', 'Comp-off deactivated.');
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'approved', child: Text('Approve')),
              const PopupMenuItem(value: 'rejected', child: Text('Reject')),
              const PopupMenuItem(value: 'used', child: Text('Mark Used')),
              const PopupMenuItem(value: 'pending', child: Text('Mark Pending')),
              const PopupMenuDivider(),
              const PopupMenuItem(value: 'delete', child: Text('Deactivate')),
            ],
          ),
        ],
      )),
    ]);
  }

  Future<void> _showCompOffDialog() async {
    if (employees.isEmpty) { _showError('Add an employee first.'); return; }
    int? employeeId;
    DateTime earned = DateTime.now();
    DateTime compDate = DateTime.now().add(const Duration(days: 1));
    final reason = TextEditingController();
    bool saving = false;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setD) => AlertDialog(
        backgroundColor: panel,
        title: const Text('Add Comp-Off', style: TextStyle(color: Colors.white)),
        content: SizedBox(width: 420, child: Column(mainAxisSize: MainAxisSize.min, children: [
          DropdownButtonFormField<int>(
            value: employeeId, dropdownColor: panelLight, decoration: _decoration('Employee'),
            items: employees.where((e) => e['id'] != null && (e['employment_status'] ?? 'active') == 'active')
                .map((e) => DropdownMenuItem<int>(value: _toInt(e['id']), child: Text(employeeName(e['id'])))).toList(),
            onChanged: (v) => setD(() => employeeId = v),
          ),
          const SizedBox(height: 12),
          _dateField(label: 'Earned Date', value: earned, onTap: () async {
            final d = await showDatePicker(context: ctx, initialDate: earned, firstDate: DateTime(2020), lastDate: DateTime(2100));
            if (d != null) setD(() => earned = d);
          }),
          const SizedBox(height: 12),
          _dateField(label: 'Comp-Off Date', value: compDate, onTap: () async {
            final d = await showDatePicker(context: ctx, initialDate: compDate, firstDate: DateTime(2020), lastDate: DateTime(2100));
            if (d != null) setD(() => compDate = d);
          }),
          const SizedBox(height: 12),
          TextField(controller: reason, style: const TextStyle(color: Colors.white), decoration: _decoration('Reason (optional)')),
        ])),
        actions: [
          TextButton(onPressed: saving ? null : () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: orange),
            onPressed: saving ? null : () async {
              if (employeeId == null) { _showError('Select an employee.'); return; }
              if (earned.isAfter(compDate)) { _showError('Earned date cannot be after comp-off date.'); return; }
              setD(() => saving = true);
              try {
                await sendJson('POST', '/comp-offs/', {
                  'employee_id': employeeId, 'earned_date': _dateString(earned),
                  'comp_off_date': _dateString(compDate), 'reason': reason.text.trim().isEmpty ? null : reason.text.trim(),
                });
                await loadAll();
                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted) _showSuccess('Comp-off created.');
              } catch (e) { setD(() => saving = false); _showError(e.toString()); }
            },
            child: saving ? const CircularProgressIndicator() : const Text('Save'),
          ),
        ],
      )),
    );
    reason.dispose();
  }

  Widget _buildCalendarPanel() {
    final active = calendars.where((e) => e['is_active'] != false).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _panelHeader('Operating Calendars', 'Set working days and holiday behavior for a brand or process', _showCalendarDialog),
      const SizedBox(height: 10),
      _message('Type A: 7 days + public holidays working. Type B: 7 days, public holidays off. Type C: Monday–Saturday, Sunday and public holidays off.', blue),
      if (active.isEmpty) _message('No operating calendars found.', muted),
      ...active.map((e) => _recordCard(
        title: (e['calendar_name'] ?? 'Calendar #${e['id']}').toString(),
        subtitle: 'Calendar #${e['id']} • ${e['calendar_type'] ?? '-'}',
        details: [
          'Target: ${e['brand_id'] != null ? 'Brand ${e['brand_id']}' : 'Process ${e['process_id'] ?? '-'}'}',
          'Working days: ${(e['working_weekdays'] is List ? (e['working_weekdays'] as List).join(', ') : '-')}',
          'Public holidays: ${(e['public_holidays_working'] == true) ? 'Working' : 'Off'}',
        ],
        actions: [
          IconButton(tooltip: 'Deactivate', onPressed: () => _deleteRecord('/operating-calendars/${e['id']}', 'Calendar deactivated.'), icon: const Icon(Icons.delete_outline, color: red)),
        ],
      )),
    ]);
  }

  Future<void> _showCalendarDialog() async {
    final name = TextEditingController();
    String target = 'brand';
    int? targetId;
    String type = 'type_a';
    bool saving = false;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setD) => AlertDialog(
        backgroundColor: panel,
        title: const Text('Create Operating Calendar', style: TextStyle(color: Colors.white)),
        content: SizedBox(width: 430, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, style: const TextStyle(color: Colors.white), decoration: _decoration('Calendar Name')),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: target, dropdownColor: panelLight, decoration: _decoration('Apply To'),
            items: const [DropdownMenuItem(value: 'brand', child: Text('Brand')), DropdownMenuItem(value: 'process', child: Text('Process'))],
            onChanged: (v) => setD(() { target = v ?? 'brand'; targetId = null; }),
          ),
          const SizedBox(height: 12),
          TextFormField(
            initialValue: '',
            keyboardType: TextInputType.number,
            style: const TextStyle(color: Colors.white),
            decoration: _decoration(target == 'brand' ? 'Brand ID' : 'Process ID'),
            onChanged: (v) => targetId = int.tryParse(v),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: type, dropdownColor: panelLight, decoration: _decoration('Calendar Type'),
            items: const [
              DropdownMenuItem(value: 'type_a', child: Text('Type A — 365 days, holidays working')),
              DropdownMenuItem(value: 'type_b', child: Text('Type B — 365 days, holidays off')),
              DropdownMenuItem(value: 'type_c', child: Text('Type C — Sunday and holidays off')),
            ],
            onChanged: (v) => setD(() => type = v ?? 'type_a'),
          ),
        ]))),
        actions: [
          TextButton(onPressed: saving ? null : () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: orange),
            onPressed: saving ? null : () async {
              if (name.text.trim().length < 2 || targetId == null || targetId! <= 0) { _showError('Enter a calendar name and valid target ID.'); return; }
              setD(() => saving = true);
              final body = <String, dynamic>{
                'calendar_name': name.text.trim(), 'calendar_type': type,
                'brand_id': target == 'brand' ? targetId : null,
                'process_id': target == 'process' ? targetId : null,
              };
              try {
                await sendJson('POST', '/operating-calendars/', body);
                await loadAll();
                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted) _showSuccess('Operating calendar created.');
              } catch (e) { setD(() => saving = false); _showError(e.toString()); }
            },
            child: saving ? const CircularProgressIndicator() : const Text('Create'),
          ),
        ],
      )),
    );
    name.dispose();
  }

  Widget _buildWeeklyOffPanel() {
    final active = weeklyOffs.where((e) => e['is_active'] != false).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _panelHeader('Weekly Off Rules', 'Configure recurring employee rest days', _showWeeklyOffDialog),
      if (active.isEmpty) _message('No weekly-off rules found.', muted),
      ...active.map((e) => _recordCard(
        title: employeeName(e['employee_id']),
        subtitle: 'Rule #${e['id']} • ${e['frequency_per_month'] ?? 4} days/month',
        details: [
          'Off: ${(e['weekly_off_days'] is List ? (e['weekly_off_days'] as List).join(', ') : '-')}',
          'Preferred: ${(e['preferred_days'] is List && (e['preferred_days'] as List).isNotEmpty ? (e['preferred_days'] as List).join(', ') : 'Not set')}',
          'From: ${e['effective_from'] ?? '-'} • To: ${e['effective_to'] ?? 'Ongoing'}',
        ],
        actions: [
          IconButton(tooltip: 'Deactivate', onPressed: () => _deleteRecord('/weekly-offs/${e['id']}', 'Weekly-off rule deactivated.'), icon: const Icon(Icons.delete_outline, color: red)),
        ],
      )),
    ]);
  }

  Future<void> _showWeeklyOffDialog() async {
    if (employees.isEmpty) { _showError('Add an employee first.'); return; }
    int? employeeId;
    final selectedDays = <String>{'sunday'};
    final preferredDays = <String>{};
    DateTime effectiveFrom = DateTime.now();
    DateTime? effectiveTo;
    int frequency = 4;
    bool saving = false;
    const days = ['monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday', 'sunday'];
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setD) => AlertDialog(
        backgroundColor: panel,
        title: const Text('Add Weekly-Off Rule', style: TextStyle(color: Colors.white)),
        content: SizedBox(width: 450, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          DropdownButtonFormField<int>(
            value: employeeId, dropdownColor: panelLight, decoration: _decoration('Employee'),
            items: employees.where((e) => e['id'] != null && (e['employment_status'] ?? 'active') == 'active')
                .map((e) => DropdownMenuItem<int>(value: _toInt(e['id']), child: Text(employeeName(e['id'])))).toList(),
            onChanged: (v) => setD(() => employeeId = v),
          ),
          const SizedBox(height: 10),
          const Align(alignment: Alignment.centerLeft, child: Text('Weekly off days', style: TextStyle(color: muted))),
          Wrap(children: days.map((d) => FilterChip(
            label: Text(_capitalize(d)), selected: selectedDays.contains(d),
            onSelected: (v) => setD(() { v ? selectedDays.add(d) : selectedDays.remove(d); }),
          )).toList()),
          const SizedBox(height: 8),
          const Align(alignment: Alignment.centerLeft, child: Text('Preferred days (optional)', style: TextStyle(color: muted))),
          Wrap(children: days.map((d) => FilterChip(
            label: Text(_capitalize(d)), selected: preferredDays.contains(d),
            onSelected: (v) => setD(() { v ? preferredDays.add(d) : preferredDays.remove(d); }),
          )).toList()),
          const SizedBox(height: 8),
          DropdownButtonFormField<int>(
            value: frequency, dropdownColor: panelLight, decoration: _decoration('Frequency per month'),
            items: List.generate(7, (i) => i + 1).map((n) => DropdownMenuItem(value: n, child: Text('$n'))).toList(),
            onChanged: (v) => setD(() => frequency = v ?? 4),
          ),
          const SizedBox(height: 10),
          _dateField(label: 'Effective From', value: effectiveFrom, onTap: () async {
            final d = await showDatePicker(context: ctx, initialDate: effectiveFrom, firstDate: DateTime(2020), lastDate: DateTime(2100));
            if (d != null) setD(() => effectiveFrom = d);
          }),
          const SizedBox(height: 10),
          _dateField(label: 'Effective To (optional)', value: effectiveTo, onTap: () async {
            final d = await showDatePicker(context: ctx, initialDate: effectiveTo ?? effectiveFrom, firstDate: effectiveFrom, lastDate: DateTime(2100));
            if (d != null) setD(() => effectiveTo = d);
          }),
        ]))),
        actions: [
          TextButton(onPressed: saving ? null : () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: orange),
            onPressed: saving ? null : () async {
              if (employeeId == null || selectedDays.isEmpty) { _showError('Select employee and at least one weekly off day.'); return; }
              setD(() => saving = true);
              try {
                await sendJson('POST', '/weekly-offs/', {
                  'employee_id': employeeId, 'weekly_off_days': selectedDays.toList(),
                  'frequency_per_month': frequency, 'preferred_days': preferredDays.toList(),
                  'effective_from': _dateString(effectiveFrom),
                  'effective_to': effectiveTo == null ? null : _dateString(effectiveTo!),
                  'is_active': true,
                });
                await loadAll();
                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted) _showSuccess('Weekly-off rule created.');
              } catch (e) { setD(() => saving = false); _showError(e.toString()); }
            },
            child: saving ? const CircularProgressIndicator() : const Text('Save Rule'),
          ),
        ],
      )),
    );
  }

  Widget _buildHolidayPanel() {
    final active = holidays.where((e) => e['is_active'] != false).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _panelHeader('Public Holidays', 'Manage national, regional, public and company holidays', _showHolidayDialog),
      if (active.isEmpty) _message('No public holidays found.', muted),
      ...active.map((e) => _recordCard(
        title: (e['holiday_name'] ?? 'Holiday').toString(),
        subtitle: '${e['holiday_date'] ?? '-'} • ${e['holiday_type'] ?? 'public'}',
        details: [
          if ((e['location'] ?? '').toString().isNotEmpty) 'Location: ${e['location']}',
          if (e['calendar_id'] != null) 'Calendar: ${e['calendar_id']}',
          if ((e['description'] ?? '').toString().isNotEmpty) e['description'].toString(),
        ],
        actions: [
          IconButton(tooltip: 'Deactivate', onPressed: () => _deleteRecord('/public-holidays/${e['id']}', 'Holiday deactivated.'), icon: const Icon(Icons.delete_outline, color: red)),
        ],
      )),
    ]);
  }

  Future<void> _showHolidayDialog() async {
    final name = TextEditingController();
    final location = TextEditingController();
    final description = TextEditingController();
    DateTime date = DateTime.now();
    String type = 'public';
    int? calendarId;
    bool saving = false;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setD) => AlertDialog(
        backgroundColor: panel,
        title: const Text('Add Public Holiday', style: TextStyle(color: Colors.white)),
        content: SizedBox(width: 430, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, style: const TextStyle(color: Colors.white), decoration: _decoration('Holiday Name')),
          const SizedBox(height: 10),
          _dateField(label: 'Holiday Date', value: date, onTap: () async {
            final d = await showDatePicker(context: ctx, initialDate: date, firstDate: DateTime(2020), lastDate: DateTime(2100));
            if (d != null) setD(() => date = d);
          }),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            value: type, dropdownColor: panelLight, decoration: _decoration('Holiday Type'),
            items: const [
              DropdownMenuItem(value: 'public', child: Text('Public')),
              DropdownMenuItem(value: 'national', child: Text('National')),
              DropdownMenuItem(value: 'regional', child: Text('Regional')),
              DropdownMenuItem(value: 'company', child: Text('Company')),
            ],
            onChanged: (v) => setD(() => type = v ?? 'public'),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<int?>(
            value: calendarId, dropdownColor: panelLight, decoration: _decoration('Calendar (optional)'),
            items: [
              const DropdownMenuItem<int?>(value: null, child: Text('All / no specific calendar')),
              ...calendars.where((c) => c['is_active'] != false).map((c) => DropdownMenuItem<int?>(
                value: _toInt(c['id']), child: Text('${c['calendar_name'] ?? 'Calendar'} (#${c['id']})'),
              )),
            ],
            onChanged: (v) => setD(() => calendarId = v),
          ),
          const SizedBox(height: 10),
          TextField(controller: location, style: const TextStyle(color: Colors.white), decoration: _decoration('Location (optional)')),
          const SizedBox(height: 10),
          TextField(controller: description, maxLines: 2, style: const TextStyle(color: Colors.white), decoration: _decoration('Description (optional)')),
        ]))),
        actions: [
          TextButton(onPressed: saving ? null : () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: orange),
            onPressed: saving ? null : () async {
              if (name.text.trim().length < 2) { _showError('Holiday name must contain at least 2 characters.'); return; }
              setD(() => saving = true);
              try {
                await sendJson('POST', '/public-holidays/', {
                  'holiday_name': name.text.trim(), 'holiday_date': _dateString(date),
                  'location': location.text.trim().isEmpty ? null : location.text.trim(),
                  'calendar_id': calendarId, 'holiday_type': type,
                  'description': description.text.trim().isEmpty ? null : description.text.trim(),
                  'is_active': true,
                });
                await loadAll();
                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted) _showSuccess('Public holiday added.');
              } catch (e) { setD(() => saving = false); _showError(e.toString()); }
            },
            child: saving ? const CircularProgressIndicator() : const Text('Save Holiday'),
          ),
        ],
      )),
    );
    name.dispose(); location.dispose(); description.dispose();
  }

  Widget _summaryGrid(List<_Summary> items) => LayoutBuilder(builder: (context, constraints) {
    final count = constraints.maxWidth >= 1000 ? 4 : constraints.maxWidth >= 600 ? 2 : 1;
    final width = (constraints.maxWidth - (count - 1) * 10) / count;
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: items.map((item) => SizedBox(
        width: width,
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(13)),
          child: Row(children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(color: item.color.withOpacity(.13), borderRadius: BorderRadius.circular(10)),
              child: Icon(item.icon, color: item.color, size: 19),
            ),
            const SizedBox(width: 11),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(item.title, style: const TextStyle(color: muted, fontSize: 10)),
              const SizedBox(height: 4),
              Text(item.value, style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w800)),
            ]),
          ]),
        ),
      )).toList(),
    );
  });

  Widget _filterChip(String label, String value) => ChoiceChip(
    label: Text(label),
    selected: filter == value,
    selectedColor: orange.withOpacity(.2),
    backgroundColor: panelLight,
    labelStyle: TextStyle(color: filter == value ? orange : muted, fontSize: 11),
    onSelected: (_) => setState(() => filter = value),
  );

  Widget _leaveCard(Map<String, dynamic> leave) {
    final status = (leave['status'] ?? 'pending').toString().toLowerCase();
    final color = statusColor(status);
    final active = leave['is_active'] != false;
    final start = (leave['start_date'] ?? '').toString();
    final end = (leave['end_date'] ?? '').toString();
    final days = _durationDays(start, end);

    return Container(
      margin: const EdgeInsets.only(bottom: 11),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: panel,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: Colors.white.withOpacity(.06)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          CircleAvatar(
            backgroundColor: blue.withOpacity(.14),
            child: const Icon(Icons.person_outline, color: blue),
          ),
          const SizedBox(width: 11),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(employeeName(leave['employee_id']),
                style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
            Text('Request #${leave['id']} • Employee ID: ${leave['employee_id']}',
                style: const TextStyle(color: muted, fontSize: 10)),
          ])),
          _statusChip(status.toUpperCase(), color),
          PopupMenuButton<String>(
            color: panelLight,
            onSelected: (v) {
              if (v == 'approve') changeStatus(leave, 'approved');
              if (v == 'reject') changeStatus(leave, 'rejected');
              if (v == 'pending') changeStatus(leave, 'pending');
              if (v == 'deactivate') confirmDeactivate(leave);
              if (v == 'details') _showDetails(leave);
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'details', child: Text('View Details')),
              if (status != 'approved') const PopupMenuItem(value: 'approve', child: Text('Approve')),
              if (status != 'rejected') const PopupMenuItem(value: 'reject', child: Text('Reject')),
              if (status != 'pending') const PopupMenuItem(value: 'pending', child: Text('Mark Pending')),
              const PopupMenuDivider(),
              const PopupMenuItem(value: 'deactivate', child: Text('Deactivate Request')),
            ],
            icon: const Icon(Icons.more_vert, color: muted),
          ),
        ]),
        const SizedBox(height: 13),
        Wrap(spacing: 8, runSpacing: 8, children: [
          _detailChip(Icons.category_outlined, _capitalize((leave['leave_type'] ?? 'other').toString())),
          _detailChip(Icons.calendar_month_outlined, '$start → $end'),
          _detailChip(Icons.timelapse, '$days day${days == 1 ? '' : 's'}'),
        ]),
        if ((leave['reason'] ?? '').toString().trim().isNotEmpty) ...[
          const SizedBox(height: 11),
          Text(leave['reason'].toString(), style: const TextStyle(color: muted, fontSize: 11)),
        ],
        if (status == 'pending') ...[
          const SizedBox(height: 13),
          Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => changeStatus(leave, 'rejected'),
                style: OutlinedButton.styleFrom(foregroundColor: red, side: BorderSide(color: red.withOpacity(.45))),
                icon: const Icon(Icons.close, size: 16),
                label: const Text('Reject'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: ElevatedButton.icon(
                onPressed: () => changeStatus(leave, 'approved'),
                style: ElevatedButton.styleFrom(backgroundColor: green, foregroundColor: bg),
                icon: const Icon(Icons.check, size: 16),
                label: const Text('Approve'),
              ),
            ),
          ]),
        ],
        if (!active) const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text('Inactive request', style: TextStyle(color: muted, fontSize: 10)),
        ),
      ]),
    );
  }

  int _durationDays(String start, String end) {
    try {
      final a = DateTime.parse(start);
      final b = DateTime.parse(end);
      return b.difference(a).inDays + 1;
    } catch (_) {
      return 1;
    }
  }

  Widget _detailChip(IconData icon, String text) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
    decoration: BoxDecoration(color: panelLight, borderRadius: BorderRadius.circular(9)),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, color: orange, size: 13),
      const SizedBox(width: 6),
      Text(text, style: const TextStyle(color: muted, fontSize: 10)),
    ]),
  );

  Widget _statusChip(String text, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(color: color.withOpacity(.12), borderRadius: BorderRadius.circular(20)),
    child: Text(text, style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.bold)),
  );

  Widget _message(String text, Color color) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: color.withOpacity(.1), borderRadius: BorderRadius.circular(10)),
    child: Text(text, style: TextStyle(color: color, fontSize: 11)),
  );

  void _showDetails(Map<String, dynamic> leave) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: panel,
        title: const Text('Leave Request Details', style: TextStyle(color: Colors.white)),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          _detailLine('Request ID', leave['id']),
          _detailLine('Employee', employeeName(leave['employee_id'])),
          _detailLine('Leave Type', leave['leave_type']),
          _detailLine('Start Date', leave['start_date']),
          _detailLine('End Date', leave['end_date']),
          _detailLine('Status', leave['status']),
          _detailLine('Active', leave['is_active']),
          _detailLine('Reason', leave['reason'] ?? 'Not provided'),
          _detailLine('Created At', leave['created_at'] ?? '-'),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
        ],
      ),
    );
  }

  Widget _detailLine(String label, dynamic value) => Padding(
    padding: const EdgeInsets.only(bottom: 9),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(width: 105, child: Text(label, style: const TextStyle(color: muted, fontSize: 11))),
      Expanded(child: Text(value?.toString() ?? '-', style: const TextStyle(color: Colors.white, fontSize: 11))),
    ]),
  );
}

class _Summary {
  final String title;
  final String value;
  final IconData icon;
  final Color color;
  const _Summary(this.title, this.value, this.icon, this.color);
}
