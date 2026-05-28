import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:moneymynd/constants.dart';
import 'package:moneymynd/wrapper.dart';

class Upgrade extends StatefulWidget {
  const Upgrade({super.key});

  @override
  State<Upgrade> createState() => _UpgradeState();
}

class _UpgradeState extends State<Upgrade> {
  bool _loading = false;

  @override
  Widget build(BuildContext context) {
    Future<bool> upgradeWithGoogle() async {
      FirebaseAuth _auth = FirebaseAuth.instance;
      FirebaseFirestore _firestore = FirebaseFirestore.instance;

      setState(() {
        _loading = true;
      });

      User? user = _auth.currentUser;

      if (user == null || !user.isAnonymous) {
        SnackbarUtils.SimpleSnackBar(context: context, message: "Error fetching user credentials !!", backgroundColor: AppColors.white, textColor: AppColors.error);
        setState(() {
          _loading = false;
        });
        return false;
      }

      try {
        final GoogleSignInAccount? googleUser = await GoogleSignIn().signIn();
        if (googleUser == null) {
          // User cancelled sign in
          setState(() {
            _loading = false;
          });
          return false;
        }

        final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
        final AuthCredential credential = GoogleAuthProvider.credential(
          accessToken: googleAuth.accessToken,
          idToken: googleAuth.idToken,
        );

        // Link the anonymous user with the new Google credential
        await user.linkWithCredential(credential);

        // Retryable Firestore transaction to update the user document
        await RetryPolicy.retry(() async {
          // Start Firestore transaction
          await FirebaseFirestore.instance.runTransaction((transaction) async {
            // Update user data in Firestore (atomic operation)
            final userRef = _firestore.collection('users').doc(user.uid);
            transaction.set(
                userRef,
                {
                  'auth_email': googleUser.email,
                  'auth_displayname': googleUser.displayName ?? "Upgraded User",
                  'auth_isanon': false,
                  'auth_accesslevel': "user",
                },
                SetOptions(merge: true)); // Merge to avoid overwriting existing data
          }).then((value) => {
                SnackbarUtils.SimpleSnackBar(context: context, message: "Profile Upgraded successfully !!", backgroundColor: AppColors.primary, textColor: AppColors.black),
              });
        });

        return true;
      } catch (e) {
        SnackbarUtils.SimpleSnackBar(context: context, message: "Failed to upgrade profile !!", backgroundColor: AppColors.white, textColor: AppColors.error);
        // If Firestore transaction fails after retries, unlink the user (restore anonymous state)
        await RetryPolicy.retry(
          () async {
            try {
              await user!.unlink(GoogleAuthProvider.PROVIDER_ID);
            } catch (unlinkError) {
              throw unlinkError; // Re-throw the error so retry can kick in
            }
          },
        ).then((value) => SnackbarUtils.SimpleSnackBar(context: context, message: "Partial unlink successful !!", backgroundColor: AppColors.black, textColor: AppColors.white), onError: (Error, StackTrace) {
          SnackbarUtils.SimpleSnackBar(context: context, message: "Error unlinking credentials !!", backgroundColor: AppColors.white, textColor: AppColors.error);
        });
        return false;
      } finally {
        setState(() {
          _loading = false;
        });
      }
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                'Upgrade',
                style: TextStyle(color: AppColors.black, fontFamily: 'Montserrat_600', fontSize: 28.0),
              ),
              SizedBox(height: 8),
              Text(
                'Link your account to Google so you don\'t lose your data.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey[700], fontFamily: 'Montserrat_400', fontSize: 14.0),
              ),
              SizedBox(height: 64),
              InkWell(
                onTap: () async {
                  if (!_loading) {
                    await upgradeWithGoogle().then((ans) async {
                      if (ans) {
                        SnackbarUtils.AwesomeSnackBar(context: context, title: "Success !!", message: "Account Upgraded !!", contentType: ContentType.success);
                        Navigator.pushReplacement(
                          context,
                          MaterialPageRoute(builder: (context) => Wrapper()),
                        );
                      }
                    });
                  }
                },
                child: Container(
                  height: 64,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8.0),
                    color: AppColors.black,
                  ),
                  child: Center(
                    child: _loading
                        ? CircularProgressIndicator(color: Colors.white)
                        : Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                'G  ',
                                style: TextStyle(
                                    fontSize: 24.0,
                                    fontFamily: 'Montserrat_600',
                                    color: Colors.white),
                              ),
                              Text(
                                'Upgrade with Google',
                                style: TextStyle(fontSize: 16.0, fontFamily: 'Montserrat_600', color: Colors.white),
                              ),
                            ],
                          ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

