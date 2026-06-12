import 'package:flutter/foundation.dart';

import '../models/live_lecture_models.dart';

abstract class RealtimeService extends Listenable {
  LiveLectureRoomState roomFor(String lectureId);

  void ensureRoom({
    required String lectureId,
    required String lectureTitle,
    required String teacherId,
    String? teacherName,
    required String meetingUrl,
  });

  void upsertParticipant(String lectureId, LectureParticipant participant);

  void updateParticipantMedia(
    String lectureId,
    String participantId, {
    bool? isMuted,
    bool? isCameraOff,
  });

  void setParticipantConnection(
    String lectureId,
    String participantId,
    LectureParticipantConnectionState connectionState,
  );

  void setHandRaised(String lectureId, String participantId, bool raised);

  void addMessage(String lectureId, LectureChatMessage message);

  void setPresentedFile(String lectureId, PresentedLectureFile file);

  void setWhiteboardOpen(String lectureId, bool open);

  void setWhiteboardNotes(String lectureId, String notes);

  void publishQuiz(String lectureId, LectureQuickQuiz quiz);

  void answerQuiz(String lectureId, String participantId, int optionIndex);

  void clearQuiz(String lectureId);

  void setRecording(String lectureId, bool enabled);

  void setStudentMicLock(String lectureId, bool enabled);

  void muteAllStudents(String lectureId);

  void kickParticipant(String lectureId, String participantId);

  void markParticipantLeft(String lectureId, String participantId);

  void recordHeartbeat(String lectureId, String participantId, DateTime time);

  void startAttendanceCheck(String lectureId, AttendanceCheckSession session);

  void respondToAttendanceCheck(
    String lectureId,
    AttendanceCheckResponse response,
  );

  void endAttendanceCheck(String lectureId);

  void markLectureEnded(String lectureId);
}

class MockRealtimeService extends ChangeNotifier implements RealtimeService {
  MockRealtimeService._();

  static final MockRealtimeService instance = MockRealtimeService._();

  final Map<String, LiveLectureRoomState> _rooms = {};

  @override
  LiveLectureRoomState roomFor(String lectureId) {
    return _rooms.putIfAbsent(
      lectureId,
      () => LiveLectureRoomState(lectureId: lectureId),
    );
  }

  @override
  void ensureRoom({
    required String lectureId,
    required String lectureTitle,
    required String teacherId,
    String? teacherName,
    required String meetingUrl,
  }) {
    final room = roomFor(lectureId);
    room.lectureTitle = lectureTitle;
    room.teacherId = teacherId;
    room.meetingUrl = meetingUrl;
    if (teacherName != null && teacherName.isNotEmpty) {
      final current = room.participants[teacherId];
      room.participants[teacherId] =
          (current ??
                  LectureParticipant(
                    id: teacherId,
                    name: teacherName,
                    isTeacher: true,
                    isMuted: false,
                    isCameraOff: false,
                    isHandRaised: false,
                    connectionState:
                        LectureParticipantConnectionState.connected,
                    canOpenMic: true,
                    joinTime: DateTime.now(),
                  ))
              .copyWith(
                name: teacherName,
                isTeacher: true,
                connectionState: LectureParticipantConnectionState.connected,
              );
    }
    notifyListeners();
  }

  @override
  void upsertParticipant(String lectureId, LectureParticipant participant) {
    final room = roomFor(lectureId);
    final previous = room.participants[participant.id];
    room.participants[participant.id] = participant.copyWith(
      joinTime: participant.joinTime ?? previous?.joinTime ?? DateTime.now(),
      leaveTime: participant.leaveTime,
      heartbeatTimes: participant.heartbeatTimes.isEmpty
          ? (previous?.heartbeatTimes ?? const [])
          : participant.heartbeatTimes,
    );
    notifyListeners();
  }

  @override
  void updateParticipantMedia(
    String lectureId,
    String participantId, {
    bool? isMuted,
    bool? isCameraOff,
  }) {
    final room = roomFor(lectureId);
    final participant = room.participants[participantId];
    if (participant == null) return;
    room.participants[participantId] = participant.copyWith(
      isMuted: isMuted,
      isCameraOff: isCameraOff,
      connectionState: LectureParticipantConnectionState.connected,
      leaveTime: null,
    );
    notifyListeners();
  }

  @override
  void setParticipantConnection(
    String lectureId,
    String participantId,
    LectureParticipantConnectionState connectionState,
  ) {
    final room = roomFor(lectureId);
    final participant = room.participants[participantId];
    if (participant == null) return;
    room.participants[participantId] = participant.copyWith(
      connectionState: connectionState,
    );
    notifyListeners();
  }

  @override
  void setHandRaised(String lectureId, String participantId, bool raised) {
    final room = roomFor(lectureId);
    final participant = room.participants[participantId];
    if (participant == null) return;
    room.participants[participantId] = participant.copyWith(
      isHandRaised: raised,
    );
    notifyListeners();
  }

