import 'package:baring_windows/theme/app_tokens.dart';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:hive/hive.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';
import 'package:baring_windows/theme/app_colors.dart';
import 'package:baring_windows/main.dart' show isDarkMode;
import 'package:baring_windows/services/feedback_service.dart';
import 'package:baring_windows/services/profile_photo.dart';
import 'package:baring_windows/widgets/app_snackbar.dart';
import 'notification_settings_page.dart';
import 'permission_settings_page.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  Box baringBox = Hive.box("baring");

  String userName = '바링';

  final TextEditingController _nameController =
      TextEditingController();

  Uint8List? profileImage;
  final ImagePicker _picker = ImagePicker();

  void _loadUserName() {
    final savedName = baringBox.get("userName");
    if (savedName != null) {
      setState(() {
        userName = savedName;
        _nameController.text = savedName;
      });
    } else {
      _nameController.text = userName;
    }
  }

  Future<String?> _cropImage(String sourcePath) async {
    final c = context.colors;
    final croppedFile = await ImageCropper().cropImage(
      sourcePath: sourcePath,
      aspectRatio: const CropAspectRatio(ratioX: 1, ratioY: 1),
      uiSettings: [
        AndroidUiSettings(
          toolbarTitle: '프로필 사진 편집',
          toolbarColor: c.scaffoldBg,
          toolbarWidgetColor: c.textPrimary,
          backgroundColor: c.scaffoldBg,
          activeControlsWidgetColor: c.primary,
          cropStyle: CropStyle.circle,
          lockAspectRatio: true,
        ),
        IOSUiSettings(
          title: '프로필 사진 편집',
          cancelButtonTitle: '취소',
          doneButtonTitle: '완료',
          cropStyle: CropStyle.circle,
          aspectRatioLockEnabled: true,
          resetAspectRatioEnabled: false,
        ),
      ],
    );
    return croppedFile?.path;
  }

  Future<void> _pickAndCropImage(ImageSource source) async {
    try {
      final XFile? image = await _picker.pickImage(
        source: source,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 85,
      );

      if (image == null) return;

      final croppedPath = await _cropImage(image.path);
      if (croppedPath == null) return;

      await ProfilePhoto.saveFile(croppedPath);

      if (mounted) {
        setState(() => profileImage = ProfilePhoto.bytes);
        showAppSnackBar(context, '프로필 사진이 변경되었습니다');
      }
    } catch (e) {
      print('이미지 선택 오류: $e');
      if (mounted) {
        showAppSnackBar(context, '이미지를 선택할 수 없습니다', isError: true);
      }
    }
  }

  void _saveProfile() {
    final newName = _nameController.text.trim();
    if (newName.isNotEmpty) {
      setState(() {
        userName = newName;
      });
      baringBox.put("userName", newName);

      showAppSnackBar(context, '이름이 변경되었습니다');
    } else {
      showAppSnackBar(context, '이름을 입력해주세요', isError: true);
    }
  }

  Future<void> _showImageSourceDialog() async {
    final c = context.colors;
    showModalBottomSheet(
      context: context,
      backgroundColor: c.dialogBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      builder: (context) {
        return SafeArea(
          child: Wrap(
            children: [
              ListTile(
                leading: Icon(Icons.photo_library, color: c.primary),
                title: Text('갤러리에서 선택', style: TextStyle(color: c.textPrimary)),
                onTap: () {
                  Navigator.pop(context);
                  _pickAndCropImage(ImageSource.gallery);
                },
              ),
              ListTile(
                leading: Icon(Icons.camera_alt, color: c.primary),
                title: Text('카메라로 촬영', style: TextStyle(color: c.textPrimary)),
                onTap: () {
                  Navigator.pop(context);
                  _pickAndCropImage(ImageSource.camera);
                },
              ),
              if (profileImage != null)
                ListTile(
                  leading: Icon(Icons.delete, color: c.danger),
                  title: Text(
                    '사진 삭제',
                    style: TextStyle(color: c.danger),
                  ),
                  onTap: () {
                    Navigator.pop(context);
                    setState(() {
                      profileImage = null;
                    });
                    ProfilePhoto.remove();

                    showAppSnackBar(context, '프로필 사진이 삭제되었습니다');
                  },
                ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _openReviewPage() async {
    showAppSnackBar(context, '감사합니다! 소중한 후기 부탁드려요 💙');

    await Future.delayed(const Duration(seconds: 1));
    final opened = await FeedbackService.openStoreReview();
    if (!opened && mounted) {
      showAppSnackBar(context, '리뷰 페이지를 열 수 없습니다', isError: true);
    }
  }

  void _showFeedbackDialog() {
    final c = context.colors;
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: c.dialogBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.xl),
          ),
          title: Row(
            children: [
              Icon(
                Icons.sentiment_dissatisfied,
                color: Color(0xFFFFB74D),
                size: 28,
              ),
              SizedBox(width: 12),
              Text(
                '소중한 의견 감사합니다',
                style: TextStyle(
                  color: c.textPrimary,
                  fontSize: AppFont.title,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '아쉬운 부분이 있으셨군요.\n더 나은 서비스를 제공하기 위해 노력하겠습니다.',
                style: TextStyle(
                  color: c.textPrimary.withOpacity(0.85),
                  fontSize: AppFont.body,
                  height: 1.5,
                ),
              ),
              SizedBox(height: 20),
              Container(
                padding: EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: c.borderColor,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: c.textPrimary.withOpacity(0.1)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Image.asset(
                          'assets/kakao_icon.png',
                          width: 18,
                          height: 18,
                        ),
                        SizedBox(width: 8),
                        Text(
                          '카카오톡으로 피드백 보내기',
                          style: TextStyle(
                            color: Color(0xFFFFE812),
                            fontSize: AppFont.label,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 8),
                    Text(
                      '오픈채팅에서 의견을 남겨주세요!',
                      style: TextStyle(
                        color: c.textPrimary,
                        fontSize: AppFont.body,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                '닫기',
                style: TextStyle(
                  color: c.textSecondary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.pop(context);
                _openKakaoFeedback();
              },
              icon: Image.asset('assets/kakao_icon.png', width: 18, height: 18),
              label: Text(
                '카톡으로 보내기',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Color(0xFFFFE812),
                foregroundColor: Color(0xFF3C1E1E),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _openKakaoFeedback() async {
    final opened = await FeedbackService.openKakaoChat();
    if (!opened && mounted) {
      showAppSnackBar(context, '카카오톡을 열 수 없습니다', isError: true);
    }
  }

  void _showNameEditDialog() {
    final c = context.colors;
    _nameController.text = userName;
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: c.dialogBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.xl),
          ),
          title: Text(
            '이름 변경',
            style: TextStyle(
              color: c.textPrimary,
              fontSize: AppFont.title,
              fontWeight: FontWeight.w800,
            ),
          ),
          content: TextField(
            controller: _nameController,
            maxLength: 10,
            autofocus: true,
            style: TextStyle(
              color: c.textPrimary,
              fontSize: AppFont.body,
              fontWeight: FontWeight.w700,
            ),
            decoration: InputDecoration(
              hintText: '이름을 입력해주세요',
              hintStyle: TextStyle(
                color: c.subtle,
                fontWeight: FontWeight.w600,
              ),
              counterStyle: TextStyle(color: c.subtle),
              enabledBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: c.borderColor),
              ),
              focusedBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: c.primary),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
              },
              child: Text(
                '취소',
                style: TextStyle(
                  color: c.textSecondary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                _saveProfile();
              },
              child: Text(
                '완료',
                style: TextStyle(
                  color: c.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  void initState() {
    super.initState();
    _loadUserName();
    _loadUserData();
  }

  void _loadUserData() {
    final savedName = baringBox.get("userName", defaultValue: "바링");

    setState(() {
      userName = savedName;
      _nameController.text = savedName;
      profileImage = ProfilePhoto.bytes;
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return Scaffold(
      backgroundColor: c.scaffoldBg,
      appBar: AppBar(
        backgroundColor: c.scaffoldBg,
        centerTitle: true,
        title: Text(
          '프로필',
          style: TextStyle(
            color: c.textPrimary,
            fontSize: AppFont.title,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        behavior: HitTestBehavior.translucent,
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ---------- AVATAR ----------
                Center(
                  child: Stack(
                    alignment: Alignment.bottomRight,
                    children: [
                      Container(
                        width: 150,
                        height: 150,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: c.textPrimary.withOpacity(0.10),
                            width: 3,
                          ),
                        ),
                        child: ClipOval(
                          child: profileImage != null
                              ? Image.memory(
                                  profileImage!,
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) {
                                    return Container(
                                      color: c.borderColor,
                                      child: Icon(
                                        Icons.person,
                                        color: c.textSecondary,
                                        size: 100,
                                      ),
                                    );
                                  },
                                )
                              : Container(
                                  color: c.borderColor,
                                  child: Icon(
                                    Icons.person,
                                    color: c.textSecondary,
                                    size: 100,
                                  ),
                                ),
                        ),
                      ),
                      Container(
                        width: 50,
                        height: 50,
                        decoration: BoxDecoration(
                          color: c.primary,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: c.scaffoldBg,
                            width: 3,
                          ),
                        ),
                        child: IconButton(
                          onPressed: _showImageSourceDialog,
                          icon: Icon(
                            Icons.camera_alt,
                            color: Colors.white,
                            size: 22,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // ---------- NAME / SUBTITLE ----------
                Center(
                  child: Text(
                    userName,
                    style: TextStyle(
                      color: c.textPrimary,
                      fontSize: AppFont.display,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: c.textPrimary.withOpacity(0.05),
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    child: Text(
                      'Premium',
                      style: TextStyle(
                        color: c.primary,
                        fontSize: AppFont.label,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.2,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 26),

                // ---------- SECTION: PERSONAL INFORMATION ----------
                _SectionHeader(title: '프로필 정보'),
                const SizedBox(height: 8),
                _CardBox(
                  child: _SettingsRow(
                    title: '이름',
                    trailing: Text(
                      userName,
                      style: TextStyle(
                        color: c.subtle,
                        fontSize: AppFont.body,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    onTap: () {
                      _showNameEditDialog();
                    },
                  ),
                ),

                const SizedBox(height: 12),

                // ---------- SECTION: 알림 ----------
                _SectionHeader(title: '알림'),
                const SizedBox(height: 8),
                _CardBox(
                  child: _SettingsRow(
                    title: '할 일 알림',
                    onTap: () {
                      Navigator.push(
                        context,
                        PageRouteBuilder(
                          pageBuilder:
                              (context, animation, secondaryAnimation) =>
                                  const NotificationSettingsPage(),
                          transitionsBuilder:
                              (context, animation, secondaryAnimation, child) {
                            final slideTween = Tween<Offset>(
                              begin: const Offset(0, 0.15),
                              end: Offset.zero,
                            ).chain(CurveTween(curve: Curves.easeOutCubic));
                            final fadeTween = Tween<double>(
                              begin: 0.0,
                              end: 1.0,
                            ).chain(CurveTween(curve: Curves.easeOut));
                            return SlideTransition(
                              position: animation.drive(slideTween),
                              child: FadeTransition(
                                opacity: animation.drive(fadeTween),
                                child: child,
                              ),
                            );
                          },
                          transitionDuration: const Duration(milliseconds: 350),
                          reverseTransitionDuration:
                              const Duration(milliseconds: 300),
                        ),
                      );
                    },
                  ),
                ),

                const SizedBox(height: 12),

                // ---------- SECTION: 앱 설정 ----------
                _SectionHeader(title: '앱 설정'),
                const SizedBox(height: 8),
                _CardBox(
                  child: Column(
                    children: [
                      _SettingsToggleRow(
                        title: '다크 모드',
                        value: isDarkMode.value,
                        onChanged: (v) {
                          setState(() {});
                          isDarkMode.value = v;
                          baringBox.put('isDarkMode', v);
                        },
                      ),
                      Divider(
                        color: c.textPrimary.withOpacity(0.06),
                        height: 1,
                      ),
                      _SettingsRow(
                        title: '권한 설정',
                        onTap: () {
                          Navigator.push(
                            context,
                            PageRouteBuilder(
                              pageBuilder:
                                  (context, animation, secondaryAnimation) =>
                                      const PermissionSettingsPage(),
                              transitionsBuilder: (context, animation,
                                  secondaryAnimation, child) {
                                final slideTween = Tween<Offset>(
                                  begin: const Offset(0, 0.15),
                                  end: Offset.zero,
                                ).chain(
                                    CurveTween(curve: Curves.easeOutCubic));
                                final fadeTween = Tween<double>(
                                  begin: 0.0,
                                  end: 1.0,
                                ).chain(CurveTween(curve: Curves.easeOut));
                                return SlideTransition(
                                  position: animation.drive(slideTween),
                                  child: FadeTransition(
                                    opacity: animation.drive(fadeTween),
                                    child: child,
                                  ),
                                );
                              },
                              transitionDuration:
                                  const Duration(milliseconds: 350),
                              reverseTransitionDuration:
                                  const Duration(milliseconds: 300),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                // ---------- SECTION: 평가하기 ----------
                _SectionHeader(title: '평가하기'),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: c.cardBg,
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    border: Border.all(color: c.borderColor),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '앱이 마음에 드시나요?',
                        style: TextStyle(
                          color: c.textPrimary.withOpacity(0.85),
                          fontSize: AppFont.body,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: Container(
                              height: 54,
                              decoration: BoxDecoration(
                                color: Colors.transparent,
                                borderRadius: BorderRadius.circular(AppRadius.lg),
                                border: Border.all(
                                  color: c.primary.withOpacity(0.55),
                                  width: 1.2,
                                ),
                              ),
                              child: TextButton(
                                onPressed: _openReviewPage,
                                child: FittedBox(fit: BoxFit.scaleDown, child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.thumb_up_outlined,
                                      color: c.textPrimary,
                                      size: 20,
                                    ),
                                    SizedBox(width: 8),
                                    Text(
                                      '좋아요!',
                                      style: TextStyle(
                                        color: c.textPrimary,
                                        fontSize: AppFont.body,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                )),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Container(
                              height: 54,
                              decoration: BoxDecoration(
                                color: Colors.transparent,
                                borderRadius: BorderRadius.circular(AppRadius.lg),
                                border: Border.all(
                                  color: c.danger.withOpacity(0.55),
                                  width: 1.2,
                                ),
                              ),
                              child: TextButton(
                                onPressed: _showFeedbackDialog,
                                child: FittedBox(fit: BoxFit.scaleDown, child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.near_me_outlined,
                                      color: c.textPrimary,
                                      size: 20,
                                    ),
                                    SizedBox(width: 8),
                                    Text(
                                      '아쉬워요..',
                                      style: TextStyle(
                                        color: c.textPrimary,
                                        fontSize: AppFont.body,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                )),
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
      ),
    );
  }
}

// ---------- HELPER WIDGETS ----------

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Text(
      title,
      style: TextStyle(
        color: c.textSecondary,
        fontSize: AppFont.caption,
        fontWeight: FontWeight.w800,
        letterSpacing: 1.4,
      ),
    );
  }
}

class _CardBox extends StatelessWidget {
  final Widget child;
  const _CardBox({required this.child});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: c.borderColor),
      ),
      child: child,
    );
  }
}

class _SettingsRow extends StatelessWidget {
  final String title;
  final VoidCallback onTap;
  final Widget? trailing;

  const _SettingsRow({
    required this.title,
    required this.onTap,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      borderRadius: BorderRadius.circular(AppRadius.md),
      onTap: onTap,
      child: SizedBox(
        height: kMinTouch,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: AppFont.body,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (trailing != null) ...[
                trailing!,
                const SizedBox(width: 4),
              ],
              Icon(
                Icons.chevron_right_rounded,
                color: c.textSecondary,
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SettingsToggleRow extends StatelessWidget {
  final String title;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _SettingsToggleRow({
    required this.title,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SizedBox(
      height: kMinTouch,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  color: c.textPrimary,
                  fontSize: AppFont.body,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            SizedBox(
              height: 28,
              child: FittedBox(
                child: Switch(
                  value: value,
                  onChanged: onChanged,
                  activeColor: Colors.white,
                  activeTrackColor: c.primary,
                  inactiveThumbColor: c.textPrimary.withOpacity(0.9),
                  inactiveTrackColor: c.textPrimary.withOpacity(0.20),
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
