import 'package:flutter/material.dart';
import 'services/dashboard_service.dart';
import 'screens/employees_screen.dart';
import 'screens/login_screen.dart';
import 'screens/roster_planner_screen.dart';
import 'screens/pods_screen.dart';
import 'screens/assignments_screen.dart';
import 'screens/reports_screen.dart';
import 'screens/leave_management_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/overview_screen.dart';

void main() {
  runApp(const SmartRosterApp());
}

const Color bg = Color(0xFF080E1C);
const Color panel = Color(0xFF111B30);
const Color panelLight = Color(0xFF192742);
const Color orange = Color(0xFFFF8A32);
const Color muted = Color(0xFF8C9BB5);
const Color green = Color(0xFF32D6A0);
const Color red = Color(0xFFFF647C);

class SmartRosterApp extends StatelessWidget {
  const SmartRosterApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'SMARTROSTER AI',
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: bg,
        fontFamily: 'Roboto',
        colorScheme: const ColorScheme.dark(
          primary: orange,
          surface: panel,
        ),
        useMaterial3: true,
      ),
      home: Builder(
        builder: (context) {
          return LoginScreen(
            onLogin: (token) {
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(
                  builder: (_) => DashboardScreen(
                    accessToken: token,
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class DashboardScreen extends StatefulWidget {
  final String accessToken;

  const DashboardScreen({
    super.key,
    required this.accessToken,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int selectedIndex = 0;
  bool sidebarExpanded = true;

  late Future<Map<String, dynamic>> _dashboardFuture;

  @override
  void initState() {
    super.initState();
    _dashboardFuture = DashboardService().fetchDashboard();
  }

  void _refreshDashboard() {
    setState(() {
      _dashboardFuture = DashboardService().fetchDashboard(
        forceRefresh: true,
      );
    });
  }

  final List<String> menuItems = [
    'Overview',
    'Employees',
    'Roster Planner',
    'Pods & Teams',
    'Assignments',
    'Leave Management',
    'Reports & Analytics',
    'Settings',
  ];

  final List<IconData> menuIcons = [
    Icons.grid_view_rounded,
    Icons.people_alt_rounded,
    Icons.calendar_month_rounded,
    Icons.groups_rounded,
    Icons.assignment_turned_in_rounded,
    Icons.event_busy_rounded,
    Icons.analytics_rounded,
    Icons.settings_rounded,
  ];

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isMobile = width < 750;

    return Scaffold(
      drawer: isMobile
          ? Drawer(
        backgroundColor: panel,
        child: SafeArea(child: _buildSidebar(true)),
      )
          : null,
      body: Row(
        children: [
          if (!isMobile) _buildSidebar(false),
          Expanded(
            child: Column(
              children: [
                _buildTopBar(context, isMobile),

                Expanded(
                  child: selectedIndex == 0
                      ? _buildOverview()
                      : selectedIndex == 1
                      ? EmployeesScreen(
                    accessToken: widget.accessToken,
                  )
                      : selectedIndex == 2
                      ? RosterPlannerScreen(
                    accessToken: widget.accessToken,
                  )
                      : selectedIndex == 3
                      ? PodsScreen(
                    accessToken: widget.accessToken,
                  )
                      : selectedIndex == 4
                      ? AssignmentsScreen(
                    accessToken: widget.accessToken,
                  )
                      : selectedIndex == 5
                      ? LeaveManagementScreen(
                    accessToken: widget.accessToken,
                  )
                      : selectedIndex == 6
                      ? ReportsScreen(
                    accessToken: widget.accessToken,
                  )
                      : selectedIndex == 7
                      ? SettingsScreen(
                    accessToken: widget.accessToken,
                  )
                      : _buildSectionPage(menuItems[selectedIndex]),
                ),

              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSidebar(bool mobile) {
    return Container(
      margin: EdgeInsets.symmetric(vertical: mobile ? 0 : 10),
      width: mobile ? double.infinity : (sidebarExpanded ? 250 : 82),
      decoration: BoxDecoration(
        color: const Color(0xFF0D172A),
        borderRadius: BorderRadius.only(
          topRight: Radius.circular(mobile ? 0 : 24),
          bottomRight: Radius.circular(mobile ? 0 : 24),
        ),
        border: Border.all(color: Colors.white.withOpacity(0.055)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.18),
            blurRadius: 22,
            offset: const Offset(5, 0),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 25, 12, 30),
            child: Row(
              children: [
                Container(
                  width: 43,
                  height: 43,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [orange, Color(0xFFFFB45E)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: orange.withOpacity(0.3),
                        blurRadius: 18,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.auto_awesome_rounded,
                    color: Colors.white,
                    size: 25,
                  ),
                ),
                if (sidebarExpanded || mobile) ...[
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'SMARTROSTER',
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 15,
                            letterSpacing: 1.1,
                          ),
                        ),
                        Text(
                          'AI WORKFORCE',
                          style: TextStyle(
                            color: orange,
                            fontSize: 9,
                            letterSpacing: 2,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (sidebarExpanded || mobile)
            const Padding(
              padding: EdgeInsets.fromLTRB(22, 0, 0, 12),
              child: Text(
                'WORKSPACE',
                style: TextStyle(
                  color: muted,
                  fontSize: 10,
                  letterSpacing: 2,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              itemCount: menuItems.length,
              itemBuilder: (context, index) {
                final selected = selectedIndex == index;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      setState(() => selectedIndex = index);
                      if (mobile) Navigator.pop(context);
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 13,
                        vertical: 14,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        gradient: selected
                            ? LinearGradient(
                          colors: [
                            orange.withOpacity(0.23),
                            orange.withOpacity(0.06),
                          ],
                        )
                            : null,
                        border: selected
                            ? Border.all(color: orange.withOpacity(0.3))
                            : Border.all(color: Colors.transparent),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            menuIcons[index],
                            color: selected ? orange : muted,
                            size: 20,
                          ),
                          if (sidebarExpanded || mobile) ...[
                            const SizedBox(width: 13),
                            Expanded(
                              child: Text(
                                menuItems[index],
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: selected
                                      ? FontWeight.bold
                                      : FontWeight.w500,
                                  color: selected
                                      ? Colors.white
                                      : const Color(0xFFADB9CD),
                                ),
                              ),
                            ),
                            if (index == 5)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: red.withOpacity(0.16),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Text(
                                  '3',
                                  style: TextStyle(
                                    color: red,
                                    fontSize: 10,
                                  ),
                                ),
                              ),
                          ],
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          if (sidebarExpanded || mobile)
            Container(
              margin: const EdgeInsets.all(13),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF202F4C), Color(0xFF111B30)],
                ),
                borderRadius: BorderRadius.circular(15),
                border: Border.all(color: Colors.white.withOpacity(0.08)),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.auto_awesome, color: orange, size: 22),
                  SizedBox(height: 10),
                  Text(
                    'AI Assistant',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                  SizedBox(height: 5),
                  Text(
                    'Your workforce, intelligently managed.',
                    style: TextStyle(color: muted, fontSize: 10),
                  ),
                ],
              ),
            ),
          if (!mobile)
            IconButton(
              tooltip: sidebarExpanded ? 'Collapse sidebar' : 'Expand sidebar',
              onPressed: () {
                setState(() => sidebarExpanded = !sidebarExpanded);
              },
              icon: Icon(
                sidebarExpanded
                    ? Icons.keyboard_double_arrow_left
                    : Icons.keyboard_double_arrow_right,
                color: muted,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTopBar(BuildContext context, bool isMobile) {
    return Container(
      height: 76,
      padding: const EdgeInsets.symmetric(horizontal: 22),
      decoration: BoxDecoration(
        color: bg,
        border: Border(
          bottom: BorderSide(color: Colors.white.withOpacity(0.06)),
        ),
      ),
      child: Row(
        children: [
          if (isMobile)
            Builder(
              builder: (context) => IconButton(
                onPressed: () => Scaffold.of(context).openDrawer(),
                icon: const Icon(Icons.menu_rounded),
              ),
            ),
          Expanded(
            child: Text(
              selectedIndex == 0 ? 'Dashboard Overview' : menuItems[selectedIndex],
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 17,
              ),
            ),
          ),
          if (!isMobile)
            Container(
              width: 230,
              height: 39,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: panel,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: Colors.white.withOpacity(0.07)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.search, size: 18, color: muted),
                  SizedBox(width: 9),
                  Text(
                    'Search anything...',
                    style: TextStyle(color: muted, fontSize: 11),
                  ),
                  Spacer(),
                  Text(
                    '⌘ K',
                    style: TextStyle(color: muted, fontSize: 10),
                  ),
                ],
              ),
            ),
          const SizedBox(width: 12),
          _topIcon(Icons.notifications_none_rounded, hasDot: true),
          const SizedBox(width: 12),
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [orange, Color(0xFFFFB65F)],
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Center(
              child: Text(
                'A',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          if (!isMobile) ...[
            const SizedBox(width: 9),
            const Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Administrator',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                Text('Admin Account',
                    style: TextStyle(fontSize: 9, color: muted)),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _topIcon(IconData icon, {bool hasDot = false}) {
    return Stack(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: panel,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white.withOpacity(0.07)),
          ),
          child: Icon(icon, color: muted, size: 19),
        ),
        if (hasDot)
          Positioned(
            right: 8,
            top: 8,
            child: Container(
              width: 6,
              height: 6,
              decoration: const BoxDecoration(
                color: orange,
                shape: BoxShape.circle,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildOverview() {
    return OverviewScreen(
      dashboardFuture: _dashboardFuture,
      onRefresh: _refreshDashboard,
      onNavigate: (index) {
        setState(() {
          selectedIndex = index;
        });
      },
    );
  }

  Widget _buildWelcomeBanner() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(23),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          colors: [Color(0xFF263B60), Color(0xFF172743), Color(0xFF111B30)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: orange.withOpacity(0.2)),
        boxShadow: [
          BoxShadow(
            color: orange.withOpacity(0.07),
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
          const BoxShadow(
            color: Colors.black38,
            blurRadius: 18,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: orange.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    '✦  AI-POWERED WORKFORCE',
                    style: TextStyle(
                      color: orange,
                      fontSize: 9,
                      letterSpacing: 1.1,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(height: 13),
                const Text(
                  'Welcome back, Admin!',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 7),
                const Text(
                  'Manage your workforce smarter. Your operations at a glance.',
                  style: TextStyle(color: Color(0xFFB0BED4), fontSize: 11),
                ),
                const SizedBox(height: 17),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: orange,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: () {
                    setState(() => selectedIndex = 2);
                  },
                  icon: const Icon(Icons.auto_awesome, size: 15),
                  label: const Text(
                    'Open Roster Planner',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
          if (MediaQuery.of(context).size.width > 600)
            Container(
              width: 125,
              height: 125,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    orange.withOpacity(0.27),
                    orange.withOpacity(0.03),
                    Colors.transparent,
                  ],
                ),
              ),
              child: const Icon(
                Icons.hub_rounded,
                size: 76,
                color: orange,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildRosterPanel() {
    const days = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];
    final dates = List.generate(35, (i) => i - 2);
    final assignments = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14];

    return _panel(
      title: 'Roster Preview',
      subtitle: 'January 2027 • Sample calendar',
      trailing: const Icon(Icons.calendar_month, color: orange),
      child: Column(
        children: [
          Row(
            children: days
                .map(
                  (d) => Expanded(
                child: Center(
                  child: Text(
                    d,
                    style: const TextStyle(
                      color: muted,
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            )
                .toList(),
          ),
          const SizedBox(height: 12),
          GridView.builder(
            itemCount: dates.length,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              crossAxisSpacing: 5,
              mainAxisSpacing: 6,
              childAspectRatio: 1.3,
            ),
            itemBuilder: (context, index) {
              final day = dates[index];
              final valid = day >= 1 && day <= 31;
              final conflict = valid && (day % 7 == 2);
              return Container(
                decoration: BoxDecoration(
                  color: !valid
                      ? Colors.transparent
                      : conflict
                      ? red.withOpacity(0.13)
                      : (day % 4 == 0
                      ? green.withOpacity(0.12)
                      : panelLight),
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(
                    color: conflict
                        ? red.withOpacity(0.35)
                        : Colors.white.withOpacity(0.035),
                  ),
                ),
                child: Center(
                  child: Text(
                    valid ? '$day' : '',
                    style: TextStyle(
                      fontSize: 10,
                      color: conflict
                          ? red
                          : (valid ? Colors.white : muted),
                      fontWeight:
                      conflict ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 13),
          const Wrap(
            spacing: 13,
            runSpacing: 8,
            children: [
              LegendDot(color: green, label: 'Scheduled'),
              LegendDot(color: red, label: 'Conflict'),
              LegendDot(color: panelLight, label: 'Available'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildActivityPanel() {
    return _panel(
      title: 'System Insights',
      subtitle: 'Workforce health',
      trailing: const Icon(Icons.insights_rounded, color: orange),
      child: Column(
        children: [
          _insightRow(
            Icons.check_circle_rounded,
            green,
            'Active assignments',
            '3 employees assigned',
          ),
          const Divider(color: Colors.white12, height: 23),
          _insightRow(
            Icons.warning_amber_rounded,
            orange,
            'Roster conflicts',
            '5 Saturday conflicts',
          ),
          const Divider(color: Colors.white12, height: 23),
          _insightRow(
            Icons.groups_rounded,
            const Color(0xFF50A9FF),
            'Team capacity',
            '1 active Pod configured',
          ),
          const Divider(color: Colors.white12, height: 23),
          _insightRow(
            Icons.auto_awesome,
            const Color(0xFFB58AFF),
            'AI scheduling',
            'Ready for generation',
          ),
        ],
      ),
    );
  }

  Widget _buildEmployeePanel() {
    final employees = [
      ['Rahul Patel', 'EMP001', 'Senior Support Executive', green, 'Active'],
      ['Nikunj', '1', 'Gujart', green, 'Active'],
      ['Amit Shah', 'EMP003', 'Customer Support Executive', green, 'Active'],
    ];

    return _panel(
      title: 'Workforce Directory',
      subtitle: 'Employee overview',
      trailing: TextButton(
        onPressed: () => setState(() => selectedIndex = 1),
        child: const Text(
          'View all  →',
          style: TextStyle(color: orange, fontSize: 11),
        ),
      ),
      child: Column(
        children: employees.map((employee) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: orange.withOpacity(0.15),
                  child: Text(
                    employee[0].toString()[0],
                    style: const TextStyle(
                      color: orange,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        employee[0].toString(),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        '${employee[1]} • ${employee[2]}',
                        style: const TextStyle(color: muted, fontSize: 9),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: green.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'Active',
                    style: TextStyle(
                      color: green,
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _insightRow(
      IconData icon,
      Color color,
      String title,
      String subtitle,
      ) {
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: color.withOpacity(0.13),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: color, size: 18),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: const TextStyle(color: muted, fontSize: 9),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _panel({
    required String title,
    required String subtitle,
    required Widget child,
    Widget? trailing,
  }) {
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: panel,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: Colors.white.withOpacity(0.065)),
        boxShadow: const [
          BoxShadow(
            color: Colors.black26,
            blurRadius: 16,
            offset: Offset(0, 7),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: const TextStyle(color: muted, fontSize: 10),
                    ),
                  ],
                ),
              ),
              if (trailing != null) trailing,
            ],
          ),
          const SizedBox(height: 20),
          child,
        ],
      ),
    );
  }

  Widget _buildSectionPage(String title) {
    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 500),
        margin: const EdgeInsets.all(22),
        padding: const EdgeInsets.all(35),
        decoration: BoxDecoration(
          color: panel,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: Colors.white.withOpacity(0.08)),
          boxShadow: const [
            BoxShadow(
              color: Colors.black38,
              blurRadius: 25,
              offset: Offset(0, 12),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.auto_awesome, color: orange, size: 48),
            const SizedBox(height: 18),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 22,
              ),
            ),
            const SizedBox(height: 9),
            const Text(
              'This module is part of the SMARTROSTER AI workspace. '
                  'The next development step will connect this screen to your FastAPI backend.',
              textAlign: TextAlign.center,
              style: TextStyle(color: muted, fontSize: 12, height: 1.7),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 8,
              ),
              decoration: BoxDecoration(
                color: orange.withOpacity(0.12),
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Text(
                'UI MODULE READY FOR DEVELOPMENT',
                style: TextStyle(
                  color: orange,
                  fontSize: 9,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class MetricCard extends StatelessWidget {
  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color color;
  final String trend;

  const MetricCard({
    super.key,
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.trend,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            panelLight,
            panel,
            color.withOpacity(0.045),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: color.withOpacity(0.15)),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.07),
            blurRadius: 20,
            offset: const Offset(0, 9),
          ),
          const BoxShadow(
            color: Colors.black26,
            blurRadius: 12,
            offset: Offset(0, 7),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 35,
                height: 35,
                decoration: BoxDecoration(
                  color: color.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: color, size: 18),
              ),
              const Spacer(),
              Icon(
                Icons.trending_up_rounded,
                color: color.withOpacity(0.8),
                size: 16,
              ),
            ],
          ),
          const Spacer(),
          Text(
            value,
            style: const TextStyle(
              fontSize: 25,
              fontWeight: FontWeight.w900,
              letterSpacing: -1,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 3),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: muted, fontSize: 9),
          ),
        ],
      ),
    );
  }
}

class LegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const LegendDot({
    super.key,
    required this.color,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(color: muted, fontSize: 9),
        ),
      ],
    );
  }
}