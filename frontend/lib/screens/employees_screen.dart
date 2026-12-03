
import 'dart:convert';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

const Color _bg = Color(0xFF080D1B);
const Color _surface = Color(0xFF121D33);
const Color _orange = Color(0xFFFF8A24);
const Color _purple = Color(0xFFA78BFA);
const Color _blue = Color(0xFF55B7FF);
const Color _green = Color(0xFF35D6A0);
const Color _muted = Color(0xFF91A0BA);

class Employee {
  final int id;
  final String employeeId;
  final String name;
  final String email;
  final String designation;
  final String phone;
  final String status;
  final String availability;
  final int workload;
  final int podId;

  const Employee({
    required this.id,
    required this.employeeId,
    required this.name,
    required this.email,
    required this.designation,
    required this.phone,
    required this.status,
    required this.availability,
    required this.workload,
    required this.podId,
  });

  factory Employee.fromJson(Map<String, dynamic> json) {
    return Employee(
      id: (json['id'] as num?)?.toInt() ?? 0,
      employeeId: json['employee_id']?.toString() ?? '',
      name: json['full_name']?.toString() ?? 'Unknown',
      email: json['email']?.toString() ?? '',
      designation: json['designation']?.toString() ?? 'Employee',
      phone: json['contact_number']?.toString() ?? '',
      status: json['employment_status']?.toString() ?? 'active',
      availability: json['availability_status']?.toString() ?? 'available',
      workload: (json['max_daily_workload'] as num?)?.toInt() ?? 1,
      podId: (json['pod_id'] as num?)?.toInt() ?? 0,
    );
  }
}

class EmployeesScreen extends StatefulWidget {
  final String? accessToken;

  const EmployeesScreen({
    super.key,
    this.accessToken,
  });

  @override
  State<EmployeesScreen> createState() => _EmployeesScreenState();
}

class _EmployeesScreenState extends State<EmployeesScreen> {
  static const String baseUrl = 'http://127.0.0.1:8000';

  final TextEditingController _searchController = TextEditingController();

  List<Employee> _employees = [];
  bool _loading = false;
  String? _error;
  String _filter = 'All';

