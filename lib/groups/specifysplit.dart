import 'dart:core';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_dialogs/dialogs.dart';
import 'package:material_dialogs/widgets/buttons/icon_button.dart';
import 'package:material_dialogs/widgets/buttons/icon_outline_button.dart';
import 'package:moneymynd/groups/groupconstants.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/cupertino.dart';
import 'package:moneymynd/constants.dart';
import 'package:moneymynd/groups/syncwithnotebook.dart';
import 'package:rxdart/rxdart.dart';

class SpecifySplit extends StatefulWidget {
  final String groupid;
  final String amount;
  final String reason;
  final String description;
  final dynamic category;

  SpecifySplit({required this.groupid, required this.amount, required this.reason, required this.category, this.description = ""});

  //const SpecifySplit({super.key});

  @override
  State<SpecifySplit> createState() => _SpecifySplitState();
}

class _SpecifySplitState extends State<SpecifySplit> {
  List<Equal> equal = [];
  List<Payer> payer = [];
  List<Unequal> unequal = [];

  List<Equal> members = [];

  int tabIndex = 0;
  bool toggle = true;

  bool loading = false;

  List<TextEditingController> _controllers = [];

  List<dynamic> directTransactions = [];
  List<dynamic> optimizedTransactions = [];

  String synctransactionid = "";
  String myshare = "";

  List<dynamic> transactions = [];
  List<dynamic> activity = [];
  List<dynamic> grpmembers = [];

  List<dynamic> calcu = [];
  List<dynamic> calcumember = [];

  @override
  void initState() {
    super.initState();
    fetchGroupMembersFromFirestore();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // final args = ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>;
    // fetchMembers(); // Ensure members are fetched after arguments are set
  }

  Future<void> fetchGroupMembersFromFirestore() async {
    try {
      await RetryPolicy.retry(() async {
        await FirebaseFirestore.instance.runTransaction((firebaseTransaction) async {
          DocumentSnapshot groupDocSnapshot = await firebaseTransaction.get(FirebaseFirestore.instance.collection('groups').doc(widget.groupid.toString()));

          final groupdocdata = groupDocSnapshot.data() as Map<String, dynamic>;
          final membersData = groupdocdata['sptx_groupmembers'] as List<dynamic>?;

          if (membersData != null) {
            final uniqueMembersData = [];
            final seenUids = <String>{};
            for (var m in membersData) {
              if (m is Map<String, dynamic>) {
                final uid = m['sptx_groupmemberuid'];
                if (uid != null && !seenUids.contains(uid)) {
                  seenUids.add(uid);
                  uniqueMembersData.add(m);
                }
              }
            }

            final List<Equal> fetchedEqualMembers = uniqueMembersData.map((data) {
              if (data is Map<String, dynamic>) {
                final id = data['sptx_groupmemberuid'];
                final name = data['sptx_groupmemberdisplayname'];
                if (id == null || name == null) {
                  throw Exception("Failed to get member data");
                }
                return Equal(
                  id: data['sptx_groupmemberuid'] as String? ?? 'unknown', // Provide a default value if null
                  name: data['sptx_groupmemberdisplayname'] as String? ?? 'Unnamed', // Provide a default value if null
                );
              } else {
                throw Exception('Invalid member data format');
              }
            }).toList();

            final List<Payer> fetchedPayerMembers = membersData.map((data) {
              if (data is Map<String, dynamic>) {
                final id = data['sptx_groupmemberuid'];
                final name = data['sptx_groupmemberdisplayname'];
                if (id == null || name == null) {
                  throw Exception("Failed to get member data");
                }
                return Payer(
                  id: data['sptx_groupmemberuid'] as String,
                  name: data['sptx_groupmemberdisplayname'] as String,
                );
              } else {
                throw Exception('Invalid member data format');
              }
            }).toList();

            for (int i2 = 0; i2 < fetchedPayerMembers.length; i2++) {
              if (fetchedPayerMembers[i2].id == FirebaseAuth.instance.currentUser!.uid.toString()) {
                fetchedPayerMembers[i2].isSelected = true;
              }
            }

            final List<Unequal> fetchedUnequalMembers = membersData.map((data) {
              if (data is Map<String, dynamic>) {
                final id = data['sptx_groupmemberuid'];
                final name = data['sptx_groupmemberdisplayname'];
                if (id == null || name == null) {
                  throw Exception("Failed to get member data");
                }
                return Unequal(
                  id: data['sptx_groupmemberuid'] as String? ?? 'unknown', // Provide a default value if null
                  name: data['sptx_groupmemberdisplayname'] as String? ?? 'Unnamed', // Provide a default value if null
                );
              } else {
                throw Exception('Invalid member data format');
              }
            }).toList();

            if (mounted) {
              setState(() {
                equal = fetchedEqualMembers;
                payer = fetchedPayerMembers;
                unequal = fetchedUnequalMembers;
                _controllers = List.generate(uniqueMembersData.length, (index) => TextEditingController(text: "0.0"));
              });
            }
          } else {
            throw Exception("Couldn't fetch members data");
          }
        }).then((value) => {
              SnackbarUtils.SimpleSnackBar(context: context, message: "Fetched members successfully !!", backgroundColor: AppColors.primary, textColor: AppColors.black),
            });
      });
    } catch (e) {
      SnackbarUtils.SimpleSnackBar(context: context, message: "Failed to fetch members !!", backgroundColor: AppColors.white, textColor: AppColors.error);
    }
  }

