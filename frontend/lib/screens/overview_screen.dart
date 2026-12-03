import 'dart:math' as math;
import 'package:flutter/material.dart';

const Color _bg = Color(0xFF080E1C);
const Color _panel = Color(0xFF111B30);
const Color _panel2 = Color(0xFF17243B);
const Color _orange = Color(0xFFFF8A32);
const Color _muted = Color(0xFF91A0B8);
const Color _green = Color(0xFF32D6A0);
const Color _red = Color(0xFFFF647C);
const Color _blue = Color(0xFF50A9FF);
const Color _purple = Color(0xFFB58AFF);

class OverviewScreen extends StatelessWidget {
  final Future<Map<String, dynamic>> dashboardFuture;
  final VoidCallback onRefresh;
  final ValueChanged<int> onNavigate;

  const OverviewScreen({
    super.key,
    required this.dashboardFuture,
    required this.onRefresh,
    required this.onNavigate,
  });

  int _number(Map<String, dynamic> data, String key) =>
      (data[key] as num?)?.toInt() ?? 0;

  double? _coverage(Map<String, dynamic> data) {
    final value = data['coverage_percentage'];
    if (value == null) return null;
    return (value as num).toDouble().clamp(0, 100);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: _bg,
      child: FutureBuilder<Map<String, dynamic>>(
        future: dashboardFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const _DashboardLoading();
          }
          if (snapshot.hasError && !snapshot.hasData) {
            return _DashboardError(
              message: snapshot.error.toString(),
              onRetry: onRefresh,
            );
          }

          final data = snapshot.data ?? <String, dynamic>{};
          final coverage = _coverage(data);
          final employees = _number(data, 'total_employees');
          final activeEmployees = _number(data, 'active_employees');
          final available = _number(data, 'available_employees');
          final unavailable = _number(data, 'unavailable_employees');
          final brands = _number(data, 'total_active_brands');
          final pods = _number(data, 'total_active_pods');
          final processes = _number(data, 'total_active_processes');
          final assignments = _number(data, 'total_assignments');
          final activeAssignments = _number(data, 'active_assignments');
          final pendingLeaves = _number(data, 'pending_leave_requests');
          final approvedLeaves = _number(data, 'approved_leave_requests');
          final totalConflicts = _number(data, 'total_roster_conflicts');
          final criticalGaps = _number(data, 'critical_coverage_gaps');
          final generated = _number(data, 'generated_rosters');
          final validated = _number(data, 'validated_rosters');
          final pendingApproval = _number(data, 'pending_approval_rosters');
          final published = _number(data, 'published_rosters');
          final rosterTotal = generated + validated + pendingApproval + published;

          return RefreshIndicator(
            color: _orange,
            backgroundColor: _panel,
            onRefresh: () async => onRefresh(),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 1100;
                final medium = constraints.maxWidth >= 680;
                return SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.all(wide ? 26 : 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _Header(
                        onRefresh: onRefresh,
                        onRoster: () => onNavigate(2),
                      ),
                      const SizedBox(height: 24),
                      _SectionHeading(
                        title: 'Workforce Overview',
                        subtitle: 'Live operational snapshot',
                        trailing: snapshot.connectionState == ConnectionState.waiting
                            ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: _orange,
                          ),
                        )
                            : const _LivePill(),
                      ),
                      const SizedBox(height: 14),
                      _MetricGrid(
                        columns: wide ? 4 : (medium ? 2 : 1),
                        children: [
                          _MetricCard(
                            title: 'Total Employees',
                            value: employees,
                            subtitle: '$activeEmployees active',
                            icon: Icons.people_alt_rounded,
                            color: _blue,
                          ),
                          _MetricCard(
                            title: 'Active Brands',
                            value: brands,
                            subtitle: '$processes operational processes',
                            icon: Icons.storefront_rounded,
                            color: _orange,
                          ),
                          _MetricCard(
                            title: 'Operational Pods',
                            value: pods,
                            subtitle: 'Configured teams',
                            icon: Icons.groups_rounded,
                            color: _purple,
                          ),
                          _MetricCard(
                            title: 'Coverage',
                            value: coverage == null ? null : coverage.round(),
                            suffix: coverage == null ? '' : '%',
                            subtitle: '$criticalGaps critical staffing gaps',
                            icon: Icons.track_changes_rounded,
                            color: _green,
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      if (wide)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 6,
                              child: _CoveragePanel(
                                coverage: coverage,
                                assigned: assignments,
                                activeAssigned: activeAssignments,
                                conflicts: totalConflicts,
                                criticalGaps: criticalGaps,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              flex: 5,
                              child: _RosterStatusPanel(
                                generated: generated,
                                validated: validated,
                                pending: pendingApproval,
                                published: published,
                                total: rosterTotal,
                              ),
                            ),
                          ],
                        )
                      else ...[
                        _CoveragePanel(
                          coverage: coverage,
                          assigned: assignments,
                          activeAssigned: activeAssignments,
                          conflicts: totalConflicts,
                          criticalGaps: criticalGaps,
                        ),
                        const SizedBox(height: 16),
                        _RosterStatusPanel(
                          generated: generated,
                          validated: validated,
                          pending: pendingApproval,
                          published: published,
                          total: rosterTotal,
                        ),
                      ],
                      const SizedBox(height: 16),
                      if (wide)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: _WorkforcePanel(
                                total: employees,
                                active: activeEmployees,
                                available: available,
                                unavailable: unavailable,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: _OperationsPanel(
                                pendingLeaves: pendingLeaves,
                                approvedLeaves: approvedLeaves,
                                assignments: assignments,
                                activeAssignments: activeAssignments,
                                onLeaves: () => onNavigate(5),
                                onReports: () => onNavigate(6),
                              ),
                            ),
                          ],
                        )
                      else ...[
                        _WorkforcePanel(
                          total: employees,
                          active: activeEmployees,
                          available: available,
                          unavailable: unavailable,
                        ),
                        const SizedBox(height: 16),
                        _OperationsPanel(
                          pendingLeaves: pendingLeaves,
                          approvedLeaves: approvedLeaves,
                          assignments: assignments,
                          activeAssignments: activeAssignments,
                          onLeaves: () => onNavigate(5),
                          onReports: () => onNavigate(6),
                        ),
                      ],
                      const SizedBox(height: 22),
                      _QuickActions(onNavigate: onNavigate),
                      const SizedBox(height: 24),
                      const Center(
                        child: Text(
                          'SMARTROSTER AI  •  INTELLIGENT WORKFORCE MANAGEMENT',
                          style: TextStyle(
                            color: Color(0xFF53627B),
                            fontSize: 9,
                            letterSpacing: 1.5,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final VoidCallback onRefresh;
  final VoidCallback onRoster;
  const _Header({required this.onRefresh, required this.onRoster});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          colors: [Color(0xFF263B60), Color(0xFF172743), _panel],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: _orange.withOpacity(.22)),
        boxShadow: [
          BoxShadow(
            color: _orange.withOpacity(.07),
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _LivePill(),
                const SizedBox(height: 13),
                Text(
                  'Workforce command center',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -.5,
                  ),
                ),
                const SizedBox(height: 7),
                const Text(
                  'Monitor people, schedules and operational health in one place.',
                  style: TextStyle(color: Color(0xFFB0BED4), fontSize: 12),
                ),
                const SizedBox(height: 17),
                Wrap(
                  spacing: 9,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: onRoster,
                      style: FilledButton.styleFrom(
                        backgroundColor: _orange,
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.auto_awesome, size: 16),
                      label: const Text('Open Roster Planner'),
                    ),
                    OutlinedButton.icon(
                      onPressed: onRefresh,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide(color: Colors.white.withOpacity(.22)),
                      ),
                      icon: const Icon(Icons.refresh_rounded, size: 16),
                      label: const Text('Refresh'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (MediaQuery.of(context).size.width > 650) ...[
            const SizedBox(width: 12),
            Container(
              width: 112,
              height: 112,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _orange.withOpacity(.08),
                border: Border.all(color: _orange.withOpacity(.18)),
              ),
              child: const Icon(Icons.hub_rounded, color: _orange, size: 58),
            ),
          ],
        ],
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget? trailing;
  const _SectionHeading({
    required this.title,
    required this.subtitle,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(subtitle,
                style: const TextStyle(color: _muted, fontSize: 11)),
          ],
        ),
      ),
      if (trailing != null) trailing!,
    ],
  );
}

