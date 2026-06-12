import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../constants/theme.dart';
import '../models/live_lecture_models.dart';
import '../providers/accessibility_provider.dart';
import '../services/live_lecture_controller.dart';
import 'image_viewer_screen.dart';
import 'pdf_viewer_screen.dart';
import '../widgets/accessible_action.dart';
import '../widgets/live_lecture_chat_panel.dart';
import '../widgets/live_lecture_control_bar.dart';
import '../widgets/live_lecture_hand_raise_indicator.dart';
import '../widgets/live_lecture_participants_panel.dart';
import '../widgets/live_lecture_video_section.dart';

class LiveLectureScreen extends StatelessWidget {
  final String channelName;
  final String userName;
  final bool isTeacher;
  final String? levelId;
  final String? subjectId;
  final String? userId;

  const LiveLectureScreen({
    super.key,
    required this.channelName,
    required this.userName,
    required this.isTeacher,
    this.levelId,
    this.subjectId,
    this.userId,
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => LiveLectureController(
        channelName: channelName,
        userName: userName,
        isTeacher: isTeacher,
        levelId: levelId,
        subjectId: subjectId,
        userId: userId,
      )..initialize(),
      child: const _LiveLectureView(),
    );
  }
}

class _LiveLectureView extends StatelessWidget {
  const _LiveLectureView();

