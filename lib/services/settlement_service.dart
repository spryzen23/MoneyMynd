import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:moneymynd/constants.dart';
// Note: Ensure you have the correct import for your group constants if 'repaycategory' is needed.
import 'package:moneymynd/groups/groupconstants.dart';

class SettlementService {
  static Future<String?> initiateSettlement(
      String groupuid, dynamic record, String transactionAmount) async {
    if (transactionAmount.isEmpty) {
      throw Exception("Enter required fields !!");
    }
    RegExp regex = RegExp(r'^[1-9][0-9]*(\.[0-9]{1,2})?$');
    if (!regex.hasMatch(transactionAmount)) {
      throw Exception("Invalid Amount !!");
    }

    try {
      String transactionid = FirebaseFirestore.instance
              .collection('groups')
              .doc(groupuid)
              .collection('transactions')
              .doc()
              .id;
      await RetryPolicy.retry(() async {
        await FirebaseFirestore.instance
            .runTransaction((firebaseTransaction) async {
          DocumentSnapshot doc = await firebaseTransaction.get(FirebaseFirestore
              .instance
              .collection('groups')
              .doc(groupuid));
          if (!doc.exists) return false;
          final data = doc.data() as Map<String, dynamic>;
          List<dynamic> groupActivityFromFirestore =
              data['sptx_groupactivity'] ?? [];
          List<dynamic> groupMembersFromFireStore =
              data['sptx_groupmembers'] ?? [];
          List<dynamic> individualActivityList = [];

          for (int i = 0; i < groupMembersFromFireStore.length; i++) {
            if (groupMembersFromFireStore[i]['sptx_membertype'] == 'guest') {
              individualActivityList.add(null);
              continue;
            }
            DocumentSnapshot userDoc = await firebaseTransaction.get(
                FirebaseFirestore.instance
                    .collection('users')
                    .doc(groupMembersFromFireStore[i]['sptx_groupmemberuid']));
            if (userDoc.exists) {
              individualActivityList.add(
                  (userDoc.data() as Map<String, dynamic>)['sptx_activity'] ??
                      []);
            } else {
              throw Exception("Unable to fetch certain user data");
            }
          }

          List<dynamic> updatedActivityList =
              List.from(groupActivityFromFirestore);
          dynamic splitmap = {};

          // SWAP logic: When a user settles a debt, the person who originally owed the money (sptx_returnkorbe) 
          // is now the one making the payment (sptx_paykoreche), and vice-versa.
          final payerUid = record['sptx_returnkorbeuid'];
          final payerUsername = record['sptx_returnkorbename'] ??
              record['sptx_returnkorbeusername'];
          final payeeUid = record['sptx_paykorecheuid'];
          final payeeUsername = record['sptx_paykorechename'] ??
              record['sptx_paykorecheusername'];

          splitmap[payerUid] = transactionAmount;

          dynamic userActivityEntry = {
            "sptx_groupsplitactivityid": transactionid,
            "sptx_groupsplittimestamp": Timestamp.now(),
            "sptx_paykorecheuid": payerUid,
            "sptx_paykorechename": payerUsername,
            "sptx_returnkorbeuid": payeeUid,
            "sptx_returnkorbename": payeeUsername,
            "sptx_splittotalamount": transactionAmount,
            "sptx_splitreason": "Repay",
            "sptx_splitdescription": "",
            // Assuming repaycategory is imported or you can just hardcode if it's constant
            "sptx_splitcategory": "Repay",
            "sptx_splitmap": splitmap,
            "sptx_activitytype": "repay",
            "sptx_status": "pending",
            "sptx_groupidforactivity": groupuid,
            "sptx_issync": false,
            "sptx_syncdetails": {},
          };

          updatedActivityList.add(userActivityEntry);
          firebaseTransaction.update(
              FirebaseFirestore.instance
                  .collection('groups')
                  .doc(groupuid),
              {"sptx_groupactivity": updatedActivityList});

          for (int i = 0; i < groupMembersFromFireStore.length; i++) {
            if (groupMembersFromFireStore[i]['sptx_membertype'] == 'guest') {
              continue;
            }
            individualActivityList[i].add(userActivityEntry);
            firebaseTransaction.update(
                FirebaseFirestore.instance
                    .collection('users')
                    .doc(groupMembersFromFireStore[i]['sptx_groupmemberuid']),
                {"sptx_activity": individualActivityList[i]});
          }
        });
      });
      return transactionid;
    } catch (e) {
      print("SettlementService ERROR: $e");
      rethrow;
    }
  }