class _LivePill extends StatelessWidget {
  const _LivePill();
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: _green.withOpacity(.11),
      borderRadius: BorderRadius.circular(30),
      border: Border.all(color: _green.withOpacity(.24)),
    ),
    child: const Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.circle, color: _green, size: 7),
        SizedBox(width: 7),
        Text('LIVE WORKFORCE DATA',
            style: TextStyle(
                color: _green,
                fontSize: 9,
                fontWeight: FontWeight.bold,
                letterSpacing: .8)),
      ],
    ),
  );
}

class _MetricGrid extends StatelessWidget {
  final int columns;
  final List<Widget> children;
  const _MetricGrid({required this.columns, required this.children});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final gap = 12.0;
      final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: children
            .map((child) => SizedBox(width: width, child: child))
            .toList(),
      );
    },
  );
}

class _MetricCard extends StatelessWidget {
  final String title;
  final int? value;
  final String suffix;
  final String subtitle;
  final IconData icon;
  final Color color;
  const _MetricCard({
    required this.title,
    required this.value,
    this.suffix = '',
    required this.subtitle,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(17),
    decoration: BoxDecoration(
      color: _panel,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: Colors.white.withOpacity(.065)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: color.withOpacity(.13),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, color: color, size: 19),
            ),
            const Spacer(),
            Icon(Icons.trending_up_rounded,
                color: color.withOpacity(.8), size: 18),
          ],
        ),
        const SizedBox(height: 16),
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: (value ?? 0).toDouble()),
          duration: const Duration(milliseconds: 900),
          curve: Curves.easeOutCubic,
          builder: (context, animated, _) => Text(
            value == null ? '—' : '${animated.round()}$suffix',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 27,
              fontWeight: FontWeight.w900,
              letterSpacing: -.8,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(title,
            style: const TextStyle(
                color: Color(0xFFE4EAF4),
                fontWeight: FontWeight.w700,
                fontSize: 11)),
        const SizedBox(height: 5),
        Text(subtitle,
            style: const TextStyle(color: _muted, fontSize: 10)),
      ],
    ),
  );
}

