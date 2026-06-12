import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../services/api_service.dart';

class StudentAcademicTrackingScreen extends StatefulWidget {
  final String studentCode;
  final String studentName;
  final String department;
  final String level;
  final String? subject;

  const StudentAcademicTrackingScreen({
    super.key,
    required this.studentCode,
    required this.studentName,
    required this.department,
    required this.level,
    this.subject,
  });

  @override
  State<StudentAcademicTrackingScreen> createState() =>
      _StudentAcademicTrackingScreenState();
}

class _StudentAcademicTrackingScreenState
    extends State<StudentAcademicTrackingScreen> {
  bool _loading = true;
  String? _error;
  Map<String, dynamic>? _tracking;

  @override
  void initState() {
    super.initState();
    _loadTracking();
  }

  Future<void> _loadTracking() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final tracking = await ApiService.getStudentAcademicTracking(
        studentCode: widget.studentCode,
        department: widget.department,
        level: widget.level,
        subject: widget.subject,
      );
      if (!mounted) return;
      setState(() {
        _tracking = tracking;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'تعذر تحميل المتابعة الأكاديمية حاليًا';
        _loading = false;
      });
    }
  }

  String _formatDate(dynamic value) {
    final raw = (value ?? '').toString().trim();
    if (raw.isEmpty) return 'غير متاح';
    final date = DateTime.tryParse(raw);
    if (date == null) return raw;
    return '${date.day}/${date.month}/${date.year}';
  }

  String _formatScore(dynamic value) {
    final score = double.tryParse((value ?? '').toString());
    if (score == null) return '--';
    return '${score.toStringAsFixed(score % 1 == 0 ? 0 : 1)}%';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: DefaultTabController(
        length: 2,
        child: Scaffold(
          backgroundColor: theme.scaffoldBackgroundColor,
          appBar: AppBar(
            title: Text(
              widget.subject?.trim().isNotEmpty == true
                  ? widget.subject!.trim()
                  : 'الحضور والدرجات',
              style: GoogleFonts.cairo(fontWeight: FontWeight.bold),
            ),
            centerTitle: true,
            actions: [
              IconButton(
                tooltip: 'تحديث',
                onPressed: _loading ? null : _loadTracking,
                icon: _loading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(LucideIcons.refreshCw),
              ),
            ],
            bottom: TabBar(
              labelStyle: GoogleFonts.cairo(fontWeight: FontWeight.bold),
              tabs: const [
                Tab(text: 'الحضور'),
                Tab(text: 'الدرجات'),
              ],
            ),
          ),
          body: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
              ? _ErrorState(message: _error!, onRetry: _loadTracking)
              : _tracking == null
              ? _ErrorState(
                  message: 'لا توجد بيانات متاحة حاليًا',
                  onRetry: _loadTracking,
                )
              : Column(
                  children: [
                    _HeaderSummary(
                      studentName: widget.studentName,
                      attendance: Map<String, dynamic>.from(
                        _tracking!['attendance'] as Map,
                      ),
                      grades: Map<String, dynamic>.from(
                        _tracking!['grades'] as Map,
                      ),
                      formatScore: _formatScore,
                    ),
                    Expanded(
                      child: TabBarView(
                        children: [
                          _AttendanceTab(
                            attendance: Map<String, dynamic>.from(
                              _tracking!['attendance'] as Map,
                            ),
                            formatDate: _formatDate,
                            formatScore: _formatScore,
                          ),
                          _GradesTab(
                            grades: Map<String, dynamic>.from(
                              _tracking!['grades'] as Map,
                            ),
                            items: List<Map<String, dynamic>>.from(
                              _tracking!['gradeItems'] as List,
                            ),
                            formatDate: _formatDate,
                            formatScore: _formatScore,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _HeaderSummary extends StatelessWidget {
  final String studentName;
  final Map<String, dynamic> attendance;
  final Map<String, dynamic> grades;
  final String Function(dynamic value) formatScore;

  const _HeaderSummary({
    required this.studentName,
    required this.attendance,
    required this.grades,
    required this.formatScore,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            studentName,
            style: GoogleFonts.cairo(
              fontWeight: FontWeight.bold,
              fontSize: 18,
              color: theme.textTheme.bodyLarge?.color,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'المتابعة الأكاديمية في مكان واحد',
            style: GoogleFonts.cairo(
              color: theme.textTheme.bodySmall?.color,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _SummaryTile(
                  icon: LucideIcons.userCheck,
                  label: 'الحضور',
                  value: formatScore(attendance['percentage']),
                  color: Colors.green,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _SummaryTile(
                  icon: LucideIcons.barChart3,
                  label: 'المعدل الحالي',
                  value: formatScore(grades['overallAverage']),
                  color: Colors.blue,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AttendanceTab extends StatelessWidget {
  final Map<String, dynamic> attendance;
  final String Function(dynamic value) formatDate;
  final String Function(dynamic value) formatScore;

  const _AttendanceTab({
    required this.attendance,
    required this.formatDate,
    required this.formatScore,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cards = [
      (
        label: 'عدد الحضور',
        value: (attendance['presentCount'] ?? 0).toString(),
        icon: LucideIcons.badgeCheck,
        color: Colors.green,
      ),
      (
        label: 'عدد الغياب',
        value: (attendance['absentCount'] ?? 0).toString(),
        icon: LucideIcons.userX,
        color: Colors.red,
      ),
      (
        label: 'نسبة الالتزام',
        value: formatScore(attendance['percentage']),
        icon: LucideIcons.activity,
        color: Colors.blue,
      ),
      (
        label: 'إجمالي المحاضرات',
        value: (attendance['totalLectures'] ?? 0).toString(),
        icon: LucideIcons.bookOpen,
        color: Colors.orange,
      ),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      children: [
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: cards.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.35,
          ),
          itemBuilder: (context, index) {
            final item = cards[index];
            return _MetricCard(
              label: item.label,
              value: item.value,
              icon: item.icon,
              color: item.color,
            );
          },
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: theme.dividerColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'ملخص الحضور',
                style: GoogleFonts.cairo(
                  fontWeight: FontWeight.bold,
                  color: theme.textTheme.bodyLarge?.color,
                ),
              ),
              const SizedBox(height: 12),
              _DetailRow(
                label: 'آخر حضور مسجل',
                value: formatDate(attendance['latestAttendanceAt']),
              ),
              const SizedBox(height: 8),
              _DetailRow(
                label: 'إجمالي دقائق الحضور',
                value:
                    '${((attendance['attendanceMinutes'] ?? 0) as num).toStringAsFixed(0)} دقيقة',
              ),
              const SizedBox(height: 8),
              _DetailRow(
                label: 'عدد مرات إعادة الدخول',
                value: (attendance['rejoinCount'] ?? 0).toString(),
              ),
              const SizedBox(height: 8),
              _DetailRow(
                label: 'حالة المتابعة',
                value:
                    (double.tryParse(
                              (attendance['percentage'] ?? 0).toString(),
                            ) ??
                            0) >=
                        75
                    ? 'ممتاز'
                    : (double.tryParse(
                                (attendance['percentage'] ?? 0).toString(),
                              ) ??
                              0) >=
                          50
                    ? 'متوسط'
                    : 'بحاجة لتحسين',
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _GradesTab extends StatelessWidget {
  final Map<String, dynamic> grades;
  final List<Map<String, dynamic>> items;
  final String Function(dynamic value) formatDate;
  final String Function(dynamic value) formatScore;

  const _GradesTab({
    required this.grades,
    required this.items,
    required this.formatDate,
    required this.formatScore,
  });

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      children: [
        Row(
          children: [
            Expanded(
              child: _MetricCard(
                label: 'درجة الحضور',
                value: formatScore(grades['attendanceGrade']),
                icon: LucideIcons.userCheck,
                color: Colors.green,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _MetricCard(
                label: 'درجة الواجبات',
                value: formatScore(grades['assignmentAverage']),
                icon: LucideIcons.clipboardList,
                color: Colors.deepPurple,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _MetricCard(
                label: 'درجة الاختبارات',
                value: formatScore(grades['examAverage']),
                icon: LucideIcons.fileCheck,
                color: Colors.blue,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _MetricCard(
                label: 'المعدل الكلي',
                value: formatScore(grades['overallAverage']),
                icon: LucideIcons.trophy,
                color: Colors.orange,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        ...items.map(
          (item) => _GradeItemCard(
            item: item,
            formatDate: formatDate,
            formatScore: formatScore,
          ),
        ),
        if (items.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: _EmptyGradesState(),
          ),
      ],
    );
  }
}

class _MetricCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _MetricCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: color.withOpacity(0.12),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(height: 10),
          Text(
            value,
            style: GoogleFonts.cairo(
              fontWeight: FontWeight.bold,
              fontSize: 18,
              color: theme.textTheme.bodyLarge?.color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: GoogleFonts.cairo(
              fontSize: 12,
              color: theme.textTheme.bodySmall?.color,
            ),
          ),
        ],
      ),
    );
  }
}

class _GradeItemCard extends StatelessWidget {
  final Map<String, dynamic> item;
  final String Function(dynamic value) formatDate;
  final String Function(dynamic value) formatScore;

  const _GradeItemCard({
    required this.item,
    required this.formatDate,
    required this.formatScore,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final type = (item['type'] ?? '').toString();
    final status = (item['status'] ?? '').toString();
    final isExam = type == 'exam';
    final color = isExam ? Colors.blue : Colors.deepPurple;
    final statusText = status == 'graded'
        ? 'تم التقييم'
        : status == 'submitted'
        ? 'تم التسليم'
        : 'غير متاح';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  isExam ? 'اختبار' : 'واجب',
                  style: GoogleFonts.cairo(
                    color: color,
                    fontWeight: FontWeight.bold,
                    fontSize: 11,
                  ),
                ),
              ),
              const Spacer(),
              Text(
                formatScore(item['grade']),
                style: GoogleFonts.cairo(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: theme.textTheme.bodyLarge?.color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            (item['title'] ?? '').toString(),
            style: GoogleFonts.cairo(
              fontWeight: FontWeight.bold,
              color: theme.textTheme.bodyLarge?.color,
            ),
          ),
          if ((item['subtitle'] ?? '').toString().isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              (item['subtitle'] ?? '').toString(),
              style: GoogleFonts.cairo(
                color: theme.textTheme.bodySmall?.color,
                fontSize: 12,
              ),
            ),
          ],
          const SizedBox(height: 10),
          _DetailRow(label: 'الحالة', value: statusText),
          const SizedBox(height: 6),
          _DetailRow(
            label: 'آخر تحديث',
            value: formatDate(item['submittedAt']),
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;

  const _DetailRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: GoogleFonts.cairo(
              color: theme.textTheme.bodySmall?.color,
              fontSize: 12,
            ),
          ),
        ),
        Text(
          value,
          style: GoogleFonts.cairo(
            color: theme.textTheme.bodyLarge?.color,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _SummaryTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  const _SummaryTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: GoogleFonts.cairo(
                    fontSize: 12,
                    color: theme.textTheme.bodySmall?.color,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: GoogleFonts.cairo(
                    fontWeight: FontWeight.bold,
                    color: theme.textTheme.bodyLarge?.color,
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

class _ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorState({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              LucideIcons.alertCircle,
              size: 36,
              color: theme.colorScheme.error,
            ),
            const SizedBox(height: 12),
            Text(
              message,
              style: GoogleFonts.cairo(
                color: theme.textTheme.bodyLarge?.color,
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: onRetry,
              icon: const Icon(LucideIcons.refreshCw, size: 18),
              label: Text(
                'إعادة المحاولة',
                style: GoogleFonts.cairo(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyGradesState extends StatelessWidget {
  const _EmptyGradesState();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Column(
        children: [
          Icon(LucideIcons.fileSearch, color: theme.textTheme.bodySmall?.color),
          const SizedBox(height: 10),
          Text(
            'لا توجد درجات مسجلة بعد',
            style: GoogleFonts.cairo(
              fontWeight: FontWeight.bold,
              color: theme.textTheme.bodyLarge?.color,
            ),
          ),
        ],
      ),
    );
  }
}
