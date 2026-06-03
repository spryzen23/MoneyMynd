import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:moneymynd/wrapper.dart';
import 'package:moneymynd/constants.dart';
import 'package:app_links/app_links.dart';

class Login extends StatefulWidget {
  const Login({Key? key}) : super(key: key);

  @override
  State<Login> createState() => _LoginState();
}

class _LoginState extends State<Login> {
  FirebaseAuth _auth = FirebaseAuth.instance;
  bool _loading = false;
  bool _loadingAnon = false;
  bool _hasDeepLink = false;

  @override
  void initState() {
    super.initState();
    _checkInitialLink();
  }

  Future<void> _checkInitialLink() async {
    final _appLinks = AppLinks();
    final uri = await _appLinks.getInitialLink();
    if (uri != null && uri.scheme == 'moneymynd' && uri.host == 'merge') {
      if (mounted) {
        setState(() {
          _hasDeepLink = true;
        });
      }
    }
  }

  Future<void> signInWithGoogle() async {
    if (mounted) {
      setState(() {
        _loading = true;
      });
    }
    try {
      final GoogleSignInAccount? googleUser = await GoogleSignIn().signIn();
      if (googleUser == null) {
        // User cancelled sign in
        if (mounted) {
          setState(() {
            _loading = false;
          });
        }
        return;
      }

      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
      final AuthCredential credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      final UserCredential userCredential = await _auth.signInWithCredential(credential);
      final User? user = userCredential.user;

      if (user != null) {
        CollectionReference usersRef = FirebaseFirestore.instance.collection('users');
        final userDoc = await usersRef.doc(user.uid).get();

        if (!userDoc.exists) {
          // First time sign-up
          await RetryPolicy.retry(() async {
            await FirebaseFirestore.instance.runTransaction((firebaseTransaction) async {
              firebaseTransaction.set(usersRef.doc(user.uid), {
                'auth_uid': user.uid,
                'auth_email': user.email ?? "",
                'auth_displayname': user.displayName ?? "New User",
                'auth_isanon': false,
                'auth_accesslevel': "user",
                'nkbs_notebooks': [],
                'nkbs_overallcategory': [],
                'nkbs_transactions': [],
                'sptx_groups': [],
                'sptx_activity': [],
                'sptx_delta': 0.0,
                'sptx_upiid': "",
                'sptx_nicknames': [],
              });
            }).then((value) {
              if (mounted) {
                SnackbarUtils.SimpleSnackBar(context: context, message: "Welcome to MoneyMynd!", backgroundColor: AppColors.primary, textColor: AppColors.black);
                Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) => const Wrapper()));
              }
            });
          });
        } else {
           if (mounted) {
             SnackbarUtils.AwesomeSnackBar(context: context, title: "Success !!", message: "User logged in successfully !!", contentType: ContentType.success);
             Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) => const Wrapper()));
           }
        }
      }
    } catch (e) {
      SnackbarUtils.AwesomeSnackBar(context: context, title: "Snap !!", message: "Google Sign-In failed !!", contentType: ContentType.failure);
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  Future<void> signupanon() async {
    try {
      if (mounted) {
        setState(() {
          _loadingAnon = true;
        });
      }
      final UserCredential usercredential = await _auth.signInAnonymously();

      final User? user = usercredential.user;
      if (user != null) {
        CollectionReference usersRef = FirebaseFirestore.instance.collection('users');
        final userDoc = await usersRef.doc(user.uid).get();

        if (!userDoc.exists) {
          await RetryPolicy.retry(() async {
            await FirebaseFirestore.instance.runTransaction((firebaseTransaction) async {
              firebaseTransaction.set(usersRef.doc(user.uid), {
                'auth_uid': user.uid,
                'auth_email': "",
                'auth_displayname': "Guest User",
                'auth_isanon': true,
                'auth_accesslevel': "anon",
                'nkbs_notebooks': [],
                'nkbs_overallcategory': [],
                'nkbs_transactions': [],
                'sptx_groups': [],
                'sptx_activity': [],
                'sptx_delta': 0.0,
                'sptx_upiid': "",
                'sptx_nicknames': [],
              });
            }).then((value) {
                  if (mounted) {
                    SnackbarUtils.AwesomeSnackBar(context: context, title: "Success !!", message: "Anonymous sign-in successful !!", contentType: ContentType.success);
                    Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) => const Wrapper()));
                  }
                });
          });
        } else {
           if (mounted) {
             SnackbarUtils.AwesomeSnackBar(context: context, title: "Success !!", message: "User logged in successfully !!", contentType: ContentType.success);
             Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) => const Wrapper()));
           }
        }
      } else {
        SnackbarUtils.SimpleSnackBar(context: context, message: "Failed to get User Credentials !!", backgroundColor: AppColors.white, textColor: AppColors.error);
        throw Exception("Failed to get User Credentials !!");
      }
    } catch (error) {
      User? user = _auth.currentUser;
      if (user != null) {
        await RetryPolicy.retry(() async {
          try {
            await user.delete(); // Attempt to delete the user
          } catch (deleteError) {
            throw deleteError;
          }
        }).then((value) => SnackbarUtils.SimpleSnackBar(context: context, message: "User deletion successful !!", backgroundColor: AppColors.black, textColor: AppColors.white), onError: (Error, StackTrace) {
          SnackbarUtils.SimpleSnackBar(context: context, message: "Error deleting anonymous user !!", backgroundColor: AppColors.white, textColor: AppColors.error);
        });
      }
      SnackbarUtils.AwesomeSnackBar(context: context, title: "Snap !!", message: "Anonymous sign-in failed !!", contentType: ContentType.failure);
    } finally {
      if (mounted) {
        setState(() {
          _loadingAnon = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Logo placeholder / Text
              Text(
                'MoneyMynd',
                style: TextStyle(
                  fontFamily: 'Montserrat_600',
                  fontSize: 32.0,
                  color: AppColors.black,
                ),
              ),
              SizedBox(height: 16),
              Text(
                'Sign in to sync your expenses with friends.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Montserrat_400',
                  fontSize: 14.0,
                  color: Colors.grey[700],
                ),
              ),
              SizedBox(height: 64),
              InkWell(
                onTap: () {
                  if (!_loading && !_loadingAnon) signInWithGoogle();
                },
                child: Container(
                  height: 56,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8.0),
                    border: Border.all(color: Colors.grey.shade300),
                    color: Colors.white,
                  ),
                  child: Center(
                    child: _loading
                        ? CircularProgressIndicator(color: AppColors.black)
                        : Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              // Text "G" if no svg
                              Text(
                                'G  ',
                                style: TextStyle(
                                    fontSize: 24.0,
                                    fontFamily: 'Montserrat_600',
                                    color: Colors.red),
                              ),
                              Text(
                                'Sign in with Google',
                                style: TextStyle(
                                    fontSize: 16.0,
                                    fontFamily: 'Montserrat_600',
                                    color: AppColors.black),
                              ),
                            ],
                          ),
                  ),
                ),
              ),
              if (!_hasDeepLink) ...[
                SizedBox(height: 24),
                InkWell(
                  onTap: () {
                    if (!_loading && !_loadingAnon) signupanon();
                  },
                  child: Container(
                    height: 56,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8.0),
                      color: AppColors.black,
                    ),
                    child: Center(
                      child: _loadingAnon
                          ? CircularProgressIndicator(color: Colors.white)
                          : Text(
                              'Sign-In as Guest',
                              style: TextStyle(
                                  fontSize: 16.0,
                                  fontFamily: 'Montserrat_600',
                                  color: Colors.white),
                            ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