class _ChartPanel extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget child;
  const _ChartPanel({
    required this.title,
    required this.subtitle,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: _panel,
      borderRadius: BorderRadius.circular(17),
      border: Border.all(color: Colors.white.withOpacity(.065)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title,
            style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 14)),
        const SizedBox(height: 4),
        Text(subtitle,
            style: const TextStyle(color: _muted, fontSize: 10)),
        const SizedBox(height: 18),
        child,
      ],
    ),
  );
}

class _CoveragePanel extends StatelessWidget {
  final double? coverage;
  final int assigned;
  final int activeAssigned;
  final int conflicts;
  final int criticalGaps;
  const _CoveragePanel({
    required this.coverage,
    required this.assigned,
    required this.activeAssigned,
    required this.conflicts,
    required this.criticalGaps,
  });

  @override
  Widget build(BuildContext context) => _ChartPanel(
    title: 'Roster Coverage',
    subtitle: 'Current month staffing performance',
    child: Row(
      children: [
        SizedBox(
          width: 142,
          height: 142,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: (coverage ?? 0) / 100),
            duration: const Duration(milliseconds: 1200),
            curve: Curves.easeOutCubic,
            builder: (context, progress, _) => CustomPaint(
              painter: _RingPainter(
                progress: progress,
                color: _green,
                track: _panel2,
                stroke: 12,
              ),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      coverage == null ? 'N/A' : '${(progress * 100).round()}%',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 27,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const Text('Coverage',
                        style: TextStyle(color: _muted, fontSize: 10)),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 18),
        Expanded(
          child: Column(
            children: [
              _DataLine(label: 'Total assignments', value: '$assigned', color: _blue),
              _DataLine(label: 'Active assignments', value: '$activeAssigned', color: _green),
              _DataLine(label: 'Conflicts detected', value: '$conflicts', color: _orange),
              _DataLine(label: 'Critical gaps', value: '$criticalGaps', color: _red),
            ],
          ),
        ),
      ],
    ),
  );
}

