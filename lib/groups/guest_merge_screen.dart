import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:moneymynd/constants.dart';
import 'package:moneymynd/services/firestore_service.dart';
import 'package:moneymynd/services/guest_merge_service.dart';
import 'package:moneymynd/wrapper.dart';
import 'package:lottie/lottie.dart';

class GuestMergeScreen extends StatefulWidget {
  final List<dynamic>? mergesToProcess; // If null, fetches from user's pending merges

  const GuestMergeScreen({Key? key, this.mergesToProcess}) : super(key: key);

  @override
  State<GuestMergeScreen> createState() => _GuestMergeScreenState();
}

class _GuestMergeScreenState extends State<GuestMergeScreen> {
  bool _processing = true;
  String _statusText = "Syncing your data — this may take a few minutes...";
  int _currentIndex = 0;
  int _totalMerges = 0;

  @override
  void initState() {
    super.initState();
    _processMerges();
  }

  Future<void> _processMerges() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        // Not logged in, go to wrapper
        Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => Wrapper()));
        return;
      }

      List<dynamic> merges = widget.mergesToProcess ?? [];
      
      if (merges.isEmpty) {
        merges = await FirestoreService.getPendingMerges(user.uid);
      }

      if (merges.isEmpty) {
        _finish();
        return;
      }

      if (mounted) {
        setState(() {
          _totalMerges = merges.length;
        });
      }

      for (int i = 0; i < merges.length; i++) {
        final merge = merges[i];
        if (mounted) {
          setState(() {
            _currentIndex = i;
            _statusText = "Syncing group: ${merge['sptx_guestgroupname']}...";
          });
        }

        // Add an artificial delay to show the loading screen and ensure Firestore transactions don't throttle UI
        await Future.delayed(Duration(seconds: 2));

        await GuestMergeService.mergeGuestIntoUser(
          realUid: user.uid,
          guestUid: merge['sptx_guestuid'],
          groupId: merge['sptx_guestgroupid'],
          emailHash: merge['sptx_guestemail_hash'] ?? "", // ensure we pass this if available
        );
      }

      _finish();
    } catch (e) {
      if (mounted) {
        setState(() {
          _processing = false;
          _statusText = "An error occurred during sync.";
        });
      }
      await Future.delayed(Duration(seconds: 2));
      _finish();
    }
  }

  void _finish() {
    if (mounted) {
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => Wrapper()));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(color: AppColors.primary),
              SizedBox(height: 32),
              Text(
                "Merging Accounts",
                style: TextStyle(fontFamily: 'Montserrat_600', fontSize: 20, color: AppColors.black),
              ),
              SizedBox(height: 16),
              Text(
                _statusText,
                style: TextStyle(fontFamily: 'Montserrat_400', fontSize: 14, color: Colors.grey[700]),
                textAlign: TextAlign.center,
              ),
              if (_totalMerges > 0) ...[
                SizedBox(height: 24),
                LinearProgressIndicator(
                  value: _totalMerges == 0 ? 0 : (_currentIndex / _totalMerges),
                  backgroundColor: Colors.grey[300],
                  valueColor: AlwaysStoppedAnimation<Color>(AppColors.primary),
                ),
                SizedBox(height: 8),
                Text(
                  "${_currentIndex} of $_totalMerges completed",
                  style: TextStyle(fontFamily: 'Montserrat_400', fontSize: 12, color: Colors.grey[600]),
                ),
              ]
            ],
          ),
        ),
      ),
    );
  }
}
