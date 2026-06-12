import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:excel/excel.dart' hide Border;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';

import '../constants/theme.dart';
import '../services/api_service.dart';

class QuestionBankScreen extends StatefulWidget {
  final String department;
  final String level;
  final String subject;
  final bool selectionMode;
  final int maxTfSelection;
  final int maxMcqSelection;

  const QuestionBankScreen({
    super.key,
    required this.department,
    required this.level,
    required this.subject,
    this.selectionMode = false,
    this.maxTfSelection = 0,
    this.maxMcqSelection = 0,
  });

  @override
  State<QuestionBankScreen> createState() => _QuestionBankScreenState();
}

class _QuestionBankScreenState extends State<QuestionBankScreen> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  bool _loading = true;
  bool _isParsing = false;
  bool _isAdmin = false;
  String _currentUserId = '';
  String _currentUserName = '';
  List<Map<String, dynamic>> _questions = [];
  List<Map<String, dynamic>> _parsedQuestions = [];
  List<Map<String, dynamic>> _availableSourceFiles = [];
  final Set<String> _selectedQuestionIds = {};

  int get _selectedTfCount => _selectedQuestions
      .where((q) => (q['type'] ?? '').toString() == 'tf')
      .length;

  int get _selectedMcqCount => _selectedQuestions
      .where((q) => (q['type'] ?? '').toString() == 'mcq')
      .length;

  List<Map<String, dynamic>> get _selectedQuestions => _questions.where((q) {
    return _selectedQuestionIds.contains((q['id'] ?? '').toString());
  }).toList();

  @override
  void initState() {
    super.initState();
    _initializeScreen();
  }

  Future<void> _initializeScreen() async {
    await _bootstrapUser();
    if (widget.selectionMode) {
      await _loadQuestions();
    } else {
      await Future.wait([_loadQuestions(), _loadSourceFiles()]);
    }
  }

  Future<void> _bootstrapUser() async {
    final prefs = await SharedPreferences.getInstance();
    final adminSession = (prefs.getString('admin_session_username') ?? '')
        .trim();
    final teacherId = (prefs.getString('teacher_id') ?? '').trim();
    final teacherName = (prefs.getString('teacher_session_username') ?? '')
        .trim();

    if (!mounted) return;
    setState(() {
      _isAdmin = adminSession.isNotEmpty;
      _currentUserId = adminSession.isNotEmpty ? 'admin' : teacherId;
      _currentUserName = adminSession.isNotEmpty
          ? adminSession
          : (teacherName.isNotEmpty ? teacherName : 'دكتور');
    });
  }

  Future<void> _loadQuestions() async {
    setState(() => _loading = true);
    try {
      final tf = await ApiService.getQuestionsFromBank(
        department: widget.department,
        level: widget.level,
        subject: widget.subject,
        type: 'tf',
      );
      final mcq = await ApiService.getQuestionsFromBank(
        department: widget.department,
        level: widget.level,
        subject: widget.subject,
        type: 'mcq',
      );
      if (!mounted) return;
      setState(() {
        _questions = [...tf, ...mcq];
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadSourceFiles() async {
    try {
      final files = await ApiService.getQuestionBankSourceFiles(
        department: widget.department,
        level: widget.level,
        subject: widget.subject,
      );
      if (!mounted) return;
      setState(() => _availableSourceFiles = files);
    } catch (_) {}
  }

  Future<void> _importQuestions() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'csv', 'xlsx', 'xls'],
        withData: true,
      );

      if (result == null || result.files.isEmpty) return;

      setState(() => _isParsing = true);

      final file = result.files.first;
      final extension = (file.extension ?? '').toLowerCase();
      Uint8List? bytes = file.bytes;

      if (bytes == null && file.path != null) {
        final ioFile = File(file.path!);
        if (await ioFile.exists()) {
          bytes = await ioFile.readAsBytes();
        }
      }

      if (bytes == null) {
        throw Exception('لا يمكن قراءة الملف. حاول مرة أخرى.');
      }

      late final List<Map<String, dynamic>> questions;
      if (extension == 'pdf') {
        questions = await _parsePdfFile(bytes);
      } else if (extension == 'csv') {
        questions = _parseCsvFile(bytes);
      } else if (extension == 'xlsx' || extension == 'xls') {
        questions = _parseExcelFile(bytes);
      } else {
        throw Exception('صيغة الملف غير مدعومة.');
      }

      if (questions.isEmpty) {
        throw Exception(
          'لم يتم العثور على أسئلة قابلة للاستيراد. راجع التنسيق أو استخدم نموذج الاستيراد المقترح.',
        );
      }

      final existingNormalized = _questions
          .map((q) => _normalizeQuestionText((q['question'] ?? '').toString()))
          .where((q) => q.isNotEmpty)
          .toSet();
      final duplicateIndexes = _findDuplicateIndexes(
        questions,
        existingQuestions: _questions,
      );

      if (!mounted) return;
      setState(() {
        _parsedQuestions = questions;
        _isParsing = false;
      });
      _showReviewDialog(initialDuplicateIndexes: duplicateIndexes);
    } catch (e) {
      if (mounted) {
        setState(() => _isParsing = false);
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              e.toString().replaceFirst('Exception: ', ''),
              style: GoogleFonts.cairo(),
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _uploadSourceFileForTeachers() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'csv', 'xlsx', 'xls'],
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;
      final file = result.files.first;
      Uint8List? bytes = file.bytes;
      if (bytes == null && file.path != null) {
        final ioFile = File(file.path!);
        if (await ioFile.exists()) {
          bytes = await ioFile.readAsBytes();
        }
      }
      if (bytes == null) {
        throw Exception('لا يمكن قراءة الملف المختار.');
      }

      await ApiService.addQuestionBankSourceFile(
        department: widget.department,
        level: widget.level,
        subject: widget.subject,
        uploaderId: _currentUserId.isNotEmpty ? _currentUserId : 'admin',
        uploaderName: _currentUserName.isNotEmpty ? _currentUserName : 'admin',
        fileName: file.name,
        fileBase64: base64Encode(bytes),
      );
      await _loadSourceFiles();
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'تم رفع الملف ليختاره الدكاترة من لوحة الملفات.',
            style: GoogleFonts.cairo(),
          ),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            e.toString().replaceFirst('Exception: ', ''),
            style: GoogleFonts.cairo(),
          ),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _importFromStoredSource(Map<String, dynamic> sourceFile) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final encoded = (sourceFile['fileBase64'] ?? '').toString();
      if (encoded.isEmpty) {
        throw Exception('الملف المرفوع لا يحتوي على بيانات قابلة للتحويل.');
      }
      final bytes = base64Decode(encoded);
      final extension = (sourceFile['fileType'] ?? '').toString().toLowerCase();

      setState(() => _isParsing = true);

      late final List<Map<String, dynamic>> questions;
      if (extension == 'pdf') {
        questions = await _parsePdfFile(bytes);
      } else if (extension == 'csv') {
        questions = _parseCsvFile(bytes);
      } else if (extension == 'xlsx' || extension == 'xls') {
        questions = _parseExcelFile(bytes);
      } else {
        throw Exception('صيغة الملف المرفوع غير مدعومة.');
      }

      final duplicateIndexes = _findDuplicateIndexes(
        questions,
        existingQuestions: _questions,
      );

      if (!mounted) return;
      setState(() {
        _parsedQuestions = questions;
        _isParsing = false;
      });
      _showReviewDialog(initialDuplicateIndexes: duplicateIndexes);
    } catch (e) {
      if (mounted) {
        setState(() => _isParsing = false);
      }
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            e.toString().replaceFirst('Exception: ', ''),
            style: GoogleFonts.cairo(),
          ),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<List<Map<String, dynamic>>> _parsePdfFile(Uint8List bytes) async {
    final document = PdfDocument(inputBytes: bytes);
    final text = PdfTextExtractor(document).extractText();
    document.dispose();

    if (text.trim().isNotEmpty) {
      return _parseTextToQuestions(text);
    }

    throw Exception(
      'الملف PDF لا يحتوي على نص قابل للقراءة. ملفات الـ PDF المصورة تحتاج محرك OCR فعلي، والنسخة الحالية تعرض هذه الحالة بأمان بدل حفظ أسئلة خاطئة.',
    );
  }

  List<Map<String, dynamic>> _parseCsvFile(Uint8List bytes) {
    final content = utf8.decode(bytes, allowMalformed: true);
    final rows = const LineSplitter().convert(content);
    if (rows.isEmpty) return [];
    final parsedRows = rows.map(_splitCsvRow).toList();
    return _parseStructuredRows(parsedRows);
  }

  List<Map<String, dynamic>> _parseExcelFile(Uint8List bytes) {
    final excel = Excel.decodeBytes(bytes);
    final rows = <List<String>>[];
    for (final sheet in excel.tables.values) {
      if (sheet.maxRows == 0) continue;
      for (final row in sheet.rows) {
        rows.add(
          row
              .map((cell) => cell?.value?.toString().trim() ?? '')
              .toList(growable: false),
        );
      }
      if (rows.isNotEmpty) break;
    }
    return _parseStructuredRows(rows);
  }

  List<Map<String, dynamic>> _parseStructuredRows(List<List<String>> rows) {
    if (rows.isEmpty) return [];
    final headers = rows.first.map(_normalizeHeader).toList();
    final questions = <Map<String, dynamic>>[];

    for (final row in rows.skip(1)) {
      if (row.every((cell) => cell.trim().isEmpty)) continue;
      final data = <String, String>{};
      for (var i = 0; i < headers.length; i++) {
        data[headers[i]] = i < row.length ? row[i].trim() : '';
      }
      final question = _questionFromStructuredRow(data);
      if (question != null) {
        questions.add(question);
      }
    }
    return questions;
  }

  Map<String, dynamic>? _questionFromStructuredRow(Map<String, String> data) {
    final questionText = _pickField(data, const [
      'question',
      'questiontext',
      'questiontitle',
      'السؤال',
      'نصالسؤال',
      'questionbody',
    ]);
    if (questionText.isEmpty) return null;

    final explicitType = _pickField(data, const ['type', 'النوع']);
    final option1 = _pickField(data, const ['option1', 'choice1', 'الاختيار1']);
    final option2 = _pickField(data, const ['option2', 'choice2', 'الاختيار2']);
    final option3 = _pickField(data, const ['option3', 'choice3', 'الاختيار3']);
    final option4 = _pickField(data, const ['option4', 'choice4', 'الاختيار4']);
    final options = [
      option1,
      option2,
      option3,
      option4,
    ].where((option) => option.isNotEmpty).toList();

    final answerValue = _pickField(data, const [
      'answer',
      'correctanswer',
      'correct',
      'الإجابةالصحيحة',
      'الاجابةالصحيحة',
      'الإجابة',
      'الجواب',
    ]);
    final difficulty = _pickField(data, const ['difficulty', 'الصعوبة']);
    final degree = _pickField(data, const [
      'degree',
      'mark',
      'score',
      'الدرجة',
    ]);
    final category = _pickField(data, const [
      'category',
      'classification',
      'topic',
      'التصنيف',
    ]);

    final isTf =
        explicitType.toLowerCase() == 'tf' ||
        explicitType.toLowerCase() == 'truefalse' ||
        explicitType.contains('صح') ||
        explicitType.contains('خطأ') ||
        options.isEmpty;

    if (isTf) {
      final tfAnswer = _parseTrueFalse(answerValue) ?? true;
      return {
        'department': widget.department,
        'level': widget.level,
        'subject': widget.subject,
        'type': 'tf',
        'question': questionText,
        'answer': tfAnswer,
        'difficulty': difficulty,
        'degree': degree,
        'category': category,
      };
    }

    final parsedAnswer = _parseMcqAnswer(answerValue, options);
    return {
      'department': widget.department,
      'level': widget.level,
      'subject': widget.subject,
      'type': 'mcq',
      'question': questionText,
      'options': options,
      'answer': parsedAnswer,
      'difficulty': difficulty,
      'degree': degree,
      'category': category,
    };
  }

  List<Map<String, dynamic>> _parseTextToQuestions(String text) {
    final questions = <Map<String, dynamic>>[];
    final lines = text
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();

    Map<String, dynamic>? currentQuestion;
    List<String> currentOptions = [];
    int? correctAnswerIndex;
    bool? correctTFAnswer;

    bool finalizeCurrent() {
      if (currentQuestion == null) return false;
      final questionText = (currentQuestion!['question'] ?? '')
          .toString()
          .trim();
      if (questionText.isEmpty) return false;
      _finalizeQuestion(
        questions,
        currentQuestion!,
        currentOptions,
        correctAnswerIndex,
        correctTFAnswer,
      );
      return true;
    }

    for (final rawLine in lines) {
      final line = _cleanExtractedLine(rawLine);
      if (line.isEmpty) continue;

      if (_isAnswerLine(line)) {
        final answerPart = line.split(RegExp(r'[:：\-]')).last.trim();
        if (currentOptions.isNotEmpty) {
          correctAnswerIndex = _parseMcqAnswer(answerPart, currentOptions);
        } else {
          correctTFAnswer = _parseTrueFalse(answerPart);
        }
        continue;
      }

      if (_isOptionLine(line)) {
        currentOptions.add(_stripOptionPrefix(line));
        continue;
      }

      final tfAnswer = _parseTrueFalse(line);
      if (tfAnswer != null &&
          currentQuestion != null &&
          currentOptions.isEmpty) {
        correctTFAnswer = tfAnswer;
        continue;
      }

      if (_looksLikeQuestionLine(line, currentQuestion, currentOptions)) {
        finalizeCurrent();
        currentQuestion = {
          'department': widget.department,
          'level': widget.level,
          'subject': widget.subject,
          'question': line,
        };
        currentOptions = [];
        correctAnswerIndex = null;
        correctTFAnswer = null;
        continue;
      }

      if (currentQuestion == null) {
        currentQuestion = {
          'department': widget.department,
          'level': widget.level,
          'subject': widget.subject,
          'question': line,
        };
      } else {
        currentQuestion['question'] =
            '${currentQuestion['question']} ${line.trim()}'.trim();
      }
    }

    finalizeCurrent();
    return questions;
  }

  void _finalizeQuestion(
    List<Map<String, dynamic>> questions,
    Map<String, dynamic> q,
    List<String> options,
    int? mcqAns,
    bool? tfAns,
  ) {
    if (options.isNotEmpty) {
      q['type'] = 'mcq';
      q['options'] = List<String>.from(options);
      q['answer'] = (mcqAns != null && mcqAns >= 0 && mcqAns < options.length)
          ? mcqAns
          : 0;
    } else {
      q['type'] = 'tf';
      q['answer'] = tfAns ?? true;
    }
    q.putIfAbsent('difficulty', () => '');
    q.putIfAbsent('degree', () => '');
    q.putIfAbsent('category', () => '');
    questions.add(q);
  }

  void _showReviewDialog({Set<int> initialDuplicateIndexes = const {}}) {
    final duplicateIndexes = <int>{...initialDuplicateIndexes};

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          final validCount = _parsedQuestions.asMap().entries.where((entry) {
            return !duplicateIndexes.contains(entry.key);
          }).length;

          Future<void> editQuestion(int index) async {
            final current = Map<String, dynamic>.from(_parsedQuestions[index]);
            final updated = await showDialog<Map<String, dynamic>>(
              context: context,
              builder: (context) =>
                  _EditImportedQuestionDialog(question: current),
            );
            if (updated == null) return;
            setDialogState(() {
              _parsedQuestions[index] = updated;
              duplicateIndexes
                ..clear()
                ..addAll(
                  _findDuplicateIndexes(
                    _parsedQuestions,
                    existingQuestions: _questions,
                  ),
                );
            });
          }

          return Directionality(
            textDirection: TextDirection.rtl,
            child: AlertDialog(
              title: Row(
                children: [
                  const Icon(LucideIcons.clipboardCheck, color: Colors.green),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'مراجعة الأسئلة المستوردة',
                      style: GoogleFonts.cairo(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ),
                ],
              ),
              content: SizedBox(
                width: double.maxFinite,
                height: 480,
                child: Column(
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.blue.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'القوالب المدعومة الآن',
                            style: GoogleFonts.cairo(
                              fontWeight: FontWeight.bold,
                              color: Colors.blue.shade700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'السؤال | الاختيار 1 | الاختيار 2 | الاختيار 3 | الاختيار 4 | الإجابة الصحيحة | الصعوبة | الدرجة | التصنيف',
                            style: GoogleFonts.cairo(fontSize: 12),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'جاهز للحفظ: $validCount من ${_parsedQuestions.length}',
                            style: GoogleFonts.cairo(
                              fontSize: 12,
                              color: Colors.green.shade700,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: ListView.separated(
                        itemCount: _parsedQuestions.length,
                        separatorBuilder: (_, _) => const Divider(),
                        itemBuilder: (context, index) {
                          final q = _parsedQuestions[index];
                          final isTf = q['type'] == 'tf';
                          final isDuplicate = duplicateIndexes.contains(index);
                          final options = (q['options'] as List<dynamic>? ?? [])
                              .map((option) => option.toString())
                              .toList();
                          return Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: isDuplicate
                                  ? Colors.red.withValues(alpha: 0.06)
                                  : Colors.grey.withValues(alpha: 0.04),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: isDuplicate
                                    ? Colors.red.withValues(alpha: 0.3)
                                    : Colors.grey.withValues(alpha: 0.15),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isTf
                                            ? Colors.orange.withValues(
                                                alpha: 0.12,
                                              )
                                            : Colors.blue.withValues(
                                                alpha: 0.12,
                                              ),
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                      ),
                                      child: Text(
                                        isTf ? 'صح / خطأ' : 'اختيار متعدد',
                                        style: GoogleFonts.cairo(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: isTf
                                              ? Colors.orange.shade800
                                              : Colors.blue.shade800,
                                        ),
                                      ),
                                    ),
                                    const Spacer(),
                                    IconButton(
                                      tooltip: 'تعديل',
                                      onPressed: () => editQuestion(index),
                                      icon: const Icon(
                                        LucideIcons.pencil,
                                        size: 18,
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'حذف',
                                      onPressed: () {
                                        setDialogState(() {
                                          _parsedQuestions.removeAt(index);
                                          duplicateIndexes
                                            ..clear()
                                            ..addAll(
                                              _findDuplicateIndexes(
                                                _parsedQuestions,
                                                existingQuestions: _questions,
                                              ),
                                            );
                                        });
                                      },
                                      icon: const Icon(
                                        LucideIcons.trash2,
                                        size: 18,
                                        color: Colors.red,
                                      ),
                                    ),
                                  ],
                                ),
                                Text(
                                  q['question']?.toString() ?? '',
                                  style: GoogleFonts.cairo(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                if (isDuplicate)
                                  Text(
                                    q['duplicateReason']?.toString() ??
                                        'تم اكتشاف تكرار',
                                    style: GoogleFonts.cairo(
                                      fontSize: 11,
                                      color: Colors.red.shade700,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                if (!isTf)
                                  ...options.asMap().entries.map((entry) {
                                    final isCorrect = entry.key == q['answer'];
                                    return Padding(
                                      padding: const EdgeInsets.only(top: 4),
                                      child: Text(
                                        '${entry.key + 1}. ${entry.value}${isCorrect ? '  (الإجابة الصحيحة)' : ''}',
                                        style: GoogleFonts.cairo(
                                          fontSize: 12,
                                          color: isCorrect
                                              ? Colors.green.shade700
                                              : null,
                                          fontWeight: isCorrect
                                              ? FontWeight.w700
                                              : FontWeight.normal,
                                        ),
                                      ),
                                    );
                                  }),
                                if (isTf)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Text(
                                      'الإجابة: ${q['answer'] == true ? 'صح' : 'خطأ'}',
                                      style: GoogleFonts.cairo(
                                        fontSize: 12,
                                        color: Colors.green.shade700,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    if ((q['difficulty'] ?? '')
                                        .toString()
                                        .isNotEmpty)
                                      _metaChip(
                                        'الصعوبة',
                                        q['difficulty'].toString(),
                                      ),
                                    if ((q['degree'] ?? '')
                                        .toString()
                                        .isNotEmpty)
                                      _metaChip(
                                        'الدرجة',
                                        q['degree'].toString(),
                                      ),
                                    if ((q['category'] ?? '')
                                        .toString()
                                        .isNotEmpty)
                                      _metaChip(
                                        'التصنيف',
                                        q['category'].toString(),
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
              actions: [
                TextButton(
                  onPressed: () {
                    setState(() => _parsedQuestions = []);
                    Navigator.pop(context);
                  },
                  child: Text(
                    'إلغاء',
                    style: GoogleFonts.cairo(color: Colors.red),
                  ),
                ),
                ElevatedButton(
                  onPressed: validCount == 0
                      ? null
                      : () async {
                          Navigator.pop(context);
                          setState(() => _loading = true);
                          var savedCount = 0;
                          var skippedCount = 0;
                          for (var i = 0; i < _parsedQuestions.length; i++) {
                            if (duplicateIndexes.contains(i)) {
                              skippedCount++;
                              continue;
                            }
                            await ApiService.addQuestionToBank(
                              _parsedQuestions[i],
                            );
                            savedCount++;
                          }
                          if (!mounted) return;
                          setState(() {
                            _parsedQuestions = [];
                            _loading = false;
                          });
                          await _loadQuestions();
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'تم حفظ $savedCount سؤال وتخطي $skippedCount سؤال مكرر.',
                                style: GoogleFonts.cairo(),
                              ),
                              backgroundColor: Colors.green,
                            ),
                          );
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                  ),
                  child: Text(
                    'تأكيد وحفظ بنك الأسئلة',
                    style: GoogleFonts.cairo(color: Colors.white),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _addNewQuestion() {
    showDialog(
      context: context,
      builder: (context) => _AddQuestionDialog(
        department: widget.department,
        level: widget.level,
        subject: widget.subject,
        onAdded: _loadQuestions,
      ),
    );
  }

  void _toggleQuestionSelection(Map<String, dynamic> question) {
    final id = (question['id'] ?? '').toString();
    if (id.isEmpty) return;
    final isSelected = _selectedQuestionIds.contains(id);
    if (isSelected) {
      setState(() => _selectedQuestionIds.remove(id));
      return;
    }

    final type = (question['type'] ?? '').toString();
    final limit = type == 'tf' ? widget.maxTfSelection : widget.maxMcqSelection;
    final selectedCount = type == 'tf' ? _selectedTfCount : _selectedMcqCount;
    if (limit > 0 && selectedCount >= limit) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            type == 'tf'
                ? 'وصلت للعدد المطلوب من أسئلة صح/خطأ'
                : 'وصلت للعدد المطلوب من أسئلة الاختيار من متعدد',
            style: GoogleFonts.cairo(),
          ),
        ),
      );
      return;
    }

    setState(() => _selectedQuestionIds.add(id));
  }

  void _confirmSelection() {
    if (_selectedQuestionIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'اختر سؤالاً واحداً على الأقل',
            style: GoogleFonts.cairo(),
          ),
        ),
      );
      return;
    }
    Navigator.pop(context, _selectedQuestions);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        key: _scaffoldKey,
        backgroundColor: theme.scaffoldBackgroundColor,
        drawer: _buildSourceFilesDrawer(theme),
        appBar: AppBar(
          backgroundColor: theme.colorScheme.surface,
          elevation: 0,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.selectionMode ? 'اختيار أسئلة من البنك' : 'بنك الأسئلة',
                style: GoogleFonts.cairo(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              Text(
                widget.subject,
                style: GoogleFonts.cairo(
                  fontSize: 12,
                  color: theme.colorScheme.primary,
                ),
              ),
            ],
          ),
          leading: IconButton(
            icon: Icon(
              LucideIcons.arrowRight,
              color: theme.colorScheme.onSurface,
            ),
            onPressed: () => Navigator.pop(context),
          ),
          actions: [
            if (widget.selectionMode)
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    '$_selectedTfCount/${widget.maxTfSelection} صح/خطأ - $_selectedMcqCount/${widget.maxMcqSelection} اختيار',
                    style: GoogleFonts.cairo(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ),
              ),
            IconButton(
              icon: const Icon(LucideIcons.folderOpen),
              tooltip: 'ملفات بنك الأسئلة',
              onPressed: () => _scaffoldKey.currentState?.openDrawer(),
            ),
            IconButton(
              icon: const Icon(LucideIcons.copy),
              tooltip: 'نسخ نموذج الاستيراد',
              onPressed: _copyImportTemplate,
            ),
            IconButton(
              icon: const Icon(LucideIcons.fileUp),
              tooltip: 'استيراد من PDF / Excel / CSV',
              onPressed: _importQuestions,
            ),
          ],
        ),
        body: _loading || _isParsing
            ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const CircularProgressIndicator(),
                    if (_isParsing) ...[
                      const SizedBox(height: 16),
                      Text(
                        'جارٍ تحليل الملف واستخراج الأسئلة...',
                        style: GoogleFonts.cairo(fontSize: 14),
                      ),
                    ],
                  ],
                ),
              )
            : _questions.isEmpty
            ? _buildEmptyState()
            : ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: _questions.length,
                itemBuilder: (context, index) {
                  final q = _questions[index];
                  return _buildQuestionCard(q, theme);
                },
              ),
        bottomNavigationBar: widget.selectionMode
            ? SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: ElevatedButton.icon(
                    onPressed: _confirmSelection,
                    icon: const Icon(LucideIcons.check, color: Colors.white),
                    label: Text(
                      'استخدام الأسئلة المحددة (${_selectedQuestionIds.length})',
                      style: GoogleFonts.cairo(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
              )
            : null,
        floatingActionButton: FloatingActionButton(
          onPressed: _addNewQuestion,
          backgroundColor: theme.colorScheme.primary,
          child: const Icon(LucideIcons.plus, color: Colors.white),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(LucideIcons.database, size: 64, color: Colors.grey[300]),
            const SizedBox(height: 16),
            Text(
              'لا توجد أسئلة في البنك لهذه المادة',
              style: GoogleFonts.cairo(color: Colors.grey),
            ),
            const SizedBox(height: 8),
            Text(
              'يمكنك الإضافة يدويًا أو الاستيراد من PDF أو Excel أو CSV باستخدام تنسيق عربي أو إنجليزي.',
              textAlign: TextAlign.center,
              style: GoogleFonts.cairo(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSourceFilesDrawer(ThemeData theme) {
    return Drawer(
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  const Icon(LucideIcons.folderOpen, color: AppColors.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'ملفات بنك الأسئلة',
                      style: GoogleFonts.cairo(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'تحديث',
                    onPressed: _loadSourceFiles,
                    icon: const Icon(LucideIcons.refreshCcw, size: 18),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.blue.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _isAdmin
                      ? 'من هنا يقدر المدير الفني يرفع ملفات الأسئلة للدكاترة.'
                      : 'اختَر أي ملف من الملفات المرفوعة ليتم تحويله إلى أسئلة داخل البنك.',
                  style: GoogleFonts.cairo(fontSize: 12),
                ),
              ),
            ),
            if (_isAdmin)
              Padding(
                padding: const EdgeInsets.all(16),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _uploadSourceFileForTeachers,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    icon: const Icon(LucideIcons.upload, color: Colors.white),
                    label: Text(
                      'رفع ملف جديد للدكاترة',
                      style: GoogleFonts.cairo(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
            Expanded(
              child: _availableSourceFiles.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          'لا توجد ملفات مرفوعة لهذه المادة حتى الآن.',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.cairo(color: Colors.grey),
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      itemCount: _availableSourceFiles.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final file = _availableSourceFiles[index];
                        final fileName = (file['fileName'] ?? 'ملف بدون اسم')
                            .toString();
                        final fileType = (file['fileType'] ?? '').toString();
                        final uploader = (file['uploaderName'] ?? 'غير معروف')
                            .toString();
                        return Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: Colors.grey.withValues(alpha: 0.15),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.primary.withValues(
                                        alpha: 0.12,
                                      ),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      fileType.toUpperCase(),
                                      style: GoogleFonts.cairo(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                  ),
                                  const Spacer(),
                                  if (_isAdmin)
                                    IconButton(
                                      tooltip: 'حذف الملف',
                                      onPressed: () async {
                                        await ApiService.deleteQuestionBankSourceFile(
                                          (file['id'] ?? '').toString(),
                                        );
                                        await _loadSourceFiles();
                                      },
                                      icon: const Icon(
                                        LucideIcons.trash2,
                                        size: 18,
                                        color: Colors.red,
                                      ),
                                    ),
                                ],
                              ),
                              Text(
                                fileName,
                                style: GoogleFonts.cairo(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'رفع بواسطة: $uploader',
                                style: GoogleFonts.cairo(fontSize: 12),
                              ),
                              const SizedBox(height: 10),
                              SizedBox(
                                width: double.infinity,
                                child: OutlinedButton.icon(
                                  onPressed: () =>
                                      _importFromStoredSource(file),
                                  icon: const Icon(LucideIcons.fileUp),
                                  label: Text(
                                    'تحويل الملف إلى أسئلة داخل البنك',
                                    style: GoogleFonts.cairo(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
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

  Widget _buildQuestionCard(Map<String, dynamic> q, ThemeData theme) {
    final isTf = q['type'] == 'tf';
    final id = (q['id'] ?? '').toString();
    final isSelected = _selectedQuestionIds.contains(id);
    final options = (q['options'] as List<dynamic>? ?? [])
        .map((option) => option.toString())
        .toList();
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
        side: isSelected
            ? BorderSide(color: theme.colorScheme.primary, width: 2)
            : BorderSide.none,
      ),
      elevation: 2,
      child: InkWell(
        onTap: widget.selectionMode ? () => _toggleQuestionSelection(q) : null,
        borderRadius: BorderRadius.circular(15),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      isTf ? 'صح / خطأ' : 'اختيار متعدد',
                      style: GoogleFonts.cairo(
                        fontSize: 10,
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  widget.selectionMode
                      ? Checkbox(
                          value: isSelected,
                          onChanged: (_) => _toggleQuestionSelection(q),
                        )
                      : IconButton(
                          icon: const Icon(
                            LucideIcons.trash2,
                            size: 18,
                            color: Colors.red,
                          ),
                          onPressed: () async {
                            await ApiService.deleteQuestionFromBank(q['id']);
                            _loadQuestions();
                          },
                        ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                q['question']?.toString() ?? '',
                style: GoogleFonts.cairo(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 12),
              if (isTf)
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.green.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: Colors.green.withValues(alpha: 0.2),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        LucideIcons.checkCircle2,
                        size: 16,
                        color: Colors.green,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'الإجابة الصحيحة: ${q['answer'] == true ? 'صح' : 'خطأ'}',
                          style: GoogleFonts.cairo(
                            color: Colors.green,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else
                ...options.asMap().entries.map((entry) {
                  final isCorrect = entry.key == q['answer'];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      children: [
                        Icon(
                          isCorrect
                              ? LucideIcons.checkCircle2
                              : LucideIcons.circle,
                          size: 14,
                          color: isCorrect ? Colors.green : Colors.grey,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            entry.value,
                            style: GoogleFonts.cairo(
                              fontSize: 13,
                              color: isCorrect ? Colors.green : null,
                              fontWeight: isCorrect ? FontWeight.bold : null,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if ((q['difficulty'] ?? '').toString().isNotEmpty)
                    _metaChip('الصعوبة', q['difficulty'].toString()),
                  if ((q['degree'] ?? '').toString().isNotEmpty)
                    _metaChip('الدرجة', q['degree'].toString()),
                  if ((q['category'] ?? '').toString().isNotEmpty)
                    _metaChip('التصنيف', q['category'].toString()),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _metaChip(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.grey.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        '$label: $value',
        style: GoogleFonts.cairo(fontSize: 11, fontWeight: FontWeight.w600),
      ),
    );
  }

  Future<void> _copyImportTemplate() async {
    const template =
        'السؤال,الاختيار 1,الاختيار 2,الاختيار 3,الاختيار 4,الإجابة الصحيحة,الصعوبة,الدرجة,التصنيف';
    await Clipboard.setData(const ClipboardData(text: template));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('تم نسخ نموذج الاستيراد.', style: GoogleFonts.cairo()),
      ),
    );
  }

  String _normalizeQuestionText(String value) {
    return value
        .toLowerCase()
        .replaceAll(
          RegExp(r'[^\u0600-\u06FFa-z0-9]+', caseSensitive: false),
          '',
        )
        .trim();
  }

  String _cleanExtractedLine(String line) {
    return line
        .replaceAll('•', '')
        .replaceAll('●', '')
        .replaceAll('■', '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  bool _looksLikeQuestionLine(
    String line,
    Map<String, dynamic>? currentQuestion,
    List<String> currentOptions,
  ) {
    if (currentQuestion == null) return true;
    if (currentOptions.isNotEmpty &&
        !_isOptionLine(line) &&
        !_isAnswerLine(line)) {
      return true;
    }
    return line.endsWith('?') ||
        line.endsWith('؟') ||
        line.startsWith('س') ||
        line.toLowerCase().startsWith('q') ||
        line.toLowerCase().startsWith('question');
  }

  bool _isOptionLine(String line) {
    return RegExp(
      r'^((?:option|choice)\s*[1-4]|[abcd]|[أبجدهـو])\s*[\.\-:\)\]،]?\s+',
      caseSensitive: false,
    ).hasMatch(line);
  }

  String _stripOptionPrefix(String line) {
    return line
        .replaceFirst(
          RegExp(
            r'^((?:option|choice)\s*[1-4]|[abcd]|[أبجدهـو])\s*[\.\-:\)\]،]?\s+',
            caseSensitive: false,
          ),
          '',
        )
        .trim();
  }

  bool _isAnswerLine(String line) {
    return RegExp(
      r'^(answer|correct answer|correct|الإجابة|الاجابة|الجواب)\s*[:：\-]',
      caseSensitive: false,
    ).hasMatch(line);
  }

  int _parseMcqAnswer(String answerValue, List<String> options) {
    final normalized = answerValue.trim().toLowerCase();
    const answerMap = {
      'a': 0,
      '1': 0,
      'أ': 0,
      'ا': 0,
      'b': 1,
      '2': 1,
      'ب': 1,
      'c': 2,
      '3': 2,
      'ج': 2,
      'd': 3,
      '4': 3,
      'د': 3,
    };
    for (final entry in answerMap.entries) {
      if (normalized == entry.key || normalized.startsWith('${entry.key}.')) {
        return entry.value;
      }
    }
    final byText = options.indexWhere(
      (option) => option.trim().toLowerCase() == normalized,
    );
    return byText >= 0 ? byText : 0;
  }

  bool? _parseTrueFalse(String value) {
    final normalized = value.trim().toLowerCase();
    if (normalized.contains('صح') ||
        normalized.contains('true') ||
        normalized == 't' ||
        normalized == '✔' ||
        normalized == '✓') {
      return true;
    }
    if (normalized.contains('خطأ') ||
        normalized.contains('false') ||
        normalized == 'f' ||
        normalized == '✘' ||
        normalized == '✗') {
      return false;
    }
    return null;
  }

  String _normalizeHeader(String header) {
    return header.toLowerCase().replaceAll(RegExp(r'[\s_\-]+'), '');
  }

  String _pickField(Map<String, String> data, List<String> keys) {
    for (final key in keys) {
      final normalized = _normalizeHeader(key);
      if (data.containsKey(normalized) && data[normalized]!.trim().isNotEmpty) {
        return data[normalized]!.trim();
      }
    }
    return '';
  }

  List<String> _splitCsvRow(String row) {
    final values = <String>[];
    var buffer = StringBuffer();
    var inQuotes = false;
    for (var i = 0; i < row.length; i++) {
      final char = row[i];
      if (char == '"') {
        final escapedQuote =
            inQuotes && i + 1 < row.length && row[i + 1] == '"';
        if (escapedQuote) {
          buffer.write('"');
          i++;
        } else {
          inQuotes = !inQuotes;
        }
      } else if (char == ',' && !inQuotes) {
        values.add(buffer.toString().trim());
        buffer = StringBuffer();
      } else {
        buffer.write(char);
      }
    }
    values.add(buffer.toString().trim());
    return values;
  }

  Set<int> _findDuplicateIndexes(
    List<Map<String, dynamic>> questions, {
    required List<Map<String, dynamic>> existingQuestions,
  }) {
    final duplicateIndexes = <int>{};
    final existingNormalized = existingQuestions
        .map((q) => _normalizeQuestionText((q['question'] ?? '').toString()))
        .where((q) => q.isNotEmpty)
        .toSet();
    final seenInBatch = <String>{};

    for (var i = 0; i < questions.length; i++) {
      final normalized = _normalizeQuestionText(
        (questions[i]['question'] ?? '').toString(),
      );
      questions[i].remove('duplicateReason');
      if (normalized.isEmpty) {
        duplicateIndexes.add(i);
        questions[i]['duplicateReason'] = 'سؤال فارغ';
        continue;
      }
      if (existingNormalized.contains(normalized)) {
        duplicateIndexes.add(i);
        questions[i]['duplicateReason'] = 'موجود مسبقًا في بنك الأسئلة';
        continue;
      }
      if (!seenInBatch.add(normalized)) {
        duplicateIndexes.add(i);
        questions[i]['duplicateReason'] = 'مكرر داخل الملف نفسه';
      }
    }

    return duplicateIndexes;
  }
}

class _AddQuestionDialog extends StatefulWidget {
  final String department;
  final String level;
  final String subject;
  final VoidCallback onAdded;

  const _AddQuestionDialog({
    required this.department,
    required this.level,
    required this.subject,
    required this.onAdded,
  });

  @override
  State<_AddQuestionDialog> createState() => _AddQuestionDialogState();
}

class _AddQuestionDialogState extends State<_AddQuestionDialog> {
  final _questionController = TextEditingController();
  final _difficultyController = TextEditingController();
  final _degreeController = TextEditingController();
  final _categoryController = TextEditingController();
  final _optionControllers = List.generate(4, (_) => TextEditingController());
  String _type = 'mcq';
  int _correctIdx = 0;
  bool _tfCorrect = true;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        title: Text(
          'إضافة سؤال جديد',
          style: GoogleFonts.cairo(fontWeight: FontWeight.bold),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: _type,
                items: [
                  DropdownMenuItem(
                    value: 'mcq',
                    child: Text('اختيار متعدد', style: GoogleFonts.cairo()),
                  ),
                  DropdownMenuItem(
                    value: 'tf',
                    child: Text('صح / خطأ', style: GoogleFonts.cairo()),
                  ),
                ],
                onChanged: (value) => setState(() => _type = value!),
                decoration: const InputDecoration(labelText: 'نوع السؤال'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _questionController,
                decoration: const InputDecoration(labelText: 'نص السؤال'),
                maxLines: 2,
              ),
              const SizedBox(height: 12),
              if (_type == 'mcq') ...[
                ...List.generate(
                  4,
                  (i) => Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _optionControllers[i],
                          decoration: InputDecoration(
                            labelText: 'الاختيار ${i + 1}',
                          ),
                        ),
                      ),
                      Radio<int>(
                        value: i,
                        groupValue: _correctIdx,
                        onChanged: (value) =>
                            setState(() => _correctIdx = value!),
                      ),
                    ],
                  ),
                ),
              ] else ...[
                Row(
                  children: [
                    Expanded(
                      child: RadioListTile<bool>(
                        title: Text('صح', style: GoogleFonts.cairo()),
                        value: true,
                        groupValue: _tfCorrect,
                        onChanged: (value) =>
                            setState(() => _tfCorrect = value!),
                      ),
                    ),
                    Expanded(
                      child: RadioListTile<bool>(
                        title: Text('خطأ', style: GoogleFonts.cairo()),
                        value: false,
                        groupValue: _tfCorrect,
                        onChanged: (value) =>
                            setState(() => _tfCorrect = value!),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 8),
              TextField(
                controller: _difficultyController,
                decoration: const InputDecoration(labelText: 'الصعوبة'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _degreeController,
                decoration: const InputDecoration(labelText: 'الدرجة'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _categoryController,
                decoration: const InputDecoration(labelText: 'التصنيف'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('إلغاء', style: GoogleFonts.cairo()),
          ),
          ElevatedButton(
            onPressed: () async {
              if (_questionController.text.trim().isEmpty) return;
              final question = {
                'department': widget.department,
                'level': widget.level,
                'subject': widget.subject,
                'type': _type,
                'question': _questionController.text.trim(),
                'options': _type == 'mcq'
                    ? _optionControllers
                          .map((controller) => controller.text.trim())
                          .toList()
                    : null,
                'answer': _type == 'mcq' ? _correctIdx : _tfCorrect,
                'difficulty': _difficultyController.text.trim(),
                'degree': _degreeController.text.trim(),
                'category': _categoryController.text.trim(),
              };
              await ApiService.addQuestionToBank(question);
              widget.onAdded();
              if (mounted) Navigator.pop(context);
            },
            child: Text('إضافة', style: GoogleFonts.cairo()),
          ),
        ],
      ),
    );
  }
}

class _EditImportedQuestionDialog extends StatefulWidget {
  final Map<String, dynamic> question;

  const _EditImportedQuestionDialog({required this.question});

  @override
  State<_EditImportedQuestionDialog> createState() =>
      _EditImportedQuestionDialogState();
}

class _EditImportedQuestionDialogState
    extends State<_EditImportedQuestionDialog> {
  late final TextEditingController _questionController;
  late final TextEditingController _difficultyController;
  late final TextEditingController _degreeController;
  late final TextEditingController _categoryController;
  late final List<TextEditingController> _optionControllers;
  late String _type;
  late int _correctIdx;
  late bool _tfCorrect;

  @override
  void initState() {
    super.initState();
    _type = (widget.question['type'] ?? 'mcq').toString();
    _questionController = TextEditingController(
      text: (widget.question['question'] ?? '').toString(),
    );
    _difficultyController = TextEditingController(
      text: (widget.question['difficulty'] ?? '').toString(),
    );
    _degreeController = TextEditingController(
      text: (widget.question['degree'] ?? '').toString(),
    );
    _categoryController = TextEditingController(
      text: (widget.question['category'] ?? '').toString(),
    );
    final options = (widget.question['options'] as List<dynamic>? ?? [])
        .map((option) => option.toString())
        .toList();
    _optionControllers = List.generate(
      4,
      (index) => TextEditingController(
        text: index < options.length ? options[index] : '',
      ),
    );
    _correctIdx = (widget.question['answer'] is int)
        ? widget.question['answer'] as int
        : 0;
    _tfCorrect = widget.question['answer'] == true;
  }

  @override
  void dispose() {
    _questionController.dispose();
    _difficultyController.dispose();
    _degreeController.dispose();
    _categoryController.dispose();
    for (final controller in _optionControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        title: Text(
          'تعديل السؤال قبل الحفظ',
          style: GoogleFonts.cairo(fontWeight: FontWeight.bold),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: _type,
                items: [
                  DropdownMenuItem(
                    value: 'mcq',
                    child: Text('اختيار متعدد', style: GoogleFonts.cairo()),
                  ),
                  DropdownMenuItem(
                    value: 'tf',
                    child: Text('صح / خطأ', style: GoogleFonts.cairo()),
                  ),
                ],
                onChanged: (value) => setState(() => _type = value!),
                decoration: const InputDecoration(labelText: 'نوع السؤال'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _questionController,
                decoration: const InputDecoration(labelText: 'نص السؤال'),
                maxLines: 3,
              ),
              const SizedBox(height: 12),
              if (_type == 'mcq') ...[
                ...List.generate(
                  4,
                  (i) => Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _optionControllers[i],
                          decoration: InputDecoration(
                            labelText: 'الاختيار ${i + 1}',
                          ),
                        ),
                      ),
                      Radio<int>(
                        value: i,
                        groupValue: _correctIdx,
                        onChanged: (value) =>
                            setState(() => _correctIdx = value!),
                      ),
                    ],
                  ),
                ),
              ] else ...[
                Row(
                  children: [
                    Expanded(
                      child: RadioListTile<bool>(
                        title: Text('صح', style: GoogleFonts.cairo()),
                        value: true,
                        groupValue: _tfCorrect,
                        onChanged: (value) =>
                            setState(() => _tfCorrect = value!),
                      ),
                    ),
                    Expanded(
                      child: RadioListTile<bool>(
                        title: Text('خطأ', style: GoogleFonts.cairo()),
                        value: false,
                        groupValue: _tfCorrect,
                        onChanged: (value) =>
                            setState(() => _tfCorrect = value!),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 8),
              TextField(
                controller: _difficultyController,
                decoration: const InputDecoration(labelText: 'الصعوبة'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _degreeController,
                decoration: const InputDecoration(labelText: 'الدرجة'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _categoryController,
                decoration: const InputDecoration(labelText: 'التصنيف'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('إلغاء', style: GoogleFonts.cairo()),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context, {
                ...widget.question,
                'type': _type,
                'question': _questionController.text.trim(),
                'options': _type == 'mcq'
                    ? _optionControllers
                          .map((controller) => controller.text.trim())
                          .where((value) => value.isNotEmpty)
                          .toList()
                    : null,
                'answer': _type == 'mcq' ? _correctIdx : _tfCorrect,
                'difficulty': _difficultyController.text.trim(),
                'degree': _degreeController.text.trim(),
                'category': _categoryController.text.trim(),
              });
            },
            child: Text('حفظ التعديل', style: GoogleFonts.cairo()),
          ),
        ],
      ),
    );
  }
}
