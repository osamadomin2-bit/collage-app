import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../services/api_service.dart';
import 'student_academic_tracking_screen.dart';
import 'student_assignments_screen.dart';
import 'teacher_assignments_screen.dart';
import 'teacher_gradebook_screen.dart';

class CourseManagementScreen extends StatefulWidget {
  final String department;
  final String level;
  final bool isTeacher;
  final String? teacherName;
  final String? studentName;
  final String? studentCode;

  const CourseManagementScreen({
    super.key,
    required this.department,
    required this.level,
    required this.isTeacher,
    this.teacherName,
    this.studentName,
    this.studentCode,
  });

  @override
  State<CourseManagementScreen> createState() => _CourseManagementScreenState();
}

class _CourseManagementScreenState extends State<CourseManagementScreen> {
  bool _loading = true;
  List<Map<String, dynamic>> _courses = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final data = await ApiService.getCourseCatalog(
      department: widget.department,
      level: widget.level,
    );
    if (!mounted) return;
    setState(() {
      _courses = data;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            widget.isTeacher ? 'إدارة المقررات' : 'المقررات الدراسية',
            style: GoogleFonts.cairo(fontWeight: FontWeight.bold),
          ),
          actions: [
            IconButton(
              icon: const Icon(LucideIcons.refreshCw),
              onPressed: _loading ? null : _load,
            ),
          ],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _courses.isEmpty
            ? Center(
                child: Text(
                  'لا توجد مقررات منظمة بعد لهذه الفرقة',
                  style: GoogleFonts.cairo(),
                ),
              )
            : ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: _courses.length,
                itemBuilder: (context, index) {
                  final course = _courses[index];
                  final subject = (course['subject'] ?? '').toString();
                  return Container(
                    margin: const EdgeInsets.only(bottom: 14),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: Theme.of(context).dividerColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          subject,
                          style: GoogleFonts.cairo(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${widget.department} - ${widget.level}',
                          style: GoogleFonts.cairo(
                            color: Colors.grey,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            _InfoPill(
                              icon: LucideIcons.clipboardList,
                              label: 'واجبات ${course['assignmentCount']}',
                            ),
                            _InfoPill(
                              icon: LucideIcons.fileText,
                              label: 'مواد ${course['materialCount']}',
                            ),
                            _InfoPill(
                              icon: LucideIcons.fileCheck,
                              label: 'اختبارات ${course['examCount']}',
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: widget.isTeacher
                              ? _teacherActions(context, subject)
                              : _studentActions(context, subject),
                        ),
                      ],
                    ),
                  );
                },
              ),
      ),
    );
  }

  List<Widget> _teacherActions(BuildContext context, String subject) {
    return [
      _ActionButton(
        label: 'التكليفات',
        icon: LucideIcons.clipboardList,
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => TeacherAssignmentsScreen(
                department: widget.department,
                level: widget.level,
                subject: subject,
                teacherName: widget.teacherName ?? 'معلم',
              ),
            ),
          );
        },
      ),
      _ActionButton(
        label: 'Gradebook',
        icon: LucideIcons.barChart3,
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => TeacherGradebookScreen(
                department: widget.department,
                level: widget.level,
                subject: subject,
              ),
            ),
          );
        },
      ),
    ];
  }

  List<Widget> _studentActions(BuildContext context, String subject) {
    return [
      _ActionButton(
        label: 'الواجبات',
        icon: LucideIcons.clipboardList,
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => StudentAssignmentsScreen(
                department: widget.department,
                level: widget.level,
                studentCode: widget.studentCode ?? '',
                studentName: widget.studentName ?? '',
                subject: subject,
              ),
            ),
          );
        },
      ),
      _ActionButton(
        label: 'المتابعة',
        icon: LucideIcons.activity,
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => StudentAcademicTrackingScreen(
                studentCode: widget.studentCode ?? '',
                studentName: widget.studentName ?? '',
                department: widget.department,
                level: widget.level,
                subject: subject,
              ),
            ),
          );
        },
      ),
    ];
  }
}

class _InfoPill extends StatelessWidget {
  final IconData icon;
  final String label;

  const _InfoPill({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.grey.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14),
          const SizedBox(width: 6),
          Text(label, style: GoogleFonts.cairo(fontSize: 11)),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  const _ActionButton({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 16),
      label: Text(label, style: GoogleFonts.cairo(fontWeight: FontWeight.bold)),
    );
  }
}
