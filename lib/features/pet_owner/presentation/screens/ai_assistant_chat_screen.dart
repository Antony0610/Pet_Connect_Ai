import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:petconnect_ai/core/providers/core_providers.dart';
import 'package:petconnect_ai/core/theme/tokens/app_durations.dart';
import 'package:petconnect_ai/core/theme/tokens/app_radius.dart';
import 'package:petconnect_ai/core/theme/tokens/app_spacing.dart';
import 'package:petconnect_ai/core/theme/tokens/app_typography.dart';
import 'package:petconnect_ai/core/utils/extensions/context_extensions.dart';
import 'package:petconnect_ai/core/utils/external_actions.dart';
import 'package:petconnect_ai/features/ai_services/domain/entities/ai_action_model.dart';
import 'package:petconnect_ai/features/ai_services/domain/entities/ai_conversation.dart';
import 'package:petconnect_ai/features/ai_services/presentation/providers/ai_providers.dart';
import 'package:petconnect_ai/features/ai_services/presentation/services/ai_action_dispatcher.dart';
import 'package:petconnect_ai/features/auth/presentation/providers/auth_providers.dart';
import 'package:petconnect_ai/features/pet_owner/domain/entities/pet.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/providers/mascot_provider.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/providers/pet_providers.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/widgets/ai_mascot_companion.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/widgets/ai_widgets.dart';
import 'package:petconnect_ai/features/smart_collar/presentation/providers/smart_collar_providers.dart';
import 'package:petconnect_ai/router/route_paths.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

enum _Role { user, ai }

/// Scoped context mode for AI Chat (decoupled from the global Home/Health pet).
enum AiChatContextMode { general, allPets, singlePet }

/// Computes exact character end offsets for newline-preserving word streaming
/// so `\n`, headings, bullets, tables, and code fences are NEVER flattened.
List<int> computeStreamEndOffsets(String text, {int wordsPerBatch = 4}) {
  if (text.isEmpty) return const [];
  final matches = RegExp(r'\S+').allMatches(text).toList();
  if (matches.isEmpty) return [text.length];
  final offsets = <int>[];
  final step = math.max(1, wordsPerBatch);
  for (var i = 0; i < matches.length; i += step) {
    final last = math.min(i + step - 1, matches.length - 1);
    offsets.add(matches[last].end);
  }
  if (offsets.last < text.length) {
    offsets[offsets.length - 1] = text.length;
  }
  return offsets;
}

class _ChatMessage {
  _ChatMessage(
    this.role,
    this.text, {
    this.images = const [],
    this.modelLabel,
    this.isStreaming = false,
  }) : liveText = ValueNotifier<String>(text);

  final _Role role;
  String text;
  final ValueNotifier<String> liveText;
  final List<Uint8List> images;
  String? modelLabel;
  String? urgencyLevel;
  List<String> recommendations = const [];
  bool isStreaming;
  bool isError = false;
  String? retryPrompt;
  List<Uint8List> retryImages = const [];
  AppAction? action;

  void setText(String next) {
    text = next;
    liveText.value = next;
  }

  void dispose() => liveText.dispose();
}

class _AiModelOption {
  const _AiModelOption({
    required this.key,
    required this.label,
    required this.shortLabel,
    required this.subtitle,
    required this.tag,
    required this.color,
    required this.icon,
  });

  final String key;
  final String label;
  final String shortLabel;
  final String subtitle;
  final String tag;
  final Color color;
  final IconData icon;
}

