import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_sound/flutter_sound.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import '../../../../app/theme/app_colors.dart';
import '../../../../core/helpers/artisan_image_helper.dart';
import '../../../../core/helpers/responsive.dart';
import '../../../../core/localization/language_provider.dart';
import '../../../../core/models/models.dart';
import '../../../../core/services/artisan_profile_service.dart';
import '../../../../core/services/auth_service.dart';
import '../../../../core/services/data_service.dart';
import '../../../../core/widgets/catalogue_export_modal.dart';
import '../../../../core/widgets/dual_language_selector_sheet.dart';
import '../../../../core/widgets/skeleton.dart';
import 'edit_profile_screen.dart';

class ArtisanProfileNewScreen extends StatefulWidget {
  const ArtisanProfileNewScreen({super.key});

  @override
  State<ArtisanProfileNewScreen> createState() => _ArtisanProfileNewScreenState();
}

class _ArtisanProfileNewScreenState extends State<ArtisanProfileNewScreen>
    with SingleTickerProviderStateMixin {
  final ArtisanProfileService _profileService = ArtisanProfileService();

  ArtisanProfile? _profile;
  bool _isLoading = true;
  bool _isSavingStory = false;
  bool _isUploadingPhoto = false;
  bool _isPolishingStory = false;

  final TextEditingController _storyCtrl = TextEditingController();

  final FlutterSoundRecorder _soundRecorder = FlutterSoundRecorder();
  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _recorderReady = false;
  bool _speechReady = false;
  bool _isRecording = false;
  bool _isTranscribing = false;
  int _recordingSeconds = 0;
  Timer? _recordingTimer;
  String? _recordedAudioPath;

  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.25).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    // Instant initial load: Use in-memory / cached profile immediately (0ms)
    final initial = _profileService.cachedProfile;
    if (initial != null) {
      _profile = initial;
      _storyCtrl.text = initial.craftStory;
      _isLoading = false;
    }

    // Lazy init audio in background without blocking profile UI
    Future.microtask(() => _initAudio());
    _loadProfile();
  }

  Future<void> _initAudio() async {
    try {
      await _soundRecorder.openRecorder().timeout(const Duration(seconds: 2));
      _recorderReady = true;
    } catch (e) {
      debugPrint('Recorder open error: ');
    }
    try {
      _speechReady = await _speech.initialize(
        onError: (e) => debugPrint('STT error: '),
        onStatus: (status) {
          if ((status == 'done' || status == 'notListening') && _isRecording && mounted) {
            _stopRecording();
          }
        },
      ).timeout(const Duration(seconds: 2));
    } catch (e) {
      debugPrint('Speech init error: ');
    }
  }

  Future<void> _loadProfile() async {
    final p = await _profileService.getProfile();
    if (mounted) {
      setState(() {
        if (p != null) {
          _profile = p;
          if (_storyCtrl.text.isEmpty && p.craftStory.isNotEmpty) {
            _storyCtrl.text = p.craftStory;
          }
        }
        _isLoading = false;
      });
    }
  }

  @override
  void dispose() {
    _recordingTimer?.cancel();
    _pulseController.dispose();
    _storyCtrl.dispose();
    if (_recorderReady) _soundRecorder.closeRecorder();
    try {
      _speech.stop();
      _speech.cancel();
    } catch (_) {}
    super.dispose();
  }

  // ─── AVATAR PICKER & DB UPLOAD ─────────────────────────────────────────────

  Future<void> _pickAndUploadPhoto() async {
    final lang = LanguageProvider.of(context);
    final picker = ImagePicker();
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Text(
                lang.t('changeProfilePhoto'),
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: AppColors.brown),
              ),
              const SizedBox(height: 16),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.terracotta.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.camera_alt_rounded, color: AppColors.terracotta),
                ),
                title: Text(lang.t('takePhotoCamera'), style: const TextStyle(fontWeight: FontWeight.w600)),
                onTap: () => Navigator.pop(ctx, ImageSource.camera),
              ),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.terracotta.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.photo_library_rounded, color: AppColors.terracotta),
                ),
                title: Text(lang.t('chooseFromGallery'), style: const TextStyle(fontWeight: FontWeight.w600)),
                onTap: () => Navigator.pop(ctx, ImageSource.gallery),
              ),
            ],
          ),
        ),
      ),
    );

    if (source == null) return;
    final picked = await picker.pickImage(source: source, imageQuality: 85, maxWidth: 800);
    if (picked == null) return;

    setState(() => _isUploadingPhoto = true);
    final uploadedUrl = await _profileService.uploadAvatar(File(picked.path));

    if (mounted) {
      setState(() {
        _isUploadingPhoto = false;
        if (uploadedUrl != null && _profile != null) {
          _profile = _profile!.copyWith(avatarUrl: uploadedUrl);
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(lang.t('profilePhotoUpdated')),
          backgroundColor: AppColors.oliveGreen,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  // ─── VOICE RECORDING & TRANSCRIPTION ───────────────────────────────────────

  Future<void> _startRecording() async {
    try {
      final dir = await getTemporaryDirectory();
      _recordedAudioPath = '${dir.path}/artisan_story_${DateTime.now().millisecondsSinceEpoch}.wav';
      setState(() {
        _isRecording = true;
        _recordingSeconds = 0;
      });
      _pulseController.repeat(reverse: true);
      _recordingTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() => _recordingSeconds++);
      });
      await _soundRecorder.startRecorder(
        toFile: _recordedAudioPath,
        codec: Codec.pcm16WAV,
        numChannels: 1,
        sampleRate: 16000,
      );
      if (_speechReady) {
        try {
          await _speech.listen(
            onResult: (result) {
              if (mounted && result.recognizedWords.isNotEmpty) {
                final current = _storyCtrl.text.trim();
                if (current.isEmpty) _storyCtrl.text = result.recognizedWords;
              }
            },
            listenOptions: stt.SpeechListenOptions(
              listenMode: stt.ListenMode.dictation,
              partialResults: true,
            ),
          );
        } catch (_) {}
      }
    } catch (e) {
      debugPrint('Start recording error: $e');
      setState(() => _isRecording = false);
    }
  }

  Future<void> _stopRecording() async {
    _recordingTimer?.cancel();
    _pulseController.stop();
    _pulseController.reset();
    setState(() {
      _isRecording = false;
      _isTranscribing = true;
    });
    try {
      if (_speech.isListening) await _speech.stop();
    } catch (_) {}
    String? audioPath;
    try {
      audioPath = await _soundRecorder.stopRecorder();
    } catch (e) {
      debugPrint('Stop recorder error: $e');
    }
    final pathToUse = audioPath ?? _recordedAudioPath;
    if (pathToUse != null) {
      final text = await _profileService.transcribeAudio(pathToUse, language: 'hi');
      if (mounted && text != null && text.trim().isNotEmpty) {
        final existing = _storyCtrl.text.trim();
        setState(() {
          _storyCtrl.text = existing.isNotEmpty ? '$existing\n\n$text' : text;
        });
      }
    }
    if (mounted) setState(() => _isTranscribing = false);
  }

  // ─── AI STORY POLISH ────────────────────────────────────────────────────────

  Future<void> _enhanceStoryWithAI() async {
    final lang = LanguageProvider.of(context);
    final raw = _storyCtrl.text.trim();
    if (raw.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(lang.t('recordStoryFirst')),
          backgroundColor: AppColors.terracotta,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    setState(() => _isPolishingStory = true);
    final enhanced = await _profileService.enhanceStoryWithAI(
      rawStory: raw,
      artisanName: _profile?.name ?? 'Artisan',
      craft: _profile?.craftSpecialization ?? 'Handmade Art',
    );
    if (mounted) {
      setState(() => _isPolishingStory = false);
      if (enhanced != null && enhanced.isNotEmpty) {
        setState(() => _storyCtrl.text = enhanced);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Story polished with AI! Review and save to database.'),
            backgroundColor: AppColors.oliveGreen,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  // ─── SAVE STORY TO DB ──────────────────────────────────────────────────────

  Future<void> _saveStory() async {
    final story = _storyCtrl.text.trim();
    setState(() => _isSavingStory = true);
    final success = await _profileService.saveStory(story);
    if (mounted) {
      setState(() {
        _isSavingStory = false;
        if (_profile != null) _profile = _profile!.copyWith(craftStory: story);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(success ? 'Story saved directly to database!' : 'Failed to save story.'),
          backgroundColor: success ? AppColors.oliveGreen : AppColors.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  // ─── BUILD ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    if (_isLoading && _profile == null) {
      return const Scaffold(
        backgroundColor: AppColors.background,
        body: Center(child: CircularProgressIndicator(color: AppColors.terracotta)),
      );
    }

    final profile = _profile;
    final lang = LanguageProvider.of(context);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios, color: AppColors.brown),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text(
          lang.t('navProfile'),
          style: TextStyle(
            color: AppColors.brown,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: lang.t('editProfile'),
            icon: Icon(Icons.edit_rounded, color: AppColors.terracotta, size: 21),
            onPressed: () async {
              final result = await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const EditProfileScreen()),
              );
              if (result == true || mounted) _loadProfile();
            },
          ),
        ],
      ),
      body: _isLoading
          ? _buildProfileSkeleton()
          : RefreshIndicator(
              color: AppColors.terracotta,
              onRefresh: _loadProfile,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(0, 0, 0, 120),
                children: [
                  _buildHeroSection(profile),
                  const SizedBox(height: 24),
                  _buildIdentity(profile),
                  const SizedBox(height: 20),
                  _buildStats(profile),
                  const SizedBox(height: 24),
                  _buildStorySection(profile),
                  const SizedBox(height: 20),
                  _buildAboutSection(profile),
                  const SizedBox(height: 20),
                  _buildSpecialization(profile),
                  const SizedBox(height: 20),
                  _buildActionButtons(),
                ],
              ),
            ),
    );
  }

  // ─── SKELETON LOADING ──────────────────────────────────────────────────────

  Widget _buildProfileSkeleton() {
    return Shimmer(
      child: ListView(
        padding: const EdgeInsets.only(bottom: 120),
        children: [
          Padding(
            padding: EdgeInsets.symmetric(horizontal: context.hPadding),
            child: const Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.bottomCenter,
              children: [
                SkeletonBox(width: double.infinity, height: 220, radius: 20),
                Positioned(bottom: -44, child: SkeletonCircle(size: 114)),
              ],
            ),
          ),
          const SizedBox(height: 56),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: context.hPadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Center(child: SkeletonBox(width: 180, height: 26, radius: 6)),
                const SizedBox(height: 10),
                const Center(child: SkeletonBox(width: 150, height: 30, radius: 15)),
                const SizedBox(height: 16),
                SkeletonCard(
                  margin: EdgeInsets.zero,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Row(
                    children: [
                      _skeletonStat(),
                      Container(width: 1, height: 32, color: AppColors.brown.withValues(alpha: 0.08)),
                      _skeletonStat(),
                      Container(width: 1, height: 32, color: AppColors.brown.withValues(alpha: 0.08)),
                      _skeletonStat(),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                const SkeletonCard(
                  margin: EdgeInsets.zero,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SkeletonBox(width: 150, height: 18, radius: 6),
                      SizedBox(height: 12),
                      SkeletonBox(width: double.infinity, height: 12, radius: 4),
                      SizedBox(height: 8),
                      SkeletonBox(width: 240, height: 12, radius: 4),
                      SizedBox(height: 16),
                      SkeletonBox(width: double.infinity, height: 52, radius: 16),
                      SizedBox(height: 16),
                      SkeletonBox(width: double.infinity, height: 110, radius: 14),
                      SizedBox(height: 14),
                      SkeletonBox(width: double.infinity, height: 44, radius: 12),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                const SkeletonCard(
                  margin: EdgeInsets.zero,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SkeletonBox(width: 110, height: 18, radius: 6),
                      SizedBox(height: 12),
                      SkeletonBox(width: double.infinity, height: 12, radius: 4),
                      SizedBox(height: 8),
                      SkeletonBox(width: double.infinity, height: 12, radius: 4),
                      SizedBox(height: 8),
                      SkeletonBox(width: 180, height: 12, radius: 4),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                const SkeletonBox(width: double.infinity, height: 48, radius: 12),
                const SizedBox(height: 12),
                const SkeletonBox(width: double.infinity, height: 44, radius: 12),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _skeletonStat() {
    return const Expanded(
      child: Column(
        children: [
          SkeletonBox(width: 44, height: 18, radius: 4),
          SizedBox(height: 6),
          SkeletonBox(width: 56, height: 11, radius: 4),
        ],
      ),
    );
  }

  // ─── HERO SECTION ──────────────────────────────────────────────────────────

  Widget _buildHeroSection(ArtisanProfile? profile) {
    final avatarUrl = profile?.avatarUrl ?? '';
    final hasPhoto = avatarUrl.isNotEmpty;
    final name = profile?.name.isNotEmpty == true ? profile!.name : 'Artisan';

    final fallbackAsset = ArtisanImageHelper.getAssetForArtisan(
      name: profile?.name,
      craftType: profile?.craftSpecialization,
      artisanId: profile?.id,
    );
    final useNetwork = hasPhoto && avatarUrl.startsWith('http');

    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.bottomCenter,
      children: [
        // Large hero image
        Container(
          width: double.infinity,
          height: 220,
          margin: EdgeInsets.symmetric(horizontal: context.hPadding),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: AppColors.brown.withValues(alpha: 0.1),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: useNetwork
                ? Image.network(
                    avatarUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => _buildFallbackHero(fallbackAsset, name),
                  )
                : Image.asset(
                    fallbackAsset,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => _buildPlaceholderHero(name),
                  ),
          ),
        ),

        // Gradient overlay at bottom
        Positioned(
          bottom: 0,
          left: context.hPadding,
          right: context.hPadding,
          height: 80,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(20)),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.transparent,
                  Colors.black.withValues(alpha: 0.4),
                ],
              ),
            ),
          ),
        ),

        // Profile photo overlapping hero
        Positioned(
          bottom: -44,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.bottomRight,
            children: [
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.background,
                  border: Border.all(color: AppColors.terracotta, width: 3),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.terracotta.withValues(alpha: 0.18),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: CircleAvatar(
                  radius: 52,
                  backgroundColor: AppColors.frenchPorcelain,
                  backgroundImage: hasPhoto
                      ? (avatarUrl.startsWith('http')
                          ? NetworkImage(avatarUrl)
                          : FileImage(File(avatarUrl)) as ImageProvider)
                      : null,
                  child: _isUploadingPhoto
                      ? const SizedBox(
                          width: 28,
                          height: 28,
                          child: CircularProgressIndicator(
                            color: AppColors.terracotta,
                            strokeWidth: 2.5,
                          ),
                        )
                      : (!hasPhoto
                          ? Text(
                              name.isNotEmpty ? name[0].toUpperCase() : 'A',
                              style: const TextStyle(
                                fontSize: 40,
                                fontWeight: FontWeight.bold,
                                color: AppColors.terracotta,
                              ),
                            )
                          : null),
                ),
              ),
              Positioned(
                bottom: 2,
                right: 2,
                child: GestureDetector(
                  onTap: _isUploadingPhoto ? null : _pickAndUploadPhoto,
                  child: Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: AppColors.terracotta,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.background, width: 2.5),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.2),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: const Icon(Icons.camera_alt_rounded, size: 14, color: Colors.white),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFallbackHero(String asset, String name) {
    return Image.asset(
      asset,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => _buildPlaceholderHero(name),
    );
  }

  Widget _buildPlaceholderHero(String name) {
    return Container(
      color: AppColors.terracotta.withValues(alpha: 0.08),
      child: Center(
        child: Text(
          name.isNotEmpty ? name[0].toUpperCase() : 'A',
          style: TextStyle(
            fontSize: 64,
            fontWeight: FontWeight.bold,
            color: AppColors.terracotta.withValues(alpha: 0.2),
          ),
        ),
      ),
    );
  }

  // ─── IDENTITY ──────────────────────────────────────────────────────────────

  Widget _buildIdentity(ArtisanProfile? profile) {
    final name = profile?.name.isNotEmpty == true ? profile!.name : 'Artisan';
    final craft = profile?.craftSpecialization.isNotEmpty == true
        ? profile!.craftSpecialization
        : 'Traditional Crafts';
    final location = profile?.location.isNotEmpty == true
        ? (profile!.state.isNotEmpty ? '${profile.location}, ${profile.state}' : profile.location)
        : '';
    final isVerified = profile?.isVerified ?? false;
    final years = profile?.yearsOfExperience ?? 0;

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: context.hPadding),
      child: Column(
        children: [
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  name,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: context.fs(26),
                    fontWeight: FontWeight.bold,
                    color: AppColors.brown,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
              if (isVerified) ...[
                const SizedBox(width: 6),
                const Icon(Icons.verified_rounded, size: 22, color: AppColors.verifiedBlue),
              ],
            ],
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.terracotta.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              craft,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.terracotta,
              ),
            ),
          ),
          if (location.isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.location_on_rounded, size: 15, color: AppColors.brown.withValues(alpha: 0.55)),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    location,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: AppColors.brown.withValues(alpha: 0.65),
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (years > 0) ...[
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.auto_awesome_rounded, size: 14, color: AppColors.mustardGold.withValues(alpha: 0.8)),
                const SizedBox(width: 5),
                Text(
                  '$years+ ${LanguageProvider.of(context).t('yearsOfCraftsmanship')}',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppColors.brown.withValues(alpha: 0.55),
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () async {
                final result = await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const EditProfileScreen()),
                );
                if (result == true || mounted) _loadProfile();
              },
              icon: const Icon(Icons.edit_outlined, size: 16),
              label: Text(LanguageProvider.of(context).t('editProfile'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.terracotta,
                side: const BorderSide(color: AppColors.terracotta, width: 1.5),
                padding: const EdgeInsets.symmetric(vertical: 11),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ─── STATS ─────────────────────────────────────────────────────────────────

  Widget _buildStats(ArtisanProfile? profile) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: context.hPadding),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.penna,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.brown.withValues(alpha: 0.06)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          children: [
            _buildStatItem('${profile?.productsCount ?? 0}', LanguageProvider.of(context).t('navProducts'), AppColors.terracotta),
            _buildDivider(),
            _buildStatItem(
              profile != null && profile.totalReviews > 0 ? '${profile.totalReviews}' : '-',
              LanguageProvider.of(context).t('reviews'),
              AppColors.umbra,
            ),
            _buildDivider(),
            _buildStatItem(
              profile != null && profile.averageRating > 0 ? profile.averageRating.toStringAsFixed(1) : '-',
              LanguageProvider.of(context).t('rating'),
              AppColors.umbra,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatItem(String value, String label, Color color) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: color),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(fontSize: 11, color: AppColors.brown.withValues(alpha: 0.6)),
          ),
        ],
      ),
    );
  }

  Widget _buildDivider() {
    return Container(width: 1, height: 32, color: AppColors.brown.withValues(alpha: 0.08));
  }

  // ─── MY CRAFT STORY ────────────────────────────────────────────────────────

  Widget _buildStorySection(ArtisanProfile? profile) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: context.hPadding),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppColors.hudson,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 14,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: AppColors.terracotta.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.auto_stories_rounded, color: AppColors.terracotta, size: 18),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    LanguageProvider.of(context).t('myCraftStory'),
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: AppColors.brown),
                  ),
                ),
                if (_storyCtrl.text.trim().isNotEmpty)
                  TextButton.icon(
                    onPressed: _isPolishingStory ? null : _enhanceStoryWithAI,
                    icon: _isPolishingStory
                        ? const SizedBox(
                            width: 12,
                            height: 12,
                            child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.mustardGold),
                          )
                        : const Icon(Icons.auto_awesome, size: 14, color: AppColors.mustardGold),
                    label: Text(
                      _isPolishingStory ? LanguageProvider.of(context).t('polishing') : LanguageProvider.of(context).t('aiPolish'),
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.mustardGold),
                    ),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              LanguageProvider.of(context).t('tellBuyersJourneyDesc'),
              style: TextStyle(fontSize: 12.5, color: AppColors.brown.withValues(alpha: 0.65), height: 1.4),
            ),
            const SizedBox(height: 16),

            // Mic / Voice Recording
            GestureDetector(
              onTap: _isTranscribing ? null : (_isRecording ? _stopRecording : _startRecording),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: _isRecording
                        ? [Colors.red.shade50, Colors.red.shade100.withValues(alpha: 0.6)]
                        : [AppColors.terracotta.withValues(alpha: 0.07), AppColors.mustardGold.withValues(alpha: 0.12)],
                  ),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: _isRecording ? Colors.red.shade400 : AppColors.terracotta.withValues(alpha: 0.25),
                    width: _isRecording ? 1.5 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    ScaleTransition(
                      scale: _isRecording ? _pulseAnimation : const AlwaysStoppedAnimation(1.0),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: _isRecording ? Colors.red : AppColors.terracotta,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: (_isRecording ? Colors.red : AppColors.terracotta).withValues(alpha: 0.35),
                              blurRadius: 10,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Icon(
                          _isRecording ? Icons.stop_rounded : Icons.mic_rounded,
                          color: Colors.white,
                          size: 24,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _isTranscribing
                                ? LanguageProvider.of(context).t('transcribingVoice')
                                : _isRecording
                                    ? '${LanguageProvider.of(context).t('recordingVoice')} (${_recordingSeconds}s) • ${LanguageProvider.of(context).t('tapToStop')}'
                                    : LanguageProvider.of(context).t('speakYourStory'),
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: _isRecording ? Colors.red.shade700 : AppColors.brown,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _isTranscribing
                                ? LanguageProvider.of(context).t('convertingSpeechToText')
                                : _isRecording
                                    ? '${LanguageProvider.of(context).t('listeningIn')} ${LanguageProvider.of(context).currentLanguage.nativeName}...'
                                    : LanguageProvider.of(context).t('tapMicToSpeakStory'),
                            style: TextStyle(fontSize: 11.5, color: AppColors.brown.withValues(alpha: 0.65)),
                          ),
                        ],
                      ),
                    ),
                    if (_isTranscribing) ...[
                      const SizedBox(width: 8),
                      const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(color: AppColors.terracotta, strokeWidth: 2),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            // Story Text Area
            Container(
              decoration: BoxDecoration(
                color: AppColors.frenchPorcelain,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.brown.withValues(alpha: 0.15)),
              ),
              child: TextField(
                controller: _storyCtrl,
                maxLines: 7,
                minLines: 4,
                style: const TextStyle(fontSize: 14.5, color: AppColors.charcoal, height: 1.6),
                decoration: InputDecoration(
                  hintText: LanguageProvider.of(context).t('craftStoryPlaceholder'),
                  hintStyle: TextStyle(fontSize: 13, color: AppColors.brown.withValues(alpha: 0.35), height: 1.5),
                  contentPadding: const EdgeInsets.all(14),
                  border: InputBorder.none,
                ),
              ),
            ),

            const SizedBox(height: 14),

            // Save Story Button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _isSavingStory ? null : _saveStory,
                icon: _isSavingStory
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                      )
                    : const Icon(Icons.check_circle_outline_rounded, size: 18),
                label: Text(
                  _isSavingStory ? LanguageProvider.of(context).t('saving') : LanguageProvider.of(context).t('saveStory'),
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.terracotta,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  elevation: 0,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── ABOUT ME ──────────────────────────────────────────────────────────────

  Widget _buildAboutSection(ArtisanProfile? profile) {
    final bio = profile?.bio ?? '';
    final craft = profile?.craftSpecialization ?? '';
    final location = profile?.location.isNotEmpty == true
        ? (profile!.state.isNotEmpty ? '${profile.location}, ${profile.state}' : profile.location)
        : '';
    final years = profile?.yearsOfExperience ?? 0;

    final aboutText = bio.isNotEmpty
        ? bio
        : [
            if (craft.isNotEmpty) 'Specializing in $craft',
            if (location.isNotEmpty) 'Based in $location',
            if (years > 0) '$years+ years of craftsmanship',
          ].join('. ');

    if (aboutText.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: context.hPadding),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppColors.countryRubble,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 14,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: AppColors.terracotta.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.info_outline_rounded, color: AppColors.terracotta, size: 18),
                ),
                const SizedBox(width: 10),
                Text(
                  LanguageProvider.of(context).t('aboutMe'),
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: AppColors.brown),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              aboutText,
              style: TextStyle(
                fontSize: 14,
                height: 1.6,
                color: AppColors.brown.withValues(alpha: 0.8),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── SPECIALIZATION ────────────────────────────────────────────────────────

  Widget _buildSpecialization(ArtisanProfile? profile) {
    final craft = profile?.craftSpecialization ?? '';
    if (craft.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: context.hPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            LanguageProvider.of(context).t('specialization'),
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: AppColors.brown),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                decoration: BoxDecoration(
                  color: AppColors.oliveGreen.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  craft,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.oliveGreen),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ─── ACTION BUTTONS ────────────────────────────────────────────────────────

  Widget _buildActionButtons() {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: context.hPadding),
      child: Column(
        children: [
          // Dual Language & Voice Settings
          Container(
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.borderLight),
            ),
            child: ListTile(
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.terracotta.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.translate_rounded, color: AppColors.terracotta, size: 20),
              ),
              title: Text(
                LanguageProvider.of(context).t('dualLanguageSettings'),
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
              subtitle: Text(
                '${LanguageProvider.of(context).currentLanguage.nativeName} (App) • ${LanguageProvider.of(context).currentAiVoiceLanguage.nativeName} (AI Voice)',
                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
              trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: AppColors.textSecondary),
              onTap: () => DualLanguageSelectorSheet.show(context),
            ),
          ),
          const SizedBox(height: 10),

          // Export Catalogue
          Container(
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.borderLight),
            ),
            child: ListTile(
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.oliveGreen.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.file_download_outlined, color: AppColors.oliveGreen, size: 20),
              ),
              title: Text(
                LanguageProvider.of(context).t('exportCatalogue'),
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
              subtitle: const Text(
                'Excel, CSV & PDF digital catalogue exports',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
              trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: AppColors.textSecondary),
              onTap: () {
                final data = DataService();
                final store = data.stores.isNotEmpty ? data.stores.first : null;
                final products = store != null ? data.getProductsByStore(store.id) : <MarketplaceProduct>[];
                CatalogueExportModal.show(
                  context,
                  products: products,
                  storeName: store?.name ?? 'RACK_Seller',
                );
              },
            ),
          ),
          const SizedBox(height: 14),

          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () async {
                final result = await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const EditProfileScreen()),
                );
                if (result == true || mounted) _loadProfile();
              },
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: Text(LanguageProvider.of(context).t('editFullProfileDetails'), style: const TextStyle(fontWeight: FontWeight.bold)),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.terracotta,
                side: const BorderSide(color: AppColors.terracotta, width: 1.5),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: TextButton.icon(
              onPressed: _signOut,
              icon: const Icon(Icons.logout_rounded, size: 18, color: AppColors.error),
              label: Text(LanguageProvider.of(context).t('signOutAccount'), style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.error)),
              style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 12)),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _signOut() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(LanguageProvider.of(context).t('signOut'), style: const TextStyle(color: AppColors.brown, fontWeight: FontWeight.bold)),
        content: Text(LanguageProvider.of(context).t('signOutConfirmation')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(LanguageProvider.of(context).t('cancel'), style: const TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error, foregroundColor: Colors.white, elevation: 0),
            child: Text(LanguageProvider.of(context).t('signOut')),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await AuthService().signOut();
      if (mounted) Navigator.of(context).pushNamedAndRemoveUntil('/login', (r) => false);
    }
  }
}
