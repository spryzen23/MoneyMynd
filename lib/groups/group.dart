import 'package:moneymynd/services/settlement_service.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_dialogs/dialogs.dart';
import 'package:material_dialogs/widgets/buttons/icon_button.dart';
import 'package:material_dialogs/widgets/buttons/icon_outline_button.dart';
import 'package:moneymynd/constants.dart';
import 'package:random_avatar/random_avatar.dart';
import 'package:moneymynd/groups/groupconstants.dart';
import 'package:moneymynd/groups/groupdetails.dart';
import 'package:moneymynd/groups/grouptransactiondetail.dart';
import 'package:moneymynd/groups/initiatesplit.dart';
import 'package:rxdart/rxdart.dart';
import 'package:moneymynd/groups/syncwithnotebook.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:csv/csv.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:io';
import 'package:share_plus/share_plus.dart';
import 'dart:convert';
import 'package:universal_html/html.dart' as html;
import 'package:moneymynd/groups/settlement_celebration.dart';

double _asDouble(dynamic value) {
  if (value is num) {
    return value.toDouble();
  }
  return double.tryParse(value?.toString() ?? '') ?? 0.0;
}

class Group extends StatefulWidget {
  final String groupuid;
  final String groupname;

  const Group({
    required this.groupuid,
    required this.groupname,
    super.key,
  });

  @override
  State<Group> createState() => _GroupState();
}

class _GroupState extends State<Group> {
  bool toggle = true;
  bool _simplified = false;
  bool _loading = false;
  bool _showCode = false;

