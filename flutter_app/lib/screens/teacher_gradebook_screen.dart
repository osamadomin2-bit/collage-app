import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../services/api_service.dart';

class TeacherGradebookScreen extends StatefulWidget {
  final String department;
  final String level;
  final String subject;

  const TeacherGradebookScreen({
    super.key,
    required this.department,
    required this.level,
    required this.subject,
  });

  @override
  State<TeacherGradebookScreen> createState() => _TeacherGradebookScreenState();
}

class _TeacherGradebookScreenState extends State<TeacherGradebookScreen> {
  bool _loading = true;
  String _query = '';
  List<Map<String, dynamic>> _rows = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final rows = await ApiService.getCourseGradebook(
      department: widget.department,
      level: widget.level,
      subject: widget.subject,
    );
    if (!mounted) return;
    setState(() {
      _rows = rows;
      _loading = false;
    });
  }

  String _score(dynamic value) {
    final parsed = double.tryParse((value ?? '').toString());
    if (parsed == null) return '--';
    return '${parsed.toStringAsFixed(parsed % 1 == 0 ? 0 : 1)}%';
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _rows.where((row) {
      final name = (row['studentName'] ?? '').toString().toLowerCase();
      final code = (row['studentCode'] ?? '').toString().toLowerCase();
      final q = _query.toLowerCase();
      return q.isEmpty || name.contains(q) || code.contains(q);
    }).toList();

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            'سجل الدرجات - ${widget.subject}',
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
            : Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: TextField(
                      onChanged: (value) => setState(() => _query = value),
                      decoration: InputDecoration(
                        prefixIcon: const Icon(LucideIcons.search),
                        hintText: 'ابحث باسم الطالب أو الكود',
                        hintStyle: GoogleFonts.cairo(),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        Expanded(
                          child: _SummaryStat(
                            label: 'الطلاب',
                            value: filtered.length.toString(),
                            color: Colors.blue,
                            icon: LucideIcons.users,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _SummaryStat(
                            label: 'متوسط الحضور',
                            value: _score(_average(filtered, 'attendancePercentage')),
                            color: Colors.green,
                            icon: LucideIcons.userCheck,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _SummaryStat(
                            label: 'متوسط المادة',
                            value: _score(_average(filtered, 'overallAverage')),
                            color: Colors.orange,
                            icon: LucideIcons.barChart3,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: filtered.isEmpty
                        ? Center(
                            child: Text(
                              'لا توجد بيانات متاحة',
                              style: GoogleFonts.cairo(),
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                            itemCount: filtered.length,
                            itemBuilder: (context, index) {
                              final row = filtered[index];
                              return Container(
                                margin: const EdgeInsets.only(bottom: 12),
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: Theme.of(context).colorScheme.surface,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: Theme.of(context).dividerColor,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      (row['studentName'] ?? '').toString(),
                                      style: GoogleFonts.cairo(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'الكود: ${row['studentCode']}',
                                      style: GoogleFonts.cairo(
                                        fontSize: 12,
                                        color: Colors.grey,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: [
                                        _ValueChip(
                                          label: 'الحضور',
                                          value: _score(row['attendancePercentage']),
                                          color: Colors.green,
                                        ),
                                        _ValueChip(
                                          label: 'الواجبات',
                                          value: _score(row['assignmentAverage']),
                                          color: Colors.deepPurple,
                                        ),
                                        _ValueChip(
                                          label: 'الاختبارات',
                                          value: _score(row['examAverage']),
                                          color: Colors.blue,
                                        ),
                                        _ValueChip(
                                          label: 'المعدل',
                                          value: _score(row['overallAverage']),
                                          color: Colors.orange,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
      ),
    );
  }

  double? _average(List<Map<String, dynamic>> rows, String key) {
    final values = rows
        .map((row) => double.tryParse((row[key] ?? '').toString()))
        .whereType<double>()
        .toList();
    if (values.isEmpty) return null;
    return values.reduce((a, b) => a + b) / values.length;
  }
}

class _SummaryStat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final IconData icon;

  const _SummaryStat({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(height: 8),
          Text(
            value,
            style: GoogleFonts.cairo(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 2),
          Text(label, style: GoogleFonts.cairo(fontSize: 11)),
        ],
      ),
    );
  }
}

class _ValueChip extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _ValueChip({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        '$label: $value',
        style: GoogleFonts.cairo(
          color: color,
          fontWeight: FontWeight.bold,
          fontSize: 11,
        ),
      ),
    );
  }
}