  @override
  void addMessage(String lectureId, LectureChatMessage message) {
    final room = roomFor(lectureId);
    room.messages = [...room.messages, message];
    notifyListeners();
  }

  @override
  void setPresentedFile(String lectureId, PresentedLectureFile file) {
    final room = roomFor(lectureId);
    room.presentedFile = file;
    notifyListeners();
  }

  @override
  void setWhiteboardOpen(String lectureId, bool open) {
    final room = roomFor(lectureId);
    room.whiteboardOpen = open;
    notifyListeners();
  }

  @override
  void setWhiteboardNotes(String lectureId, String notes) {
    final room = roomFor(lectureId);
    room.whiteboardNotes = notes;
    notifyListeners();
  }

  @override
  void publishQuiz(String lectureId, LectureQuickQuiz quiz) {
    final room = roomFor(lectureId);
    room.quiz = quiz;
    notifyListeners();
  }

  @override
  void answerQuiz(String lectureId, String participantId, int optionIndex) {
    final room = roomFor(lectureId);
    final quiz = room.quiz;
    if (quiz == null) return;
    final answers = Map<String, int>.from(quiz.answers);
    answers[participantId] = optionIndex;
    room.quiz = quiz.copyWith(answers: answers);
    notifyListeners();
  }

  @override
  void clearQuiz(String lectureId) {
    final room = roomFor(lectureId);
    room.quiz = null;
    notifyListeners();
  }

  @override
  void setRecording(String lectureId, bool enabled) {
    final room = roomFor(lectureId);
    room.recordingEnabled = enabled;
    notifyListeners();
  }

  @override
  void setStudentMicLock(String lectureId, bool enabled) {
    final room = roomFor(lectureId);
    room.studentMicLocked = enabled;
    notifyListeners();
  }

  @override
  void muteAllStudents(String lectureId) {
    final room = roomFor(lectureId);
    final next = <String, LectureParticipant>{};
    for (final entry in room.participants.entries) {
      next[entry.key] = entry.value.isTeacher
          ? entry.value
          : entry.value.copyWith(isMuted: true, canOpenMic: false);
    }
    room.participants = next;
    room.allStudentsMuted = true;
    notifyListeners();
  }

  @override
  void kickParticipant(String lectureId, String participantId) {
    final room = roomFor(lectureId);
    final participant = room.participants[participantId];
    if (participant == null) return;
    room.participants[participantId] = participant.copyWith(
      connectionState: LectureParticipantConnectionState.left,
      leaveTime: DateTime.now(),
      isHandRaised: false,
      isMuted: true,
      isCameraOff: true,
      wasKicked: true,
    );
    notifyListeners();
  }

  @override
  void markParticipantLeft(String lectureId, String participantId) {
    final room = roomFor(lectureId);
    final participant = room.participants[participantId];
    if (participant == null) return;
    room.participants[participantId] = participant.copyWith(
      connectionState: LectureParticipantConnectionState.left,
      leaveTime: participant.leaveTime ?? DateTime.now(),
      isHandRaised: false,
    );
    notifyListeners();
  }

  @override
  void recordHeartbeat(String lectureId, String participantId, DateTime time) {
    final room = roomFor(lectureId);
    final participant = room.participants[participantId];
    if (participant == null) return;
    room.participants[participantId] = participant.copyWith(
      heartbeatTimes: [...participant.heartbeatTimes, time],
    );
    notifyListeners();
  }

  @override
  void startAttendanceCheck(String lectureId, AttendanceCheckSession session) {
    final room = roomFor(lectureId);
    room.attendanceCheck = session;
    notifyListeners();
  }

  @override
  void respondToAttendanceCheck(
    String lectureId,
    AttendanceCheckResponse response,
  ) {
    final room = roomFor(lectureId);
    final check = room.attendanceCheck;
    if (check == null) return;
    final nextResponses = Map<String, AttendanceCheckResponse>.from(
      check.responses,
    );
    nextResponses[response.studentId] = response;
    room.attendanceCheck = check.copyWith(responses: nextResponses);
    notifyListeners();
  }

  @override
  void endAttendanceCheck(String lectureId) {
    final room = roomFor(lectureId);
    final check = room.attendanceCheck;
    if (check == null) return;
    room.attendanceCheck = check.copyWith(
      status: AttendanceCheckStatus.checkEnded,
    );
    notifyListeners();
  }

  @override
  void markLectureEnded(String lectureId) {
    final room = roomFor(lectureId);
    final next = <String, LectureParticipant>{};
    for (final entry in room.participants.entries) {
      next[entry.key] = entry.value.copyWith(
        connectionState: LectureParticipantConnectionState.left,
        leaveTime: entry.value.leaveTime ?? DateTime.now(),
      );
    }
    room.participants = next;
    room.whiteboardOpen = false;
    room.recordingEnabled = false;
    if (room.attendanceCheck != null) {
      room.attendanceCheck = room.attendanceCheck!.copyWith(
        status: AttendanceCheckStatus.checkEnded,
      );
    }
    notifyListeners();
  }
}
