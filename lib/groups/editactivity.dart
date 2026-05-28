import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:moneymynd/constants.dart';
import 'package:moneymynd/groups/groupconstants.dart';
import 'package:rxdart/rxdart.dart';

class EditActivity extends StatefulWidget {
  final String groupid;
  final String previoustransactionid;
  final String transactiontype;

  EditActivity({
    required this.groupid,
    required this.previoustransactionid,
    required this.transactiontype,
  });

  //const EditActivity({super.key});

  @override
  State<EditActivity> createState() => _EditActivityState();
}

class _EditActivityState extends State<EditActivity> {
  List<Equal> equal = [];
  List<Payer> payer = [];
  List<Unequal> unequal = [];

  bool toggle = true;
  bool _loading = false;
  String myshare = "";

  List<Category> _categorylist = [];

  var selectedCategoryDetails = {};

  List<TextEditingController> _controllers = [];

  TextEditingController _amountController = new TextEditingController();
  TextEditingController _reasonController = new TextEditingController();
  TextEditingController _descriptionController = new TextEditingController();

  Future<void> fetchCategories() async {
    try {
      await RetryPolicy.retry(() async {
        await FirebaseFirestore.instance.runTransaction((firebaseTransaction) async {
          DocumentSnapshot groupDocSnapshot = await firebaseTransaction.get(FirebaseFirestore.instance.collection('groups').doc(widget.groupid.toString()));

          final groupdocdata = groupDocSnapshot.data() as Map<String, dynamic>;
          final categoryData = groupdocdata['sptx_groupcategories'] as List<dynamic>?;
          if (categoryData != null) {
            final List<Category> fetchedCategories = categoryData.map((data) {
              if (data is Map<String, dynamic>) {
                final name = data['name'];
                final emoji = data['icon'];
                if (name == null || emoji == null) {
                  throw Exception("Failed to get member data");
                }
                return Category(
                  name: data['name'] as String,
                  emoji: data['icon'] as String,
                );
              } else {
                throw Exception('Invalid member data format');
              }
            }).toList();

            fetchedCategories[0].isSelected = true;

            if (mounted) {
              setState(() {
                _categorylist = fetchedCategories;
                selectedCategoryDetails = {
                  "name": fetchedCategories[0].name,
                  "emoji": fetchedCategories[0].emoji,
                };
              });
            }
          }
        }).then((value) => {
              SnackbarUtils.SimpleSnackBar(context: context, message: "Successfully fetched categories !!", backgroundColor: AppColors.primary, textColor: AppColors.black),
            });
      });
    } catch (e) {
      SnackbarUtils.SimpleSnackBar(context: context, message: "Failed to fetch categories !!", backgroundColor: AppColors.white, textColor: AppColors.error);
    }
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
              SnackbarUtils.SimpleSnackBar(context: context, message: "Sync successful !!", backgroundColor: AppColors.primary, textColor: AppColors.black),
            });
      });
    } catch (e) {
      SnackbarUtils.SimpleSnackBar(context: context, message: "Failed to fetch members !!", backgroundColor: AppColors.white, textColor: AppColors.error);
    }
  }

  Future<bool> updateEqualActivity(String amount, String reason, String description, dynamic category) async {
    if (mounted) {
      setState(() {
        _loading = true;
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

          List<double> divide = distributeAmount(double.parse(amount), selectedEqualCount);
          String transactionid = widget.previoustransactionid; //FirebaseFirestore.instance.collection('groups').doc(widget.groupid.toString()).collection('transactions').doc().id;

          // Fetch group document
          final groupDocRef = FirebaseFirestore.instance.collection('groups').doc(widget.groupid.toString());
          final groupDocSnapshot = await firebaseTransaction.get(groupDocRef);
          final data = groupDocSnapshot.data() as Map<String, dynamic>;

          final activityDocRef = FirebaseFirestore.instance.collection('groups').doc(widget.groupid.toString()).collection('transactions').doc(widget.previoustransactionid);
          final activityDocSnapshot = await firebaseTransaction.get(activityDocRef);
          final activitydata = activityDocSnapshot.data() as Map<String, dynamic>;

          if (!(groupDocSnapshot.exists && activityDocSnapshot.exists)) {
            throw Exception('Group document does not exist');
          }

          if (data['sptx_groupsplittransactions'] == null || activitydata['sptx_splithistory'] == null || data['sptx_groupactivity'] == null || data['sptx_groupmembers'] == null) {
            throw Exception("Required data not loaded");
          }
          List<dynamic> transactionsFromFireStore = data['sptx_groupsplittransactions'] ?? [];
          List<dynamic> groupActivityFromFirestore = data['sptx_groupactivity'] ?? [];
          List<dynamic> groupMembersFromFireStore = data['sptx_groupmembers'] ?? [];

          List<dynamic> settlementlistofactivity = activitydata['sptx_splithistory'] ?? [];
          dynamic previousactivityentry = groupActivityFromFirestore.where((element) => element['sptx_groupsplitactivityid'] == widget.previoustransactionid).toList()[0];

          List<dynamic> individualGroupsList = [];
          List<dynamic> individualActivityList = [];

          for (int i = 0; i < groupMembersFromFireStore.length; i++) {
            DocumentSnapshot userDoc = await firebaseTransaction.get(FirebaseFirestore.instance.collection('users').doc(groupMembersFromFireStore[i]['sptx_groupmemberuid']));
            if (userDoc.exists) {
              final userData = userDoc.data() as Map<String, dynamic>;
              List<dynamic> individualGroupsData = userData['sptx_groups'] ?? [];
              List<dynamic> individualActivityData = userData['sptx_activity'] ?? [];
              individualGroupsList.add(individualGroupsData);
              individualActivityList.add(individualActivityData);
            } else {
              throw Exception("Unable to fetch certain user data");
            }
          }

          List<dynamic> updatedTransactionsList = transactionsFromFireStore.where((element) => element['sptx_groupsplitactivityid'] != widget.previoustransactionid).toList();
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

          dynamic userActivityEntry = previousactivityentry;

          userActivityEntry["sptx_paykorecheuid"] = payerData[0]['id'];
          userActivityEntry["sptx_paykorechename"] = payerData[0]['name'];
          userActivityEntry["sptx_splittotalamount"] = amount;
          userActivityEntry["sptx_splitreason"] = reason;
          userActivityEntry["sptx_splitdescription"] = description;
          userActivityEntry["sptx_splitcategory"] = category;
          userActivityEntry["sptx_splitmap"] = splitmap;
          userActivityEntry["sptx_groupidforactivity"] = widget.groupid;
          userActivityEntry["sptx_issync"] = false;
          userActivityEntry["sptx_syncdetails"] = {};

          updatedActivityList.forEach((element) {
            if (element['sptx_groupsplitactivityid'] == widget.previoustransactionid) {
              element = userActivityEntry;
            }
          });

          // updatedActivityList.add(userActivityEntry);

          dynamic obj = {
            "sptx_historyamount": amount,
            "sptx_historyreason": reason,
            "sptx_historydescription": description,
            "sptx_paykorecheuid": payerData[0]['id'],
            "sptx_paykorechename": payerData[0]['name'],
            "sptx_splitsellementlist": settlementList,
            "spltx_splittime": Timestamp.now(),
          };

          settlementlistofactivity.insert(0, obj);

          firebaseTransaction.update(
            FirebaseFirestore.instance.collection('groups').doc(widget.groupid.toString()).collection('transactions').doc(transactionid),
            {
              // "sptx_groupsplitactivityid": transactionid,
              // "sptx_groupsplittimestamp": Timestamp.now(),
              "sptx_paykorecheuid": payerData[0]['id'],
              "sptx_paykorechename": payerData[0]['name'],
              "sptx_splittotalamount": amount,
              "sptx_splitreason": reason,
              "sptx_splitdescription": description,
              // "sptx_activitytype": "pay",
              "sptx_splitcategory": category,
              "sptx_splitmap": splitmap,
              "sptx_splithistory": settlementlistofactivity,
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
            double groupDelta = 0.0;
            individualActivityList[i].forEach((element) {
              if (element['sptx_groupsplitactivityid'] == widget.previoustransactionid) {
                element = userActivityEntry;
              }
            });

            //individualActivityList[i].add(userActivityEntry);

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
              SnackbarUtils.SimpleSnackBar(context: context, message: "Edited Activity successfully !!", backgroundColor: AppColors.primary, textColor: AppColors.black),
              //Navigator.pop(context),
            });
      });
      return true;
    } catch (e) {
      SnackbarUtils.SimpleSnackBar(context: context, message: "Failed to update activity !!", backgroundColor: AppColors.white, textColor: AppColors.error);
      return false;
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  Future<bool> updateUnequalActivity(String amount, String reason, String description, dynamic category) async {
    final selectedPayer = payer.where((member) => member.isSelected).toList();
    final payerData = selectedPayer.map((member) => member.toMap()).toList();
    final selectedPayerCount = selectedPayer.length;

    if (selectedPayerCount == 0) {
      SnackbarUtils.SimpleSnackBar(context: context, message: "No Payer selected !!", backgroundColor: AppColors.white, textColor: AppColors.error);
      return false;
    }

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
    if (sum != double.parse(amount)) {
      SnackbarUtils.SimpleSnackBar(context: context, message: "Amounts do not add up to the total !!", backgroundColor: AppColors.white, textColor: AppColors.error);
      return false;
    }

    try {
      if (mounted) {
        setState(() {
          _loading = true;
        });
      }
      await RetryPolicy.retry(() async {
        await FirebaseFirestore.instance.runTransaction((firebaseTransaction) async {
          String transactionid = widget.previoustransactionid; //FirebaseFirestore.instance.collection('groups').doc(widget.groupid.toString()).collection('transactions').doc().id;

          final groupDocRef = FirebaseFirestore.instance.collection('groups').doc(widget.groupid.toString());
          final groupDocSnapshot = await firebaseTransaction.get(groupDocRef);

          final activityDocRef = FirebaseFirestore.instance.collection('groups').doc(widget.groupid.toString()).collection('transactions').doc(widget.previoustransactionid);
          final activityDocSnapshot = await firebaseTransaction.get(activityDocRef);
          final activitydata = activityDocSnapshot.data() as Map<String, dynamic>;

          if (!(groupDocSnapshot.exists && activityDocSnapshot.exists)) {
            throw Exception('Group document does not exist');
          }

          final data = groupDocSnapshot.data() as Map<String, dynamic>;
          if (data['sptx_groupsplittransactions'] == null || activitydata['sptx_splithistory'] == null || data['sptx_groupactivity'] == null || data['sptx_groupmembers'] == null) {
            throw Exception("Required data not loaded");
          }

          List<dynamic> transactionsFromFireStore = data['sptx_groupsplittransactions'] ?? [];
          List<dynamic> groupActivityFromFirestore = data['sptx_groupactivity'] ?? [];
          List<dynamic> groupMembersFromFireStore = data['sptx_groupmembers'] ?? [];

          List<dynamic> settlementlistofactivity = activitydata['sptx_splithistory'] ?? [];

          dynamic previousactivityentry = groupActivityFromFirestore.where((element) => element['sptx_groupsplitactivityid'] == widget.previoustransactionid).toList()[0];

          List<dynamic> individualGroupsList = [];
          List<dynamic> individualActivityList = [];

          for (int i = 0; i < groupMembersFromFireStore.length; i++) {
            DocumentSnapshot userDoc = await firebaseTransaction.get(FirebaseFirestore.instance.collection('users').doc(groupMembersFromFireStore[i]['sptx_groupmemberuid']));
            if (userDoc.exists) {
              final userData = userDoc.data() as Map<String, dynamic>;
              List<dynamic> individualGroupsData = userData['sptx_groups'] ?? [];
              List<dynamic> individualActivityData = userData['sptx_activity'] ?? [];
              individualGroupsList.add(individualGroupsData);
              individualActivityList.add(individualActivityData);
            } else {
              throw Exception("Unable to fetch certain user data");
            }
          }

          List<dynamic> updatedTransactionsList = transactionsFromFireStore.where((element) => element['sptx_groupsplitactivityid'] != widget.previoustransactionid).toList();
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

          dynamic userActivityEntry = previousactivityentry;

          userActivityEntry["sptx_paykorecheuid"] = payerData[0]['id'];
          userActivityEntry["sptx_paykorechename"] = payerData[0]['name'];
          userActivityEntry["sptx_splittotalamount"] = amount;
          userActivityEntry["sptx_splitreason"] = reason;
          userActivityEntry["sptx_splitdescription"] = description;
          userActivityEntry["sptx_splitcategory"] = category;
          userActivityEntry["sptx_splitmap"] = splitmap;
          userActivityEntry["sptx_groupidforactivity"] = widget.groupid;
          userActivityEntry["sptx_issync"] = false;
          userActivityEntry["sptx_syncdetails"] = {};

          updatedActivityList.forEach((element) {
            if (element['sptx_groupsplitactivityid'] == widget.previoustransactionid) {
              element = userActivityEntry;
            }
          });

          // dynamic userActivityEntry = {
          //   "sptx_groupsplitactivityid": transactionid,
          //   "sptx_groupsplittimestamp": Timestamp.now(),
          //   "sptx_paykorecheuid": payerData[0]['id'],
          //   "sptx_paykorechename": payerData[0]['name'],
          //   "sptx_splittotalamount": widget.amount.toString(),
          //   "sptx_splitreason": widget.reason,
          //   "sptx_splitdescription": widget.description,
          //   "sptx_splitcategory": widget.category,
          //   "sptx_splitmap": splitmap,
          //   "sptx_activitytype": "pay",
          //   "sptx_groupidforactivity": widget.groupid,
          //   "sptx_issync": false,
          //   "sptx_syncdetails": {},
          // };
          // updatedActivityList.add(userActivityEntry);

          dynamic obj = {
            "sptx_historyamount": amount,
            "sptx_historyreason": reason,
            "sptx_historydescription": description,
            "sptx_paykorecheuid": payerData[0]['id'],
            "sptx_paykorechename": payerData[0]['name'],
            "sptx_splitsellementlist": settlementList,
            "spltx_splittime": Timestamp.now(),
          };

          settlementlistofactivity.insert(0, obj);

          firebaseTransaction.update(
            FirebaseFirestore.instance.collection('groups').doc(widget.groupid.toString()).collection('transactions').doc(transactionid),
            {
              // "sptx_groupsplitactivityid": transactionid,
              // "sptx_groupsplittimestamp": Timestamp.now(),
              "sptx_paykorecheuid": payerData[0]['id'],
              "sptx_paykorechename": payerData[0]['name'],
              "sptx_splittotalamount": amount,
              "sptx_splitreason": reason,
              "sptx_splitdescription": description,
              // "sptx_activitytype": "pay",
              "sptx_splitcategory": category,
              "sptx_splitmap": splitmap,
              "sptx_splithistory": settlementlistofactivity,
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
            double groupDelta = 0.0;

            individualActivityList[i].forEach((element) {
              if (element['sptx_groupsplitactivityid'] == widget.previoustransactionid) {
                element = userActivityEntry;
              }
            });
            // individualActivityList[i].add(userActivityEntry);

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
              SnackbarUtils.SimpleSnackBar(context: context, message: "Updated Activity successfully !!", backgroundColor: AppColors.primary, textColor: AppColors.black),
              //Navigator.pop(context),
            });
      });
      //showSnackBar('Success', widget.oldTransactionId == "" ? "Transaction registered successfully" : "Transaction updated successfully", ContentType.success);

      return true;
    } catch (e) {
      SnackbarUtils.SimpleSnackBar(context: context, message: "Failed to update activity !!", backgroundColor: AppColors.white, textColor: AppColors.error);
      return false;
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  Future<bool> updateRepayActivity(dynamic record, String amount, String reason, String description) async {
    if (mounted) {
      setState(() {
        _loading = false;
      });
    }

    try {
      if (amount.isEmpty) {
        SnackbarUtils.SimpleSnackBar(context: context, message: "Please enter the amount !!", backgroundColor: AppColors.white, textColor: AppColors.error);
        return false;
      }

      RegExp regex = RegExp(r'^[1-9][0-9]*(\.[0-9]{1,2})?$');
      if (!regex.hasMatch(amount)) {
        SnackbarUtils.SimpleSnackBar(context: context, message: "Invalid amount !!", backgroundColor: AppColors.white, textColor: AppColors.error);
        return false;
      }

      await RetryPolicy.retry(() async {
        await FirebaseFirestore.instance.runTransaction((firebaseTransaction) async {
          DocumentSnapshot doc = await firebaseTransaction.get(FirebaseFirestore.instance.collection('groups').doc(widget.groupid));

          if (!doc.exists) {
            SnackbarUtils.SimpleSnackBar(context: context, message: "Could not find the doc !!", backgroundColor: AppColors.white, textColor: AppColors.error);
            return false;
          }

          final data = doc.data() as Map<String, dynamic>;

          final activityDocRef = FirebaseFirestore.instance.collection('groups').doc(widget.groupid.toString()).collection('transactions').doc(widget.previoustransactionid);
          final activityDocSnapshot = await firebaseTransaction.get(activityDocRef);

          if (!activityDocSnapshot.exists) {
            SnackbarUtils.SimpleSnackBar(context: context, message: "Could not find the doc !!", backgroundColor: AppColors.white, textColor: AppColors.error);
            return false;
          }

          final activitydata = activityDocSnapshot.data() as Map<String, dynamic>;
          if (data['sptx_groupsplittransactions'] == null || activitydata['sptx_splithistory'] == null || data['sptx_groupactivity'] == null || data['sptx_groupmembers'] == null) {
            throw Exception("Required data not loaded");
          }

          List<dynamic> transactionsFromFireStore = data['sptx_groupsplittransactions'] ?? [];
          List<dynamic> groupActivityFromFirestore = data['sptx_groupactivity'] ?? [];
          List<dynamic> groupMembersFromFireStore = data['sptx_groupmembers'] ?? [];

          List<dynamic> settlementlistofactivity = activitydata['sptx_splithistory'] ?? [];

          dynamic previousactivityentry = groupActivityFromFirestore.where((element) => element['sptx_groupsplitactivityid'] == widget.previoustransactionid).toList()[0];

          List<dynamic> individualGroupsList = [];
          List<dynamic> individualActivityList = [];

          for (int i = 0; i < groupMembersFromFireStore.length; i++) {
            DocumentSnapshot userDoc = await firebaseTransaction.get(FirebaseFirestore.instance.collection('users').doc(groupMembersFromFireStore[i]['sptx_groupmemberuid']));
            if (userDoc.exists) {
              final userData = userDoc.data() as Map<String, dynamic>;
              List<dynamic> individualGroupsData = userData['sptx_groups'] ?? [];
              List<dynamic> individualActivityData = userData['sptx_activity'] ?? [];
              individualGroupsList.add(individualGroupsData);
              individualActivityList.add(individualActivityData);
            } else {
              throw Exception("Unable to fetch certain user data");
            }
          }

          String transactionid = widget.previoustransactionid; //FirebaseFirestore.instance.collection('groups').doc(widget.groupid.toString()).collection('transactions').doc().id;

          List<dynamic> updatedTransactionsList = transactionsFromFireStore.where((element) => element['sptx_groupsplitactivityid'] != widget.previoustransactionid).toList();
          List<dynamic> updatedActivityList = List.from(groupActivityFromFirestore);
          List<dynamic> settlementList = [];
          dynamic splitmap = {};

          final payerUid = record['sptx_paykorecheuid'];
          final payerUsername = record['sptx_paykorecheusername'];
          final payeeUid = record['sptx_returnkorbeuid'];
          final payeeUsername = record['sptx_returnkorbeusername'];

          splitmap[payerUid] = amount;

          dynamic transactionData = {
            "sptx_groupsplitactivityid": transactionid,
            "sptx_paykorecheuid": payerUid,
            "sptx_paykorechename": payerUsername,
            "sptx_returnkorbeuid": payeeUid,
            "sptx_returnkorbename": payeeUsername,
            "sptx_thistransactionamount": amount,
          };

          dynamic settlementEntry = {
            "sptx_returnkorbeuid": payeeUid,
            "sptx_returnkorbename": payeeUsername,
            "sptx_returnamount": amount,
          };

          // dynamic userActivityEntry = {
          //   "sptx_groupsplitactivityid": transactionid,
          //   "sptx_groupsplittimestamp": Timestamp.now(),
          //   "sptx_paykorecheuid": payerUid,
          //   "sptx_paykorechename": payerUsername,
          //   "sptx_splittotalamount": amount,
          //   "sptx_splitreason": "Repay",
          //   "sptx_splitdescription": "",
          //   "sptx_splitcategory": repaycategory,
          //   "sptx_splitmap": splitmap,
          //   "sptx_activitytype": "repay",
          //   "sptx_groupidforactivity": widget.groupid,
          //   "sptx_issync": false,
          //   "sptx_syncdetails": {},
          // };

          dynamic userActivityEntry = previousactivityentry;

          userActivityEntry["sptx_paykorecheuid"] = payerUid;
          userActivityEntry["sptx_paykorechename"] = payerUsername;
          userActivityEntry["sptx_splittotalamount"] = amount;
          userActivityEntry["sptx_splitreason"] = reason;
          userActivityEntry["sptx_splitdescription"] = description;
          userActivityEntry["sptx_splitcategory"] = repaycategory;
          userActivityEntry["sptx_splitmap"] = splitmap;
          userActivityEntry["sptx_groupidforactivity"] = widget.groupid;
          userActivityEntry["sptx_issync"] = false;
          userActivityEntry["sptx_syncdetails"] = {};

          updatedActivityList.forEach((element) {
            if (element['sptx_groupsplitactivityid'] == widget.previoustransactionid) {
              element = userActivityEntry;
            }
          });

          updatedTransactionsList.add(transactionData);
          settlementList.add(settlementEntry);
          // updatedActivityList.add(userActivityEntry);

          dynamic obj = {
            "sptx_historyamount": amount,
            "sptx_historyreason": reason,
            "sptx_historydescription": description,
            "sptx_paykorecheuid": payerUid,
            "sptx_paykorechename": payerUsername,
            "sptx_splitsellementlist": settlementList,
            "spltx_splittime": Timestamp.now(),
          };

          settlementlistofactivity.insert(0, obj);

          firebaseTransaction.update(
            FirebaseFirestore.instance.collection('groups').doc(widget.groupid.toString()).collection('transactions').doc(transactionid),
            {
              // "sptx_groupsplitactivityid": transactionid,
              // "sptx_groupsplittimestamp": Timestamp.now(),
              "sptx_paykorecheuid": payerUid,
              "sptx_paykorechename": payerUsername,
              "sptx_splittotalamount": amount,
              "sptx_splitreason": reason,
              "sptx_splitdescription": description,
              // "sptx_activitytype": "pay",
              "sptx_splitcategory": repaycategory,
              "sptx_splitmap": splitmap,
              "sptx_splithistory": settlementlistofactivity,
            },
          );

          firebaseTransaction.update(
            FirebaseFirestore.instance.collection('groups').doc(widget.groupid),
            {
              "sptx_groupsplittransactions": updatedTransactionsList,
              "sptx_groupactivity": updatedActivityList,
            },
          );

          // firebaseTransaction.set(FirebaseFirestore.instance.collection('groups').doc(widget.groupid).collection('transactions').doc(transactionid), {
          //   "sptx_groupsplitactivityid": transactionid,
          //   "sptx_groupsplittimestamp": Timestamp.now(),
          //   "sptx_paykorecheuid": payerUid,
          //   "sptx_paykorechename": payerUsername,
          //   "sptx_splittotalamount": amount,
          //   "sptx_splitreason": "Repay",
          //   "sptx_splitdescription": "",
          //   "sptx_activitytype": "repay",
          //   "sptx_splitcategory": repaycategory,
          //   "sptx_splitmap": splitmap,
          //   "sptx_splithistory": [
          //     {
          //       "sptx_historyamount": amount,
          //       "sptx_historyreason": "Repay",
          //       "sptx_historydescription": "",
          //       "sptx_paykorecheuid": payerUid,
          //       "sptx_paykorechename": payerUsername,
          //       "sptx_splitsellementlist": settlementList,
          //       "spltx_splittime": Timestamp.now(),
          //     }
          //   ],
          // });

          // firebaseTransaction.update(
          //   FirebaseFirestore.instance.collection('groups').doc(widget.groupid),
          //   {
          //     "sptx_groupsplittransactions": updatedTransactionsList,
          //     "sptx_groupactivity": updatedActivityList,
          //   },
          // );

          // Update each group member's activity and group delta
          for (int i = 0; i < groupMembersFromFireStore.length; i++) {
            double groupDelta = 0.0;
            individualActivityList[i].forEach((element) {
              if (element['sptx_groupsplitactivityid'] == widget.previoustransactionid) {
                element = userActivityEntry;
              }
            });
            // individualActivityList[i].add(userActivityEntry);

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
                  throw Exception("Required value missing");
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

          //showAwesomeSnackBar('Success', 'Transaction registered successfully', ContentType.success);
        }).then((value) => {
              SnackbarUtils.SimpleSnackBar(context: context, message: "Edited Activity successfully !!", backgroundColor: AppColors.primary, textColor: AppColors.black),
              //Navigator.pop(context),
            });
      });
      //showSnackBar('Success', widget.oldTransactionId == "" ? "Transaction registered successfully" : "Transaction updated successfully", ContentType.success);

      return true;
    } catch (e) {
      SnackbarUtils.SimpleSnackBar(context: context, message: "Failed to edit activity !!", backgroundColor: AppColors.white, textColor: AppColors.error);
      return false;
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  @override
  void initState() {
    super.initState();
    fetchGroupMembersFromFirestore();
    fetchCategories();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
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
            if ((snapshot.data?['groupdata'] == null) || (snapshot.data?['userdata'] == null) || (snapshot.data?['transactiondata'] == null)) {
              return SomethingNullPage();
            }

            final groupdata = snapshot.data?['groupdata'] as Map<String, dynamic>;
            final userdata = snapshot.data?['userdata'] as Map<String, dynamic>;
            final transactiondata = snapshot.data?['transactiondata'] as Map<String, dynamic>;

            if ((transactiondata['sptx_splitreason'] == null) || (transactiondata['sptx_splitdescription'] == null) || (transactiondata['sptx_paykorechename'] == null) || (transactiondata['sptx_paykorecheuid'] == null) || (transactiondata['sptx_splitcategory'] == null) || (transactiondata['sptx_activitytype'] == null) || (transactiondata['sptx_splithistory'] == null) || (groupdata['sptx_groupcategories'] == null) || (userdata['sptx_nicknames'] == null)) {
              return SomethingNullPage();
            }

            String reason = transactiondata['sptx_splitreason'] ?? "";
            String description = transactiondata['sptx_splitdescription'] ?? "";
            String name = transactiondata['sptx_paykorechename'] ?? "";
            String uid = transactiondata['sptx_paykorecheuid'] ?? "";
            Map<String, dynamic> category = transactiondata['sptx_splitcategory'];
            String type = transactiondata['sptx_activitytype'] ?? "";
            List<dynamic> activitysummary = transactiondata['sptx_splithistory'];
            List<dynamic> _categories = groupdata['sptx_groupcategories'];
            List<dynamic> nicknames = userdata['sptx_nicknames'];

            return _loading
                ? LoadingPage()
                : Scaffold(
                    extendBody: true,
                    backgroundColor: Theme.of(context).colorScheme.background,
                    body: SingleChildScrollView(
                      child: Container(
                        margin: EdgeInsets.only(top: 48.0, bottom: 32.0),
                        padding: EdgeInsets.only(left: 12.0, right: 12.0),
                        // height: MediaQuery.of(context).size.height - 108,
                        child: Column(
                          // mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "Edit",
                              style: TextStyle(color: AppColors.black, fontFamily: "Montserrat_600", fontSize: 20),
                            ),
                            Text(
                              "Activity",
                              style: TextStyle(color: AppColors.black, fontFamily: "Montserrat_600", fontSize: 20),
                            ),
                            SizedBox(
                              height: 32,
                            ),
                            Container(
                              padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(4)),
                              child: Text(
                                  "${DateFormat('dd/MM/yyyy').format(
                                    activitysummary[0]['spltx_splittime'].toDate(),
                                  )}",
                                  style: TextStyle(color: AppColors.black, fontFamily: "Montserrat_500", fontSize: 12)),
                            ),
                            SizedBox(height: 8),
                            Row(
                              children: [
                                Text(
                                  "Total Amount : ",
                                  style: TextStyle(
                                    color: AppColors.black,
                                    fontFamily: "Montserrat_400",
                                    fontSize: 12.8,
                                  ),
                                ),
                                Text(
                                  "${activitysummary[0]["sptx_historyamount"]}",
                                  style: TextStyle(
                                    fontSize: 12.8,
                                    color: AppColors.black,
                                    fontFamily: "Montserrat_500",
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(
                              height: 8,
                            ),
                            Row(
                              children: [
                                Text(
                                  "Category : ",
                                  style: TextStyle(
                                    color: AppColors.black,
                                    fontFamily: "Montserrat_400",
                                    fontSize: 12.8,
                                  ),
                                ),
                                Text(
                                  "${category['emoji']} ${category['name']}",
                                  style: TextStyle(
                                    color: AppColors.black,
                                    fontFamily: "Montserrat_500",
                                    fontSize: 12.8,
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: 8),
                            Row(
                              children: [
                                Text(
                                  "Reason : ",
                                  style: TextStyle(
                                    color: AppColors.black,
                                    fontFamily: "Montserrat_400",
                                    fontSize: 12.8,
                                  ),
                                ),
                                Text(
                                  "$reason",
                                  style: TextStyle(
                                    color: AppColors.black,
                                    fontFamily: "Montserrat_500",
                                    fontSize: 12.8,
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: 8),
                            Row(
                              children: [
                                Text(
                                  "Description : ",
                                  style: TextStyle(
                                    color: AppColors.black,
                                    fontFamily: "Montserrat_400",
                                    fontSize: 12.8,
                                  ),
                                ),
                                Text(
                                  "$description",
                                  style: TextStyle(
                                    color: AppColors.black,
                                    fontFamily: "Montserrat_500",
                                    fontSize: 12.8,
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: 8),
                            Row(
                              children: [
                                Text(
                                  "Type : ",
                                  style: TextStyle(
                                    color: AppColors.black,
                                    fontFamily: "Montserrat_400",
                                    fontSize: 12.8,
                                  ),
                                ),
                                Text(
                                  "$type",
                                  style: TextStyle(
                                    color: AppColors.black,
                                    fontFamily: "Montserrat_500",
                                    fontSize: 12.8,
                                  ),
                                ),
                              ],
                            ),
                            if (type == "repay") SizedBox(height: 8),
                            if (type == "repay")
                              Row(
                                children: [
                                  Text("Paid by : "),
                                  Text("${activitysummary[0]['sptx_paykorechename']}"),
                                ],
                              ),
                            if (type == "repay") SizedBox(height: 8),
                            if (type == "repay")
                              Row(
                                children: [
                                  Text("Repaid to : "),
                                  Text("${activitysummary[0]['sptx_splitsellementlist'][0]['sptx_returnkorbename']}"),
                                ],
                              ),
                            CustomTextField(
                              controller: _amountController,
                              hintText: '₹ 0.00',
                              labelText: 'INR ₹',
                              prefixIcon: Icons.description_outlined,
                              keyboardType: TextInputType.number,
                            ),
                            CustomTextField(
                              controller: _reasonController,
                              hintText: 'Volcano Pizza',
                              labelText: 'Reason',
                              prefixIcon: Icons.abc,
                              keyboardType: TextInputType.text,
                            ),
                            CustomTextField(
                              controller: _descriptionController,
                              hintText: 'Lunch with Alex, 25 Dec 2024.',
                              labelText: 'Description',
                              prefixIcon: Icons.notes,
                              keyboardType: TextInputType.text,
                            ),
                            if (type == "pay")
                              SizedBox(
                                height: 16,
                              ),
                            if (type == "pay")
                              Text(
                                'Split Categories',
                                style: TextStyle(fontSize: 12.8, color: AppColors.black, fontFamily: "Montserrat_600"),
                              ),
                            if (type == "pay")
                              SizedBox(
                                height: 8,
                              ),
                            if (type == "pay")
                              Container(
                                height: 56,
                                child: ListView.separated(
                                  shrinkWrap: true,
                                  scrollDirection: Axis.horizontal,
                                  physics: AlwaysScrollableScrollPhysics(),
                                  itemCount: _categories.length,
                                  // reverse: true,
                                  itemBuilder: (context, index) {
                                    return InkWell(
                                      onTap: () {
                                        for (int i = 0; i < _categorylist.length; i++) {
                                          if (mounted) {
                                            setState(() {
                                              _categorylist[i].isSelected = false;
                                            });
                                          }
                                        }
                                        if (mounted) {
                                          setState(() {
                                            _categorylist[index].isSelected = true;
                                            selectedCategoryDetails = {
                                              "name": _categorylist[index].name,
                                              "emoji": _categorylist[index].emoji,
                                            };
                                          });

                                        }
                                      },
                                      child: Container(
                                        child: Column(
                                          children: [
                                            Container(
                                              height: 36,
                                              width: 36,
                                              decoration: BoxDecoration(borderRadius: BorderRadius.all(Radius.circular(36)), border: _categorylist[index].isSelected ? Border.all(color: AppColors.primary, width: 1) : Border.all(color: AppColors.background, width: 1)
                                                  // color: Colors.greenAccent,
                                                  ),
                                              child: Center(
                                                  child: Text(
                                                '${_categorylist[index].emoji}',
                                                style: TextStyle(fontSize: 18),
                                              )),
                                            ),
                                            SizedBox(
                                              height: 2,
                                            ),
                                            Text(
                                              "${_categorylist[index].name}",
                                              style: TextStyle(color: AppColors.black, fontFamily: 'Montserrat_400', fontSize: 10.8),
                                            ),
                                          ],
                                        ),
                                      ),
                                    );
                                  },
                                  separatorBuilder: (context, index) {
                                    return SizedBox(
                                      width: 16, // Adjust the width as needed for your spacing
                                    );
                                  },
                                ),
                              ),
                            if (type == "pay")
                              SizedBox(
                                height: 16,
                              ),
                            if (type == "pay")
                              Text(
                                'Select Payer',
                                style: TextStyle(fontSize: 12.8, color: AppColors.black, fontFamily: "Montserrat_600"),
                              ),
                            if (type == "pay")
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
                                              '${payer[index].name}',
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
                            if (type == "pay")
                              SizedBox(
                                height: 16.0,
                              ),
                            if (type == "pay")
                              Text(
                                'Adjust Split',
                                style: TextStyle(fontSize: 12.8, color: AppColors.black, fontFamily: "Montserrat_600"),
                              ),
                            if (type == "pay")
                              SizedBox(
                                height: 12.0,
                              ),
                            if (type == "pay")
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
                                        padding: EdgeInsets.symmetric(vertical: 12.8),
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
                            if (toggle && type == "pay")
                              ListView.separated(
                                padding: const EdgeInsets.only(top: 0.0),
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
                                              '${equal[index].name}',
                                              style: TextStyle(
                                                color: AppColors.black,
                                                fontFamily: 'Montserrat_400',
                                                fontSize: 12.8,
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
                                    height: 1,
                                  );
                                },
                              ),
                            if (!toggle && type == "pay")
                              ListView.separated(
                                padding: const EdgeInsets.only(top: 0.0),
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
                                              '${equal[index].name}',
                                              style: TextStyle(
                                                color: AppColors.black,
                                                fontFamily: 'Montserrat_400',
                                                fontSize: 12.8,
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
                                                style: TextStyle(
                                                  fontFamily: "Montserrat_400",
                                                  color: AppColors.black,
                                                  fontSize: 12.8,
                                                ),
                                              ),
                                            ),
                                          ],
                                        )),
                                  );
                                },
                                separatorBuilder: (BuildContext context, int index) {
                                  return SizedBox(
                                    height: 1.0,
                                  );
                                },
                              ),
                            Container(
                              margin: EdgeInsets.only(top: 24.0),
                              child: InkWell(
                                onTap: () async {
                                  if (type == "pay") {
                                    if (toggle) {
                                      await updateEqualActivity(
                                        _amountController.text.toLowerCase().trim(),
                                        _reasonController.text.toString().trim(),
                                        _descriptionController.text.toString().trim(),
                                        selectedCategoryDetails,
                                      ).then((ans) async {
                                        if (ans) {
                                          SnackbarUtils.AwesomeSnackBar(context: context, title: "Success !!", message: "Updated activity successfully !!", contentType: ContentType.success);
                                          try {
                                            generateDebtListFromTheListOfTransactions(widget.groupid).then((response) async {
                                              if (response) {
                                                SnackbarUtils.SimpleSnackBar(context: context, message: "Debt list generated successfully !!", backgroundColor: AppColors.black, textColor: AppColors.white);
                                              } else {
                                                SnackbarUtils.SimpleSnackBar(context: context, message: "Failed to generate debt list !!", backgroundColor: AppColors.white, textColor: AppColors.error);
                                              }
                                            });
                                          } catch (error) {
                                            SnackbarUtils.SimpleSnackBar(context: context, message: "Failed to generate debt list !!", backgroundColor: AppColors.white, textColor: AppColors.error);
                                          }
                                        } else {
                                          SnackbarUtils.AwesomeSnackBar(context: context, title: "Snap !!", message: "Failed to update activity !!", contentType: ContentType.failure);
                                        }
                                      });
                                    } else {
                                      await updateUnequalActivity(
                                        _amountController.text.toLowerCase().trim(),
                                        _reasonController.text.toString().trim(),
                                        _descriptionController.text.toString().trim(),
                                        selectedCategoryDetails,
                                      ).then((ans) async {
                                        if (ans) {
                                          SnackbarUtils.AwesomeSnackBar(context: context, title: "Success !!", message: "Updated activity successfully !!", contentType: ContentType.success);
                                          try {
                                            generateDebtListFromTheListOfTransactions(widget.groupid).then((response) async {
                                              if (response) {
                                                SnackbarUtils.SimpleSnackBar(context: context, message: "Debt list generated successfully !!", backgroundColor: AppColors.black, textColor: AppColors.white);
                                              } else {
                                                SnackbarUtils.SimpleSnackBar(context: context, message: "Failed to generate debt list !!", backgroundColor: AppColors.white, textColor: AppColors.error);
                                              }
                                            });
                                          } catch (error) {
                                            SnackbarUtils.SimpleSnackBar(context: context, message: "Failed to generate debt list !!", backgroundColor: AppColors.white, textColor: AppColors.error);
                                          }
                                        } else {
                                          SnackbarUtils.AwesomeSnackBar(context: context, title: "Snap !!", message: "Failed to update activity !!", contentType: ContentType.failure);
                                        }
                                      });
                                    }
                                  } else {
                                    dynamic record = {
                                      'sptx_paykorecheuid': uid,
                                      'sptx_paykorecheusername': name,
                                      'sptx_returnkorbeuid': activitysummary[0]['sptx_splitsellementlist'][0]['sptx_returnkorbeuid'],
                                      'sptx_returnkorbeusername': activitysummary[0]['sptx_splitsellementlist'][0]['sptx_returnkorbename'],
                                    };
                                    await updateRepayActivity(
                                      record,
                                      _amountController.text.toLowerCase().trim(),
                                      _reasonController.text.toString().trim(),
                                      _descriptionController.text.toString().trim(),
                                    ).then((ans) async {
                                      if (ans) {
                                        SnackbarUtils.AwesomeSnackBar(context: context, title: "Success !!", message: "Updated activity successfully !!", contentType: ContentType.success);
                                        try {
                                          generateDebtListFromTheListOfTransactions(widget.groupid).then((response) async {
                                            if (response) {
                                              SnackbarUtils.SimpleSnackBar(context: context, message: "Debt list generated successfully !!", backgroundColor: AppColors.black, textColor: AppColors.white);
                                            } else {
                                              SnackbarUtils.SimpleSnackBar(context: context, message: "Failed to generate debt list !!", backgroundColor: AppColors.white, textColor: AppColors.error);
                                            }
                                          });
                                        } catch (error) {
                                          SnackbarUtils.SimpleSnackBar(context: context, message: "Failed to generate debt list !!", backgroundColor: AppColors.white, textColor: AppColors.error);
                                        }
                                      } else {
                                        SnackbarUtils.AwesomeSnackBar(context: context, title: "Snap !!", message: "Failed to update activity !!", contentType: ContentType.failure);
                                      }
                                    });
                                  }
                                },
                                child: Container(
                                  height: 56,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(8.0),
                                    color: AppColors.black,
                                  ),
                                  child: Center(
                                    child: Text(
                                      'Edit Activity',
                                      style: TextStyle(fontSize: 16.0, fontFamily: 'Montserrat_600', color: Colors.white),
                                    ),
                                  ),
                                ),
                              ),
                            )
                          ],
                        ),
                      ),
                    ),
                  );
          }

          return LoadingPage();
        });
  }

  Stream<Map<String, dynamic>> _combinestreams() {
    final groupstream = FirebaseFirestore.instance.collection("groups").doc(widget.groupid).snapshots();

    final transactionstream = FirebaseFirestore.instance.collection("groups").doc(widget.groupid).collection("transactions").doc(widget.previoustransactionid).snapshots();

    final userstream = FirebaseFirestore.instance.collection("users").doc(FirebaseAuth.instance.currentUser?.uid).snapshots();

    return Rx.combineLatest3<DocumentSnapshot<Map<String, dynamic>>, DocumentSnapshot<Map<String, dynamic>>, DocumentSnapshot<Map<String, dynamic>>, Map<String, dynamic>>(
      groupstream,
      transactionstream,
      userstream,
      (
        DocumentSnapshot<Map<String, dynamic>> groupSnapshot,
        DocumentSnapshot<Map<String, dynamic>> transactionSnapshot,
        DocumentSnapshot<Map<String, dynamic>> userSnapshot,
      ) {
        // Extract data from the snapshots
        final groupdata = groupSnapshot.data();
        final transactiondata = transactionSnapshot.data();
        final userdata = userSnapshot.data();

        // Combine the data
        return {
          'groupdata': groupdata,
          'transactiondata': transactiondata,
          'userdata': userdata,
        };
      },
    );
  }
}

