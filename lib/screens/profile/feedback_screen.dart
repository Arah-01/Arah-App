import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../services/firestore_service.dart';
import '../../app/theme/midnight_teal.dart';
import '../../app/widgets/brand/arah_settings.dart';
import '../../app/widgets/brand/arah_ui.dart';

class FeedbackScreen extends StatefulWidget {
  const FeedbackScreen({super.key});

  @override
  State<FeedbackScreen> createState() => _FeedbackScreenState();
}

class _FeedbackScreenState extends State<FeedbackScreen> {
  final subjectController = TextEditingController();
  final messageController = TextEditingController();

  bool loading = false;

  Future<void> submitFeedback() async {
    if (subjectController.text.trim().isEmpty ||
        messageController.text.trim().isEmpty) {
      arahShowToast(
        context,
        "Please fill in all fields.",
        isError: true,
        abovePinnedBar: true,
      );
      return;
    }

    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      arahShowToast(
        context,
        "Please log in first.",
        isError: true,
        abovePinnedBar: true,
      );
      return;
    }

    setState(() {
      loading = true;
    });

    try {
      await FirestoreService().sendFeedback(
        userId: user.uid,
        subject: subjectController.text.trim(),
        message: messageController.text.trim(),
      );

      subjectController.clear();
      messageController.clear();

      if (mounted) {
        arahShowToast(
          context,
          "Your feedback has been sent successfully.\n"
          "We'll get back to you as soon as possible.",
          abovePinnedBar: true,
        );
      }
    } catch (e) {
      if (mounted) {
        arahShowToast(
          context,
          "Failed to send feedback.\n$e",
          isError: true,
          abovePinnedBar: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          loading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    subjectController.dispose();
    messageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ArahScaffold(
      body: Column(
        children: [
          const ArahSettingsHeader(title: 'Send Feedback'),
          Expanded(
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(
                MT.pageHPadding,
                MT.s16,
                MT.pageHPadding,
                MT.s32,
              ),
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Help us improve ARAH',
                        style: MT.display.copyWith(fontSize: 26),
                      ),
                      const SizedBox(height: MT.s8),
                      const Text(
                        "Tell us what's working, what isn't, or what you'd "
                        'like to see next.',
                        style: MT.body,
                      ),
                      const SizedBox(height: 28),
                      ArahTextField(
                        controller: subjectController,
                        label: 'Subject',
                        hint: 'What is this about?',
                        enabled: !loading,
                        textInputAction: TextInputAction.next,
                        textCapitalization: TextCapitalization.sentences,
                      ),
                      const SizedBox(height: 20),
                      ArahTextField(
                        controller: messageController,
                        label: 'Feedback Message',
                        hint: 'Share the details…',
                        enabled: !loading,
                        keyboardType: TextInputType.multiline,
                        textInputAction: TextInputAction.newline,
                        textCapitalization: TextCapitalization.sentences,
                        minLines: 5,
                        maxLines: 8,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          ArahStickyActionBar(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: ArahPrimaryButton(
                  label: 'Send Feedback',
                  icon: Icons.send_rounded,
                  loading: loading,
                  onPressed: loading ? null : submitFeedback,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
