import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../providers/accessibility_provider.dart';

class AccessibilitySettingsScreen extends StatelessWidget {
  const AccessibilitySettingsScreen({super.key});

  void _showVoiceCommandsSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => Directionality(
        textDirection: TextDirection.rtl,
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(24),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'أوامر صوتية مقترحة',
                style: GoogleFonts.cairo(
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'هذه أوامر جاهزة لمرحلة الربط القادمة مع Voice Commands:',
                style: GoogleFonts.cairo(height: 1.6),
              ),
              const SizedBox(height: 12),
              _commandChip('افتح الواجبات'),
              _commandChip('افتح الإعلانات'),
              _commandChip('شغّل المحاضرة'),
              _commandChip('افتح المنتدى'),
              _commandChip('اعرض الاختبارات'),
              const SizedBox(height: 12),
              Text(
                'حاليًا هذه المرحلة تجهيز واجهة ومنطق آمن فقط، وسيتم ربط التنفيذ الصوتي الفعلي لاحقًا.',
                style: GoogleFonts.cairo(
                  fontSize: 12,
                  color: Theme.of(context).textTheme.bodySmall?.color,
                  height: 1.6,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AccessibilityProvider>(
      builder: (context, accessibility, _) => Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          appBar: AppBar(
            title: Text(
              'إعدادات سهولة الوصول',
              style: GoogleFonts.cairo(fontWeight: FontWeight.bold),
            ),
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _SectionCard(
                title: 'ملف الاحتياج الذكي',
                subtitle:
                    'اختر نوع الاحتياج مرة واحدة، وسنفعّل الإعدادات المناسبة تلقائيًا مع بقاء التخصيص اليدوي متاحًا.',
                children: [
                  _NeedProfileTile(
                    title: 'بدون إعداد خاص',
                    subtitle: 'الواجهة القياسية بدون تخصيص إضافي.',
                    value: AccessibilityNeedProfile.none,
                    groupValue: accessibility.needProfile,
                    onChanged: accessibility.applyNeedProfile,
                    icon: Icons.person_outline,
                  ),
                  _NeedProfileTile(
                    title: 'احتياج بصري',
                    subtitle:
                        'يكبّر النص والعناصر ويفعّل التباين العالي وتلميحات قارئ الشاشة.',
                    value: AccessibilityNeedProfile.visual,
                    groupValue: accessibility.needProfile,
                    onChanged: accessibility.applyNeedProfile,
                    icon: Icons.visibility_outlined,
                  ),
                  _NeedProfileTile(
                    title: 'احتياج سمعي',
                    subtitle:
                        'يفعّل التنبيهات البصرية والملخص النصي وتمييز الرسائل الجديدة.',
                    value: AccessibilityNeedProfile.hearing,
                    groupValue: accessibility.needProfile,
                    onChanged: accessibility.applyNeedProfile,
                    icon: Icons.hearing_outlined,
                  ),
                  _NeedProfileTile(
                    title: 'احتياج سمعي وبصري',
                    subtitle:
                        'يجمع بين التخصيص البصري والدعم النصي والمرئي معًا.',
                    value: AccessibilityNeedProfile.dual,
                    groupValue: accessibility.needProfile,
                    onChanged: accessibility.applyNeedProfile,
                    icon: Icons.accessibility_new_outlined,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _SectionCard(
                title: 'الدعم البصري',
                subtitle:
                    'يتم تفعيله فقط إذا كان المستخدم يحتاجه، ولا يظهر تأثيره لباقي المستخدمين.',
                children: [
                  SwitchListTile(
                    value: accessibility.visualSupportEnabled,
                    onChanged: accessibility.setVisualSupport,
                    title: Text(
                      'تفعيل وضع ضعف البصر',
                      style: GoogleFonts.cairo(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      'يفعّل تكبير النص، تكبير العناصر، التباين العالي، وتلميحات قارئ الشاشة.',
                      style: GoogleFonts.cairo(fontSize: 12),
                    ),
                  ),
                  SwitchListTile(
                    value: accessibility.largeTextEnabled,
                    onChanged: accessibility.setLargeText,
                    title: Text('تكبير النصوص', style: GoogleFonts.cairo()),
                  ),
                  SwitchListTile(
                    value: accessibility.largerControlsEnabled,
                    onChanged: accessibility.setLargerControls,
                    title: Text(
                      'تكبير الأزرار والعناصر',
                      style: GoogleFonts.cairo(),
                    ),
                  ),
                  SwitchListTile(
                    value: accessibility.highContrastEnabled,
                    onChanged: accessibility.setHighContrast,
                    title: Text(
                      'High Contrast Mode',
                      style: GoogleFonts.cairo(),
                    ),
                  ),
                  SwitchListTile(
                    value: accessibility.screenReaderHintsEnabled,
                    onChanged: accessibility.setScreenReaderHints,
                    title: Text(
                      'تلميحات قارئ الشاشة',
                      style: GoogleFonts.cairo(),
                    ),
                    subtitle: Text(
                      'يضيف أوصافًا أوضح للأزرار والإجراءات المهمة.',
                      style: GoogleFonts.cairo(fontSize: 12),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _SectionCard(
                title: 'الدعم السمعي',
                subtitle:
                    'يوفر بدائل مرئية ونصية للمحتوى والتنبيهات الصوتية داخل التطبيق.',
                children: [
                  SwitchListTile(
                    value: accessibility.hearingSupportEnabled,
                    onChanged: accessibility.setHearingSupport,
                    title: Text(
                      'تفعيل وضع ضعف السمع',
                      style: GoogleFonts.cairo(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      'يفعّل التنبيهات البصرية ويبرز الملخص النصي أثناء المحاضرة.',
                      style: GoogleFonts.cairo(fontSize: 12),
                    ),
                  ),
                  SwitchListTile(
                    value: accessibility.visualAlertsEnabled,
                    onChanged: accessibility.setVisualAlerts,
                    title: Text(
                      'التنبيهات البصرية',
                      style: GoogleFonts.cairo(),
                    ),
                    subtitle: Text(
                      'إظهار Banner وتنبيهات ملونة بدل الاعتماد على الصوت فقط.',
                      style: GoogleFonts.cairo(fontSize: 12),
                    ),
                  ),
                  SwitchListTile(
                    value: accessibility.lectureSummaryEnabled,
                    onChanged: accessibility.setLectureSummary,
                    title: Text(
                      'الملخص النصي للمحاضرة',
                      style: GoogleFonts.cairo(),
                    ),
                    subtitle: Text(
                      'إظهار ملخص نصي واضح داخل شاشة المحاضرة عند توفر ملاحظات المعلم.',
                      style: GoogleFonts.cairo(fontSize: 12),
                    ),
                  ),
                  SwitchListTile(
                    value: accessibility.messageHighlightsEnabled,
                    onChanged: accessibility.setMessageHighlights,
                    title: Text(
                      'تمييز الرسائل والتحديثات الجديدة',
                      style: GoogleFonts.cairo(),
                    ),
                    subtitle: Text(
                      'إظهار إشارات مرئية أوضح عند وصول رسائل أو تحديثات جديدة.',
                      style: GoogleFonts.cairo(fontSize: 12),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _SectionCard(
                title: 'الميزات المتقدمة',
                subtitle:
                    'هذه المرحلة تمهّد لقدرات أذكى مثل الترجمة الفورية والتنقل الصوتي، مع واجهات آمنة للتطوير التدريجي.',
                children: [
                  SwitchListTile(
                    value: accessibility.liveCaptionsEnabled,
                    onChanged: accessibility.setLiveCaptions,
                    title: Text(
                      'Live Captions',
                      style: GoogleFonts.cairo(),
                    ),
                    subtitle: Text(
                      'تهيئة الترجمة النصية الفورية داخل المحاضرة عند ربط خدمة Speech-to-Text لاحقًا.',
                      style: GoogleFonts.cairo(fontSize: 12),
                    ),
                  ),
                  SwitchListTile(
                    value: accessibility.voiceNavigationEnabled,
                    onChanged: accessibility.setVoiceNavigation,
                    title: Text(
                      'التنقل الصوتي',
                      style: GoogleFonts.cairo(),
                    ),
                    subtitle: Text(
                      'تجهيز أوامر صوتية مستقبلية مثل فتح الواجبات أو بدء المحاضرة.',
                      style: GoogleFonts.cairo(fontSize: 12),
                    ),
                  ),
                  if (accessibility.voiceNavigationEnabled)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () => _showVoiceCommandsSheet(context),
                        icon: const Icon(Icons.mic_none_outlined, size: 18),
                        label: Text(
                          'عرض الأوامر المقترحة',
                          style: GoogleFonts.cairo(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  SwitchListTile(
                    value: accessibility.imageDescriptionsEnabled,
                    onChanged: accessibility.setImageDescriptions,
                    title: Text(
                      'وصف الصور المساعد',
                      style: GoogleFonts.cairo(),
                    ),
                    subtitle: Text(
                      'إظهار أدوات مساعدة لشرح الصور والمحتوى المرئي عند الحاجة.',
                      style: GoogleFonts.cairo(fontSize: 12),
                    ),
                  ),
                  SwitchListTile(
                    value: accessibility.accessibilityInsightsEnabled,
                    onChanged: accessibility.setAccessibilityInsights,
                    title: Text(
                      'Accessibility Insights',
                      style: GoogleFonts.cairo(),
                    ),
                    subtitle: Text(
                      'تجهيز مؤشرات محلية تساعد على فهم استخدام أدوات الوصول لاحقًا.',
                      style: GoogleFonts.cairo(fontSize: 12),
                    ),
                  ),
                  Container(
                    margin: const EdgeInsets.only(top: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primary.withValues(
                        alpha: 0.08,
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.tune_outlined),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'عدد الميزات المتقدمة المفعلة حاليًا: ${accessibility.activeAdvancedFeaturesCount}',
                            style: GoogleFonts.cairo(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (accessibility.accessibilityInsightsEnabled)
                _SectionCard(
                  title: 'Accessibility Insights',
                  subtitle:
                      'ملخص محلي للحالة الحالية بهدف فهم وضع التخصيص النشط داخل التطبيق.',
                  children: [
                    _insightRow(
                      context,
                      'نوع الاحتياج الحالي',
                      accessibility.needProfileLabel,
                    ),
                    _insightRow(
                      context,
                      'عدد الميزات الأساسية المفعلة',
                      '${accessibility.activeBasicFeaturesCount}',
                    ),
                    _insightRow(
                      context,
                      'عدد الميزات المتقدمة المفعلة',
                      '${accessibility.activeAdvancedFeaturesCount}',
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'الميزات النشطة الآن',
                      style: GoogleFonts.cairo(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: accessibility.enabledFeatureLabels.isEmpty
                          ? [
                              _statusChip(
                                context,
                                'لا توجد ميزات مفعلة',
                              ),
                            ]
                          : accessibility.enabledFeatureLabels
                                .map((label) => _statusChip(context, label))
                                .toList(),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'TODO: يمكن ربط هذا القسم لاحقًا ببيانات استخدام فعلية داخل المحاضرات والشاشات.',
                      style: GoogleFonts.cairo(
                        fontSize: 12,
                        color: Theme.of(context).textTheme.bodySmall?.color,
                      ),
                    ),
                  ],
                ),
              if (accessibility.accessibilityInsightsEnabled)
                const SizedBox(height: 16),
              _SectionCard(
                title: 'ماذا يفعّل هذا الآن؟',
                subtitle: 'ما أصبح متاحًا بعد المرحلتين الثانية والثالثة والرابعة.',
                children: [
                  _bullet(context, 'ملف احتياج ذكي يفعّل الإعدادات تلقائيًا'),
                  _bullet(context, 'تكبير النصوص والعناصر'),
                  _bullet(context, 'وضع تباين عالٍ اختياري'),
                  _bullet(context, 'تهيئة أفضل لقارئات الشاشة'),
                  _bullet(context, 'تنبيهات مرئية أوضح لضعاف السمع'),
                  _bullet(context, 'ملخص نصي أوضح داخل شاشة المحاضرة'),
                  _bullet(context, 'إبراز بصري للرسائل والتحديثات الجديدة'),
                  _bullet(context, 'إعدادات متقدمة للترجمة الفورية ووصف الصور'),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bullet(BuildContext context, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: CircleAvatar(radius: 3),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: GoogleFonts.cairo())),
        ],
      ),
    );
  }

  Widget _commandChip(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.blueGrey.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          text,
          style: GoogleFonts.cairo(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }

  Widget _insightRow(BuildContext context, String title, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: GoogleFonts.cairo(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Text(
            value,
            style: GoogleFonts.cairo(
              fontWeight: FontWeight.bold,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusChip(BuildContext context, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: GoogleFonts.cairo(fontSize: 12, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.subtitle,
    required this.children,
  });

  final String title;
  final String subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: GoogleFonts.cairo(
              fontWeight: FontWeight.bold,
              fontSize: 17,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: GoogleFonts.cairo(
              fontSize: 12,
              color: theme.textTheme.bodySmall?.color,
              height: 1.6,
            ),
          ),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    );
  }
}

class _NeedProfileTile extends StatelessWidget {
  const _NeedProfileTile({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.groupValue,
    required this.onChanged,
    required this.icon,
  });

  final String title;
  final String subtitle;
  final AccessibilityNeedProfile value;
  final AccessibilityNeedProfile groupValue;
  final Future<void> Function(AccessibilityNeedProfile) onChanged;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final selected = value == groupValue;
    final theme = Theme.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => onChanged(value),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected
              ? theme.colorScheme.primary.withValues(alpha: 0.08)
              : theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected
                ? theme.colorScheme.primary
                : theme.dividerColor,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Radio<AccessibilityNeedProfile>(
              value: value,
              groupValue: groupValue,
              onChanged: (selectedValue) {
                if (selectedValue != null) {
                  onChanged(selectedValue);
                }
              },
            ),
            const SizedBox(width: 8),
            Icon(icon, color: theme.colorScheme.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.cairo(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: GoogleFonts.cairo(
                      fontSize: 12,
                      color: theme.textTheme.bodySmall?.color,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
