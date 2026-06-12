import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:jitsi_meet_flutter_sdk/jitsi_meet_flutter_sdk.dart';
import 'package:url_launcher/url_launcher.dart';

import '../constants/api.dart';
import '../models/live_lecture_models.dart';
import 'api_service.dart';
import 'realtime_service.dart';

class LiveLectureController extends ChangeNotifier {
  LiveLectureController({
    required this.channelName,
    required this.userName,
    required this.isTeacher,
    this.levelId,
    this.subjectId,
    this.userId,
    RealtimeService? realtimeService,
  }) : _realtimeService = realtimeService ?? MockRealtimeService.instance {
    _realtimeService.addListener(_onRealtimeChanged);
  }

  final String channelName;
  final String userName;
  final bool isTeacher;
  final String? levelId;
  final String? subjectId;
  final String? userId;
  final JitsiMeet _jitsiMeet = JitsiMeet();
  final RealtimeService _realtimeService;
  static const MethodChannel _mediaPermissionsChannel = MethodChannel(
    'eduporta/media_permissions',
  );

  Map<String, dynamic>? _session;
  LiveLectureRoomState? _roomState;
  bool _loading = true;
  bool _joining = false;
  bool _meetingOpening = false;
  bool _meetingActive = false;
  bool _audioMuted = false;
  bool _videoMuted = false;
  bool _screenSharing = false;
  bool _didRegisterAttendance = false;
  bool _didRecordExit = false;
  bool _isReconnecting = false;
  bool _isDisposed = false;
  String? _error;
  String? _meetingError;
  Timer? _clockTimer;
  Timer? _heartbeatTimer;
  Timer? _connectionWatchTimer;
  Timer? _reconnectTimer;
  Timer? _attendanceCheckTimer;
  Timer? _joinWatchdogTimer;

  String get effectiveLevelId => levelId ?? '';
  String get effectiveSubjectId => subjectId ?? channelName;
  String get effectiveUserId => (userId ?? userName).trim().isEmpty
      ? (isTeacher ? 'teacher' : 'student')
      : (userId ?? userName).trim();
  String get displayName => userName.trim().isEmpty ? 'مشارك' : userName.trim();