  Future<bool> addEqualTransactions() async {
    if (mounted) {
      setState(() {
        loading = true;
      });
    }

    try {
      await RetryPolicy.retry(() async {
        await FirebaseFirestore.instance.runTransaction((firebaseTransaction) async {
          // PAYER
          final selectedPayer = payer.where((member) => member.isSelected).toList();
          final payerData = selectedPayer.map((member) => member.toMap()).toList();
          final selectedPayerCount = selectedPayer.length;

          if (selectedPayerCount == 0) {
            SnackbarUtils.SimpleSnackBar(context: context, message: "No Payer selected !!", backgroundColor: AppColors.white, textColor: AppColors.error);
            return false;
          }

          // EQUALS
          final selectedEquals = equal.where((member) => member.isSelected).toList();
          final selectedEqualCount = selectedEquals.length;
          final equalData = selectedEquals.map((member) => member.toMap()).toList();

          if (selectedEqualCount == 0) {
            SnackbarUtils.SimpleSnackBar(context: context, message: "No Payee selected !!", backgroundColor: AppColors.white, textColor: AppColors.error);
            return false;
          }

          List<double> divide = distributeAmount(double.parse(widget.amount), selectedEqualCount);

          String transactionid = FirebaseFirestore.instance.collection('groups').doc(widget.groupid.toString()).collection('transactions').doc().id;
          if (mounted)
            setState(() {
              synctransactionid = transactionid;
            });

          final groupDocRef = FirebaseFirestore.instance.collection('groups').doc(widget.groupid.toString());
          final groupDocSnapshot = await firebaseTransaction.get(groupDocRef);

          if (!groupDocSnapshot.exists) {
            throw Exception('Group document does not exist');
          }

          final data = groupDocSnapshot.data() as Map<String, dynamic>;
          if (data['sptx_groupsplittransactions'] == null || data['sptx_groupactivity'] == null || data['sptx_groupmembers'] == null) {
            throw Exception("Required data not loaded");
          }

          List<dynamic> transactionsFromFireStore = data['sptx_groupsplittransactions'];
          List<dynamic> groupActivityFromFirestore = data['sptx_groupactivity'];
          List<dynamic> groupMembersFromFireStore = data['sptx_groupmembers'];

          List<dynamic> individualGroupsList = [];
          List<dynamic> individualActivityList = [];

          for (int i = 0; i < groupMembersFromFireStore.length; i++) {
            if (groupMembersFromFireStore[i]['sptx_membertype'] == 'guest') {
              individualGroupsList.add(null);
              individualActivityList.add(null);
              continue;
            }
            DocumentSnapshot userDoc = await firebaseTransaction.get(FirebaseFirestore.instance.collection('users').doc(groupMembersFromFireStore[i]['sptx_groupmemberuid']));
            if (userDoc.exists) {
              final userData = userDoc.data() as Map<String, dynamic>;
              if (userData['sptx_groups'] == null || userData['sptx_activity'] == null) {
                throw Exception("Required data not present !!");
              }
              List<dynamic> individualGroupsData = userData['sptx_groups'];
              List<dynamic> individualActivityData = userData['sptx_activity'];
              individualGroupsList.add(individualGroupsData);
              individualActivityList.add(individualActivityData);
            } else {
              throw Exception("Unable to fetch certain user data");
            }
          }

          List<dynamic> updatedTransactionsList = transactionsFromFireStore;
          List<dynamic> updatedActivityList = groupActivityFromFirestore;
          List<dynamic> settlementList = [];
          dynamic splitmap = {};

          for (int i = 0; i < selectedEqualCount; i++) {
            splitmap[equalData[i]['id']] = divide[i].toString();
            if (payerData[0]['id'] == equalData[i]['id']) {
              if (payerData[0]['id'] == FirebaseAuth.instance.currentUser?.uid.toString())
                setState(() {
                  myshare = divide[i].toString();
                });
            } else {
              dynamic transactionData = {
                "sptx_groupsplitactivityid": transactionid,
                "sptx_paykorecheuid": payerData[0]['id'],
                "sptx_paykorechename": payerData[0]['name'],
                "sptx_returnkorbeuid": equalData[i]['id'],
                "sptx_returnkorbename": equalData[i]['name'],
                "sptx_thistransactionamount": divide[i].toString(),
              };
              dynamic settlementEntry = {
                "sptx_returnkorbeuid": equalData[i]['id'],
                "sptx_returnkorbename": equalData[i]['name'],
                "sptx_returnamount": divide[i].toString(),
              };
              updatedTransactionsList.add(transactionData);
              settlementList.add(settlementEntry);
            }
          }

          dynamic userActivityEntry = {
            "sptx_groupsplitactivityid": transactionid,
            "sptx_groupsplittimestamp": Timestamp.now(),
            "sptx_paykorecheuid": payerData[0]['id'],
            "sptx_paykorechename": payerData[0]['name'],
            "sptx_splittotalamount": widget.amount.toString(),
            "sptx_splitreason": widget.reason,
            "sptx_splitdescription": widget.description,
            "sptx_splitcategory": widget.category,
            "sptx_splitmap": splitmap,
            "sptx_activitytype": "pay",
            "sptx_groupidforactivity": widget.groupid,
            "sptx_issync": false,
            "sptx_syncdetails": {},
          };
          updatedActivityList.add(userActivityEntry);

          firebaseTransaction.set(
            FirebaseFirestore.instance.collection('groups').doc(widget.groupid.toString()).collection('transactions').doc(transactionid),
            {
              "sptx_groupsplitactivityid": transactionid,
              "sptx_groupsplittimestamp": Timestamp.now(),
              "sptx_paykorecheuid": payerData[0]['id'],
              "sptx_paykorechename": payerData[0]['name'],
              "sptx_splittotalamount": widget.amount,
              "sptx_splitreason": widget.reason,
              "sptx_splitdescription": widget.description,
              "sptx_activitytype": "pay",
              "sptx_splitcategory": widget.category,
              "sptx_splitmap": splitmap,
              "sptx_splithistory": [
                {
                  "sptx_historyamount": widget.amount,
                  "sptx_historyreason": widget.reason,
                  "sptx_historydescription": widget.description,
                  "sptx_paykorecheuid": payerData[0]['id'],
                  "sptx_paykorechename": payerData[0]['name'],
                  "sptx_splitsellementlist": settlementList,
                  "spltx_splittime": Timestamp.now(),
                }
              ],
            },
          );

          firebaseTransaction.update(
            FirebaseFirestore.instance.collection('groups').doc(widget.groupid),
            {
              "sptx_groupsplittransactions": updatedTransactionsList,
              "sptx_groupactivity": updatedActivityList,
            },
          );

          // Update each group member's activity and group delta
          for (int i = 0; i < groupMembersFromFireStore.length; i++) {
            if (groupMembersFromFireStore[i]['sptx_membertype'] == 'guest') {
              continue;
            }
            double groupDelta = 0.0;
            individualActivityList[i].add(userActivityEntry);

            for (int j = 0; j < updatedTransactionsList.length; j++) {
              if (updatedTransactionsList[j]['sptx_paykorecheuid'] == groupMembersFromFireStore[i]['sptx_groupmemberuid']) {
                groupDelta += double.parse(updatedTransactionsList[j]['sptx_thistransactionamount']);
              }
              if (updatedTransactionsList[j]['sptx_returnkorbeuid'] == groupMembersFromFireStore[i]['sptx_groupmemberuid']) {
                groupDelta -= double.parse(updatedTransactionsList[j]['sptx_thistransactionamount']);
              }
            }

            double totalIndividualDelta = 0.0;

            for (var j = 0; j < individualGroupsList[i].length; j++) {
              if (individualGroupsList[i][j]['sptx_groupuid'] == widget.groupid) {
                individualGroupsList[i][j]['sptx_groupdelta'] = (groupDelta);
                totalIndividualDelta += (groupDelta);
              } else {
                if (individualGroupsList[i][j]['sptx_groupdelta'] == null) {
                  throw Exception("Required data not found");
                } else {
                  totalIndividualDelta += (individualGroupsList[i][j]['sptx_groupdelta']);
                }
              }
            }

            firebaseTransaction.update(
              FirebaseFirestore.instance.collection('users').doc(groupMembersFromFireStore[i]['sptx_groupmemberuid']),
              {
                "sptx_groups": individualGroupsList[i],
                "sptx_delta": totalIndividualDelta,
                "sptx_activity": individualActivityList[i],
              },
            );
          }
        }).then((value) => {
              SnackbarUtils.SimpleSnackBar(context: context, message: "Added Activity successfully !!", backgroundColor: AppColors.primary, textColor: AppColors.black),
              //Navigator.pop(context),
            });
      });
      return true;
    } catch (e) {
      SnackbarUtils.SimpleSnackBar(context: context, message: "Failed to add activity !!", backgroundColor: AppColors.white, textColor: AppColors.error);
      setState(() {
        synctransactionid = "";
      });
      return false;
    } finally {
      if (mounted) {
        setState(() {
          loading = false;
        });
      }
    }
  }