  final List<Employee> _demoEmployees = const [
    Employee(
      id: 1,
      employeeId: 'EMP001',
      name: 'Rahul Patel',
      email: 'rahul@example.com',
      designation: 'Senior Support Executive',
      phone: '9876543210',
      status: 'active',
      availability: 'available',
      workload: 1,
      podId: 1,
    ),
    Employee(
      id: 2,
      employeeId: 'EMP002',
      name: 'Nikunj',
      email: 'hitendrabhaiparmar18@gmail.com',
      designation: 'Customer Support',
      phone: '9328002188',
      status: 'active',
      availability: 'available',
      workload: 1,
      podId: 1,
    ),
    Employee(
      id: 3,
      employeeId: 'EMP003',
      name: 'Amit Shah',
      email: 'amit@example.com',
      designation: 'Customer Support Executive',
      phone: '9876500000',
      status: 'active',
      availability: 'available',
      workload: 1,
      podId: 1,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _loadEmployees();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadEmployees() async {
    if (widget.accessToken == null || widget.accessToken!.isEmpty) {
      setState(() {
        _employees = _demoEmployees;
        _error = null;
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/employees/?skip=0&limit=100'),
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer ${widget.accessToken}',
        },
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body) as List;

        setState(() {
          _employees = decoded
              .map((item) => Employee.fromJson(
            Map<String, dynamic>.from(item),
          ))
              .toList();
        });
      } else {
        throw Exception(
          'API Error ${response.statusCode}: ${response.body}',
        );
      }
    } catch (e) {
      setState(() {
        _error = e.toString();
      });
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  List<Employee> get _filteredEmployees {
    final query = _searchController.text.toLowerCase();

    return _employees.where((employee) {
      final matchesSearch =
          employee.name.toLowerCase().contains(query) ||
              employee.email.toLowerCase().contains(query) ||
              employee.employeeId.toLowerCase().contains(query);

      final matchesFilter = switch (_filter) {
        'Available' => employee.availability.toLowerCase() == 'available',
        'Unavailable' =>
        employee.availability.toLowerCase() != 'available',
        'Inactive' => employee.status.toLowerCase() != 'active',
        _ => true,
      };

      return matchesSearch && matchesFilter;
    }).toList();
  }

  Future<void> _addEmployee() async {

    final formKey = GlobalKey<FormState>();
    final idController = TextEditingController();
    final nameController = TextEditingController();
    final emailController = TextEditingController();
    final phoneController = TextEditingController();
    final designationController = TextEditingController();

    int podId = 1;

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return Dialog(
              backgroundColor: Colors.transparent,
              insetPadding: const EdgeInsets.all(18),
              child: _GlassPanel(
                padding: const EdgeInsets.all(24),
                child: Form(
                  key: formKey,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Create Employee',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 23,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Add a new member to your workforce.',
                          style: TextStyle(color: _muted),
                        ),
                        const SizedBox(height: 22),
                        _FormField(
                          controller: idController,
                          label: 'Employee ID',
                          hint: 'EMP004',
                        ),
                        _FormField(
                          controller: nameController,
                          label: 'Full name',
                          hint: 'Employee name',
                        ),
                        _FormField(
                          controller: emailController,
                          label: 'Email address',
                          hint: 'name@example.com',
                        ),
                        _FormField(
                          controller: phoneController,
                          label: 'Contact number',
                          hint: '9876500000',
                        ),
                        _FormField(
                          controller: designationController,
                          label: 'Designation',
                          hint: 'Support Executive',
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'Pod ID',
                          style: TextStyle(color: _muted),
                        ),
                        const SizedBox(height: 8),
                        DropdownButtonFormField<int>(
                          value: podId,
                          dropdownColor: _surface,
                          style: const TextStyle(color: Colors.white),
                          decoration: _inputDecoration('Select pod'),
                          items: [1, 2, 3, 4, 5]
                              .map(
                                (id) => DropdownMenuItem(
                              value: id,
                              child: Text('Pod $id'),
                            ),
                          )
                              .toList(),
                          onChanged: (value) {
                            if (value != null) {
                              setDialogState(() => podId = value);
                            }
                          },
                        ),
                        const SizedBox(height: 24),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () =>
                                    Navigator.pop(dialogContext, false),
                                child: const Text('Cancel'),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: _orange,
                                  foregroundColor: Colors.white,
                                ),
                                onPressed: () {
                                  if (formKey.currentState!.validate()) {
                                    Navigator.pop(dialogContext, true);
                                  }
                                },
                                child: const Text('Create'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    if (result != true || !mounted) return;

    try {
      final response = await http.post(
        Uri.parse('$baseUrl/employees/'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${widget.accessToken}',
        },
        body: jsonEncode({
          'employee_id': idController.text.trim(),
          'full_name': nameController.text.trim(),
          'email': emailController.text.trim(),
          'contact_number': phoneController.text.trim(),
          'designation': designationController.text.trim(),
          'pod_id': podId,
          'employment_status': 'active',
          'joining_date': DateTime.now().toIso8601String().split('T').first,
          'weekly_off_config': {
            'days': ['Sunday'],
          },
          'availability_status': 'available',
          'max_daily_workload': 1,
          'assigned_brands': [],
          'assigned_processes': [],
        }),
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode == 201) {
        _showMessage('Employee created successfully!');
        await _loadEmployees();
      } else {
        _showMessage('Could not create employee: ${response.body}');
      }
    } catch (e) {
      _showMessage('Request failed: $e');
    } finally {
      idController.dispose();
      nameController.dispose();
      emailController.dispose();
      phoneController.dispose();
      designationController.dispose();
    }
  }

  Future<void> _editEmployee(Employee employee) async {
    final nameController = TextEditingController(text: employee.name);
    final emailController = TextEditingController(text: employee.email);
    final phoneController = TextEditingController(text: employee.phone);
    final designationController = TextEditingController(text: employee.designation);
    final formKey = GlobalKey<FormState>();

    try {
      final result = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: _surface,
          title: const Text('Edit Employee', style: TextStyle(color: Colors.white)),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _FormField(controller: nameController, label: 'Full name', hint: 'Employee name'),
                  _FormField(controller: emailController, label: 'Email address', hint: 'name@example.com'),
                  _FormField(controller: phoneController, label: 'Contact number', hint: '9876500000'),
                  _FormField(controller: designationController, label: 'Designation', hint: 'Support Executive'),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _orange, foregroundColor: Colors.white),
              onPressed: () {
                if (formKey.currentState!.validate()) Navigator.pop(dialogContext, true);
              },
              child: const Text('Save Changes'),
            ),
          ],
        ),
      );

      if (result != true || !mounted) return;
      final response = await http.put(
        Uri.parse('$baseUrl/employees/${employee.id}'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${widget.accessToken}',
        },
        body: jsonEncode({
          'full_name': nameController.text.trim(),
          'email': emailController.text.trim(),
          'contact_number': phoneController.text.trim(),
          'designation': designationController.text.trim(),
        }),
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        _showMessage('Employee updated successfully!');
        await _loadEmployees();
      } else {
        _showMessage('Update failed: ${response.body}');
      }
    } catch (e) {
      _showMessage('Request failed: $e');
    } finally {
      nameController.dispose();
      emailController.dispose();
      phoneController.dispose();
      designationController.dispose();
    }
  }

