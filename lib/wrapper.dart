// import 'package:double_back_to_close_app/double_back_to_close_app.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:random_avatar/random_avatar.dart';
import 'package:flutter_close_app/flutter_close_app.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:moneymynd/constants.dart';
import 'package:moneymynd/xtrascreens/account.dart';
import 'package:moneymynd/xtrascreens/onboarding.dart';
import 'package:moneymynd/xtrascreens/upgrade.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:ui';
import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';

import 'groups/groupscollection.dart';
import 'notebooks/notebookscollection.dart';
import 'groups/createorjoingroup.dart';
import 'notebooks/createnotebook.dart';
import 'package:app_links/app_links.dart';
import 'package:crypto/crypto.dart';
import 'dart:convert';
import 'dart:async';
import 'package:moneymynd/services/firestore_service.dart';
import 'package:moneymynd/groups/guest_merge_screen.dart';

class Wrapper extends StatefulWidget {
  const Wrapper({Key? key}) : super(key: key);

  @override
  State<Wrapper> createState() => _WrapperState();
}

class _WrapperState extends State<Wrapper> {
  final auth = FirebaseAuth.instance;
  User? user = FirebaseAuth.instance.currentUser;

  var index = 0;
  List<Widget> screens = [
    NotebooksCollection(),
    GroupsCollection(),
    Account(),
  ];

  late AppLinks _appLinks;
  StreamSubscription<Uri>? _linkSubscription;

  @override
  void initState() {
    super.initState();
    _updateScreens();
    _evaluateRecurringExpenses();
    _initAppLinks();
    _checkEmailForMerges();
    _checkPendingLocalMerge();
  }

  @override
  void dispose() {
    _linkSubscription?.cancel();
    super.dispose();
  }

  void _initAppLinks() {
    _appLinks = AppLinks();
    _linkSubscription = _appLinks.uriLinkStream.listen((uri) {
      if (uri.scheme == 'moneymynd' && uri.host == 'merge') {
        _handleMergeLink(uri);
      }
    });
  }

  void _handleMergeLink(Uri uri) async {
    final token = uri.queryParameters['token'];
    final group = uri.queryParameters['group'];
    final email = uri.queryParameters['email'];

    if (token != null && group != null) {
      if (user != null && !user!.isAnonymous) {
        final mergeData = [{
          'sptx_guestuid': token,
          'sptx_guestgroupid': group,
          'sptx_guestgroupname': 'Linked Group',
          'sptx_guestemail_hash': email ?? "",
        }];

        if (mounted) {
           Navigator.of(context).push(MaterialPageRoute(builder: (_) => GuestMergeScreen(mergesToProcess: mergeData)));
        }
      } else {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('pending_merge_token', token);
        await prefs.setString('pending_merge_group', group);
        await prefs.setString('pending_merge_email', email ?? "");
      }
    }
  }

  Future<void> _checkPendingLocalMerge() async {
    if (user != null && !user!.isAnonymous) {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('pending_merge_token');
      final group = prefs.getString('pending_merge_group');
      final email = prefs.getString('pending_merge_email');
      
      if (token != null && group != null) {
        await prefs.remove('pending_merge_token');
        await prefs.remove('pending_merge_group');
        await prefs.remove('pending_merge_email');
        
        final mergeData = [{
          'sptx_guestuid': token,
          'sptx_guestgroupid': group,
          'sptx_guestgroupname': 'Linked Group',
          'sptx_guestemail_hash': email ?? "",
        }];
        
        if (mounted) {
           Navigator.of(context).push(MaterialPageRoute(builder: (_) => GuestMergeScreen(mergesToProcess: mergeData)));
        }
      }
    }
  }

  Future<void> _checkEmailForMerges() async {
    if (user != null && !user!.isAnonymous && user!.email != null) {
      final emailStr = user!.email!.trim().toLowerCase();
      final bytes = utf8.encode(emailStr);
      final digest = sha256.convert(bytes);
      final hashStr = digest.toString();

      final entries = await FirestoreService.getGuestEntriesForEmail(hashStr);
      if (entries.isNotEmpty) {
        for (var entry in entries) {
           await FirestoreService.addPendingMerge(user!.uid, {
             'sptx_guestuid': entry['guestuid'],
             'sptx_guestgroupid': entry['groupid'],
             'sptx_guestgroupname': entry['groupname'],
             'sptx_guestemail_hash': hashStr,
           });
        }
        
        if (mounted) {
           Navigator.of(context).push(MaterialPageRoute(builder: (_) => GuestMergeScreen()));
        }
      }
    }
  }

