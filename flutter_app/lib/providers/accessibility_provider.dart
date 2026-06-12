import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AccessibilityNeedProfile {
  none,
  visual,
  hearing,
  dual,
}

class AccessibilityProvider with ChangeNotifier {
  static const _visualSupportKey = 'accessibility_visual_support';
  static const _hearingSupportKey = 'accessibility_hearing_support';
  static const _highContrastKey = 'accessibility_high_contrast';
  static const _largeTextKey = 'accessibility_large_text';
  static const _largerControlsKey = 'accessibility_larger_controls';
  static const _screenReaderHintsKey = 'accessibility_screen_reader_hints';
  static const _visualAlertsKey = 'accessibility_visual_alerts';
  static const _lectureSummaryKey = 'accessibility_lecture_summary';
  static const _messageHighlightsKey = 'accessibility_message_highlights';
  static const _needProfileKey = 'accessibility_need_profile';
  static const _liveCaptionsKey = 'accessibility_live_captions';
  static const _voiceNavigationKey = 'accessibility_voice_navigation';
  static const _imageDescriptionsKey = 'accessibility_image_descriptions';
  static const _accessibilityInsightsKey = 'accessibility_insights';

  bool _visualSupportEnabled = false;
  bool _hearingSupportEnabled = false;
  bool _highContrastEnabled = false;
  bool _largeTextEnabled = false;
  bool _largerControlsEnabled = false;
  bool _screenReaderHintsEnabled = false;
  bool _visualAlertsEnabled = false;
  bool _lectureSummaryEnabled = false;
  bool _messageHighlightsEnabled = false;
  bool _liveCaptionsEnabled = false;
  bool _voiceNavigationEnabled = false;
  bool _imageDescriptionsEnabled = false;
  bool _accessibilityInsightsEnabled = false;
  AccessibilityNeedProfile _needProfile = AccessibilityNeedProfile.none;
  bool _loaded = false;

  AccessibilityProvider() {
    _load();
  }

  bool get loaded => _loaded;
  bool get visualSupportEnabled => _visualSupportEnabled;
  bool get hearingSupportEnabled => _hearingSupportEnabled;
  bool get highContrastEnabled => _highContrastEnabled;
  bool get largeTextEnabled => _largeTextEnabled;
  bool get largerControlsEnabled => _largerControlsEnabled;
  bool get screenReaderHintsEnabled => _screenReaderHintsEnabled;
  bool get visualAlertsEnabled => _visualAlertsEnabled;
  bool get lectureSummaryEnabled => _lectureSummaryEnabled;
  bool get messageHighlightsEnabled => _messageHighlightsEnabled;
  bool get liveCaptionsEnabled => _liveCaptionsEnabled;
  bool get voiceNavigationEnabled => _voiceNavigationEnabled;
  bool get imageDescriptionsEnabled => _imageDescriptionsEnabled;
  bool get accessibilityInsightsEnabled => _accessibilityInsightsEnabled;
  AccessibilityNeedProfile get needProfile => _needProfile;
  int get activeAdvancedFeaturesCount => [
    _liveCaptionsEnabled,
    _voiceNavigationEnabled,
    _imageDescriptionsEnabled,
    _accessibilityInsightsEnabled,
  ].where((enabled) => enabled).length;
  int get activeBasicFeaturesCount => [
    _largeTextEnabled,
    _largerControlsEnabled,
    _highContrastEnabled,
    _screenReaderHintsEnabled,
    _visualAlertsEnabled,
    _lectureSummaryEnabled,
    _messageHighlightsEnabled,
  ].where((enabled) => enabled).length;

  String get needProfileLabel => switch (_needProfile) {
    AccessibilityNeedProfile.none => 'بدون إعداد خاص',
    AccessibilityNeedProfile.visual => 'احتياج بصري',
    AccessibilityNeedProfile.hearing => 'احتياج سمعي',
    AccessibilityNeedProfile.dual => 'احتياج سمعي وبصري',
  };

  List<String> get enabledFeatureLabels {
    final labels = <String>[];
    if (_largeTextEnabled) labels.add('تكبير النصوص');
    if (_largerControlsEnabled) labels.add('تكبير العناصر');
    if (_highContrastEnabled) labels.add('التباين العالي');
    if (_screenReaderHintsEnabled) labels.add('تلميحات قارئ الشاشة');
    if (_visualAlertsEnabled) labels.add('التنبيهات البصرية');
    if (_lectureSummaryEnabled) labels.add('الملخص النصي');
    if (_messageHighlightsEnabled) labels.add('تمييز الرسائل');
    if (_liveCaptionsEnabled) labels.add('Live Captions');
    if (_voiceNavigationEnabled) labels.add('التنقل الصوتي');
    if (_imageDescriptionsEnabled) labels.add('وصف الصور');
    if (_accessibilityInsightsEnabled) labels.add('Accessibility Insights');
    return labels;
  }