  Future<void> _deactivateEmployee(Employee employee) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _surface,
        title: const Text('Deactivate Employee?', style: TextStyle(color: Colors.white)),
        content: Text('Are you sure you want to deactivate ${employee.name}?', style: const TextStyle(color: _muted)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Deactivate'),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;
    try {
      final response = await http.delete(
        Uri.parse('$baseUrl/employees/${employee.id}'),
        headers: {'Authorization': 'Bearer ${widget.accessToken}'},
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        _showMessage('Employee deactivated successfully!');
        await _loadEmployees();
      } else {
        _showMessage('Deactivation failed: ${response.body}');
      }
    } catch (e) {
      _showMessage('Request failed: $e');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: _surface,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final available = _employees
        .where((e) => e.availability.toLowerCase() == 'available')
        .length;
    final active =
        _employees.where((e) => e.status.toLowerCase() == 'active').length;

    return Scaffold(
      backgroundColor: _bg,
      body: Stack(
        children: [
          const Positioned(
            top: -140,
            right: -100,
            child: _GlowOrb(color: _purple, size: 330),
          ),
          const Positioned(
            bottom: -170,
            left: -120,
            child: _GlowOrb(color: _orange, size: 300),
          ),
          SafeArea(
            child: RefreshIndicator(
              color: _orange,
              backgroundColor: _surface,
              onRefresh: _loadEmployees,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(24, 25, 24, 40),
                    sliver: SliverList(
                      delegate: SliverChildListDelegate([
                        _buildHeader(),
                        const SizedBox(height: 28),
                        _buildHero(),
                        const SizedBox(height: 26),
                        _buildStats(active, available),
                        const SizedBox(height: 32),
                        _buildDirectoryHeader(),
                        const SizedBox(height: 16),
                        _buildSearch(),
                        const SizedBox(height: 14),
                        _buildFilters(),
                        const SizedBox(height: 20),
                        if (_loading)
                          const Center(
                            child: Padding(
                              padding: EdgeInsets.all(40),
                              child: CircularProgressIndicator(
                                color: _orange,
                              ),
                            ),
                          )
                        else if (_error != null)
                          _buildError()
                        else if (_filteredEmployees.isEmpty)
                            _buildEmpty()
                          else
                            _buildEmployeeGrid(),
                        const SizedBox(height: 24),
                        _buildInsight(),
                      ]),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [_orange, Color(0xFFFFB45C)],
            ),
            borderRadius: BorderRadius.circular(15),
            boxShadow: [
              BoxShadow(
                color: _orange.withOpacity(.28),
                blurRadius: 22,
              ),
            ],
          ),
          child: const Icon(
            Icons.groups_rounded,
            color: Colors.white,
            size: 25,
          ),
        ),
        const SizedBox(width: 13),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'EMPLOYEE UNIVERSE',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.3,
                  fontSize: 16,
                ),
              ),
              SizedBox(height: 3),
              Text(
                'Your people. Your power.',
                style: TextStyle(color: _muted, fontSize: 11),
              ),
            ],
          ),
        ),
        _IconGlassButton(
          icon: Icons.refresh_rounded,
          onTap: _loadEmployees,
        ),
      ],
    );
  }

  Widget _buildHero() {
    return _GlassPanel(
      padding: const EdgeInsets.all(25),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: _orange.withOpacity(.13),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(
                      color: _orange.withOpacity(.3),
                    ),
                  ),
                  child: const Text(
                    '✦ WORKFORCE COMMAND CENTER',
                    style: TextStyle(
                      color: _orange,
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1,
                    ),
                  ),
                ),
                const SizedBox(height: 17),
                const Text(
                  'Meet your\npower team.',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 30,
                    height: 1.1,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -.8,
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'One space to discover, manage and empower your workforce.',
                  style: TextStyle(
                    color: _muted,
                    fontSize: 12,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 20),
                ElevatedButton.icon(
                  onPressed: _addEmployee,
                  icon: const Icon(Icons.add_rounded, size: 19),
                  label: const Text('Add Employee'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _orange,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 17,
                      vertical: 14,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          const _HeroGraphic(),
        ],
      ),
    );
  }

  Widget _buildStats(int active, int available) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 570;
        final stats = [
          _StatData(
            title: 'TOTAL PEOPLE',
            value: '${_employees.length}',
            icon: Icons.groups_rounded,
            color: _blue,
          ),
          _StatData(
            title: 'ACTIVE',
            value: '$active',
            icon: Icons.bolt_rounded,
            color: _green,
          ),
          _StatData(
            title: 'AVAILABLE',
            value: '$available',
            icon: Icons.check_circle_rounded,
            color: _purple,
          ),
        ];

        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: stats.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: compact ? 1 : 3,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            mainAxisExtent: 105,
          ),
          itemBuilder: (context, index) {
            final stat = stats[index];

            return _GlassPanel(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    width: 43,
                    height: 43,
                    decoration: BoxDecoration(
                      color: stat.color.withOpacity(.13),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(stat.icon, color: stat.color),
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          stat.title,
                          style: const TextStyle(
                            color: _muted,
                            fontSize: 9,
                            letterSpacing: 1,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          stat.value,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.trending_up_rounded,
                    color: stat.color.withOpacity(.7),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildDirectoryHeader() {
    return Row(
      children: [
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'The people space',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                ),
              ),
              SizedBox(height: 5),
              Text(
                'Discover your workforce.',
                style: TextStyle(color: _muted, fontSize: 12),
              ),
            ],
          ),
        ),
        Text(
          '${_filteredEmployees.length} MEMBERS',
          style: const TextStyle(
            color: _orange,
            fontSize: 10,
            fontWeight: FontWeight.bold,
            letterSpacing: 1,
          ),
        ),
      ],
    );
  }

  Widget _buildSearch() {
    return TextField(
      controller: _searchController,
      onChanged: (_) => setState(() {}),
      style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
        hintText: 'Search name, email or employee ID...',
        hintStyle: const TextStyle(color: _muted, fontSize: 12),
        prefixIcon: const Icon(Icons.search_rounded, color: _muted),
        filled: true,
        fillColor: _surface.withOpacity(.75),
        contentPadding: const EdgeInsets.symmetric(vertical: 17),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: Colors.white.withOpacity(.07)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: _orange),
        ),
      ),
    );
  }

  Widget _buildFilters() {
    final filters = ['All', 'Available', 'Unavailable', 'Inactive'];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: filters.map((filter) {
          final selected = _filter == filter;

          return Padding(
            padding: const EdgeInsets.only(right: 9),
            child: ChoiceChip(
              label: Text(filter),
              selected: selected,
              onSelected: (_) => setState(() => _filter = filter),
              selectedColor: _orange.withOpacity(.2),
              backgroundColor: _surface,
              labelStyle: TextStyle(
                color: selected ? _orange : _muted,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
              side: BorderSide(
                color: selected
                    ? _orange.withOpacity(.55)
                    : Colors.white.withOpacity(.08),
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(30),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildEmployeeGrid() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth > 1050
            ? 3
            : constraints.maxWidth > 620
            ? 2
            : 1;

        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: _filteredEmployees.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: 15,
            mainAxisSpacing: 15,
            mainAxisExtent: 350,
          ),
          itemBuilder: (context, index) {
            final employee = _filteredEmployees[index];
            return _EmployeeCard(
              employee: employee,
              index: index,
              onEdit: () => _editEmployee(employee),
              onDeactivate: () => _deactivateEmployee(employee),
            );
          },
        );
      },
    );
  }

  Widget _buildError() {
    return _GlassPanel(
      padding: const EdgeInsets.all(25),
      child: Column(
        children: [
          const Icon(Icons.cloud_off_rounded, color: Colors.redAccent, size: 35),
          const SizedBox(height: 12),
          const Text(
            'Could not load employees',
            style: TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _error!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: _muted, fontSize: 11),
          ),
          const SizedBox(height: 15),
          OutlinedButton.icon(
            onPressed: _loadEmployees,
            icon: const Icon(Icons.refresh),
            label: const Text('Try again'),
          ),
        ],
      ),
    );
  }

  Widget _buildEmpty() {
    return const _GlassPanel(
      padding: EdgeInsets.all(35),
      child: Column(
        children: [
          Icon(Icons.person_search_rounded, color: _purple, size: 42),
          SizedBox(height: 12),
          Text(
            'No members found',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
          SizedBox(height: 6),
          Text(
            'Try another search or filter.',
            style: TextStyle(color: _muted, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildInsight() {
    return _GlassPanel(
      padding: const EdgeInsets.all(19),
      child: Row(
        children: [
          Container(
            height: 43,
            width: 43,
            decoration: BoxDecoration(
              color: _purple.withOpacity(.14),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.auto_awesome, color: _purple),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Workforce intelligence',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Your workforce overview updates when employee data is refreshed.',
                  style: TextStyle(
                    color: _muted,
                    fontSize: 11,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EmployeeCard extends StatelessWidget {
  final Employee employee;
  final int index;
  final VoidCallback onEdit;
  final VoidCallback onDeactivate;

  const _EmployeeCard({
    required this.employee,
    required this.index,
    required this.onEdit,
    required this.onDeactivate,
  });

  static const List<String> _officeImages = [
    'assets/employees/office_male_1.png',
    'assets/employees/office_female_1.png',
    'assets/employees/office_male_2.png',
    'assets/employees/office_male_3.png',
    'assets/employees/office_male_4.png',
  ];

  @override
  Widget build(BuildContext context) {
    final colors = [_orange, _purple, _blue, _green];
    final color = colors[index % colors.length];
    final available = employee.availability.toLowerCase() == 'available';
    final active = employee.status.toLowerCase() == 'active';
    final image = _officeImages[index % _officeImages.length];

    return Container(
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(.22)),
        boxShadow: [
          BoxShadow(color: color.withOpacity(.08), blurRadius: 22, offset: const Offset(0, 9)),
          const BoxShadow(color: Colors.black26, blurRadius: 15, offset: Offset(0, 8)),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 158,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(
                  image,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stack) => Container(
                    color: color.withOpacity(.12),
                    child: Center(child: Icon(Icons.person_rounded, size: 62, color: color)),
                  ),
                ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.black26, Colors.transparent, Colors.black54],
                    ),
                  ),
                ),
                Positioned(
                  top: 10,
                  right: 10,
                  child: _StatusPill(
                    label: available ? 'AVAILABLE' : 'UNAVAILABLE',
                    color: available ? _green : _orange,
                  ),
                ),
                Positioned(
                  left: 13,
                  bottom: 11,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(.45),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.white24),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.business_center_rounded, color: Colors.white, size: 12),
                        SizedBox(width: 5),
                        Text('OFFICE WORKSPACE', style: TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.bold, letterSpacing: .8)),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  top: 2,
                  left: 2,
                  child: PopupMenuButton<String>(
                    icon: const Icon(Icons.more_horiz_rounded, color: Colors.white, shadows: [Shadow(color: Colors.black87, blurRadius: 8)]),
                    color: _surface,
                    onSelected: (value) {
                      if (value == 'edit') onEdit();
                      if (value == 'deactivate') onDeactivate();
                    },
                    itemBuilder: (context) => [
                      const PopupMenuItem(value: 'edit', child: Row(children: [Icon(Icons.edit, color: _blue, size: 18), SizedBox(width: 9), Text('Edit Employee')])),
                      if (active)
                        const PopupMenuItem(value: 'deactivate', child: Row(children: [Icon(Icons.person_off, color: Colors.redAccent, size: 18), SizedBox(width: 9), Text('Deactivate')])),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(15, 12, 15, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(employee.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900)),
                      ),
                      const SizedBox(width: 7),
                      _StatusPill(label: active ? 'ACTIVE' : 'INACTIVE', color: active ? _green : Colors.redAccent),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text('${employee.employeeId}  •  ${employee.designation}', maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: _muted, fontSize: 10)),
                  const SizedBox(height: 10),
                  Divider(color: Colors.white.withOpacity(.08), height: 1),
                  const SizedBox(height: 9),
                  _InfoLine(icon: Icons.alternate_email_rounded, text: employee.email),
                  const SizedBox(height: 7),
                  Row(
                    children: [
                      Expanded(child: _InfoLine(icon: Icons.groups_rounded, text: 'Pod ${employee.podId}')),
                      const SizedBox(width: 8),
                      Text('WORKLOAD ${employee.workload}', style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.bold)),
                    ],
                  ),
                  const Spacer(),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: LinearProgressIndicator(
                      value: (employee.workload / 5).clamp(0.0, 1.0),
                      minHeight: 4,
                      backgroundColor: Colors.white.withOpacity(.07),
                      valueColor: AlwaysStoppedAnimation<Color>(color),
                    ),
                  ),
                  const SizedBox(height: 9),
                  Row(
                    children: [
                      Expanded(child: Text(employee.phone.isEmpty ? 'Phone not provided' : employee.phone,
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _muted, fontSize: 9))),
                      _MiniAction(icon: Icons.edit_rounded, color: _blue, onTap: onEdit),
                      if (active) ...[
                        const SizedBox(width: 7),
                        _MiniAction(icon: Icons.person_off_rounded, color: Colors.redAccent, onTap: onDeactivate),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  final String label;
  final Color color;
  const _StatusPill({required this.label, required this.color});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
    decoration: BoxDecoration(color: color.withOpacity(.16), borderRadius: BorderRadius.circular(20), border: Border.all(color: color.withOpacity(.55))),
    child: Text(label, style: TextStyle(color: color, fontSize: 8, fontWeight: FontWeight.w900, letterSpacing: .4)),
  );
}

class _MiniAction extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  const _MiniAction({required this.icon, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) => Material(
    color: color.withOpacity(.12),
    borderRadius: BorderRadius.circular(9),
    child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(9), child: Padding(
      padding: const EdgeInsets.all(7), child: Icon(icon, color: color, size: 15),
    )),
  );
}

class _Avatar extends StatelessWidget {
  final String name;
  final Color color;

  const _Avatar({required this.name, required this.color});

  @override
  Widget build(BuildContext context) {
    final initials = name
        .trim()
        .split(' ')
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part[0].toUpperCase())
        .join();

    return Container(
      height: 55,
      width: 55,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          colors: [color.withOpacity(.9), color.withOpacity(.25)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: color.withOpacity(.65), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(.22),
            blurRadius: 18,
          ),
        ],
      ),
      child: Center(
        child: Text(
          initials.isEmpty ? '?' : initials,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  final IconData icon;
  final String text;

  const _InfoLine({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 14, color: _muted),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            text.isEmpty ? 'Not provided' : text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: _muted, fontSize: 10),
          ),
        ),
      ],
    );
  }
}

class _GlassPanel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const _GlassPanel({
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: _surface.withOpacity(.78),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: Colors.white.withOpacity(.10),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(.20),
                blurRadius: 24,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }
}

class _GlowOrb extends StatelessWidget {
  final Color color;
  final double size;

  const _GlowOrb({required this.color, required this.size});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ImageFiltered(
        imageFilter: ImageFilter.blur(sigmaX: 65, sigmaY: 65),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color.withOpacity(.12),
          ),
        ),
      ),
    );
  }
}

