import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class RosterPlannerScreen extends StatefulWidget {
  final String accessToken;

  const RosterPlannerScreen({
    super.key,
    required this.accessToken,
  });

  @override
  State<RosterPlannerScreen> createState() => _RosterPlannerScreenState();
}

class _RosterPlannerScreenState extends State<RosterPlannerScreen> {
  static const String baseUrl = 'http://127.0.0.1:8000';

  static const Color bg = Color(0xFF080E1C);
  static const Color panel = Color(0xFF111B30);
  static const Color panelLight = Color(0xFF192742);
  static const Color orange = Color(0xFFFF8A32);
  static const Color muted = Color(0xFF8C9BB5);
  static const Color green = Color(0xFF32D6A0);
  static const Color red = Color(0xFFFF647C);
  static const Color blue = Color(0xFF50A9FF);

  final List<String> months = const [
    'January', 'February', 'March', 'April',
    'May', 'June', 'July', 'August',
    'September', 'October', 'November', 'December',
  ];

  late int selectedMonth;
  late int selectedYear;

  bool loading = false;
  bool generating = false;
  bool validating = false;

  List<Map<String, dynamic>> rosters = [];
  Map<String, dynamic>? selectedRoster;
  List<Map<String, dynamic>> entries = [];
  List<Map<String, dynamic>> conflicts = [];

  // Lookup data used by the five roster views.
  List<Map<String, dynamic>> employees = [];
  List<Map<String, dynamic>> brands = [];
  List<Map<String, dynamic>> pods = [];
  List<Map<String, dynamic>> processes = [];

  String selectedRosterView = 'Company';
  int? selectedViewFilterId;

  String? errorMessage;
  String message = '';

  @override
  void initState() {
    super.initState();
    selectedMonth = DateTime.now().month;
    selectedYear = DateTime.now().year;
    _loadRosters();
    _loadRosterViewData();
  }

  Map<String, String> get headers => {
    'Accept': 'application/json',
    'Content-Type': 'application/json',
    'Authorization': 'Bearer ${widget.accessToken}',
  };

  Map<String, dynamic> _map(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return Map<String, dynamic>.from(value);
    return {};
  }

  List<Map<String, dynamic>> _list(dynamic value) {
    if (value is! List) return [];
    return value.map((item) => _map(item)).toList();
  }

  // List API uses `id`; detail/validation code may use `roster_id`.
  int? _rosterId(Map<String, dynamic>? roster) {
    final value = roster?['roster_id'] ?? roster?['id'];
    if (value == null) return null;
    return int.tryParse(value.toString());
  }

  String _monthName(int month) => months[month - 1];

  String _dateText(dynamic value) {
    if (value == null) return '-';
    final parsed = DateTime.tryParse(value.toString());
    if (parsed == null) return value.toString();
    return '${parsed.day.toString().padLeft(2, '0')}/'
        '${parsed.month.toString().padLeft(2, '0')}/${parsed.year}';
  }


  Future<void> _loadRosterViewData() async {
    try {
      final results = await Future.wait([
        http.get(Uri.parse('$baseUrl/employees/?skip=0&limit=500'), headers: headers)
            .timeout(const Duration(seconds: 20)),
        http.get(Uri.parse('$baseUrl/brands/'), headers: headers)
            .timeout(const Duration(seconds: 20)),
        http.get(Uri.parse('$baseUrl/pods/?skip=0&limit=500'), headers: headers)
            .timeout(const Duration(seconds: 20)),
        http.get(Uri.parse('$baseUrl/processes/'), headers: headers)
            .timeout(const Duration(seconds: 20)),
      ]);

      if (!mounted) return;
      final loadedEmployees = results[0].statusCode == 200
          ? _list(jsonDecode(results[0].body)) : <Map<String, dynamic>>[];
      final loadedBrands = results[1].statusCode == 200
          ? _list(jsonDecode(results[1].body)) : <Map<String, dynamic>>[];
      final loadedPods = results[2].statusCode == 200
          ? _list(jsonDecode(results[2].body)) : <Map<String, dynamic>>[];
      final loadedProcesses = results[3].statusCode == 200
          ? _list(jsonDecode(results[3].body)) : <Map<String, dynamic>>[];

      setState(() {
        employees = loadedEmployees;
        brands = loadedBrands;
        pods = loadedPods;
        processes = loadedProcesses;
      });
    } catch (_) {
      // Roster details remain usable by ID if a lookup endpoint is unavailable.
    }
  }

  String _lookupName(List<Map<String, dynamic>> source, dynamic id,
      List<String> nameKeys, String fallback) {
    final parsedId = int.tryParse(id?.toString() ?? '');
    if (parsedId == null) return fallback;
    for (final item in source) {
      if (int.tryParse(item['id']?.toString() ?? '') == parsedId) {
        for (final key in nameKeys) {
          final value = item[key];
          if (value != null && value.toString().trim().isNotEmpty) {
            return value.toString();
          }
        }
        return '$fallback $parsedId';
      }
    }
    return '$fallback $parsedId';
  }

  String _employeeName(dynamic id) => _lookupName(
      employees, id, ['full_name', 'employee_name', 'name'], 'Employee');
  String _brandName(dynamic id) =>
      _lookupName(brands, id, ['brand_name', 'name'], 'Brand');
  String _podName(dynamic id) =>
      _lookupName(pods, id, ['pod_name', 'name'], 'Pod');
  String _processName(dynamic id) =>
      _lookupName(processes, id, ['process_name', 'name'], 'Process');

