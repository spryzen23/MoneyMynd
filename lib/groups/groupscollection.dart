import 'package:flutter/cupertino.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:moneymynd/constants.dart';
import 'package:moneymynd/groups/createorjoingroup.dart';
import 'package:moneymynd/groups/group.dart';
import 'package:moneymynd/groups/groupconstants.dart';
import 'package:moneymynd/groups/overallactivity.dart';

class GroupsCollection extends StatefulWidget {
  const GroupsCollection({super.key});

  @override
  State<GroupsCollection> createState() => _GroupsCollectionState();
}

class _GroupsCollectionState extends State<GroupsCollection> {
  List<DocumentSnapshot> listData = [];
  List<String> imagesurl = ["group0.jpg", "group1.jpg", "group2.png", "group3.jpg"];

  Stream documentStream = FirebaseFirestore.instance
      .collection('users')
      .doc(FirebaseAuth.instance.currentUser?.uid)
      .snapshots();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder(
      stream: FirebaseFirestore.instance
          .collection("users")
          .doc(FirebaseAuth.instance.currentUser?.uid.toString())
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return ErrorSnapshotPage();
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return ConnectingPage();
        }

        if (snapshot.hasData) {
          final docSnapshot = snapshot.data as DocumentSnapshot;
          if (!docSnapshot.exists) {
            return ConnectingPage();
          }

          if (snapshot.data?['sptx_groups'] == null) {
            return SomethingNullPage();
          }

          List<dynamic> mygroups = snapshot.data?['sptx_groups'] ?? [];



          return GestureDetector(
            onTap: () {
              FocusScopeNode currentFocus = FocusScope.of(context);
              if (!currentFocus.hasPrimaryFocus) {
                currentFocus.unfocus();
              }
            },
            child: SafeArea(
              child: Scaffold(
                backgroundColor: AppColors.background,
                body: SingleChildScrollView(
                  child: Container(
                    margin: EdgeInsets.only(top: 12.0, bottom: 24.0),
                    child: Center(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AppSectionHeader(
                            title: 'Groups',
                            subtitle: 'Keep shared expenses settled and visible',
                            action: AppOutlinedActionButton(
                              label: 'Summary',
                              icon: Icons.insights,
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => OverallActivity(),
                                    settings: RouteSettings(),
                                  ),
                                );
                              },
                            ),
                          ),
                          SizedBox(height: 16),
                          (mygroups.length == 0)
                              ? NoGroupsPage()
                              : ListView.separated(
                                  shrinkWrap: true,
                                  reverse: true,
                                  physics: NeverScrollableScrollPhysics(),
                                  itemCount: mygroups.length,
                                  itemBuilder: (context, index) {
                                    return AppCard(
                                      padding: EdgeInsets.all(14.0),
                                      child: Row(
                                        children: [
                                          Container(
                                            width: 92,
                                            height: 92,
                                            decoration: BoxDecoration(
                                              color: AppColors.surfaceMuted,
                                              borderRadius: BorderRadius.circular(8),
                                            ),
                                            child: ColorFiltered(
                                              colorFilter: ColorFilter.matrix(
                                                <double>[
                                                  0.2126, 0.7152, 0.0722, 0, 0,
                                                  0.2126, 0.7152, 0.0722, 0, 0,
                                                  0.2126, 0.7152, 0.0722, 0, 0,
                                                  0, 0, 0, 1, 0,
                                                ],
                                              ),
                                              child: Padding(
                                                padding: const EdgeInsets.all(10.0),
                                                child: Image.asset('assets/images/music.png'),
                                              ),
                                            ),
                                          ),
                                          SizedBox(width: 16),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              mainAxisAlignment: MainAxisAlignment.center,
                                              children: [
                                                Text(
                                                  '${mygroups[index]['sptx_groupname']}',
                                                  maxLines: 1,
                                                  style: TextStyle(
                                                    fontFamily: 'Montserrat_600',
                                                    fontSize: 18,
                                                    color: AppColors.black,
                                                  ),
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                                SizedBox(height: 4.0),
                                                Text(
                                                  "${deltaString(mygroups[index]['sptx_groupdelta'])}",
                                                  maxLines: 2,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontFamily: 'Montserrat_400',
                                                    fontSize: 10.5,
                                                    color: (double.tryParse(
                                                                  mygroups[index]['sptx_groupdelta'].toString()) ??
                                                              0) ==
                                                          0
                                                        ? AppColors.success
                                                        : AppColors.expense,
                                                  ),
                                                ),
                                                SizedBox(height: 12.0),
                                                AppOutlinedActionButton(
                                                  label: 'View More',
                                                  onTap: () {
                                                    Navigator.push(
                                                      context,
                                                      MaterialPageRoute(
                                                        builder: (context) => Group(
                                                          groupuid: mygroups[index]['sptx_groupuid'].toString(),
                                                          groupname: mygroups[index]['sptx_groupname'],
                                                        ),
                                                        settings: RouteSettings(),
                                                      ),
                                                    );
                                                  },
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                  separatorBuilder: (BuildContext context, int index) {
                                    return SizedBox(height: 16.0);
                                  },
                                ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        return LoadingPage();
      },
    );
  }
}
