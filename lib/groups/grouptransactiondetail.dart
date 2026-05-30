import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/widgets.dart';
import 'package:moneymynd/constants.dart';
import 'package:moneymynd/groups/editactivity.dart';
import 'package:intl/intl.dart';
import 'package:moneymynd/groups/groupconstants.dart';
import 'package:rxdart/rxdart.dart';

class GroupTransactionDetail extends StatefulWidget {
  // const GroupTransactionDetail({super.key});

  final String transactionid;
  final String groupid;
  GroupTransactionDetail({required this.transactionid, required this.groupid});

  @override
  State<GroupTransactionDetail> createState() => _GroupTransactionDetailState();
}

class _GroupTransactionDetailState extends State<GroupTransactionDetail> {
  Widget _buildDetailRow(String label, String value, {bool isHighlight = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(color: Colors.grey[600], fontFamily: "Montserrat_500", fontSize: 14)),
        SizedBox(width: 16),
        isHighlight 
          ? Container(
              padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(6)),
              child: Text(value, style: TextStyle(color: Colors.white, fontFamily: "Montserrat_600", fontSize: 12)),
            )
          : Flexible(
              child: Text(value, textAlign: TextAlign.right, style: TextStyle(color: AppColors.black, fontFamily: "Montserrat_600", fontSize: 14)),
            ),
      ],
    );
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
            if ((snapshot.data?['transactiondata'] == null) || (snapshot.data?['userdata'] == null)) {
              return SomethingNullPage();
            }

            final transactiondata = snapshot.data?['transactiondata'] as Map<String, dynamic>;
            final userdata = snapshot.data?['userdata'] as Map<String, dynamic>;

            if (transactiondata['sptx_splittotalamount'] == null || transactiondata['sptx_splitreason'] == null || transactiondata['sptx_splitdescription'] == null || transactiondata['sptx_paykorechename'] == null || transactiondata['sptx_splitcategory'] == null || transactiondata['sptx_splithistory'] == null || transactiondata['sptx_activitytype'] == null || transactiondata['sptx_groupsplittimestamp'] == null || userdata['sptx_nicknames'] == null) {
              return SomethingNullPage();
            }

            String amount = transactiondata['sptx_splittotalamount'] ?? "";
            String reason = transactiondata['sptx_splitreason'] ?? "";
            String description = transactiondata['sptx_splitdescription'] ?? "";
            String name = transactiondata['sptx_paykorechename'] ?? "";
            String payuid = transactiondata['sptx_paykorecheuid'] ?? "";
            Map<String, dynamic> category = transactiondata['sptx_splitcategory'] is String
                ? {"name": transactiondata['sptx_splitcategory'], "emoji": "💸"}
                : transactiondata['sptx_splitcategory'];
            List<dynamic> rawActivitysummary = transactiondata['sptx_splithistory'];
            List<dynamic> activitysummary = [];
            for (var activity in rawActivitysummary) {
              if (activity['sptx_splitsellementlist'] != null) {
                List<dynamic> filteredSettlements = (activity['sptx_splitsellementlist'] as List)
                    .where((item) => item['sptx_returnkorbeuid'] != payuid)
                    .toList();
                if (filteredSettlements.isNotEmpty) {
                  var modifiedActivity = Map<String, dynamic>.from(activity);
                  modifiedActivity['sptx_splitsellementlist'] = filteredSettlements;
                  activitysummary.add(modifiedActivity);
                }
              }
            }
            dynamic initialsplittime = transactiondata['sptx_groupsplittimestamp'] ?? "";

            List<dynamic> nicknames = userdata['sptx_nicknames'];

            return Scaffold(
              extendBody: true,
              backgroundColor: Theme.of(context).colorScheme.background,
              body: SingleChildScrollView(
                child: Container(
                  margin: EdgeInsets.only(top: 48.0, bottom: 32.0),
                  padding: EdgeInsets.only(left: 16.0, right: 16.0),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Activity",
                          style: TextStyle(color: AppColors.black, fontFamily: "Montserrat_600", fontSize: 24),
                        ),
                        Text(
                          "History Details",
                          style: TextStyle(color: AppColors.black, fontFamily: "Montserrat_600", fontSize: 24),
                        ),
                        SizedBox(height: 24),
                        
                        // Receipt Card
                        Container(
                          width: double.infinity,
                          padding: EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.04),
                                blurRadius: 20,
                                offset: Offset(0, 8),
                              )
                            ]
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Text("₹$amount", style: TextStyle(fontSize: 40, fontFamily: "Montserrat_600", color: AppColors.black)),
                              SizedBox(height: 8),
                              Container(
                                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                decoration: BoxDecoration(
                                  color: Colors.grey.withOpacity(0.1), 
                                  borderRadius: BorderRadius.circular(20)
                                ),
                                child: Text("${category['emoji']} ${category['name']}", style: TextStyle(color: AppColors.black, fontFamily: "Montserrat_600", fontSize: 14)),
                              ),
                              SizedBox(height: 24),
                              Divider(color: Colors.grey[200]),
                              SizedBox(height: 16),
                              _buildDetailRow("Date", DateFormat('dd MMM yyyy, hh:mm a').format(initialsplittime.toDate())),
                              SizedBox(height: 16),
                              _buildDetailRow("Reason", reason),
                              SizedBox(height: 16),
                              _buildDetailRow("Description", description.isEmpty ? "No description" : description),
                              SizedBox(height: 16),
                              _buildDetailRow("Payer", revealNickName(payuid, name, nicknames, false), isHighlight: true),
                            ]
                          )
                        ),
                        SizedBox(height: 32),
                        
                        Text("Timeline", style: TextStyle(fontFamily: "Montserrat_600", fontSize: 18, color: AppColors.black)),
                        SizedBox(height: 16),
                        
                        ListView.builder(
                          shrinkWrap: true,
                          physics: NeverScrollableScrollPhysics(),
                          itemCount: activitysummary.length,
                          itemBuilder: (context, ind) {
                            bool isLast = ind == activitysummary.length - 1;
                            return IntrinsicHeight(
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  // Timeline Line & Dot
                                  Column(
                                    children: [
                                      Container(
                                        width: 12,
                                        height: 12,
                                        decoration: BoxDecoration(
                                          color: ind == 0 ? AppColors.primary : Colors.grey[400],
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      if (!isLast)
                                        Expanded(
                                          child: Container(
                                            width: 2,
                                            color: Colors.grey[300],
                                          ),
                                        )
                                    ],
                                  ),
                                  SizedBox(width: 16),
                                  
                                  // Content Card
                                  Expanded(
                                    child: Padding(
                                      padding: const EdgeInsets.only(bottom: 24.0),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            "${DateFormat('dd MMM yyyy, hh:mm a').format(activitysummary[ind]['spltx_splittime'].toDate())}",
                                            style: TextStyle(color: Colors.grey[600], fontFamily: "Montserrat_600", fontSize: 12)
                                          ),
                                          SizedBox(height: 8),
                                          Container(
                                            width: double.infinity,
                                            padding: EdgeInsets.all(16),
                                            decoration: BoxDecoration(
                                              color: Colors.grey.withOpacity(0.05),
                                              border: Border.all(color: Colors.grey.withOpacity(0.2)),
                                              borderRadius: BorderRadius.circular(12)
                                            ),
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: List.generate(
                                                activitysummary[ind]['sptx_splitsellementlist'].length,
                                                (index) {
                                                  var item = activitysummary[ind]['sptx_splitsellementlist'][index];
                                                  String debtor = revealNickName(item['sptx_returnkorbeuid'], item['sptx_returnkorbename'], nicknames, true);
                                                  return Padding(
                                                    padding: EdgeInsets.only(bottom: index == activitysummary[ind]['sptx_splitsellementlist'].length - 1 ? 0 : 8.0),
                                                    child: Row(
                                                      children: [
                                                        Icon(Icons.subdirectory_arrow_right, size: 16, color: Colors.grey[500]),
                                                        SizedBox(width: 8),
                                                        Expanded(
                                                          child: RichText(
                                                            text: TextSpan(
                                                              style: TextStyle(color: AppColors.black, fontFamily: "Montserrat_500", fontSize: 13),
                                                              children: [
                                                                TextSpan(text: debtor, style: TextStyle(fontFamily: "Montserrat_600")),
                                                                TextSpan(text: " to pay back "),
                                                                TextSpan(text: "₹${item['sptx_returnamount']}", style: TextStyle(fontFamily: "Montserrat_600")),
                                                              ]
                                                            )
                                                          )
                                                        )
                                                      ]
                                                    )
                                                  );
                                                }
                                              )
                                            )
                                          )
                                        ],
                                      )
                                    )
                                  )
                                ]
                              )
                            );
                          },
                        ),
                        
                        SizedBox(height: 24),

                        InkWell(
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => EditActivity(groupid: widget.groupid.toString(), previoustransactionid: widget.transactionid, transactiontype: "Pay"),
                              ),
                            );
                          },
                          child: Container(
                            height: 56,
                            width: double.infinity,
                            decoration: BoxDecoration(
                              color: AppColors.black,
                              borderRadius: BorderRadius.circular(28.0),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.black.withOpacity(0.2),
                                  blurRadius: 10,
                                  offset: Offset(0, 4),
                                )
                              ]
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.edit_outlined, color: Colors.white, size: 20),
                                SizedBox(width: 8),
                                Text(
                                  "Edit Activity",
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontFamily: "Montserrat_600",
                                    fontSize: 16.0,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        SizedBox(height: 24),
                      ]),
                ),
              ),
            );
          }
          return LoadingPage();
        });
  }

  Stream<Map<String, dynamic>> _combinestreams() {
    final transactionstream = FirebaseFirestore.instance.collection("groups").doc(widget.groupid).collection("transactions").doc(widget.transactionid).snapshots();
    final userstream = FirebaseFirestore.instance.collection("users").doc(FirebaseAuth.instance.currentUser?.uid.toString()).snapshots();
    return Rx.combineLatest2<DocumentSnapshot<Map<String, dynamic>>, DocumentSnapshot<Map<String, dynamic>>, Map<String, dynamic>>(
      transactionstream,
      userstream,
      (DocumentSnapshot<Map<String, dynamic>> groupSnapshot, DocumentSnapshot<Map<String, dynamic>> userSnapshot) {
        // Extract data from the snapshots
        final transactiondata = groupSnapshot.data();
        final userdata = userSnapshot.data();

        // Combine the data
        return {
          'transactiondata': transactiondata,
          'userdata': userdata,
        };
      },
    );
  }
}

