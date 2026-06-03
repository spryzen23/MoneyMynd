import 'package:flutter/cupertino.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:moneymynd/constants.dart';
import 'package:moneymynd/notebooks/createnotebook.dart';
import 'package:moneymynd/notebooks/notebook.dart';
import 'package:moneymynd/notebooks/overallreport.dart';

class NotebooksCollection extends StatefulWidget {
  const NotebooksCollection({super.key});

  @override
  State<NotebooksCollection> createState() => _NotebooksCollectionState();
}

class _NotebooksCollectionState extends State<NotebooksCollection> {
  // final Stream<QuerySnapshot> _usersStream = FirebaseFirestore.instance.collection('users').snapshots();

  // Stream documentStream = FirebaseFirestore.instance.collection('users').doc(FirebaseAuth.instance.currentUser?.uid).snapshots();

  @override
  Widget build(BuildContext context) {
    // return StreamBuilder<QuerySnapshot>(
    return StreamBuilder(
        stream: FirebaseFirestore.instance.collection("users").doc(FirebaseAuth.instance.currentUser?.uid.toString()).snapshots(),
        builder: (BuildContext context, AsyncSnapshot snapshot) {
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

            if (snapshot.data?['nkbs_notebooks'] == null) {
              return SomethingNullPage();
            }

            List<dynamic> listdata = snapshot.data?['nkbs_notebooks'];
            return Scaffold(
              extendBody: true,
              extendBodyBehindAppBar: true,
              backgroundColor: AppColors.background, //Color(0xFF161927),
              body: SingleChildScrollView(
                  child: Container(
                      margin: EdgeInsets.only(top: 12.0, bottom: 24.0),
                      child: Center(
                          child: Column(children: [
                        AppSectionHeader(
                          title: 'Notebooks',
                          subtitle: 'Store expenses in organized ledgers',
                          action: AppOutlinedActionButton(
                            label: 'Overall',
                            icon: Icons.insights,
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => OverallReport(),
                                  settings: RouteSettings(),
                                ),
                              );
                            },
                          ),
                        ),
                        SizedBox(height: 16),
                        (listdata.length == 0)
                            ? NoNotebookPage(height: 72.0)
                            : ListView.separated(
                                shrinkWrap: true,
                                reverse: true,
                                physics: NeverScrollableScrollPhysics(),
                                itemCount: listdata.length,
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
                                        SizedBox(
                                          width: 16,
                                        ),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            children: [
                                              Text(
                                                '${listdata[index]['nkbs_notebookname']}',
                                                maxLines: 1,
                                                style: TextStyle(fontFamily: 'Montserrat_600', fontSize: 18, color: AppColors.black),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                              SizedBox(height: 4.0),
                                              Text(
                                                "${listdata[index]['nkbs_notebookdescription']}",
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(fontFamily: 'Montserrat_400', fontSize: 10.5, color: AppColors.textMuted),
                                              ),
                                              SizedBox(
                                                height: 12.0,
                                              ),
                                              AppOutlinedActionButton(
                                                label: 'View More',
                                                onTap: () {
                                                  Navigator.push(
                                                    context,
                                                    MaterialPageRoute(
                                                      builder: (context) => Notebook(notebookuid: listdata[index]['nkbs_notebookuid'].toString(), notebookname: listdata[index]['nkbs_notebookname'], notebookdescription: listdata[index]['nkbs_notebookdescription']),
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
                                separatorBuilder: (context, index) {
                                  return Divider(
                                    color: Colors.transparent,
                                    height: 24,
                                  );
                                },
                              ),
                      ])))),
            );
          }

          return LoadingPage();
        });
  }
}
