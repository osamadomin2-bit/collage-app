import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:qr_flutter/qr_flutter.dart';

class VideoSection extends StatelessWidget {
  const VideoSection({
    super.key,
    required this.channelName,
    required this.isTeacher,
    required this.isMeetingActive,
    required this.roomName,
    required this.joinCode,
    required this.remainingTime,
    required this.participantCount,
  });

  final String channelName;
  final bool isTeacher;
  final bool isMeetingActive;
  final String roomName;
  final String joinCode;
  final String remainingTime;
  final int participantCount;

  @override
  Widget build(BuildContext context) {
    final stageColor = isMeetingActive
        ? const Color(0xFF0E2A47)
        : const Color(0xFF132D46);
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [stageColor, const Color(0xFF09182A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: const [
          BoxShadow(
            color: Color(0x22000000),
            blurRadius: 28,
            offset: Offset(0, 16),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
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
                    color: Colors.white.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isMeetingActive ? Icons.circle : Icons.circle_outlined,
                        color: isMeetingActive
                            ? Colors.greenAccent
                            : Colors.orangeAccent,
                        size: 12,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        isMeetingActive ? 'الجلسة مفتوحة' : 'جاهزة للفتح',
                        style: GoogleFonts.cairo(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                Text(
                  isTeacher ? 'وضع المعلم' : 'وضع الطالب',
                  style: GoogleFonts.cairo(
                    color: Colors.white70,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Text(
              channelName,
              style: GoogleFonts.cairo(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              isMeetingActive
                  ? 'المحاضرة تعمل الآن داخل تجربة Jitsi المدمجة'
                  : 'افتح القاعة لتبدأ تجربة محاضرة شبيهة بـ Teams مع أدوات الصف.',
              style: GoogleFonts.cairo(
                color: Colors.white.withValues(alpha: 0.82),
                height: 1.6,
              ),
            ),
            const SizedBox(height: 22),
            Container(
              width: double.infinity,
              constraints: const BoxConstraints(minHeight: 220),
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
              ),
              child: Column(
                children: [
                  Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 76,
                          height: 76,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withValues(alpha: 0.08),
                          ),
                          child: Icon(
                            isMeetingActive
                                ? Icons.videocam_rounded
                                : Icons.video_camera_back_outlined,
                            size: 34,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          isMeetingActive
                              ? 'المحاضرة تعمل الآن داخل تجربة Jitsi المدمجة'
                              : 'نافذة الاجتماع جاهزة',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.cairo(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'الغرفة: $roomName',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.cairo(color: Colors.white70),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      _metric(
                        'الرمز',
                        joinCode.isEmpty ? '-' : joinCode,
                        Icons.password_rounded,
                      ),
                      const SizedBox(width: 10),
                      _metric('المتبقي', remainingTime, Icons.timer_outlined),
                      const SizedBox(width: 10),
                      _metric(
                        'المشاركون',
                        '$participantCount',
                        Icons.groups_2_outlined,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (isTeacher && joinCode.isNotEmpty) ...[
              const SizedBox(height: 18),
              Center(
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: QrImageView(
                    data: joinCode,
                    version: QrVersions.auto,
                    size: 148,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _metric(String label, String value, IconData icon) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: Colors.white70, size: 18),
            const SizedBox(height: 10),
            Text(
              label,
              style: GoogleFonts.cairo(color: Colors.white70, fontSize: 11),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.cairo(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