class _RosterStatusPanel extends StatelessWidget {
  final int generated, validated, pending, published, total;
  const _RosterStatusPanel({
    required this.generated,
    required this.validated,
    required this.pending,
    required this.published,
    required this.total,
  });

  @override
  Widget build(BuildContext context) {
    final segments = [
      _Segment('Generated', generated, _blue),
      _Segment('Validated', validated, _green),
      _Segment('Pending approval', pending, _orange),
      _Segment('Published', published, _purple),
    ];
    return _ChartPanel(
      title: 'Roster Status',
      subtitle: 'Distribution by workflow stage',
      child: Column(
        children: [
          SizedBox(
            height: 150,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  width: 150,
                  height: 150,
                  child: CustomPaint(
                    painter: _DonutPainter(segments: segments, total: total),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('$total',
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 27,
                                  fontWeight: FontWeight.w900)),
                          const Text('Rosters',
                              style: TextStyle(color: _muted, fontSize: 10)),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          ...segments.map((s) => _DataLine(
            label: s.label,
            value: '${s.value}',
            color: s.color,
          )),
        ],
      ),
    );
  }
}

class _WorkforcePanel extends StatelessWidget {
  final int total, active, available, unavailable;
  const _WorkforcePanel({
    required this.total,
    required this.active,
    required this.available,
    required this.unavailable,
  });

  @override
  Widget build(BuildContext context) => _ChartPanel(
    title: 'Workforce Availability',
    subtitle: 'Employee status breakdown',
    child: Column(
      children: [
        _BarLine(label: 'Active employees', value: active, max: total, color: _green),
        const SizedBox(height: 15),
        _BarLine(label: 'Available employees', value: available, max: total, color: _blue),
        const SizedBox(height: 15),
        _BarLine(label: 'Unavailable employees', value: unavailable, max: total, color: _orange),
        const SizedBox(height: 14),
        const Divider(color: Colors.white12),
        _DataLine(label: 'Total employees', value: '$total', color: Colors.white),
      ],
    ),
  );
}

class _OperationsPanel extends StatelessWidget {
  final int pendingLeaves, approvedLeaves, assignments, activeAssignments;
  final VoidCallback onLeaves, onReports;
  const _OperationsPanel({
    required this.pendingLeaves,
    required this.approvedLeaves,
    required this.assignments,
    required this.activeAssignments,
    required this.onLeaves,
    required this.onReports,
  });

  @override
  Widget build(BuildContext context) => _ChartPanel(
    title: 'Operational Snapshot',
    subtitle: 'Live workload and leave summary',
    child: Column(
      children: [
        _DataLine(label: 'Pending leave requests', value: '$pendingLeaves', color: _orange),
        _DataLine(label: 'Approved leave requests', value: '$approvedLeaves', color: _green),
        _DataLine(label: 'Total assignments', value: '$assignments', color: _blue),
        _DataLine(label: 'Active assignments', value: '$activeAssignments', color: _purple),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: onLeaves,
                child: const Text('Review Leaves'),
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: OutlinedButton(
                onPressed: onReports,
                child: const Text('View Reports'),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

class _QuickActions extends StatelessWidget {
  final ValueChanged<int> onNavigate;
  const _QuickActions({required this.onNavigate});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text('Quick Access',
          style: TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w800)),
      const SizedBox(height: 12),
      Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          _ActionChip(icon: Icons.people_alt, label: 'Employees', onTap: () => onNavigate(1)),
          _ActionChip(icon: Icons.calendar_month, label: 'Roster Planner', onTap: () => onNavigate(2)),
          _ActionChip(icon: Icons.groups, label: 'Pods & Teams', onTap: () => onNavigate(3)),
          _ActionChip(icon: Icons.assignment, label: 'Assignments', onTap: () => onNavigate(4)),
          _ActionChip(icon: Icons.event_busy, label: 'Leave Management', onTap: () => onNavigate(5)),
          _ActionChip(icon: Icons.analytics, label: 'Reports', onTap: () => onNavigate(6)),
        ],
      ),
    ],
  );
}

class _ActionChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _ActionChip({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) => ActionChip(
    onPressed: onTap,
    avatar: Icon(icon, color: _orange, size: 17),
    label: Text(label, style: const TextStyle(color: Colors.white, fontSize: 11)),
    backgroundColor: _panel,
    side: BorderSide(color: Colors.white.withOpacity(.08)),
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 7),
  );
}

