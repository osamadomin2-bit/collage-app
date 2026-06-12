import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../constants/theme.dart';
import '../models/live_lecture_models.dart';

class ParticipantsPanel extends StatelessWidget {
  const ParticipantsPanel({
    super.key,
    required this.participants,
    required this.currentUserId,
    required this.isTeacher,
    required this.onKick,
    required this.attendanceStatusFor,
  });

  final List<LectureParticipant> participants;
  final String currentUserId;
  final bool isTeacher;
  final ValueChanged<String> onKick;
  final String Function(LectureParticipant participant) attendanceStatusFor;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.72,
        maxChildSize: 0.92,
        minChildSize: 0.45,
        builder: (_, controller) => Container(
          decoration: BoxDecoration(
            color: context.appSurface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              const SizedBox(height: 12),
              Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: context.appBorder.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'المشاركون',
                        style: GoogleFonts.cairo(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    Text(
                      '${participants.length} متصل/مسجل',
                      style: GoogleFonts.cairo(color: context.appTextLight),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: participants.isEmpty
                    ? Center(
                        child: Text(
                          'سيظهر المشاركون هنا تلقائيًا عند الربط المباشر.',
                          style: GoogleFonts.cairo(color: context.appTextLight),
                        ),
                      )
                    : ListView.separated(
                        controller: controller,
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                        itemBuilder: (_, index) {
                          final participant = participants[index];
                          return _ParticipantTile(
                            participant: participant,
                            currentUserId: currentUserId,
                            isTeacher: isTeacher,
                            attendanceStatusFor: attendanceStatusFor,
                            onKick: onKick,
                          );
                        },
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemCount: participants.length,
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ParticipantTile extends StatelessWidget {
  const _ParticipantTile({
    required this.participant,
    required this.currentUserId,
    required this.isTeacher,
    required this.onKick,
    required this.attendanceStatusFor,
  });

  final LectureParticipant participant;
  final String currentUserId;
  final bool isTeacher;
  final ValueChanged<String> onKick;
  final String Function(LectureParticipant participant) attendanceStatusFor;

  @override
  Widget build(BuildContext context) {
    final isSelf = participant.id == currentUserId;
    final canKick = isTeacher && !participant.isTeacher && !isSelf;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.appSurfaceVariant.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.appBorder.withValues(alpha: 0.35)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 21,
                backgroundColor: participant.isTeacher
                    ? const Color(0xFF0F3C66)
                    : const Color(0xFF1A5C92),
                child: Text(
                  participant.name.characters.first,
                  style: GoogleFonts.cairo(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      participant.name,
                      style: GoogleFonts.cairo(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _statusChip(
                          participant.connectionState.label,
                          participant.connectionState.color,
                        ),
                        _statusChip(
                          participant.isMuted
                              ? 'الميكروفون مغلق'
                              : 'الميكروفون مفتوح',
                          participant.isMuted ? Colors.orange : Colors.green,
                        ),
                        _statusChip(
                          participant.isCameraOff
                              ? 'الكاميرا مغلقة'
                              : 'الكاميرا تعمل',
                          participant.isCameraOff
                              ? Colors.orange
                              : Colors.green,
                        ),
                        if (participant.isHandRaised)
                          _statusChip('رفع يده', Colors.deepPurple),
                      ],
                    ),
                  ],
                ),
              ),
              if (canKick)
                IconButton(
                  tooltip: 'طرد الطالب',
                  onPressed: () => onKick(participant.id),
                  icon: const Icon(Icons.person_remove_alt_1_rounded),
                  color: Colors.red[700],
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  'الدخول: ${_formatDateTime(participant.joinTime)}',
                  style: GoogleFonts.cairo(
                    fontSize: 12,
                    color: context.appTextLight,
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  'الحالة: ${attendanceStatusFor(participant)}',
                  textAlign: TextAlign.end,
                  style: GoogleFonts.cairo(
                    fontSize: 12,
                    color: context.appTextLight,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _statusChip(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: GoogleFonts.cairo(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }

  String _formatDateTime(DateTime? time) {
    if (time == null) return '--';
    final month = time.month.toString().padLeft(2, '0');
    final day = time.day.toString().padLeft(2, '0');
    final h = time.hour.toString().padLeft(2, '0');
    final m = time.minute.toString().padLeft(2, '0');
    return '$day/$month $h:$m';
  }
}
