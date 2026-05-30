import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:moneymynd/constants.dart';
import 'package:moneymynd/groups/repay_transaction_detail.dart';

class PendingReview extends StatelessWidget {
  final String groupid;
  final bool hideAppBar;

  const PendingReview({
    Key? key,
    required this.groupid,
    this.hideAppBar = false,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    String currentUid = FirebaseAuth.instance.currentUser?.uid ?? "";

    Widget body = StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance.collection('groups').doc(groupid).snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || !snapshot.data!.exists) {
            return Center(child: Text("No data found"));
          }

          var groupData = snapshot.data!.data() as Map<String, dynamic>;
          List<dynamic> activities = groupData['sptx_groupactivity'] ?? [];
          
          // Filter activities that are pending AND where the current user is NOT the initiator
          // (meaning the current user is the one who needs to review/confirm it)
          var pendingActivities = activities.where((act) {
            bool isPending = act['sptx_status'] == 'pending';
            bool amIReviewer = act['sptx_paykorecheuid'] != currentUid;
            // Also ensure it's a repay transaction since expenses don't have a pending state
            bool isRepay = act['sptx_activitytype'] == 'repay';
            return isPending && amIReviewer && isRepay;
          }).toList();

          if (pendingActivities.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.done_all, size: 64, color: Colors.green.shade300),
                  SizedBox(height: 16),
                  Text("All clear!", style: TextStyle(fontFamily: 'Montserrat_600', fontSize: 20)),
                  SizedBox(height: 8),
                  Text("No pending payments to review.", style: TextStyle(color: Colors.grey.shade600)),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: EdgeInsets.all(16),
            itemCount: pendingActivities.length,
            itemBuilder: (context, index) {
              var activity = pendingActivities[index];
              String reason = activity['sptx_splitreason'] ?? "Repayment";
              String amount = activity['sptx_splittotalamount']?.toString() ?? "0";
              String payerName = activity['sptx_paykorechename'] ?? "Someone";
              Timestamp? time = activity['sptx_groupsplittimestamp'];
              
              return GestureDetector(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => RepayTransactionDetail(
                        transactionid: activity['sptx_groupsplitactivityid'].toString(),
                        groupid: groupid,
                      ),
                    ),
                  );
                },
                child: Container(
                  margin: EdgeInsets.only(bottom: 12),
                  padding: EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.orange.shade50,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.orange.shade200),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: EdgeInsets.all(12),
                        decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                        child: Icon(Icons.hourglass_empty, color: Colors.orange.shade700),
                      ),
                      SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text("$payerName paid you", style: TextStyle(fontFamily: 'Montserrat_600', fontSize: 14, color: Colors.black87)),
                            SizedBox(height: 4),
                            Text("₹$amount", style: TextStyle(fontFamily: 'Montserrat_600', fontSize: 20, color: Colors.orange.shade800)),
                            if (time != null) ...[
                              SizedBox(height: 4),
                              Text(DateFormat('dd MMM yyyy').format(time.toDate()), style: TextStyle(fontSize: 12, color: Colors.orange.shade400)),
                            ]
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right, color: Colors.orange.shade300)
                    ],
                  ),
                ),
              );
            },
          );
        },
      );

    if (hideAppBar) {
      return body;
    }

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: Colors.black),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          "Pending Reviews",
          style: TextStyle(color: Colors.black, fontFamily: 'Montserrat_600', fontSize: 18),
        ),
        centerTitle: true,
      ),
      body: body,
    );
  }
}
