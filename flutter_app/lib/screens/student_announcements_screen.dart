import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../providers/accessibility_provider.dart';
import '../services/data_service.dart';
import '../widgets/accessible_action.dart';
import '../widgets/offline_image.dart';
import 'announcement_detail_screen.dart';

class StudentAnnouncementsScreen extends StatefulWidget {
  const StudentAnnouncementsScreen({super.key});

  @override
  State<StudentAnnouncementsScreen> createState() =>
      _StudentAnnouncementsScreenState();
}

class _StudentAnnouncementsScreenState
    extends State<StudentAnnouncementsScreen> {
  final DataService _dataService = DataService();

  @override
  void initState() {
    super.initState();
    _dataService.addListener(_onDataChanged);
    _dataService.fetchAnnouncements();
    _dataService.startAnnouncementsAutoRefresh();
  }

  @override
  void dispose() {
    _dataService.removeListener(_onDataChanged);
    _dataService.stopAnnouncementsAutoRefresh();
    super.dispose();
  }

  void _onDataChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final announcements = _dataService.announcements;
    final screenReaderHintsEnabled = context
        .select<AccessibilityProvider, bool>(
          (provider) => provider.screenReaderHintsEnabled,
        );
    final hearingSupportEnabled = context.select<AccessibilityProvider, bool>(
      (provider) => provider.hearingSupportEnabled,
    );
    final visualAlertsEnabled = context.select<AccessibilityProvider, bool>(
      (provider) => provider.visualAlertsEnabled,
    );
    final imageDescriptionsEnabled = context
        .select<AccessibilityProvider, bool>(
          (provider) => provider.imageDescriptionsEnabled,
        );
    final importantAnnouncements = announcements
        .where((item) => item.priority == 'هام جداً')
        .length;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(
          backgroundColor: theme.colorScheme.surface,
          elevation: 0,
          title: Text(
            'الإعلانات',
            style: GoogleFonts.cairo(
              color: theme.colorScheme.onSurface,
              fontWeight: FontWeight.bold,
            ),
          ),
          leading: AccessibleAction(
            label: 'العودة من شاشة الإعلانات',
            child: IconButton(
              icon: Icon(
                LucideIcons.arrowRight,
                color: theme.colorScheme.onSurface,
              ),
              onPressed: () => Navigator.pop(context),
            ),
          ),
          actions: [
            if (screenReaderHintsEnabled)
              AccessibleAction(
                label: 'قراءة ملخص الإعلانات الحالية',
                child: IconButton(
                  tooltip: 'قراءة الملخص',
                  onPressed: () {
                    final summary = announcements.isEmpty
                        ? 'لا توجد إعلانات حالياً.'
                        : 'يوجد ${announcements.length} إعلان${announcements.length == 1 ? '' : 'ات'}'
                              '${importantAnnouncements > 0 ? ' منها $importantAnnouncements إعلان مهم' : ''}.';
                    AccessibleAction.announce(context, summary);
                  },
                  icon: Icon(
                    LucideIcons.volume2,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ),
          ],
        ),
        body: Column(
          children: [
            if (hearingSupportEnabled &&
                visualAlertsEnabled &&
                importantAnnouncements > 0)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.amber.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.amber.shade700),
                ),
                child: Row(
                  children: [
                    const Icon(LucideIcons.bellRing, color: Colors.amber),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'يوجد $importantAnnouncements إعلان مهم يحتاج المراجعة.',
                        style: GoogleFonts.cairo(
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: announcements.isEmpty ? 1 : announcements.length,
                itemBuilder: (context, index) {
                  if (announcements.isEmpty) {
                    return Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surface,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(
                              isDark ? 0.2 : 0.03,
                            ),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                        border: Border.all(color: theme.dividerColor),
                      ),
                      child: Center(
                        child: Text(
                          'لا توجد إعلانات حالياً',
                          style: GoogleFonts.cairo(
                            color: theme.textTheme.bodySmall?.color,
                          ),
                        ),
                      ),
                    );
                  }

                  final a = announcements[index];
                  return AccessibleAction(
                    label: 'إعلان بعنوان ${a.title}. اضغط لفتح التفاصيل',
                    child: InkWell(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) =>
                                AnnouncementDetailScreen(announcementId: a.id),
                          ),
                        );
                      },
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surface,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(
                                isDark ? 0.2 : 0.03,
                              ),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                          border: Border.all(color: theme.dividerColor),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Text(
                                    a.title,
                                    textAlign: TextAlign.right,
                                    style: GoogleFonts.cairo(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                      color: theme.textTheme.bodyLarge?.color,
                                    ),
                                  ),
                                ),
                                AccessibleAction(
                                  label: 'قراءة نص الإعلان ${a.title}',
                                  child: IconButton(
                                    tooltip: 'قراءة الإعلان',
                                    onPressed: () => AccessibleAction.announce(
                                      context,
                                      '${a.title}. ${a.content}',
                                    ),
                                    icon: Icon(
                                      LucideIcons.volume2,
                                      color: theme.colorScheme.primary,
                                      size: 18,
                                    ),
                                  ),
                                ),
                                if (a.priority == 'هام جداً')
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.red.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      'هام',
                                      style: GoogleFonts.cairo(
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.red,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              a.content,
                              textAlign: TextAlign.right,
                              style: GoogleFonts.cairo(
                                fontSize: 12,
                                color: theme.textTheme.bodySmall?.color,
                              ),
                            ),
                            if (a.imageUrl.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: SizedBox(
                                  height: 220,
                                  width: double.infinity,
                                  child: OfflineImage(
                                    url: a.imageUrl,
                                    fit: BoxFit.contain,
                                    alignment: Alignment.center,
                                  ),
                                ),
                              ),
                              if (imageDescriptionsEnabled)
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: TextButton.icon(
                                    onPressed: () => AccessibleAction.announce(
                                      context,
                                      'وصف الصورة التلقائي سيحتاج خدمة ذكاء اصطناعي أو تكامل خارجي لاحقًا. يمكنك حاليًا الاعتماد على عنوان الإعلان ونصه لفهم سياق الصورة.',
                                    ),
                                    icon: const Icon(
                                      LucideIcons.scanLine,
                                      size: 18,
                                    ),
                                    label: Text(
                                      'وصف الصورة',
                                      style: GoogleFonts.cairo(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Text(
                                  a.date,
                                  style: GoogleFonts.cairo(
                                    fontSize: 10,
                                    color: Colors.grey,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                const Icon(
                                  LucideIcons.clock,
                                  size: 12,
                                  color: Colors.grey,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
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
}
