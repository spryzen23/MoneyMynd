import 'package:flutter/material.dart';
import 'package:moneymynd/groups/sync_center.dart';
import 'package:moneymynd/groups/pending_review.dart';

class ActionCenter extends StatelessWidget {
  final String groupid;
  final String groupname;

  const ActionCenter({
    Key? key,
    required this.groupid,
    required this.groupname,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          automaticallyImplyLeading: false,
          toolbarHeight: 100,
          title: Padding(
            padding: const EdgeInsets.only(left: 8.0, top: 16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text("Action",
                    style: TextStyle(
                        fontFamily: 'Montserrat_600',
                        fontSize: 20.0,
                        color: Colors.black)),
                Text("Center",
                    style: TextStyle(
                        fontFamily: 'Montserrat_600',
                        fontSize: 20.0,
                        color: Colors.black)),
              ],
            ),
          ),
          bottom: TabBar(
            indicatorColor: Colors.black,
            labelColor: Colors.black,
            unselectedLabelColor: Colors.grey.shade500,
            labelStyle: TextStyle(fontFamily: 'Montserrat_600', fontSize: 14),
            tabs: [
              Tab(text: "To Sync"),
              Tab(text: "To Review"),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            // We pass a flag or just reuse the existing screens
            // by modifying them to return just the body if needed,
            // but since they have their own Scaffolds, it might look weird nested.
            // Let's modify SyncCenter and PendingReview to optionally hide their AppBars!
            SyncCenter(
                groupid: groupid, groupname: groupname, hideAppBar: true),
            PendingReview(groupid: groupid, hideAppBar: true),
          ],
        ),
      ),
    );
  }
}