  static Future<bool> rejectSettlement(String groupuid, dynamic activityRecord) async {
    try {
      await RetryPolicy.retry(() async {
        await FirebaseFirestore.instance
            .runTransaction((firebaseTransaction) async {
          DocumentSnapshot doc = await firebaseTransaction.get(FirebaseFirestore
              .instance
              .collection('groups')
              .doc(groupuid));
          if (!doc.exists) return false;
          final data = doc.data() as Map<String, dynamic>;
          List<dynamic> groupActivityFromFirestore =
              data['sptx_groupactivity'] ?? [];
          List<dynamic> groupMembersFromFireStore =
              data['sptx_groupmembers'] ?? [];
          List<dynamic> individualActivityList = [];

          for (int i = 0; i < groupMembersFromFireStore.length; i++) {
            if (groupMembersFromFireStore[i]['sptx_membertype'] == 'guest') {
              individualActivityList.add(null);
              continue;
            }
            DocumentSnapshot userDoc = await firebaseTransaction.get(
                FirebaseFirestore.instance
                    .collection('users')
                    .doc(groupMembersFromFireStore[i]['sptx_groupmemberuid']));
            if (userDoc.exists) {
              individualActivityList.add(
                  (userDoc.data() as Map<String, dynamic>)['sptx_activity'] ??
                      []);
            } else {
              throw Exception("Unable to fetch certain user data");
            }
          }

          String targetId = activityRecord['sptx_groupsplitactivityid'];
          List<dynamic> updatedActivityList =
              List.from(groupActivityFromFirestore);
          for (int i = 0; i < updatedActivityList.length; i++) {
            if (updatedActivityList[i]['sptx_groupsplitactivityid'] ==
                targetId) {
              updatedActivityList[i]['sptx_status'] = "rejected";
            }
          }
          firebaseTransaction.update(
              FirebaseFirestore.instance
                  .collection('groups')
                  .doc(groupuid),
              {"sptx_groupactivity": updatedActivityList});

          for (int i = 0; i < groupMembersFromFireStore.length; i++) {
            if (groupMembersFromFireStore[i]['sptx_membertype'] == 'guest') {
              continue;
            }
            for (int j = 0; j < individualActivityList[i].length; j++) {
              if (individualActivityList[i][j]['sptx_groupsplitactivityid'] ==
                  targetId) {
                individualActivityList[i][j]['sptx_status'] = "rejected";
              }
            }
            firebaseTransaction.update(
                FirebaseFirestore.instance
                    .collection('users')
                    .doc(groupMembersFromFireStore[i]['sptx_groupmemberuid']),
                {"sptx_activity": individualActivityList[i]});
          }
        });
      });
      return true;
    } catch (e) {
      return false;
    }
  }