  List<String> monthNames = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec'
  ];

  double calculateAreOwedAmount(List<dynamic> list) {
    double total = 0.0;
    String myUid = FirebaseAuth.instance.currentUser!.uid.toString();
    for (var item in list) {
      if (item['sptx_paykorecheuid'] == myUid) {
        total += double.parse(item['sptx_transactionamount'].toString());
      }
    }
    return total;
  }

  double calculateOweAmount(List<dynamic> list) {
    double total = 0.0;
    String myUid = FirebaseAuth.instance.currentUser!.uid.toString();
    for (var item in list) {
      if (item['sptx_returnkorbeuid'] == myUid) {
        total += double.parse(item['sptx_transactionamount'].toString());
      }
    }
    return total;
  }

  List<dynamic> transactions = [];
  List<dynamic> activity = [];
  List<dynamic> grpmembers = [];

  Future<void> _exportToCSV(
      List<dynamic> activityData, String groupName) async {
    List<List<dynamic>> rows = [];
    rows.add(["Date", "Category", "Reason", "Payer", "Amount", "Description"]);

    for (var act in activityData) {
      String date = "";
      if (act['sptx_groupsplittimestamp'] != null) {
        DateTime dt = DateTime.fromMillisecondsSinceEpoch(
            act['sptx_groupsplittimestamp'].seconds * 1000);
        date = "${dt.day}/${dt.month}/${dt.year}";
      }
      String category = act['sptx_splitcategory']?['name'] ?? "";
      String reason = act['sptx_splitreason'] ?? "";
      String payer = act['sptx_paykorechename'] ?? "";
      String amount = act['sptx_splittotalamount']?.toString() ?? "0";
      String desc = act['sptx_splitdescription'] ?? "";

      rows.add([date, category, reason, payer, amount, desc]);
    }

    String csv = const ListToCsvConverter().convert(rows);

    if (kIsWeb) {
      final bytes = utf8.encode(csv);
      final blob = html.Blob([bytes], 'text/csv');
      final url = html.Url.createObjectUrlFromBlob(blob);
      final anchor = html.AnchorElement(href: url)
        ..setAttribute(
            'download', '${groupName.replaceAll(' ', '_')}_report.csv')
        ..click();
      html.Url.revokeObjectUrl(url);
    } else {
      final directory = await getApplicationDocumentsDirectory();
      final path =
          "${directory.path}/${groupName.replaceAll(' ', '_')}_report.csv";
      final file = File(path);
      await file.writeAsString(csv);
      await Share.shareXFiles([XFile(path)],
          text: 'Here is the expense report for $groupName');
    }
  }

  Future<void> calculateCurrentUserTotalDelta() async {
    try {
      await RetryPolicy.retry(() async {
        await FirebaseFirestore.instance.runTransaction((transaction) async {
          DocumentSnapshot doc2 = await FirebaseFirestore.instance
              .collection('users')
              .doc(FirebaseAuth.instance.currentUser!.uid.toString())
              .get();

          if (doc2.exists) {
            double totalDeltaForCurrentUser = 0.0;
            final data2 = doc2.data() as Map<String, dynamic>;
            List<dynamic> allGroupsOfTheCurrentUser = data2['groups'] ?? [];

            for (int j = 0; j < allGroupsOfTheCurrentUser.length; j++) {
              totalDeltaForCurrentUser +=
                  _asDouble(allGroupsOfTheCurrentUser[j]['groupdelta']);
            }

            await FirebaseFirestore.instance
                .collection('users')
                .doc(FirebaseAuth.instance.currentUser!.uid.toString())
                .update({
              "delta": totalDeltaForCurrentUser,
            });
          } else {
            throw Exception("User document for found");
          }
        }).then((value) => {
              SnackbarUtils.SimpleSnackBar(
                  context: context,
                  message: "Current user delta calculated successfully !!",
                  backgroundColor: AppColors.primary,
                  textColor: AppColors.black),
            });
      });
      return;
    } catch (e) {
      SnackbarUtils.SimpleSnackBar(
          context: context,
          message: "Failed to calculate delta !!",
          backgroundColor: AppColors.white,
          textColor: AppColors.error);
      return;
    }
  }

  Future<void> hardRefreshForGeneratingDebtListAndCalculatingDelta() async {
    try {
      if (mounted) {
        setState(() {
          _loading = true;
        });
      }
      generateDebtListFromTheListOfTransactions(widget.groupuid)
          .then((response) async {
        if (response) {
          SnackbarUtils.SimpleSnackBar(
              context: context,
              message: "Debt list generated successfully !!",
              backgroundColor: AppColors.black,
              textColor: AppColors.white);
        } else {
          SnackbarUtils.SimpleSnackBar(
              context: context,
              message: "Failed to generate debt list !!",
              backgroundColor: AppColors.white,
              textColor: AppColors.error);
        }
      });
    } catch (error) {
      SnackbarUtils.SimpleSnackBar(
          context: context,
          message: "Failed to generate debt list !!",
          backgroundColor: AppColors.white,
          textColor: AppColors.error);
      return;
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }

    try {
      if (mounted) {
        setState(() {
          _loading = true;
        });
      }
      DocumentSnapshot doc = await FirebaseFirestore.instance
          .collection('groups')
          .doc(widget.groupuid) // Replace with your actual document ID
          .get();

      if (doc.exists) {
        // Additional check to ensure doc.data() is not null
        if (doc.data() == null) {
          SnackbarUtils.SimpleSnackBar(
              context: context,
              message: "Failed to find required document !!",
              backgroundColor: AppColors.white,
              textColor: AppColors.error);
          return;
        }

        final data = doc.data() as Map<String, dynamic>;

        // Extract 'transactions' field safely

        if (data['sptx_groupsplittransactions'] == null ||
            data['sptx_groupmembers'] == null) {
          throw Exception(
              "Required details could not be found, please retry !!");
        }

        List<dynamic> transactionsFromFireStore =
            data['sptx_groupsplittransactions'];
        List<dynamic> groupMembersFromFireStore = data['sptx_groupmembers'];

        for (int i = 0; i < groupMembersFromFireStore.length; i++) {
          double deltaForThisMemberInThisGroup = 0.0;

          for (int j = 0; j < transactionsFromFireStore.length; j++) {
            var currentTransaction = transactionsFromFireStore[j];

            var currentTransactionAmountAsString =
                currentTransaction['sptx_thistransactionamount']?.toString() ??
                    '0';
            double amount =
                double.tryParse(currentTransactionAmountAsString) ?? 0.0;

            if (currentTransaction['sptx_paykorecheuid'] ==
                groupMembersFromFireStore[i]['sptx_groupmemberuid']) {
              deltaForThisMemberInThisGroup += amount;
            }
            if (currentTransaction['sptx_returnkorbeuid'] ==
                groupMembersFromFireStore[i]['sptx_groupmemberuid']) {
              deltaForThisMemberInThisGroup -= amount;
            }
          }

          try {
            await RetryPolicy.retry(() async {
              await FirebaseFirestore.instance
                  .runTransaction((transaction) async {
                DocumentSnapshot doc2 = await FirebaseFirestore.instance
                    .collection('users')
                    .doc(
                        '${groupMembersFromFireStore[i]['sptx_groupmemberuid']}')
                    .get();

                if (doc2.exists) {
                  double totalDeltaForCurrentUser = 0.0;

                  final data2 = doc2.data() as Map<String, dynamic>;
                  List<dynamic> userGroups = data2['sptx_groups'] ?? [];

                  for (int j = 0; j < userGroups.length; j++) {
                    if (userGroups[j]['sptx_groupuid'] == widget.groupuid) {
                      userGroups[j]['sptx_groupdelta'] =
                          deltaForThisMemberInThisGroup;
                      totalDeltaForCurrentUser += deltaForThisMemberInThisGroup;
                      await FirebaseFirestore.instance
                          .collection('users')
                          .doc(
                              '${groupMembersFromFireStore[i]['sptx_groupmemberuid']}')
                          .update({
                        "sptx_groups": userGroups,
                      });
                    } else {
                      totalDeltaForCurrentUser +=
                          _asDouble(userGroups[j]['sptx_delta']);
                    }

                    await FirebaseFirestore.instance
                        .collection('users')
                        .doc(
                            '${groupMembersFromFireStore[i]['sptx_groupmemberuid']}')
                        .update({
                      "sptx_delta": totalDeltaForCurrentUser,
                    });
                  }
                } else {
                  throw Exception(
                      'User document does not exist for ${groupMembersFromFireStore[i]['sptx_groupmemberuid']}');
                }
              }).then((value) => {
                        SnackbarUtils.SimpleSnackBar(
                            context: context,
                            message: "Updated delta successfully !!",
                            backgroundColor: AppColors.primary,
                            textColor: AppColors.black),
                        //Navigator.pop(context),
                      });
            });
          } catch (error) {
            SnackbarUtils.SimpleSnackBar(
                context: context,
                message: "Failed to update delta !!",
                backgroundColor: AppColors.white,
                textColor: AppColors.error);

            rethrow;
          }
        }
      } else {
        SnackbarUtils.SimpleSnackBar(
            context: context,
            message: "Failed to find required document !!",
            backgroundColor: AppColors.white,
            textColor: AppColors.error);
        throw Exception('Document does not exist');
      }
    } catch (error) {
      SnackbarUtils.SimpleSnackBar(
          context: context,
          message: "Hard refresh failed !!",
          backgroundColor: AppColors.white,
          textColor: AppColors.error);
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  // main transactions
  Future<String?> initiateSettlement(
      dynamic record, String transactionAmount) async {
    if (mounted) setState(() { _loading = true; });
    String? res;
    try {
      res = await SettlementService.initiateSettlement(widget.groupuid, record, transactionAmount);
    } catch (e) {
      if (mounted) {
        SnackbarUtils.SimpleSnackBar(
            context: context,
            message: e.toString().replaceAll("Exception: ", ""),
            backgroundColor: AppColors.white,
            textColor: AppColors.error);
      }
    } finally {
      if (mounted) setState(() { _loading = false; });
    }
    return res;
  }

  Future<bool> rejectSettlement(dynamic activityRecord) async {
    if (mounted) setState(() { _loading = true; });
    bool res = await SettlementService.rejectSettlement(widget.groupuid, activityRecord);
    if (mounted) setState(() { _loading = false; });
    return res;
  }

  Future<bool> confirmSettlement(dynamic activityRecord) async {
    if (mounted) setState(() { _loading = true; });
    bool res = await SettlementService.confirmSettlement(widget.groupuid, activityRecord);
    if (mounted) setState(() { _loading = false; });
    return res;
  }

  //  dialog-box functions
  Future<void> repayDebtScenario(
      dynamic record, List<dynamic> nicknames) async {
    final TextEditingController _inputController = TextEditingController();

    Dialogs.materialDialog(
      title: null, // Title at the top
      msg: null,
      color: Colors.white,
      context: context,
      customView: Container(
        padding: EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(height: 32),
            Wrap(
              children: [
                Text(
                  'How much did you pay to ',
                  style: TextStyle(fontSize: 12, color: Colors.black),
                ),
                Text(
                  '${revealNickName(record["sptx_returnkorbeuid"], record["sptx_returnkorbeusername"], nicknames, false)}',
                  style: TextStyle(
                      fontSize: 12,
                      color: Colors.black,
                      fontFamily: 'Montserrat_500'),
                ),
              ],
            ),
            SizedBox(
              height: 16,
            ),
            Text(
              "UpiId Provided : ",
              style: TextStyle(
                  color: AppColors.black,
                  fontFamily: 'Montserrat_400',
                  fontSize: 12),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  "${widget.groupuid}",
                  style: TextStyle(
                      color: AppColors.black,
                      fontFamily: 'Montserrat_500',
                      fontSize: 12),
                ),
                SizedBox(width: 8),
                InkWell(
                  onTap: () {
                    Clipboard.setData(
                        ClipboardData(text: "${widget.groupuid}"));
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Copied to clipboard!'),
                        duration: Duration(seconds: 2),
                      ),
                    );
                  },
                  child: Container(
                      decoration: BoxDecoration(
                          border: Border.all(
                            width: 0.5,
                            color: AppColors.black,
                          ),
                          borderRadius: BorderRadius.circular(4)),
                      padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                      child: Text(
                        "Copy",
                        style: TextStyle(fontSize: 12),
                      )),
                )
              ],
            ),
            SizedBox(
                height: 16), // Spacing between the message and the input field
            TextField(
              controller: _inputController,
              decoration: InputDecoration(
                hintText: 'Akshay S. Raju',
                hintStyle:
                    TextStyle(color: Colors.grey, fontFamily: 'Montserrat_400'),
                labelText: 'Amount*',
                labelStyle: TextStyle(
                    color: AppColors.black, fontFamily: 'Montserrat_400'),
                floatingLabelBehavior: FloatingLabelBehavior.always,
                border: OutlineInputBorder(
                  borderSide: BorderSide(color: AppColors.black),
                  borderRadius: BorderRadius.all(Radius.circular(8.0)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderSide: BorderSide(color: AppColors.black),
                  borderRadius: BorderRadius.all(Radius.circular(8.0)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderSide: BorderSide(color: AppColors.black),
                  borderRadius: BorderRadius.all(Radius.circular(8.0)),
                ),
                prefixIcon: Icon(
                  Icons.supervised_user_circle_rounded,
                  color: AppColors.black,
                  size: 20,
                ),
                contentPadding:
                    EdgeInsets.symmetric(vertical: 4.0, horizontal: 8.0),
              ),
              style: TextStyle(fontSize: 12),
            ),
          ],
        ),
      ),
      actions: [
        IconsOutlineButton(
          onPressed: () {
            Navigator.of(context).pop(); // Close dialog
          },
          text: 'Cancel',
          iconData: Icons.cancel_outlined,
          textStyle: TextStyle(color: Colors.grey),
          iconColor: Colors.grey,
        ),
        IconsButton(
          onPressed: () async {
            String amount = _inputController.text.trim().toString();
            await SettlementService.initiateSettlement(
                    widget.groupuid, record, amount)
                .then((ans) async {
              if (ans != null) {
                SnackbarUtils.AwesomeSnackBar(
                    context: context,
                    title: "Success !!",
                    message: "Updated activity successfully !!",
                    contentType: ContentType.success);
                try {
                  generateDebtListFromTheListOfTransactions(widget.groupuid)
                      .then((response) async {
                    if (response) {
                      SnackbarUtils.SimpleSnackBar(
                          context: context,
                          message: "Debt list generated successfully !!",
                          backgroundColor: AppColors.black,
                          textColor: AppColors.white);
                    } else {
                      SnackbarUtils.SimpleSnackBar(
                          context: context,
                          message: "Failed to generate debt list !!",
                          backgroundColor: AppColors.white,
                          textColor: AppColors.error);
                    }
                  });
                } catch (error) {
                  SnackbarUtils.SimpleSnackBar(
                      context: context,
                      message: "Failed to generate debt list !!",
                      backgroundColor: AppColors.white,
                      textColor: AppColors.error);
                }
                
                // Show Notebook Sync Dialog
                Navigator.of(context).pop(); // Close dialog first
                await syncTransactionWithNotebookDialog(
                   amount, 
                   "Repay", 
                   "Settled debt", 
                   widget.groupname,
                   ans // transaction id
                );
                return; // early return because we already popped
              } else {
                SnackbarUtils.AwesomeSnackBar(
                    context: context,
                    title: "Snap !!",
                    message: "Failed to update activity !!",
                    contentType: ContentType.failure);
              }
            });
            ;
            Navigator.of(context).pop(); // Close dialog
          },
          text: "Submit",
          iconData: Icons.check,
          color: AppColors.primary,
          textStyle: TextStyle(color: Colors.white),
          iconColor: Colors.white,
        ),
      ],
    );
  }

  Future<void> syncTransactionWithNotebookDialog(String amount, String reason, String description, String groupname, String synctransactionid) async {
    Dialogs.materialDialog(msg: 'Do you want to sync this transaction with any notebook ?', title: "Sync With Notebook!!", color: Colors.white, context: context, dialogWidth: kIsWeb ? 0.3 : null, onClose: (value) => print("returned value is '$value'"), actions: [
      IconsOutlineButton(
        onPressed: () {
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
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => SyncWithNotebook(
                myshare: amount,
                reason: reason,
                description: description,
                groupuid: widget.groupuid,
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

  Future<void> paymentReceivedScenario(dynamic record) async {
    Dialogs.materialDialog(
        msg: 'Have you received this payment',
        title: "Received ?",
        color: Colors.white,
        context: context,
        dialogWidth: kIsWeb ? 0.3 : null,
        onClose: (value) => print("returned value is '${value}'"),
        actions: [
          IconsOutlineButton(
            onPressed: () {
              Navigator.of(context).pop();
            },
            text: 'No',
            iconData: Icons.cancel_outlined,
            textStyle: TextStyle(color: Colors.grey),
            iconColor: Colors.grey,
          ),
          IconsButton(
            onPressed: () async {
              await initiateSettlement(
                      record, record['sptx_transactionamount'].toString())
                  .then((ans) async {
                if (ans != null) {
                  SnackbarUtils.AwesomeSnackBar(
                      context: context,
                      title: "Success !!",
                      message: "Updated activity successfully !!",
                      contentType: ContentType.success);
                  try {
                    generateDebtListFromTheListOfTransactions(widget.groupuid)
                        .then((response) async {
                      if (response) {
                        SnackbarUtils.SimpleSnackBar(
                            context: context,
                            message: "Debt list generated successfully !!",
                            backgroundColor: AppColors.black,
                            textColor: AppColors.white);
                      } else {
                        SnackbarUtils.SimpleSnackBar(
                            context: context,
                            message: "Failed to generate debt list !!",
                            backgroundColor: AppColors.white,
                            textColor: AppColors.error);
                      }
                    });
                  } catch (error) {
                    SnackbarUtils.SimpleSnackBar(
                        context: context,
                        message: "Failed to generate debt list !!",
                        backgroundColor: AppColors.white,
                        textColor: AppColors.error);
                  }
                } else {
                  SnackbarUtils.AwesomeSnackBar(
                      context: context,
                      title: "Snap !!",
                      message: "Failed to update activity !!",
                      contentType: ContentType.failure);
                }
              });

              Navigator.of(context).pop();
            },
            text: "Yes",
            iconData: Icons.delete,
            color: AppColors.primary,
            textStyle: TextStyle(color: Colors.white),
            iconColor: Colors.white,
          ),
        ]);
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
            if ((snapshot.data?['groupdata'] == null) ||
                (snapshot.data?['userdata'] == null)) {
              return SomethingNullPage();
            }

            final groupdata =
                snapshot.data?['groupdata'] as Map<String, dynamic>;
            final userdata = snapshot.data?['userdata'] as Map<String, dynamic>;

            if ((userdata['sptx_nicknames'] == null) ||
                (groupdata['sptx_groupname'] == null) ||
                (groupdata['sptx_groupactivity'] == null)) {
              return SomethingNullPage();
            }

            List<dynamic> nicknames = userdata['sptx_nicknames'];
            String name = groupdata['sptx_groupname'];
            List<dynamic> activity = groupdata['sptx_groupactivity'];

            List<dynamic> filteredDirectSettle =
                groupdata['sptx_directbalancingtransactions']
                    .where((transaction) {
              return ((transaction['sptx_paykorecheuid'] ==
                      FirebaseAuth.instance.currentUser!.uid.toString()) ||
                  (transaction['sptx_returnkorbeuid'] ==
                      FirebaseAuth.instance.currentUser!.uid.toString()));
            }).toList();

            List<dynamic> filteredOptimizedSettle =
                groupdata['sptx_optimizedbalancingtransactions']
                    .where((transaction) {
              return ((transaction['sptx_paykorecheuid'] ==
                      FirebaseAuth.instance.currentUser!.uid.toString()) ||
                  (transaction['sptx_returnkorbeuid'] ==
                      FirebaseAuth.instance.currentUser!.uid.toString()));
            }).toList();

            return Scaffold(
                resizeToAvoidBottomInset: false,
                extendBody: true,
                backgroundColor: Theme.of(context).colorScheme.background,
                body: SizedBox.expand(
                  child: Stack(
                    children: [
                      _loading
                          ? LoadingPage()
                          : SingleChildScrollView(
                            child: Container(
                                margin: EdgeInsets.only(top: 40.0, bottom: 90.0),
                            padding: EdgeInsets.only(left: 12.0, right: 12.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  // padding: EdgeInsets.only(left: 16.0, right: 16.0),
                                  margin: EdgeInsets.only(bottom: 12.0),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.center,
                                    children: [
                                                                            InkWell(
                                        onTap: () {
                                          Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                  builder: (context) =>
                                                      GroupDetails(
                                                          groupuid: widget
                                                              .groupuid,
                                                          groupname: widget
                                                              .groupname)));
                                        },
                                        child: Row(
                                          children: [
                                            Container(
                                              decoration: BoxDecoration(
                                                  border: Border.all(
                                                      color: AppColors
                                                          .primary,
                                                      width: 0.5),
                                                  borderRadius:
                                                      BorderRadius
                                                          .circular(16)),
                                              padding: EdgeInsets.all(2),
                                              child: Icon(
                                                _showCode
                                                    ? Icons.info_rounded
                                                    : Icons.settings,
                                                color: AppColors.primary,
                                              ),
                                            ),
                                            SizedBox(
                                              width: 8.0,
                                            ),
                                            Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  '${name}',
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                      fontFamily:
                                                          'Montserrat_600',
                                                      fontSize: 20,
                                                      color:
                                                          AppColors.black),
                                                ),
                                                Text(
                                                  "Group expense tracker !!",
                                                  style: TextStyle(fontFamily: 'Montserrat_600', fontSize: 8, color: Colors.black87),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                      Row(
                                        children: [
                                          InkWell(
                                            onTap: () {
                                              if (toggle) {
                                                hardRefreshForGeneratingDebtListAndCalculatingDelta();
                                                SnackbarUtils.SimpleSnackBar(context: context, message: "Re-evaluating debts...", backgroundColor: AppColors.primary, textColor: AppColors.black);
                                              } else {
                                                setState(() {
                                                  _simplified = !_simplified;
                                                });
                                              }
                                            },
                                            child: Container(
                                              padding: EdgeInsets.symmetric(horizontal: 12.0, vertical: 6.0),
                                              decoration: BoxDecoration(
                                                color: Colors.transparent,
                                                borderRadius: BorderRadius.circular(12.0),
                                                border: Border.all(color: AppColors.primary, width: 1.0)
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(
                                                    toggle ? Icons.cached_rounded : (_simplified ? Icons.format_list_bulleted_rounded : Icons.auto_awesome_rounded),
                                                    color: AppColors.primary,
                                                    size: 16,
                                                  ),
                                                  SizedBox(width: 6),
                                                  Text(
                                                    toggle ? "Re-evaluate" : (_simplified ? "Show all" : "Simplify"),
                                                    style: TextStyle(fontFamily: 'Montserrat_500', fontSize: 12, color: AppColors.primary),
                                                  )
                                                ],
                                              )
                                            ),
                                          ),

                                        ],
                                      )
                                    ],
                                  ),
                                ),


                                Container(
                                  padding: EdgeInsets.only(
                                      top: 16.0, bottom: 4.0, left: 8.0, right: 8.0),
                                  margin: EdgeInsets.only(bottom: 8.0),
                                  child: Row(
                                    children: [
                                      Flexible(
                                          child: InkWell(
                                        onTap: () {
                                          setState(() {
                                            toggle = true;
                                          });
                                        },
                                        child: Container(
                                            height: 36,
                                            decoration: BoxDecoration(
                                                color: toggle
                                                    ? AppColors.primary
                                                    : Colors.transparent,
                                                borderRadius:
                                                    BorderRadius.circular(8.0),
                                                border: Border.all(
                                                    color: AppColors.primary,
                                                    width: 1.0)),
                                            child: Center(
                                              child: Text(
                                                'Activity',
                                                style: TextStyle(
                                                    color: toggle
                                                        ? Colors.white
                                                        : AppColors.black,
                                                    fontFamily:
                                                        'Montserrat_500',
                                                    fontSize: 16.0),
                                              ),
                                            )),
                                      )),
                                      SizedBox(
                                        width: 12.0,
                                      ),
                                      Flexible(
                                          child: InkWell(
                                        onTap: () {
                                          setState(() {
                                            toggle = false;
                                          });
                                        },
                                        child: Container(
                                            height: 36,
                                            decoration: BoxDecoration(
                                                color: toggle
                                                    ? Colors.transparent
                                                    : AppColors.primary,
                                                borderRadius:
                                                    BorderRadius.circular(8.0),
                                                border: Border.all(
                                                    color: AppColors.primary,
                                                    width: 1.0)),
                                            child: Center(
                                              child: Text(
                                                'Settle-Up',
                                                style: TextStyle(
                                                    color: toggle
                                                        ? AppColors.black
                                                        : Colors.white,
                                                    fontFamily:
                                                        'Montserrat_500',
                                                    fontSize: 16.0),
                                              ),
                                            )),
                                      )),
                                    ],
                                  ),
                                ),
                                if (toggle)
                                  (activity.length == 0)
                                      ? NoActivityPage(
                                          isbuttonneeded: true,
                                          groupuid: widget.groupuid,
                                        )
                                      : ListView.separated(
                                          padding: EdgeInsets.only(top: 16),
                                          shrinkWrap: true,
                                          physics:
                                              NeverScrollableScrollPhysics(),
                                          reverse: true,
                                          itemCount: activity.length,
                                          itemBuilder: (context, index) {
                                            return Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                if (index == activity.length - 1 ||
                                                    (DateTime.fromMillisecondsSinceEpoch(activity[index + 1]['sptx_groupsplittimestamp'].seconds * 1000).day !=
                                                        DateTime.fromMillisecondsSinceEpoch(activity[index]['sptx_groupsplittimestamp'].seconds * 1000)
                                                            .day) ||
                                                    (DateTime.fromMillisecondsSinceEpoch(
                                                                activity[index + 1]['sptx_groupsplittimestamp'].seconds *
                                                                    1000)
                                                            .month !=
                                                        DateTime.fromMillisecondsSinceEpoch(
                                                                activity[index]['sptx_groupsplittimestamp']
                                                                        .seconds *
                                                                    1000)
                                                            .month) ||
                                                    (DateTime.fromMillisecondsSinceEpoch(
                                                                activity[index + 1]['sptx_groupsplittimestamp'].seconds * 1000)
                                                            .year !=
                                                        DateTime.fromMillisecondsSinceEpoch(activity[index]['sptx_groupsplittimestamp'].seconds * 1000).year))
                                                  Container(
                                                    margin: EdgeInsets.only(
                                                        bottom: 8.0, top: 4.0),
                                                    padding:
                                                        EdgeInsets.symmetric(
                                                            horizontal: 12.0,
                                                            vertical: 4.0),
                                                    decoration: BoxDecoration(
                                                        color: Colors.grey[200],
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(16)),
                                                    child: Text(
                                                      "${DateTime.fromMillisecondsSinceEpoch(activity[index]['sptx_groupsplittimestamp'].seconds * 1000).day} ${monthNames[DateTime.fromMillisecondsSinceEpoch(activity[index]['sptx_groupsplittimestamp'].seconds * 1000).month - 1]} ${DateTime.fromMillisecondsSinceEpoch(activity[index]['sptx_groupsplittimestamp'].seconds * 1000).year}",
                                                      style: TextStyle(
                                                        color: AppColors.black,
                                                        fontFamily:
                                                            'Montserrat_500',
                                                        fontSize: 10,
                                                      ),
                                                    ),
                                                  ),
                                                InkWell(
                                                  onTap: () {
                                                    Navigator.push(
                                                        context,
                                                        MaterialPageRoute(
                                                            builder: (context) => GroupTransactionDetail(
                                                                transactionid:
                                                                    activity[
                                                                            index]
                                                                        [
                                                                        'sptx_groupsplitactivityid'].toString(),
                                                                groupid: widget
                                                                    .groupuid)));
                                                  },
                                                  child: Container(
                                                    margin: EdgeInsets.only(bottom: 12),
                                                    padding: EdgeInsets.symmetric(horizontal: 16.0, vertical: 10.0),
                                                    decoration: BoxDecoration(
                                                      color: Colors.white,
                                                      borderRadius: BorderRadius.circular(16.0),
                                                      border: Border.all(color: Colors.grey.shade300, width: 0.5),
                                                      boxShadow: [
                                                        BoxShadow(
                                                          color: Colors.black.withOpacity(0.02),
                                                          blurRadius: 10.0,
                                                          offset: Offset(0, 4),
                                                        ),
                                                      ],
                                                    ),
                                                    child: Column(
                                                      crossAxisAlignment: CrossAxisAlignment.start,
                                                      children: [
                                                        // Top Row
                                                        Row(
                                                          crossAxisAlignment: CrossAxisAlignment.center,
                                                          children: [
                                                            Text(
                                                              "${activity[index]['sptx_splitcategory']['emoji'] ?? activity[index]['sptx_splitcategory']['name'][0]}",
                                                              style: TextStyle(fontSize: 32),
                                                            ),
                                                            SizedBox(width: 12),
                                                            Expanded(
                                                              child: Column(
                                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                                children: [
                                                                  Text(
                                                                    "${activity[index]['sptx_splitreason']}",
                                                                    style: TextStyle(fontFamily: 'Montserrat_600', fontSize: 16, color: Colors.black87),
                                                                    maxLines: 1,
                                                                    overflow: TextOverflow.ellipsis,
                                                                  ),
                                                                ],
                                                              ),
                                                            ),
                                                            SizedBox(width: 8),
                                                            Column(
                                                              crossAxisAlignment: CrossAxisAlignment.end,
                                                              children: [
                                                                Text(
                                                                  "${revealNickName(activity[index]['sptx_paykorecheuid'], activity[index]['sptx_paykorechename'], nicknames, true)} paid",
                                                                  style: TextStyle(fontFamily: 'Montserrat_400', fontSize: 12, color: Colors.grey.shade700),
                                                                ),
                                                                Text(
                                                                  "₹ ${activity[index]['sptx_splittotalamount']}",
                                                                  style: TextStyle(fontFamily: 'Montserrat_600', fontSize: 18, color: Colors.black87),
                                                                ),
                                                              ],
                                                            ),
                                                          ],
                                                        ),
                                                        SizedBox(height: 8),
                                                        // Bottom Row with Avatars and Tags
                                                        Row(
                                                          children: [
                                                            ...(() {
                                                              try {
                                                                List<String> involvedUids = (activity[index]['sptx_splitmap'] as Map<String, dynamic>).keys.toList();
                                                                List<Widget> avatars = [];
                                                                List<Color> colors = [Colors.blue.shade700, Colors.indigo.shade700, Colors.green.shade700, Colors.orange.shade700, Colors.purple.shade700];
                                                                for (int i = 0; i < involvedUids.length && i < 3; i++) {
                                                                  avatars.add(
                                                                    Container(
                                                                      margin: EdgeInsets.only(right: 2),
                                                                      decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 1.5)),
                                                                      child: ClipRRect(
                                                                        borderRadius: BorderRadius.circular(12),
                                                                        child: RandomAvatar(
                                                                          involvedUids[i],
                                                                          height: 24,
                                                                          width: 24,
                                                                        ),
                                                                      ),
                                                                    ),
                                                                  );
                                                                }
                                                                return avatars;
                                                              } catch (e) {
                                                                return [Container()];
                                                              }
                                                            })(),
                                                            if ((activity[index]['sptx_splitmap'] as Map<String, dynamic>).length > 3)
                                                              Padding(
                                                                padding: EdgeInsets.only(left: 4),
                                                                child: Text(
                                                                  "with ${(activity[index]['sptx_splitmap'] as Map<String, dynamic>).length - 3} other${((activity[index]['sptx_splitmap'] as Map<String, dynamic>).length - 3) > 1 ? 's' : ''}",
                                                                  style: TextStyle(fontFamily: 'Montserrat_500', fontSize: 12, color: Colors.grey.shade600),
                                                                ),
                                                              ),
                                                            Spacer(),
                                                            if (activity[index]['sptx_activitytype'] != 'repay')
                                                              Container(
                                                                padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                                                decoration: BoxDecoration(
                                                                  color: (activity[index]['sptx_paykorecheuid'] == FirebaseAuth.instance.currentUser!.uid.toString() || (activity[index]['sptx_splitmap'] as Map<String, dynamic>).containsKey(FirebaseAuth.instance.currentUser!.uid.toString())) ? AppColors.primary.withOpacity(0.1) : Colors.grey.shade100,
                                                                  borderRadius: BorderRadius.circular(12),
                                                                ),
                                                                child: Text(
                                                                  (activity[index]['sptx_paykorecheuid'] == FirebaseAuth.instance.currentUser!.uid.toString() || (activity[index]['sptx_splitmap'] as Map<String, dynamic>).containsKey(FirebaseAuth.instance.currentUser!.uid.toString())) ? "Involved" : "Not Involved",
                                                                  style: TextStyle(
                                                                    fontSize: 10,
                                                                    fontFamily: 'Montserrat_600',
                                                                    color: (activity[index]['sptx_paykorecheuid'] == FirebaseAuth.instance.currentUser!.uid.toString() || (activity[index]['sptx_splitmap'] as Map<String, dynamic>).containsKey(FirebaseAuth.instance.currentUser!.uid.toString())) ? AppColors.primary : Colors.grey.shade600,
                                                                  ),
                                                                ),
                                                              ),
                                                            // Repay activity logic
                                                            if (activity[index]['sptx_activitytype'] == 'repay' && activity[index]['sptx_status'] == 'pending')
                                                              Container(
                                                                child: (activity[index]['sptx_paykorecheuid'] == FirebaseAuth.instance.currentUser!.uid.toString())
                                                                    ? Row(children: [
                                                                        Icon(Icons.pending_actions, size: 14, color: Colors.orange),
                                                                        SizedBox(width: 4),
                                                                        Text("Pending", style: TextStyle(color: Colors.orange, fontSize: 10))
                                                                      ])
                                                                    : Row(children: [
                                                                        InkWell(
                                                                            onTap: () async {
                                                                              await confirmSettlement(activity[index]).then((ans) {
                                                                                if (ans) {
                                                                                  SnackbarUtils.SimpleSnackBar(context: context, message: "Payment Confirmed", backgroundColor: AppColors.primary, textColor: AppColors.black);
                                                                                  hardRefreshForGeneratingDebtListAndCalculatingDelta();
                                                                                  showSettlementCelebration(context, payerName: activity[index]['sptx_paykorechename'], amount: activity[index]['sptx_splittotalamount'].toString());
                                                                                }
                                                                              });
                                                                            },
                                                                            child: Container(padding: EdgeInsets.symmetric(horizontal: 10, vertical: 6), decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(16)), child: Text("Confirm", style: TextStyle(color: Colors.white, fontSize: 10, fontFamily: 'Montserrat_600')))),
                                                                        SizedBox(width: 8),
                                                                        InkWell(
                                                                            onTap: () async {
                                                                              await rejectSettlement(activity[index]).then((ans) {
                                                                                if (ans) SnackbarUtils.SimpleSnackBar(context: context, message: "Payment Rejected", backgroundColor: Colors.red, textColor: Colors.white);
                                                                              });
                                                                            },
                                                                            child: Container(padding: EdgeInsets.symmetric(horizontal: 10, vertical: 6), decoration: BoxDecoration(border: Border.all(color: Colors.red), borderRadius: BorderRadius.circular(16)), child: Text("Reject", style: TextStyle(color: Colors.red, fontSize: 10, fontFamily: 'Montserrat_600')))),
                                                                      ]),
                                                              ),
                                                            if (activity[index]['sptx_activitytype'] == 'repay' && activity[index]['sptx_status'] == 'rejected')
                                                              Row(children: [
                                                                Icon(Icons.cancel, size: 14, color: Colors.red),
                                                                SizedBox(width: 4),
                                                                Text("Rejected", style: TextStyle(color: Colors.red, fontSize: 10, decoration: TextDecoration.lineThrough))
                                                              ]),
                                                            if (activity[index]['sptx_activitytype'] == 'repay' && (activity[index]['sptx_status'] == 'confirmed' || activity[index]['sptx_status'] == null))
                                                              Row(children: [
                                                                Icon(Icons.check_circle, size: 14, color: Colors.green),
                                                                SizedBox(width: 4),
                                                                Text("Settled", style: TextStyle(color: Colors.green, fontSize: 10))
                                                              ]),
                                                          ],
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            );
                                          },
                                          separatorBuilder: (context, index) {
                                            return Divider(
                                              color: Colors.transparent,
                                              height: 12.8,
                                            );
                                          },
                                        ),
                                if (!toggle && !_simplified)
                                  (filteredDirectSettle.length == 0)
                                      ? NoDebtListPage()
                                      : ListView.builder(
                                          shrinkWrap: true,
                                          physics: NeverScrollableScrollPhysics(),
                                          itemCount: filteredDirectSettle.length,
                                          itemBuilder: (context, index) {
                                            bool isOwedToMe = filteredDirectSettle[index]['sptx_paykorecheuid'] == FirebaseAuth.instance.currentUser!.uid.toString();
                                            return _buildDebtCard(filteredDirectSettle[index], nicknames, isOwedToMe);
                                          },
                                        ),
                                if (!toggle && _simplified)
                                  (filteredOptimizedSettle.length == 0)
                                      ? NoDebtListPage()
                                      : ListView.builder(
                                          shrinkWrap: true,
                                          physics: NeverScrollableScrollPhysics(),
                                          itemCount: filteredOptimizedSettle.length,
                                          itemBuilder: (context, index) {
                                            bool isOwedToMe = filteredOptimizedSettle[index]['sptx_paykorecheuid'] == FirebaseAuth.instance.currentUser!.uid.toString();
                                            return _buildDebtCard(filteredOptimizedSettle[index], nicknames, isOwedToMe);
                                          },
                                        ),
                              ],
                            ))),
                    if (toggle)
                      Align(
                        alignment: Alignment.bottomCenter,
                        child: Container(
                          height: 54,
                          margin: EdgeInsets.only(bottom: 16, left: 80, right: 80),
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
                      GestureDetector(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) =>
                                  InitiateSplit(groupuid: widget.groupuid),
                            ),
                          );
                        },
                        behavior: HitTestBehavior.opaque,
                        child: Container(
                          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          decoration: BoxDecoration(color: Colors.transparent, borderRadius: BorderRadius.circular(20)),
                          child: Text("Add", style: TextStyle(color: Colors.black87, fontFamily: 'Montserrat_400')),
                        ),
                      ),
                      Container(width: 1, height: 24, color: Colors.grey.shade300),
                      GestureDetector(
                        onTap: () {
                          showModalBottomSheet(
                            context: context,
                            isScrollControlled: true,
                            backgroundColor: Colors.transparent,
                            builder: (context) {
                              return Container(
                                padding: EdgeInsets.all(24),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
                                ),
                                child: SingleChildScrollView(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Center(
                                      child: Container(
                                        width: 48,
                                        height: 6,
                                        margin: EdgeInsets.only(bottom: 16),
                                        decoration: BoxDecoration(color: Colors.grey.shade200, borderRadius: BorderRadius.circular(3)),
                                      ),
                                    ),
                                    Text(
                                      "Balance Summary",
                                      style: TextStyle(
                                        fontFamily: 'Montserrat_600',
                                        fontSize: 22.0,
                                        color: AppColors.black,
                                      ),
                                    ),
                                    SizedBox(height: 8),
                                    Text(
                                      "Your current standing in this group",
                                      style: TextStyle(
                                        fontFamily: 'Montserrat_400',
                                        fontSize: 12.0,
                                        color: Colors.grey.shade500,
                                      ),
                                    ),
                                    SizedBox(height: 24),
                                    Container(
                                      padding: EdgeInsets.all(20),
                                      decoration: BoxDecoration(
                                        color: Colors.green.shade50,
                                        borderRadius: BorderRadius.circular(24),
                                        border: Border.all(color: Colors.green.shade100, width: 1),
                                      ),
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text("You are owed", style: TextStyle(fontFamily: 'Montserrat_500', fontSize: 13, color: Colors.green.shade700)),
                                              SizedBox(height: 4),
                                              Text("₹ ${calculateAreOwedAmount(filteredOptimizedSettle)}", style: TextStyle(fontFamily: 'Montserrat_600', fontSize: 24, color: Colors.green.shade700)),
                                            ],
                                          ),
                                          Container(
                                            padding: EdgeInsets.all(12),
                                            decoration: BoxDecoration(color: Colors.green.shade100, shape: BoxShape.circle),
                                            child: Icon(Icons.arrow_downward_rounded, color: Colors.green.shade700, size: 24),
                                          )
                                        ],
                                      ),
                                    ),
                                    SizedBox(height: 16),
                                    Container(
                                      padding: EdgeInsets.all(20),
                                      decoration: BoxDecoration(
                                        color: Colors.red.shade50,
                                        borderRadius: BorderRadius.circular(24),
                                        border: Border.all(color: Colors.red.shade100, width: 1),
                                      ),
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text("You owe", style: TextStyle(fontFamily: 'Montserrat_500', fontSize: 13, color: Colors.red.shade700)),
                                              SizedBox(height: 4),
                                              Text("₹ ${calculateOweAmount(filteredOptimizedSettle)}", style: TextStyle(fontFamily: 'Montserrat_600', fontSize: 24, color: Colors.red.shade700)),
                                            ],
                                          ),
                                          Container(
                                            padding: EdgeInsets.all(12),
                                            decoration: BoxDecoration(color: Colors.red.shade100, shape: BoxShape.circle),
                                            child: Icon(Icons.arrow_upward_rounded, color: Colors.red.shade700, size: 24),
                                          )
                                        ],
                                      ),
                                    ),
                                    SizedBox(height: 16),
                                  ],
                                ),
                                ),
                              );
                            },
                          );
                        },
                        behavior: HitTestBehavior.opaque,
                        child: Container(
                          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          decoration: BoxDecoration(color: Colors.transparent, borderRadius: BorderRadius.circular(20)),
                          child: Text("Summary", style: TextStyle(color: Colors.black87, fontFamily: 'Montserrat_400')),
                        ),
                      ),
                    ],
                  ),
                ),
                ),
              ],
            )));
          }

          return LoadingPage();
        });
  }


  Widget _buildDebtCard(dynamic transaction, List<dynamic> nicknames, bool isOwedToMe) {
    String otherUid = isOwedToMe ? transaction['sptx_returnkorbeuid'] : transaction['sptx_paykorecheuid'];
    String otherName = isOwedToMe ? transaction['sptx_returnkorbeusername'] : transaction['sptx_paykorecheusername'];
    String amount = transaction['sptx_transactionamount'].toString();
    String displayName = revealNickName(otherUid, otherName, nicknames, false);

    Color cardColor = isOwedToMe ? Colors.green.shade50 : Colors.red.shade50;
    Color iconBgColor = isOwedToMe ? Colors.green.shade100 : Colors.red.shade100;
    Color textColor = isOwedToMe ? Colors.green.shade700 : Colors.red.shade700;
    Color buttonColor = isOwedToMe ? AppColors.primary : AppColors.black;

    return Container(
      margin: EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: iconBgColor, width: 1),
      ),
      padding: EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 4,
                  offset: Offset(0, 2),
                )
              ]
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: RandomAvatar(
                otherUid,
                height: 40,
                width: 40,
              ),
            ),
          ),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  displayName,
                  style: TextStyle(fontFamily: 'Montserrat_600', fontSize: 16, color: AppColors.black),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                SizedBox(height: 4),
                Text(
                  isOwedToMe ? "Owes you ₹$amount" : "You owe ₹$amount",
                  style: TextStyle(fontFamily: 'Montserrat_600', fontSize: 13, color: textColor),
                ),
              ],
            ),
          ),
          InkWell(
            onTap: () {
              if (isOwedToMe) {
                paymentReceivedScenario(transaction);
              } else {
                repayDebtScenario(transaction, nicknames);
              }
            },
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: EdgeInsets.symmetric(vertical: 8, horizontal: 16),
              decoration: BoxDecoration(
                color: buttonColor,
                borderRadius: BorderRadius.circular(8),
                boxShadow: [
                  BoxShadow(
                    color: buttonColor.withOpacity(0.3),
                    blurRadius: 8,
                    offset: Offset(0, 2),
                  )
                ]
              ),
              child: Text(
                "Settle",
                style: TextStyle(
                  fontFamily: 'Montserrat_600',
                  color: Colors.white,
                  fontSize: 13,
                ),
              ),
            ),
          )
        ],
      ),
    );
  }

  Stream<Map<String, dynamic>> _combinestreams() {
    final groupstream = FirebaseFirestore.instance
        .collection("groups")
        .doc(widget.groupuid)
        .snapshots();
    final userstream = FirebaseFirestore.instance
        .collection("users")
        .doc(FirebaseAuth.instance.currentUser?.uid.toString())
        .snapshots();
    return Rx.combineLatest2<DocumentSnapshot<Map<String, dynamic>>,
        DocumentSnapshot<Map<String, dynamic>>, Map<String, dynamic>>(
      groupstream,
      userstream,
      (DocumentSnapshot<Map<String, dynamic>> groupSnapshot,
          DocumentSnapshot<Map<String, dynamic>> userSnapshot) {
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