class _StarterCardSpec {
  const _StarterCardSpec({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.prompt,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final String prompt;
}

/// Pure helper producing up to [maxTurns] prior completed turns formatted for
/// the `ai-assistant` Edge Function (`role: 'user' | 'model'`).
List<Map<String, dynamic>> buildAiConversationHistory(
  List<({bool isUser, String text, bool isError, bool isStreaming})> turns, {
  int maxTurns = 15,
}) {
  final valid = turns
      .where((t) => !t.isError && !t.isStreaming && t.text.trim().isNotEmpty)
      .toList();
  final slice = valid.length > maxTurns
      ? valid.sublist(valid.length - maxTurns)
      : valid;
  return slice
      .map(
        (t) => <String, dynamic>{
          'role': t.isUser ? 'user' : 'model',
          'parts': <Map<String, String>>[
            <String, String>{
              'text': t.text.length > 2000 ? t.text.substring(0, 2000) : t.text,
            },
          ],
        },
      )
      .toList();
}

/// **AI Assistant Chat** — `/owner/ai/chat`.
///
/// Modern Clinical Herbarium conversational studio featuring:
/// - Editorial borderless AI prose stream with Fraunces empty state
/// - Multi-turn conversation history wired to `ai-assistant`
/// - Server-created conversations (zero UUID FK race)
/// - Live two-tier floating pill composer with elevated voice recording dock,
///   harmonic sound-level waveform, append-not-wipe dictation, and Stop control
/// - Vision triage banners, `AiGradientBorderCard` recommendations, photo
///   lightbox, tables, blockquotes, links, and Obsidian Pine code blocks
class AiAssistantChatScreen extends ConsumerStatefulWidget {
  const AiAssistantChatScreen({
    super.key,
    this.initialConversationId,
    this.initialPrompt,
    this.openedFromHub = false,
  });

  final String? initialConversationId;
  final String? initialPrompt;
  final bool openedFromHub;

  @override
  ConsumerState<AiAssistantChatScreen> createState() =>
      _AiAssistantChatScreenState();
}

class _AiAssistantChatScreenState extends ConsumerState<AiAssistantChatScreen> {
  final TextEditingController _composer = TextEditingController();
  final FocusNode _composerFocus = FocusNode();
  final ScrollController _scroll = ScrollController();
  final stt.SpeechToText _speechToText = stt.SpeechToText();

  final List<_ChatMessage> _messages = [];
  final List<Uint8List> _pendingImages = [];

  bool _isSending = false;
  bool _isStreaming = false;
  bool _isListening = false;
  bool _speechEnabled = false;
  bool _showScrollToBottom = false;
  bool _composerFocused = false;
  bool _hasText = false;

  static const String _prefContextMode = 'app_ai_chat_context_mode';
  static const String _prefContextPetId = 'app_ai_chat_context_pet_id';

  String? _activeConversationId;
  String _selectedModelKey = 'gemini-3.5-flash-lite';
  String _activeModelShort = 'Flash-Lite 3.5';
  String _dictationLocale = 'en_IN';
  String _dictationBaseText = '';
  AiChatContextMode _contextMode = AiChatContextMode.general;
  String? _contextPetId;
  final ValueNotifier<double> _soundLevelNotifier = ValueNotifier<double>(0.0);
  final ValueNotifier<int> _listenSecondsNotifier = ValueNotifier<int>(0);
  Timer? _listenTimer;
  int _generationEpoch = 0;
  int _composerCharCount = 0;

  static const List<_StarterCardSpec> _starterCards = [
    _StarterCardSpec(
      icon: Icons.medical_information_rounded,
      color: Color(0xFFC2512D),
      title: 'Check a symptom',
      subtitle: 'Itching, redness, or lethargy',
      prompt:
          'What are the most common causes of skin redness, itching, or mild lethargy in pets, and when should I see a vet?',
    ),
    _StarterCardSpec(
      icon: Icons.restaurant_rounded,
      color: Color(0xFF0F4C3A),
      title: 'Food & toxicity',
      subtitle: 'Check safe foods & hazards',
      prompt:
          'Which everyday foods and household plants are toxic to dogs and cats, and what safe snacks can I offer?',
    ),
    _StarterCardSpec(
      icon: Icons.monitor_weight_rounded,
      color: Color(0xFF165B6B),
      title: 'Daily calories',
      subtitle: 'Estimate RER & portion plan',
      prompt:
          'Show how to calculate daily resting (RER) and maintenance (MER) calories for dogs and cats, with an example.',
    ),
    _StarterCardSpec(
      icon: Icons.vaccines_rounded,
      color: Color(0xFF9A6F22),
      title: 'Vaccine prep',
      subtitle: 'Boosters & post-shot care',
      prompt:
          'How should I prepare my pet for an upcoming vaccination appointment, and what normal side effects should I expect?',
    ),
  ];

  // Ordered fastest → deepest based on live AI Studio quotas & TTFT benchmarks.
  static const List<_AiModelOption> _topGeminiModels = [
    _AiModelOption(
      key: 'gemini-3.5-flash-lite',
      label: 'Gemini 3.5 Flash-Lite',
      shortLabel: 'Flash-Lite 3.5',
      subtitle: 'Lowest latency & 15 RPM quota — best for everyday chat',
      tag: 'Fastest',
      color: Color(0xFF0F4C3A),
      icon: Icons.bolt_rounded,
    ),
    _AiModelOption(
      key: 'gemini-3.1-flash-lite',
      label: 'Gemini 3.1 Flash-Lite',
      shortLabel: 'Flash-Lite 3.1',
      subtitle: 'High-speed backup tier (15 RPM quota)',
      tag: 'Fast Backup',
      color: Color(0xFF165B6B),
      icon: Icons.speed_rounded,
    ),
    _AiModelOption(
      key: 'gemini-helium',
      label: 'Gemini Helium',
      shortLabel: 'Helium',
      subtitle: 'Balanced fast reasoning with low thinking latency (5 RPM)',
      tag: 'Balanced',
      color: Color(0xFF1E4E79),
      icon: Icons.auto_awesome_rounded,
    ),
    _AiModelOption(
      key: 'gemini-3.8-flash',
      label: 'Gemini 3.8 Flash',
      shortLabel: 'Flash 3.8',
      subtitle: 'Deepest reasoning for complex clinical triage (5 RPM)',
      tag: 'Deep',
      color: Color(0xFF3F4D7A),
      icon: Icons.psychology_rounded,
    ),
  ];

  static String _friendlyModelLabel(String raw) {
    final normalized = raw.trim().toLowerCase();
    for (final m in _topGeminiModels) {
      if (normalized == m.key) return m.shortLabel;
    }
    if (normalized.contains('helium')) return 'Helium';
    return raw.replaceAll('gemini-', '');
  }

  @override
  void initState() {
    super.initState();
    _loadPreferences();
    _initSpeech();
    _scroll.addListener(_handleScrollListener);
    _composerFocus.addListener(_handleFocusChange);
    _composer.addListener(_handleTextChange);
    if (widget.initialConversationId != null &&
        widget.initialConversationId!.isNotEmpty) {
      _activeConversationId = widget.initialConversationId;
      unawaited(_loadConversationHistory(widget.initialConversationId!));
    }
    if (widget.initialPrompt != null &&
        widget.initialPrompt!.trim().isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          unawaited(_sendPrompt(widget.initialPrompt!.trim()));
        }
      });
    }
  }

  @override
  void dispose() {
    _generationEpoch++;
    _listenTimer?.cancel();
    unawaited(_speechToText.stop());
    _scroll.removeListener(_handleScrollListener);
    _composerFocus.removeListener(_handleFocusChange);
    _composer.removeListener(_handleTextChange);
    _composer.dispose();
    _composerFocus.dispose();
    _scroll.dispose();
    _soundLevelNotifier.dispose();
    _listenSecondsNotifier.dispose();
    for (final m in _messages) {
      m.dispose();
    }
    super.dispose();
  }

  void _handleFocusChange() {
    if (mounted && _composerFocused != _composerFocus.hasFocus) {
      setState(() => _composerFocused = _composerFocus.hasFocus);
    }
  }

  void _handleTextChange() {
    final len = _composer.text.length;
    final has = _composer.text.trim().isNotEmpty;
    final showCountChanged = (len >= 3000) != (_composerCharCount >= 3000);
    if (mounted && (_hasText != has || showCountChanged || len >= 3000)) {
      setState(() {
        _hasText = has;
        _composerCharCount = len;
      });
    } else {
      _composerCharCount = len;
    }
  }

  void _loadPreferences() {
    final prefs = ref.read(sharedPreferencesProvider);
    final savedModel = prefs.getString('app_selected_gemini_model');
    if (savedModel != null && savedModel.isNotEmpty) {
      final match = _topGeminiModels.firstWhere(
        (m) => m.key == savedModel,
        orElse: () => _topGeminiModels.first,
      );
      _selectedModelKey = match.key;
      _activeModelShort = match.shortLabel;
    }
    final savedLocale = prefs.getString('app_voice_dictation_locale');
    if (savedLocale != null && savedLocale.isNotEmpty) {
      _dictationLocale = savedLocale;
    }
    final savedMode = prefs.getString(_prefContextMode);
    if (savedMode != null) {
      _contextMode = AiChatContextMode.values.firstWhere(
        (m) => m.name == savedMode,
        orElse: () => AiChatContextMode.general,
      );
    }
    _contextPetId = prefs.getString(_prefContextPetId);
  }

  Pet? _resolveFocusPet(List<Pet> pets) {
    if (_contextMode != AiChatContextMode.singlePet || pets.isEmpty) {
      return null;
    }
    if (_contextPetId != null) {
      for (final p in pets) {
        if (p.id == _contextPetId) return p;
      }
    }
    return pets.first;
  }

  Future<void> _setChatContext(AiChatContextMode mode, {String? petId}) async {
    setState(() {
      _contextMode = mode;
      _contextPetId = mode == AiChatContextMode.singlePet ? petId : null;
    });
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString(_prefContextMode, mode.name);
    if (_contextPetId != null) {
      await prefs.setString(_prefContextPetId, _contextPetId!);
    } else {
      await prefs.remove(_prefContextPetId);
    }
  }

  void _handleScrollListener() {
    if (!_scroll.hasClients) return;
    final distanceFromBottom =
        _scroll.position.maxScrollExtent - _scroll.offset;
    final isScrolledUp = distanceFromBottom > 150;
    if (isScrolledUp != _showScrollToBottom && mounted) {
      setState(() => _showScrollToBottom = isScrolledUp);
    }
  }

  bool get _isPinnedToBottom {
    if (!_scroll.hasClients) return true;
    return (_scroll.position.maxScrollExtent - _scroll.offset) < 120;
  }

  void _scrollToBottom({bool force = false}) {
    if (!force && !_isPinnedToBottom) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      unawaited(
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
        ),
      );
    });
  }

  Future<void> _initSpeech() async {
    try {
      final status = await Permission.microphone.status;
      if (status.isGranted) {
        _speechEnabled = await _speechToText.initialize(
          onError: (_) {
            if (mounted) {
              _stopListeningUi();
            }
          },
          onStatus: (status) {
            if ((status == 'notListening' || status == 'done') && mounted) {
              _stopListeningUi();
            }
          },
        );
      }
      if (mounted) setState(() {});
    } catch (_) {}
  }

  void _stopListeningUi() {
    _listenTimer?.cancel();
    _listenTimer = null;
    _soundLevelNotifier.value = 0.0;
    _listenSecondsNotifier.value = 0;
    if (mounted) {
      setState(() => _isListening = false);
    }
  }

  Future<void> _startDictation() async {
    await HapticFeedback.mediumImpact();
    var micStatus = await Permission.microphone.status;
    if (!micStatus.isGranted) {
      micStatus = await Permission.microphone.request();
      if (micStatus.isPermanentlyDenied) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Microphone access is required for voice input. Enable it in Settings.',
              ),
              action: SnackBarAction(
                label: 'Settings',
                onPressed: openAppSettings,
              ),
            ),
          );
        }
        return;
      }
      if (!micStatus.isGranted) {
        if (mounted) {
          context.showSnackbar('Microphone permission denied.');
        }
        return;
      }
    }

    if (!_speechEnabled) {
      _speechEnabled = await _speechToText.initialize(
        onError: (_) {
          if (mounted) _stopListeningUi();
        },
        onStatus: (status) {
          if ((status == 'notListening' || status == 'done') && mounted) {
            _stopListeningUi();
          }
        },
      );
    }

    if (!_speechEnabled) {
      if (mounted) {
        context.showSnackbar(
          'Speech recognition is unavailable on this device.',
        );
      }
      return;
    }

    _dictationBaseText = _composer.text.trimRight();
    _listenTimer?.cancel();
    _soundLevelNotifier.value = 0.18;
    _listenSecondsNotifier.value = 0;
    setState(() => _isListening = true);
    _listenTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _isListening) {
        _listenSecondsNotifier.value++;
      }
    });

    await _speechToText.listen(
      listenOptions: stt.SpeechListenOptions(
        listenMode: stt.ListenMode.dictation,
        cancelOnError: true,
        partialResults: true,
        localeId: _dictationLocale == 'auto' ? null : _dictationLocale,
      ),
      onSoundLevelChange: (level) {
        if (!mounted || !_isListening) return;
        // Map typical dB/RMS range [-2..10] or [-50..0] smoothly into [0..1].
        final normalized = level <= 0
            ? ((level + 50.0) / 50.0).clamp(0.0, 1.0)
            : ((level + 2.0) / 12.0).clamp(0.0, 1.0);
        _soundLevelNotifier.value = normalized;
      },
      onResult: (result) {
        if (!mounted) return;
        final spoken = result.recognizedWords.trim();
        final combined = _dictationBaseText.isEmpty
            ? spoken
            : (spoken.isEmpty
                  ? _dictationBaseText
                  : '$_dictationBaseText $spoken');
        _composer.value = TextEditingValue(
          text: combined,
          selection: TextSelection.collapsed(offset: combined.length),
        );
        if (result.finalResult && _isListening) {
          _stopListeningUi();
        }
      },
    );
  }

  Future<void> _cancelDictation() async {
    await HapticFeedback.lightImpact();
    await _speechToText.cancel();
    _composer.value = TextEditingValue(
      text: _dictationBaseText,
      selection: TextSelection.collapsed(offset: _dictationBaseText.length),
    );
    _stopListeningUi();
  }

  Future<void> _finishDictation({bool sendAfter = false}) async {
    await HapticFeedback.lightImpact();
    await _speechToText.stop();
    _stopListeningUi();
    if (sendAfter && _composer.text.trim().isNotEmpty) {
      await _sendPrompt(_composer.text);
    }
  }

  Future<void> _cycleDictationLocale() async {
    await HapticFeedback.selectionClick();
    final nextLocale = _dictationLocale == 'en_IN'
        ? 'ml_IN'
        : (_dictationLocale == 'ml_IN' ? 'auto' : 'en_IN');
    setState(() => _dictationLocale = nextLocale);
    await ref
        .read(sharedPreferencesProvider)
        .setString('app_voice_dictation_locale', nextLocale);
  }

  String get _localeShortLabel => switch (_dictationLocale) {
    'ml_IN' => 'മലയാളം',
    'auto' => 'AUTO',
    _ => 'EN',
  };

  Future<void> _loadConversationHistory(String conversationId) async {
    try {
      final repo = ref.read(aiRepositoryProvider);
      final result = await repo.getMessages(conversationId);
      result.fold(
        (failure) {
          if (mounted) {
            context.showSnackbar(
              'Could not load conversation: ${failure.message}',
            );
          }
        },
        (msgs) {
          if (!mounted) return;
          String? restoredModel;
          for (final m in _messages) {
            m.dispose();
          }
          setState(() {
            _messages.clear();
            for (final m in msgs) {
              final rawModel = m.metadata['model']?.toString();
              if (rawModel != null &&
                  rawModel.trim().isNotEmpty &&
                  rawModel != 'offline') {
                restoredModel = _friendlyModelLabel(rawModel);
              }
              final isUser = m.senderRole == 'user';
              final extractedAction = isUser
                  ? null
                  : AppAction.extractFromText(m.messageText);
              final cleanText = isUser
                  ? m.messageText
                  : AppAction.cleanDisplayText(m.messageText);
              final chatMsg = _ChatMessage(
                isUser ? _Role.user : _Role.ai,
                cleanText,
                modelLabel: isUser ? null : restoredModel,
              )..action = extractedAction;
              _messages.add(chatMsg);
            }
            if (restoredModel != null) {
              _activeModelShort = restoredModel!;
            }
          });
          _scrollToBottom(force: true);
        },
      );
    } catch (_) {}
  }

  void _startNewConversation() {
    HapticFeedback.lightImpact();
    _generationEpoch++;
    if (_isListening) {
      unawaited(_speechToText.cancel());
      _stopListeningUi();
    }
    for (final m in _messages) {
      m.dispose();
    }
    setState(() {
      _messages.clear();
      _pendingImages.clear();
      _composer.clear();
      _activeConversationId = null;
      _isSending = false;
      _isStreaming = false;
    });
  }

  Future<void> _pickImage() async {
    if (_isListening) {
      await _finishDictation();
    }
    if (!mounted) return;

    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final scheme = ctx.colorScheme;
        return Container(
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius: AppRadius.brBottomSheet,
            border: Border(
              top: BorderSide(
                color: scheme.outlineVariant.withValues(alpha: 0.45),
              ),
            ),
          ),
          padding: EdgeInsets.fromLTRB(
            AppSpacing.md,
            10,
            AppSpacing.md,
            ctx.viewPadding.bottom + AppSpacing.md,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: scheme.outlineVariant.withValues(alpha: 0.7),
                    borderRadius: AppRadius.brPill,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Attach Symptom Photo',
                style: ctx.textTheme.titleMedium?.copyWith(
                  fontWeight: AppTypography.semiBold,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '1 photo per visual symptom scan for focused assessment.',
                style: ctx.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                shape: const RoundedRectangleBorder(
                  borderRadius: AppRadius.brCard,
                ),
                leading: CircleAvatar(
                  backgroundColor: scheme.primaryContainer,
                  child: Icon(
                    Icons.camera_alt_rounded,
                    color: scheme.onPrimaryContainer,
                    size: 20,
                  ),
                ),
                title: const Text('Take Photo'),
                subtitle: const Text('Capture coat, skin, eye, or posture'),
                onTap: () => Navigator.pop(ctx, ImageSource.camera),
              ),
              const SizedBox(height: 4),
              ListTile(
                shape: const RoundedRectangleBorder(
                  borderRadius: AppRadius.brCard,
                ),
                leading: CircleAvatar(
                  backgroundColor: scheme.secondaryContainer,
                  child: Icon(
                    Icons.photo_library_rounded,
                    color: scheme.onSecondaryContainer,
                    size: 20,
                  ),
                ),
                title: const Text('Choose from Gallery'),
                subtitle: const Text('Select one existing clear photo'),
                onTap: () => Navigator.pop(ctx, ImageSource.gallery),
              ),
            ],
          ),
        );
      },
    );

    if (source == null) return;

    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 82,
      );
      if (picked != null) {
        final bytes = await picked.readAsBytes();
        if (!mounted) return;
        setState(() {
          _pendingImages
            ..clear()
            ..add(bytes);
        });
      }
    } catch (e) {
      if (mounted) {
        context.showSnackbar('Failed to load image: $e');
      }
    }
  }

  String _buildAppRagContext(
    AiChatContextMode mode,
    Pet? focusPet,
    List<Pet> allPets,
  ) {
    final buffer = StringBuffer();
    if (mode == AiChatContextMode.general) {
      try {
        final profile = ref.read(currentUserProfileProvider).valueOrNull;
        final city = profile?.city;
        if (city != null && city.trim().isNotEmpty) {
          buffer.writeln('LOCATION: ${city.trim()}');
        }
        final now = DateTime.now().toLocal();
        buffer.writeln(
          'LOCAL TIME: ${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')} ${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}',
        );
      } catch (_) {}
      return buffer.toString();
    }

    try {
      final profile = ref.read(currentUserProfileProvider).valueOrNull;
      final city = profile?.city ?? 'Not specified';
      final now = DateTime.now().toLocal();
      buffer.writeln(
        'REGION: $city | TIME: ${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}',
      );
    } catch (_) {}

    try {
      final targetPets = mode == AiChatContextMode.singlePet && focusPet != null
          ? <Pet>[focusPet]
          : allPets;
      if (targetPets.isNotEmpty) {
        buffer.writeln(
          mode == AiChatContextMode.singlePet
              ? '\nFOCUSED PET:'
              : '\nHOUSEHOLD PETS (${targetPets.length}):',
        );
        for (final p in targetPets) {
          final dobStr = p.dateOfBirth != null
              ? '${p.dateOfBirth!.year}-${p.dateOfBirth!.month.toString().padLeft(2, '0')}-${p.dateOfBirth!.day.toString().padLeft(2, '0')}'
              : 'Unknown';
          buffer.writeln(
            '- ${p.name} (pet_id: ${p.id}): ${p.species}, ${p.breed ?? 'Unknown'}, ${p.gender}, DOB: $dobStr, Weight: ${p.weightKg ?? 'N/A'} kg, Health: ${p.healthStatus}',
          );
        }
      }
    } catch (_) {}

    try {
      final collars = ref.read(registeredCollarsProvider).valueOrNull ?? [];
      final scopedCollars =
          mode == AiChatContextMode.singlePet && focusPet != null
          ? collars.where((c) => c.petId == focusPet.id).toList()
          : collars;
      if (scopedCollars.isNotEmpty) {
        buffer.writeln('\nSMART COLLARS:');
        for (final c in scopedCollars) {
          buffer.writeln(
            '- ${c.deviceId} (collar_id: ${c.id}, pet_id: ${c.petId}): Battery ${c.batteryPercentage}%, Lost Mode ${c.isLostMode ? 'Active' : 'Normal'}',
          );
        }
      }
    } catch (_) {}

    try {
      final scans = ref.read(aiHealthScansProvider).valueOrNull ?? [];
      final scopedScans =
          mode == AiChatContextMode.singlePet && focusPet != null
          ? scans.where((s) => s.petId == focusPet.id).toList()
          : scans;
      if (scopedScans.isNotEmpty) {
        buffer.writeln('\nRECENT AI SCANS:');
        for (final s in scopedScans.take(
          mode == AiChatContextMode.allPets ? 2 : 3,
        )) {
          final dateStr = s.createdAt.toIso8601String().split('T').first;
          final clean = s.analysisSummary.replaceAll('\n', ' ').trim();
          final snippet = clean.length > 100
              ? '${clean.substring(0, 100)}...'
              : clean;
          buffer.writeln('- $dateStr | ${s.urgencyLevel}: $snippet');
        }
      }
    } catch (_) {}

    final full = buffer.toString();
    if (full.length <= 1400) return full;
    final cut = full.lastIndexOf('\n', 1400);
    return full.substring(0, cut > 0 ? cut : 1400);
  }

  void _stopGeneration() {
    HapticFeedback.lightImpact();
    _generationEpoch++;
    setState(() {
      _isSending = false;
      _isStreaming = false;
      for (final m in _messages) {
        m.isStreaming = false;
      }
    });
  }

  Future<void> _streamIntoMessage(
    _ChatMessage aiMsg,
    String fullResponse, {
    required int epoch,
    String? modelLabel,
    String? urgencyLevel,
    List<String> recommendations = const [],
  }) async {
    final extractedAction = AppAction.extractFromText(fullResponse);
    final cleanResponse = AppAction.cleanDisplayText(fullResponse).trim();

    aiMsg
      ..modelLabel = modelLabel
      ..urgencyLevel = urgencyLevel
      ..recommendations = recommendations
      ..action = extractedAction
      ..isError = false
      ..isStreaming = true;
    aiMsg.setText('');

    final reduced = AppDurations.prefersReducedMotion(context);
    if (reduced) {
      if (!mounted || epoch != _generationEpoch) return;
      aiMsg.setText(cleanResponse);
      setState(() {
        aiMsg.isStreaming = false;
        _isStreaming = false;
      });
      _scrollToBottom();
      return;
    }

    if (mounted) {
      setState(() => _isStreaming = true);
    }

    // Preserve EVERY newline, bullet, heading, table row, and code fence verbatim.
    final offsets = computeStreamEndOffsets(cleanResponse, wordsPerBatch: 4);
    for (final endOffset in offsets) {
      if (!mounted || epoch != _generationEpoch) return;
      aiMsg.setText(cleanResponse.substring(0, endOffset));
      _scrollToBottom();
      await Future<void>.delayed(const Duration(milliseconds: 28));
    }

    if (mounted && epoch == _generationEpoch) {
      aiMsg.setText(cleanResponse);
      setState(() {
        aiMsg.isStreaming = false;
        _isStreaming = false;
      });
      _scrollToBottom();
    }
  }

  Future<void> _sendPrompt(
    String prompt, {
    List<Uint8List>? overrideImages,
    int? replaceAiIndex,
  }) async {
    if (_isListening) {
      await _speechToText.stop();
      _stopListeningUi();
    }

    final attachedImages = overrideImages != null
        ? List<Uint8List>.from(overrideImages)
        : List<Uint8List>.from(_pendingImages);
    final hasImages = attachedImages.isNotEmpty;
    final userText = prompt.trim().isEmpty && hasImages
        ? 'Photo symptom analysis'
        : prompt.trim();
    if (userText.isEmpty && !hasImages) return;
    if (_isSending || _isStreaming) return;

    final epoch = ++_generationEpoch;

    // Build history from prior completed turns BEFORE appending the new turn.
    final historyEnd = replaceAiIndex != null
        ? math.max(0, replaceAiIndex - 1)
        : _messages.length;
    final priorTurns = _messages
        .take(historyEnd)
        .map(
          (m) => (
            isUser: m.role == _Role.user,
            text: m.text,
            isError: m.isError,
            isStreaming: m.isStreaming,
          ),
        )
        .toList();
    final historyPayload = buildAiConversationHistory(priorTurns, maxTurns: 15);

    _ChatMessage targetAiMsg;
    if (replaceAiIndex == null) {
      _composer.clear();
      _pendingImages.clear();
      targetAiMsg = _ChatMessage(
        _Role.ai,
        '',
        modelLabel: _activeModelShort,
        isStreaming: true,
      );
      setState(() {
        _messages
          ..add(_ChatMessage(_Role.user, userText, images: attachedImages))
          ..add(targetAiMsg);
        _isSending = true;
      });
    } else {
      targetAiMsg = _messages[replaceAiIndex]
        ..isError = false
        ..isStreaming = true
        ..urgencyLevel = null
        ..recommendations = const []
        ..action = null
        ..modelLabel = _activeModelShort;
      targetAiMsg.setText('');
      setState(() => _isSending = true);
    }

    _scrollToBottom(force: true);

    try {
      final repo = ref.read(aiRepositoryProvider);
      final allPets = ref.read(petsProvider).valueOrNull ?? const <Pet>[];
      final focusPet = _resolveFocusPet(allPets);
      final scopedPetId = _contextMode == AiChatContextMode.singlePet
          ? focusPet?.id
          : null;

      if (hasImages) {
        final imageBase64 = base64Encode(attachedImages.first);
        final visualPrompt = userText == 'Photo symptom analysis'
            ? 'Please thoroughly examine this pet photo. Identify the species and breed if visible, inspect coat, skin, eyes, and posture, and share structured veterinary observations and safe next steps.'
            : userText;

        final scanResult = await repo.analyzeSymptoms(
          symptomDescription: visualPrompt,
          petId: scopedPetId,
          imageBase64: imageBase64,
          preferredModel: _selectedModelKey,
        );

        if (!mounted || epoch != _generationEpoch) return;
        setState(() => _isSending = false);

        await scanResult.fold(
          (failure) async {
            targetAiMsg.setText(
              failure.message.isNotEmpty
                  ? failure.message
                  : 'Unable to analyze this photo right now. Please check your connection and retry.',
            );
            setState(() {
              targetAiMsg
                ..isStreaming = false
                ..isError = true
                ..retryPrompt = userText
                ..retryImages = attachedImages;
            });
          },
          (scan) async {
            ref.invalidate(aiHealthScansProvider);
            await _streamIntoMessage(
              targetAiMsg,
              scan.analysisSummary,
              epoch: epoch,
              modelLabel: 'Vision Scan',
              urgencyLevel: scan.urgencyLevel,
              recommendations: scan.recommendations
                  .map((e) => e.toString())
                  .toList(),
            );
          },
        );
      } else {
        // Ensure a valid server-created conversation UUID exists before sending.
        var convId = _activeConversationId;
        if (convId == null || convId.isEmpty) {
          final convResult = await repo.createConversation(
            petId: scopedPetId,
            title: userText.length > 36
                ? '${userText.substring(0, 36)}...'
                : userText,
          );
          if (!mounted || epoch != _generationEpoch) return;
          final created = convResult.fold((_) => null, (conv) => conv);
          if (created == null) {
            targetAiMsg.setText(
              'Could not start a new session. Check your internet connection and tap Retry.',
            );
            setState(() {
              _isSending = false;
              targetAiMsg
                ..isStreaming = false
                ..isError = true
                ..retryPrompt = userText
                ..retryImages = const [];
            });
            return;
          }
          convId = created.id;
          _activeConversationId = convId;
          ref.invalidate(aiConversationsProvider);
        }

        final ragContext = _buildAppRagContext(_contextMode, focusPet, allPets);
        final result = await repo
            .sendChatMessage(
              conversationId: convId,
              prompt: userText,
              petId: scopedPetId,
              ragContext: ragContext,
              preferredModel: _selectedModelKey,
              history: historyPayload,
            )
            .timeout(const Duration(seconds: 30));

        if (!mounted || epoch != _generationEpoch) return;
        setState(() => _isSending = false);

        await result.fold(
          (failure) async {
            targetAiMsg.setText(
              failure.message.isNotEmpty
                  ? failure.message
                  : 'Could not reach PetConnect AI. Check your connection and retry.',
            );
            setState(() {
              targetAiMsg
                ..isStreaming = false
                ..isError = true
                ..retryPrompt = userText
                ..retryImages = const [];
            });
          },
          (aiMsg) async {
            var label = _activeModelShort;
            final rawModel = aiMsg.metadata['model']?.toString();
            if (rawModel != null &&
                rawModel.trim().isNotEmpty &&
                rawModel != 'offline') {
              label = _friendlyModelLabel(rawModel);
              setState(() => _activeModelShort = label);
            }
            final latency = aiMsg.metadata['latency_ms'];
            final displayLabel = latency is num
                ? '$label • ${(latency / 1000).toStringAsFixed(1)}s'
                : label;
            final reply = aiMsg.messageText.trim().isNotEmpty
                ? aiMsg.messageText.trim()
                : 'I am ready to help with your pet care questions.';
            await _streamIntoMessage(
              targetAiMsg,
              reply,
              epoch: epoch,
              modelLabel: displayLabel,
            );
          },
        );
      }
    } catch (_) {
      if (!mounted || epoch != _generationEpoch) return;
      targetAiMsg.setText(
        'Request timed out or failed unexpectedly. Please check your connection and retry.',
      );
      setState(() {
        _isSending = false;
        _isStreaming = false;
        targetAiMsg
          ..isStreaming = false
          ..isError = true
          ..retryPrompt = userText
          ..retryImages = attachedImages;
      });
    } finally {
      if (mounted && epoch == _generationEpoch) {
        setState(() => _isSending = false);
        _scrollToBottom();
      }
    }
  }

  void _showModelSelectionModal(BuildContext context) {
    HapticFeedback.lightImpact();
    final scheme = context.colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.72,
        ),
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: AppRadius.brModalTop,
          border: Border(
            top: BorderSide(
              color: scheme.outlineVariant.withValues(alpha: 0.45),
            ),
          ),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                margin: const EdgeInsets.only(top: 10, bottom: 8),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: scheme.outlineVariant.withValues(alpha: 0.65),
                  borderRadius: AppRadius.brPill,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 12),
                child: Row(
                  children: [
                    Icon(Icons.tune_rounded, color: scheme.primary, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Intelligence Model',
                            style: ctx.textTheme.titleMedium?.copyWith(
                              fontWeight: AppTypography.semiBold,
                            ),
                          ),
                          Text(
                            'Pick speed or deeper clinical reasoning',
                            style: ctx.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.all(16),
                  itemCount: _topGeminiModels.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (ctx, i) {
                    final option = _topGeminiModels[i];
                    final isSelected = _selectedModelKey == option.key;
                    final accent = isDark
                        ? (Color.lerp(option.color, Colors.white, 0.34) ??
                              option.color)
                        : option.color;

                    return Material(
                      color: isSelected
                          ? option.color.withValues(alpha: isDark ? 0.18 : 0.09)
                          : scheme.surfaceContainerLowest,
                      shape: RoundedRectangleBorder(
                        borderRadius: AppRadius.brCard,
                        side: BorderSide(
                          color: isSelected
                              ? accent
                              : scheme.outlineVariant.withValues(alpha: 0.45),
                          width: isSelected ? 1.6 : 1.0,
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () async {
                          await HapticFeedback.selectionClick();
                          setState(() {
                            _selectedModelKey = option.key;
                            _activeModelShort = option.shortLabel;
                          });
                          await ref
                              .read(sharedPreferencesProvider)
                              .setString(
                                'app_selected_gemini_model',
                                option.key,
                              );
                          if (ctx.mounted) Navigator.pop(ctx);
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: [
                              Icon(option.icon, color: accent, size: 22),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            option.label,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: ctx.textTheme.labelLarge
                                                ?.copyWith(
                                                  fontWeight:
                                                      AppTypography.semiBold,
                                                  color: isSelected
                                                      ? accent
                                                      : scheme.onSurface,
                                                ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: option.color.withValues(
                                              alpha: isDark ? 0.24 : 0.12,
                                            ),
                                            borderRadius: AppRadius.brSm,
                                          ),
                                          child: Text(
                                            option.tag,
                                            style: AppTypography.mono(
                                              fontSize: 9.5,
                                              color: accent,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      option.subtitle,
                                      style: ctx.textTheme.bodySmall?.copyWith(
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (isSelected)
                                Icon(
                                  Icons.check_circle_rounded,
                                  color: accent,
                                  size: 20,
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
      ),
    );
  }

  void _showPetContextSheet(List<Pet> pets, Pet? focusPet) {
    HapticFeedback.selectionClick();
    final scheme = context.colorScheme;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: BoxDecoration(
          color: scheme.surfaceContainer,
          borderRadius: AppRadius.brBottomSheet,
          border: Border(
            top: BorderSide(
              color: scheme.outlineVariant.withValues(alpha: 0.45),
            ),
          ),
        ),
        padding: EdgeInsets.fromLTRB(
          AppSpacing.md,
          10,
          AppSpacing.md,
          ctx.viewPadding.bottom + AppSpacing.md,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: scheme.outlineVariant.withValues(alpha: 0.7),
                    borderRadius: AppRadius.brPill,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Chat Context',
                style: ctx.textTheme.titleMedium?.copyWith(
                  fontWeight: AppTypography.semiBold,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Only affects this chat — never changes your active dashboard pet.',
                style: ctx.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 10),
              ListTile(
                shape: const RoundedRectangleBorder(
                  borderRadius: AppRadius.brCard,
                ),
                selected: _contextMode == AiChatContextMode.general,
                leading: CircleAvatar(
                  backgroundColor: _contextMode == AiChatContextMode.general
                      ? scheme.primary
                      : scheme.primaryContainer,
                  child: Icon(
                    Icons.public_rounded,
                    size: 18,
                    color: _contextMode == AiChatContextMode.general
                        ? scheme.onPrimary
                        : scheme.onPrimaryContainer,
                  ),
                ),
                title: const Text(
                  'General (Common)',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: const Text(
                  'Open pet-care & general Q&A without locking one pet',
                ),
                trailing: _contextMode == AiChatContextMode.general
                    ? Icon(Icons.check_rounded, color: scheme.primary)
                    : null,
                onTap: () {
                  unawaited(_setChatContext(AiChatContextMode.general));
                  Navigator.pop(ctx);
                },
              ),
              if (pets.isNotEmpty) ...[
                ListTile(
                  shape: const RoundedRectangleBorder(
                    borderRadius: AppRadius.brCard,
                  ),
                  selected: _contextMode == AiChatContextMode.allPets,
                  leading: CircleAvatar(
                    backgroundColor: _contextMode == AiChatContextMode.allPets
                        ? scheme.primary
                        : scheme.secondaryContainer,
                    child: Icon(
                      Icons.diversity_2_rounded,
                      size: 18,
                      color: _contextMode == AiChatContextMode.allPets
                          ? scheme.onPrimary
                          : scheme.onSecondaryContainer,
                    ),
                  ),
                  title: Text(
                    'All Pets (${pets.length})',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(pets.map((p) => p.name).join(', ')),
                  trailing: _contextMode == AiChatContextMode.allPets
                      ? Icon(Icons.check_rounded, color: scheme.primary)
                      : null,
                  onTap: () {
                    unawaited(_setChatContext(AiChatContextMode.allPets));
                    Navigator.pop(ctx);
                  },
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(12, 10, 12, 4),
                  child: Text(
                    'SPECIFIC PET',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
                ...pets.map((p) {
                  final active =
                      _contextMode == AiChatContextMode.singlePet &&
                      p.id == focusPet?.id;
                  return ListTile(
                    shape: const RoundedRectangleBorder(
                      borderRadius: AppRadius.brCard,
                    ),
                    selected: active,
                    leading: CircleAvatar(
                      backgroundColor: active
                          ? scheme.primary
                          : scheme.primaryContainer,
                      child: Icon(
                        Icons.pets_rounded,
                        size: 18,
                        color: active
                            ? scheme.onPrimary
                            : scheme.onPrimaryContainer,
                      ),
                    ),
                    title: Text(
                      p.name,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      '${p.species}${p.breed != null ? ' • ${p.breed}' : ''}${p.weightKg != null ? ' • ${p.weightKg} kg' : ''}',
                    ),
                    trailing: active
                        ? Icon(Icons.check_rounded, color: scheme.primary)
                        : null,
                    onTap: () {
                      unawaited(
                        _setChatContext(
                          AiChatContextMode.singlePet,
                          petId: p.id,
                        ),
                      );
                      Navigator.pop(ctx);
                    },
                  );
                }),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _openPhotoLightbox(Uint8List bytes) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.9),
      builder: (ctx) => Stack(
        children: [
          Positioned.fill(
            child: InteractiveViewer(
              minScale: 0.8,
              maxScale: 4.0,
              child: Center(child: Image.memory(bytes, fit: BoxFit.contain)),
            ),
          ),
          Positioned(
            top: MediaQuery.viewPaddingOf(ctx).top + 12,
            right: 12,
            child: IconButton.filled(
              style: IconButton.styleFrom(
                backgroundColor: Colors.white24,
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.close_rounded),
              onPressed: () => Navigator.pop(ctx),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final pets = ref.watch(petsProvider).valueOrNull ?? const <Pet>[];
    final focusPet = _resolveFocusPet(pets);
    final conversationsAsync = ref.watch(aiConversationsProvider);
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

    return Scaffold(
      drawer: _ConversationHistoryDrawer(
        conversationsAsync: conversationsAsync,
        activeConversationId: _activeConversationId,
        onNewChat: () {
          Navigator.pop(context);
          _startNewConversation();
        },
        onSelectConversation: (id) {
          Navigator.pop(context);
          setState(() => _activeConversationId = id);
          unawaited(_loadConversationHistory(id));
        },
      ),
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          tooltip: 'Back',
          onPressed: () {
            if (context.canPop()) {
              GoRouter.of(context).pop();
            } else {
              context.goNamed(RouteNames.ownerHome);
            }
          },
        ),
        titleSpacing: 0,
        title: Row(
          children: [
            AiMascotCompanion(
              size: 32,
              isAppBarMode: true,
              showSpeechBubble: false,
              showSwitcherBadge: false,
              enableHero: true,
              onTap: () {
                if (widget.openedFromHub && context.canPop()) {
                  GoRouter.of(context).pop();
                } else {
                  context.pushNamed(RouteNames.ownerAiAssistant);
                }
              },
            ),
            const SizedBox(width: 8),
            Flexible(
              child: InkWell(
                onTap: () => _showModelSelectionModal(context),
                borderRadius: AppRadius.brPill,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHigh.withValues(alpha: 0.72),
                    borderRadius: AppRadius.brPill,
                    border: Border.all(
                      color: scheme.outlineVariant.withValues(alpha: 0.55),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.bolt_rounded, size: 14, color: scheme.primary),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          _activeModelShort,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.textTheme.labelMedium?.copyWith(
                            fontWeight: AppTypography.semiBold,
                            color: scheme.onSurface,
                          ),
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 16,
                        color: scheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_note_rounded),
            tooltip: 'New Chat',
            onPressed: _startNewConversation,
          ),
          Builder(
            builder: (ctx) => IconButton(
              icon: const Icon(Icons.history_rounded),
              tooltip: 'History',
              onPressed: () => Scaffold.of(ctx).openDrawer(),
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'More options',
            icon: const Icon(Icons.more_horiz_rounded),
            onSelected: (value) {
              if (value == 'hub') {
                if (widget.openedFromHub && context.canPop()) {
                  GoRouter.of(context).pop();
                } else {
                  context.pushNamed(RouteNames.ownerAiAssistant);
                }
              } else if (value == 'mascot') {
                final current = ref.read(mascotStyleProvider);
                showAiMascotSwitcherModal(
                  context,
                  currentStyle: current,
                  onSelect: (style) =>
                      ref.read(mascotStyleProvider.notifier).setStyle(style),
                );
              }
            },
            itemBuilder: (ctx) => const [
              PopupMenuItem(
                value: 'hub',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.grid_view_rounded, size: 19),
                  title: Text('AI Hub'),
                ),
              ),
              PopupMenuItem(
                value: 'mascot',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.auto_awesome_outlined, size: 19),
                  title: Text('3D Companion Studio'),
                ),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                _messages.isEmpty
                    ? _EmptyChatCanvas(
                        contextMode: _contextMode,
                        petCount: pets.length,
                        petName: focusPet?.name,
                        cards: _starterCards,
                        onPickPrompt: (p) => unawaited(_sendPrompt(p)),
                      )
                    : ListView.builder(
                        controller: _scroll,
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                        itemCount: _messages.length,
                        itemBuilder: (ctx, i) {
                          final m = _messages[i];
                          return Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 720),
                              child: Padding(
                                padding: const EdgeInsets.only(bottom: 18),
                                child: m.role == _Role.user
                                    ? _UserPill(
                                        text: m.text,
                                        images: m.images,
                                        onTapImage: _openPhotoLightbox,
                                      )
                                    : _AiEditorialTurn(
                                        textListenable: m.liveText,
                                        text: m.text,
                                        modelLabel: m.modelLabel,
                                        urgencyLevel: m.urgencyLevel,
                                        recommendations: m.recommendations,
                                        isWaiting:
                                            m.isStreaming &&
                                            m.text.isEmpty &&
                                            !m.isError,
                                        isStreaming: m.isStreaming,
                                        isError: m.isError,
                                        action: m.action,
                                        onRetry:
                                            m.isError && m.retryPrompt != null
                                            ? () => unawaited(
                                                _sendPrompt(
                                                  m.retryPrompt!,
                                                  overrideImages: m.retryImages,
                                                  replaceAiIndex: i,
                                                ),
                                              )
                                            : null,
                                        onRegenerate:
                                            !m.isStreaming &&
                                                !m.isError &&
                                                i > 0 &&
                                                _messages[i - 1].role ==
                                                    _Role.user
                                            ? () {
                                                final prev = _messages[i - 1];
                                                unawaited(
                                                  _sendPrompt(
                                                    prev.text,
                                                    overrideImages: prev.images,
                                                    replaceAiIndex: i,
                                                  ),
                                                );
                                              }
                                            : null,
                                        onExecuteAction: m.action != null
                                            ? () async {
                                                setState(() {});
                                                final activePets =
                                                    ref
                                                        .read(petsProvider)
                                                        .valueOrNull ??
                                                    const <Pet>[];
                                                final activeFocusPet =
                                                    _resolveFocusPet(
                                                      activePets,
                                                    );
                                                await AiActionDispatcher.execute(
                                                  context: context,
                                                  ref: ref,
                                                  action: m.action!,
                                                  activePetId:
                                                      _contextMode ==
                                                          AiChatContextMode
                                                              .singlePet
                                                      ? activeFocusPet?.id
                                                      : null,
                                                );
                                                if (mounted) setState(() {});
                                              }
                                            : null,
                                      ),
                              ),
                            ),
                          );
                        },
                      ),
                if (_showScrollToBottom && _messages.isNotEmpty)
                  Positioned(
                    bottom: 12,
                    right: 16,
                    child: Material(
                      color: scheme.surfaceContainerLowest,
                      elevation: 3,
                      shape: CircleBorder(
                        side: BorderSide(
                          color: scheme.outlineVariant.withValues(alpha: 0.6),
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => _scrollToBottom(force: true),
                        child: SizedBox(
                          width: 38,
                          height: 38,
                          child: Icon(
                            Icons.keyboard_arrow_down_rounded,
                            color: scheme.primary,
                            size: 24,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // Elevated Two-Tier Floating Pill Composer + Live Voice Dock
          SafeArea(
            top: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 740),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    12,
                    4,
                    12,
                    keyboardOpen ? 6 : 10,
                  ),
                  child: _FloatingComposerDock(
                    controller: _composer,
                    focusNode: _composerFocus,
                    isFocused: _composerFocused,
                    isListening: _isListening,
                    isBusy: _isSending || _isStreaming,
                    hasText: _hasText,
                    charCount: _composerCharCount,
                    pendingImages: _pendingImages,
                    localeLabel: _localeShortLabel,
                    soundLevelListenable: _soundLevelNotifier,
                    listenSecondsListenable: _listenSecondsNotifier,
                    contextMode: _contextMode,
                    petCount: pets.length,
                    activePet: focusPet,
                    onTapPetChip: () => _showPetContextSheet(pets, focusPet),
                    onClearText: () => _composer.clear(),
                    onAttach: _pickImage,
                    onRemoveImage: (i) =>
                        setState(() => _pendingImages.removeAt(i)),
                    onTapImage: _openPhotoLightbox,
                    onCycleLocale: () => unawaited(_cycleDictationLocale()),
                    onStartVoice: () => unawaited(_startDictation()),
                    onCancelVoice: () => unawaited(_cancelDictation()),
                    onConfirmVoice: () => unawaited(_finishDictation()),
                    onSendVoice: () =>
                        unawaited(_finishDictation(sendAfter: true)),
                    onSend: () => unawaited(_sendPrompt(_composer.text)),
                    onStop: _stopGeneration,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyChatCanvas extends StatelessWidget {
  const _EmptyChatCanvas({
    required this.contextMode,
    required this.petCount,
    required this.petName,
    required this.cards,
    required this.onPickPrompt,
  });

  final AiChatContextMode contextMode;
  final int petCount;
  final String? petName;
  final List<_StarterCardSpec> cards;
  final ValueChanged<String> onPickPrompt;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final heading = switch (contextMode) {
      AiChatContextMode.general => 'How can I help today?',
      AiChatContextMode.allPets =>
        petCount > 0
            ? 'How can I help your $petCount pets?'
            : 'How can I help your pets today?',
      AiChatContextMode.singlePet =>
        (petName != null && petName!.trim().isNotEmpty)
            ? 'How can I care for ${petName!.trim()}?'
            : 'How can I help your pet today?',
    };

    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            children: [
              const AiMascotCompanion(
                size: 74,
                showSpeechBubble: false,
                showSwitcherBadge: false,
                enableHero: false,
              ),
              const SizedBox(height: 14),
              Text(
                heading,
                textAlign: TextAlign.center,
                style: context.textTheme.headlineSmall?.copyWith(
                  color: scheme.onSurface,
                  fontWeight: AppTypography.semiBold,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Ask about symptoms, diet, vaccines, or attach a photo for a visual check.',
                textAlign: TextAlign.center,
                style: context.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 24),
              LayoutBuilder(
                builder: (context, constraints) {
                  final cols = constraints.maxWidth >= 320 ? 2 : 1;
                  final rows = <Widget>[];
                  for (var i = 0; i < cards.length; i += cols) {
                    final end = math.min(i + cols, cards.length);
                    final slice = cards.sublist(i, end);
                    rows.add(
                      IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (var j = 0; j < slice.length; j++) ...[
                              if (j > 0) const SizedBox(width: 10),
                              Expanded(
                                child: _StarterTile(
                                  spec: slice[j],
                                  isDark: isDark,
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    onPickPrompt(slice[j].prompt);
                                  },
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                    if (end < cards.length) {
                      rows.add(const SizedBox(height: 10));
                    }
                  }
                  return Column(children: rows);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StarterTile extends StatelessWidget {
  const _StarterTile({
    required this.spec,
    required this.isDark,
    required this.onTap,
  });

  final _StarterCardSpec spec;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final iconColor = isDark
        ? (Color.lerp(spec.color, Colors.white, 0.34) ?? spec.color)
        : spec.color;

    return Material(
      color: spec.color.withValues(alpha: isDark ? 0.14 : 0.065),
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.brCard,
        side: BorderSide(
          color: spec.color.withValues(alpha: isDark ? 0.28 : 0.18),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(spec.icon, color: iconColor, size: 22),
              const SizedBox(height: 10),
              Text(
                spec.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.textTheme.labelLarge?.copyWith(
                  fontWeight: AppTypography.semiBold,
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                spec.subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: context.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  height: 1.25,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FloatingComposerDock extends StatelessWidget {
  const _FloatingComposerDock({
    required this.controller,
    required this.focusNode,
    required this.isFocused,
    required this.isListening,
    required this.isBusy,
    required this.hasText,
    required this.charCount,
    required this.pendingImages,
    required this.localeLabel,
    required this.soundLevelListenable,
    required this.listenSecondsListenable,
    required this.contextMode,
    required this.petCount,
    required this.activePet,
    required this.onTapPetChip,
    required this.onClearText,
    required this.onAttach,
    required this.onRemoveImage,
    required this.onTapImage,
    required this.onCycleLocale,
    required this.onStartVoice,
    required this.onCancelVoice,
    required this.onConfirmVoice,
    required this.onSendVoice,
    required this.onSend,
    required this.onStop,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool isFocused;
  final bool isListening;
  final bool isBusy;
  final bool hasText;
  final int charCount;
  final List<Uint8List> pendingImages;
  final String localeLabel;
  final ValueNotifier<double> soundLevelListenable;
  final ValueNotifier<int> listenSecondsListenable;
  final AiChatContextMode contextMode;
  final int petCount;
  final Pet? activePet;
  final VoidCallback onTapPetChip;
  final VoidCallback onClearText;
  final VoidCallback onAttach;
  final ValueChanged<int> onRemoveImage;
  final ValueChanged<Uint8List> onTapImage;
  final VoidCallback onCycleLocale;
  final VoidCallback onStartVoice;
  final VoidCallback onCancelVoice;
  final VoidCallback onConfirmVoice;
  final VoidCallback onSendVoice;
  final VoidCallback onSend;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canSend = hasText || pendingImages.isNotEmpty;
    final borderColor = isListening
        ? scheme.primary.withValues(alpha: 0.72)
        : (isFocused
              ? scheme.primary.withValues(alpha: 0.55)
              : scheme.outlineVariant.withValues(alpha: isDark ? 0.60 : 0.72));
    final (IconData chipIcon, String chipLabel) = switch (contextMode) {
      AiChatContextMode.general => (Icons.public_rounded, 'General'),
      AiChatContextMode.allPets => (
        Icons.diversity_2_rounded,
        petCount > 0 ? 'All Pets ($petCount)' : 'All Pets',
      ),
      AiChatContextMode.singlePet => (
        Icons.pets_rounded,
        activePet != null ? activePet!.name : 'General',
      ),
    };
    final hintText = pendingImages.isNotEmpty
        ? 'Describe symptoms or duration...'
        : switch (contextMode) {
            AiChatContextMode.general =>
              'Ask anything about pet care, diet, or health...',
            AiChatContextMode.allPets =>
              petCount > 0
                  ? 'Ask across all $petCount pets...'
                  : 'Ask about your pets...',
            AiChatContextMode.singlePet =>
              activePet != null
                  ? 'Ask about ${activePet!.name}...'
                  : 'Ask about symptoms, diet, care...',
          };

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Always-tappable Chat Context Chip tucked above composer
        Padding(
          padding: const EdgeInsets.only(left: 6, bottom: 7),
          child: Row(
            children: [
              Material(
                color: isDark
                    ? scheme.surfaceContainer
                    : scheme.surfaceContainerLow,
                shape: RoundedRectangleBorder(
                  borderRadius: AppRadius.brPill,
                  side: BorderSide(
                    color: scheme.outlineVariant.withValues(alpha: 0.55),
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onTapPetChip,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 5,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(chipIcon, size: 13.5, color: scheme.primary),
                        const SizedBox(width: 5),
                        Text(
                          'Context: $chipLabel',
                          style: context.textTheme.labelSmall?.copyWith(
                            fontWeight: AppTypography.semiBold,
                            color: scheme.onSurface,
                          ),
                        ),
                        const SizedBox(width: 2),
                        Icon(
                          Icons.unfold_more_rounded,
                          size: 14,
                          color: scheme.onSurfaceVariant,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const Spacer(),
              if (charCount >= 3000)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Text(
                    '$charCount / 4000',
                    style: AppTypography.mono(
                      fontSize: 10,
                      color: charCount > 4000
                          ? scheme.error
                          : scheme.onSurfaceVariant,
                    ),
                  ),
                ),
            ],
          ),
        ),

        // Main Two-Tier Floating Pill Surface
        AnimatedContainer(
          duration: AppDurations.short4,
          curve: AppDurations.standard,
          decoration: BoxDecoration(
            color: isDark
                ? scheme.surfaceContainer
                : scheme.surfaceContainerLowest,
            borderRadius: AppRadius.brSection,
            border: Border.all(
              color: borderColor,
              width: isListening ? 1.5 : 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.34 : 0.065),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
          child: AnimatedSize(
            duration: AppDurations.short4,
            curve: AppDurations.standard,
            alignment: Alignment.bottomCenter,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Unclipped Pending Symptom Photo Strip
                if (pendingImages.isNotEmpty && !isListening) ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8, top: 2),
                    child: Row(
                      children: [
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            GestureDetector(
                              onTap: () => onTapImage(pendingImages.first),
                              child: ClipRRect(
                                borderRadius: AppRadius.brLg,
                                child: Image.memory(
                                  pendingImages.first,
                                  width: 58,
                                  height: 58,
                                  fit: BoxFit.cover,
                                ),
                              ),
                            ),
                            Positioned(
                              top: -6,
                              right: -6,
                              child: GestureDetector(
                                onTap: () => onRemoveImage(0),
                                child: Container(
                                  width: 22,
                                  height: 22,
                                  decoration: BoxDecoration(
                                    color: scheme.onSurface,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: scheme.surfaceContainerLowest,
                                      width: 2,
                                    ),
                                  ),
                                  child: Icon(
                                    Icons.close_rounded,
                                    size: 12,
                                    color: scheme.surface,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Photo ready for scan',
                                style: context.textTheme.labelMedium?.copyWith(
                                  fontWeight: AppTypography.semiBold,
                                  color: scheme.onSurface,
                                ),
                              ),
                              Text(
                                '1 photo per scan • Tap to preview',
                                style: context.textTheme.labelSmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                // Live Voice Dock vs Two-Tier Text Composer
                AnimatedSwitcher(
                  duration: AppDurations.short3,
                  switchInCurve: AppDurations.standard,
                  child: isListening
                      ? _VoiceRecordingDock(
                          key: const ValueKey('voice_dock'),
                          controller: controller,
                          soundLevelListenable: soundLevelListenable,
                          listenSecondsListenable: listenSecondsListenable,
                          localeLabel: localeLabel,
                          onCancel: onCancelVoice,
                          onConfirm: onConfirmVoice,
                          onSend: onSendVoice,
                          onCycleLocale: onCycleLocale,
                        )
                      : Column(
                          key: const ValueKey('text_composer'),
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // Tier 1: Spacious borderless multiline field (Enter sends on desktop)
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Focus(
                                    onKeyEvent: (_, event) {
                                      if (event is KeyDownEvent &&
                                          event.logicalKey ==
                                              LogicalKeyboardKey.enter &&
                                          !HardwareKeyboard
                                              .instance
                                              .isShiftPressed &&
                                          MediaQuery.sizeOf(context).width >=
                                              900 &&
                                          canSend &&
                                          !isBusy) {
                                        onSend();
                                        return KeyEventResult.handled;
                                      }
                                      return KeyEventResult.ignored;
                                    },
                                    child: TextField(
                                      controller: controller,
                                      focusNode: focusNode,
                                      minLines: 2,
                                      maxLines: 6,
                                      keyboardType: TextInputType.multiline,
                                      textCapitalization:
                                          TextCapitalization.sentences,
                                      textInputAction: TextInputAction.newline,
                                      style: context.textTheme.bodyMedium
                                          ?.copyWith(
                                            fontSize: 15,
                                            height: 1.45,
                                            color: scheme.onSurface,
                                          ),
                                      decoration: InputDecoration(
                                        hintText: hintText,
                                        hintStyle: TextStyle(
                                          color: scheme.onSurfaceVariant
                                              .withValues(alpha: 0.78),
                                          fontSize: 15,
                                        ),
                                        filled: false,
                                        fillColor: Colors.transparent,
                                        border: InputBorder.none,
                                        enabledBorder: InputBorder.none,
                                        focusedBorder: InputBorder.none,
                                        disabledBorder: InputBorder.none,
                                        errorBorder: InputBorder.none,
                                        focusedErrorBorder: InputBorder.none,
                                        isCollapsed: true,
                                        contentPadding:
                                            const EdgeInsets.fromLTRB(
                                              4,
                                              6,
                                              4,
                                              12,
                                            ),
                                      ),
                                    ),
                                  ),
                                ),
                                if (hasText)
                                  Tooltip(
                                    message: 'Clear text',
                                    child: InkWell(
                                      onTap: onClearText,
                                      borderRadius: AppRadius.brPill,
                                      child: Padding(
                                        padding: const EdgeInsets.all(6),
                                        child: Icon(
                                          Icons.close_rounded,
                                          size: 16,
                                          color: scheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),

                            // Tier 2: Calm Utility + Voice + Send/Stop Bar
                            Row(
                              children: [
                                // + Attach Photo
                                _DockIconButton(
                                  icon: Icons.add_rounded,
                                  tooltip: 'Attach symptom photo',
                                  onTap: onAttach,
                                ),
                                const SizedBox(width: 6),

                                // Compact Dictation Language Pill
                                Material(
                                  color: scheme.surfaceContainerHigh.withValues(
                                    alpha: 0.72,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: AppRadius.brPill,
                                    side: BorderSide(
                                      color: scheme.outlineVariant.withValues(
                                        alpha: 0.45,
                                      ),
                                    ),
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: InkWell(
                                    onTap: onCycleLocale,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 7,
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.translate_rounded,
                                            size: 13,
                                            color: scheme.primary,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            localeLabel,
                                            style: AppTypography.mono(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w700,
                                              color: scheme.onSurface,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),

                                const Spacer(),

                                // Dedicated Voice Trigger
                                _DockIconButton(
                                  icon: Icons.mic_none_rounded,
                                  tooltip: 'Voice input ($localeLabel)',
                                  onTap: onStartVoice,
                                ),
                                const SizedBox(width: 8),

                                // Primary Send / Stop Button
                                AnimatedContainer(
                                  duration: AppDurations.short3,
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: isBusy
                                        ? scheme.error
                                        : (canSend
                                              ? scheme.primary
                                              : scheme.surfaceContainerHighest),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Material(
                                    color: Colors.transparent,
                                    shape: const CircleBorder(),
                                    clipBehavior: Clip.antiAlias,
                                    child: InkWell(
                                      onTap: isBusy
                                          ? onStop
                                          : (canSend ? onSend : null),
                                      child: Icon(
                                        isBusy
                                            ? Icons.stop_rounded
                                            : Icons.arrow_upward_rounded,
                                        size: 20,
                                        color: isBusy
                                            ? scheme.onError
                                            : (canSend
                                                  ? scheme.onPrimary
                                                  : scheme.onSurfaceVariant
                                                        .withValues(
                                                          alpha: 0.45,
                                                        )),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _DockIconButton extends StatelessWidget {
  const _DockIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: scheme.surfaceContainerHigh.withValues(alpha: 0.72),
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 36,
            height: 36,
            child: Icon(icon, size: 20, color: scheme.onSurfaceVariant),
          ),
        ),
      ),
    );
  }
}

/// Elevated live voice recording surface inside the floating composer pill:
/// live transcript preview, smooth 60fps 7-bar waveform driven by
/// `ValueListenable` (zero parent rebuilds), elapsed mono timer, Cancel, Done,
/// and Send.
class _VoiceRecordingDock extends StatefulWidget {
  const _VoiceRecordingDock({
    super.key,
    required this.controller,
    required this.soundLevelListenable,
    required this.listenSecondsListenable,
    required this.localeLabel,
    required this.onCancel,
    required this.onConfirm,
    required this.onSend,
    required this.onCycleLocale,
  });

  final TextEditingController controller;
  final ValueNotifier<double> soundLevelListenable;
  final ValueNotifier<int> listenSecondsListenable;
  final String localeLabel;
  final VoidCallback onCancel;
  final VoidCallback onConfirm;
  final VoidCallback onSend;
  final VoidCallback onCycleLocale;

  @override
  State<_VoiceRecordingDock> createState() => _VoiceRecordingDockState();
}

class _VoiceRecordingDockState extends State<_VoiceRecordingDock>
    with SingleTickerProviderStateMixin {
  late final AnimationController _waveCtrl;

  @override
  void initState() {
    super.initState();
    _waveCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppDurations.prefersReducedMotion(context)) {
      _waveCtrl.stop();
    } else if (!_waveCtrl.isAnimating) {
      _waveCtrl.repeat();
    }
  }

  @override
  void dispose() {
    _waveCtrl.dispose();
    super.dispose();
  }

  String _formatDuration(int totalSeconds) {
    final mins = totalSeconds ~/ 60;
    final secs = totalSeconds % 60;
    return '$mins:${secs.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final reduced = AppDurations.prefersReducedMotion(context);
    const weights = [0.42, 0.76, 1.0, 0.64, 0.92, 0.56, 0.36];

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: widget.controller,
          builder: (context, value, _) {
            final text = value.text.trim();
            return Container(
              constraints: const BoxConstraints(minHeight: 46, maxHeight: 96),
              padding: const EdgeInsets.fromLTRB(6, 4, 6, 8),
              child: SingleChildScrollView(
                reverse: true,
                child: Text(
                  text.isEmpty
                      ? (widget.localeLabel == 'മലയാളം'
                            ? 'കേൾക്കുന്നു… മലയാളത്തിൽ സംസാരിക്കുക'
                            : 'Listening… speak naturally')
                      : text,
                  style: context.textTheme.bodyMedium?.copyWith(
                    fontSize: 15,
                    height: 1.4,
                    color: text.isEmpty
                        ? scheme.onSurfaceVariant
                        : scheme.onSurface,
                    fontStyle: text.isEmpty
                        ? FontStyle.italic
                        : FontStyle.normal,
                  ),
                ),
              ),
            );
          },
        ),
        Row(
          children: [
            Tooltip(
              message: 'Cancel recording',
              child: Material(
                color: scheme.errorContainer.withValues(alpha: 0.7),
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: widget.onCancel,
                  child: SizedBox(
                    width: 36,
                    height: 36,
                    child: Icon(
                      Icons.close_rounded,
                      size: 19,
                      color: scheme.onErrorContainer,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Container(
                height: 36,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: scheme.primaryContainer.withValues(alpha: 0.48),
                  borderRadius: AppRadius.brPill,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    AnimatedBuilder(
                      animation: Listenable.merge([
                        _waveCtrl,
                        widget.soundLevelListenable,
                      ]),
                      builder: (context, _) {
                        final level = reduced
                            ? 0.55
                            : widget.soundLevelListenable.value.clamp(
                                0.18,
                                1.0,
                              );
                        final phase = _waveCtrl.value * math.pi * 2;
                        return Row(
                          mainAxisSize: MainAxisSize.min,
                          children: List.generate(weights.length, (i) {
                            final wave = reduced
                                ? 1.0
                                : (0.62 + 0.38 * math.sin(phase + (i * 0.95)));
                            final h = (5.0 + 18.0 * level * weights[i] * wave)
                                .clamp(5.0, 22.0);
                            return Container(
                              width: 3,
                              height: h,
                              margin: const EdgeInsets.symmetric(
                                horizontal: 1.5,
                              ),
                              decoration: BoxDecoration(
                                color: scheme.primary,
                                borderRadius: AppRadius.brPill,
                              ),
                            );
                          }),
                        );
                      },
                    ),
                    const SizedBox(width: 10),
                    ValueListenableBuilder<int>(
                      valueListenable: widget.listenSecondsListenable,
                      builder: (_, secs, __) => Text(
                        _formatDuration(secs),
                        style: AppTypography.mono(
                          fontSize: 11.5,
                          color: scheme.onPrimaryContainer,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    InkWell(
                      onTap: widget.onCycleLocale,
                      borderRadius: AppRadius.brSm,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 2,
                        ),
                        child: Text(
                          widget.localeLabel == 'മലയാളം'
                              ? 'ML'
                              : widget.localeLabel,
                          style: AppTypography.mono(
                            fontSize: 9.5,
                            color: scheme.primary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            Tooltip(
              message: 'Done speaking',
              child: Material(
                color: scheme.surfaceContainerHigh,
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: widget.onConfirm,
                  child: SizedBox(
                    width: 36,
                    height: 36,
                    child: Icon(
                      Icons.check_rounded,
                      size: 19,
                      color: scheme.onSurface,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            Tooltip(
              message: 'Send voice message',
              child: Material(
                color: scheme.primary,
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: widget.onSend,
                  child: SizedBox(
                    width: 38,
                    height: 38,
                    child: Icon(
                      Icons.arrow_upward_rounded,
                      size: 20,
                      color: scheme.onPrimary,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _UserPill extends StatelessWidget {
  const _UserPill({
    required this.text,
    this.images = const [],
    required this.onTapImage,
  });

  final String text;
  final List<Uint8List> images;
  final ValueChanged<Uint8List> onTapImage;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    return Align(
      alignment: Alignment.centerRight,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: math.min(context.screenWidth * 0.78, 520),
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            color: scheme.primaryContainer,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(20),
              topRight: Radius.circular(20),
              bottomLeft: Radius.circular(20),
              bottomRight: Radius.circular(6),
            ),
            border: Border.all(color: scheme.primary.withValues(alpha: 0.16)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (images.isNotEmpty) ...[
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: images.map((img) {
                    return GestureDetector(
                      onTap: () => onTapImage(img),
                      child: ClipRRect(
                        borderRadius: AppRadius.brLg,
                        child: Image.memory(
                          img,
                          width: 140,
                          height: 110,
                          fit: BoxFit.cover,
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 8),
              ],
              Text(
                text,
                style: context.textTheme.bodyMedium?.copyWith(
                  color: scheme.onPrimaryContainer,
                  fontSize: 14.5,
                  height: 1.45,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AiEditorialTurn extends StatefulWidget {
  const _AiEditorialTurn({
    required this.textListenable,
    required this.text,
    this.modelLabel,
    this.urgencyLevel,
    this.recommendations = const [],
    this.isWaiting = false,
    this.isStreaming = false,
    this.isError = false,
    this.action,
    this.onRetry,
    this.onRegenerate,
    this.onExecuteAction,
  });

  final ValueNotifier<String> textListenable;
  final String text;
  final String? modelLabel;
  final String? urgencyLevel;
  final List<String> recommendations;
  final bool isWaiting;
  final bool isStreaming;
  final bool isError;
  final AppAction? action;
  final VoidCallback? onRetry;
  final VoidCallback? onRegenerate;
  final VoidCallback? onExecuteAction;

  @override
  State<_AiEditorialTurn> createState() => _AiEditorialTurnState();
}

class _AiEditorialTurnState extends State<_AiEditorialTurn> {
  bool _copied = false;
  Timer? _copiedTimer;

  @override
  void dispose() {
    _copiedTimer?.cancel();
    super.dispose();
  }

  void _copy() {
    Clipboard.setData(ClipboardData(text: widget.text));
    HapticFeedback.selectionClick();
    setState(() => _copied = true);
    _copiedTimer?.cancel();
    _copiedTimer = Timer(const Duration(milliseconds: 1800), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (widget.isError) {
      final errAccent = isDark
          ? const Color(0xFFF08A65)
          : const Color(0xFF9E3A1C);
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: errAccent.withValues(alpha: isDark ? 0.14 : 0.08),
          borderRadius: AppRadius.brCard,
          border: Border(
            left: BorderSide(color: errAccent, width: 3.5),
            top: BorderSide(color: errAccent.withValues(alpha: 0.28)),
            right: BorderSide(color: errAccent.withValues(alpha: 0.28)),
            bottom: BorderSide(color: errAccent.withValues(alpha: 0.28)),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.error_outline_rounded, size: 18, color: errAccent),
                const SizedBox(width: 8),
                Text(
                  'Response unavailable',
                  style: context.textTheme.labelLarge?.copyWith(
                    color: errAccent,
                    fontWeight: AppTypography.semiBold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              widget.text,
              style: context.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurface,
                height: 1.45,
              ),
            ),
            if (widget.onRetry != null) ...[
              const SizedBox(height: 10),
              FilledButton.tonalIcon(
                onPressed: widget.onRetry,
                style: FilledButton.styleFrom(
                  backgroundColor: errAccent.withValues(alpha: 0.16),
                  foregroundColor: errAccent,
                  visualDensity: VisualDensity.compact,
                ),
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: const Text('Retry'),
              ),
            ],
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Minimal Inline Identity Row
        Row(
          children: [
            const SculptedMascotAvatar(size: 22),
            const SizedBox(width: 7),
            Text(
              'PetConnect AI',
              style: context.textTheme.labelMedium?.copyWith(
                fontWeight: AppTypography.semiBold,
                color: scheme.onSurface,
              ),
            ),
            if (widget.modelLabel != null &&
                widget.modelLabel!.trim().isNotEmpty) ...[
              const SizedBox(width: 8),
              Text(
                widget.modelLabel!,
                style: AppTypography.mono(
                  fontSize: 10,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),

        // Triage Banner for Vision / Symptom Scans
        if (widget.urgencyLevel != null &&
            widget.urgencyLevel!.trim().isNotEmpty) ...[
          _UrgencyBanner(urgencyLevel: widget.urgencyLevel!),
          const SizedBox(height: 10),
        ],

        // Waiting Skeleton Shimmer OR Live Newline-Preserving Editorial Prose
        ValueListenableBuilder<String>(
          valueListenable: widget.textListenable,
          builder: (context, liveText, _) {
            if (widget.isWaiting && liveText.isEmpty) {
              return const _ThinkingSkeleton();
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _RichMarkdownView(text: liveText),
                if (widget.isStreaming)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: scheme.primary,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            );
          },
        ),

        // Clinical Recommendations inside AiGradientBorderCard
        if (!widget.isStreaming && widget.recommendations.isNotEmpty) ...[
          const SizedBox(height: 12),
          AiGradientBorderCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Recommended Next Steps',
                  style: context.textTheme.labelLarge?.copyWith(
                    color: scheme.primary,
                    fontWeight: AppTypography.semiBold,
                  ),
                ),
                const SizedBox(height: 8),
                ...widget.recommendations.map(
                  (rec) => Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          margin: const EdgeInsets.only(top: 7, right: 8),
                          width: 5,
                          height: 5,
                          decoration: BoxDecoration(
                            color: scheme.primary,
                            shape: BoxShape.circle,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            rec,
                            style: context.textTheme.bodyMedium?.copyWith(
                              color: scheme.onSurface,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],

        // Optional Executable In-App Action
        if (widget.action != null && !widget.isStreaming) ...[
          const SizedBox(height: 10),
          _AiActionCard(
            action: widget.action!,
            onExecute: widget.onExecuteAction,
          ),
        ],

        // Discreet Bottom Actions (Copy -> Check, Regenerate, Share)
        if (!widget.isStreaming && widget.text.isNotEmpty) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              _SubtleActionIcon(
                icon: _copied ? Icons.check_rounded : Icons.copy_rounded,
                tooltip: _copied ? 'Copied' : 'Copy',
                color: _copied ? scheme.primary : scheme.onSurfaceVariant,
                onTap: _copy,
              ),
              if (widget.onRegenerate != null) ...[
                const SizedBox(width: 2),
                _SubtleActionIcon(
                  icon: Icons.refresh_rounded,
                  tooltip: 'Regenerate response',
                  onTap: widget.onRegenerate!,
                ),
              ],
              const SizedBox(width: 2),
              _SubtleActionIcon(
                icon: Icons.share_outlined,
                tooltip: 'Share',
                onTap: () => ExternalActions.shareText(
                  widget.text,
                  subject: 'PetConnect AI Guidance',
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _SubtleActionIcon extends StatelessWidget {
  const _SubtleActionIcon({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.color,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.brMd,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Icon(
            icon,
            size: 16,
            color: color ?? context.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

class _UrgencyBanner extends StatelessWidget {
  const _UrgencyBanner({required this.urgencyLevel});

  final String urgencyLevel;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final level = urgencyLevel.trim().toUpperCase();
    final (
      Color pigment,
      IconData icon,
      String title,
      String subtitle,
    ) = switch (level) {
      'EMERGENCY' => (
        const Color(0xFFC2512D),
        Icons.emergency_rounded,
        'EMERGENCY TRIAGE',
        'Contact a licensed veterinarian or emergency clinic immediately.',
      ),
      'URGENT' => (
        const Color(0xFF9A6F22),
        Icons.warning_amber_rounded,
        'URGENT ATTENTION',
        'Schedule a prompt veterinary checkup within 24 hours.',
      ),
      _ => (
        const Color(0xFF0F4C3A),
        Icons.verified_outlined,
        'ROUTINE GUIDANCE',
        'Monitor comfortably at home and consult your vet if symptoms persist.',
      ),
    };

    final fg = isDark
        ? (Color.lerp(pigment, Colors.white, 0.38) ?? pigment)
        : pigment;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: pigment.withValues(alpha: isDark ? 0.16 : 0.085),
        borderRadius: AppRadius.brLg,
        border: Border(left: BorderSide(color: fg, width: 3.5)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: fg, size: 19),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography.mono(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: fg,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: context.textTheme.bodySmall?.copyWith(
                    color: context.colorScheme.onSurface,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ThinkingSkeleton extends StatefulWidget {
  const _ThinkingSkeleton();

  @override
  State<_ThinkingSkeleton> createState() => _ThinkingSkeletonState();
}

class _ThinkingSkeletonState extends State<_ThinkingSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  bool _reduced = false;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = AppDurations.prefersReducedMotion(context);
    if (_reduced) {
      _ctrl.stop();
    } else if (!_ctrl.isAnimating) {
      _ctrl.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        final alpha = _reduced ? 0.45 : (0.28 + (_ctrl.value * 0.34));
        final barColor = scheme.outlineVariant.withValues(alpha: alpha);
        return Padding(
          padding: const EdgeInsets.only(top: 4, bottom: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _skeletonLine(barColor, 0.92),
              const SizedBox(height: 8),
              _skeletonLine(barColor, 0.78),
              const SizedBox(height: 8),
              _skeletonLine(barColor, 0.52),
            ],
          ),
        );
      },
    );
  }

  Widget _skeletonLine(Color color, double widthFactor) {
    return FractionallySizedBox(
      widthFactor: widthFactor,
      child: Container(
        height: 11,
        decoration: BoxDecoration(color: color, borderRadius: AppRadius.brPill),
      ),
    );
  }
}

class _ConversationHistoryDrawer extends StatelessWidget {
  const _ConversationHistoryDrawer({
    required this.conversationsAsync,
    required this.activeConversationId,
    required this.onNewChat,
    required this.onSelectConversation,
  });

  final AsyncValue<List<AiConversation>> conversationsAsync;
  final String? activeConversationId;
  final VoidCallback onNewChat;
  final ValueChanged<String> onSelectConversation;

  List<(String, List<AiConversation>)> _groupByDate(
    List<AiConversation> items,
  ) {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final yesterdayStart = todayStart.subtract(const Duration(days: 1));
    final weekStart = todayStart.subtract(const Duration(days: 7));

    final today = <AiConversation>[];
    final yesterday = <AiConversation>[];
    final week = <AiConversation>[];
    final earlier = <AiConversation>[];

    for (final c in items) {
      final dt = c.createdAt.toLocal();
      if (!dt.isBefore(todayStart)) {
        today.add(c);
      } else if (!dt.isBefore(yesterdayStart)) {
        yesterday.add(c);
      } else if (!dt.isBefore(weekStart)) {
        week.add(c);
      } else {
        earlier.add(c);
      }
    }

    return [
      if (today.isNotEmpty) ('Today', today),
      if (yesterday.isNotEmpty) ('Yesterday', yesterday),
      if (week.isNotEmpty) ('Previous 7 Days', week),
      if (earlier.isNotEmpty) ('Earlier', earlier),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    return Drawer(
      backgroundColor: scheme.surface,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 10, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Conversations',
                      style: context.textTheme.titleLarge?.copyWith(
                        fontWeight: AppTypography.semiBold,
                      ),
                    ),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: onNewChat,
                    style: FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: const Icon(Icons.add_rounded, size: 17),
                    label: const Text('New'),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: conversationsAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, __) => Center(
                  child: Text(
                    'Could not load conversation history.',
                    style: context.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                data: (conversations) {
                  if (conversations.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          'No saved chats yet. Start a conversation with PetConnect AI!',
                          textAlign: TextAlign.center,
                          style: context.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    );
                  }
                  final groups = _groupByDate(conversations);
                  return ListView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    children: [
                      for (final (label, items) in groups) ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(10, 12, 10, 6),
                          child: Text(
                            label.toUpperCase(),
                            style: AppTypography.mono(
                              fontSize: 10,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                        ...items.map((c) {
                          final selected = c.id == activeConversationId;
                          return ListTile(
                            dense: true,
                            selected: selected,
                            selectedTileColor: scheme.primaryContainer
                                .withValues(alpha: 0.55),
                            shape: const RoundedRectangleBorder(
                              borderRadius: AppRadius.brLg,
                            ),
                            leading: Icon(
                              Icons.chat_bubble_outline_rounded,
                              size: 17,
                              color: selected
                                  ? scheme.primary
                                  : scheme.onSurfaceVariant,
                            ),
                            title: Text(
                              c.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: selected
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                                color: scheme.onSurface,
                              ),
                            ),
                            onTap: () => onSelectConversation(c.id),
                          );
                        }),
                      ],
                    ],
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

class _AiActionCard extends StatelessWidget {
  const _AiActionCard({required this.action, this.onExecute});

  final AppAction action;
  final VoidCallback? onExecute;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final rawAccent = action.type.accentColor;
    final accent = isDark
        ? (Color.lerp(rawAccent, Colors.white, 0.42) ?? rawAccent)
        : rawAccent;
    final okColor = isDark ? const Color(0xFF5CC4A0) : const Color(0xFF0F4C3A);
    final failColor = isDark
        ? const Color(0xFFF08A65)
        : const Color(0xFF9E3A1C);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: isDark ? 0.12 : 0.08),
        borderRadius: AppRadius.brCard,
        border: Border.all(color: accent.withValues(alpha: 0.34)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(action.type.icon, color: accent, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      action.type.displayName,
                      style: context.textTheme.labelLarge?.copyWith(
                        fontWeight: AppTypography.semiBold,
                        color: scheme.onSurface,
                      ),
                    ),
                    Text(
                      action.summary,
                      style: context.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (action.status == ActionExecutionStatus.pending)
                FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    backgroundColor: accent.withValues(alpha: 0.18),
                    foregroundColor: accent,
                    visualDensity: VisualDensity.compact,
                  ),
                  icon: const Icon(Icons.play_arrow_rounded, size: 16),
                  label: const Text('Execute Action'),
                  onPressed: onExecute,
                )
              else if (action.status == ActionExecutionStatus.executing) ...[
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 8),
                const Text('Executing...', style: TextStyle(fontSize: 12)),
              ] else if (action.status == ActionExecutionStatus.completed) ...[
                Icon(Icons.check_circle_rounded, color: okColor, size: 16),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    action.statusMessage ?? 'Action completed',
                    style: TextStyle(
                      color: okColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ] else if (action.status == ActionExecutionStatus.failed) ...[
                Icon(Icons.error_outline_rounded, color: failColor, size: 16),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    action.statusMessage ?? 'Execution failed',
                    style: TextStyle(color: failColor, fontSize: 12),
                  ),
                ),
                TextButton(
                  onPressed: onExecute,
                  child: const Text('Retry', style: TextStyle(fontSize: 12)),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// Upgraded zero-dependency Clinical Herbarium Markdown renderer:
/// - Headings (`#`..`######`) and standalone `**Heading**` lines
/// - Proper numbered list items (`1. **Dose:** give twice daily` stays a list!)
/// - Bullet lists (`-`, `*`, `•`), blockquotes (`> ...`), Markdown tables
/// - Clickable links (`[label](url)`), inline code, bold, italic
/// - Obsidian Pine code blocks with horizontal scroll & copy checkmark
class _RichMarkdownView extends StatelessWidget {
  const _RichMarkdownView({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final lines = text.split('\n');
    final widgets = <Widget>[];

    var inCodeBlock = false;
    final codeBuffer = StringBuffer();
    var codeLanguage = '';
    var i = 0;

    while (i < lines.length) {
      final line = lines[i];

      if (line.trim().startsWith('```')) {
        if (inCodeBlock) {
          widgets.add(
            _MarkdownCodeBlock(
              code: codeBuffer.toString().trimRight(),
              language: codeLanguage,
            ),
          );
          codeBuffer.clear();
          inCodeBlock = false;
          codeLanguage = '';
        } else {
          inCodeBlock = true;
          codeLanguage = line.trim().length > 3
              ? line.trim().substring(3).trim()
              : '';
        }
        i++;
        continue;
      }

      if (inCodeBlock) {
        codeBuffer.writeln(line);
        i++;
        continue;
      }

      final trimmed = line.trim();
      if (trimmed.isEmpty) {
        widgets.add(const SizedBox(height: 6));
        i++;
        continue;
      }

      // Horizontal rule (`---`, `***`, `___`)
      if (RegExp(r'^(\-{3,}|\*{3,}|_{3,})$').hasMatch(trimmed)) {
        widgets.add(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Divider(
              height: 1,
              thickness: 1,
              color: scheme.outlineVariant.withValues(alpha: 0.65),
            ),
          ),
        );
        i++;
        continue;
      }

      // Markdown table detection (`| a | b |` followed by `| --- | --- |`)
      if (trimmed.contains('|') &&
          i + 1 < lines.length &&
          RegExp(r'^\|?[\s:\-\|]+\|?$').hasMatch(lines[i + 1].trim()) &&
          lines[i + 1].contains('-') &&
          lines[i + 1].contains('|')) {
        final tableRows = <List<String>>[];
        tableRows.add(_parseTableRow(trimmed));
        i += 2; // Skip separator row
        while (i < lines.length && lines[i].trim().contains('|')) {
          final rowLine = lines[i].trim();
          if (rowLine.isEmpty) break;
          tableRows.add(_parseTableRow(rowLine));
          i++;
        }
        widgets.add(_buildMarkdownTable(context, tableRows));
        continue;
      }

      // Headings (#..######)
      if (RegExp(r'^#{1,6}\s+').hasMatch(trimmed)) {
        final level =
            RegExp(r'^(#+)').firstMatch(trimmed)?.group(1)?.length ?? 1;
        final title = trimmed.replaceFirst(RegExp(r'^#+\s*'), '');
        widgets.add(_buildHeader(context, title, isMajor: level <= 2));
        i++;
        continue;
      }

      // Multi-line grouped blockquote (`> ...` or `>...`)
      if (trimmed.startsWith('>')) {
        final quoteLines = <String>[];
        while (i < lines.length && lines[i].trim().startsWith('>')) {
          final q = lines[i].trim().substring(1).trim();
          if (q.isNotEmpty) quoteLines.add(q);
          i++;
        }
        if (quoteLines.isNotEmpty) {
          widgets.add(
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 9),
              padding: const EdgeInsets.fromLTRB(12, 8, 10, 8),
              decoration: BoxDecoration(
                border: Border(
                  left: BorderSide(color: scheme.primary, width: 3),
                ),
                color: scheme.primaryContainer.withValues(alpha: 0.22),
                borderRadius: const BorderRadius.horizontal(
                  right: Radius.circular(8),
                ),
              ),
              child: _FormattedInlineText(
                rawText: quoteLines.join('\n'),
                italicDefault: true,
              ),
            ),
          );
        }
        continue;
      }

      // Standalone bold line (`**Key Takeaway**` or `**Next Steps:**` or `**Heading**:`)
      final boldHeading = RegExp(r'^\*\*([^*]+)\*\*:?\s*$').firstMatch(trimmed);
      if (boldHeading != null && trimmed.length < 90) {
        widgets.add(
          _buildHeader(context, boldHeading.group(1)!, isMajor: true),
        );
        i++;
        continue;
      }

      // Numbered list item (`1. **Dose:** give twice daily` stays a list!)
      final numMatch = RegExp(r'^(\d+)[\.\)]\s+(.*)$').firstMatch(trimmed);
      if (numMatch != null) {
        final indent = line.length - line.trimLeft().length;
        final numPrefix = '${numMatch.group(1)}.';
        final itemText = numMatch.group(2) ?? '';
        widgets.add(
          Padding(
            padding: EdgeInsets.only(
              left: 2.0 + (indent >= 2 ? 16.0 : 0.0),
              bottom: 7,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 24,
                  child: Text(
                    numPrefix,
                    style: AppTypography.mono(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: scheme.primary,
                      height: 1.55,
                    ),
                  ),
                ),
                Expanded(child: _FormattedInlineText(rawText: itemText)),
              ],
            ),
          ),
        );
        i++;
        continue;
      }

      // Bullet list item (`- `, `* `, `• `) with nested indentation support
      if (trimmed.startsWith('• ') ||
          trimmed.startsWith('* ') ||
          trimmed.startsWith('- ')) {
        final indent = line.length - line.trimLeft().length;
        final isNested = indent >= 2;
        final itemText = trimmed.substring(2);
        widgets.add(
          Padding(
            padding: EdgeInsets.only(left: isNested ? 22 : 4, bottom: 7),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  margin: const EdgeInsets.only(top: 9, right: 10),
                  width: isNested ? 4.5 : 5,
                  height: isNested ? 4.5 : 5,
                  decoration: BoxDecoration(
                    color: isNested ? Colors.transparent : scheme.primary,
                    border: isNested
                        ? Border.all(color: scheme.primary, width: 1.2)
                        : null,
                    shape: BoxShape.circle,
                  ),
                ),
                Expanded(child: _FormattedInlineText(rawText: itemText)),
              ],
            ),
          ),
        );
        i++;
        continue;
      }

      // Paragraph
      widgets.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 7),
          child: _FormattedInlineText(rawText: trimmed),
        ),
      );
      i++;
    }

    if (inCodeBlock && codeBuffer.isNotEmpty) {
      widgets.add(
        _MarkdownCodeBlock(
          code: codeBuffer.toString().trimRight(),
          language: codeLanguage,
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: widgets,
    );
  }

  List<String> _parseTableRow(String line) {
    final cleaned = line.trim().replaceAll(RegExp(r'^\||\|$'), '');
    return cleaned.split('|').map((c) => c.trim()).toList();
  }

  Widget _buildMarkdownTable(BuildContext context, List<List<String>> rows) {
    final scheme = context.colorScheme;
    final colCount = rows.fold<int>(0, (m, r) => math.max(m, r.length));
    if (colCount == 0) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        borderRadius: AppRadius.brLg,
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.65),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Table(
          defaultColumnWidth: const IntrinsicColumnWidth(),
          border: TableBorder.symmetric(
            inside: BorderSide(
              color: scheme.outlineVariant.withValues(alpha: 0.45),
            ),
          ),
          children: List.generate(rows.length, (rIdx) {
            final isHeader = rIdx == 0;
            final row = rows[rIdx];
            return TableRow(
              decoration: BoxDecoration(
                color: isHeader
                    ? scheme.surfaceContainerHigh.withValues(alpha: 0.85)
                    : (rIdx.isEven
                          ? scheme.surfaceContainerLowest
                          : Colors.transparent),
              ),
              children: List.generate(colCount, (cIdx) {
                final cell = cIdx < row.length ? row[cIdx] : '';
                return Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: _FormattedInlineText(
                    rawText: cell,
                    fontSize: 13,
                    boldDefault: isHeader,
                  ),
                );
              }),
            );
          }),
        ),
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    String title, {
    required bool isMajor,
  }) {
    final scheme = context.colorScheme;
    return Padding(
      padding: EdgeInsets.only(top: isMajor ? 10 : 7, bottom: 5),
      child: Text(
        title.replaceAll('**', '').trim(),
        style: TextStyle(
          fontSize: isMajor ? 16 : 15,
          fontWeight: FontWeight.w700,
          color: isMajor ? scheme.primary : scheme.onSurface,
          letterSpacing: -0.15,
          height: 1.32,
        ),
      ),
    );
  }
}

class _MarkdownCodeBlock extends StatefulWidget {
  const _MarkdownCodeBlock({required this.code, required this.language});

  final String code;
  final String language;

  @override
  State<_MarkdownCodeBlock> createState() => _MarkdownCodeBlockState();
}

class _MarkdownCodeBlockState extends State<_MarkdownCodeBlock> {
  bool _copied = false;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _copy() {
    Clipboard.setData(ClipboardData(text: widget.code));
    HapticFeedback.selectionClick();
    setState(() => _copied = true);
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 1600), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    // Obsidian Pine editorial code surface
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 8),
      decoration: const BoxDecoration(
        color: Color(0xFF111E19),
        borderRadius: AppRadius.brLg,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            color: const Color(0xFF0B1411),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  widget.language.isNotEmpty
                      ? widget.language.toUpperCase()
                      : 'CODE',
                  style: AppTypography.mono(
                    fontSize: 10.5,
                    color: const Color(0xFF9AB4A8),
                  ),
                ),
                InkWell(
                  onTap: _copy,
                  borderRadius: AppRadius.brSm,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _copied ? Icons.check_rounded : Icons.copy_rounded,
                        size: 13,
                        color: _copied
                            ? const Color(0xFF5CC4A0)
                            : const Color(0xFF9AB4A8),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _copied ? 'Copied' : 'Copy',
                        style: AppTypography.mono(
                          fontSize: 10.5,
                          color: _copied
                              ? const Color(0xFF5CC4A0)
                              : const Color(0xFF9AB4A8),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.all(12),
            child: SelectableText(
              widget.code,
              style: AppTypography.mono(
                fontSize: 12.5,
                fontWeight: FontWeight.w400,
                letterSpacing: 0.0,
                color: const Color(0xFFE7F0EC),
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FormattedInlineText extends StatefulWidget {
  const _FormattedInlineText({
    required this.rawText,
    this.italicDefault = false,
    this.boldDefault = false,
    this.fontSize = 15,
  });

  final String rawText;
  final bool italicDefault;
  final bool boldDefault;
  final double fontSize;

  @override
  State<_FormattedInlineText> createState() => _FormattedInlineTextState();
}

class _FormattedInlineTextState extends State<_FormattedInlineText> {
  final Map<String, TapGestureRecognizer> _recognizers = {};

  TapGestureRecognizer _recognizerFor(String url) {
    return _recognizers.putIfAbsent(
      url,
      () => TapGestureRecognizer()
        ..onTap = () {
          ExternalActions.openUrl(url);
        },
    );
  }

  void _disposeRecognizers() {
    for (final r in _recognizers.values) {
      r.dispose();
    }
    _recognizers.clear();
  }

  @override
  void didUpdateWidget(covariant _FormattedInlineText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.rawText != widget.rawText) {
      _disposeRecognizers();
    }
  }

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final baseStyle = TextStyle(
      color: scheme.onSurface,
      fontSize: widget.fontSize,
      height: 1.56,
      fontWeight: widget.boldDefault ? FontWeight.w700 : FontWeight.w400,
      fontStyle: widget.italicDefault ? FontStyle.italic : FontStyle.normal,
    );

    final spans = <InlineSpan>[];
    // Supports markdown links, bare URLs, inline code, ***bold-italic***,
    // **bold**, __bold__, ~~strike~~, and word-bounded *italic* (math safe!).
    final pattern = RegExp(
      r'(\\.)|(\[[^\]]+\]\(https?://[^\s\)]+\))|(https?://[^\s\)\],]+)|(`[^`]+`)|(\*\*\*[^*\n]+\*\*\*)|(\*\*[^*\n]+\*\*)|(__[^_\n]+__)|(~~[^~\n]+~~)|((?<!\w|\*)\*(?!\s)[^*\n]+?(?<!\s)\*(?!\w|\*))',
    );
    var lastIndex = 0;

    for (final match in pattern.allMatches(widget.rawText)) {
      if (match.start > lastIndex) {
        spans.add(
          TextSpan(
            text: widget.rawText.substring(lastIndex, match.start),
            style: baseStyle,
          ),
        );
      }

      final token = match.group(0)!;
      if (match.group(1) != null) {
        spans.add(TextSpan(text: token.substring(1), style: baseStyle));
      } else if (match.group(2) != null) {
        final linkMatch = RegExp(
          r'^\[([^\]]+)\]\((https?://[^\s\)]+)\)$',
        ).firstMatch(token);
        if (linkMatch != null) {
          final label = linkMatch.group(1)!;
          final url = linkMatch.group(2)!;
          spans.add(
            TextSpan(
              text: label,
              recognizer: _recognizerFor(url),
              style: baseStyle.copyWith(
                color: scheme.primary,
                decoration: TextDecoration.underline,
                fontWeight: FontWeight.w600,
              ),
            ),
          );
        } else {
          spans.add(TextSpan(text: token, style: baseStyle));
        }
      } else if (match.group(3) != null) {
        spans.add(
          TextSpan(
            text: token,
            recognizer: _recognizerFor(token),
            style: baseStyle.copyWith(
              color: scheme.primary,
              decoration: TextDecoration.underline,
            ),
          ),
        );
      } else if (match.group(4) != null) {
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              margin: const EdgeInsets.symmetric(horizontal: 1),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHigh,
                borderRadius: AppRadius.brSm,
              ),
              child: Text(
                token.substring(1, token.length - 1),
                style: AppTypography.mono(
                  fontSize: math.max(11, widget.fontSize - 2.5),
                  color: scheme.primary,
                ),
              ),
            ),
          ),
        );
      } else if (match.group(5) != null) {
        spans.add(
          TextSpan(
            text: token.substring(3, token.length - 3),
            style: baseStyle.copyWith(
              fontWeight: FontWeight.w700,
              fontStyle: FontStyle.italic,
            ),
          ),
        );
      } else if (match.group(6) != null || match.group(7) != null) {
        spans.add(
          TextSpan(
            text: token.substring(2, token.length - 2),
            style: baseStyle.copyWith(fontWeight: FontWeight.w700),
          ),
        );
      } else if (match.group(8) != null) {
        spans.add(
          TextSpan(
            text: token.substring(2, token.length - 2),
            style: baseStyle.copyWith(
              decoration: TextDecoration.lineThrough,
              color: scheme.onSurfaceVariant,
            ),
          ),
        );
      } else if (match.group(9) != null) {
        spans.add(
          TextSpan(
            text: token.substring(1, token.length - 1),
            style: baseStyle.copyWith(fontStyle: FontStyle.italic),
          ),
        );
      }
      lastIndex = match.end;
    }

    if (lastIndex < widget.rawText.length) {
      spans.add(
        TextSpan(text: widget.rawText.substring(lastIndex), style: baseStyle),
      );
    }

    return SelectableText.rich(TextSpan(children: spans), style: baseStyle);
  }
}
