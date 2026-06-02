import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:moneymynd/constants.dart';
import 'package:moneymynd/groups/groupconstants.dart';
import 'package:moneymynd/groups/grouptransactiondetail.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';
import 'package:syncfusion_flutter_charts/charts.dart';

class OverallActivity extends StatefulWidget {
  const OverallActivity({super.key});

  @override
  State<OverallActivity> createState() => _OverallActivityState();
}

class _OverallActivityState extends State<OverallActivity> {
  bool _isLoadingDebts = true;
  List<Map<String, dynamic>> _crossGroupDebts = [];

  @override
  void initState() {
    super.initState();
    _fetchCrossGroupDebts();
  }

  Future<void> _fetchCrossGroupDebts() async {
    try {
      var userDoc = await FirebaseFirestore.instance.collection('users').doc(FirebaseAuth.instance.currentUser!.uid).get();
      if (userDoc.exists && userDoc.data()!['sptx_groups'] != null) {
        List<dynamic> userGroups = userDoc.data()!['sptx_groups'];
        Map<String, double> netBalances = {};
        Map<String, String> userNames = {};
        String currentUid = FirebaseAuth.instance.currentUser!.uid;

        for (var group in userGroups) {
          var groupDoc = await FirebaseFirestore.instance.collection('groups').doc(group['sptx_groupuid']).get();
          if (groupDoc.exists && groupDoc.data()!['sptx_optimizedbalancingtransactions'] != null) {
            List<dynamic> optimized = groupDoc.data()!['sptx_optimizedbalancingtransactions'];
            for (var tx in optimized) {
              if (tx['sptx_paykorecheuid'] == currentUid) {
                String otherUid = tx['sptx_returnkorbeuid'];
                String otherName = tx['sptx_returnkorbeusername'] ?? tx['sptx_returnkorbename'] ?? 'Unknown';
                double amt = double.parse(tx['sptx_transactionamount'].toString());
                netBalances[otherUid] = (netBalances[otherUid] ?? 0) + amt;
                userNames[otherUid] = otherName;
              } else if (tx['sptx_returnkorbeuid'] == currentUid) {
                String otherUid = tx['sptx_paykorecheuid'];
                String otherName = tx['sptx_paykorecheusername'] ?? tx['sptx_paykorechename'] ?? 'Unknown';
                double amt = double.parse(tx['sptx_transactionamount'].toString());
                netBalances[otherUid] = (netBalances[otherUid] ?? 0) - amt;
                userNames[otherUid] = otherName;
              }
            }
          }
        }
        
        List<Map<String, dynamic>> allDebts = [];
        netBalances.forEach((uid, amount) {
          if (amount.abs() > 0.01) {
            allDebts.add({
              'otherUid': uid,
              'otherName': userNames[uid] ?? 'Unknown',
              'netAmount': amount,
            });
          }
        });

        if (mounted) {
          setState(() {
            _crossGroupDebts = allDebts;
            _isLoadingDebts = false;
          });
        }
      }
    } catch (e) {
      print("Error in _fetchCrossGroupDebts: $e");
      if (mounted) {
        setState(() {
          _isLoadingDebts = false;
        });
      }
    }
  }


  @override
  Widget build(BuildContext context) {
    return StreamBuilder(
        stream: FirebaseFirestore.instance.collection("users").doc(FirebaseAuth.instance.currentUser!.uid.toString()).snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return ErrorSnapshotPage();
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return ConnectingPage();
          }

          List<dynamic> nicknames = [];
          if (snapshot.hasData && snapshot.data != null) {
             var data = snapshot.data as DocumentSnapshot;
             if (data.data() != null) {
               var map = data.data() as Map<String, dynamic>;
               if (map.containsKey('sptx_nicknames') && map['sptx_nicknames'] != null) {
                 nicknames = map['sptx_nicknames'];
               }
             }
          }

          return SafeArea(
            top: false,
            child: Scaffold(
              extendBody: true,
              backgroundColor: Theme.of(context).colorScheme.background,
              appBar: AppBar(
                automaticallyImplyLeading: false,
                backgroundColor: Theme.of(context).colorScheme.background,
                elevation: 0,
                title: Row(
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Settlements",
                          style: TextStyle(fontFamily: 'Montserrat_600', color: AppColors.black, fontSize: 20),
                        ),
                        Text(
                          "Cross group settlement summary !!",
                          style: TextStyle(fontFamily: 'Montserrat_600', fontSize: 8, color: Colors.black87),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              body: _isLoadingDebts 
                  ? Center(child: CircularProgressIndicator()) 
                  : (_crossGroupDebts.isEmpty) 
                      ? Center(child: Text("No pending settlements across groups", style: TextStyle(fontFamily: 'Montserrat_500', color: Colors.grey)))
                      : ListView.separated(
                          padding: EdgeInsets.all(16),
                          itemCount: _crossGroupDebts.length,
                          separatorBuilder: (context, index) => SizedBox(height: 12),
                          itemBuilder: (context, index) {
                            var debtInfo = _crossGroupDebts[index];
                            String otherUid = debtInfo['otherUid'];
                            String otherName = debtInfo['otherName'];
                            double netAmount = debtInfo['netAmount'];
                            bool amIPaying = netAmount < 0;
                            double displayAmount = netAmount.abs();
                            
                            return Container(
                              padding: EdgeInsets.all(16),
                              margin: EdgeInsets.zero,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: Colors.grey.shade300, width: 0.5),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.02),
                                    blurRadius: 10,
                                    offset: Offset(0, 4)
                                  )
                                ]
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Row(
                                      children: [
                                        CircleAvatar(
                                          backgroundColor: amIPaying ? Colors.red.shade50 : Colors.green.shade50,
                                          child: Icon(amIPaying ? Icons.arrow_upward : Icons.arrow_downward, color: amIPaying ? AppColors.expense : AppColors.success),
                                        ),
                                        SizedBox(width: 16),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                revealNickName(otherUid, otherName, nicknames, true),
                                                style: TextStyle(fontFamily: 'Montserrat_600', fontSize: 14, color: AppColors.black),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                              SizedBox(height: 4),
                                              Text(
                                                amIPaying ? "You owe" : "Owes you",
                                                style: TextStyle(fontFamily: 'Montserrat_400', fontSize: 12, color: Colors.grey.shade600),
                                              ),
                                            ]
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  SizedBox(width: 8),
                                  Flexible(
                                    child: Text(
                                      "₹${displayAmount.toStringAsFixed(2)}",
                                      style: TextStyle(
                                        fontFamily: 'Montserrat_600', 
                                        fontSize: 16, 
                                        color: amIPaying ? AppColors.expense : AppColors.success
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        )
            )
          );
        }
    );
  }
}