  @override
  Widget build(BuildContext context) {
    return Consumer<LiveLectureController>(
      builder: (context, controller, _) => Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          backgroundColor: const Color(0xFFF2F5FA),
          appBar: _buildAppBar(context, controller),
          body: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: controller.loading
                ? _buildLoadingState(context)
                : controller.error != null
                ? _buildMessage(
                    context,
                    icon: Icons.wifi_off_rounded,
                    title: 'تعذر فتح المحاضرة',
                    message: controller.error!,
                    actionText: 'إعادة المحاولة',
                    onAction: controller.loadSession,
                  )
                : _buildMeetingLayout(context, controller),
          ),
          bottomNavigationBar: (controller.loading || controller.error != null)
              ? null
              : _buildBottomControls(context, controller),
        ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(
    BuildContext context,
    LiveLectureController controller,
  ) {
    final accessibility = context.watch<AccessibilityProvider>();
    final connectionColor = controller.isReconnecting
        ? Colors.orange
        : controller.meetingActive
        ? Colors.green
        : controller.meetingError != null
        ? Colors.red
        : AppColors.primary;
    return AppBar(
      toolbarHeight: 78,
      backgroundColor: Colors.white,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      titleSpacing: 0,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_new_rounded),
        onPressed: () async {
          await controller.leaveLecture();
          if (context.mounted) Navigator.pop(context);
        },
      ),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            controller.channelName,
            style: GoogleFonts.cairo(fontWeight: FontWeight.bold, fontSize: 18),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: connectionColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                controller.connectionLabel,
                style: GoogleFonts.cairo(
                  fontSize: 12,
                  color: context.appTextLight,
                ),
              ),
            ],
          ),
        ],
      ),
      actions: [
        AccessibleAction(
          label: 'زر نسخ رابط المحاضرة',
          child: IconButton(
            tooltip: 'نسخ الرابط',
            onPressed: () async {
              await Clipboard.setData(
                ClipboardData(text: controller.meetingUri.toString()),
              );
              if (context.mounted) {
                _showSnackBar(context, 'تم نسخ رابط المحاضرة.');
                AccessibleAction.announce(context, 'تم نسخ رابط المحاضرة');
              }
            },
            icon: const Icon(Icons.link_rounded),
          ),
        ),
        AccessibleAction(
          label: 'زر عرض المشاركين',
          child: IconButton(
            tooltip: 'المشاركون',
            onPressed: () => _openParticipantsSheet(context, controller),
            icon: const Icon(Icons.groups_2_outlined),
          ),
        ),
        if (accessibility.screenReaderHintsEnabled)
          IconButton(
            tooltip: 'قراءة عنوان المحاضرة',
            onPressed: () {
              AccessibleAction.announce(
                context,
                'أنت الآن داخل محاضرة ${controller.channelName}. الحالة الحالية ${controller.connectionLabel}',
              );
            },
            icon: const Icon(Icons.record_voice_over_rounded),
          ),
      ],
    );
  }

  Widget _buildLoadingState(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 92,
            height: 92,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.primary.withValues(alpha: 0.08),
            ),
            child: const Center(child: CircularProgressIndicator()),
          ),
          const SizedBox(height: 18),
          Text(
            'جارٍ تجهيز المحاضرة...',
            style: GoogleFonts.cairo(fontWeight: FontWeight.bold, fontSize: 18),
          ),
          const SizedBox(height: 8),
          Text(
            'نحمّل الجلسة ونهيئ أدوات المحاضرة للطالب والمعلم.',
            style: GoogleFonts.cairo(color: context.appTextLight),
          ),
        ],
      ),
    );
  }

  Widget _buildMeetingLayout(
    BuildContext context,
    LiveLectureController controller,
  ) {
    final accessibility = context.watch<AccessibilityProvider>();
    final session = controller.session;
    if (session == null) {
      return _buildMessage(
        context,
        icon: Icons.videocam_off_rounded,
        title: controller.isTeacher
            ? 'لم تبدأ المحاضرة'
            : 'لا توجد محاضرة نشطة الآن',
        message: controller.isTeacher
            ? 'اضغط إعادة المحاولة لبدء جلسة جديدة على السيرفر.'
            : 'اطلب من المعلم بدء المحاضرة ثم اضغط تحديث.',
        actionText: 'إعادة المحاولة',
        onAction: controller.loadSession,
      );
    }

    final roomState = controller.roomState;
    final raised =
        roomState?.raisedHands().where((p) => !p.isTeacher).toList() ??
        const <LectureParticipant>[];
    final quiz = roomState?.quiz;
    final attendanceCheck = controller.attendanceCheck;

    return Column(
      children: [
        if ((roomState?.recordingEnabled ?? false) &&
            accessibility.visualAlertsEnabled)
          _banner(
            context,
            title: 'المحاضرة يتم تسجيلها',
            message: 'مؤشر التسجيل مفعّل الآن للمعلم والطلاب.',
            color: const Color(0xFFB71C1C),
            icon: Icons.radio_button_checked_rounded,
          ),
        if (controller.isReconnecting && accessibility.visualAlertsEnabled)
          _banner(
            context,
            title: 'جاري إعادة الاتصال...',
            message:
                'سنحاول إعادة الدخول للجلسة تلقائيًا مع الحفاظ على إعداداتك.',
            color: Colors.orange,
            icon: Icons.wifi_find_rounded,
            actionLabel: 'إعادة المحاولة',
            onAction: controller.openVideoRoom,
          ),
        if (raised.isNotEmpty &&
            controller.isTeacher &&
            accessibility.visualAlertsEnabled)
          HandRaiseIndicator(
            title: 'يوجد طلاب رفعوا أيديهم',
            message: raised.take(3).map((e) => e.name).join('، '),
            onTap: () => _openParticipantsSheet(context, controller),
          ),
        if (!controller.isTeacher &&
            (roomState?.studentMicLocked ?? false) &&
            accessibility.visualAlertsEnabled)
          _banner(
            context,
            title: 'الميكروفونات تحت إذن المعلم',
            message: 'يمكنك رفع اليد أو انتظار السماح بفتح الميكروفون.',
            color: Colors.orange,
            icon: Icons.lock_outline_rounded,
          ),
        if (roomState?.presentedFile != null &&
            accessibility.visualAlertsEnabled)
          _banner(
            context,
            title: 'المعلم يعرض ملفًا الآن',
            message: roomState!.presentedFile!.name,
            color: AppColors.cardBlueIcon,
            icon: Icons.file_present_outlined,
            actionLabel: 'فتح الملف',
            onAction: () =>
                _openPresentedFile(context, roomState.presentedFile!),
          ),
        if (!controller.isTeacher &&
            quiz != null &&
            quiz.active &&
            accessibility.visualAlertsEnabled)
          _banner(
            context,
            title: 'اختبار سريع',
            message: quiz.question,
            color: AppColors.cardOrangeIcon,
            icon: Icons.quiz_outlined,
            actionLabel: 'الإجابة الآن',
            onAction: () => _openQuizSheet(context, controller, quiz),
          ),
        if (!controller.isTeacher &&
            attendanceCheck != null &&
            attendanceCheck.status == AttendanceCheckStatus.activeCheck)
          _buildStudentAttendanceCheckBanner(
            context,
            controller,
            attendanceCheck,
          ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
            children: [
              Selector<
                LiveLectureController,
                ({
                  bool active,
                  String room,
                  String code,
                  String time,
                  int count,
                })
              >(
                selector: (_, c) => (
                  active: c.meetingActive,
                  room: (c.session?['roomName'] ?? c.fallbackRoomName)
                      .toString(),
                  code: (c.session?['code'] ?? '').toString(),
                  time: c.remainingTime(),
                  count: c.roomState?.activeParticipantCount ?? 0,
                ),
                builder: (_, data, __) => VideoSection(
                  channelName: controller.channelName,
                  isTeacher: controller.isTeacher,
                  isMeetingActive: data.active,
                  roomName: data.room,
                  joinCode: data.code,
                  remainingTime: data.time,
                  participantCount: data.count,
                ),
              ),
              const SizedBox(height: 16),
              _buildOverviewCards(context, controller),
              const SizedBox(height: 16),
              if (accessibility.hearingSupportEnabled &&
                  accessibility.lectureSummaryEnabled)
                _buildLectureTextSummary(context, controller),
              if (accessibility.hearingSupportEnabled &&
                  accessibility.lectureSummaryEnabled)
                const SizedBox(height: 16),
              if (accessibility.hearingSupportEnabled &&
                  accessibility.liveCaptionsEnabled)
                _buildLiveCaptionsPanel(context, controller),
              if (accessibility.hearingSupportEnabled &&
                  accessibility.liveCaptionsEnabled)
                const SizedBox(height: 16),
              if (controller.isTeacher)
                _buildTeacherTools(context, controller)
              else
                _buildStudentTools(context, controller),
              const SizedBox(height: 16),
              if (controller.isTeacher &&
                  (controller.roomState?.participants.values.any(
                        (p) => p.joinTime != null,
                      ) ??
                      false))
                _buildAttendancePanel(context, controller),
              if (controller.isTeacher && attendanceCheck != null) ...[
                const SizedBox(height: 16),
                _buildAttendanceCheckReport(
                  context,
                  controller,
                  attendanceCheck,
                ),
              ],
              if (controller.isTeacher && quiz != null) ...[
                const SizedBox(height: 16),
                _buildTeacherQuizPanel(context, controller, quiz),
              ],
              if (controller.meetingError != null) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.cardRedBg,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.error_outline_rounded,
                        color: AppColors.cardRedIcon,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          controller.meetingError!,
                          style: GoogleFonts.cairo(color: context.appText),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 84),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildOverviewCards(
    BuildContext context,
    LiveLectureController controller,
  ) {
    final presentedFile = controller.roomState?.presentedFile;
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 1.35,
      children: [
        _summaryCard(
          context,
          title: 'المحاضر',
          value: controller.isTeacher
              ? controller.displayName
              : (controller.session?['teacherId'] ?? '-').toString(),
          subtitle: controller.isTeacher
              ? 'أنت تدير الجلسة الآن'
              : 'المعلم المسؤول عن الجلسة',
          color: AppColors.cardBlueIcon,
          background: AppColors.cardBlueBg,
          icon: Icons.school_outlined,
        ),
        _summaryCard(
          context,
          title: 'حالة التسجيل',
          value: controller.roomState?.recordingEnabled == true
              ? 'جاري التسجيل'
              : 'متوقف',
          subtitle: 'يمكن تشغيل المؤشر محليًا وربطه لاحقًا بخدمة التسجيل',
          color: AppColors.cardRedIcon,
          background: AppColors.cardRedBg,
          icon: Icons.radio_button_checked_outlined,
        ),
        _summaryCard(
          context,
          title: 'الملف المعروض',
          value: presentedFile?.name ?? 'لا يوجد ملف',
          subtitle: presentedFile == null
              ? 'يمكن للمعلم عرض PDF أو صورة أو PowerPoint'
              : 'آخر تحديث: ${_formatTime(presentedFile.sharedAt)}',
          color: AppColors.cardTealIcon,
          background: AppColors.cardTealBg,
          icon: Icons.insert_drive_file_outlined,
        ),
        _summaryCard(
          context,
          title: 'رفع اليد',
          value: '${controller.roomState?.raisedHands().length ?? 0}',
          subtitle: controller.isTeacher
              ? 'طلاب ينتظرون الدور'
              : controller.handStatusText(),
          color: AppColors.accentOrange,
          background: AppColors.cardOrangeBg,
          icon: Icons.waving_hand_outlined,
        ),
      ],
    );
  }

  Widget _buildLectureTextSummary(
    BuildContext context,
    LiveLectureController controller,
  ) {
    final notes = (controller.roomState?.whiteboardNotes ?? '').trim();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.amber.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.amber.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.subtitles_outlined, color: Colors.amber),
              const SizedBox(width: 8),
              Text(
                'ملخص نصي للمحاضرة',
                style: GoogleFonts.cairo(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            notes.isEmpty
                ? 'عند تفعيل هذا الوضع، يمكن للمعلم كتابة النقاط الأساسية هنا لمساندة الطلاب من ذوي الإعاقة السمعية.'
                : notes,
            style: GoogleFonts.cairo(height: 1.7, color: context.appText),
          ),
        ],
      ),
    );
  }

  Widget _buildLiveCaptionsPanel(
    BuildContext context,
    LiveLectureController controller,
  ) {
    final hasSummaryNotes = (controller.roomState?.whiteboardNotes ?? '')
        .trim()
        .isNotEmpty;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.blue.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.blue.withValues(alpha: 0.24)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.closed_caption_outlined, color: Colors.blue),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'الترجمة النصية الفورية',
                  style: GoogleFonts.cairo(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'هذه الميزة جاهزة للربط مع خدمة Speech-to-Text أو Web API لاحقًا. حاليًا يعتمد التطبيق على الملخص النصي وملاحظات المعلم كبديل واضح وآمن.',
            style: GoogleFonts.cairo(height: 1.7, color: context.appText),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(
                hasSummaryNotes ? Icons.task_alt : Icons.info_outline,
                size: 18,
                color: hasSummaryNotes ? Colors.green : Colors.orange,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  hasSummaryNotes
                      ? 'يوجد ملخص نصي متاح الآن ويمكن الاعتماد عليه أثناء المحاضرة.'
                      : 'لا يوجد ملخص نصي كافٍ الآن. يفضّل من المعلم تحديث السبورة النصية أثناء الشرح.',
                  style: GoogleFonts.cairo(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: context.appText,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _summaryCard(
    BuildContext context, {
    required String title,
    required String value,
    required String subtitle,
    required Color color,
    required Color background,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color),
          const Spacer(),
          Text(
            title,
            style: GoogleFonts.cairo(fontSize: 12, color: context.appTextLight),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.cairo(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: context.appText,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.cairo(
              fontSize: 11,
              height: 1.4,
              color: context.appTextLight,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTeacherTools(
    BuildContext context,
    LiveLectureController controller,
  ) {
    return _toolSection(
      context,
      title: 'أدوات المعلم',
      subtitle: 'التحكم في القاعة والملفات والطلاب أثناء الشرح.',
      children: [
        _featureCard(
          context,
          title: 'مشاركة الشاشة',
          subtitle: controller.screenSharing
              ? 'جارية الآن'
              : 'اعرض الشرح مباشرة',
          icon: Icons.present_to_all_rounded,
          color: AppColors.cardBlueIcon,
          onTap: () async {
            final message = await controller.toggleScreenShare();
            if (message != null && context.mounted) {
              _showSnackBar(context, message);
            }
          },
        ),
        _featureCard(
          context,
          title: 'تحقق حضور',
          subtitle: controller.attendanceCheck?.isActive == true
              ? 'قيد التشغيل الآن'
              : 'إرسال تأكيد متابعة مفاجئ',
          icon: Icons.fact_check_outlined,
          color: Colors.teal,
          onTap: () => _openAttendanceCheckDialog(context, controller),
        ),
        _featureCard(
          context,
          title: 'عرض ملف',
          subtitle: 'PDF أو صورة أو PowerPoint',
          icon: Icons.slideshow_outlined,
          color: AppColors.cardTealIcon,
          onTap: () => _pickAndPresentFile(context, controller),
        ),
        _featureCard(
          context,
          title: 'كتم الجميع',
          subtitle: 'إرسال أمر كتم للطلاب',
          icon: Icons.volume_off_outlined,
          color: AppColors.cardRedIcon,
          onTap: () {
            final message = controller.muteAllStudents();
            if (message != null) _showSnackBar(context, message);
          },
        ),
        _featureCard(
          context,
          title: 'قفل الميكروفونات',
          subtitle: controller.roomState?.studentMicLocked == true
              ? 'مفعّل'
              : 'السماح للطلاب بفتح الميكروفون',
          icon: Icons.lock_person_outlined,
          color: AppColors.accentOrange,
          onTap: () {
            final message = controller.toggleStudentMicLock();
            if (message != null) _showSnackBar(context, message);
          },
        ),
        _featureCard(
          context,
          title: 'السبورة',
          subtitle: 'ملاحظات وشرح حي',
          icon: Icons.draw_outlined,
          color: Colors.indigo,
          onTap: () => _openWhiteboard(context, controller),
        ),
        _featureCard(
          context,
          title: 'اختبار سريع',
          subtitle: 'سؤال واختيارات فورية',
          icon: Icons.quiz_outlined,
          color: Colors.deepPurple,
          onTap: () => _openQuizComposer(context, controller),
        ),
      ],
    );
  }

  Widget _buildStudentTools(
    BuildContext context,
    LiveLectureController controller,
  ) {
    return _toolSection(
      context,
      title: 'لوحة الطالب',
      subtitle: 'تابع الشرح وتفاعل مع المعلم من نفس الشاشة.',
      children: [
        _featureCard(
          context,
          title: 'رفع اليد',
          subtitle: controller.handStatusText(),
          icon: Icons.waving_hand_outlined,
          color: Colors.deepPurple,
          onTap: () {
            final message = controller.toggleHandRaise();
            if (message != null) _showSnackBar(context, message);
          },
        ),
        _featureCard(
          context,
          title: 'الملف المعروض',
          subtitle:
              controller.roomState?.presentedFile?.name ??
              'في انتظار مشاركة المعلم',
          icon: Icons.file_present_outlined,
          color: AppColors.cardBlueIcon,
          onTap: () {
            final file = controller.roomState?.presentedFile;
            if (file == null) {
              _showSnackBar(context, 'لا يوجد ملف معروض حاليًا.');
              return;
            }
            _openPresentedFile(context, file);
          },
        ),
        _featureCard(
          context,
          title: 'السبورة',
          subtitle: controller.roomState?.whiteboardOpen == true
              ? 'مفتوحة الآن'
              : 'ستظهر عند فتحها من المعلم',
          icon: Icons.draw_outlined,
          color: Colors.indigo,
          onTap: () => _openWhiteboard(context, controller),
        ),
        _featureCard(
          context,
          title: 'الاختبار السريع',
          subtitle: controller.roomState?.quiz?.active == true
              ? 'يوجد سؤال يحتاج إجابة'
              : 'لا يوجد اختبار الآن',
          icon: Icons.assignment_turned_in_outlined,
          color: AppColors.accentOrange,
          onTap: () {
            final quiz = controller.roomState?.quiz;
            if (quiz == null || !quiz.active) {
              _showSnackBar(context, 'لا يوجد اختبار سريع حاليًا.');
              return;
            }
            _openQuizSheet(context, controller, quiz);
          },
        ),
      ],
    );
  }

  Widget _toolSection(
    BuildContext context, {
    required String title,
    required String subtitle,
    required List<Widget> children,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D000000),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: GoogleFonts.cairo(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(subtitle, style: GoogleFonts.cairo(color: context.appTextLight)),
          const SizedBox(height: 16),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.18,
            children: children,
          ),
        ],
      ),
    );
  }

  Widget _featureCard(
    BuildContext context, {
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: onTap,
      child: Ink(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.09),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: color.withValues(alpha: 0.16)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: color.withValues(alpha: 0.15),
              child: Icon(icon, color: color),
            ),
            const Spacer(),
            Text(
              title,
              style: GoogleFonts.cairo(
                fontWeight: FontWeight.bold,
                fontSize: 15,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.cairo(
                fontSize: 12,
                height: 1.45,
                color: context.appTextLight,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAttendancePanel(
    BuildContext context,
    LiveLectureController controller,
  ) {
    final rows = controller
        .sortedParticipants()
        .where((p) => !p.isTeacher)
        .toList();
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'الحضور والانصراف',
            style: GoogleFonts.cairo(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          if (rows.isEmpty)
            Text(
              'ستظهر سجلات الحضور محليًا هنا عند انضمام الطلاب.',
              style: GoogleFonts.cairo(color: context.appTextLight),
            )
          else
            ...rows.map(
              (participant) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        participant.name,
                        style: GoogleFonts.cairo(fontWeight: FontWeight.w700),
                      ),
                    ),
                    Text(
                      '${_formatTime(participant.joinTime)} - ${_formatTime(participant.leaveTime)} • ${controller.attendanceStatusFor(participant)}',
                      style: GoogleFonts.cairo(color: context.appTextLight),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTeacherQuizPanel(
    BuildContext context,
    LiveLectureController controller,
    LectureQuickQuiz quiz,
  ) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'نتائج الاختبار السريع',
                  style: GoogleFonts.cairo(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              TextButton(
                onPressed: () {
                  controller.clearQuiz();
                  _showSnackBar(context, 'تم إنهاء الاختبار السريع.');
                },
                child: Text('إنهاء', style: GoogleFonts.cairo()),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            quiz.question,
            style: GoogleFonts.cairo(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 14),
          ...List.generate(quiz.options.length, (index) {
            final count = quiz.answers.values
                .where((value) => value == index)
                .length;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: context.appSurfaceVariant.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        quiz.options[index],
                        style: GoogleFonts.cairo(),
                      ),
                    ),
                    Text(
                      '$count إجابة',
                      style: GoogleFonts.cairo(
                        fontWeight: FontWeight.bold,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildStudentAttendanceCheckBanner(
    BuildContext context,
    LiveLectureController controller,
    AttendanceCheckSession check,
  ) {
    final confirmed = controller.hasConfirmedAttendanceCheck;
    final remaining = check.remaining.inSeconds;
    return _banner(
      context,
      title: 'اضغط تأكيد المتابعة',
      message: confirmed
          ? 'تم'
          : 'متبقي ${remaining < 0 ? 0 : remaining} ثانية',
      color: confirmed ? Colors.green : Colors.teal,
      icon: confirmed ? Icons.check_circle_outline : Icons.fact_check_outlined,
      actionLabel: confirmed ? null : 'أنا موجود',
      onAction: confirmed
          ? null
          : () {
              controller.confirmAttendanceCheck();
            },
    );
  }

  Widget _buildAttendanceCheckReport(
    BuildContext context,
    LiveLectureController controller,
    AttendanceCheckSession check,
  ) {
    final confirmed = controller.confirmedAttendanceParticipants();
    final missing = controller.missingAttendanceParticipants();
    final isActive =
        check.status == AttendanceCheckStatus.activeCheck && check.isActive;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'تقرير تحقق الحضور',
                  style: GoogleFonts.cairo(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Text(
                isActive
                    ? 'قيد التنفيذ • ${check.remaining.inSeconds.clamp(0, 9999)}ث'
                    : 'انتهى',
                style: GoogleFonts.cairo(color: context.appTextLight),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'الطلاب الذين أكدوا: ${confirmed.length} • لم يؤكدوا: ${missing.length}',
            style: GoogleFonts.cairo(color: context.appTextLight),
          ),
          const SizedBox(height: 16),
          if (confirmed.isNotEmpty) ...[
            Text(
              'أكدوا المتابعة',
              style: GoogleFonts.cairo(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            ...confirmed.map((participant) {
              final response = check.responses[participant.id];
              final seconds = response == null
                  ? 0
                  : response.pressedAt.difference(check.startedAt).inSeconds;
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.cardGreenBg,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          participant.name,
                          style: GoogleFonts.cairo(fontWeight: FontWeight.w700),
                        ),
                      ),
                      Text(
                        '${_formatTime(response?.pressedAt)} • ${seconds}s',
                        style: GoogleFonts.cairo(color: context.appTextLight),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
          if (missing.isNotEmpty) ...[
            if (confirmed.isNotEmpty) const SizedBox(height: 10),
            Text(
              'لم يؤكدوا',
              style: GoogleFonts.cairo(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            ...missing.map(
              (participant) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.cardRedBg,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    participant.name,
                    style: GoogleFonts.cairo(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBottomControls(
    BuildContext context,
    LiveLectureController controller,
  ) {
    final isBusy = controller.meetingOpening || controller.joining;
    final canJoin = !controller.isTeacher && !controller.meetingActive;
    final canStart = controller.isTeacher && !controller.meetingActive;
    return ControlBar(
      children: [
        ControlButton(
          icon: controller.audioMuted
              ? Icons.mic_off_rounded
              : Icons.mic_rounded,
          active: !controller.audioMuted,
          label: controller.audioMuted ? 'تشغيل الصوت' : 'كتم الصوت',
          onTap: isBusy
              ? null
              : () async {
                  final message = await controller.toggleAudio();
                  if (message != null && context.mounted) {
                    _showSnackBar(context, message);
                  }
                },
        ),
        ControlButton(
          icon: controller.videoMuted
              ? Icons.videocam_off_rounded
              : Icons.videocam_rounded,
          active: !controller.videoMuted,
          label: controller.videoMuted ? 'تشغيل الكاميرا' : 'إغلاق الكاميرا',
          onTap: isBusy ? null : controller.toggleVideo,
        ),
        ControlButton(
          icon: Icons.groups_outlined,
          active: false,
          label: 'المشاركون',
          onTap: () => _openParticipantsSheet(context, controller),
        ),
        ControlButton(
          icon: Icons.chat_bubble_outline_rounded,
          active: false,
          label: 'الشات',
          onTap: () => _openChatSheet(context, controller),
        ),
        if (!controller.isTeacher)
          ControlButton(
            icon: Icons.waving_hand_outlined,
            active:
                controller
                    .roomState
                    ?.participants[controller.effectiveUserId]
                    ?.isHandRaised ??
                false,
            label: 'رفع اليد',
            onTap: () {
              final message = controller.toggleHandRaise();
              if (message != null) _showSnackBar(context, message);
            },
          ),
        if (controller.isTeacher) ...[
          ControlButton(
            icon: Icons.present_to_all_rounded,
            active: controller.screenSharing,
            label: 'مشاركة الشاشة',
            onTap: () async {
              final message = await controller.toggleScreenShare();
              if (message != null && context.mounted) {
                _showSnackBar(context, message);
              }
            },
          ),
          ControlButton(
            icon: Icons.radio_button_checked_outlined,
            active: controller.roomState?.recordingEnabled ?? false,
            label: 'التسجيل',
            onTap: () {
              final message = controller.toggleRecording();
              if (message != null) _showSnackBar(context, message);
            },
          ),
        ],
        if (canJoin || canStart)
          PrimaryControlButton(
            onTap: isBusy
                ? null
                : () async {
                    if (canStart) {
                      await controller.openVideoRoom();
                    } else {
                      await controller.joinLecture();
                    }
                  },
            color: AppColors.primary,
            icon: isBusy ? null : Icons.play_circle_fill_rounded,
            label: controller.joining
                ? 'جارٍ تسجيل الحضور'
                : controller.meetingOpening
                ? 'جارٍ فتح القاعة'
                : canStart
                ? 'فتح المحاضرة'
                : 'الانضمام الآن',
            showLoader: isBusy,
          )
        else
          PrimaryControlButton(
            onTap: () async {
              await controller.leaveLecture();
              if (context.mounted) Navigator.pop(context);
            },
            color: const Color(0xFFB3261E),
            icon: Icons.call_end_rounded,
            label: controller.isTeacher ? 'إنهاء المحاضرة' : 'مغادرة المحاضرة',
          ),
      ],
    );
  }

  void _openAttendanceCheckDialog(
    BuildContext context,
    LiveLectureController controller,
  ) {
    if (!controller.isTeacher) return;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => Directionality(
        textDirection: TextDirection.rtl,
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
          decoration: BoxDecoration(
            color: context.appSurface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'تحقق حضور',
                style: GoogleFonts.cairo(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'اختر مدة تحقق المتابعة للطلاب.',
                style: GoogleFonts.cairo(color: context.appTextLight),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [30, 60, 90, 120]
                    .map(
                      (seconds) => ActionChip(
                        label: Text(
                          '$seconds ثانية',
                          style: GoogleFonts.cairo(fontWeight: FontWeight.bold),
                        ),
                        onPressed: () {
                          controller.startAttendanceCheck(seconds);
                          Navigator.pop(context);
                          _showSnackBar(
                            context,
                            'تم بدء تحقق الحضور لمدة $seconds ثانية.',
                          );
                        },
                      ),
                    )
                    .toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickAndPresentFile(
    BuildContext context,
    LiveLectureController controller,
  ) async {
    final result = await FilePicker.platform.pickFiles(
      allowMultiple: false,
      type: FileType.custom,
      allowedExtensions: const ['pdf', 'ppt', 'pptx', 'png', 'jpg', 'jpeg'],
      withData: true,
    );
    if (result == null || result.files.isEmpty) return;
    final picked = result.files.single;
    final bytes = picked.bytes;
    final ext = picked.extension?.toLowerCase() ?? '';
    final isPdf = ext == 'pdf';
    final isImage = ext == 'png' || ext == 'jpg' || ext == 'jpeg';
    final kind = isPdf
        ? PresentedFileKind.pdf
        : isImage
        ? PresentedFileKind.image
        : PresentedFileKind.powerPoint;

    String? dataUrl;
    if (bytes != null) {
      final mime = isPdf
          ? 'application/pdf'
          : isImage
          ? 'image/${ext == 'jpg' ? 'jpeg' : ext}'
          : 'application/vnd.openxmlformats-officedocument.presentationml.presentation';
      dataUrl = 'data:$mime;base64,${base64Encode(bytes)}';
    }

    final file = PresentedLectureFile(
      name: picked.name,
      kind: kind,
      dataUrl: dataUrl,
      sharedAt: DateTime.now(),
      sharedBy: controller.displayName,
    );
    controller.setPresentedFile(file);
    if (context.mounted) {
      _showSnackBar(context, 'تم تحديث الملف المعروض للطلاب.');
      await _openPresentedFile(context, file);
    }
  }

  Future<void> _openPresentedFile(
    BuildContext context,
    PresentedLectureFile file,
  ) async {
    switch (file.kind) {
      case PresentedFileKind.pdf:
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) =>
                PDFViewerScreen(title: file.name, url: file.dataUrl),
          ),
        );
        break;
      case PresentedFileKind.image:
        if (file.dataUrl == null) return;
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) =>
                ImageViewerScreen(imageUrl: file.dataUrl!, title: file.name),
          ),
        );
        break;
      case PresentedFileKind.powerPoint:
        await showModalBottomSheet<void>(
          context: context,
          backgroundColor: context.appSurface,
          builder: (_) => Directionality(
            textDirection: TextDirection.rtl,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'عرض PowerPoint',
                    style: GoogleFonts.cairo(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'اسم الملف: ${file.name}',
                    style: GoogleFonts.cairo(color: context.appTextLight),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: AppColors.cardBlueBg,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Text(
                      'عرض شرائح PowerPoint داخل شاشة المحاضرة جاهز للربط لاحقًا بمشغل مخصص أو تحويل للصور من السيرفر.',
                      style: GoogleFonts.cairo(height: 1.6),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        break;
    }
  }

  void _openParticipantsSheet(
    BuildContext context,
    LiveLectureController controller,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ParticipantsPanel(
        participants: controller.sortedParticipants().toList(),
        currentUserId: controller.effectiveUserId,
        isTeacher: controller.isTeacher,
        attendanceStatusFor: controller.attendanceStatusFor,
        onKick: (id) {
          final message = controller.kickParticipant(id);
          if (message != null) _showSnackBar(context, message);
        },
      ),
    );
  }

  void _openChatSheet(BuildContext context, LiveLectureController controller) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ChatPanel(
        messages: controller.roomState?.messages ?? const [],
        currentUserId: controller.effectiveUserId,
        onSend: controller.addChatMessage,
        onNativeChat: () {
          _showSnackBar(
            context,
            'تم فتح الشات المحلي. TODO: Replace with WebSocket or Firebase / Jitsi native chat sync.',
          );
        },
      ),
    );
  }

  void _openWhiteboard(BuildContext context, LiveLectureController controller) {
    if (!controller.isTeacher &&
        !(controller.roomState?.whiteboardOpen ?? false)) {
      _showSnackBar(context, 'السبورة غير مفعلة الآن من طرف المعلم.');
      return;
    }
    if (controller.isTeacher) {
      controller.setWhiteboardOpen(true);
    }

    final notesController = TextEditingController(
      text: controller.roomState?.whiteboardNotes ?? '',
    );
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => Directionality(
        textDirection: TextDirection.rtl,
        child: Container(
          height: MediaQuery.of(context).size.height * 0.82,
          decoration: BoxDecoration(
            color: context.appSurface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'السبورة',
                        style: GoogleFonts.cairo(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    if (controller.isTeacher)
                      TextButton(
                        onPressed: () {
                          controller.setWhiteboardOpen(false);
                          Navigator.pop(context);
                        },
                        child: Text('إغلاق', style: GoogleFonts.cairo()),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFF8FBFF), Color(0xFFE9F2FB)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.16),
                    ),
                  ),
                  child: Text(
                    'هذه سبورة مبدئية جاهزة لإضافة Canvas لاحقًا للرسم الحر. حاليًا يمكن كتابة الملاحظات ونقاط الشرح.',
                    style: GoogleFonts.cairo(height: 1.7),
                  ),
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: TextField(
                    controller: notesController,
                    expands: true,
                    maxLines: null,
                    minLines: null,
                    readOnly: !controller.isTeacher,
                    decoration: InputDecoration(
                      hintText: controller.isTeacher
                          ? 'اكتب ملاحظات الدرس هنا...'
                          : 'سيظهر محتوى السبورة النصي هنا...',
                      hintStyle: GoogleFonts.cairo(),
                      filled: true,
                      fillColor: context.appSurfaceVariant.withValues(
                        alpha: 0.25,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(20),
                        borderSide: BorderSide(
                          color: context.appBorder.withValues(alpha: 0.35),
                        ),
                      ),
                    ),
                    style: GoogleFonts.cairo(height: 1.7),
                    onChanged: controller.isTeacher
                        ? controller.setWhiteboardNotes
                        : null,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openQuizComposer(
    BuildContext context,
    LiveLectureController controller,
  ) {
    final questionController = TextEditingController();
    final optionControllers = List.generate(4, (_) => TextEditingController());
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
          ),
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
            decoration: BoxDecoration(
              color: context.appSurface,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
            ),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'اختبار سريع',
                    style: GoogleFonts.cairo(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: questionController,
                    decoration: InputDecoration(
                      labelText: 'السؤال',
                      labelStyle: GoogleFonts.cairo(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  for (var i = 0; i < optionControllers.length; i++) ...[
                    TextField(
                      controller: optionControllers[i],
                      decoration: InputDecoration(
                        labelText: 'الإجابة ${i + 1}',
                        labelStyle: GoogleFonts.cairo(),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    onPressed: () {
                      final question = questionController.text.trim();
                      final options = optionControllers
                          .map((c) => c.text.trim())
                          .where((value) => value.isNotEmpty)
                          .toList();
                      if (question.isEmpty || options.length < 2) {
                        _showSnackBar(
                          context,
                          'اكتب سؤالًا وإجابتين على الأقل.',
                        );
                        return;
                      }
                      controller.publishQuiz(
                        LectureQuickQuiz(
                          id: DateTime.now().microsecondsSinceEpoch.toString(),
                          question: question,
                          options: options,
                          createdAt: DateTime.now(),
                          answers: const {},
                          active: true,
                        ),
                      );
                      Navigator.pop(context);
                      _showSnackBar(
                        context,
                        'تم إرسال الاختبار السريع للطلاب.',
                      );
                    },
                    icon: const Icon(Icons.quiz_outlined),
                    label: Text(
                      'نشر الاختبار',
                      style: GoogleFonts.cairo(fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _openQuizSheet(
    BuildContext context,
    LiveLectureController controller,
    LectureQuickQuiz quiz,
  ) {
    final existingAnswer = quiz.answers[controller.effectiveUserId];
    int selected = existingAnswer ?? -1;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => StatefulBuilder(
        builder: (context, setSheetState) => Directionality(
          textDirection: TextDirection.rtl,
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
            decoration: BoxDecoration(
              color: context.appSurface,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'اختبار سريع',
                  style: GoogleFonts.cairo(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  quiz.question,
                  style: GoogleFonts.cairo(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                for (var i = 0; i < quiz.options.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => setSheetState(() => selected = i),
                      child: Ink(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: selected == i
                              ? AppColors.cardBlueBg
                              : context.appSurfaceVariant.withValues(
                                  alpha: 0.22,
                                ),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: selected == i
                                ? AppColors.cardBlueIcon
                                : context.appBorder.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              selected == i
                                  ? Icons.radio_button_checked_rounded
                                  : Icons.radio_button_off_rounded,
                              color: selected == i
                                  ? AppColors.cardBlueIcon
                                  : context.appTextLight,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                quiz.options[i],
                                style: GoogleFonts.cairo(),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: selected < 0
                      ? null
                      : () {
                          controller.answerQuiz(selected);
                          Navigator.pop(context);
                          _showSnackBar(context, 'تم إرسال إجابتك.');
                        },
                  child: Text(
                    'إرسال الإجابة',
                    style: GoogleFonts.cairo(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMessage(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String message,
    required String actionText,
    required VoidCallback onAction,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 92,
              height: 92,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 42, color: AppColors.primary),
            ),
            const SizedBox(height: 20),
            Text(
              title,
              textAlign: TextAlign.center,
              style: GoogleFonts.cairo(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: context.appText,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: GoogleFonts.cairo(
                fontSize: 14,
                height: 1.7,
                color: context.appTextLight,
              ),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: onAction,
              icon: const Icon(Icons.refresh_rounded),
              label: Text(
                actionText,
                style: GoogleFonts.cairo(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _banner(
    BuildContext context, {
    required String title,
    required String message,
    required Color color,
    required IconData icon,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.11),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: color.withValues(alpha: 0.22)),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: color.withValues(alpha: 0.16),
              child: Icon(icon, color: color, size: 18),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.cairo(
                      fontWeight: FontWeight.bold,
                      color: color,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    message,
                    style: GoogleFonts.cairo(color: context.appText),
                  ),
                ],
              ),
            ),
            if (actionLabel != null && onAction != null)
              TextButton(
                onPressed: onAction,
                child: Text(
                  actionLabel,
                  style: GoogleFonts.cairo(color: color),
                ),
              ),
          ],
        ),
      ),
    );
  }

  static void _showSnackBar(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message, style: GoogleFonts.cairo())),
    );
  }

  String _formatTime(DateTime? time) {
    if (time == null) return '--:--';
    final h = time.hour.toString().padLeft(2, '0');
    final m = time.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }
}
