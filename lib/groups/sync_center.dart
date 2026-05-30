import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:moneymynd/constants.dart';
import 'package:moneymynd/groups/syncwithnotebook.dart';

class SyncCenter extends StatelessWidget {
  final String groupid;
  final String groupname;
  final bool hideAppBar;

  const SyncCenter({
    Key? key,
    required this.groupid,
    required this.groupname,
    this.hideAppBar = false,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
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
          
          // Filter activities that are confirmed but NOT synced (sptx_issync != true)
          var unsyncedActivities = activities.where((act) {
            bool isConfirmed = act['sptx_status'] == 'confirmed';
            bool isNotSynced = act['sptx_issync'] != true;
            return isConfirmed && isNotSynced;
          }).toList();

          if (unsyncedActivities.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.check_circle_outline, size: 64, color: Colors.green.shade300),
                  SizedBox(height: 16),
                  Text("All Caught Up!", style: TextStyle(fontFamily: 'Montserrat_600', fontSize: 20)),
                  SizedBox(height: 8),
                  Text("No transactions waiting to be synced.", style: TextStyle(color: Colors.grey.shade600)),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: EdgeInsets.all(16),
            itemCount: unsyncedActivities.length,
            itemBuilder: (context, index) {
              var activity = unsyncedActivities[index];
              String reason = activity['sptx_splitreason'] ?? "Repayment";
              String amount = activity['sptx_splittotalamount']?.toString() ?? "0";
              Timestamp? time = activity['sptx_groupsplittimestamp'];
              bool alreadySynced = activity['sptx_issync'] == true;
              String? existingUuid;
              if (alreadySynced && activity['sptx_syncdetails'] != null) {
                existingUuid = activity['sptx_syncdetails']['sptx_syncednotebookuuid']?.toString();
              }

              return Container(
                margin: EdgeInsets.only(bottom: 12),
                padding: EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.sync, color: AppColors.primary),
                    ),
                    SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(reason, style: TextStyle(fontFamily: 'Montserrat_600', fontSize: 16)),
                          SizedBox(height: 4),
                          Text("₹$amount", style: TextStyle(fontFamily: 'Montserrat_600', color: Colors.grey.shade700)),
                          if (time != null)
                            Text(
                              DateFormat('dd MMM yyyy').format(time.toDate()),
                              style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
                            ),
                        ],
                      ),
                    ),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                      ),
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => SyncWithNotebook(
                              myshare: amount,
                              reason: activity['sptx_activitytype'] == 'repay' ? "Repay" : "Expense",
                              description: reason,
                              groupuid: groupid,
                              groupname: groupname,
                              grouptransaction: activity['sptx_groupsplitactivityid'].toString(),
                              isAlreadySynced: alreadySynced,
                              existingSyncedUuid: existingUuid,
                            ),
                          ),
                        );
                      },
                      child: Text("Sync", style: TextStyle(color: Colors.white, fontFamily: 'Montserrat_600')),
                    ),
                  ],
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
          "Sync Center",
          style: TextStyle(color: Colors.black, fontFamily: 'Montserrat_600', fontSize: 18),
        ),
        centerTitle: true,
      ),
      body: body,
    );
  }
}