  double get textScaleFactor => _largeTextEnabled ? 1.18 : 1.0;
  double get controlScaleFactor => _largerControlsEnabled ? 1.12 : 1.0;

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    _visualSupportEnabled = prefs.getBool(_visualSupportKey) ?? false;
    _hearingSupportEnabled = prefs.getBool(_hearingSupportKey) ?? false;
    _highContrastEnabled = prefs.getBool(_highContrastKey) ?? false;
    _largeTextEnabled = prefs.getBool(_largeTextKey) ?? false;
    _largerControlsEnabled = prefs.getBool(_largerControlsKey) ?? false;
    _screenReaderHintsEnabled = prefs.getBool(_screenReaderHintsKey) ?? false;
    _visualAlertsEnabled = prefs.getBool(_visualAlertsKey) ?? false;
    _lectureSummaryEnabled = prefs.getBool(_lectureSummaryKey) ?? false;
    _messageHighlightsEnabled =
        prefs.getBool(_messageHighlightsKey) ?? false;
    _liveCaptionsEnabled = prefs.getBool(_liveCaptionsKey) ?? false;
    _voiceNavigationEnabled = prefs.getBool(_voiceNavigationKey) ?? false;
    _imageDescriptionsEnabled = prefs.getBool(_imageDescriptionsKey) ?? false;
    _accessibilityInsightsEnabled =
        prefs.getBool(_accessibilityInsightsKey) ?? false;
    final profileName = prefs.getString(_needProfileKey) ?? 'none';
    _needProfile = AccessibilityNeedProfile.values.firstWhere(
      (profile) => profile.name == profileName,
      orElse: () => AccessibilityNeedProfile.none,
    );
    _loaded = true;
    notifyListeners();
  }

  Future<void> _setBool(String key, bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, value);
  }

  Future<void> _setProfileValue(AccessibilityNeedProfile profile) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_needProfileKey, profile.name);
  }

  Future<void> setVisualSupport(bool enabled) async {
    _visualSupportEnabled = enabled;
    if (enabled) {
      _largeTextEnabled = true;
      _largerControlsEnabled = true;
      _highContrastEnabled = true;
      _screenReaderHintsEnabled = true;
      await _setBool(_largeTextKey, true);
      await _setBool(_largerControlsKey, true);
      await _setBool(_highContrastKey, true);
      await _setBool(_screenReaderHintsKey, true);
    }
    await _setBool(_visualSupportKey, enabled);
    _syncNeedProfileFromToggles();
    notifyListeners();
  }

  Future<void> setHearingSupport(bool enabled) async {
    _hearingSupportEnabled = enabled;
    if (enabled) {
      _visualAlertsEnabled = true;
      _lectureSummaryEnabled = true;
      _messageHighlightsEnabled = true;
      await _setBool(_visualAlertsKey, true);
      await _setBool(_lectureSummaryKey, true);
      await _setBool(_messageHighlightsKey, true);
    }
    await _setBool(_hearingSupportKey, enabled);
    _syncNeedProfileFromToggles();
    notifyListeners();
  }

  Future<void> setHighContrast(bool enabled) async {
    _highContrastEnabled = enabled;
    await _setBool(_highContrastKey, enabled);
    _syncNeedProfileFromToggles();
    notifyListeners();
  }

  Future<void> setLargeText(bool enabled) async {
    _largeTextEnabled = enabled;
    await _setBool(_largeTextKey, enabled);
    _syncNeedProfileFromToggles();
    notifyListeners();
  }

  Future<void> setLargerControls(bool enabled) async {
    _largerControlsEnabled = enabled;
    await _setBool(_largerControlsKey, enabled);
    _syncNeedProfileFromToggles();
    notifyListeners();
  }

  Future<void> setScreenReaderHints(bool enabled) async {
    _screenReaderHintsEnabled = enabled;
    await _setBool(_screenReaderHintsKey, enabled);
    _syncNeedProfileFromToggles();
    notifyListeners();
  }

  Future<void> setVisualAlerts(bool enabled) async {
    _visualAlertsEnabled = enabled;
    await _setBool(_visualAlertsKey, enabled);
    _syncNeedProfileFromToggles();
    notifyListeners();
  }

  Future<void> setLectureSummary(bool enabled) async {
    _lectureSummaryEnabled = enabled;
    await _setBool(_lectureSummaryKey, enabled);
    _syncNeedProfileFromToggles();
    notifyListeners();
  }

  Future<void> setMessageHighlights(bool enabled) async {
    _messageHighlightsEnabled = enabled;
    await _setBool(_messageHighlightsKey, enabled);
    _syncNeedProfileFromToggles();
    notifyListeners();
  }

  Future<void> applyNeedProfile(AccessibilityNeedProfile profile) async {
    _needProfile = profile;
    switch (profile) {
      case AccessibilityNeedProfile.none:
        _visualSupportEnabled = false;
        _hearingSupportEnabled = false;
        _highContrastEnabled = false;
        _largeTextEnabled = false;
        _largerControlsEnabled = false;
        _screenReaderHintsEnabled = false;
        _visualAlertsEnabled = false;
      _lectureSummaryEnabled = false;
      _messageHighlightsEnabled = false;
      _liveCaptionsEnabled = false;
      _voiceNavigationEnabled = false;
      _imageDescriptionsEnabled = false;
      _accessibilityInsightsEnabled = false;
      break;
      case AccessibilityNeedProfile.visual:
        _visualSupportEnabled = true;
        _hearingSupportEnabled = false;
        _highContrastEnabled = true;
        _largeTextEnabled = true;
        _largerControlsEnabled = true;
        _screenReaderHintsEnabled = true;
        _visualAlertsEnabled = false;
      _lectureSummaryEnabled = false;
      _messageHighlightsEnabled = false;
      _liveCaptionsEnabled = false;
      _voiceNavigationEnabled = false;
      _imageDescriptionsEnabled = true;
      _accessibilityInsightsEnabled = false;
      break;
      case AccessibilityNeedProfile.hearing:
        _visualSupportEnabled = false;
        _hearingSupportEnabled = true;
        _highContrastEnabled = false;
        _largeTextEnabled = false;
        _largerControlsEnabled = false;
        _screenReaderHintsEnabled = false;
        _visualAlertsEnabled = true;
      _lectureSummaryEnabled = true;
      _messageHighlightsEnabled = true;
      _liveCaptionsEnabled = true;
      _voiceNavigationEnabled = false;
      _imageDescriptionsEnabled = false;
      _accessibilityInsightsEnabled = true;
      break;
      case AccessibilityNeedProfile.dual:
        _visualSupportEnabled = true;
        _hearingSupportEnabled = true;
        _highContrastEnabled = true;
        _largeTextEnabled = true;
        _largerControlsEnabled = true;
        _screenReaderHintsEnabled = true;
        _visualAlertsEnabled = true;
      _lectureSummaryEnabled = true;
      _messageHighlightsEnabled = true;
      _liveCaptionsEnabled = true;
      _voiceNavigationEnabled = false;
      _imageDescriptionsEnabled = true;
      _accessibilityInsightsEnabled = true;
      break;
    }

    await _setProfileValue(profile);
    await _persistCurrentState();
    notifyListeners();
  }

  Future<void> _persistCurrentState() async {
    await _setBool(_visualSupportKey, _visualSupportEnabled);
    await _setBool(_hearingSupportKey, _hearingSupportEnabled);
    await _setBool(_highContrastKey, _highContrastEnabled);
    await _setBool(_largeTextKey, _largeTextEnabled);
    await _setBool(_largerControlsKey, _largerControlsEnabled);
    await _setBool(_screenReaderHintsKey, _screenReaderHintsEnabled);
    await _setBool(_visualAlertsKey, _visualAlertsEnabled);
    await _setBool(_lectureSummaryKey, _lectureSummaryEnabled);
    await _setBool(_messageHighlightsKey, _messageHighlightsEnabled);
    await _setBool(_liveCaptionsKey, _liveCaptionsEnabled);
    await _setBool(_voiceNavigationKey, _voiceNavigationEnabled);
    await _setBool(_imageDescriptionsKey, _imageDescriptionsEnabled);
    await _setBool(_accessibilityInsightsKey, _accessibilityInsightsEnabled);
  }

  void _syncNeedProfileFromToggles() {
    if (_visualSupportEnabled && _hearingSupportEnabled) {
      _needProfile = AccessibilityNeedProfile.dual;
    } else if (_visualSupportEnabled) {
      _needProfile = AccessibilityNeedProfile.visual;
    } else if (_hearingSupportEnabled) {
      _needProfile = AccessibilityNeedProfile.hearing;
    } else {
      _needProfile = AccessibilityNeedProfile.none;
    }
    _setProfileValue(_needProfile);
  }

  Future<void> setLiveCaptions(bool enabled) async {
    _liveCaptionsEnabled = enabled;
    await _setBool(_liveCaptionsKey, enabled);
    notifyListeners();
  }

  Future<void> setVoiceNavigation(bool enabled) async {
    _voiceNavigationEnabled = enabled;
    await _setBool(_voiceNavigationKey, enabled);
    notifyListeners();
  }

  Future<void> setImageDescriptions(bool enabled) async {
    _imageDescriptionsEnabled = enabled;
    await _setBool(_imageDescriptionsKey, enabled);
    notifyListeners();
  }

  Future<void> setAccessibilityInsights(bool enabled) async {
    _accessibilityInsightsEnabled = enabled;
    await _setBool(_accessibilityInsightsKey, enabled);
    notifyListeners();
  }
}