class _HeroGraphic extends StatelessWidget {
  const _HeroGraphic();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 115,
      height: 145,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 100,
            height: 100,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  _orange.withOpacity(.25),
                  _purple.withOpacity(.04),
                  Colors.transparent,
                ],
              ),
            ),
          ),
          const Icon(
            Icons.hub_rounded,
            size: 75,
            color: _orange,
            shadows: [
              Shadow(color: _orange, blurRadius: 28),
            ],
          ),
          const Positioned(
            top: 7,
            right: 10,
            child: Icon(Icons.auto_awesome, color: _purple, size: 20),
          ),
          const Positioned(
            bottom: 17,
            left: 6,
            child: Icon(Icons.circle, color: _blue, size: 10),
          ),
          const Positioned(
            bottom: 12,
            right: 9,
            child: Icon(Icons.circle, color: _green, size: 8),
          ),
        ],
      ),
    );
  }
}

class _IconGlassButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _IconGlassButton({
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withOpacity(.06),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white.withOpacity(.1)),
          ),
          child: Icon(icon, color: Colors.white, size: 19),
        ),
      ),
    );
  }
}

class _StatData {
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  const _StatData({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });
}

class _FormField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String hint;

  const _FormField({
    required this.controller,
    required this.label,
    required this.hint,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: _muted,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 7),
          TextFormField(
            controller: controller,
            style: const TextStyle(color: Colors.white, fontSize: 13),
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'This field is required';
              }
              if (label == 'Email address' &&
                  !RegExp(r'^[^@]+@[^@]+\.[^@]+$').hasMatch(value.trim())) {
                return 'Enter a valid email';
              }
              return null;
            },
            decoration: _inputDecoration(hint),
          ),
        ],
      ),
    );
  }
}

InputDecoration _inputDecoration(String hint) {
  return InputDecoration(
    hintText: hint,
    hintStyle: const TextStyle(color: _muted, fontSize: 12),
    filled: true,
    fillColor: _bg.withOpacity(.55),
    contentPadding: const EdgeInsets.symmetric(
      horizontal: 14,
      vertical: 13,
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: Colors.white.withOpacity(.08)),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: _orange),
    ),
    errorStyle: const TextStyle(fontSize: 10),
  );
}