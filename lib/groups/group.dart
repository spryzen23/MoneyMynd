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
import 'package:moneymynd/groups/repay_transaction_detail.dart';
import 'package:moneymynd/groups/sync_center.dart';
import 'package:moneymynd/groups/pending_review.dart';
import 'package:moneymynd/groups/action_center.dart';
import 'package:moneymynd/groups/settlement_celebration.dart';
import 'package:uuid/uuid.dart';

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

    String upiId = "Not provided";
    try {
      if (mounted) setState(() { _loading = true; });
      DocumentSnapshot userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(record["sptx_paykorecheuid"])
          .get();
      if (userDoc.exists) {
        upiId = (userDoc.data() as Map<String, dynamic>)['sptx_upiid'] ?? "Not provided";
      }
    } catch (e) {
      print("Failed to fetch UPI ID: $e");
    } finally {
      if (mounted) setState(() { _loading = false; });
    }

    String payeeName = revealNickName(record["sptx_paykorecheuid"], record["sptx_paykorecheusername"], nicknames, false);

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          contentPadding: EdgeInsets.zero,
          content: Container(
            width: double.maxFinite,
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: SingleChildScrollView(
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
                        '$payeeName',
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
                      Expanded(
                        child: Text(
                          "$upiId",
                          style: TextStyle(
                              color: AppColors.black,
                              fontFamily: 'Montserrat_500',
                              fontSize: 12),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      SizedBox(width: 8),
                      if (upiId != "Not provided" && upiId.isNotEmpty)
                        InkWell(
                          onTap: () {
                            Clipboard.setData(
                                ClipboardData(text: "$upiId"));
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
                      hintText: '0.00',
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
                        Icons.currency_rupee,
                        color: AppColors.black,
                        size: 20,
                      ),
                      contentPadding:
                          EdgeInsets.symmetric(vertical: 4.0, horizontal: 8.0),
                    ),
                    keyboardType: TextInputType.numberWithOptions(decimal: true),
                    style: TextStyle(fontSize: 12),
                  ),
                  SizedBox(height: 24),
                  // if (upiId != "Not provided" && upiId.isNotEmpty)
                  //   Container(
                  //     width: double.infinity,
                  //     margin: EdgeInsets.only(bottom: 8),
                  //     child: IconsOutlineButton(
                  //       onPressed: () async {
                  //         String amount = _inputController.text.trim().toString();
                  //         if (amount.isEmpty) {
                  //           SnackbarUtils.SimpleSnackBar(context: context, message: "Please enter an amount to pay via UPI", backgroundColor: AppColors.white, textColor: AppColors.error);
                  //           return;
                  //         }
                  //         try {
                  //           String trId = const Uuid().v4().replaceAll('-', '').substring(0, 12);
                  //           Uri uri = Uri.parse("upi://pay?pa=$upiId&pn=${Uri.encodeComponent(payeeName)}&tr=$trId&mc=0000&tn=${Uri.encodeComponent('MoneyMynd Settlement')}&am=$amount&cu=INR");
                  //           const MethodChannel upiChannel = MethodChannel('com.example.moneymynd/upi');
                  //           String? response = await upiChannel.invokeMethod('launchUpiIntent', {'url': uri.toString()});
                  //           if (response != null) {
                  //             String lowerResponse = response.toLowerCase();
                  //             if (lowerResponse.contains("status=success") || lowerResponse.contains("status=submitted")) {
                  //               String txnId = "N/A";
                  //               List<String> parts = response.split('&');
                  //               for (String part in parts) {
                  //                 if (part.toLowerCase().startsWith("txnid=")) {
                  //                   txnId = part.substring(6);
                  //                 }
                  //               }
                  //
                  //               String? ans = await SettlementService.initiateSettlement(
                  //                       widget.groupuid, record, amount);
                  //
                  //               if (ans != null) {
                  //                 dynamic activityRecord = {
                  //                   "sptx_groupsplitactivityid": ans,
                  //                   "sptx_splittotalamount": amount,
                  //                   "sptx_paykorecheuid": record['sptx_returnkorbeuid'],
                  //                   "sptx_paykorechename": record['sptx_returnkorbename'] ?? record['sptx_returnkorbeusername'],
                  //                   "sptx_returnkorbeuid": record['sptx_paykorecheuid'],
                  //                   "sptx_returnkorbename": record['sptx_paykorechename'] ?? record['sptx_paykorecheusername'],
                  //                   "sptx_splitmap": {record['sptx_returnkorbeuid']: amount},
                  //                   "sptx_splitdescription": "UPI Txn ID: $txnId"
                  //                 };
                  //                 
                  //                 await SettlementService.confirmSettlement(widget.groupuid, activityRecord);
                  //                 
                  //                 SnackbarUtils.AwesomeSnackBar(
                  //                     context: context,
                  //                     title: "Payment Successful !!",
                  //                     message: "Transaction ID: $txnId has been recorded.",
                  //                     contentType: ContentType.success);
                  //                     
                  //                 // Refresh debts locally
                  //                 try {
                  //                   generateDebtListFromTheListOfTransactions(widget.groupuid)
                  //                       .then((res) {});
                  //                 } catch (error) {}
                  //                 
                  //                 // Close dialog and prompt sync
                  //                 Navigator.of(context).pop();
                  //                 await syncTransactionWithNotebookDialog(amount, "Repay", "UPI Txn ID: $txnId", widget.groupname, ans);
                  //               } else {
                  //                 SnackbarUtils.SimpleSnackBar(context: context, message: "Failed to record payment.", backgroundColor: AppColors.white, textColor: AppColors.error);
                  //               }
                  //             } else {
                  //               SnackbarUtils.SimpleSnackBar(context: context, message: "Payment Failed or Cancelled.", backgroundColor: AppColors.white, textColor: AppColors.error);
                  //             }
                  //           } else {
                  //             SnackbarUtils.SimpleSnackBar(context: context, message: "No response from UPI app.", backgroundColor: AppColors.white, textColor: AppColors.error);
                  //           }
                  //         } catch (e) {
                  //           SnackbarUtils.SimpleSnackBar(context: context, message: "Could not launch UPI app. $e", backgroundColor: AppColors.white, textColor: AppColors.error);
                  //         }
                  //       },
                  //       text: 'Pay via UPI App',
                  //       iconData: Icons.payment,
                  //       textStyle: TextStyle(color: AppColors.primary, fontSize: 12),
                  //       iconColor: AppColors.primary,
                  //       padding: EdgeInsets.symmetric(vertical: 10),
                  //     ),
                  //   ),
                  Container(
                    width: double.infinity,
                    margin: EdgeInsets.only(bottom: 8),
                    child: IconsButton(
                      onPressed: () async {
                        String amount = _inputController.text.trim().toString();
                        if (amount.isEmpty) {
                          SnackbarUtils.SimpleSnackBar(context: context, message: "Please enter an amount", backgroundColor: AppColors.white, textColor: AppColors.error);
                          return;
                        }
                        String? ans = await SettlementService.initiateSettlement(
                                widget.groupuid, record, amount);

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

                          // Close the current 'repay' dialog before showing the sync dialog
                          Navigator.of(context).pop();

                          // Show Notebook Sync Dialog
                          await syncTransactionWithNotebookDialog(
                             amount, 
                             "Repay", 
                             "Settled debt", 
                             widget.groupname,
                             ans // transaction id
                          );
                        } else {
                          SnackbarUtils.AwesomeSnackBar(
                              context: context,
                              title: "Snap !!",
                              message: "Failed to update activity !!",
                              contentType: ContentType.failure);
                          if (Navigator.of(context).canPop()) {
                            Navigator.of(context).pop();
                          }
                        }
                      },
                      text: "Mark as Paid Manually",
                      iconData: Icons.check,
                      color: AppColors.primary,
                      textStyle: TextStyle(color: Colors.white, fontSize: 12),
                      iconColor: Colors.white,
                      padding: EdgeInsets.symmetric(vertical: 10),
                    ),
                  ),
                  Container(
                    width: double.infinity,
                    margin: EdgeInsets.only(bottom: 16),
                    child: IconsOutlineButton(
                      onPressed: () {
                        Navigator.of(context).pop(); // Close dialog
                      },
                      text: 'Cancel',
                      iconData: Icons.cancel_outlined,
                      textStyle: TextStyle(color: Colors.grey, fontSize: 12),
                      iconColor: Colors.grey,
                      padding: EdgeInsets.symmetric(vertical: 10),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }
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
              String? ans = await initiateSettlement(
                      record, record['sptx_transactionamount'].toString());
                      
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

                Navigator.of(context).pop();

                await syncTransactionWithNotebookDialog(
                   record['sptx_transactionamount'].toString(), 
                   "Repay", 
                   "Received debt payment", 
                   widget.groupname,
                   ans // transaction id
                );
              } else {
                SnackbarUtils.AwesomeSnackBar(
                    context: context,
                    title: "Snap !!",
                    message: "Failed to update activity !!",
                    contentType: ContentType.failure);
                if (Navigator.of(context).canPop()) {
                  Navigator.of(context).pop();
                }
              }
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
                                      top: 16.0, bottom: 4.0, left: 24.0, right: 24.0),
                                  margin: EdgeInsets.only(bottom: 0.0),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: InkWell(
                                          onTap: () {
                                            setState(() {
                                              toggle = true;
                                            });
                                          },
                                          child: Container(
                                              padding: const EdgeInsets.symmetric(vertical: 8),
                                              decoration: toggle
                                                  ? BoxDecoration(
                                                      border: Border.all(
                                                          width: 0.5,
                                                          color: AppColors.black),
                                                      borderRadius:
                                                          BorderRadius.circular(4),
                                                      color: AppColors.background)
                                                  : const BoxDecoration(),
                                              child: Center(
                                                  child: Text(
                                                "Activity",
                                                style: toggle
                                                    ? TextStyle(
                                                        fontFamily:
                                                            'Montserrat_600',
                                                        color: AppColors.primary,
                                                        fontSize: 12.0)
                                                    : TextStyle(
                                                        fontFamily:
                                                            'Montserrat_400',
                                                        color: AppColors.black,
                                                        fontSize: 12.0),
                                              ))),
                                        ),
                                      ),
                                      Expanded(
                                        child: InkWell(
                                          onTap: () {
                                            setState(() {
                                              toggle = false;
                                            });
                                          },
                                          child: Container(
                                              padding: const EdgeInsets.symmetric(vertical: 8),
                                              decoration: !toggle
                                                  ? BoxDecoration(
                                                      border: Border.all(
                                                          width: 0.5,
                                                          color: AppColors.black),
                                                      borderRadius:
                                                          BorderRadius.circular(4),
                                                      color: AppColors.background)
                                                  : const BoxDecoration(),
                                              child: Center(
                                                  child: Text(
                                                "Settle-Up",
                                                style: !toggle
                                                    ? TextStyle(
                                                        fontFamily:
                                                            'Montserrat_600',
                                                        color: AppColors.primary,
                                                        fontSize: 12.0)
                                                    : TextStyle(
                                                        fontFamily:
                                                            'Montserrat_400',
                                                        color: AppColors.black,
                                                        fontSize: 12.0),
                                              ))),
                                        ),
                                      ),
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
                                                        bottom: 6.0, top: 0.0),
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
                                                      if (activity[index]['sptx_activitytype'] == 'repay') {
                                                        Navigator.push(
                                                            context,
                                                            MaterialPageRoute(
                                                                builder: (context) => RepayTransactionDetail(
                                                                    transactionid:
                                                                        activity[index]['sptx_groupsplitactivityid'].toString(),
                                                                    groupid: widget.groupuid)));
                                                      } else {
                                                        Navigator.push(
                                                            context,
                                                            MaterialPageRoute(
                                                                builder: (context) => GroupTransactionDetail(
                                                                    transactionid:
                                                                        activity[index]['sptx_groupsplitactivityid'].toString(),
                                                                    groupid: widget.groupuid)));
                                                      }
                                                    },
                                                  child: Container(
                                                    margin: EdgeInsets.only(bottom: 6),
                                                    padding: EdgeInsets.symmetric(horizontal: 8.0, vertical: 6.0),
                                                    decoration: BoxDecoration(
                                                      color: Colors.transparent,
                                                      borderRadius: BorderRadius.circular(8.0),
                                                      border: Border.all(color: Colors.grey.shade200, width: 1.0),
                                                    ),
                                                    child: Column(
                                                      crossAxisAlignment: CrossAxisAlignment.start,
                                                      children: [
                                                        // Top Row
                                                        Row(
                                                          crossAxisAlignment: CrossAxisAlignment.center,
                                                          children: [
                                                            Text(
                                                              activity[index]['sptx_activitytype'] == 'repay'
                                                                  ? "💸"
                                                                  : (activity[index]['sptx_splitcategory'] is String
                                                                      ? (activity[index]['sptx_splitcategory'].isNotEmpty ? activity[index]['sptx_splitcategory'][0] : "💰")
                                                                      : (activity[index]['sptx_splitcategory']?['emoji'] ?? (activity[index]['sptx_splitcategory']?['name']?.isNotEmpty == true ? activity[index]['sptx_splitcategory']['name'][0] : "💰"))),
                                                              style: TextStyle(fontSize: 24),
                                                            ),
                                                            SizedBox(width: 8),
                                                            Expanded(
                                                              child: Column(
                                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                                children: [
                                                                  Text(
                                                                    "${activity[index]['sptx_splitreason']}",
                                                                    style: TextStyle(fontFamily: 'Montserrat_600', fontSize: 13, color: Colors.black87),
                                                                    maxLines: 1,
                                                                    overflow: TextOverflow.ellipsis,
                                                                  ),
                                                                ],
                                                              ),
                                                            ),
                                                            SizedBox(width: 6),
                                                            Column(
                                                              crossAxisAlignment: CrossAxisAlignment.end,
                                                              children: [
                                                                Text(
                                                                  "${revealNickName(activity[index]['sptx_paykorecheuid'], activity[index]['sptx_paykorechename'], nicknames, true)} paid",
                                                                  style: TextStyle(fontFamily: 'Montserrat_400', fontSize: 9, color: Colors.grey.shade700),
                                                                ),
                                                                Text(
                                                                  "₹ ${activity[index]['sptx_splittotalamount']}",
                                                                  style: TextStyle(fontFamily: 'Montserrat_600', fontSize: 14, color: Colors.black87),
                                                                ),
                                                              ],
                                                            ),
                                                          ],
                                                        ),
                                                        SizedBox(height: 2),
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
                                                                      decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.grey.shade200, width: 1.5)),
                                                                      child: ClipRRect(
                                                                        borderRadius: BorderRadius.circular(9),
                                                                        child: ColorFiltered(
                                                                          colorFilter: const ColorFilter.mode(
                                                                            Colors.grey,
                                                                            BlendMode.saturation,
                                                                          ),
                                                                          child: Opacity(
                                                                            opacity: 0.8,
                                                                            child: RandomAvatar(
                                                                              involvedUids[i],
                                                                              height: 18,
                                                                              width: 18,
                                                                            ),
                                                                          ),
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
                                                                              await confirmSettlement(activity[index]).then((ans) async {
                                                                                if (ans) {
                                                                                  SnackbarUtils.SimpleSnackBar(context: context, message: "Payment Confirmed", backgroundColor: AppColors.primary, textColor: AppColors.black);
                                                                                  hardRefreshForGeneratingDebtListAndCalculatingDelta();
                                                                                  String payerDisplayName = revealNickName(activity[index]['sptx_paykorecheuid'], activity[index]['sptx_paykorechename'], nicknames, false);
                                                                                  await showSettlementCelebration(context, payerName: payerDisplayName, amount: activity[index]['sptx_splittotalamount'].toString());
                                                                                  await syncTransactionWithNotebookDialog(
                                                                                    activity[index]['sptx_splittotalamount'].toString(),
                                                                                    "Repay",
                                                                                    "Received payment from $payerDisplayName",
                                                                                    widget.groupname,
                                                                                    activity[index].id,
                                                                                  );
                                                                                }
                                                                              });
                                                                            },
                                                                            child: Container(padding: EdgeInsets.symmetric(horizontal: 10, vertical: 6), decoration: BoxDecoration(color: AppColors.primary, border: Border.all(color: AppColors.primary), borderRadius: BorderRadius.circular(16)), child: Text("Confirm", style: TextStyle(color: Colors.white, fontSize: 10, fontFamily: 'Montserrat_600')))),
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
                                            bool sameDay = false;
                                            if (index + 1 < activity.length) {
                                              DateTime d1 = DateTime.fromMillisecondsSinceEpoch(activity[index]['sptx_groupsplittimestamp'].seconds * 1000);
                                              DateTime d2 = DateTime.fromMillisecondsSinceEpoch(activity[index + 1]['sptx_groupsplittimestamp'].seconds * 1000);
                                              sameDay = d1.year == d2.year && d1.month == d2.month && d1.day == d2.day;
                                            }
                                            return Divider(
                                              color: Colors.transparent,
                                              height: sameDay ? 4.0 : 12.0,
                                            );
                                          },
                                        ),
                                if (!toggle && !_simplified)
                                  (filteredDirectSettle.length == 0)
                                      ? NoDebtListPage()
                                      : ListView.builder(
                                          padding: EdgeInsets.only(top: 16),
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
                                          padding: EdgeInsets.only(top: 16),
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
                          margin: EdgeInsets.only(bottom: 16, left: 40, right: 40),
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
                          child: Text("Add", style: TextStyle(color: Colors.black87, fontFamily: 'Montserrat_400', fontSize: 13)),
                        ),
                      ),
                      Container(width: 1, height: 24, color: Colors.grey.shade300),
                      GestureDetector(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) =>
                                  ActionCenter(groupid: widget.groupuid, groupname: widget.groupname),
                            ),
                          );
                        },
                        behavior: HitTestBehavior.opaque,
                        child: Container(
                          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          decoration: BoxDecoration(color: Colors.transparent, borderRadius: BorderRadius.circular(20)),
                          child: Text("Actions", style: TextStyle(color: Colors.black87, fontFamily: 'Montserrat_400', fontSize: 13)),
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
                                        height: 4,
                                        margin: EdgeInsets.only(bottom: 24),
                                        decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)),
                                      ),
                                    ),
                                    Text(
                                      "Balance Summary",
                                      style: TextStyle(
                                        fontFamily: 'Montserrat_600',
                                        fontSize: 18.0,
                                        color: AppColors.black,
                                      ),
                                    ),
                                    SizedBox(height: 6),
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
                                      padding: EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                                      decoration: BoxDecoration(
                                        color: Colors.grey.shade50,
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(color: Colors.grey.shade200, width: 1),
                                      ),
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text("You are owed", style: TextStyle(fontFamily: 'Montserrat_500', fontSize: 13, color: Colors.grey.shade700)),
                                              SizedBox(height: 4),
                                              Text("₹ ${calculateAreOwedAmount(filteredOptimizedSettle)}", style: TextStyle(fontFamily: 'Montserrat_600', fontSize: 20, color: Colors.black87)),
                                            ],
                                          ),
                                          Container(
                                            padding: EdgeInsets.all(10),
                                            decoration: BoxDecoration(color: Colors.green.shade50, shape: BoxShape.circle, border: Border.all(color: Colors.green.shade100)),
                                            child: Icon(Icons.arrow_downward_rounded, color: Colors.green.shade600, size: 20),
                                          )
                                        ],
                                      ),
                                    ),
                                    SizedBox(height: 16),
                                    Container(
                                      padding: EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                                      decoration: BoxDecoration(
                                        color: Colors.grey.shade50,
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(color: Colors.grey.shade200, width: 1),
                                      ),
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text("You owe", style: TextStyle(fontFamily: 'Montserrat_500', fontSize: 13, color: Colors.grey.shade700)),
                                              SizedBox(height: 4),
                                              Text("₹ ${calculateOweAmount(filteredOptimizedSettle)}", style: TextStyle(fontFamily: 'Montserrat_600', fontSize: 20, color: Colors.black87)),
                                            ],
                                          ),
                                          Container(
                                            padding: EdgeInsets.all(10),
                                            decoration: BoxDecoration(color: Colors.red.shade50, shape: BoxShape.circle, border: Border.all(color: Colors.red.shade100)),
                                            child: Icon(Icons.arrow_upward_rounded, color: Colors.red.shade600, size: 20),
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
                          child: Text("Summary", style: TextStyle(color: Colors.black87, fontFamily: 'Montserrat_400', fontSize: 13)),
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

    Color cardColor = Colors.grey.shade50;
    Color iconBgColor = Colors.grey.shade200;
    Color buttonTextColor = isOwedToMe ? Colors.green.shade700 : Colors.red.shade700;
    Color buttonBorderColor = isOwedToMe ? Colors.green.shade200 : Colors.red.shade200;
    Color buttonBgColor = isOwedToMe ? Colors.green.shade50 : Colors.red.shade50;

    return Container(
      margin: EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: iconBgColor, width: 1),
      ),
      padding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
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
              borderRadius: BorderRadius.circular(16),
              child: RandomAvatar(
                otherUid,
                height: 32,
                width: 32,
              ),
            ),
          ),
          SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  displayName,
                  style: TextStyle(fontFamily: 'Montserrat_600', fontSize: 14, color: Colors.black87),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                SizedBox(height: 2),
                RichText(
                  text: TextSpan(
                    children: [
                      TextSpan(
                        text: isOwedToMe ? "Owes you " : "You owe ",
                        style: TextStyle(fontFamily: 'Montserrat_500', fontSize: 11, color: Colors.grey.shade600),
                      ),
                      TextSpan(
                        text: "₹$amount",
                        style: TextStyle(fontFamily: 'Montserrat_600', fontSize: 12, color: Colors.black87),
                      ),
                    ]
                  )
                )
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
              padding: EdgeInsets.symmetric(vertical: 6, horizontal: 14),
              decoration: BoxDecoration(
                color: buttonBgColor,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: buttonBorderColor)
              ),
              child: Text(
                "Settle",
                style: TextStyle(
                  fontFamily: 'Montserrat_600',
                  color: buttonTextColor,
                  fontSize: 12,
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
