import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:moneymynd/constants.dart';

class RepayTransactionDetail extends StatelessWidget {
  final String transactionid;
  final String groupid;

  const RepayTransactionDetail({
    Key? key,
    required this.transactionid,
    required this.groupid,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance.collection('groups').doc(groupid).snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || !snapshot.data!.exists) {
            return Center(child: Text("Data not found"));
          }

          var groupData = snapshot.data!.data() as Map<String, dynamic>;
          List<dynamic> activities = groupData['sptx_groupactivity'] ?? [];
          
          // Find the specific transaction
          var transaction = activities.firstWhere(
            (act) => act['sptx_groupsplitactivityid'] == transactionid,
            orElse: () => null,
          );

          if (transaction == null) {
            return Center(child: Text("Transaction not found"));
          }

          String status = transaction['sptx_status'] ?? 'unknown';
          String amount = transaction['sptx_splittotalamount']?.toString() ?? '0';
          String payerName = transaction['sptx_paykorechename'] ?? 'Someone';
          String receiverName = 'Someone';
          
          if (transaction['sptx_returnkorbeuid'] != null && transaction['sptx_returnkorbename'] != null) {
            receiverName = transaction['sptx_returnkorbename'];
          } else if (transaction['sptx_splitmap'] != null) {
            var splitMap = transaction['sptx_splitmap'];
            if (splitMap is List && splitMap.isNotEmpty) {
              for (var item in splitMap) {
                if (item is Map && item['sptx_splitmemberuid'] != transaction['sptx_paykorecheuid']) {
                  receiverName = item['sptx_splitmembername'] ?? receiverName;
                  break;
                }
              }
            } else if (splitMap is Map && splitMap.isNotEmpty) {
              for (var key in splitMap.keys) {
                if (key != transaction['sptx_paykorecheuid']) {
                  receiverName = splitMap[key]['sptx_splitmembername'] ?? receiverName;
                  break;
                }
              }
            }
          }
          
          Timestamp? timestamp = transaction['sptx_groupsplittimestamp'];
          DateTime date = timestamp != null ? timestamp.toDate() : DateTime.now();

          return SingleChildScrollView(
            child: Container(
              margin: EdgeInsets.only(top: 48.0, bottom: 32.0),
              padding: EdgeInsets.only(left: 16.0, right: 16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Back button row
                  GestureDetector(
                    onTap: () => Navigator.of(context).pop(),
                    child: Icon(Icons.arrow_back, color: Colors.black),
                  ),
                  SizedBox(height: 16),
                  // 2-line heading like other sub-pages
                  Text(
                    "Payment",
                    style: TextStyle(color: Colors.black, fontFamily: 'Montserrat_600', fontSize: 24),
                  ),
                  Text(
                    "Details",
                    style: TextStyle(color: Colors.black, fontFamily: 'Montserrat_600', fontSize: 24),
                  ),
                  SizedBox(height: 24),

                  // Amount Header
                  Center(
                    child: Column(
                      children: [
                        Text(
                          "₹$amount",
                          style: TextStyle(
                            fontSize: 48,
                            fontFamily: 'Montserrat_600',
                            color: Colors.black,
                          ),
                        ),
                        SizedBox(height: 8),
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          decoration: BoxDecoration(
                            color: status == 'confirmed' ? Colors.green.shade50 : (status == 'rejected' ? Colors.red.shade50 : Colors.orange.shade50),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            status.toUpperCase(),
                            style: TextStyle(
                              color: status == 'confirmed' ? Colors.green.shade700 : (status == 'rejected' ? Colors.red.shade700 : Colors.orange.shade700),
                              fontFamily: 'Montserrat_600',
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 48),

                  // Visual Timeline
                  _buildTimelineItem(
                    isFirst: true,
                    isLast: false,
                    isCompleted: true,
                    icon: Icons.payment,
                    title: "Payment Initiated",
                    subtitle: "By $payerName",
                    time: DateFormat('dd MMM yyyy, hh:mm a').format(date),
                  ),
                  _buildTimelineItem(
                    isFirst: false,
                    isLast: status != 'confirmed',
                    isCompleted: status == 'confirmed' || status == 'rejected',
                    icon: status == 'rejected' ? Icons.cancel : Icons.hourglass_empty,
                    title: status == 'rejected' ? "Payment Rejected" : "Pending Confirmation",
                    subtitle: status == 'rejected' ? "Rejected by $receiverName" : "Waiting for $receiverName to confirm",
                    time: "",
                  ),
                  if (status == 'confirmed')
                    _buildTimelineItem(
                      isFirst: false,
                      isLast: true,
                      isCompleted: true,
                      icon: Icons.check_circle,
                      title: "Payment Confirmed",
                      subtitle: "Confirmed by $receiverName",
                      time: "", // Ideally we'd have the confirmation time, but we don't store it separately yet
                    ),
                    
                  SizedBox(height: 16),
                  
                  // Info Card
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text("Transaction Details", style: TextStyle(fontFamily: 'Montserrat_600', fontSize: 16)),
                        SizedBox(height: 16),
                        _buildDetailRow("Transaction ID", transactionid),
                        SizedBox(height: 12),
                        _buildDetailRow("Type", "Repayment / Settlement"),
                        SizedBox(height: 12),
                        _buildDetailRow("Note", transaction['sptx_splitreason'] ?? "No note provided"),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(color: Colors.grey.shade600, fontSize: 14)),
        SizedBox(width: 16),
        Expanded(
          child: Text(
            value, 
            textAlign: TextAlign.right,
            style: TextStyle(fontFamily: 'Montserrat_500', fontSize: 14),
          ),
        ),
      ],
    );
  }

  Widget _buildTimelineItem({
    required bool isFirst,
    required bool isLast,
    required bool isCompleted,
    required IconData icon,
    required String title,
    required String subtitle,
    required String time,
  }) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Timeline Line & Icon
          Column(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: isCompleted ? AppColors.primary : Colors.grey.shade200,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: isCompleted ? Colors.white : Colors.grey.shade500, size: 20),
              ),
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 2,
                    color: isCompleted ? AppColors.primary : Colors.grey.shade200,
                  ),
                )
            ],
          ),
          SizedBox(width: 16),
          // Content
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 32.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(height: 8),
                  Text(title, style: TextStyle(fontFamily: 'Montserrat_600', fontSize: 16, color: isCompleted ? Colors.black : Colors.grey.shade600)),
                  SizedBox(height: 4),
                  Text(subtitle, style: TextStyle(color: Colors.grey.shade600, fontSize: 14)),
                  if (time.isNotEmpty) ...[
                    SizedBox(height: 4),
                    Text(time, style: TextStyle(color: Colors.grey.shade400, fontSize: 12)),
                  ]
                ],
              ),
            ),
          )
        ],
      ),
    );
  }
}