  static Future<bool> confirmSettlement(String groupuid, dynamic activityRecord) async {
    try {
      await RetryPolicy.retry(() async {
        await FirebaseFirestore.instance
            .runTransaction((firebaseTransaction) async {
          DocumentSnapshot doc = await firebaseTransaction.get(FirebaseFirestore
              .instance
              .collection('groups')
              .doc(groupuid));
          if (!doc.exists) return false;
          final data = doc.data() as Map<String, dynamic>;

          List<dynamic> transactionsFromFireStore =
              data['sptx_groupsplittransactions'] ?? [];
          List<dynamic> groupActivityFromFirestore =
              data['sptx_groupactivity'] ?? [];
          List<dynamic> groupMembersFromFireStore =
              data['sptx_groupmembers'] ?? [];

          List<dynamic> individualGroupsList = [];
          List<dynamic> individualActivityList = [];

          for (int i = 0; i < groupMembersFromFireStore.length; i++) {
            if (groupMembersFromFireStore[i]['sptx_membertype'] == 'guest') {
              individualGroupsList.add(null);
              individualActivityList.add(null);
              continue;
            }
            DocumentSnapshot userDoc = await firebaseTransaction.get(
                FirebaseFirestore.instance
                    .collection('users')
                    .doc(groupMembersFromFireStore[i]['sptx_groupmemberuid']));
            if (userDoc.exists) {
              final userData = userDoc.data() as Map<String, dynamic>;
              individualGroupsList.add(userData['sptx_groups'] ?? []);
              individualActivityList.add(userData['sptx_activity'] ?? []);
            } else {
              throw Exception("Unable to fetch certain user data");
            }
          }

          String transactionid = activityRecord['sptx_groupsplitactivityid'];
          String transactionAmount =
              activityRecord['sptx_splittotalamount'].toString();

          List<dynamic> updatedTransactionsList =
              List.from(transactionsFromFireStore);
          List<dynamic> updatedActivityList =
              List.from(groupActivityFromFirestore);
          List<dynamic> settlementList = [];

          final payerUid = activityRecord['sptx_paykorecheuid'];
          final payerUsername = activityRecord['sptx_paykorechename'];
          final payeeUid = activityRecord['sptx_returnkorbeuid'];
          final payeeUsername = activityRecord['sptx_returnkorbename'] ?? "";

          dynamic transactionData = {
            "sptx_groupsplitactivityid": transactionid,
            "sptx_paykorecheuid": payerUid,
            "sptx_paykorechename": payerUsername,
            "sptx_returnkorbeuid": payeeUid,
            "sptx_returnkorbename": payeeUsername,
            "sptx_thistransactionamount": transactionAmount,
          };

          dynamic settlementEntry = {
            "sptx_returnkorbeuid": payeeUid,
            "sptx_returnkorbename": payeeUsername,
            "sptx_returnamount": transactionAmount,
          };

          for (int i = 0; i < updatedActivityList.length; i++) {
            if (updatedActivityList[i]['sptx_groupsplitactivityid'] ==
                transactionid) {
              updatedActivityList[i]['sptx_status'] = "confirmed";
            }
          }

          updatedTransactionsList.add(transactionData);
          settlementList.add(settlementEntry);

          firebaseTransaction.set(
              FirebaseFirestore.instance
                  .collection('groups')
                  .doc(groupuid)
                  .collection('transactions')
                  .doc(transactionid),
              {
                "sptx_groupsplitactivityid": transactionid,
                "sptx_groupsplittimestamp": Timestamp.now(),
                "sptx_paykorecheuid": payerUid,
                "sptx_paykorechename": payerUsername,
                "sptx_splittotalamount": transactionAmount,
                "sptx_splitreason": "Repay",
                "sptx_splitdescription": activityRecord['sptx_splitdescription'] ?? "",
                "sptx_activitytype": "repay",
                "sptx_splitcategory": "Repay",
                "sptx_splitmap": activityRecord['sptx_splitmap'],
                "sptx_status": "confirmed",
                "sptx_splithistory": [
                  {
                    "sptx_historyamount": transactionAmount,
                    "sptx_historyreason": "Repay",
                    "sptx_historydescription": activityRecord['sptx_splitdescription'] ?? "",
                    "sptx_paykorecheuid": payerUid,
                    "sptx_paykorechename": payerUsername,
                    "sptx_splitsellementlist": settlementList,
                    "spltx_splittime": Timestamp.now(),
                  }
                ],
              });

          firebaseTransaction.update(
              FirebaseFirestore.instance
                  .collection('groups')
                  .doc(groupuid),
              {
                "sptx_groupsplittransactions": updatedTransactionsList,
                "sptx_groupactivity": updatedActivityList,
              });

          for (int i = 0; i < groupMembersFromFireStore.length; i++) {
            if (groupMembersFromFireStore[i]['sptx_membertype'] == 'guest') {
              continue;
            }
            double groupDelta = 0.0;
            for (int j = 0; j < individualActivityList[i].length; j++) {
              if (individualActivityList[i][j]['sptx_groupsplitactivityid'] ==
                  transactionid) {
                individualActivityList[i][j]['sptx_status'] = "confirmed";
              }
            }
            for (int j = 0; j < updatedTransactionsList.length; j++) {
              if (updatedTransactionsList[j]['sptx_paykorecheuid'] ==
                  groupMembersFromFireStore[i]['sptx_groupmemberuid']) {
                groupDelta += double.parse(
                    updatedTransactionsList[j]['sptx_thistransactionamount']);
              }
              if (updatedTransactionsList[j]['sptx_returnkorbeuid'] ==
                  groupMembersFromFireStore[i]['sptx_groupmemberuid']) {
                groupDelta -= double.parse(
                    updatedTransactionsList[j]['sptx_thistransactionamount']);
              }
            }

            double totalIndividualDelta = 0.0;
            for (var j = 0; j < individualGroupsList[i].length; j++) {
              if (individualGroupsList[i][j]['sptx_groupuid'] ==
                  groupuid) {
                individualGroupsList[i][j]['sptx_groupdelta'] = (groupDelta);
                totalIndividualDelta += (groupDelta);
              } else {
                totalIndividualDelta +=
                    (individualGroupsList[i][j]['sptx_groupdelta'] ?? 0);
              }
            }

            firebaseTransaction.update(
                FirebaseFirestore.instance
                    .collection('users')
                    .doc(groupMembersFromFireStore[i]['sptx_groupmemberuid']),
                {
                  "sptx_groups": individualGroupsList[i],
                  "sptx_delta": totalIndividualDelta,
                  "sptx_activity": individualActivityList[i],
                });
          }
        });
      });
      return true;
    } catch (e) {
      print("SettlementService CONFIRM ERROR: $e");
      rethrow;
    }
  }
}