class _DataLine extends StatelessWidget {
  final String label, value;
  final Color color;
  const _DataLine({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      children: [
        Container(width: 7, height: 7, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 9),
        Expanded(child: Text(label, style: const TextStyle(color: _muted, fontSize: 10))),
        Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11)),
      ],
    ),
  );
}

class _BarLine extends StatelessWidget {
  final String label;
  final int value, max;
  final Color color;
  const _BarLine({required this.label, required this.value, required this.max, required this.color});

  @override
  Widget build(BuildContext context) {
    final fraction = max <= 0 ? 0.0 : (value / max).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(label, style: const TextStyle(color: _muted, fontSize: 10))),
            Text('$value', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11)),
          ],
        ),
        const SizedBox(height: 7),
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: fraction),
            duration: const Duration(milliseconds: 900),
            builder: (context, progress, _) => LinearProgressIndicator(
              value: progress,
              minHeight: 9,
              backgroundColor: _panel2,
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
        ),
      ],
    );
  }
}

class _Segment {
  final String label;
  final int value;
  final Color color;
  const _Segment(this.label, this.value, this.color);
}

class _RingPainter extends CustomPainter {
  final double progress;
  final Color color, track;
  final double stroke;
  _RingPainter({required this.progress, required this.color, required this.track, required this.stroke});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final inset = stroke / 2;
    final arcRect = rect.deflate(inset);
    final trackPaint = Paint()
      ..color = track
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    final valuePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(arcRect, -math.pi / 2, math.pi * 2, false, trackPaint);
    if (progress > 0) {
      canvas.drawArc(arcRect, -math.pi / 2, math.pi * 2 * progress, false, valuePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) =>
      old.progress != progress || old.color != color || old.track != track;
}

class _DonutPainter extends CustomPainter {
  final List<_Segment> segments;
  final int total;
  _DonutPainter({required this.segments, required this.total});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(10);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 18
      ..strokeCap = StrokeCap.butt;
    canvas.drawArc(rect, 0, math.pi * 2, false, paint..color = _panel2);
    if (total <= 0) return;
    var start = -math.pi / 2;
    for (final segment in segments) {
      if (segment.value <= 0) continue;
      final sweep = math.pi * 2 * segment.value / total;
      canvas.drawArc(rect, start, sweep, false, paint..color = segment.color);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter old) => old.total != total || old.segments != segments;
}

class _DashboardLoading extends StatelessWidget {
  const _DashboardLoading();

  @override
  Widget build(BuildContext context) => const Center(
    child: Padding(
      padding: EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(color: _orange),
          SizedBox(height: 15),
          Text('Loading workforce insights...',
              style: TextStyle(color: _muted, fontSize: 12)),
        ],
      ),
    ),
  );
}

class _DashboardError extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const _DashboardError({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      constraints: const BoxConstraints(maxWidth: 460),
      margin: const EdgeInsets.all(24),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: _panel,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _red.withOpacity(.2)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_rounded, color: _red, size: 38),
          const SizedBox(height: 13),
          const Text('Unable to load dashboard data',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Text(message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: _muted, fontSize: 10)),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Retry'),
          ),
        ],
      ),
    ),
  );
}