  Future<bool> addUnequalTransactions() async {
    if (mounted) {
      setState(() {
        loading = true;
      });
    }

    try {
      await RetryPolicy.retry(() async {
        await FirebaseFirestore.instance.runTransaction((firebaseTransaction) async {
          // PAYER
          final selectedPayer = payer.where((member) => member.isSelected).toList();
          final payerData = selectedPayer.map((member) => member.toMap()).toList();
          final selectedPayerCount = selectedPayer.length;

          if (selectedPayerCount == 0) {
            SnackbarUtils.SimpleSnackBar(context: context, message: "No Payer selected !!", backgroundColor: AppColors.white, textColor: AppColors.error);
            return false;
          }

          // UNEQUALS
          final selectedUnequals = unequal.where((member) => (member.amount != "0.0" && member.amount != "")).toList();
          final selectedUnequalCount = selectedUnequals.length;
          final unequalData = selectedUnequals.map((member) => member.toMap()).toList();

          if (selectedUnequalCount == 0) {
            SnackbarUtils.SimpleSnackBar(context: context, message: "No Payee selected !!", backgroundColor: AppColors.white, textColor: AppColors.error);
            return false;
          }

          RegExp regex = RegExp(r'^[1-9][0-9]*(\.[0-9]{1,2})?$');

          double sum = 0.0;
          for (int i = 0; i < selectedUnequalCount; i++) {
            if (!regex.hasMatch(unequalData[i]['amount'])) {
              SnackbarUtils.SimpleSnackBar(context: context, message: "Invalid amount entered !!", backgroundColor: AppColors.white, textColor: AppColors.error);
              return false;
            }
            sum += double.parse(unequalData[i]['amount']);
          }

          if (sum != double.parse(widget.amount)) {
            SnackbarUtils.SimpleSnackBar(context: context, message: "Amounts do not add up to the total !!", backgroundColor: AppColors.white, textColor: AppColors.error);
            return false;
          }

          // List<double> divide = distributeAmount(double.parse(widget.amount), selectedUnequalCount);

          String transactionid = FirebaseFirestore.instance.collection('groups').doc(widget.groupid.toString()).collection('transactions').doc().id;
          if (mounted)
            setState(() {
              synctransactionid = transactionid;
            });

          // Fetch group document
          final groupDocRef = FirebaseFirestore.instance.collection('groups').doc(widget.groupid.toString());
          final groupDocSnapshot = await firebaseTransaction.get(groupDocRef);

          if (!groupDocSnapshot.exists) {
            throw Exception('Group document does not exist');
          }

          final data = groupDocSnapshot.data() as Map<String, dynamic>;

          if (data['sptx_groupsplittransactions'] == null || data['sptx_groupactivity'] == null || data['sptx_groupmembers'] == null) {
            throw Exception("Required data not loaded");
          }

          List<dynamic> transactionsFromFireStore = data['sptx_groupsplittransactions'];
          List<dynamic> groupActivityFromFirestore = data['sptx_groupactivity'];
          List<dynamic> groupMembersFromFireStore = data['sptx_groupmembers'];

          List<dynamic> individualGroupsList = [];
          List<dynamic> individualActivityList = [];

          for (int i = 0; i < groupMembersFromFireStore.length; i++) {
            if (groupMembersFromFireStore[i]['sptx_membertype'] == 'guest') {
              individualGroupsList.add(null);
              individualActivityList.add(null);
              continue;
            }
            DocumentSnapshot userDoc = await firebaseTransaction.get(FirebaseFirestore.instance.collection('users').doc(groupMembersFromFireStore[i]['sptx_groupmemberuid']));
            if (userDoc.exists) {
              final userData = userDoc.data() as Map<String, dynamic>;
              if (userData['sptx_groups'] == null || userData['sptx_activity'] == null) {
                throw Exception("Required data not present !!");
              }
              List<dynamic> individualGroupsData = userData['sptx_groups'];
              List<dynamic> individualActivityData = userData['sptx_activity'];
              individualGroupsList.add(individualGroupsData);
              individualActivityList.add(individualActivityData);
            } else {
              throw Exception("Unable to fetch certain user data");
            }
          }

          List<dynamic> updatedTransactionsList = transactionsFromFireStore;
          List<dynamic> updatedActivityList = groupActivityFromFirestore;
          List<dynamic> settlementList = [];
          dynamic splitmap = {};

          for (int i = 0; i < selectedUnequalCount; i++) {
            splitmap[unequalData[i]['id']] = unequalData[i]['amount'].toString();
            if (payerData[0]['id'] == unequalData[i]['id']) {
              if (payerData[0]['id'] == FirebaseAuth.instance.currentUser?.uid.toString())
                setState(() {
                  myshare = unequalData[i]['amount'].toString();
                });
            } else {
              dynamic transactionData = {
                "sptx_groupsplitactivityid": transactionid,
                "sptx_paykorecheuid": payerData[0]['id'],
                "sptx_paykorechename": payerData[0]['name'],
                "sptx_returnkorbeuid": unequalData[i]['id'],
                "sptx_returnkorbename": unequalData[i]['name'],
                "sptx_thistransactionamount": unequalData[i]['amount'].toString(),
              };
              dynamic settlementEntry = {
                "sptx_returnkorbeuid": unequalData[i]['id'],
                "sptx_returnkorbename": unequalData[i]['name'],
                "sptx_returnamount": unequalData[i]['amount'].toString(),
              };
              updatedTransactionsList.add(transactionData);
              settlementList.add(settlementEntry);
            }
          }

          dynamic userActivityEntry = {
            "sptx_groupsplitactivityid": transactionid,
            "sptx_groupsplittimestamp": Timestamp.now(),
            "sptx_paykorecheuid": payerData[0]['id'],
            "sptx_paykorechename": payerData[0]['name'],
            "sptx_splittotalamount": widget.amount.toString(),
            "sptx_splitreason": widget.reason,
            "sptx_splitdescription": widget.description,
            "sptx_splitcategory": widget.category,
            "sptx_splitmap": splitmap,
            "sptx_activitytype": "pay",
            "sptx_groupidforactivity": widget.groupid,
            "sptx_issync": false,
            "sptx_syncdetails": {},
          };
          updatedActivityList.add(userActivityEntry);

          firebaseTransaction.set(
            FirebaseFirestore.instance.collection('groups').doc(widget.groupid.toString()).collection('transactions').doc(transactionid),
            {
              "sptx_groupsplitactivityid": transactionid,
              "sptx_groupsplittimestamp": Timestamp.now(),
              "sptx_paykorecheuid": payerData[0]['id'],
              "sptx_paykorechename": payerData[0]['name'],
              "sptx_splittotalamount": widget.amount,
              "sptx_splitreason": widget.reason,
              "sptx_splitdescription": widget.description,
              "sptx_activitytype": "pay",
              "sptx_splitcategory": widget.category,
              "sptx_splitmap": splitmap,
              "sptx_splithistory": [
                {
                  "sptx_historyamount": widget.amount,
                  "sptx_historyreason": widget.reason,
                  "sptx_historydescription": widget.description,
                  "sptx_paykorecheuid": payerData[0]['id'],
                  "sptx_paykorechename": payerData[0]['name'],
                  "sptx_splitsellementlist": settlementList,
                  "spltx_splittime": Timestamp.now(),
                }
              ],
            },
          );

          firebaseTransaction.update(
            FirebaseFirestore.instance.collection('groups').doc(widget.groupid),
            {
              "sptx_groupsplittransactions": updatedTransactionsList,
              "sptx_groupactivity": updatedActivityList,
            },
          );

          // Update each group member's activity and group delta
          for (int i = 0; i < groupMembersFromFireStore.length; i++) {
            if (groupMembersFromFireStore[i]['sptx_membertype'] == 'guest') {
              continue;
            }
            double groupDelta = 0.0;
            individualActivityList[i].add(userActivityEntry);

            for (int j = 0; j < updatedTransactionsList.length; j++) {
              if (updatedTransactionsList[j]['sptx_paykorecheuid'] == groupMembersFromFireStore[i]['sptx_groupmemberuid']) {
                groupDelta += double.parse(updatedTransactionsList[j]['sptx_thistransactionamount']);
              }
              if (updatedTransactionsList[j]['sptx_returnkorbeuid'] == groupMembersFromFireStore[i]['sptx_groupmemberuid']) {
                groupDelta -= double.parse(updatedTransactionsList[j]['sptx_thistransactionamount']);
              }
            }

            double totalIndividualDelta = 0.0;

            for (var j = 0; j < individualGroupsList[i].length; j++) {
              if (individualGroupsList[i][j]['sptx_groupuid'] == widget.groupid) {
                //print(groupDelta);
                individualGroupsList[i][j]['sptx_groupdelta'] = (groupDelta);
                totalIndividualDelta += (groupDelta);
              } else {
                if (individualGroupsList[i][j]['sptx_groupdelta'] == null) {
                  throw Exception("Required data not found");
                } else {
                  totalIndividualDelta += (individualGroupsList[i][j]['sptx_groupdelta']);
                }
              }
            }

            firebaseTransaction.update(
              FirebaseFirestore.instance.collection('users').doc(groupMembersFromFireStore[i]['sptx_groupmemberuid']),
              {
                "sptx_groups": individualGroupsList[i],
                "sptx_delta": totalIndividualDelta,
                "sptx_activity": individualActivityList[i],
              },
            );
          }
        }).then((value) => {
              SnackbarUtils.SimpleSnackBar(context: context, message: "Added activity successfully !!", backgroundColor: AppColors.primary, textColor: AppColors.black),
              //Navigator.pop(context),
            });
      });
      //showSnackBar('Success', widget.oldTransactionId == "" ? "Transaction registered successfully" : "Transaction updated successfully", ContentType.success);

      return true;
    } catch (e) {
      SnackbarUtils.SimpleSnackBar(context: context, message: "Could not register Activity !!", backgroundColor: AppColors.white, textColor: AppColors.error);
      setState(() {
        synctransactionid = "";
      });
      return false;
    } finally {
      if (mounted) {
        setState(() {
          loading = false;
        });
      }
    }
  }