  bool get loading => _loading;
  bool get joining => _joining;
  bool get meetingOpening => _meetingOpening;
  bool get meetingActive => _meetingActive;
  bool get audioMuted => _audioMuted;
  bool get videoMuted => _videoMuted;
  bool get screenSharing => _screenSharing;
  bool get isReconnecting => _isReconnecting;
  bool get didRegisterAttendance => _didRegisterAttendance;
  bool get isMobile =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);
  String? get error => _error;
  String? get meetingError => _meetingError;
  Map<String, dynamic>? get session => _session;
  LiveLectureRoomState? get roomState => _roomState;

  String get fallbackRoomName {
    final base = [effectiveLevelId, effectiveSubjectId, channelName].join('-');
    final clean = base
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'-+'), '-')
        .replaceAll(RegExp(r'^-|-$'), '');
    return 'collageapp-${clean.isEmpty ? 'lecture' : clean}';
  }

  String get lectureKey {
    final sessionLectureId = (_session?['lectureId'] ?? '').toString();
    if (sessionLectureId.isNotEmpty) return sessionLectureId;
    return 'pending-${effectiveLevelId.isEmpty ? 'level' : effectiveLevelId}-${effectiveSubjectId.isEmpty ? 'subject' : effectiveSubjectId}';
  }

  String get connectionLabel {
    if (_isReconnecting) return 'جاري إعادة الاتصال...';
    if (_meetingOpening) return 'جارٍ الاتصال';
    if (_meetingActive) return 'متصل';
    if (_meetingError != null) return 'بحاجة لإعادة المحاولة';
    return isTeacher ? 'جاهز للبدء' : 'في انتظار الانضمام';
  }

  bool get canTeacherManage => isTeacher;

  Future<void> initialize() async {
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      _safeNotify();
    });
    _connectionWatchTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      unawaited(_checkConnectionHealth());
    });
    _heartbeatTimer = Timer.periodic(const Duration(minutes: 5), (_) {
      _recordAttendanceHeartbeat();
    });
    await loadSession();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _recordExitIfNeeded();
    _clockTimer?.cancel();
    _heartbeatTimer?.cancel();
    _connectionWatchTimer?.cancel();
    _reconnectTimer?.cancel();
    _attendanceCheckTimer?.cancel();
    _joinWatchdogTimer?.cancel();
    _realtimeService.removeListener(_onRealtimeChanged);
    unawaited(_jitsiMeet.hangUp());
    super.dispose();
  }

  void _safeNotify() {
    if (!_isDisposed) notifyListeners();
  }

  void _onRealtimeChanged() {
    _roomState = _realtimeService.roomFor(lectureKey);
    _syncAttendanceCheckLifecycle();
    _safeNotify();
  }

  Future<void> loadSession() async {
    _loading = true;
    _error = null;
    _safeNotify();

    if (offlineMode) {
      _loading = false;
      _error = 'التطبيق يعمل الآن في وضع الأوفلاين.';
      _safeNotify();
      return;
    }

    final online = await ApiService.testConnection();
    if (!online) {
      _loading = false;
      _error = 'تعذر الاتصال بالسيرفر. تأكد من الإنترنت ثم حاول مرة أخرى.';
      _safeNotify();
      return;
    }

    try {
      final nextSession = isTeacher
          ? await ApiService.startSession(
              userId: effectiveUserId.isEmpty ? 'teacher' : effectiveUserId,
              levelId: effectiveLevelId,
              subjectId: effectiveSubjectId,
              durationMinutes: 90,
            )
          : await ApiService.getActiveSessionForLecture(
              levelId: effectiveLevelId,
              subjectId: effectiveSubjectId,
            );
      _session = nextSession;
      _loading = false;
      _bindRoomState();
      if (isTeacher && nextSession != null) {
        unawaited(openVideoRoom());
      }
      _safeNotify();
    } catch (error) {
      _loading = false;
      _error = 'حدث خطأ أثناء فتح المحاضرة: $error';
      _safeNotify();
    }
  }

  void _bindRoomState() {
    _realtimeService.ensureRoom(
      lectureId: lectureKey,
      lectureTitle: channelName,
      teacherId: (_session?['teacherId'] ?? effectiveUserId).toString(),
      teacherName: isTeacher ? displayName : null,
      meetingUrl: meetingUri.toString(),
    );
    _roomState = _realtimeService.roomFor(lectureKey);
    _syncAttendanceCheckLifecycle();
  }

  void _syncAttendanceCheckLifecycle() {
    final check = _roomState?.attendanceCheck;
    if (check == null) {
      _attendanceCheckTimer?.cancel();
      _attendanceCheckTimer = null;
      return;
    }
    if (!check.isActive) {
      if (check.status == AttendanceCheckStatus.activeCheck) {
        _realtimeService.endAttendanceCheck(lectureKey);
      }
      _attendanceCheckTimer?.cancel();
      _attendanceCheckTimer = null;
      return;
    }
    _attendanceCheckTimer ??= Timer.periodic(const Duration(seconds: 1), (_) {
      final activeCheck = _roomState?.attendanceCheck;
      if (activeCheck == null || !activeCheck.isActive) {
        _realtimeService.endAttendanceCheck(lectureKey);
        _attendanceCheckTimer?.cancel();
        _attendanceCheckTimer = null;
        _safeNotify();
        return;
      }
      _safeNotify();
    });
  }

  void registerCurrentParticipant({required bool markJoined}) {
    _realtimeService.upsertParticipant(
      lectureKey,
      LectureParticipant(
        id: effectiveUserId,
        name: displayName,
        isTeacher: isTeacher,
        isMuted: _audioMuted,
        isCameraOff: _videoMuted,
        isHandRaised: false,
        connectionState: LectureParticipantConnectionState.connected,
        joinTime: markJoined ? DateTime.now() : null,
        canOpenMic: isTeacher,
      ),
    );
    _didRecordExit = false;
    if (!isTeacher && markJoined && _session != null) {
      unawaited(
        ApiService.recordAttendanceTelemetry(
          lectureId: lectureKey,
          studentCode: effectiveUserId,
          joinTime: DateTime.now(),
          incrementRejoin: _didRegisterAttendance,
        ),
      );
    }
  }

  Future<void> joinLecture() async {
    final currentSession = _session;
    if (currentSession == null || _joining) return;

    _joining = true;
    _safeNotify();
    try {
      await _registerAttendanceSilently(currentSession);
      registerCurrentParticipant(markJoined: true);
      await openVideoRoom();
    } catch (_) {
      // Intentionally silent for students to preserve hidden attendance behavior.
    } finally {
      _joining = false;
      _safeNotify();
    }
  }

  Future<void> _registerAttendanceSilently(
    Map<String, dynamic> currentSession,
  ) async {
    final parts = effectiveLevelId.split('__');
    final department = parts.isNotEmpty ? parts.first : '';
    final level = parts.length > 1 ? parts.sublist(1).join('__') : '';

    try {
      await ApiService.markAttendance(
        lectureId: (currentSession['lectureId'] ?? '').toString(),
        studentId: effectiveUserId,
        name: userName,
        department: department,
        level: level,
        status: 'Present',
        levelId: effectiveLevelId,
        subjectId: effectiveSubjectId,
        teacherId: (currentSession['teacherId'] ?? '').toString(),
      );
      _didRegisterAttendance = true;
    } catch (_) {
      // TODO: Replace with WebSocket or Firebase error reporting for silent attendance failures.
    }
  }

  Future<void> openVideoRoom({bool autoReconnect = false}) async {
    if (_meetingOpening) return;

    if (kIsWeb) {
      _meetingOpening = true;
      _meetingError = null;
      _safeNotify();
      final opened = await launchUrl(
        meetingUri,
        webOnlyWindowName: '_blank',
        mode: LaunchMode.externalApplication,
      );
      _meetingOpening = false;
      if (opened) {
        registerCurrentParticipant(markJoined: !_didRegisterAttendance);
        _meetingActive = true;
        _meetingError = null;
      } else {
        _meetingError =
            'تعذر فتح المحاضرة في Chrome. تأكد أن المتصفح يسمح بفتح النوافذ.';
      }
      _safeNotify();
      return;
    }

    final target = meetingTarget;
    _meetingOpening = true;
    _meetingError = null;
    _safeNotify();

    final permissionsGranted = await _ensureMediaPermissions();
    if (!permissionsGranted) {
      _meetingOpening = false;
      _meetingError =
          'يجب السماح للكاميرا والميكروفون من إعدادات التطبيق حتى تعمل المحاضرة.';
      _safeNotify();
      return;
    }

    _startJoinWatchdog();

    final options = JitsiMeetConferenceOptions(
      serverURL: target.serverUrl,
      room: target.roomName,
      configOverrides: {
        'subject': channelName,
        'prejoinConfig': {'enabled': false},
        'prejoinPageEnabled': false,
        'enableLobby': false,
        'enableLobbyChat': false,
        'membersOnly': false,
        'lobby.enabled': false,
        'lobbyModeEnabled': false,
        'startWithAudioMuted': _audioMuted,
        'startWithVideoMuted': _videoMuted,
        'startAudioOnly': false,
        'disableInitialGUM': false,
        'disableInviteFunctions': true,
        'disableDeepLinking': true,
        'requireDisplayName': false,
      },
      featureFlags: {
        'unsaferoomwarning.enabled': false,
        'welcomepage.enabled': false,
        'prejoinpage.enabled': false,
        'lobby-mode.enabled': false,
        'lobby.enabled': false,
        'security-options.enabled': false,
        'meeting-password.enabled': false,
        'invite.enabled': false,
        'add-people.enabled': false,
        'calendar.enabled': false,
        'call-integration.enabled': false,
        'deep-linking.enabled': false,
        'pip.enabled': false,
      },
      userInfo: JitsiMeetUserInfo(displayName: displayName),
    );

    try {
      await _jitsiMeet.join(
        options,
        JitsiMeetEventListener(
          conferenceWillJoin: (_) {
            _meetingOpening = true;
            _meetingError = null;
            _safeNotify();
          },
          conferenceJoined: (_) {
            _joinWatchdogTimer?.cancel();
            registerCurrentParticipant(markJoined: !_didRegisterAttendance);
            _meetingOpening = false;
            _meetingActive = true;
            _meetingError = null;
            _isReconnecting = false;
            _screenSharing = false;
            _safeNotify();
          },
          conferenceTerminated: (_, error) {
            _joinWatchdogTimer?.cancel();
            _meetingOpening = false;
            _meetingActive = false;
            _screenSharing = false;
            _recordExitIfNeeded();
            if (error != null) {
              _meetingError = 'تم إغلاق المحاضرة بسبب خطأ في الاتصال.';
              _beginReconnect();
            }
            _safeNotify();
          },
          audioMutedChanged: (muted) {
            _audioMuted = muted;
            _updateLocalMediaState();
          },
          videoMutedChanged: (muted) {
            _videoMuted = muted;
            _updateLocalMediaState();
          },
          participantJoined: (_, name, role, participantId) {
            final id =
                participantId ??
                name ??
                'participant-${DateTime.now().microsecondsSinceEpoch}';
            _realtimeService.upsertParticipant(
              lectureKey,
              LectureParticipant(
                id: id,
                name: name?.trim().isNotEmpty == true ? name!.trim() : 'مشارك',
                isTeacher: role == 'moderator',
                isMuted: true,
                isCameraOff: false,
                isHandRaised: false,
                connectionState: LectureParticipantConnectionState.connected,
                joinTime: DateTime.now(),
                canOpenMic: role == 'moderator',
              ),
            );
          },
          participantLeft: (participantId) {
            if (participantId == null) return;
            _realtimeService.markParticipantLeft(lectureKey, participantId);
          },
          readyToClose: () {
            _joinWatchdogTimer?.cancel();
            _meetingOpening = false;
            _meetingActive = false;
            _screenSharing = false;
            _recordExitIfNeeded();
            _safeNotify();
          },
        ),
      );
      _meetingOpening = false;
      if (autoReconnect) {
        _isReconnecting = false;
      }
      _safeNotify();
    } catch (error) {
      _joinWatchdogTimer?.cancel();
      _meetingOpening = false;
      _meetingError = 'تعذر فتح قاعة الفيديو داخل التطبيق: $error';
      if (autoReconnect) {
        _beginReconnect();
      }
      _safeNotify();
    }
  }

  Future<bool> _ensureMediaPermissions() async {
    if (kIsWeb || !isMobile) return true;
    try {
      final granted = await _mediaPermissionsChannel.invokeMethod<bool>(
        'requestMediaPermissions',
      );
      return granted == true;
    } catch (_) {
      return true;
    }
  }

  void _startJoinWatchdog() {
    _joinWatchdogTimer?.cancel();
    _joinWatchdogTimer = Timer(const Duration(seconds: 18), () {
      if (_isDisposed || !_meetingOpening || _meetingActive) return;
      _meetingOpening = false;
      _meetingActive = false;
      _meetingError =
          'تعذر فتح المحاضرة داخل التطبيق. تحقق من الاتصال ثم حاول الانضمام مرة أخرى.';
      unawaited(_jitsiMeet.hangUp());
      _safeNotify();
    });
  }

  void _beginReconnect() {
    if (_isReconnecting) return;
    _isReconnecting = true;
    _realtimeService.setParticipantConnection(
      lectureKey,
      effectiveUserId,
      LectureParticipantConnectionState.weak,
    );
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer.periodic(const Duration(seconds: 8), (_) {
      unawaited(_attemptReconnect());
    });
  }

  Future<void> _attemptReconnect() async {
    if (!_isReconnecting || _meetingOpening) return;
    final online = await ApiService.testConnection();
    if (!online) return;
    _reconnectTimer?.cancel();
    _isReconnecting = false;
    _realtimeService.setParticipantConnection(
      lectureKey,
      effectiveUserId,
      LectureParticipantConnectionState.connected,
    );
    if (_session != null) {
      await openVideoRoom(autoReconnect: true);
    }
  }

  Future<void> _checkConnectionHealth() async {
    if (!_meetingActive && !_meetingOpening) return;
    final online = await ApiService.testConnection();
    if (online) return;
    _meetingActive = false;
    _meetingError = 'انقطع الاتصال. جاري إعادة المحاولة...';
    _beginReconnect();
    _safeNotify();
  }

  void _recordAttendanceHeartbeat() {
    if (!_meetingActive && !_joining) return;
    if (!didRegisterAttendance && !isTeacher) return;
    _realtimeService.recordHeartbeat(
      lectureKey,
      effectiveUserId,
      DateTime.now(),
    );
    if (!isTeacher) {
      unawaited(
        ApiService.recordAttendanceTelemetry(
          lectureId: lectureKey,
          studentCode: effectiveUserId,
          incrementHeartbeat: true,
        ),
      );
    }
  }

  void _updateLocalMediaState() {
    _realtimeService.updateParticipantMedia(
      lectureKey,
      effectiveUserId,
      isMuted: _audioMuted,
      isCameraOff: _videoMuted,
    );
    _safeNotify();
  }

  Future<String?> toggleAudio() async {
    if (!isTeacher &&
        !_audioMuted &&
        (roomState?.studentMicLocked ?? false) &&
        !(roomState?.canStudentOpenMic(effectiveUserId) ?? false)) {
      return 'المعلم فعّل قفل الميكروفونات. انتظر السماح لك بالتحدث.';
    }

    final next = !_audioMuted;
    try {
      await _jitsiMeet.setAudioMuted(next);
    } catch (_) {}
    _audioMuted = next;
    _updateLocalMediaState();
    return null;
  }

  Future<void> toggleVideo() async {
    final next = !_videoMuted;
    try {
      await _jitsiMeet.setVideoMuted(next);
    } catch (_) {}
    _videoMuted = next;
    _updateLocalMediaState();
  }

  String? toggleHandRaise() {
    if (isTeacher) return null;
    final participant = roomState?.participants[effectiveUserId];
    final next = !(participant?.isHandRaised ?? false);
    _realtimeService.setHandRaised(lectureKey, effectiveUserId, next);
    return next ? 'يدك مرفوعة الآن.' : 'تم إنزال يدك.';
  }

  Future<String?> toggleScreenShare() async {
    if (!isTeacher) return null;
    if (!_meetingActive) {
      return 'افتح المحاضرة أولًا ثم ابدأ مشاركة الشاشة.';
    }
    if (!isMobile) {
      return 'مشاركة الشاشة تعمل من نسخة الويب أو سطح المكتب.';
    }
    final next = !_screenSharing;
    try {
      await _jitsiMeet.toggleScreenShare(next);
      _screenSharing = next;
      _safeNotify();
      return next ? 'تم طلب مشاركة الشاشة.' : 'تم إيقاف مشاركة الشاشة.';
    } catch (_) {
      return 'مشاركة الشاشة متاحة من نسخة الويب أو سطح المكتب.';
    }
  }

  String? toggleRecording() {
    if (!isTeacher) return null;
    final next = !(roomState?.recordingEnabled ?? false);
    _realtimeService.setRecording(lectureKey, next);
    return next
        ? 'تم تفعيل مؤشر التسجيل. التسجيل يحتاج سيرفر Jitsi مخصص.'
        : 'تم إيقاف مؤشر التسجيل.';
  }

  String? toggleStudentMicLock() {
    if (!isTeacher) return null;
    final next = !(roomState?.studentMicLocked ?? false);
    _realtimeService.setStudentMicLock(lectureKey, next);
    return next
        ? 'تم تفعيل وضع عدم فتح الميكروفون بدون إذن.'
        : 'تم إلغاء قفل ميكروفونات الطلاب.';
  }

  String? muteAllStudents() {
    if (!isTeacher) return null;
    _realtimeService.muteAllStudents(lectureKey);
    return 'تم إرسال أمر كتم لجميع الطلاب.';
  }

  String? kickParticipant(String participantId) {
    if (!isTeacher) return null;
    _realtimeService.kickParticipant(lectureKey, participantId);
    return 'تم تجهيز إجراء الطرد محليًا. إدارة الطرد الفعلية تحتاج ربطًا بصلاحيات السيرفر أو Jitsi Moderator.';
  }

  void addChatMessage(String text) {
    _realtimeService.addMessage(
      lectureKey,
      LectureChatMessage(
        senderId: effectiveUserId,
        senderName: displayName,
        text: text,
        sentAt: DateTime.now(),
        isTeacher: isTeacher,
      ),
    );
    try {
      unawaited(_jitsiMeet.sendChatMessage(message: text));
    } catch (_) {
      // TODO: Replace with WebSocket or Firebase chat sync.
    }
  }

  void setPresentedFile(PresentedLectureFile file) {
    if (!isTeacher) return;
    _realtimeService.setPresentedFile(lectureKey, file);
  }

  void setWhiteboardOpen(bool open) {
    if (!isTeacher && open) return;
    _realtimeService.setWhiteboardOpen(lectureKey, open);
  }

  void setWhiteboardNotes(String notes) {
    if (!isTeacher) return;
    _realtimeService.setWhiteboardNotes(lectureKey, notes);
  }

  void publishQuiz(LectureQuickQuiz quiz) {
    if (!isTeacher) return;
    _realtimeService.publishQuiz(lectureKey, quiz);
  }

  void answerQuiz(int optionIndex) {
    _realtimeService.answerQuiz(lectureKey, effectiveUserId, optionIndex);
  }

  void clearQuiz() {
    if (!isTeacher) return;
    _realtimeService.clearQuiz(lectureKey);
  }

  void startAttendanceCheck(int durationSeconds) {
    if (!isTeacher) return;
    final session = AttendanceCheckSession(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      startedByTeacherId: effectiveUserId,
      startedAt: DateTime.now(),
      durationSeconds: durationSeconds,
      expiresAt: DateTime.now().add(Duration(seconds: durationSeconds)),
      responses: const {},
      status: AttendanceCheckStatus.activeCheck,
    );
    _realtimeService.startAttendanceCheck(lectureKey, session);
    // TODO: Replace with WebSocket or Firebase broadcast for realtime attendance checks.
  }

  void confirmAttendanceCheck() {
    if (isTeacher) return;
    final check = roomState?.attendanceCheck;
    if (check == null || !check.isActive) return;
    if (check.responses.containsKey(effectiveUserId)) return;
    _realtimeService.respondToAttendanceCheck(
      lectureKey,
      AttendanceCheckResponse(
        studentId: effectiveUserId,
        studentName: displayName,
        pressedAt: DateTime.now(),
        checkId: check.id,
      ),
    );
    unawaited(
      ApiService.recordAttendanceTelemetry(
        lectureId: lectureKey,
        studentCode: effectiveUserId,
        incrementAttendanceCheck: true,
      ),
    );
    // TODO: Replace with WebSocket or Firebase response sync.
  }

  AttendanceCheckSession? get attendanceCheck => roomState?.attendanceCheck;

  bool get hasConfirmedAttendanceCheck =>
      attendanceCheck?.responses.containsKey(effectiveUserId) ?? false;

  List<LectureParticipant> confirmedAttendanceParticipants() {
    final check = attendanceCheck;
    if (check == null) return const [];
    final participants =
        roomState?.participants ?? const <String, LectureParticipant>{};
    return check.responses.keys
        .map((id) => participants[id])
        .whereType<LectureParticipant>()
        .toList();
  }

  List<LectureParticipant> missingAttendanceParticipants() {
    final check = attendanceCheck;
    final participants =
        roomState?.participants.values
            .where((participant) => !participant.isTeacher)
            .toList() ??
        const <LectureParticipant>[];
    if (check == null) return participants;
    return participants
        .where((participant) => !check.responses.containsKey(participant.id))
        .toList();
  }

  Future<void> leaveLecture() async {
    if (isTeacher) {
      await endLecture();
      return;
    }
    try {
      await _jitsiMeet.hangUp();
    } catch (_) {}
    _recordExitIfNeeded();
  }

  Future<void> endLecture() async {
    final currentSession = _session;
    if (currentSession == null) return;
    await ApiService.endSession(
      lectureId: (currentSession['lectureId'] ?? '').toString(),
      levelId: effectiveLevelId,
      subjectId: effectiveSubjectId,
      presentStudentCodes: roomState?.attendanceCodes() ?? const [],
      teacherId: effectiveUserId,
    );
    _recordExitIfNeeded();
    _realtimeService.markLectureEnded(lectureKey);
  }

  void _recordExitIfNeeded() {
    if (_didRecordExit) return;
    _realtimeService.markParticipantLeft(lectureKey, effectiveUserId);
    if (!isTeacher) {
      unawaited(
        ApiService.recordAttendanceTelemetry(
          lectureId: lectureKey,
          studentCode: effectiveUserId,
          leaveTime: DateTime.now(),
        ),
      );
    }
    _didRecordExit = true;
  }

  Duration get sessionDuration {
    final startedAtRaw = (_session?['startedAt'] ?? '').toString();
    final expiresAt =
        int.tryParse((_session?['expiresAt'] ?? 0).toString()) ?? 0;
    final startedAt = DateTime.tryParse(startedAtRaw);
    if (startedAt == null || expiresAt == 0) {
      return const Duration(minutes: 90);
    }
    return DateTime.fromMillisecondsSinceEpoch(expiresAt).difference(startedAt);
  }

  String remainingTime() {
    final currentSession = _session;
    if (currentSession == null) return '--:--';
    final expiresAt =
        int.tryParse((currentSession['expiresAt'] ?? 0).toString()) ?? 0;
    final remaining = DateTime.fromMillisecondsSinceEpoch(
      expiresAt,
    ).difference(DateTime.now());
    if (remaining.isNegative) return '00:00';
    final hours = remaining.inHours;
    final minutes = (remaining.inMinutes % 60).toString().padLeft(2, '0');
    final seconds = (remaining.inSeconds % 60).toString().padLeft(2, '0');
    return hours > 0 ? '$hours:$minutes:$seconds' : '$minutes:$seconds';
  }

  Iterable<LectureParticipant> sortedParticipants() {
    final participants =
        roomState?.participants.values.toList() ?? const <LectureParticipant>[];
    participants.sort((a, b) {
      if (a.isTeacher != b.isTeacher) return a.isTeacher ? -1 : 1;
      if (a.isHandRaised != b.isHandRaised) return a.isHandRaised ? -1 : 1;
      return a.name.compareTo(b.name);
    });
    return participants;
  }

  String handStatusText() {
    final raised =
        roomState?.participants[effectiveUserId]?.isHandRaised ?? false;
    return raised ? 'يدك مرفوعة' : 'تم إنزال اليد';
  }

  String attendanceStatusFor(LectureParticipant participant) {
    final enoughHalf = participant.attendedDuration >= sessionDuration ~/ 2;
    final enoughTwenty =
        participant.attendedDuration >= const Duration(minutes: 20);
    return (enoughHalf || enoughTwenty) ? 'حاضر' : 'غائب';
  }

  MeetingTarget get meetingTarget {
    final rawUrl = (_session?['meetingUrl'] ?? '').toString();
    var serverUrl = jitsiServerUrl;
    var roomName = (_session?['roomName'] ?? fallbackRoomName).toString();
    final uri = Uri.tryParse(rawUrl);
    if (uri != null && uri.hasScheme && uri.host.isNotEmpty) {
      final parsedServer =
          '${uri.scheme}://${uri.host}${uri.hasPort ? ':${uri.port}' : ''}';
      serverUrl = parsedServer.contains('meet.jit.si')
          ? jitsiServerUrl
          : parsedServer;
      final pathRoom = uri.pathSegments.isNotEmpty ? uri.pathSegments.last : '';
      if (pathRoom.isNotEmpty) roomName = pathRoom;
    }
    return MeetingTarget(serverUrl: serverUrl, roomName: roomName);
  }

  Uri get meetingUri =>
      Uri.parse('${meetingTarget.serverUrl}/${meetingTarget.roomName}');
}

class MeetingTarget {
  const MeetingTarget({required this.serverUrl, required this.roomName});

  final String serverUrl;
  final String roomName;
}
