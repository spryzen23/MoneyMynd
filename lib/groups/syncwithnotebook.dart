import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:moneymynd/constants.dart';
import 'package:uuid/uuid.dart';

class SyncWithNotebook extends StatefulWidget {
  final String myshare;
  final String reason;
  final String description;
  final String groupuid;
  final String groupname;
  final String grouptransaction;

  SyncWithNotebook({required this.myshare, required this.reason, required this.description, required this.groupuid, required this.groupname, required this.grouptransaction});

  //const SyncWithNotebook({super.key});

  @override
  State<SyncWithNotebook> createState() => _SyncWithNotebookState();
}

class _SyncWithNotebookState extends State<SyncWithNotebook> {
  // Keeps track of the expanded item
  int? _expandedindex;
  String _notebook = "";
  String _category = "";
  String _notebookuid = "";
  bool _loading = false;

  Future<bool> synctransaction() async {
    if (widget.myshare.isEmpty || widget.reason.isEmpty || _category.isEmpty) {
      SnackbarUtils.SimpleSnackBar(context: context, message: "Fill out all the fields !!", backgroundColor: AppColors.white, textColor: AppColors.error);
      return false;
    }

    RegExp regex = new RegExp(r'^[1-9][0-9]*(\.[0-9]{1,2})?$');
    if (!regex.hasMatch(widget.myshare)) {
      SnackbarUtils.SimpleSnackBar(context: context, message: "Invalid Amount !!", backgroundColor: AppColors.white, textColor: AppColors.error);
      return false;
    }

    try {
      if (mounted) {
        setState(() {
          _loading = true;
        });
      }
      var uuid = Uuid();
      String transactionuuid = uuid.v4(); // Generate a random unique ID
      int seconds = Timestamp.now().millisecondsSinceEpoch ~/ 1000;

      var latest = {
        'nkbs_amount': widget.myshare,
        'nkbs_category': _category,
        'nkbs_superiorcategory': _notebook,
        'nkbs_notebookname': _notebook,
        'nkbs_notebookuid': _notebookuid,
        'nkbs_type': "expense",
        'nkbs_description': widget.description,
        'nkbs_reason': widget.reason,
        'nkbs_fulldate': Timestamp.now(),
        'nkbs_sync': true,
        'nkbs_syncdetails': {
          'sptx_syncgroupuid': widget.groupuid,
          'sptx_syncgroupname': widget.groupname,
          'sptx_syncgrouptransaction': widget.grouptransaction,
        },
        'nkbs_transactionuuid': "$transactionuuid/$_notebookuid/$seconds",
        'nkbs_isstar': false,
      };

      try {
        await RetryPolicy.retry(() async {
          await FirebaseFirestore.instance.runTransaction((firebaseTransaction) async {
            DocumentSnapshot userdoc = await firebaseTransaction.get(FirebaseFirestore.instance.collection('users').doc(FirebaseAuth.instance.currentUser?.uid.toString()));
            DocumentSnapshot notebookdoc = await firebaseTransaction.get(FirebaseFirestore.instance.collection('users').doc(FirebaseAuth.instance.currentUser?.uid.toString()).collection('notebooks').doc('${_notebookuid}'));

            if (!userdoc.exists) {
              SnackbarUtils.SimpleSnackBar(context: context, message: "Couldn't find user doc !!", backgroundColor: AppColors.white, textColor: AppColors.error);
              throw Exception("Couldn't find user doc");
            }
            if (!notebookdoc.exists) {
              SnackbarUtils.SimpleSnackBar(context: context, message: "Couldn't find notebook doc !!", backgroundColor: AppColors.white, textColor: AppColors.error);
              throw Exception("Couldn't find notebook doc");
            }

            final userdata = userdoc.data() as Map<String, dynamic>;
            final notebookdata = notebookdoc.data() as Map<String, dynamic>;

            if (notebookdata['nkbs_notebooktransactions'] == null || userdata['nkbs_transactions'] == null) {
              SnackbarUtils.SimpleSnackBar(context: context, message: "Could not retrieve required data !!", backgroundColor: AppColors.white, textColor: AppColors.error);
              throw Exception("Could not retrieve required data");
            }

            List<dynamic> notebooktransactions = notebookdata['nkbs_notebooktransactions'];
            List<dynamic> usertransactions = userdata['nkbs_transactions'];

            List<dynamic> newNotebookTransactions = [latest, ...notebooktransactions];
            List<dynamic> newUserTransactions = [latest, ...usertransactions];

            firebaseTransaction.update(FirebaseFirestore.instance.collection('users').doc(FirebaseAuth.instance.currentUser?.uid.toString()).collection('notebooks').doc('${_notebookuid}'), {"nkbs_notebooktransactions": newNotebookTransactions});
            firebaseTransaction.update(FirebaseFirestore.instance.collection('users').doc(FirebaseAuth.instance.currentUser?.uid.toString()), {"nkbs_transactions": newUserTransactions});
          }).then((value) => {
                SnackbarUtils.SimpleSnackBar(context: context, message: "Synced transaction successfully !!", backgroundColor: AppColors.primary, textColor: AppColors.black),
              });
        });
        return true;
      } catch (error) {
        SnackbarUtils.SimpleSnackBar(context: context, message: "Syncing data failed !!", backgroundColor: AppColors.white, textColor: AppColors.error);
        rethrow;
      }
    } catch (e) {
      SnackbarUtils.SimpleSnackBar(context: context, message: "Syncing data failed !!", backgroundColor: AppColors.white, textColor: AppColors.error);
      return false;
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder(
        stream: FirebaseFirestore.instance.collection("users").doc(FirebaseAuth.instance.currentUser?.uid.toString()).snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return ErrorSnapshotPage();
          }

          if (snapshot.connectionState == ConnectionState.waiting) {
            return ConnectingPage();
          }

          if (snapshot.hasData) {
            if (snapshot.data?['nkbs_notebooks'] == null) {
              return SomethingNullPage();
            }

            List<dynamic> usernotebookslist = snapshot.data?['nkbs_notebooks'];

            return (_loading)
                ? LoadingPage()
                : Scaffold(
                    backgroundColor: AppColors.background,
                    extendBody: true,
                    body: SafeArea(
                      top: true,
                      child: SingleChildScrollView(
                        child: Container(
                          // height: (MediaQuery.of(context).size.height - 128),
                          padding: EdgeInsets.only(left: 12.0, right: 12.0),
                          child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                            SizedBox(height: 28),
                            Text("Sync With", style: TextStyle(fontSize: 16, color: AppColors.black, fontFamily: "Montserrat_600")),
                            Text("Notebook", style: TextStyle(fontSize: 16, color: AppColors.black, fontFamily: "Montserrat_600")),
                            SizedBox(
                              height: 32,
                            ),
                            Wrap(
                              children: [
                                Text(
                                  'Amount : ',
                                  style: TextStyle(fontSize: 12.8, color: AppColors.black, fontFamily: "Montserrat_400"),
                                ),
                                Text(
                                  '₹ ${widget.myshare}',
                                  style: TextStyle(fontSize: 12.8, color: AppColors.black, fontFamily: "Montserrat_600"),
                                ),
                              ],
                            ),
                            Wrap(
                              children: [
                                Text(
                                  'Reason : ',
                                  style: TextStyle(fontSize: 12.8, color: AppColors.black, fontFamily: "Montserrat_400"),
                                ),
                                Text(
                                  '${widget.reason}',
                                  style: TextStyle(fontSize: 12.8, color: AppColors.black, fontFamily: "Montserrat_400"),
                                ),
                              ],
                            ),
                            Wrap(
                              children: [
                                Text(
                                  'Description : ',
                                  style: TextStyle(fontSize: 12.8, color: AppColors.black, fontFamily: "Montserrat_400"),
                                ),
                                Text(
                                  '${widget.description}',
                                  style: TextStyle(fontSize: 12.8, color: AppColors.black, fontFamily: "Montserrat_400"),
                                ),
                              ],
                            ),
                            SizedBox(
                              height: 16,
                            ),
                            Row(
                              children: [
                                Text(
                                  "Notebook Selected : ",
                                  style: TextStyle(fontSize: 12.8, color: AppColors.black, fontFamily: "Montserrat_400"),
                                ),
                                Container(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 4,
                                    vertical: 1,
                                  ),
                                  decoration: BoxDecoration(color: (_notebook.length > 0) ? Colors.grey[400] : AppColors.background, borderRadius: BorderRadius.circular(4.0)),
                                  child: Text(
                                    "${(_notebook.length > 0) ? _notebook : "[No Notebook Selected]"}",
                                    style: TextStyle(fontSize: 12, color: AppColors.black, fontFamily: (_notebook.length > 0) ? "Montserrat_500" : "Montserrat_400"),
                                  ),
                                )
                              ],
                            ),
                            SizedBox(
                              height: 4,
                            ),
                            Row(
                              children: [
                                Text(
                                  "Category Selected : ",
                                  style: TextStyle(fontSize: 12.8, color: AppColors.black, fontFamily: (_notebook.length > 0) ? "Montserrat_400" : "Montserrat_400"),
                                ),
                                Container(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 4,
                                    vertical: 1,
                                  ),
                                  decoration: BoxDecoration(color: (_category.length > 0) ? Colors.grey[400] : AppColors.background, borderRadius: BorderRadius.circular(4.0)),
                                  child: Text(
                                    "${(_category.length > 0) ? _category : "[No Category Selected]"}",
                                    style: TextStyle(fontSize: 12, color: AppColors.black, fontFamily: (_category.length > 0) ? "Montserrat_500" : "Montserrat_400"),
                                  ),
                                )
                              ],
                            ),
                            SizedBox(
                              height: 16,
                            ),
                            Text(
                              "Notebooks List",
                              style: TextStyle(fontSize: 12.8, color: AppColors.black, fontFamily: "Montserrat_600"),
                            ),
                            SizedBox(
                              height: 16,
                            ),
                            (usernotebookslist.length == 0)
                                ? NoNotebookPage(
                                    height: 16.0,
                                  )
                                : ListView.separated(
                                    shrinkWrap: true,
                                    physics: NeverScrollableScrollPhysics(),
                                    reverse: true,
                                    itemCount: usernotebookslist.length,
                                    itemBuilder: (context, index) {
                                      final item = usernotebookslist[index];
                                      final isExpanded = index == _expandedindex;
                                      return Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          InkWell(
                                            onTap: () {
                                              setState(() {
                                                _expandedindex = isExpanded ? null : index;
                                              });
                                            },
                                            child: Container(
                                              padding: EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                                              width: double.infinity,
                                              decoration: BoxDecoration(
                                                  color: Colors.grey[300], // AppColors.secondary, //AppColors.background,
                                                  borderRadius: BorderRadius.circular(8.0),
                                                  boxShadow: [
                                                    BoxShadow(
                                                      color: Colors.black26,
                                                      offset: Offset(1, 2),
                                                      blurRadius: 4,
                                                    ),
                                                  ],
                                                  border: Border.all(
                                                    width: 0.5,
                                                  )), // color: AppColors.primary)),
                                              child: Text(item['nkbs_notebookname']),
                                            ),
                                          ),
                                          if (isExpanded)
                                            Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: (item['nkbs_expensecategories'] as List<dynamic>).map((subitem) {
                                                return Container(
                                                  margin: EdgeInsets.only(top: 8.0),
                                                  width: double.infinity,
                                                  child: InkWell(
                                                    onTap: () {
                                                      setState(() {
                                                        _notebook = item['nkbs_notebookname'];
                                                        _category = subitem;
                                                        _notebookuid = item['nkbs_notebookuid'];
                                                      });
                                                    },
                                                    child: Container(
                                                      padding: EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                                                      decoration: BoxDecoration(
                                                          color: AppColors.background,
                                                          borderRadius: BorderRadius.circular(8.0),
                                                          boxShadow: [
                                                            BoxShadow(
                                                              color: Colors.black26,
                                                              offset: Offset(1, 2),
                                                              blurRadius: 4,
                                                            ),
                                                          ],
                                                          border: Border.all(width: 0.5, color: AppColors.primary)),
                                                      child: Text(
                                                        '$subitem',
                                                        style: TextStyle(color: AppColors.black, fontFamily: 'Montserrat_400', fontSize: 12),
                                                      ),
                                                    ),
                                                  ),
                                                );
                                              }).toList(),
                                            ),
                                        ],
                                      );
                                    },
                                    separatorBuilder: (context, index) {
                                      return SizedBox(
                                        height: 16.0,
                                      );
                                    },
                                  ),
                            SizedBox(
                              height: 16,
                            ),
                            Container(
                              margin: EdgeInsets.only(top: 24.0),
                              child: InkWell(
                                onTap: () async {
                                  await synctransaction().then((ans) async {
                                    if (ans) {
                                      SnackbarUtils.AwesomeSnackBar(context: context, title: "Success !!", message: "Expense synced successfully !!", contentType: ContentType.success);
                                      Navigator.pop(context);
                                      Navigator.pop(context);
                                    } else {
                                      SnackbarUtils.AwesomeSnackBar(context: context, title: "Snap !!", message: "Sync to Notebook failed !!", contentType: ContentType.failure);
                                    }
                                  });
                                },
                                child: Container(
                                  height: 56,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(8.0),
                                    color: AppColors.black,
                                  ),
                                  child: Center(
                                    child: Text(
                                      'Submit',
                                      style: TextStyle(fontSize: 16.0, fontFamily: 'Montserrat_600', color: Colors.white),
                                    ),
                                  ),
                                ),
                              ),
                            )
                          ]),
                        ),
                      ),
                    ));
          }

          return LoadingPage();
        });
  }
}