  Future<void> _evaluateRecurringExpenses() async {
    if (user == null || user!.isAnonymous) return;
    
    try {
      final userDocRef = FirebaseFirestore.instance.collection('users').doc(user!.uid);
      final userDoc = await userDocRef.get();
      if (!userDoc.exists) return;

      Map<String, dynamic> userData = userDoc.data() as Map<String, dynamic>;
      List<dynamic> userTransactions = userData['nkbs_transactions'] ?? [];

      bool hasUpdates = false;
      List<dynamic> updatedUserTransactions = List.from(userTransactions);
      Map<String, List<dynamic>> newTransactionsPerNotebook = {};

      for (int i = 0; i < updatedUserTransactions.length; i++) {
        var tx = updatedUserTransactions[i];
        if (tx['nkbs_is_recurring'] == true && tx['nkbs_last_added_date'] != null) {
          DateTime lastAdded = (tx['nkbs_last_added_date'] as Timestamp).toDate();
          DateTime now = DateTime.now();
          String interval = tx['nkbs_recurring_interval'] ?? 'monthly';
          
          int daysPassed = now.difference(lastAdded).inDays;
          int intervalsMissed = 0;
          
          if (interval == 'daily') {
             intervalsMissed = daysPassed;
          } else if (interval == 'weekly') {
             intervalsMissed = daysPassed ~/ 7;
          } else if (interval == 'monthly') {
             intervalsMissed = (now.year - lastAdded.year) * 12 + now.month - lastAdded.month;
             if (now.day < lastAdded.day) intervalsMissed--;
             if (intervalsMissed < 0) intervalsMissed = 0;
          } else if (interval == 'yearly') {
             intervalsMissed = now.year - lastAdded.year;
             if (now.month < lastAdded.month || (now.month == lastAdded.month && now.day < lastAdded.day)) intervalsMissed--;
             if (intervalsMissed < 0) intervalsMissed = 0;
          }

          if (intervalsMissed > 0) {
            hasUpdates = true;
            updatedUserTransactions[i]['nkbs_last_added_date'] = Timestamp.now();
            
            String notebookUid = tx['nkbs_notebookuid'];
            if (!newTransactionsPerNotebook.containsKey(notebookUid)) {
               newTransactionsPerNotebook[notebookUid] = [];
            }

            for (int j = 1; j <= intervalsMissed; j++) {
               Map<String, dynamic> newTx = Map.from(tx);
               var uuid = Uuid();
               String newTxUuid = uuid.v4();
               int seconds = Timestamp.now().millisecondsSinceEpoch ~/ 1000;
               newTx['nkbs_transactionuuid'] = "$newTxUuid/$notebookUid/$seconds";
               newTx['nkbs_fulldate'] = Timestamp.now(); 
               newTx['nkbs_last_added_date'] = Timestamp.now();
               
               updatedUserTransactions.insert(0, newTx);
               newTransactionsPerNotebook[notebookUid]!.insert(0, newTx);
            }
          }
        }
      }

      if (hasUpdates) {
        await FirebaseFirestore.instance.runTransaction((transaction) async {
          transaction.update(userDocRef, {'nkbs_transactions': updatedUserTransactions});
          
          for (String notebookUid in newTransactionsPerNotebook.keys) {
            final notebookRef = userDocRef.collection('notebooks').doc(notebookUid);
            final notebookDoc = await transaction.get(notebookRef);
            if (notebookDoc.exists) {
               List<dynamic> existingNbTxs = (notebookDoc.data() as Map<String, dynamic>)['nkbs_notebooktransactions'] ?? [];
               List<dynamic> updatedNbTxs = [...newTransactionsPerNotebook[notebookUid]!, ...existingNbTxs];
               
               for (int k = 0; k < updatedNbTxs.length; k++) {
                 var nTx = updatedNbTxs[k];
                 if (nTx['nkbs_is_recurring'] == true) {
                   var match = updatedUserTransactions.firstWhere(
                     (utx) => utx['nkbs_transactionuuid'] == nTx['nkbs_transactionuuid'], 
                     orElse: () => null
                   );
                   if (match != null) {
                     updatedNbTxs[k]['nkbs_last_added_date'] = match['nkbs_last_added_date'];
                   }
                 }
               }
               
               transaction.update(notebookRef, {'nkbs_notebooktransactions': updatedNbTxs});
            }
          }
        });
        print("Recurring expenses evaluated and added!");
      }

    } catch (e) {
      print("Error evaluating recurring expenses: $e");
    }
  }

  void _updateScreens() {
    if (user != null && user!.isAnonymous) {
      screens = [
        NotebooksCollection(),
        Upgrade(),
        Upgrade(isAccountPage: true),
      ];
    } else {
      screens = [
        NotebooksCollection(),
        GroupsCollection(),
        Account(),
      ];
    }
  }

