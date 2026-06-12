import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../constants/theme.dart';
import '../models/teacher_model.dart';
import '../services/api_service.dart';
import 'question_bank_screen.dart';

class QuestionBankAdminSetupScreen extends StatefulWidget {
  const QuestionBankAdminSetupScreen({super.key});

  @override
  State<QuestionBankAdminSetupScreen> createState() =>
      _QuestionBankAdminSetupScreenState();
}

class _QuestionBankAdminSetupScreenState
    extends State<QuestionBankAdminSetupScreen> {
  final TextEditingController _subjectController = TextEditingController();
  final TextEditingController _departmentController = TextEditingController(
    text: 'إعلام تربوي',
  );
  final TextEditingController _levelController = TextEditingController(
    text: 'الفرقة الثانية',
  );

  final List<String> _departments = const [
    'تكنولوجيا التعليم',
    'الحاسب الآلي',
    'إعلام تربوي',
    'اقتصاد منزلي',
    'تربية فنية',
    'تربية موسيقية',
  ];

  final List<String> _levels = const [
    'الفرقة الأولى',
    'الفرقة الثانية',
    'الفرقة الثالثة',
    'الفرقة الرابعة',
  ];

  final List<Course> _courses = [];
  bool _loadingSubjects = true;

  @override
  void initState() {
    super.initState();
    _loadSubjects();
  }

  Future<void> _loadSubjects() async {
    try {
      final teachers = await ApiService.getTeachers();
      final courses = teachers
          .map((teacher) => Teacher.fromMap(teacher))
          .expand((teacher) => teacher.courses)
          .where((course) => course.name.trim().isNotEmpty)
          .toList();

      if (!mounted) return;
      setState(() {
        _courses
          ..clear()
          ..addAll(courses);
        _loadingSubjects = false;
        _syncSelectedSubject();
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadingSubjects = false;
        _syncSelectedSubject();
      });
    }
  }

  List<String> get _availableSubjects {
    final department = _departmentController.text.trim();
    final level = _levelController.text.trim();
    final subjects = <String>{
      for (final course in _courses)
        if (course.department == department && course.level == level)
          course.name.trim(),
    }.where((subject) => subject.isNotEmpty).toList();

    if (subjects.isNotEmpty) {
      subjects.sort();
      return subjects;
    }

    return _fallbackSubjects[department]?[level] ?? const <String>[];
  }

  void _syncSelectedSubject() {
    final subjects = _availableSubjects;
    if (subjects.isEmpty) {
      _subjectController.clear();
      return;
    }

    if (!subjects.contains(_subjectController.text)) {
      _subjectController.text = subjects.first;
    }
  }

  static const Map<String, Map<String, List<String>>> _fallbackSubjects = {
    'تكنولوجيا التعليم': {
      'الفرقة الأولى': ['مدخل إلى تكنولوجيا التعليم'],
      'الفرقة الثانية': ['تصميم تعليمي', 'إنتاج الوسائل التعليمية'],
      'الفرقة الثالثة': ['التعلم الإلكتروني', 'تصميم المقررات الرقمية'],
      'الفرقة الرابعة': ['برمجة الموبايل', 'مشروع التخرج'],
    },
    'الحاسب الآلي': {
      'الفرقة الأولى': ['مقدمة في الحاسب'],
      'الفرقة الثانية': ['قواعد البيانات', 'برمجة كائنية'],
      'الفرقة الثالثة': ['تحليل نظم', 'شبكات الحاسب'],
      'الفرقة الرابعة': ['أمن المعلومات', 'مشروع التخرج'],
    },
    'إعلام تربوي': {
      'الفرقة الأولى': ['مدخل إلى الإعلام التربوي'],
      'الفرقة الثانية': ['صحافة مدرسية', 'إذاعة مدرسية'],
      'الفرقة الثالثة': ['إنتاج إعلامي تربوي'],
      'الفرقة الرابعة': ['تدريب ميداني', 'مشروع التخرج'],
    },
    'اقتصاد منزلي': {
      'الفرقة الأولى': ['أساسيات الاقتصاد المنزلي'],
      'الفرقة الثانية': ['تغذية عامة', 'ملابس ونسيج'],
      'الفرقة الثالثة': ['إدارة منزلية'],
      'الفرقة الرابعة': ['تدريب ميداني', 'مشروع التخرج'],
    },
    'تربية فنية': {
      'الفرقة الأولى': ['أسس التصميم'],
      'الفرقة الثانية': ['رسم وتصوير', 'أشغال فنية'],
      'الفرقة الثالثة': ['تذوق فني'],
      'الفرقة الرابعة': ['تدريب ميداني', 'مشروع التخرج'],
    },
    'تربية موسيقية': {
      'الفرقة الأولى': ['قواعد الموسيقى'],
      'الفرقة الثانية': ['صولفيج', 'آلات موسيقية'],
      'الفرقة الثالثة': ['تربية صوتية'],
      'الفرقة الرابعة': ['تدريب ميداني', 'مشروع التخرج'],
    },
  };

  @override
  void dispose() {
    _subjectController.dispose();
    _departmentController.dispose();
    _levelController.dispose();
    super.dispose();
  }

  void _openQuestionBank() {
    final subject = _subjectController.text.trim();
    if (subject.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'يرجى إدخال اسم المادة أولًا.',
            style: GoogleFonts.cairo(),
          ),
        ),
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => QuestionBankScreen(
          department: _departmentController.text.trim(),
          level: _levelController.text.trim(),
          subject: subject,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: context.appBackground,
        appBar: AppBar(
          backgroundColor: context.appSurface,
          elevation: 0,
          title: Text(
            'إعداد بنك الأسئلة',
            style: GoogleFonts.cairo(
              fontWeight: FontWeight.bold,
              color: context.appText,
            ),
          ),
          leading: IconButton(
            icon: Icon(LucideIcons.arrowRight, color: context.appText),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: context.appSurface,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.03),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    const Icon(
                      LucideIcons.folderOpen,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'اختر القسم والفرقة والمادة، ثم افتح بنك الأسئلة مباشرة. من داخل البنك ستجد لوحة الملفات التي يرفع فيها المدير الفني الملفات ليختار منها الدكاترة.',
                        style: GoogleFonts.cairo(
                          fontSize: 12,
                          color: context.appTextLight,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              _buildSubjectDropdown(),
              const SizedBox(height: 14),
              _buildDropdown(
                label: 'القسم',
                icon: LucideIcons.graduationCap,
                items: _departments,
                controller: _departmentController,
              ),
              const SizedBox(height: 14),
              _buildDropdown(
                label: 'الفرقة الدراسية',
                icon: LucideIcons.layers,
                items: _levels,
                controller: _levelController,
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _openQuestionBank,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(LucideIcons.database, color: Colors.white),
                  label: Text(
                    'فتح بنك الأسئلة',
                    style: GoogleFonts.cairo(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSubjectDropdown() {
    final subjects = _availableSubjects;
    final currentValue = subjects.contains(_subjectController.text)
        ? _subjectController.text
        : (subjects.isNotEmpty ? subjects.first : null);

    if (currentValue != null && _subjectController.text != currentValue) {
      _subjectController.text = currentValue;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'اسم المادة',
          style: GoogleFonts.cairo(
            fontWeight: FontWeight.bold,
            color: context.appText,
          ),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          initialValue: currentValue,
          items: subjects
              .map(
                (value) => DropdownMenuItem<String>(
                  value: value,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Text(value, style: GoogleFonts.cairo()),
                  ),
                ),
              )
              .toList(),
          onChanged: subjects.isEmpty
              ? null
              : (value) {
                  if (value == null) return;
                  setState(() => _subjectController.text = value);
                },
          decoration: InputDecoration(
            prefixIcon: _loadingSubjects
                ? Padding(
                    padding: const EdgeInsets.all(12),
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: context.appTextLight,
                      ),
                    ),
                  )
                : Icon(
                    LucideIcons.bookOpen,
                    color: context.appTextLight,
                    size: 20,
                  ),
            hintText: _loadingSubjects
                ? 'جاري تحميل المواد...'
                : 'لا توجد مواد لهذه الفرقة',
            hintStyle: GoogleFonts.cairo(color: context.appTextLight),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppColors.inputBorder),
            ),
            filled: true,
            fillColor: context.appSurface,
          ),
        ),
      ],
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.cairo(
            fontWeight: FontWeight.bold,
            color: context.appText,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          decoration: InputDecoration(
            prefixIcon: Icon(icon, color: context.appTextLight, size: 20),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppColors.inputBorder),
            ),
            filled: true,
            fillColor: context.appSurface,
          ),
        ),
      ],
    );
  }

  Widget _buildDropdown({
    required String label,
    required IconData icon,
    required List<String> items,
    required TextEditingController controller,
  }) {
    final currentValue = controller.text.isNotEmpty
        ? controller.text
        : (items.isNotEmpty ? items.first : '');
    if (controller.text.isEmpty && items.isNotEmpty) {
      controller.text = items.first;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.cairo(
            fontWeight: FontWeight.bold,
            color: context.appText,
          ),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          initialValue: currentValue,
          items: items
              .map(
                (value) => DropdownMenuItem<String>(
                  value: value,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Text(value, style: GoogleFonts.cairo()),
                  ),
                ),
              )
              .toList(),
          onChanged: (value) {
            if (value != null) {
              setState(() {
                controller.text = value;
                _syncSelectedSubject();
              });
            }
          },
          decoration: InputDecoration(
            prefixIcon: Icon(icon, color: context.appTextLight, size: 20),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppColors.inputBorder),
            ),
            filled: true,
            fillColor: context.appSurface,
          ),
        ),
      ],
    );
  }
}
