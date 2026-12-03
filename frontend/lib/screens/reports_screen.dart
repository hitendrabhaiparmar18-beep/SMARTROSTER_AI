import 'dart:convert';
import 'dart:html' as html;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
class ReportsScreen extends StatefulWidget {
  final String accessToken;
  const ReportsScreen({super.key, required this.accessToken});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  static const String baseUrl = 'http://127.0.0.1:8000';
  static const Color bg = Color(0xFF080E1C);
  static const Color panel = Color(0xFF111B30);
  static const Color panelLight = Color(0xFF192742);
  static const Color orange = Color(0xFFFF8A32);
  static const Color muted = Color(0xFF8C9BB5);
  static const Color green = Color(0xFF32D6A0);
  static const Color red = Color(0xFFFF647C);
  static const Color blue = Color(0xFF50A9FF);
  static const Color purple = Color(0xFFB69CFF);

  Map<String, dynamic> dashboard = {};
  List<Map<String, dynamic>> workload = [];
  List<Map<String, dynamic>> leaves = [];
  List<Map<String, dynamic>> rosters = [];
  Map<String, dynamic>? selectedRosterReport;
  int? selectedRosterId;
  bool loading = false;
  String? error;
  String? rosterError;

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
    return value.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<dynamic> getJson(String path) async {
    final response = await http
        .get(Uri.parse('$baseUrl$path'), headers: headers)
        .timeout(const Duration(seconds: 25));
    if (response.statusCode != 200) {
      throw Exception('$path failed (${response.statusCode}): ${response.body}');
    }
    return jsonDecode(response.body);
  }

  @override
  void initState() {
    super.initState();
    loadReports();
  }