  int? _employeePodId(dynamic employeeId) {
    final id = int.tryParse(employeeId?.toString() ?? '');
    for (final employee in employees) {
      if (int.tryParse(employee['id']?.toString() ?? '') == id) {
        return int.tryParse(employee['pod_id']?.toString() ?? '');
      }
    }
    return null;
  }

  List<Map<String, dynamic>> get _visibleEntries {
    if (selectedRosterView == 'Company' || selectedViewFilterId == null) {
      return entries;
    }
    return entries.where((entry) {
      switch (selectedRosterView) {
        case 'Pod':
          return _employeePodId(entry['employee_id']) == selectedViewFilterId;
        case 'Brand':
          return int.tryParse(entry['brand_id']?.toString() ?? '') == selectedViewFilterId;
        case 'Process':
          return int.tryParse(entry['process_id']?.toString() ?? '') == selectedViewFilterId;
        case 'Employee':
          return int.tryParse(entry['employee_id']?.toString() ?? '') == selectedViewFilterId;
        default:
          return true;
      }
    }).toList();
  }

  List<Map<String, dynamic>> get _viewFilterOptions {
    switch (selectedRosterView) {
      case 'Pod':
        return pods;
      case 'Brand':
        return brands;
      case 'Process':
        return processes;
      case 'Employee':
        return employees;
      default:
        return [];
    }
  }

  String _viewOptionLabel(Map<String, dynamic> item) {
    switch (selectedRosterView) {
      case 'Pod':
        return item['pod_name']?.toString() ?? 'Pod ${item['id']}';
      case 'Brand':
        return item['brand_name']?.toString() ?? 'Brand ${item['id']}';
      case 'Process':
        return item['process_name']?.toString() ?? 'Process ${item['id']}';
      case 'Employee':
        return item['full_name']?.toString() ??
            item['employee_name']?.toString() ??
            'Employee ${item['id']}';
      default:
        return 'All';
    }
  }