  /* Future<void> updateUserDelta(dynamic member, List<dynamic> newTransactions) async {
    double val = 0.0;
    for (var transaction in newTransactions) {
      if (transaction['payerUid'] == member['uid']) {
        val += double.parse(transaction['amount']);
      }
      if (transaction['payeeUid'] == member['uid']) {
        val -= double.parse(transaction['amount']);
      }
    }

    try {
      DocumentSnapshot doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(member['uid'])
          .get();
      if (!doc.exists) {
        print('User document does not exist');
        return;
      }

      final data = doc.data() as Map<String, dynamic>;
      List<dynamic> groups = data['groups'] ?? [];
      double totalDelta = 0.0;

      for (var group in groups) {
        if (group['groupuid'] == widget.groupid) {
          group['groupdelta'] = val;
        }
        totalDelta += group['groupdelta'];
      }

      await FirebaseFirestore.instance
          .collection('users')
          .doc(member['uid'])
          .update({
        "groups": groups,
        "delta": totalDelta,
      });
    } catch (error) {
      print('Failed to update user delta: $error');
      showSnackBar("Snap !!", 'Failed to update user delta: $error', ContentType.failure);
    }
  }
*/

  Future<void> syncTransactionWithNotebookDialog(String amount, String reason, String description, String groupname) async {
    Dialogs.materialDialog(msg: 'Do you wan\'t to sync this transaction with any notebook ?', title: "Sync With Notebook!!", color: Colors.white, context: context, dialogWidth: kIsWeb ? 0.3 : null, onClose: (value) => print("returned value is '$value'"), actions: [
      IconsOutlineButton(
        onPressed: () {
          Navigator.of(context).pop();
          Navigator.of(context).pop();
        },
        text: 'Cancel',
        iconData: Icons.cancel_outlined,
        textStyle: TextStyle(color: Colors.grey),
        iconColor: Colors.grey,
      ),
      IconsButton(
        onPressed: () {
          Navigator.of(context).pop();
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (context) => SyncWithNotebook(
                myshare: amount,
                reason: reason,
                description: description,
                groupuid: widget.groupid,
                groupname: groupname,
                grouptransaction: synctransactionid,
              ),
            ),
          );
        },
        text: "Sync",
        iconData: Icons.sync_rounded,
        color: AppColors.primary,
        textStyle: TextStyle(color: Colors.white),
        iconColor: Colors.white,
      ),
    ]);
  }

  @override
  void dispose() {
    for (var controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder(
        stream: _combinestreams(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return ErrorSnapshotPage();
          }

          if (snapshot.connectionState == ConnectionState.waiting) {
            return ConnectingPage();
          }

          if (snapshot.hasData) {
            if ((snapshot.data?['groupdata'] == null) || (snapshot.data?['userdata'] == null)) {
              return SomethingNullPage();
            }

            final groupdata = snapshot.data?['groupdata'] as Map<String, dynamic>;
            final userdata = snapshot.data?['userdata'] as Map<String, dynamic>;

            if (groupdata['sptx_groupname'] == null) {
              return SomethingNullPage();
            }
            String syncgroupname = groupdata['sptx_groupname'] ?? "";

            List<dynamic> nicknames = userdata['sptx_nicknames'];

            return GestureDetector(
              onTap: () {
                FocusScopeNode currentFocus = FocusScope.of(context);
                if (!currentFocus.hasPrimaryFocus) {
                  currentFocus.unfocus();
                }
              },
              child: Scaffold(
                  // appBar: AppBar(),
                  backgroundColor: AppColors.background,
                  body: loading
                      ? Center(
                          child: CircularProgressIndicator(
                          color: AppColors.black,
                        ))
                      : SingleChildScrollView(
                          child: Container(
                            height: (MediaQuery.of(context).size.height - 64),
                            // color: Colors.white,
                            margin: EdgeInsets.only(top: 16.0),
                            // height: (MediaQuery.of(context).size.height - 128),
                            // color: Colors.white,
                            padding: EdgeInsets.only(left: 16.0, right: 16.0, top: 48.0),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Specify',
                                  style: TextStyle(
                                    fontSize: 20.0,
                                    fontFamily: 'Montserrat_600',
                                    color: AppColors.black,
                                  ),
                                ),
                                Text(
                                  'Split',
                                  style: TextStyle(
                                    fontSize: 20.0,
                                    fontFamily: 'Montserrat_600',
                                    color: AppColors.black,
                                  ),
                                ),
                                SizedBox(
                                  height: 24.0,
                                ),
                                Row(
                                  children: [
                                    Text(
                                      'Amount : ',
                                      style: TextStyle(fontSize: 12.8, color: AppColors.black, fontFamily: "Montserrat_400"),
                                    ),
                                    Text(
                                      '₹ ${widget.amount}',
                                      style: TextStyle(fontSize: 12.8, color: AppColors.black, fontFamily: "Montserrat_600"),
                                    ),
                                  ],
                                ),
                                SizedBox(
                                  height: 8.0,
                                ),
                                Text(
                                  'Reason : ${widget.reason}',
                                  style: TextStyle(fontSize: 12.8, color: AppColors.black, fontFamily: "Montserrat_400"),
                                ),
                                SizedBox(
                                  height: 8.0,
                                ),
                                Text(
                                  'Description : ${widget.description}',
                                  style: TextStyle(fontSize: 12.8, color: AppColors.black, fontFamily: "Montserrat_400"),
                                ),
                                SizedBox(
                                  height: 16.0,
                                ),
                                Text(
                                  'Select Payer',
                                  style: TextStyle(fontSize: 12.8, color: AppColors.black, fontFamily: "Montserrat_600"),
                                ),
                                SizedBox(
                                  height: 48.0,
                                  child: Container(
                                    margin: EdgeInsets.only(top: 16.0),
                                    child: ListView.separated(
                                      scrollDirection: Axis.horizontal,
                                      itemCount: equal.length,
                                      itemBuilder: (BuildContext context, int index) {
                                        return InkWell(
                                          onTap: () {
                                            for (int i = 0; i < payer.length; i++) {
                                              if (mounted) {
                                                setState(() {
                                                  payer[i].isSelected = false;
                                                });
                                              }
                                            }
                                            if (mounted) {
                                              setState(() {
                                                payer[index].isSelected = true;
                                              });
                                            }
                                          },
                                          child: Container(
                                            // width: 56,
                                            height: 16,
                                            // margin: EdgeInsets.only(right: 16.0),
                                            padding: EdgeInsets.symmetric(horizontal: 12.0),
                                            decoration: BoxDecoration(color: payer[index].isSelected ? AppColors.black : AppColors.background, borderRadius: BorderRadius.circular(16.0), border: Border.all(color: AppColors.black, width: 0.5)),
                                            child: Center(
                                              child: Text(
                                                '${revealNickName(payer[index].id, payer[index].name, nicknames, true)}',
                                                style: TextStyle(
                                                  color: payer[index].isSelected ? AppColors.background : AppColors.black,
                                                  fontFamily: 'Montserrat_400',
                                                  fontSize: 12.8,
                                                ),
                                              ),
                                            ),
                                          ),
                                        );
                                      },
                                      separatorBuilder: (BuildContext context, int index) {
                                        return SizedBox(
                                          width: 8.0,
                                        );
                                      },
                                    ),
                                  ),
                                ),
                                SizedBox(
                                  height: 16.0,
                                ),
                                Text(
                                  'Adjust Split',
                                  style: TextStyle(fontSize: 12.8, color: AppColors.black, fontFamily: "Montserrat_600"),
                                ),
                                SizedBox(
                                  height: 12.0,
                                ),
                                Row(
                                  children: [
                                    Expanded(
                                        child: InkWell(
                                      onTap: () {
                                        if (mounted) {
                                          setState(() {
                                            toggle = true;
                                          });
                                        }
                                      },
                                      child: Container(
                                          padding: EdgeInsets.only(top: 16.0, bottom: 16.0),
                                          decoration: BoxDecoration(
                                            border: toggle
                                                ? Border(
                                                    bottom: BorderSide(
                                                      color: AppColors.black,
                                                      width: 3.0,
                                                    ),
                                                  )
                                                : Border(),
                                          ),
                                          child: Center(
                                            child: Text(
                                              'Equally',
                                              style: TextStyle(color: AppColors.black, fontFamily: 'Montserrat_400', fontSize: 12.8),
                                            ),
                                          )),
                                    )),
                                    Expanded(
                                        child: InkWell(
                                      onTap: () {
                                        if (mounted) {
                                          setState(() {
                                            toggle = false;
                                          });
                                        }
                                        FocusScopeNode currentFocus = FocusScope.of(context);
                                        if (!currentFocus.hasPrimaryFocus) {
                                          currentFocus.unfocus();
                                        }
                                      },
                                      child: Container(
                                          padding: EdgeInsets.only(top: 16.0, bottom: 16.0),
                                          decoration: BoxDecoration(
                                            // borderRadius: BorderRadius.circular(8),
                                            border: (!toggle)
                                                ? Border(
                                                    bottom: BorderSide(
                                                      color: AppColors.black,
                                                      width: 3.0,
                                                    ),
                                                  )
                                                : Border(),
                                          ),
                                          child: Center(
                                            child: Text(
                                              'Un-Equally',
                                              style: TextStyle(color: AppColors.black, fontFamily: 'Montserrat_400', fontSize: 12.8),
                                            ),
                                          )),
                                    )),
                                  ],
                                ),
                                SizedBox(
                                  height: 8.0,
                                ),
                                if (toggle)
                                  ListView.separated(
                                    padding: const EdgeInsets.only(top: 8.0),
                                    shrinkWrap: true,
                                    physics: NeverScrollableScrollPhysics(),
                                    itemCount: equal.length,
                                    itemBuilder: (context, index) {
                                      // var doc = listData[index];
                                      // print(doc.toString());
                                      return Container(
                                        height: 36,
                                        decoration: BoxDecoration(
                                          // color: Colors.white,
                                          borderRadius: BorderRadius.circular(4.0),
                                        ),
                                        // padding: EdgeInsets.symmetric(horizontal: 8.0, vertical: 8.0),
                                        child: Container(
                                            padding: EdgeInsets.only(top: 4.0, right: 8.0, bottom: 4.0, left: 8.0),
                                            height: 24,
                                            child: Row(
                                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                              children: [
                                                Text(
                                                  '${revealNickName(equal[index].id, equal[index].name, nicknames, true)}',
                                                  style: TextStyle(
                                                    color: AppColors.black,
                                                    fontFamily: 'Montserrat_500',
                                                    fontSize: 14,
                                                  ),
                                                ),
                                                Checkbox(
                                                  value: equal[index].isSelected,
                                                  onChanged: (bool? value) {
                                                    if (mounted) {
                                                      setState(() {
                                                        equal[index].isSelected = value!;
                                                      });
                                                    }
                                                    // print(checkbox[index]);
                                                  },
                                                  checkColor: Colors.white,
                                                  activeColor: AppColors.black,
                                                ),
                                              ],
                                            )),
                                      );
                                    },
                                    separatorBuilder: (BuildContext context, int index) {
                                      return SizedBox(
                                        height: 4.0,
                                      );
                                    },
                                  ),
                                if (!toggle)
                                  ListView.separated(
                                    padding: const EdgeInsets.only(top: 8.0),
                                    shrinkWrap: true,
                                    physics: NeverScrollableScrollPhysics(),
                                    itemCount: unequal.length,
                                    itemBuilder: (context, index) {
                                      // var doc = listData[index];
                                      // print(doc.toString());
                                      return Container(
                                        height: 36,
                                        decoration: BoxDecoration(
                                          // color: Colors.white,
                                          borderRadius: BorderRadius.circular(4.0),
                                        ),
                                        // padding: EdgeInsets.symmetric(horizontal: 8.0, vertical: 8.0),
                                        child: Container(
                                            padding: EdgeInsets.only(top: 4.0, right: 8.0, bottom: 4.0, left: 8.0),
                                            height: 24,
                                            child: Row(
                                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                              children: [
                                                Text(
                                                  '${revealNickName(unequal[index].id, unequal[index].name, nicknames, true)}',
                                                  style: TextStyle(
                                                    color: AppColors.black,
                                                    fontFamily: 'Montserrat_500',
                                                    fontSize: 14.0,
                                                  ),
                                                ),
                                                Container(
                                                  width: 64.0,
                                                  // color: Colors.white,
                                                  child: TextField(
                                                    cursorColor: AppColors.black,
                                                    textAlign: TextAlign.center,
                                                    controller: _controllers[index],
                                                    keyboardType: TextInputType.number,
                                                    onChanged: (value) {
                                                      unequal[index] = Unequal(
                                                        id: unequal[index].id,
                                                        name: unequal[index].name,
                                                        amount: _controllers[index].text.trim().toString(),
                                                      );
                                                    },
                                                    style: TextStyle(fontFamily: "Montserrat_400", color: Theme.of(context).colorScheme.onSurfaceVariant),
                                                  ),
                                                ),
                                              ],
                                            )),
                                      );
                                    },
                                    separatorBuilder: (BuildContext context, int index) {
                                      return SizedBox(
                                        height: 4.0,
                                      );
                                    },
                                  ),
                                Container(
                                  margin: EdgeInsets.only(top: 24.0),
                                  child: InkWell(
                                    onTap: () async {
                                      if (toggle) {
                                        await addEqualTransactions().then((ans) async {
                                          if (ans) {
                                            SnackbarUtils.AwesomeSnackBar(context: context, title: "Success !!", message: "Added activity successfully !!", contentType: ContentType.success);
                                            try {
                                              generateDebtListFromTheListOfTransactions(widget.groupid).then((response) async {
                                                if (response) {
                                                  SnackbarUtils.SimpleSnackBar(context: context, message: "Debt list generated successfully !!", backgroundColor: AppColors.black, textColor: AppColors.white);
                                                } else {
                                                  SnackbarUtils.SimpleSnackBar(context: context, message: "Failed to generate debt list !!", backgroundColor: AppColors.white, textColor: AppColors.error);
                                                }
                                              });
                                              if (myshare != "" && myshare != "0.0") {
                                                await syncTransactionWithNotebookDialog(myshare, widget.reason, widget.description, syncgroupname);
                                              } else {
                                                Navigator.pop(context);
                                                Navigator.pop(context);
                                              }
                                            } catch (error) {
                                              SnackbarUtils.SimpleSnackBar(context: context, message: "Failed to generate debt list !!", backgroundColor: AppColors.white, textColor: AppColors.error);
                                              Navigator.pop(context);
                                              Navigator.pop(context);
                                            }
                                          } else {
                                            SnackbarUtils.AwesomeSnackBar(context: context, title: "Snap !!", message: "Failed to add new activity !!", contentType: ContentType.failure);
                                          }
                                        });
                                      } else {
                                        await addUnequalTransactions().then((ans) async {
                                          if (ans) {
                                            SnackbarUtils.AwesomeSnackBar(context: context, title: "Success !!", message: "Added activity successfully !!", contentType: ContentType.success);
                                            try {
                                              generateDebtListFromTheListOfTransactions(widget.groupid).then((response) async {
                                                if (response) {
                                                  SnackbarUtils.SimpleSnackBar(context: context, message: "Debt list generated successfully !!", backgroundColor: AppColors.black, textColor: AppColors.white);
                                                } else {
                                                  SnackbarUtils.SimpleSnackBar(context: context, message: "Failed to generate debt list !!", backgroundColor: AppColors.white, textColor: AppColors.error);
                                                }
                                              });
                                              if (myshare != "" && myshare != "0.0") {
                                                await syncTransactionWithNotebookDialog(myshare, widget.reason, widget.description, syncgroupname);
                                              } else {
                                                Navigator.pop(context);
                                                Navigator.pop(context);
                                              }
                                            } catch (error) {
                                              SnackbarUtils.SimpleSnackBar(context: context, message: "Failed to generate debt list !!", backgroundColor: AppColors.white, textColor: AppColors.error);
                                              Navigator.pop(context);
                                              Navigator.pop(context);
                                            }
                                          } else {
                                            SnackbarUtils.AwesomeSnackBar(context: context, title: "Snap !!", message: "Failed to add new activity !!", contentType: ContentType.failure);
                                          }
                                        });
                                      }

                                      // already used
                                      //generateDebtListFromTheListOfTransactions();

                                      // _categoryController.clear();
                                      // _nameController.clear();
                                      // _descriptionController.clear();
                                    },
                                    child: Container(
                                      height: 56,
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(8.0),
                                        color: AppColors.black,
                                      ),
                                      child: Center(
                                        child: Text(
                                          'Submit',
                                          style: TextStyle(fontSize: 16.0, fontFamily: 'Montserrat_600', color: Colors.white),
                                        ),
                                      ),
                                    ),
                                  ),
                                )
                              ],
                            ),
                          ),
                        )),
            );
          }

          return LoadingPage();
        });
  }

  Stream<Map<String, dynamic>> _combinestreams() {
    final groupstream = FirebaseFirestore.instance.collection("groups").doc(widget.groupid).snapshots();
    final userstream = FirebaseFirestore.instance.collection("users").doc(FirebaseAuth.instance.currentUser?.uid.toString()).snapshots();
    return Rx.combineLatest2<DocumentSnapshot<Map<String, dynamic>>, DocumentSnapshot<Map<String, dynamic>>, Map<String, dynamic>>(
      groupstream,
      userstream,
      (DocumentSnapshot<Map<String, dynamic>> groupSnapshot, DocumentSnapshot<Map<String, dynamic>> userSnapshot) {
        // Extract data from the snapshots
        final groupdata = groupSnapshot.data();
        final userdata = userSnapshot.data();

        // Combine the data
        return {
          'groupdata': groupdata,
          'userdata': userdata,
        };
      },
    );
  }
}