  Widget _buildBottomNav() {
    return Positioned(
      bottom: 16,
      left: 40,
      right: 40,
      child: Container(
        height: 54,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(27),
          border: Border.all(color: Colors.grey.shade300, width: 1.0),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 10,
              offset: Offset(0, 4),
            )
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _buildNavItem(0, Icons.dashboard_rounded, Icons.dashboard_outlined),
            _buildNavItem(1, Icons.people_rounded, Icons.people_outline),
            _buildNavItem(2, Icons.person_rounded, Icons.person_outline),
            _buildActionButton(),
          ],
        ),
      ),
    );
  }

  Widget _buildActionButton() {
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        _showActionMenu();
      },
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: EdgeInsets.all(9),
        decoration: BoxDecoration(
          color: Colors.transparent,
          shape: BoxShape.circle,
        ),
        child: Icon(
          Icons.bolt_rounded,
          color: Colors.black87,
          size: 22,
        ),
      ),
    );
  }

  void _showActionMenu() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          padding: EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                margin: EdgeInsets.only(bottom: 24),
                decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)),
              ),
              ListTile(
                leading: Container(
                  padding: EdgeInsets.all(10),
                  decoration: BoxDecoration(color: Colors.blue.shade50, shape: BoxShape.circle),
                  child: Icon(Icons.dashboard_outlined, color: Colors.blue),
                ),
                title: Text("Create Notebook", style: TextStyle(fontFamily: 'Montserrat_600', fontSize: 16)),
                subtitle: Text("For personal expenses", style: TextStyle(fontFamily: 'Montserrat_400', fontSize: 12, color: Colors.grey)),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(context, MaterialPageRoute(builder: (context) => CreateNotebook()));
                },
              ),
              Divider(height: 16, color: Colors.grey.shade100),
              ListTile(
                leading: Container(
                  padding: EdgeInsets.all(10),
                  decoration: BoxDecoration(color: Colors.purple.shade50, shape: BoxShape.circle),
                  child: Icon(Icons.people_outline, color: Colors.purple),
                ),
                title: Text("Create or Join Group", style: TextStyle(fontFamily: 'Montserrat_600', fontSize: 16)),
                subtitle: Text("For shared expenses", style: TextStyle(fontFamily: 'Montserrat_400', fontSize: 12, color: Colors.grey)),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(context, MaterialPageRoute(builder: (context) => CreateOrJoinGroup()));
                },
              ),
              SizedBox(height: 24),
            ],
          ),
        );
      },
    );
  }

  Widget _buildNavItem(int itemIndex, IconData activeIcon, IconData inactiveIcon) {
    bool isActive = index == itemIndex;
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        setState(() {
          index = itemIndex;
        });
      },
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: Duration(milliseconds: 200),
        padding: EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: isActive ? Colors.grey.shade100 : Colors.transparent,
          shape: BoxShape.circle,
        ),
        child: Icon(
          isActive ? activeIcon : inactiveIcon,
          color: isActive ? Colors.black : Colors.black54,
          size: 24,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Future<bool> _getHasSeenOnboarding() async {
      final prefs = await SharedPreferences.getInstance();
      bool? hasSeenOnboarding = prefs.getBool('hasSeenOnboarding');
      if (hasSeenOnboarding == null) {
        hasSeenOnboarding = false;
      }
      if (!hasSeenOnboarding) {
        prefs.setBool('hasSeenOnboarding', true);
      }
      return hasSeenOnboarding;
    }

    return FutureBuilder(
      future: _getHasSeenOnboarding(),
      builder: (BuildContext context, AsyncSnapshot snapshot) {
        if (snapshot.hasData && snapshot.data) {
          return FlutterCloseAppPage(
            interval: 3,
            condition: index == 0,
            onCloseFailed: () {
              if (index != 0) {
                setState(() {
                  index = 0;
                });
                return;
              }
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                backgroundColor: AppColors.primary,
                content: Text('Press again to exit 🎉', style: TextStyle(color: AppColors.black)),
              ));
            },
            child: Scaffold(
              resizeToAvoidBottomInset: false,
              extendBody: true,
              backgroundColor: AppColors.background,
              appBar: AppBar(
                backgroundColor: AppColors.background,
                elevation: 0,
                scrolledUnderElevation: 0,
                centerTitle: true,
                title: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'MoneyMynd',
                      style: TextStyle(
                        fontFamily: 'Montserrat_400',
                        fontSize: 16.0,
                        color: AppColors.black,
                      ),
                    ),
                    Container(
                        margin: EdgeInsets.only(left: 8.0),
                        height: 48,
                        width: 48,
                        child: Image.asset('assets/images/logo.png')),
                  ],
                ),
              ),
              body: Stack(
                children: [
                  screens[index],
                  _buildBottomNav(),
                ],
              ),
            ),
          );
        } else {
          return const OnboardingPage();
        }
      },
    );
  }
}