  Widget _buildRosterViewControls() {
    final options = _viewFilterOptions;
    final selectedExists = selectedViewFilterId == null ||
        options.any((item) =>
        int.tryParse(item['id']?.toString() ?? '') == selectedViewFilterId);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: panelLight,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF263653)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('ROSTER VIEW',
              style: TextStyle(color: muted, fontSize: 10,
                  fontWeight: FontWeight.bold, letterSpacing: 1.1)),
          const SizedBox(height: 9),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: ['Company', 'Pod', 'Brand', 'Process', 'Employee'].map((view) {
              final active = selectedRosterView == view;
              return ChoiceChip(
                label: Text(view),
                selected: active,
                onSelected: (_) {
                  setState(() {
                    selectedRosterView = view;
                    selectedViewFilterId = null;
                  });
                },
                selectedColor: orange.withOpacity(0.18),
                backgroundColor: bg,
                labelStyle: TextStyle(
                  color: active ? orange : muted,
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
                side: BorderSide(color: active ? orange : const Color(0xFF30405C)),
                visualDensity: VisualDensity.compact,
              );
            }).toList(),
          ),
          if (selectedRosterView != 'Company') ...[
            const SizedBox(height: 10),
            DropdownButtonFormField<int?>(
              value: selectedExists ? selectedViewFilterId : null,
              dropdownColor: panel,
              decoration: InputDecoration(
                labelText: 'Select ${selectedRosterView.toLowerCase()}',
                labelStyle: const TextStyle(color: muted, fontSize: 11),
                filled: true,
                fillColor: bg,
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(9),
                  borderSide: BorderSide.none,
                ),
              ),
              style: const TextStyle(color: Colors.white, fontSize: 12),
              items: [
                const DropdownMenuItem<int?>(
                  value: null,
                  child: Text('All'),
                ),
                ...options.map((item) => DropdownMenuItem<int?>(
                  value: int.tryParse(item['id']?.toString() ?? ''),
                  child: Text(_viewOptionLabel(item),
                      overflow: TextOverflow.ellipsis),
                )),
              ],
              onChanged: (value) => setState(() => selectedViewFilterId = value),
            ),
          ],
          const SizedBox(height: 8),
          Text(
            '${_visibleEntries.length} assignment(s) in ${selectedRosterView.toLowerCase()} view',
            style: const TextStyle(color: muted, fontSize: 10),
          ),
        ],
      ),
    );
  }

  Future<void> _loadRosters() async {
    if (!mounted) return;

    setState(() {
      loading = true;
      errorMessage = null;
    });

    try {
      final response = await http
          .get(
        Uri.parse('$baseUrl/rosters/'),
        headers: headers,
      )
          .timeout(const Duration(seconds: 20));

      final data = _map(jsonDecode(response.body));

      if (response.statusCode != 200) {
        throw Exception(data['detail'] ?? response.body);
      }

      // GET /rosters/ returns { status, total, rosters: [...] }.
      final loaded = _list(data['rosters']);

      if (!mounted) return;

      final currentId = _rosterId(selectedRoster);
      final currentStillExists = currentId != null &&
          loaded.any((item) => _rosterId(item) == currentId);

      Map<String, dynamic>? rosterToOpen;
      if (!currentStillExists && loaded.isNotEmpty) {
        // Prefer the selected month/year; otherwise show the latest roster.
        for (final item in loaded) {
          final itemMonth = int.tryParse(item['month'].toString());
          final itemYear = int.tryParse(item['year'].toString());
          if (itemMonth == selectedMonth && itemYear == selectedYear) {
            rosterToOpen = item;
            break;
          }
        }
        rosterToOpen ??= loaded.first;
      }

      setState(() {
        rosters = loaded;
        loading = false;
        if (loaded.isEmpty) {
          selectedRoster = null;
          entries = [];
          conflicts = [];
        }
      });

      // Automatically open an existing roster so the details are visible.
      final rosterId = _rosterId(rosterToOpen);
      if (rosterId != null) {
        await _loadRosterDetails(rosterId);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        loading = false;
        errorMessage = e.toString();
      });
    }
  }

  Future<void> _generateRoster() async {
    if (generating) return;

    setState(() {
      generating = true;
      message = '';
      conflicts = [];
      errorMessage = null;
    });

    try {
      final response = await http
          .post(
        Uri.parse('$baseUrl/rosters/generate'),
        headers: headers,
        body: jsonEncode({
          'month': selectedMonth,
          'year': selectedYear,
        }),
      )
          .timeout(const Duration(seconds: 45));

      final data = _map(jsonDecode(response.body));

      if (response.statusCode == 200 &&
          data['status'] == 'success') {
        final rosterId = data['roster_id'];

        setState(() {
          message = data['message']?.toString() ??
              'Roster generated successfully.';
        });

        await _loadRosters();

        if (rosterId != null) {
          await _loadRosterDetails(int.parse(rosterId.toString()));
        }
      } else if (data['status'] == 'failed') {
        setState(() {
          message = data['message']?.toString() ??
              'Roster generation failed.';
          conflicts = _list(data['conflicts']);
        });
      } else if (response.statusCode == 409) {
        // A roster for this month already exists. Refresh and open it instead
        // of showing a scary exception or attempting to create a duplicate.
        if (mounted) {
          setState(() {
            message = 'A roster already exists for this month. Loaded the existing roster.';
          });
        }
        await _loadRosters();
      } else {
        throw Exception(data['detail'] ?? response.body);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        errorMessage = e.toString();
      });
    } finally {
      if (mounted) {
        setState(() => generating = false);
      }
    }
  }

  Future<void> _loadRosterDetails(int rosterId) async {
    setState(() {
      loading = true;
      errorMessage = null;
      conflicts = [];
    });

    try {
      final response = await http
          .get(
        Uri.parse('$baseUrl/rosters/$rosterId'),
        headers: headers,
      )
          .timeout(const Duration(seconds: 20));

      final data = _map(jsonDecode(response.body));

      if (response.statusCode != 200) {
        throw Exception(data['detail'] ?? response.body);
      }

      if (!mounted) return;
      final normalized = Map<String, dynamic>.from(data);
      normalized['id'] ??= rosterId;
      normalized['roster_id'] ??= normalized['id'];
      setState(() {
        selectedRoster = normalized;
        entries = _list(data['entries'] ?? data['assignments']);
        loading = false;
        message = '';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        loading = false;
        errorMessage = e.toString();
      });
    }
  }

  Future<void> _validateRoster() async {
    if (selectedRoster == null || validating) return;

    final id = _rosterId(selectedRoster)!;

    setState(() {
      validating = true;
      conflicts = [];
      message = '';
    });

    try {
      final response = await http
          .post(
        Uri.parse('$baseUrl/rosters/$id/validate'),
        headers: headers,
      )
          .timeout(const Duration(seconds: 30));

      final data = _map(jsonDecode(response.body));

      if (response.statusCode == 200) {
        setState(() {
          message = data['message']?.toString() ?? '';
          conflicts = _list(data['conflicts']);
          if (data['roster_status'] != null) {
            selectedRoster!['status'] = data['roster_status'];
          }
        });

        await _loadRosters();
        await _loadRosterDetails(id);
        setState(() {
          message = data['message']?.toString() ?? '';
          conflicts = _list(data['conflicts']);
        });
      } else {
        throw Exception(data['detail'] ?? response.body);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => errorMessage = e.toString());
    } finally {
      if (mounted) setState(() => validating = false);
    }
  }

  Future<void> _loadConflicts() async {
    if (selectedRoster == null) return;

    final id = _rosterId(selectedRoster)!;

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/rosters/$id/conflicts'),
        headers: headers,
      );

      final data = _map(jsonDecode(response.body));

      if (response.statusCode == 200) {
        setState(() {
          conflicts = _list(data['conflicts']);
        });
      } else {
        throw Exception(data['detail'] ?? response.body);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => errorMessage = e.toString());
    }
  }

  Future<void> _updateRosterStatus(String status) async {
    if (selectedRoster == null) return;

    final id = _rosterId(selectedRoster)!;

    try {
      final response = await http.put(
        Uri.parse('$baseUrl/rosters/$id/status'),
        headers: headers,
        body: jsonEncode({'status': status}),
      );

      final data = _map(jsonDecode(response.body));

      if (response.statusCode == 200) {
        setState(() {
          message = data['message']?.toString() ??
              'Roster status updated.';
        });

        await _loadRosters();
        await _loadRosterDetails(id);
      } else {
        throw Exception(data['detail'] ?? response.body);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => errorMessage = e.toString());
    }
  }

  Future<void> _confirmStatus(String status) async {
    final action = status == 'pending_approval'
        ? 'send this roster for approval'
        : 'publish this roster';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: panel,
        title: const Text(
          'Confirm Action',
          style: TextStyle(color: Colors.white),
        ),
        content: Text(
          'Are you sure you want to $action?',
          style: const TextStyle(color: muted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: orange,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await _updateRosterStatus(status);
    }
  }

  void _showConflictsDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: panel,
        title: const Text(
          'Roster Conflicts',
          style: TextStyle(color: Colors.white),
        ),
        content: SizedBox(
          width: 500,
          child: conflicts.isEmpty
              ? const Text(
            'No conflicts found.',
            style: TextStyle(color: green),
          )
              : ListView.separated(
            shrinkWrap: true,
            itemCount: conflicts.length,
            separatorBuilder: (_, __) =>
            const Divider(color: Colors.white12),
            itemBuilder: (context, index) {
              final item = conflicts[index];
              final severity =
                  item['severity']?.toString() ?? 'Critical';

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item['type']?.toString() ??
                        'Roster conflict',
                    style: const TextStyle(
                      color: red,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    item['description']?.toString() ??
                        item['message']?.toString() ??
                        'Conflict detected',
                    style: const TextStyle(
                      color: muted,
                      fontSize: 12,
                    ),
                  ),
                  if (item['date'] != null)
                    Text(
                      'Date: ${_dateText(item['date'])}',
                      style: const TextStyle(
                        color: muted,
                        fontSize: 11,
                      ),
                    ),
                  if (item['suggested_resolution'] != null)
                    Text(
                      'Suggestion: ${item['suggested_resolution']}',
                      style: const TextStyle(
                        color: orange,
                        fontSize: 11,
                      ),
                    ),
                  Text(
                    'Severity: $severity',
                    style: const TextStyle(
                      color: red,
                      fontSize: 10,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Color _statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'published':
        return green;
      case 'validated':
        return blue;
      case 'pending_approval':
        return orange;
      default:
        return muted;
    }
  }

  String _prettyStatus(String status) {
    return status.replaceAll('_', ' ').toUpperCase();
  }

  Widget _sectionTitle(String title, String subtitle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 19,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          subtitle,
          style: const TextStyle(color: muted, fontSize: 11),
        ),
      ],
    );
  }

  Widget _panel({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: panel,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: Colors.white.withOpacity(0.07)),
      ),
      child: child,
    );
  }

  Widget _buildGenerator() {
    final existingForPeriod = rosters.any((roster) =>
    int.tryParse(roster['month'].toString()) == selectedMonth &&
        int.tryParse(roster['year'].toString()) == selectedYear);

    return _panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: orange.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.auto_awesome,
                  color: orange,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'AI Roster Generator',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'Powered by Google OR-Tools CP-SAT',
                      style: TextStyle(color: muted, fontSize: 10),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.bolt, color: orange),
            ],
          ),
          const SizedBox(height: 22),
          const Text(
            'SELECT ROSTER PERIOD',
            style: TextStyle(
              color: muted,
              fontSize: 10,
              letterSpacing: 1.3,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<int>(
                  value: selectedMonth,
                  dropdownColor: panelLight,
                  decoration: InputDecoration(
                    labelText: 'Month',
                    labelStyle: const TextStyle(color: muted),
                    filled: true,
                    fillColor: panelLight,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(11),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  items: List.generate(
                    12,
                        (index) => DropdownMenuItem(
                      value: index + 1,
                      child: Text(months[index]),
                    ),
                  ),
                  onChanged: generating
                      ? null
                      : (value) {
                    if (value != null) {
                      setState(() => selectedMonth = value);
                    }
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<int>(
                  value: selectedYear,
                  dropdownColor: panelLight,
                  decoration: InputDecoration(
                    labelText: 'Year',
                    labelStyle: const TextStyle(color: muted),
                    filled: true,
                    fillColor: panelLight,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(11),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  items: List.generate(
                    6,
                        (index) => DateTime.now().year + index,
                  )
                      .map(
                        (year) => DropdownMenuItem(
                      value: year,
                      child: Text(year.toString()),
                    ),
                  )
                      .toList(),
                  onChanged: generating
                      ? null
                      : (value) {
                    if (value != null) {
                      setState(() => selectedYear = value);
                    }
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 17),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton.icon(
              onPressed: (generating || existingForPeriod) ? null : _generateRoster,
              style: ElevatedButton.styleFrom(
                backgroundColor: orange,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(11),
                ),
              ),
              icon: generating
                  ? const SizedBox(
                width: 17,
                height: 17,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
                  : const Icon(Icons.auto_awesome),
              label: Text(
                generating
                    ? 'GENERATING ROSTER...'
                    : existingForPeriod
                    ? 'ROSTER ALREADY GENERATED'
                    : 'GENERATE MONTHLY ROSTER',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.5,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'The AI engine checks active employees, resource assignments, '
                'weekly offs, approved leaves, comp-offs and staffing needs.',
            style: TextStyle(
              color: muted,
              fontSize: 10,
              height: 1.5,
            ),
          ),
          if (existingForPeriod) ...[
            const SizedBox(height: 8),
            const Text(
              'A roster already exists for this period. Select it below to view or manage it.',
              style: TextStyle(color: green, fontSize: 10),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildRosterList() {
    return _panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Generated Rosters',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Refresh',
                onPressed: _loadRosters,
                icon: const Icon(Icons.refresh, color: orange),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (loading && rosters.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: CircularProgressIndicator(color: orange),
              ),
            )
          else if (rosters.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: Text(
                  'No rosters generated yet.',
                  style: TextStyle(color: muted),
                ),
              ),
            )
          else
            ...rosters.map((roster) {
              final id = roster['id'];
              final month = (roster['month'] as num?)?.toInt() ?? 1;
              final year = roster['year']?.toString() ?? '';
              final status = roster['status']?.toString() ?? 'generated';
              final selected = _rosterId(selectedRoster)?.toString() ==
                  id?.toString();

              return Container(
                margin: const EdgeInsets.only(bottom: 9),
                decoration: BoxDecoration(
                  color: selected ? panelLight : bg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: selected
                        ? orange.withOpacity(0.5)
                        : Colors.white.withOpacity(0.05),
                  ),
                ),
                child: ListTile(
                  onTap: id == null
                      ? null
                      : () => _loadRosterDetails(int.parse(id.toString())),
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFF263B60),
                    child: Icon(
                      Icons.calendar_month,
                      color: blue,
                    ),
                  ),
                  title: Text(
                    '${_monthName(month)} $year',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                  subtitle: Text(
                    'Roster ID: ${id ?? '-'}',
                    style: const TextStyle(color: muted, fontSize: 10),
                  ),
                  trailing: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: _statusColor(status).withOpacity(0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      _prettyStatus(status),
                      style: TextStyle(
                        color: _statusColor(status),
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }


  Future<void> _editRosterEntry({Map<String, dynamic>? entry}) async {
    if (selectedRoster == null) return;
    final isEditing = entry != null;
    final dateController = TextEditingController(
      text: isEditing
          ? (entry['date'] ?? entry['work_date'] ?? '').toString().substring(0, 10)
          : '${selectedRoster!['year']}-${selectedRoster!['month'].toString().padLeft(2, '0')}-01',
    );
    final employeeController = TextEditingController(
      text: isEditing ? (entry['employee_id'] ?? '').toString() : '',
    );
    final brandController = TextEditingController(
      text: isEditing ? (entry['brand_id'] ?? '').toString() : '',
    );
    final processController = TextEditingController(
      text: isEditing ? (entry['process_id'] ?? '').toString() : '',
    );
    final formKey = GlobalKey<FormState>();

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: panel,
        title: Text(
          isEditing ? 'Edit Assignment' : 'Add Assignment',
          style: const TextStyle(color: Colors.white),
        ),
        content: SizedBox(
          width: 420,
          child: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _entryField(dateController, 'Work date (YYYY-MM-DD)', date: true),
                  _entryField(employeeController, 'Employee ID'),
                  _entryField(brandController, 'Brand ID'),
                  _entryField(processController, 'Process ID'),
                  const SizedBox(height: 8),
                  const Text(
                    'Employee must have an active assignment for the selected brand and process.',
                    style: TextStyle(color: muted, fontSize: 11),
                  ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: orange),
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(dialogContext, true);
              }
            },
            child: Text(isEditing ? 'Save Changes' : 'Add'),
          ),
        ],
      ),
    );

    if (result == true) {
      final payload = {
        'work_date': dateController.text.trim(),
        'employee_id': int.parse(employeeController.text.trim()),
        'brand_id': int.parse(brandController.text.trim()),
        'process_id': int.parse(processController.text.trim()),
      };
      final id = _rosterId(selectedRoster);
      final entryId = entry?['id'];
      try {
        final response = isEditing
            ? await http.put(
          Uri.parse('$baseUrl/rosters/$id/entries/$entryId'),
          headers: headers,
          body: jsonEncode(payload),
        )
            : await http.post(
          Uri.parse('$baseUrl/rosters/$id/entries'),
          headers: headers,
          body: jsonEncode(payload),
        );
        final data = _map(jsonDecode(response.body));
        if (response.statusCode != 200 && response.statusCode != 201) {
          throw Exception(data['detail'] ?? response.body);
        }
        if (!mounted) return;
        setState(() {
          message = data['message']?.toString() ??
              (isEditing ? 'Assignment updated.' : 'Assignment added.');
          errorMessage = null;
        });
        await _loadRosterDetails(id!);
        await _loadConflicts();
      } catch (e) {
        if (!mounted) return;
        setState(() => errorMessage = e.toString());
      }
    }

    dateController.dispose();
    employeeController.dispose();
    brandController.dispose();
    processController.dispose();
  }

  Widget _entryField(
      TextEditingController controller,
      String label, {
        bool date = false,
      }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextFormField(
        controller: controller,
        style: const TextStyle(color: Colors.white),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: const TextStyle(color: muted, fontSize: 12),
          filled: true,
          fillColor: bg,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        ),
        validator: (value) {
          final text = value?.trim() ?? '';
          if (text.isEmpty) return 'Required';
          if (date) {
            if (DateTime.tryParse(text) == null) return 'Use YYYY-MM-DD';
          } else if (int.tryParse(text) == null || int.parse(text) <= 0) {
            return 'Enter a valid positive ID';
          }
          return null;
        },
      ),
    );
  }


  Future<void> _smartConflictResolution(Map<String, dynamic> entry) async {
    if (selectedRoster == null) return;

    final rosterId = _rosterId(selectedRoster);
    final entryId = int.tryParse(entry['id']?.toString() ?? '');
    if (rosterId == null || entryId == null) return;

    if (selectedRoster?['status']?.toString() == 'published') {
      setState(() => errorMessage = 'Published rosters cannot be edited.');
      return;
    }

    try {
      setState(() {
        errorMessage = null;
        message = 'Finding eligible backup employees...';
      });

      final suggestionsResponse = await http.get(
        Uri.parse(
          '$baseUrl/rosters/$rosterId/entries/$entryId/backup-suggestions',
        ),
        headers: headers,
      ).timeout(const Duration(seconds: 25));

      final suggestionsData = _map(jsonDecode(suggestionsResponse.body));
      if (suggestionsResponse.statusCode != 200) {
        throw Exception(
          suggestionsData['detail'] ?? suggestionsResponse.body,
        );
      }

      final suggestions = _list(suggestionsData['suggestions']);
      if (!mounted) return;
      setState(() => message = '');

      if (suggestions.isEmpty) {
        await showDialog<void>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            backgroundColor: panel,
            title: const Text(
              'No Backup Employee Found',
              style: TextStyle(color: Colors.white),
            ),
            content: const Text(
              'No eligible backup employee is available for this assignment.',
              style: TextStyle(color: muted),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Close'),
              ),
            ],
          ),
        );
        return;
      }

      final selectedCandidate = await showDialog<Map<String, dynamic>>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: panel,
          title: const Text(
            'Backup Employee Suggestions',
            style: TextStyle(color: Colors.white),
          ),
          content: SizedBox(
            width: 480,
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: suggestions.length,
              separatorBuilder: (_, __) =>
              const Divider(color: Colors.white12),
              itemBuilder: (context, index) {
                final candidate = suggestions[index];
                final name = candidate['employee_name']?.toString() ??
                    'Employee ${candidate['employee_id']}';
                final remaining =
                    candidate['remaining_capacity']?.toString() ?? '-';
                final workload =
                    candidate['current_daily_workload']?.toString() ?? '-';
                final maximum =
                    candidate['maximum_daily_workload']?.toString() ?? '-';

                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    backgroundColor: orange.withOpacity(0.15),
                    child: const Icon(Icons.person, color: orange),
                  ),
                  title: Row(
                    children: [
                      Expanded(
                        child: Text(
                          name,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      if (candidate['recommended'] == true)
                        const Text(
                          'RECOMMENDED',
                          style: TextStyle(
                            color: green,
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                    ],
                  ),
                  subtitle: Text(
                    'Daily workload: $workload/$maximum • Remaining: $remaining',
                    style: const TextStyle(color: muted, fontSize: 10),
                  ),
                  trailing: const Icon(
                    Icons.chevron_right,
                    color: orange,
                  ),
                  onTap: () => Navigator.pop(
                    dialogContext,
                    candidate,
                  ),
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
          ],
        ),
      );

      if (selectedCandidate == null || !mounted) return;

      final proposedEmployeeId = int.tryParse(
        selectedCandidate['employee_id']?.toString() ?? '',
      );
      if (proposedEmployeeId == null) {
        throw Exception('Selected backup employee has an invalid ID.');
      }

      setState(() => message = 'Analyzing roster impact...');

      final impactResponse = await http.post(
        Uri.parse(
          '$baseUrl/rosters/$rosterId/entries/$entryId/impact-analysis',
        ),
        headers: headers,
        body: jsonEncode({
          'proposed_employee_id': proposedEmployeeId,
        }),
      ).timeout(const Duration(seconds: 25));

      final impactData = _map(jsonDecode(impactResponse.body));
      if (impactResponse.statusCode != 200) {
        throw Exception(impactData['detail'] ?? impactResponse.body);
      }

      if (!mounted) return;
      setState(() => message = '');

      final eligible = impactData['eligible'] == true;
      final blockers = impactData['blockers'] is List
          ? (impactData['blockers'] as List)
          .map((item) => item.toString())
          .toList()
          : <String>[];
      final impact = _map(impactData['impact']);
      final change = _map(impactData['change']);
      final toEmployee = _map(change['to_employee']);
      final newEmployeeName = toEmployee['name']?.toString() ??
          selectedCandidate['employee_name']?.toString() ??
          'Selected employee';

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: panel,
          title: Row(
            children: [
              Icon(
                eligible ? Icons.analytics_outlined : Icons.warning_amber,
                color: eligible ? green : red,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  eligible ? 'Impact Analysis' : 'Replacement Blocked',
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Replace ${_employeeName(entry['employee_id'])} with $newEmployeeName?',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Process staffing: ${impact['process_staff_before'] ?? '-'} → ${impact['process_staff_after'] ?? '-'}',
                    style: const TextStyle(color: muted, fontSize: 12),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    'Minimum required staff: ${impact['minimum_required_staff'] ?? '-'}',
                    style: const TextStyle(color: muted, fontSize: 12),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    'Backup employee workload: '
                        '${impact['proposed_employee_daily_workload_before'] ?? '-'} → '
                        '${impact['proposed_employee_daily_workload_after'] ?? '-'} / '
                        '${impact['proposed_employee_daily_workload_limit'] ?? '-'}',
                    style: const TextStyle(color: muted, fontSize: 12),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    'Current conflicts: ${impact['current_total_conflicts'] ?? '-'} • '
                        'Projected: ${impact['projected_total_conflicts'] ?? '-'}',
                    style: const TextStyle(color: muted, fontSize: 12),
                  ),
                  if (blockers.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    const Text(
                      'BLOCKERS',
                      style: TextStyle(
                        color: red,
                        fontWeight: FontWeight.bold,
                        fontSize: 10,
                      ),
                    ),
                    const SizedBox(height: 5),
                    ...blockers.map(
                          (blocker) => Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          '• $blocker',
                          style: const TextStyle(
                            color: red,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Text(
                    eligible
                        ? 'This is a preview. Confirm to apply the employee replacement.'
                        : 'This replacement cannot be applied because one or more rules are not satisfied.',
                    style: TextStyle(
                      color: eligible ? green : red,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            if (eligible)
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: orange,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Confirm Replacement'),
              ),
          ],
        ),
      );

      if (confirmed != true || !mounted) return;

      final workDate =
      (entry['work_date'] ?? entry['date'] ?? '').toString();
      if (workDate.isEmpty) {
        throw Exception('Roster entry work date is missing.');
      }

      final updateResponse = await http.put(
        Uri.parse(
          '$baseUrl/rosters/$rosterId/entries/$entryId',
        ),
        headers: headers,
        body: jsonEncode({
          'work_date': workDate.substring(0, 10),
          'employee_id': proposedEmployeeId,
          'brand_id': int.parse(entry['brand_id'].toString()),
          'process_id': int.parse(entry['process_id'].toString()),
        }),
      ).timeout(const Duration(seconds: 25));

      final updateData = _map(jsonDecode(updateResponse.body));
      if (updateResponse.statusCode != 200) {
        throw Exception(updateData['detail'] ?? updateResponse.body);
      }

      if (!mounted) return;
      setState(() {
        message = updateData['message']?.toString() ??
            'Backup employee assigned successfully.';
        errorMessage = null;
      });

      await _loadRosterDetails(rosterId);
      await _loadConflicts();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        message = '';
        errorMessage = e.toString();
      });
    }
  }

  Future<void> _deleteRosterEntry(Map<String, dynamic> entry) async {
    final id = _rosterId(selectedRoster);
    final entryId = entry['id'];
    if (id == null || entryId == null) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: panel,
        title: const Text('Remove Assignment', style: TextStyle(color: Colors.white)),
        content: const Text(
          'Are you sure you want to remove this roster assignment?',
          style: TextStyle(color: muted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: red),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      final response = await http.delete(
        Uri.parse('$baseUrl/rosters/$id/entries/$entryId'),
        headers: headers,
      );
      final data = _map(jsonDecode(response.body));
      if (response.statusCode != 200) {
        throw Exception(data['detail'] ?? response.body);
      }
      if (!mounted) return;
      setState(() {
        message = data['message']?.toString() ?? 'Assignment removed.';
        errorMessage = null;
      });
      await _loadRosterDetails(id);
      await _loadConflicts();
    } catch (e) {
      if (!mounted) return;
      setState(() => errorMessage = e.toString());
    }
  }

  // Loads and displays the audit trail for the selected roster.
  Future<void> _showAuditHistory() async {
    final rosterId = _rosterId(selectedRoster);
    if (rosterId == null) return;

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/rosters/$rosterId/audit-history'),
        headers: headers,
      ).timeout(const Duration(seconds: 25));

      final data = _map(jsonDecode(response.body));
      if (response.statusCode != 200) {
        throw Exception(data['detail'] ?? response.body);
      }

      // Accept the common response wrappers used by paginated APIs.
      final dynamic rawLogs = data['logs'] ??
          data['audit_logs'] ??
          data['history'] ??
          data['items'] ??
          data['results'] ??
          data['entries'] ??
          (data['data'] is List ? data['data'] : null);
      final logs = rawLogs is List
          ? _list(rawLogs)
          : (data.isEmpty ? <Map<String, dynamic>>[] : <Map<String, dynamic>>[]);

      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: panel,
          title: Row(
            children: [
              const Icon(Icons.history, color: orange),
              const SizedBox(width: 9),
              const Expanded(
                child: Text(
                  'Roster Audit History',
                  style: TextStyle(color: Colors.white, fontSize: 17),
                ),
              ),
              Text(
                '${logs.length}',
                style: const TextStyle(color: muted, fontSize: 12),
              ),
            ],
          ),
          content: SizedBox(
            width: 560,
            child: logs.isEmpty
                ? const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Text(
                'No audit history is available for this roster yet.',
                style: TextStyle(color: muted),
              ),
            )
                : ListView.separated(
              shrinkWrap: true,
              itemCount: logs.length,
              separatorBuilder: (_, __) =>
              const Divider(color: Colors.white12, height: 18),
              itemBuilder: (context, index) {
                final log = logs[index];
                final event = (log['event_type'] ??
                    log['action'] ??
                    log['event'] ??
                    log['event_name'] ??
                    'Roster updated')
                    .toString()
                    .replaceAll('_', ' ');
                final actor = (log['actor_name'] ??
                    log['user_name'] ??
                    log['actor_email'] ??
                    log['email'] ??
                    log['actor_id'] ??
                    'System')
                    .toString();
                final timestamp = log['created_at'] ??
                    log['timestamp'] ??
                    log['occurred_at'];
                final details = log['description'] ??
                    log['message'] ??
                    log['details'] ??
                    log['metadata'];

                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: orange.withOpacity(0.13),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.edit_note,
                        color: orange,
                        size: 19,
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            event.toUpperCase(),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'By: $actor',
                            style: const TextStyle(
                              color: muted,
                              fontSize: 10,
                            ),
                          ),
                          if (timestamp != null) ...[
                            const SizedBox(height: 3),
                            Text(
                              timestamp.toString().replaceFirst('T', ' '),
                              style: const TextStyle(
                                color: muted,
                                fontSize: 10,
                              ),
                            ),
                          ],
                          if (details != null) ...[
                            const SizedBox(height: 5),
                            Text(
                              details is Map || details is List
                                  ? jsonEncode(details)
                                  : details.toString(),
                              style: const TextStyle(
                                color: Color(0xFFB5C1D5),
                                fontSize: 10,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => errorMessage = 'Could not load audit history: $e');
    }
  }

  Widget _buildRosterDetails() {
    if (selectedRoster == null) {
      return _panel(
        child: const Column(
          children: [
            Icon(
              Icons.event_note_rounded,
              color: muted,
              size: 38,
            ),
            SizedBox(height: 10),
            Text(
              'Select a roster to view details',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: 5),
            Text(
              'Generate a new roster or select one from the list.',
              textAlign: TextAlign.center,
              style: TextStyle(color: muted, fontSize: 11),
            ),
          ],
        ),
      );
    }

    final status = selectedRoster!['status']?.toString() ?? 'generated';
    final rosterId = _rosterId(selectedRoster);

    return _panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Roster Details',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: _statusColor(status).withOpacity(0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  _prettyStatus(status),
                  style: TextStyle(
                    color: _statusColor(status),
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.end,
            children: [
              OutlinedButton.icon(
                onPressed: _showAuditHistory,
                icon: const Icon(Icons.history, size: 16),
                label: const Text('Audit History'),
              ),
              OutlinedButton.icon(
                onPressed: status == 'published' ? null : () => _editRosterEntry(),
                icon: const Icon(Icons.add, size: 16),
                label: const Text('Add Assignment'),
              ),
            ],
          ),
          Text(
            '${_monthName((selectedRoster!['month'] as num).toInt())} '
                '${selectedRoster!['year']}  •  ID: $rosterId',
            style: const TextStyle(color: muted, fontSize: 11),
          ),
          const SizedBox(height: 15),
          Row(
            children: [
              _statBox('Assignments', entries.length.toString(), blue),
              const SizedBox(width: 9),
              _statBox('Conflicts', conflicts.length.toString(), red),
            ],
          ),
          const SizedBox(height: 17),
          _buildRosterViewControls(),
          const SizedBox(height: 13),
          const Text(
            'ROSTER ASSIGNMENTS',
            style: TextStyle(
              color: muted,
              fontSize: 10,
              letterSpacing: 1.2,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 9),
          if (_visibleEntries.isEmpty)
            const Text(
              'No assignments found.',
              style: TextStyle(color: muted, fontSize: 11),
            )
          else
            ..._visibleEntries.map((entry) {
              return Container(
                margin: const EdgeInsets.only(bottom: 7),
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.person_outline,
                      color: blue,
                      size: 18,
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _employeeName(entry['employee_id']),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${_dateText(entry['date'])}  •  ${_brandName(entry['brand_id'])}',
                            style: const TextStyle(
                              color: muted,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      _processName(entry['process_id']),
                      style: const TextStyle(
                        color: orange,
                        fontSize: 10,
                      ),
                    ),
                    if (status != 'published') ...[
                      IconButton(
                        tooltip: 'Smart conflict resolution',
                        visualDensity: VisualDensity.compact,
                        onPressed: () => _smartConflictResolution(entry),
                        icon: const Icon(
                          Icons.auto_fix_high,
                          color: orange,
                          size: 17,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Edit assignment',
                        visualDensity: VisualDensity.compact,
                        onPressed: () => _editRosterEntry(entry: entry),
                        icon: const Icon(Icons.edit_outlined, color: blue, size: 17),
                      ),
                      IconButton(
                        tooltip: 'Remove assignment',
                        visualDensity: VisualDensity.compact,
                        onPressed: () => _deleteRosterEntry(entry),
                        icon: const Icon(Icons.delete_outline, color: red, size: 17),
                      ),
                    ],
                  ],
                ),
              );
            }),
          const SizedBox(height: 17),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: validating ? null : _validateRoster,
                icon: validating
                    ? const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
                    : const Icon(Icons.fact_check_outlined, size: 16),
                label: const Text('Validate'),
              ),
              OutlinedButton.icon(
                onPressed: _loadConflicts,
                icon: const Icon(Icons.warning_amber, size: 16),
                label: const Text('Conflicts'),
              ),
              if (status == 'validated')
                ElevatedButton.icon(
                  onPressed: () => _confirmStatus('pending_approval'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: orange,
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.send, size: 15),
                  label: const Text('Send for Approval'),
                ),
              if (status == 'pending_approval')
                ElevatedButton.icon(
                  onPressed: () => _confirmStatus('published'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: green,
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.publish, size: 15),
                  label: const Text('Publish'),
                ),
            ],
          ),
          if (conflicts.isNotEmpty) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _showConflictsDialog,
                icon: const Icon(Icons.warning_amber, color: red),
                label: Text(
                  'View ${conflicts.length} Conflict(s)',
                  style: const TextStyle(color: red),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _statBox(String title, String value, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: TextStyle(
                color: color,
                fontSize: 22,
                fontWeight: FontWeight.w900,
              ),
            ),
            Text(
              title,
              style: const TextStyle(color: muted, fontSize: 10),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNotice() {
    if (errorMessage == null && message.isEmpty) {
      return const SizedBox.shrink();
    }

    final isError = errorMessage != null;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: (isError ? red : green).withOpacity(0.10),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(
          color: (isError ? red : green).withOpacity(0.25),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isError ? Icons.error_outline : Icons.check_circle_outline,
            color: isError ? red : green,
            size: 18,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              errorMessage ?? message,
              style: TextStyle(
                color: isError ? red : green,
                fontSize: 11,
              ),
            ),
          ),
          IconButton(
            onPressed: () {
              setState(() {
                errorMessage = null;
                message = '';
              });
            },
            icon: const Icon(Icons.close, size: 16, color: muted),
            constraints: const BoxConstraints(),
            padding: EdgeInsets.zero,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: bg,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 1050;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _sectionTitle(
                  'AI Roster Planner',
                  'Intelligent monthly workforce scheduling',
                ),
                const SizedBox(height: 20),
                _buildNotice(),
                _buildGenerator(),
                const SizedBox(height: 18),
                if (wide)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: _buildRosterList()),
                      const SizedBox(width: 15),
                      Expanded(child: _buildRosterDetails()),
                    ],
                  )
                else ...[
                  _buildRosterList(),
                  const SizedBox(height: 15),
                  _buildRosterDetails(),
                ],
                const SizedBox(height: 25),
                const Center(
                  child: Text(
                    'SMARTROSTER AI • OPTIMIZED WORKFORCE SCHEDULING',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(0xFF52617B),
                      fontSize: 9,
                      letterSpacing: 1.2,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}