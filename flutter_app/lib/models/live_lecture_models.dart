import 'package:flutter/material.dart';

enum LectureParticipantConnectionState {
  connected('متصل', Colors.green),
  weak('النت ضعيف', Colors.orange),
  left('خرج', Colors.red);

  const LectureParticipantConnectionState(this.label, this.color);

  final String label;
  final Color color;
}

enum PresentedFileKind { pdf, powerPoint, image }

enum AttendanceCheckStatus { noActiveCheck, activeCheck, checkEnded }

class LectureParticipant {
  const LectureParticipant({
    required this.id,
    required this.name,
    required this.isTeacher,
    required this.isMuted,
    required this.isCameraOff,
    required this.isHandRaised,
    required this.connectionState,
    required this.canOpenMic,
    this.joinTime,
    this.leaveTime,
    this.heartbeatTimes = const [],
    this.wasKicked = false,
  });

  final String id;
  final String name;
  final bool isTeacher;
  final bool isMuted;
  final bool isCameraOff;
  final bool isHandRaised;
  final LectureParticipantConnectionState connectionState;
  final bool canOpenMic;
  final DateTime? joinTime;
  final DateTime? leaveTime;
  final List<DateTime> heartbeatTimes;
  final bool wasKicked;

  Duration get attendedDuration {
    if (joinTime == null) return Duration.zero;
    final end = leaveTime ?? DateTime.now();
    return end.difference(joinTime!);
  }

  LectureParticipant copyWith({
    String? id,
    String? name,
    bool? isTeacher,
    bool? isMuted,
    bool? isCameraOff,
    bool? isHandRaised,
    LectureParticipantConnectionState? connectionState,
    bool? canOpenMic,
    DateTime? joinTime,
    DateTime? leaveTime,
    List<DateTime>? heartbeatTimes,
    bool? wasKicked,
  }) {
    return LectureParticipant(
      id: id ?? this.id,
      name: name ?? this.name,
      isTeacher: isTeacher ?? this.isTeacher,
      isMuted: isMuted ?? this.isMuted,
      isCameraOff: isCameraOff ?? this.isCameraOff,
      isHandRaised: isHandRaised ?? this.isHandRaised,
      connectionState: connectionState ?? this.connectionState,
      canOpenMic: canOpenMic ?? this.canOpenMic,
      joinTime: joinTime ?? this.joinTime,
      leaveTime: leaveTime,
      heartbeatTimes: heartbeatTimes ?? this.heartbeatTimes,
      wasKicked: wasKicked ?? this.wasKicked,
    );
  }
}

class LectureChatMessage {
  const LectureChatMessage({
    required this.senderId,
    required this.senderName,
    required this.text,
    required this.sentAt,
    required this.isTeacher,
  });

  final String senderId;
  final String senderName;
  final String text;
  final DateTime sentAt;
  final bool isTeacher;
}

class PresentedLectureFile {
  const PresentedLectureFile({
    required this.name,
    required this.kind,
    required this.sharedAt,
    required this.sharedBy,
    this.dataUrl,
  });

  final String name;
  final PresentedFileKind kind;
  final String? dataUrl;
  final DateTime sharedAt;
  final String sharedBy;
}

class LectureQuickQuiz {
  const LectureQuickQuiz({
    required this.id,
    required this.question,
    required this.options,
    required this.createdAt,
    required this.answers,
    required this.active,
  });

  final String id;
  final String question;
  final List<String> options;
  final DateTime createdAt;
  final Map<String, int> answers;
  final bool active;

  LectureQuickQuiz copyWith({
    String? id,
    String? question,
    List<String>? options,
    DateTime? createdAt,
    Map<String, int>? answers,
    bool? active,
  }) {
    return LectureQuickQuiz(
      id: id ?? this.id,
      question: question ?? this.question,
      options: options ?? this.options,
      createdAt: createdAt ?? this.createdAt,
      answers: answers ?? this.answers,
      active: active ?? this.active,
    );
  }
}

class LiveLectureRoomState {
  LiveLectureRoomState({required this.lectureId});

  final String lectureId;
  String lectureTitle = '';
  String teacherId = '';
  String meetingUrl = '';
  Map<String, LectureParticipant> participants = {};
  List<LectureChatMessage> messages = const [];
  PresentedLectureFile? presentedFile;
  bool whiteboardOpen = false;
  String whiteboardNotes = '';
  bool recordingEnabled = false;
  bool studentMicLocked = false;
  bool allStudentsMuted = false;
  LectureQuickQuiz? quiz;
  AttendanceCheckSession? attendanceCheck;

  int get activeParticipantCount => participants.values
      .where(
        (p) => p.connectionState == LectureParticipantConnectionState.connected,
      )
      .length;

  bool canStudentOpenMic(String participantId) {
    final participant = participants[participantId];
    return participant?.canOpenMic ?? false;
  }

  List<LectureParticipant> raisedHands() {
    return participants.values
        .where((participant) => participant.isHandRaised)
        .toList();
  }

  List<String> attendanceCodes() {
    return participants.values
        .where((p) => !p.isTeacher && p.joinTime != null)
        .map((p) => p.id)
        .toList();
  }
}

class AttendanceCheckSession {
  const AttendanceCheckSession({
    required this.id,
    required this.startedByTeacherId,
    required this.startedAt,
    required this.durationSeconds,
    required this.expiresAt,
    required this.responses,
    required this.status,
  });

  final String id;
  final String startedByTeacherId;
  final DateTime startedAt;
  final int durationSeconds;
  final DateTime expiresAt;
  final Map<String, AttendanceCheckResponse> responses;
  final AttendanceCheckStatus status;

  bool get isActive =>
      status == AttendanceCheckStatus.activeCheck &&
      DateTime.now().isBefore(expiresAt);

  Duration get remaining {
    final diff = expiresAt.difference(DateTime.now());
    return diff.isNegative ? Duration.zero : diff;
  }

  AttendanceCheckSession copyWith({
    String? id,
    String? startedByTeacherId,
    DateTime? startedAt,
    int? durationSeconds,
    DateTime? expiresAt,
    Map<String, AttendanceCheckResponse>? responses,
    AttendanceCheckStatus? status,
  }) {
    return AttendanceCheckSession(
      id: id ?? this.id,
      startedByTeacherId: startedByTeacherId ?? this.startedByTeacherId,
      startedAt: startedAt ?? this.startedAt,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      expiresAt: expiresAt ?? this.expiresAt,
      responses: responses ?? this.responses,
      status: status ?? this.status,
    );
  }
}

class AttendanceCheckResponse {
  const AttendanceCheckResponse({
    required this.studentId,
    required this.studentName,
    required this.pressedAt,
    required this.checkId,
  });

  final String studentId;
  final String studentName;
  final DateTime pressedAt;
  final String checkId;
}