  Future<void> loadReports() async {
    if (!mounted) return;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final results = await Future.wait([
        getJson('/dashboard/stats'),
        getJson('/reports/employees/workload'),
        getJson('/reports/leaves'),
        getJson('/rosters/'),
      ]);

      final dashboardResponse = asMap(results[0]);
      final dashboardData = asMap(dashboardResponse['dashboard']);
      final workloadResponse = asMap(results[1]);
      final leaveResponse = asMap(results[2]);
      final rosterResponse = asMap(results[3]);

      final rosterSource = rosterResponse['rosters'] ??
          rosterResponse['data'] ??
          (results[3] is List ? results[3] : []);
      final rosterList = asList(rosterSource);
      if (!mounted) return;
      setState(() {
        dashboard = dashboardData;
        workload = asList(workloadResponse['data']);
        leaves = asList(leaveResponse['data']);
        rosters = rosterList;
        loading = false;
        if (selectedRosterId == null && rosters.isNotEmpty) {
          selectedRosterId = int.tryParse('${rosters.first['id'] ?? ''}');
        }
      });
      if (selectedRosterId != null) {
        await loadRosterReport(selectedRosterId!);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        loading = false;
        error = e.toString();
      });
    }
  }

  Future<void> loadRosterReport(int id) async {
    setState(() {
      rosterError = null;
      selectedRosterReport = null;
    });
    try {
      final response = asMap(await getJson('/reports/rosters/$id'));
      if (!mounted) return;
      setState(() => selectedRosterReport = response);
    } catch (e) {
      if (!mounted) return;
      setState(() => rosterError = e.toString());
    }
  }

  Future<void> openExport(String path) async {
    try {
      final response = await http
          .get(Uri.parse('$baseUrl$path'), headers: headers)
          .timeout(const Duration(seconds: 40));
      if (response.statusCode != 200) {
        throw Exception('Export failed (${response.statusCode})');
      }

      final isExcel = path.toLowerCase().endsWith('/excel');
      final contentType = isExcel
          ? 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'
          : 'text/csv;charset=utf-8';
      final fileName = path.split('/').where((part) => part.isNotEmpty).last +
          (isExcel ? '.xlsx' : '.csv');
      final blob = html.Blob([response.bodyBytes], contentType);
      final objectUrl = html.Url.createObjectUrlFromBlob(blob);
      final anchor = html.AnchorElement(href: objectUrl)
        ..download = fileName
        ..style.display = 'none';
      html.document.body?.children.add(anchor);
      anchor.click();
      anchor.remove();
      html.Url.revokeObjectUrl(objectUrl);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Export failed: $e'),
          backgroundColor: red,
        ),
      );
    }
  }

  String value(String key, {String fallback = '0'}) {
    final v = dashboard[key];
    if (v == null) return fallback;
    if (v is num) {
      if (v.isNaN || v.isInfinite) return fallback;
      if (v == v.roundToDouble()) return v.toInt().toString();
      return v.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\\.$'), '');
    }
    final parsed = num.tryParse(v.toString());
    if (parsed != null) {
      if (parsed == parsed.roundToDouble()) return parsed.toInt().toString();
      return parsed.toString();
    }
    return v.toString();
  }

  int number(String key) => num.tryParse(value(key))?.round() ?? 0;

  String rosterLabel(Map<String, dynamic> r) {
    final month = (r['month'] as num?)?.toInt() ?? 0;
    final year = r['year']?.toString() ?? '';
    const months = [
      '', 'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December'
    ];
    final monthName = month >= 1 && month <= 12 ? months[month] : 'Month $month';
    return '$monthName $year • Roster #${r['id']}';
  }

  Color statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'published':
      case 'approved':
      case 'active':
        return green;
      case 'validated':
        return blue;
      case 'pending':
      case 'pending_approval':
        return orange;
      case 'rejected':
      case 'inactive':
        return red;
      default:
        return muted;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: bg,
      child: RefreshIndicator(
        color: orange,
        onRefresh: loadReports,
        child: ListView(
          padding: const EdgeInsets.all(22),
          children: [
            Row(children: [
              const Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Reports & Analytics',
                      style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
                  SizedBox(height: 5),
                  Text('Workforce performance, roster coverage and operational insights',
                      style: TextStyle(color: muted, fontSize: 12)),
                ]),
              ),
              IconButton(
                tooltip: 'Refresh reports',
                onPressed: loading ? null : loadReports,
                icon: const Icon(Icons.refresh, color: orange),
              ),
            ]),
            const SizedBox(height: 18),
            if (error != null)
              _message(error!, red)
            else if (loading && dashboard.isEmpty)
              const Padding(
                padding: EdgeInsets.all(45),
                child: Center(child: CircularProgressIndicator(color: orange)),
              ),
            if (dashboard.isNotEmpty) ...[
              _sectionTitle('WORKFORCE OVERVIEW'),
              _metricGrid([
                _Metric('Total Employees', value('total_employees'), Icons.people_alt_outlined, blue),
                _Metric('Active Employees', value('active_employees'), Icons.person_outline, green),
                _Metric('Available Employees', value('available_employees'), Icons.check_circle_outline, purple),
                _Metric('Unavailable Employees', value('unavailable_employees'), Icons.person_off_outlined, red),
                _Metric('Active Brands', value('total_active_brands'), Icons.business_outlined, orange),
                _Metric('Active Pods', value('total_active_pods'), Icons.groups_outlined, blue),
                _Metric('Active Processes', value('total_active_processes'), Icons.account_tree_outlined, purple),
                _Metric('Active Assignments', value('active_assignments'), Icons.assignment_turned_in_outlined, green),
              ]),
              const SizedBox(height: 22),
              _sectionTitle('ROSTER PERFORMANCE'),
              _metricGrid([
                _Metric('Total Rosters', value('total_rosters'), Icons.calendar_month_outlined, blue),
                _Metric('Generated', value('generated_rosters'), Icons.auto_awesome_outlined, purple),
                _Metric('Validated', value('validated_rosters'), Icons.verified_outlined, green),
                _Metric('Pending Approval', value('pending_approval_rosters'), Icons.pending_actions, orange),
                _Metric('Published', value('published_rosters'), Icons.publish_outlined, green),
                _Metric('Roster Assignments', value('current_roster_assignments'), Icons.assignment_outlined, blue),
                _Metric('Total Conflicts', value('total_roster_conflicts'), Icons.warning_amber_outlined, red),
                _Metric('Critical Coverage Gaps', value('critical_coverage_gaps'), Icons.report_gmailerrorred_outlined, red),
              ]),
              const SizedBox(height: 16),
              _coverageCard(),
              const SizedBox(height: 22),
              _sectionTitle('LEAVE MANAGEMENT'),
              _metricGrid([
                _Metric('Pending Requests', value('pending_leave_requests'), Icons.pending_actions, orange),
                _Metric('Approved Requests', value('approved_leave_requests'), Icons.event_available_outlined, green),
              ]),
              const SizedBox(height: 22),
            ],
            _workloadSection(),
            const SizedBox(height: 22),
            _leaveSection(),
            const SizedBox(height: 22),
            _rosterSection(),
            const SizedBox(height: 22),
            _exportSection(),
            const SizedBox(height: 28),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(String title) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Text(title,
        style: const TextStyle(color: muted, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.3)),
  );

  Widget _metricGrid(List<_Metric> metrics) {
    return LayoutBuilder(builder: (context, constraints) {
      final width = constraints.maxWidth;
      final count = width >= 1050 ? 4 : width >= 650 ? 2 : 1;
      final itemWidth = (width - (count - 1) * 12) / count;
      return Wrap(
        spacing: 12,
        runSpacing: 12,
        children: metrics.map((m) => SizedBox(
          width: itemWidth,
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: panel,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white.withOpacity(.055)),
            ),
            child: Row(children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: m.color.withOpacity(.13), borderRadius: BorderRadius.circular(11)),
                child: Icon(m.icon, color: m.color, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(m.label, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: muted, fontSize: 10)),
                const SizedBox(height: 5),
                Text(m.value, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
              ])),
            ]),
          ),
        )).toList(),
      );
    });
  }

  Widget _coverageCard() {
    final coverage = double.tryParse(value('coverage_percentage', fallback: '0')) ?? 0;
    final clamped = coverage.clamp(0.0, 100.0);
    final currentStatus = value('current_month_roster_status', fallback: 'not_generated')
        .replaceAll('_', ' ').toUpperCase();
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(15)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Expanded(child: Text('Current Month Coverage', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold))),
          _statusChip(currentStatus, statusColor(value('current_month_roster_status'))),
        ]),
        const SizedBox(height: 14),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(dashboard['coverage_percentage'] == null ? 'N/A' : '${coverage.toStringAsFixed(2)}%',
              style: const TextStyle(color: blue, fontSize: 28, fontWeight: FontWeight.w800)),
          const Spacer(),
          Text('Month ${value('current_month')} / ${value('current_year')}',
              style: const TextStyle(color: muted, fontSize: 11)),
        ]),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: dashboard['coverage_percentage'] == null ? 0 : clamped / 100,
            minHeight: 9,
            backgroundColor: panelLight,
            valueColor: const AlwaysStoppedAnimation<Color>(blue),
          ),
        ),
        const SizedBox(height: 8),
        const Text('Calculated from roster assignments and reported staffing gaps.',
            style: TextStyle(color: muted, fontSize: 10)),
      ]),
    );
  }

  Widget _statusChip(String text, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(color: color.withOpacity(.12), borderRadius: BorderRadius.circular(18)),
    child: Text(text, style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.bold)),
  );

  Widget _workloadSection() {
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(15)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Expanded(child: Text('Employee Workload', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold))),
          Text('${workload.length} employees', style: const TextStyle(color: muted, fontSize: 10)),
        ]),
        const SizedBox(height: 5),
        const Text('Roster assignments grouped by employee', style: TextStyle(color: muted, fontSize: 10)),
        const SizedBox(height: 15),
        if (workload.isEmpty)
          const Text('No workload data available.', style: TextStyle(color: muted, fontSize: 12))
        else
          ...workload.map((row) {
            final id = row['Employee ID'] ?? row['employee_id'] ?? '-';
            final count = int.tryParse((row['Total Assignments'] ?? row['total_assignments'] ?? 0).toString()) ?? 0;
            final status = row['Employment Status'] ?? row['employment_status'] ?? 'unknown';
            final availability = row['Availability Status'] ?? row['availability_status'] ?? 'unknown';
            final maxCount = workload.fold<int>(1, (p, e) {
              final v = int.tryParse((e['Total Assignments'] ?? e['total_assignments'] ?? 0).toString()) ?? 0;
              return v > p ? v : p;
            });
            return Padding(
              padding: const EdgeInsets.only(bottom: 13),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text('Employee #$id', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600))),
                  Text('$count assignments', style: const TextStyle(color: blue, fontSize: 10, fontWeight: FontWeight.bold)),
                  const SizedBox(width: 8),
                  _statusChip(status.toString().toUpperCase(), statusColor(status.toString())),
                ]),
                const SizedBox(height: 5),
                ClipRRect(
                  borderRadius: BorderRadius.circular(5),
                  child: LinearProgressIndicator(
                    value: count / maxCount,
                    minHeight: 6,
                    backgroundColor: panelLight,
                    valueColor: const AlwaysStoppedAnimation<Color>(orange),
                  ),
                ),
                const SizedBox(height: 3),
                Text('Availability: $availability', style: const TextStyle(color: muted, fontSize: 9)),
              ]),
            );
          }),
      ]),
    );
  }

  Widget _leaveSection() {
    final recent = leaves.take(8).toList();
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(15)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Expanded(child: Text('Leave Requests', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold))),
          Text('${leaves.length} records', style: const TextStyle(color: muted, fontSize: 10)),
        ]),
        const SizedBox(height: 13),
        if (recent.isEmpty)
          const Text('No leave requests found.', style: TextStyle(color: muted, fontSize: 12))
        else
          ...recent.map((leave) {
            final id = leave['Leave ID'] ?? leave['id'] ?? '-';
            final employee = leave['Employee ID'] ?? leave['employee_id'] ?? '-';
            final status = (leave['Status'] ?? leave['status'] ?? 'unknown').toString();
            final start = leave['Start Date'] ?? leave['start_date'] ?? '';
            final end = leave['End Date'] ?? leave['end_date'] ?? '';
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(color: panelLight, borderRadius: BorderRadius.circular(10)),
              child: Row(children: [
                const Icon(Icons.event_note_outlined, color: orange, size: 18),
                const SizedBox(width: 9),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Leave #$id • Employee #$employee',
                      style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
                  Text('$start to $end', style: const TextStyle(color: muted, fontSize: 9)),
                ])),
                _statusChip(status.toUpperCase(), statusColor(status)),
              ]),
            );
          }),
      ]),
    );
  }

  Widget _rosterSection() {
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(15)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Monthly Roster Report', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold)),
        const SizedBox(height: 5),
        const Text('Select a generated roster to inspect its assignments and status.',
            style: TextStyle(color: muted, fontSize: 10)),
        const SizedBox(height: 13),
        if (rosters.isEmpty)
          const Text('No rosters available.', style: TextStyle(color: muted, fontSize: 12))
        else
          DropdownButtonFormField<int>(
            value: rosters.any((r) => r['id']?.toString() == selectedRosterId?.toString())
                ? selectedRosterId
                : null,
            dropdownColor: panelLight,
            decoration: InputDecoration(
              labelText: 'Select roster',
              labelStyle: const TextStyle(color: muted),
              filled: true,
              fillColor: panelLight,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
            ),
            items: rosters.map((r) => DropdownMenuItem<int>(
              value: int.tryParse('${r['id'] ?? ''}') ?? 0,
              child: Text(rosterLabel(r), style: const TextStyle(color: Colors.white, fontSize: 12)),
            )).toList(),
            onChanged: (id) {
              if (id == null) return;
              setState(() => selectedRosterId = id);
              loadRosterReport(id);
            },
          ),
        if (rosterError != null) ...[
          const SizedBox(height: 10),
          Text(rosterError!, style: const TextStyle(color: red, fontSize: 11)),
        ],
        if (selectedRosterReport != null) ...[
          const SizedBox(height: 13),
          Row(children: [
            Expanded(child: Text(
              '${selectedRosterReport!['total_assignments'] ?? 0} assignments • ${selectedRosterReport!['roster_status'] ?? ''}',
              style: const TextStyle(color: blue, fontSize: 11, fontWeight: FontWeight.bold),
            )),
            TextButton.icon(
              onPressed: selectedRosterId == null ? null : () => openExport('/reports/rosters/$selectedRosterId/csv'),
              icon: const Icon(Icons.download, size: 15),
              label: const Text('CSV'),
            ),
            TextButton.icon(
              onPressed: selectedRosterId == null ? null : () => openExport('/reports/rosters/$selectedRosterId/excel'),
              icon: const Icon(Icons.table_view, size: 15),
              label: const Text('Excel'),
            ),
          ]),
          _rosterEntriesTable(asList(selectedRosterReport!['data'])),
        ],
      ]),
    );
  }

  Widget _rosterEntriesTable(List<Map<String, dynamic>> rows) {
    if (rows.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 10),
        child: Text('No roster entries found.', style: TextStyle(color: muted, fontSize: 11)),
      );
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        headingRowColor: WidgetStateProperty.all(panelLight),
        dataRowColor: WidgetStateProperty.all(panel),
        columns: const [
          DataColumn(label: Text('Date')),
          DataColumn(label: Text('Employee')),
          DataColumn(label: Text('Brand')),
          DataColumn(label: Text('Process')),
          DataColumn(label: Text('Status')),
        ],
        rows: rows.take(30).map((r) => DataRow(cells: [
          DataCell(Text((r['Work Date'] ?? r['work_date'] ?? '').toString())),
          DataCell(Text((r['Employee ID'] ?? r['employee_id'] ?? '').toString())),
          DataCell(Text((r['Brand ID'] ?? r['brand_id'] ?? '').toString())),
          DataCell(Text((r['Process ID'] ?? r['process_id'] ?? '').toString())),
          DataCell(Text((r['Assignment Status'] ?? r['assignment_status'] ?? '').toString())),
        ])).toList(),
      ),
    );
  }

  Widget _exportSection() {
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(15)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Export Reports', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold)),
        const SizedBox(height: 5),
        const Text('Download operational reports in CSV or Excel format.',
            style: TextStyle(color: muted, fontSize: 10)),
        const SizedBox(height: 13),
        Wrap(spacing: 9, runSpacing: 9, children: [
          _exportButton('Employee Workload CSV', Icons.download, '/reports/employees/workload/csv'),
          _exportButton('Employee Workload Excel', Icons.table_view, '/reports/employees/workload/excel'),
          _exportButton('Leave Report CSV', Icons.download, '/reports/leaves/csv'),
          _exportButton('Leave Report Excel', Icons.table_view, '/reports/leaves/excel'),
        ]),
      ]),
    );
  }

  Widget _exportButton(String label, IconData icon, String path) => OutlinedButton.icon(
    onPressed: () => openExport(path),
    style: OutlinedButton.styleFrom(
      foregroundColor: orange,
      side: BorderSide(color: orange.withOpacity(.45)),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    ),
    icon: Icon(icon, size: 16),
    label: Text(label, style: const TextStyle(fontSize: 10)),
  );

  Widget _message(String text, Color color) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: color.withOpacity(.1), borderRadius: BorderRadius.circular(10)),
    child: Text(text, style: TextStyle(color: color, fontSize: 11)),
  );
}

class _Metric {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  const _Metric(this.label, this.value, this.icon, this.color);
}
