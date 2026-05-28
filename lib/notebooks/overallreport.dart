import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flip_card/flip_card.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:material_dialogs/material_dialogs.dart';
import 'package:material_dialogs/widgets/buttons/icon_button.dart';
import 'package:material_dialogs/widgets/buttons/icon_outline_button.dart';
import 'package:moneymynd/constants.dart';
import 'package:moneymynd/groups/grouptransactiondetail.dart';
import 'package:moneymynd/notebooks/editnotebooktransaction.dart';
import 'package:syncfusion_flutter_charts/charts.dart';
import 'package:intl/intl.dart';

class OverallReport extends StatefulWidget {
  const OverallReport({super.key});

  @override
  State<OverallReport> createState() => _OverallReportState();
}

class _OverallReportState extends State<OverallReport> {
  int _tabindex = 4;

  bool _tabs = true;
  bool _star = false;
  bool _sync = false;
  bool _startoggle = false;

  bool _loading = false;

  bool _showcategory = false;
  List<dynamic> _deselectedcategories = [];

  bool _calendar = false;
  bool _customstart = false;
  bool _customend = false;
  DateTime _startdate = DateTime(1975);
  DateTime _enddate = DateTime(2050);

  Map<String, bool> _optimisticStarState = {};

  GlobalKey<FlipCardState> cardKey = GlobalKey<FlipCardState>();

  void tracegrouptransaction(String groupid, String activityid) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => GroupTransactionDetail(
          transactionid: activityid,
          groupid: groupid,
        ),
      ),
    );
  }

  Future<bool> togglestar(String id, String notebookuid) async {
    try {
      await RetryPolicy.retry(() async {
        await FirebaseFirestore.instance
            .runTransaction((firebaseTransaction) async {
          DocumentSnapshot userdoc = await firebaseTransaction.get(
              FirebaseFirestore.instance
                  .collection('users')
                  .doc(FirebaseAuth.instance.currentUser?.uid.toString()));
          DocumentSnapshot notebookdoc = await firebaseTransaction.get(
              FirebaseFirestore.instance
                  .collection('users')
                  .doc(FirebaseAuth.instance.currentUser?.uid.toString())
                  .collection('notebooks')
                  .doc('${notebookuid}'));

          if (!userdoc.exists) {
            SnackbarUtils.SimpleSnackBar(
                context: context,
                message: "Couldn't find user data !!",
                backgroundColor: AppColors.white,
                textColor: AppColors.error);
            return false;
          }
          if (!notebookdoc.exists) {
            SnackbarUtils.SimpleSnackBar(
                context: context,
                message: "Couldn't find notebook data !!",
                backgroundColor: AppColors.white,
                textColor: AppColors.error);
            return false;
          }

          final userdata = userdoc.data() as Map<String, dynamic>;
          final notebookdata = notebookdoc.data() as Map<String, dynamic>;

          if (notebookdata['nkbs_notebooktransactions'] == null ||
              userdata['nkbs_transactions'] == null) {
            SnackbarUtils.SimpleSnackBar(
                context: context,
                message: "Required user data did not load !!",
                backgroundColor: AppColors.white,
                textColor: AppColors.error);
            return false;
          }

          List<dynamic> notebooktransactions =
              notebookdata['nkbs_notebooktransactions'];
          List<dynamic> usertransactions = userdata['nkbs_transactions'];

          for (int ind = 0; ind < notebooktransactions.length; ind++) {
            if (notebooktransactions[ind]['nkbs_transactionuuid'] == id) {
              notebooktransactions[ind]['nkbs_isstar'] =
                  !notebooktransactions[ind]['nkbs_isstar'];
              break;
            }
          }

          for (int ind = 0; ind < usertransactions.length; ind++) {
            if (usertransactions[ind]['nkbs_transactionuuid'] == id) {
              usertransactions[ind]['nkbs_isstar'] =
                  !usertransactions[ind]['nkbs_isstar'];
              break;
            }
          }

          List<dynamic> newNotebookTransactions = notebooktransactions;
          List<dynamic> newUserTransactions = usertransactions;

          firebaseTransaction.update(
              FirebaseFirestore.instance
                  .collection('users')
                  .doc(FirebaseAuth.instance.currentUser?.uid.toString())
                  .collection('notebooks')
                  .doc('${notebookuid}'),
              {"nkbs_notebooktransactions": newNotebookTransactions});
          firebaseTransaction.update(
              FirebaseFirestore.instance
                  .collection('users')
                  .doc(FirebaseAuth.instance.currentUser?.uid.toString()),
              {"nkbs_transactions": newUserTransactions});
        }).then((value) => {
                  SnackbarUtils.SimpleSnackBar(
                      context: context,
                      message: "Transaction starred successfully !!",
                      backgroundColor: AppColors.primary,
                      textColor: AppColors.white),
                });
      });

      return true;
    } catch (error) {
      SnackbarUtils.SimpleSnackBar(
          context: context,
          message: "Failed to star transaction !!",
          backgroundColor: AppColors.white,
          textColor: AppColors.error);
      return false;
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  Future<void> deletetransaction(String id, String notebookuid) async {
    Dialogs.materialDialog(
        msg: 'Are you sure ? You can\'t undo this',
        title: "Delete",
        color: Colors.white,
        context: context,
        dialogWidth: kIsWeb ? 0.3 : null,
        onClose: (value) => print("returned value is '$value'"),
        actions: [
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
            onPressed: () async {
              try {
                await RetryPolicy.retry(() async {
                  await FirebaseFirestore.instance
                      .runTransaction((firebaseTransaction) async {
                    DocumentSnapshot userdoc = await firebaseTransaction.get(
                        FirebaseFirestore.instance.collection('users').doc(
                            FirebaseAuth.instance.currentUser?.uid.toString()));
                    DocumentSnapshot notebookdoc =
                        await firebaseTransaction.get(FirebaseFirestore.instance
                            .collection('users')
                            .doc(FirebaseAuth.instance.currentUser?.uid
                                .toString())
                            .collection('notebooks')
                            .doc('${notebookuid}'));

                    if (!userdoc.exists) {
                      SnackbarUtils.SimpleSnackBar(
                          context: context,
                          message: "Couldn't find user doc !!",
                          backgroundColor: AppColors.white,
                          textColor: AppColors.error);
                      return;
                    }
                    if (!notebookdoc.exists) {
                      SnackbarUtils.SimpleSnackBar(
                          context: context,
                          message: "Couldn't find notebook doc !!",
                          backgroundColor: AppColors.white,
                          textColor: AppColors.error);
                      return;
                    }
                    final userdata = userdoc.data() as Map<String, dynamic>;
                    final notebookdata =
                        notebookdoc.data() as Map<String, dynamic>;

                    if (notebookdata['nkbs_notebooktransactions'] == null ||
                        userdata['nkbs_transactions'] == null) {
                      SnackbarUtils.SimpleSnackBar(
                          context: context,
                          message: "Required data not found !!",
                          backgroundColor: AppColors.white,
                          textColor: AppColors.error);
                      return;
                    }

                    List<dynamic> notebooktransactions =
                        notebookdata['nkbs_notebooktransactions'];
                    List<dynamic> usertransactions =
                        userdata['nkbs_transactions'];

                    List<dynamic> newNotebookTransactions =
                        notebooktransactions.where((transaction) {
                      return (transaction['nkbs_transactionuuid'] != id);
                    }).toList();

                    List<dynamic> newUserTransactions =
                        usertransactions.where((transaction) {
                      return (transaction['nkbs_transactionuuid'] != id);
                    }).toList();

                    firebaseTransaction.update(
                        FirebaseFirestore.instance
                            .collection('users')
                            .doc(FirebaseAuth.instance.currentUser?.uid
                                .toString())
                            .collection('notebooks')
                            .doc('${notebookuid}'),
                        {"nkbs_notebooktransactions": newNotebookTransactions});
                    firebaseTransaction.update(
                        FirebaseFirestore.instance.collection('users').doc(
                            FirebaseAuth.instance.currentUser?.uid.toString()),
                        {"nkbs_transactions": newUserTransactions});
                  }).then((value) => {
                            SnackbarUtils.SimpleSnackBar(
                                context: context,
                                message: "Transaction deleted successfully !!",
                                backgroundColor: AppColors.primary,
                                textColor: AppColors.white),
                          });
                });
              } catch (error) {
                SnackbarUtils.SimpleSnackBar(
                    context: context,
                    message: "Failed to delete transaction !!",
                    backgroundColor: AppColors.white,
                    textColor: AppColors.error);
              }

              Navigator.of(context).pop();
            },
            text: "Delete",
            iconData: Icons.delete,
            color: AppColors.error,
            textStyle: TextStyle(color: Colors.white),
            iconColor: Colors.white,
          ),
        ]);
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder(
        stream: FirebaseFirestore.instance
            .collection("users")
            .doc(FirebaseAuth.instance.currentUser?.uid.toString())
            .snapshots(),
        builder: (BuildContext context, AsyncSnapshot snapshot) {
          if (snapshot.hasError) {
            return ErrorSnapshotPage();
          }

          if (snapshot.connectionState == ConnectionState.waiting) {
            return ConnectingPage();
          }

          if (snapshot.hasData) {
            if ((snapshot.data?['nkbs_overallcategory'] == null) ||
                (snapshot.data?['nkbs_transactions'] == null)) {
              return SomethingNullPage();
            }

            //  INITIALIZATIONS
            // List<dynamic> firebaseIncomeCategories = snapshot.data?['incomeCategory'];
            List<dynamic> firebasecategories =
                snapshot.data?['nkbs_overallcategory'];
            List<dynamic> firebasetransactions =
                snapshot.data?['nkbs_transactions'];

            //  SET STATES
            // List<dynamic> transactions = firebasetransactions.where((element) => ((_deselectedcategories.contains(element['nkbs_overallcategory']) == false) && (DateTime.fromMillisecondsSinceEpoch(element['nkbs_fulldate'].seconds * 1000).isAfter(_startdate)) && (DateTime.fromMillisecondsSinceEpoch(element['nkbs_fulldate'].seconds * 1000).isBefore(_enddate.add(Duration(days: 1)))))).toList();

            List<dynamic> transactions = firebasetransactions.where((element) {
              final categoryCondition = !_deselectedcategories
                  .contains(element['nkbs_superiorcategory']);
              final dateCondition = DateTime.fromMillisecondsSinceEpoch(
                          element['nkbs_fulldate'].seconds * 1000)
                      .isAfter(_startdate) &&
                  DateTime.fromMillisecondsSinceEpoch(
                          element['nkbs_fulldate'].seconds * 1000)
                      .isBefore(_enddate);
              final starCondition =
                  _star ? element['nkbs_isstar'] == true : true;
              final syncCondition = _sync ? element['nkbs_sync'] == true : true;
              return categoryCondition &&
                  dateCondition &&
                  starCondition &&
                  syncCondition;
            }).toList();

            Map<String, dynamic> expenses = (transactions.isNotEmpty)
                ? transactions.reduce((value, element) {
                    return {
                      'nkbs_amount':
                          double.parse(value['nkbs_amount'].toString()) +
                              double.parse(element['nkbs_amount'].toString()),
                    };
                  })
                : {'nkbs_amount': 0};

            List<double> result = (transactions.isNotEmpty)
                ? List.generate(
                    firebasecategories.length,
                    (i) => transactions
                        .where((t) => (t['nkbs_superiorcategory'] ==
                            firebasecategories[i]))
                        .fold(
                            0,
                            (sum, t) =>
                                sum +
                                double.parse(t['nkbs_amount'].toString())))
                : List.filled(firebasecategories.length, 0);
            List<ChartData> newChartData = List.generate(
                firebasecategories.length,
                (i) => ChartData(firebasecategories[i], result[i]));
            final Map<String, double> monthlyTotals = {};
            for (final transaction in transactions) {
              final date = DateTime.fromMillisecondsSinceEpoch(
                  transaction['nkbs_fulldate'].seconds * 1000);
              final month = DateFormat('MMM yy').format(date);
              monthlyTotals[month] = (monthlyTotals[month] ?? 0) +
                  double.parse(transaction['nkbs_amount'].toString());
            }
            final List<ChartData> monthlyChartData = monthlyTotals.entries
                .map((entry) => ChartData(entry.key, entry.value))
                .toList();

            return (_loading)
                ? LoadingPage()
                : GestureDetector(
                    onTap: () {
                      FocusScopeNode currentFocus = FocusScope.of(context);
                      if (!currentFocus.hasPrimaryFocus) {
                        currentFocus.unfocus();
                      }
                    },
                    child: SafeArea(
                      top: false,
                      child: ClipRect(
                        child: Scaffold(
                          backgroundColor: AppColors.background,
                          extendBody: true,
                          body: SingleChildScrollView(
                            child: Container(
                                margin:
                                    EdgeInsets.only(top: 48.0, bottom: 32.0),
                                padding:
                                    EdgeInsets.only(left: 12.0, right: 12.0),
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Container(
                                              // color: AppColors.black,
                                              // padding: EdgeInsets.only(left: 16.0, right: 16.0),
                                              child: Row(children: [
                                                  Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Text(
                                                        "Overall",
                                                        style: TextStyle(
                                                            fontFamily:
                                                                'Montserrat_600',
                                                            fontSize: 20,
                                                            color:
                                                                Colors.black87),
                                                      ),
                                                      Text(
                                                        "Combined report for all notebooks !!",
                                                        style: TextStyle(
                                                            fontFamily:
                                                                'Montserrat_600',
                                                            fontSize: 8,
                                                            color:
                                                                Colors.black87),
                                                      ),
                                                    ],
                                                  ),
                                                ]),
                                            ),
                                          ),
                                          InkWell(
                                            onTap: () {
                                              setState(() {
                                                _showcategory = !_showcategory;
                                              });
                                            },
                                            child: Container(
                                              // color: AppColors.primary,
                                              padding: EdgeInsets.only(
                                                  top: 8.0,
                                                  bottom: 8.0,
                                                  right: 4.0,
                                                  left: 8.0),
                                              // color: Colors.greenAccent,
                                              child: Row(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment.end,
                                                  children: [
                                                    Text('Awesome Filters',
                                                        style: TextStyle(
                                                            color:
                                                                AppColors.black,
                                                            fontFamily:
                                                                "Montserrat_400",
                                                            fontSize: 12)),
                                                    SizedBox(width: 4),
                                                    Icon(
                                                      Icons.filter_alt,
                                                      color: AppColors.black,
                                                      size: 16,
                                                    ),
                                                  ]),
                                            ),
                                          ),
                                        ],
                                      ),

                                      if (_startoggle)
                                        Container(
                                          margin: EdgeInsets.only(top: 8),
                                          padding: EdgeInsets.symmetric(
                                              vertical: 4, horizontal: 8),
                                          decoration: BoxDecoration(
                                              border: Border.all(
                                                  width: 0.5,
                                                  color: AppColors.black),
                                              borderRadius: BorderRadius.only(
                                                topRight: Radius.circular(8),
                                                bottomLeft: Radius.circular(8),
                                                bottomRight: Radius.circular(8),
                                              )),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                "Open for new feature suggestions to add here !!",
                                                style: TextStyle(fontSize: 12),
                                              ),
                                            ],
                                          ),
                                        ),

                                      if (_showcategory)
                                        Container(
                                          margin: EdgeInsets.only(top: 16.0),
                                          padding: EdgeInsets.all(
                                            16.0,
                                          ),
                                          decoration: BoxDecoration(
                                            border: Border.all(
                                                width: 0.5,
                                                color: AppColors.black),
                                            borderRadius: BorderRadius.only(
                                                topLeft: Radius.circular(16),
                                                bottomLeft: Radius.circular(16),
                                                bottomRight:
                                                    Radius.circular(16)),
                                            // color: Color(0xFF1D2135),
                                            color: Colors.grey[50],
                                          ),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                mainAxisAlignment:
                                                    MainAxisAlignment
                                                        .spaceBetween,
                                                children: [
                                                  Text(
                                                    "Show only starred transactions ?",
                                                    style:
                                                        TextStyle(fontSize: 12),
                                                  ),
                                                  SizedBox(
                                                    width: 8,
                                                  ),
                                                  InkWell(
                                                    onTap: () {
                                                      setState(() {
                                                        _star = !_star;
                                                      });
                                                    },
                                                    child: _star
                                                        ? Icon(
                                                            Icons
                                                                .star_outline_rounded,
                                                            color: AppColors
                                                                .primary,
                                                            weight: 0.2,
                                                            size: 19.6,
                                                          )
                                                        : Icon(
                                                            Icons
                                                                .star_outline_rounded,
                                                            weight: 0.2,
                                                            size: 19.6,
                                                          ),
                                                  )
                                                ],
                                              ),
                                              SizedBox(
                                                height: 4,
                                              ),
                                              Row(
                                                mainAxisAlignment:
                                                    MainAxisAlignment
                                                        .spaceBetween,
                                                children: [
                                                  Text(
                                                    "Show only synced transactions ?",
                                                    style:
                                                        TextStyle(fontSize: 12),
                                                  ),
                                                  SizedBox(
                                                    width: 8,
                                                  ),
                                                  InkWell(
                                                    onTap: () {
                                                      setState(() {
                                                        _sync = !_sync;
                                                      });
                                                    },
                                                    child: _sync
                                                        ? Icon(
                                                            Icons.sync_rounded,
                                                            color: AppColors
                                                                .primary,
                                                            weight: 0.2,
                                                            size: 18.0,
                                                          )
                                                        : Icon(
                                                            Icons.sync_rounded,
                                                            weight: 0.2,
                                                            size: 18.0,
                                                          ),
                                                  ),
                                                ],
                                              ),
                                              Container(
                                                padding: EdgeInsets.symmetric(
                                                    vertical: 8),
                                                child: Text("Categories filter",
                                                    style: TextStyle(
                                                        color: AppColors.black,
                                                        fontFamily:
                                                            "Montserrat_600",
                                                        fontSize: 10.8)),
                                              ),
                                              ListView.separated(
                                                padding: EdgeInsets.zero,
                                                shrinkWrap: true,
                                                physics:
                                                    NeverScrollableScrollPhysics(),
                                                itemCount:
                                                    firebasecategories.length,
                                                itemBuilder: (context, index) {
                                                  return InkWell(
                                                    onTap: () {
                                                      setState(() {
                                                        if (_deselectedcategories
                                                            .contains(
                                                                firebasecategories[
                                                                    index])) {
                                                          _deselectedcategories
                                                              .removeWhere((item) =>
                                                                  item ==
                                                                  '${firebasecategories[index]}');
                                                        } else {
                                                          _deselectedcategories.add(
                                                              firebasecategories[
                                                                  index]);
                                                        }
                                                      });
                                                    },
                                                    child: Container(
                                                      padding:
                                                          EdgeInsets.symmetric(
                                                              horizontal: 16.0,
                                                              vertical: 8.0),
                                                      decoration: BoxDecoration(
                                                          color: (_deselectedcategories.contains(
                                                                  firebasecategories[
                                                                      index]))
                                                              ? AppColors
                                                                  .background
                                                              : AppColors
                                                                  .secondary,
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(
                                                                      8.0),
                                                          boxShadow: []),
                                                      child: Text(
                                                        '${firebasecategories[index]}',
                                                        style: TextStyle(
                                                            color:
                                                                AppColors.black,
                                                            fontFamily:
                                                                'Montserrat_400',
                                                            fontSize: 12.0),
                                                      ),
                                                    ),
                                                  );
                                                },
                                                separatorBuilder:
                                                    (context, index) {
                                                  return SizedBox(
                                                    height: 8,
                                                  );
                                                },
                                              ),
                                            ],
                                          ),
                                        ),

                                      SizedBox(
                                        height: 24.0,
                                      ),

                                      Row(
                                        children: [
                                          Expanded(
                                              flex: 2,
                                              child: InkWell(
                                                onTap: () {
                                                  DateTime day = DateTime.now()
                                                      .subtract(Duration(
                                                          days: DateTime.now()
                                                                  .weekday %
                                                              7));
                                                  setState(() {
                                                    _tabindex = 0;
                                                    _calendar = false;
                                                    _startdate = DateTime(
                                                        day.year,
                                                        day.month,
                                                        day.day);
                                                    _enddate = DateTime(
                                                            DateTime.now().year,
                                                            DateTime.now()
                                                                .month,
                                                            DateTime.now().day)
                                                        .add(const Duration(
                                                            days: 1));
                                                    _customstart = false;
                                                    _customend = false;
                                                  });
                                                },
                                                child: Container(
                                                  height: 48.0,
                                                  decoration: BoxDecoration(
                                                    color: (_tabindex == 0)
                                                        ? AppColors.black
                                                        : Colors.transparent,
                                                    borderRadius:
                                                        BorderRadius.only(
                                                            topLeft: Radius
                                                                .circular(32),
                                                            bottomLeft:
                                                                Radius.circular(
                                                                    32)),
                                                    border: Border.all(
                                                        width: 0.2,
                                                        color: (_tabindex == 0)
                                                            ? Colors.white
                                                            : AppColors.black),
                                                  ),
                                                  child: Center(
                                                      child: Text(
                                                    '1W',
                                                    style: TextStyle(
                                                        fontFamily:
                                                            'Montserrat_400',
                                                        color: (_tabindex == 0)
                                                            ? Colors.white
                                                            : AppColors.black),
                                                  )),
                                                ),
                                              )),
                                          Expanded(
                                              flex: 2,
                                              child: InkWell(
                                                onTap: () {
                                                  DateTime day = DateTime(
                                                      DateTime.now().year,
                                                      DateTime.now().month,
                                                      1);
                                                  setState(() {
                                                    _tabindex = 1;
                                                    _calendar = false;
                                                    _startdate = DateTime(
                                                        day.year,
                                                        day.month,
                                                        day.day);
                                                    _enddate = DateTime(
                                                            DateTime.now().year,
                                                            DateTime.now()
                                                                .month,
                                                            DateTime.now().day)
                                                        .add(const Duration(
                                                            days: 1));
                                                    _customstart = false;
                                                    _customend = false;
                                                  });
                                                },
                                                child: Container(
                                                  decoration: BoxDecoration(
                                                      color: (_tabindex == 1)
                                                          ? AppColors.black
                                                          : Colors.transparent,
                                                      border: Border.all(
                                                          width: 0.2,
                                                          color:
                                                              (_tabindex == 1)
                                                                  ? Colors.white
                                                                  : AppColors
                                                                      .black)),
                                                  height: 48.0,
                                                  child: Center(
                                                      child: Text(
                                                    '1M',
                                                    style: TextStyle(
                                                        fontFamily:
                                                            'Montserrat_400',
                                                        color: (_tabindex == 1)
                                                            ? Colors.white
                                                            : AppColors.black),
                                                  )),
                                                ),
                                              )),
                                          Expanded(
                                              flex: 2,
                                              child: InkWell(
                                                onTap: () {
                                                  DateTime day = DateTime(
                                                      DateTime.now().year,
                                                      DateTime.now().month - 5,
                                                      1);

                                                  setState(() {
                                                    _tabindex = 2;
                                                    _calendar = false;
                                                    _startdate = DateTime(
                                                        day.year,
                                                        day.month,
                                                        day.day);
                                                    _enddate = DateTime(
                                                            DateTime.now().year,
                                                            DateTime.now()
                                                                .month,
                                                            DateTime.now().day)
                                                        .add(const Duration(
                                                            days: 1));
                                                    _customstart = false;
                                                    _customend = false;
                                                  });
                                                },
                                                child: Container(
                                                  height: 48.0,
                                                  decoration: BoxDecoration(
                                                      color: (_tabindex == 2)
                                                          ? AppColors.black
                                                          : Colors.transparent,
                                                      border: Border.all(
                                                          width: 0.2,
                                                          color:
                                                              (_tabindex == 2)
                                                                  ? Colors.white
                                                                  : AppColors
                                                                      .black)),
                                                  child: Center(
                                                      child: Text(
                                                    '6M',
                                                    style: TextStyle(
                                                        fontFamily:
                                                            'Montserrat_400',
                                                        color: (_tabindex == 2)
                                                            ? Colors.white
                                                            : AppColors.black),
                                                  )),
                                                ),
                                              )),
                                          Expanded(
                                              flex: 2,
                                              child: InkWell(
                                                onTap: () {
                                                  DateTime day = DateTime(
                                                      DateTime.now().year,
                                                      1,
                                                      1);
                                                  setState(() {
                                                    _tabindex = 3;
                                                    _calendar = false;
                                                    _startdate = DateTime(
                                                        day.year,
                                                        day.month,
                                                        day.day);
                                                    _enddate = DateTime(
                                                            DateTime.now().year,
                                                            DateTime.now()
                                                                .month,
                                                            DateTime.now().day)
                                                        .add(const Duration(
                                                            days: 1));
                                                    _customstart = false;
                                                    _customend = false;
                                                  });
                                                },
                                                child: Container(
                                                  height: 48.0,
                                                  decoration: BoxDecoration(
                                                    color: (_tabindex == 3)
                                                        ? AppColors.black
                                                        : Colors.transparent,
                                                    border: Border.all(
                                                        width: 0.2,
                                                        color: (_tabindex == 3)
                                                            ? Colors.white
                                                            : AppColors.black),
                                                    // borderRadius: BorderRadius.only(topRight: Radius.circular(32), bottomRight: Radius.circular(32)),
                                                  ),
                                                  child: Center(
                                                      child: Text(
                                                    '1Y',
                                                    style: TextStyle(
                                                      fontFamily:
                                                          'Montserrat_400',
                                                      color: (_tabindex == 3)
                                                          ? Colors.white
                                                          : AppColors.black,
                                                    ),
                                                  )),
                                                ),
                                              )),
                                          Expanded(
                                              flex: 3,
                                              child: InkWell(
                                                onTap: () {
                                                  setState(() {
                                                    _tabindex = 4;
                                                    _calendar = !_calendar;
                                                  });
                                                  if (!_customstart) {
                                                    setState(() {
                                                      _startdate =
                                                          DateTime(1975);
                                                    });
                                                  }
                                                  if (!_customend) {
                                                    setState(() {
                                                      _enddate = DateTime(2050);
                                                    });
                                                  }
                                                },
                                                child: Container(
                                                  height: 48.0,
                                                  decoration: BoxDecoration(
                                                    color: (_tabindex == 4)
                                                        ? AppColors.black
                                                        : Colors.transparent,
                                                    border: Border.all(
                                                        width: 0.2,
                                                        color: (_tabindex == 4)
                                                            ? Colors.white
                                                            : AppColors.black),
                                                    borderRadius:
                                                        BorderRadius.only(
                                                            topRight: Radius
                                                                .circular(32),
                                                            bottomRight:
                                                                Radius.circular(
                                                                    32)),
                                                  ),
                                                  child: Center(
                                                      child: Text(
                                                    'Custom',
                                                    style: TextStyle(
                                                      fontFamily:
                                                          'Montserrat_400',
                                                      color: (_tabindex == 4)
                                                          ? Colors.white
                                                          : AppColors.black,
                                                    ),
                                                  )),
                                                ),
                                              )),
                                        ],
                                      ),

                                      if (_calendar)
                                        SizedBox(
                                          height: 16.0,
                                        ),

                                      if (_calendar)
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceEvenly,
                                          children: [
                                            Expanded(
                                                child: Container(
                                                    child: Center(
                                                        child: Text(
                                              "Start Date",
                                              style: TextStyle(
                                                  fontFamily: 'Montserrat_400',
                                                  color: AppColors.black,
                                                  fontSize: 12.0),
                                            )))),
                                            Expanded(
                                                child: InkWell(
                                                    onTap: () async {
                                                      DateTime? dateSelected =
                                                          await showDatePicker(
                                                        context: context,
                                                        initialDate:
                                                            DateTime.now(),
                                                        firstDate:
                                                            DateTime(2001),
                                                        lastDate:
                                                            DateTime(2050),
                                                      );

                                                      if (dateSelected !=
                                                          null) {
                                                        setState(() {
                                                          _startdate =
                                                              dateSelected;
                                                          _customstart = true;
                                                        });
                                                      }
                                                    },
                                                    child: Container(
                                                        padding: EdgeInsets.symmetric(
                                                            vertical: 4),
                                                        decoration: BoxDecoration(
                                                            border: Border.all(
                                                                width: 0.5,
                                                                color: AppColors
                                                                    .black),
                                                            borderRadius:
                                                                BorderRadius.circular(
                                                                    4)),
                                                        child: Center(
                                                            child: Text(
                                                                "${DateFormat('dd/MM/yyyy').format(_startdate)}",
                                                                style: TextStyle(
                                                                    fontFamily:
                                                                        'Montserrat_400',
                                                                    color: AppColors
                                                                        .black,
                                                                    fontSize:
                                                                        12.0)))))),
                                          ],
                                        ),

                                      if (_calendar)
                                        SizedBox(
                                          height: 8.0,
                                        ),

                                      if (_calendar)
                                        Row(
                                          // mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                                          children: [
                                            Expanded(
                                                child: Container(
                                                    child: Center(
                                                        child: Text("End Date",
                                                            style: TextStyle(
                                                                fontFamily:
                                                                    'Montserrat_400',
                                                                color: AppColors
                                                                    .black,
                                                                fontSize:
                                                                    12.0))))),
                                            Expanded(
                                                child: InkWell(
                                                    onTap: () async {
                                                      DateTime? dateSelected =
                                                          await showDatePicker(
                                                        context: context,
                                                        initialDate:
                                                            DateTime.now(),
                                                        firstDate:
                                                            DateTime(2001),
                                                        lastDate:
                                                            DateTime(2050),
                                                      );

                                                      if (dateSelected !=
                                                          null) {
                                                        setState(() {
                                                          _enddate =
                                                              dateSelected.add(
                                                                  const Duration(
                                                                      days: 1));
                                                          _customend = true;
                                                        });
                                                      }
                                                    },
                                                    child: Container(
                                                        padding: EdgeInsets.symmetric(
                                                            vertical: 4),
                                                        decoration: BoxDecoration(
                                                            border: Border.all(
                                                                width: 0.5,
                                                                color: AppColors
                                                                    .black),
                                                            borderRadius:
                                                                BorderRadius.circular(
                                                                    4)),
                                                        child: Center(
                                                            child: Text(
                                                                "${DateFormat('dd/MM/yyyy').format(_enddate)}",
                                                                style: TextStyle(
                                                                    fontFamily:
                                                                        'Montserrat_400',
                                                                    color: AppColors
                                                                        .black,
                                                                    fontSize:
                                                                        12.0)))))),
                                          ],
                                        ),

                                      SizedBox(
                                        height: 32.0,
                                      ),

                                      Container(
                                        // padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                        decoration: BoxDecoration(
                                            // color: Colors.grey[50],
                                            ),
                                        child: Row(
                                          // mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Expanded(
                                              child: InkWell(
                                                onTap: () {
                                                  setState(() {
                                                    _tabs = true;
                                                  });
                                                },
                                                child: Container(
                                                  padding: EdgeInsets.symmetric(
                                                      vertical: 8),
                                                  decoration: _tabs
                                                      ? BoxDecoration(
                                                          border: Border.all(
                                                              width: 0.5,
                                                              color: AppColors
                                                                  .black),
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(4),
                                                          color: AppColors
                                                              .background)
                                                      : const BoxDecoration(),
                                                  child: Center(
                                                      child: Text(
                                                    "Transactions",
                                                    style: _tabs
                                                        ? TextStyle(
                                                            fontFamily:
                                                                'Montserrat_600',
                                                            color: AppColors
                                                                .primary,
                                                            fontSize: 12.0)
                                                        : TextStyle(
                                                            fontFamily:
                                                                'Montserrat_400',
                                                            color:
                                                                AppColors.black,
                                                            fontSize: 12.0),
                                                  )),
                                                ),
                                              ),
                                            ),
                                            Expanded(
                                              child: InkWell(
                                                onTap: () {
                                                  setState(() {
                                                    _tabs = false;
                                                  });
                                                },
                                                child: Container(
                                                  padding: EdgeInsets.symmetric(
                                                      vertical: 8),
                                                  decoration: _tabs
                                                      ? const BoxDecoration()
                                                      : BoxDecoration(
                                                          border: Border.all(
                                                              width: 0.5,
                                                              color: AppColors
                                                                  .black),
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(4),
                                                          color: AppColors
                                                              .background),
                                                  child: Center(
                                                      child: Text(
                                                    "Charts",
                                                    style: _tabs
                                                        ? TextStyle(
                                                            fontFamily:
                                                                'Montserrat_400',
                                                            color:
                                                                AppColors.black,
                                                            fontSize: 12.0)
                                                        : TextStyle(
                                                            fontFamily:
                                                                'Montserrat_600',
                                                            color: AppColors
                                                                .primary,
                                                            fontSize: 12.0),
                                                  )),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),

                                      SizedBox(
                                        height: 16.0,
                                      ),

                                      if (_tabs)
                                        Container(
                                          margin: EdgeInsets.only(top: 24.0),
                                          child: Column(
                                            children: [
                                              Text(
                                                'Balance',
                                                style: TextStyle(
                                                    fontFamily:
                                                        'Montserrat_600',
                                                    color: AppColors.black,
                                                    fontSize: 24.0),
                                              ),
                                              Text(
                                                'Get details of current balance here',
                                                style: TextStyle(
                                                    fontFamily:
                                                        'Montserrat_400',
                                                    color: AppColors.black,
                                                    fontSize: 12.0),
                                              ),
                                              Container(
                                                  margin: EdgeInsets.only(
                                                      top: 24.0, bottom: 32.0),
                                                  height: 64,
                                                  // color: Color(0xFF1D2135),
                                                  child: Center(
                                                      child: Row(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment
                                                            .spaceEvenly,
                                                    children: [
                                                      Text(
                                                        'Expenditure',
                                                        style: TextStyle(
                                                            fontFamily:
                                                                'Montserrat_600',
                                                            color:
                                                                AppColors.black,
                                                            fontSize: 16),
                                                      ),
                                                      Text(
                                                        ':',
                                                        style: TextStyle(
                                                            fontFamily:
                                                                'Montserrat_600',
                                                            color:
                                                                AppColors.black,
                                                            fontSize: 16),
                                                      ),
                                                      Text(
                                                        "₹${expenses['nkbs_amount']}",
                                                        style: TextStyle(
                                                            fontFamily:
                                                                'Montserrat_600',
                                                            color:
                                                                AppColors.black,
                                                            fontSize: 16),
                                                      ),
                                                    ],
                                                  ))),
                                              Container(
                                                child: Text(
                                                  'Transactions',
                                                  style: TextStyle(
                                                      fontFamily:
                                                          'Montserrat_600',
                                                      color: AppColors.black,
                                                      fontSize: 24.0),
                                                ),
                                              ),
                                              Text(
                                                'Get details of past transactions here',
                                                style: TextStyle(
                                                    fontFamily:
                                                        'Montserrat_400',
                                                    color: AppColors.black,
                                                    fontSize: 12.0),
                                              ),
                                              SizedBox(
                                                height: 16,
                                              ),
                                              (transactions.length == 0)
                                                  ? NoTransactionPage(
                                                      isbuttonneeded: false)
                                                  : ListView.separated(
                                                      padding: EdgeInsets.only(
                                                          top: 0),
                                                      shrinkWrap: true,
                                                      physics:
                                                          NeverScrollableScrollPhysics(),
                                                      itemCount:
                                                          transactions.length,
                                                      itemBuilder:
                                                          (context, index) {
                                                        return Column(
                                                          crossAxisAlignment:
                                                              CrossAxisAlignment
                                                                  .start,
                                                          children: [
                                                            if (index == 0 ||
                                                                (DateTime.fromMillisecondsSinceEpoch(transactions[index - 1]['nkbs_fulldate'].seconds * 1000)
                                                                        .day !=
                                                                    DateTime.fromMillisecondsSinceEpoch(transactions[index]['nkbs_fulldate'].seconds * 1000)
                                                                        .day) ||
                                                                (DateTime.fromMillisecondsSinceEpoch(transactions[index - 1]['nkbs_fulldate'].seconds * 1000)
                                                                        .month !=
                                                                    DateTime.fromMillisecondsSinceEpoch(transactions[index]['nkbs_fulldate'].seconds *
                                                                            1000)
                                                                        .month) ||
                                                                (DateTime.fromMillisecondsSinceEpoch(transactions[index - 1]['nkbs_fulldate'].seconds *
                                                                            1000)
                                                                        .year !=
                                                                    DateTime.fromMillisecondsSinceEpoch(
                                                                            transactions[index]['nkbs_fulldate'].seconds * 1000)
                                                                        .year))
                                                              Container(
                                                                child: Text(
                                                                  '${DateTime.fromMillisecondsSinceEpoch(transactions[index]['nkbs_fulldate'].seconds * 1000).day}/${DateTime.fromMillisecondsSinceEpoch(transactions[index]['nkbs_fulldate'].seconds * 1000).month}/${DateTime.fromMillisecondsSinceEpoch(transactions[index]['nkbs_fulldate'].seconds * 1000).year}',
                                                                  style: TextStyle(
                                                                      fontFamily:
                                                                          'Montserrat_400',
                                                                      color: AppColors
                                                                          .black,
                                                                      fontSize:
                                                                          12.0),
                                                                ),
                                                                padding: EdgeInsets
                                                                    .only(
                                                                        bottom:
                                                                            8.0),
                                                              ),
                                                            Slidable(
                                                              startActionPane:
                                                                  ActionPane(
                                                                motion:
                                                                    StretchMotion(),
                                                                children: [
                                                                  (transactions[
                                                                              index]
                                                                          [
                                                                          'nkbs_sync'])
                                                                      ? SlidableAction(
                                                                          onPressed: (context) => tracegrouptransaction(
                                                                              transactions[index]['nkbs_syncdetails']['sptx_syncgroupuid'],
                                                                              transactions[index]['nkbs_syncdetails']['sptx_syncgrouptransaction']),
                                                                          backgroundColor:
                                                                              AppColors.black,
                                                                          label:
                                                                              'Trace',
                                                                          icon:
                                                                              Icons.abc,
                                                                        )
                                                                      : SlidableAction(
                                                                          onPressed:
                                                                              (context) => {
                                                                            Navigator.push(
                                                                              context,
                                                                              MaterialPageRoute(
                                                                                builder: (context) => EditNotebookTrasnsaction(
                                                                                  notebookuid: transactions[index]['nkbs_notebookuid'],
                                                                                  notebookname: transactions[index]['nkbs_notebookname'],
                                                                                  transactiondetails: transactions[index],
                                                                                ),
                                                                                settings: RouteSettings(),
                                                                              ),
                                                                            ),
                                                                          },
                                                                          backgroundColor:
                                                                              AppColors.primary,
                                                                          label:
                                                                              'Edit',
                                                                          icon:
                                                                              Icons.abc,
                                                                        ),
                                                                ],
                                                              ),
                                                              endActionPane:
                                                                  ActionPane(
                                                                motion:
                                                                    BehindMotion(),
                                                                children: [
                                                                  SlidableAction(
                                                                    onPressed: (context) => deletetransaction(
                                                                        transactions[index]
                                                                            [
                                                                            'nkbs_transactionuuid'],
                                                                        transactions[index]
                                                                            [
                                                                            'nkbs_notebookuid']),
                                                                    backgroundColor:
                                                                        AppColors
                                                                            .error,
                                                                    label: (transactions[index]
                                                                            [
                                                                            'nkbs_sync'])
                                                                        ? 'Del'
                                                                        : 'Delete',
                                                                    icon: Icons
                                                                        .delete_outline_rounded,
                                                                  ),
                                                                  if (transactions[
                                                                          index]
                                                                      [
                                                                      'nkbs_sync'])
                                                                    SlidableAction(
                                                                      onPressed:
                                                                          (context) =>
                                                                              {
                                                                        Navigator
                                                                            .push(
                                                                          context,
                                                                          MaterialPageRoute(
                                                                            builder: (context) =>
                                                                                EditNotebookTrasnsaction(
                                                                              notebookuid: transactions[index]['nkbs_notebookuid'],
                                                                              notebookname: transactions[index]['nkbs_notebookname'],
                                                                              transactiondetails: transactions[index],
                                                                            ),
                                                                            settings:
                                                                                RouteSettings(),
                                                                          ),
                                                                        ),
                                                                      },
                                                                      backgroundColor:
                                                                          AppColors
                                                                              .primary,
                                                                      label:
                                                                          'Edit',
                                                                      icon: Icons
                                                                          .abc,
                                                                    ),
                                                                ],
                                                              ),
                                                              child: Container(
                                                                child: FlipCard(
                                                                  fill: Fill
                                                                      .fillBack,
                                                                  // Fill the back side of the card to make in the same size as the front.
                                                                  direction:
                                                                      FlipDirection
                                                                          .HORIZONTAL,
                                                                  // default
                                                                  front:
                                                                      Container(
                                                                    padding: EdgeInsets.symmetric(
                                                                        vertical:
                                                                            8.0,
                                                                        horizontal:
                                                                            16.0),
                                                                    decoration: BoxDecoration(
                                                                        // color: Color(0xFF1D2135),
                                                                        border: Border.all(width: 1.0),
                                                                        borderRadius: BorderRadius.circular(4.0)),
                                                                    height: 72,
                                                                    alignment:
                                                                        Alignment
                                                                            .center,
                                                                    child:
                                                                        Column(
                                                                      children: [
                                                                        Row(
                                                                          mainAxisAlignment:
                                                                              MainAxisAlignment.spaceBetween,
                                                                          children: [
                                                                            Builder(
                                                                              builder: (context) {
                                                                                bool actualIsStar = transactions[index]['nkbs_isstar'];
                                                                                String txnId = transactions[index]['nkbs_transactionuuid'];
                                                                                bool displayIsStar = _optimisticStarState.containsKey(txnId) ? _optimisticStarState[txnId]! : actualIsStar;
                                                                                
                                                                                return InkWell(
                                                                                  child: Icon(
                                                                                    // Icons.delete_rounded,
                                                                                    Icons.star_rounded,
                                                                                    // Icons.delete_outline_outlined,
                                                                                    size: 16,
                                                                                    color: displayIsStar ? AppColors.primary : Colors.grey,
                                                                                  ),
                                                                                  onTap: () async {
                                                                                    setState(() {
                                                                                      _optimisticStarState[txnId] = !displayIsStar;
                                                                                    });
                                                                                    
                                                                                    await togglestar(txnId, transactions[index]['nkbs_notebookuid']).then((ans) async {
                                                                                      if (!ans) {
                                                                                        setState(() {
                                                                                          _optimisticStarState[txnId] = displayIsStar; // revert
                                                                                        });
                                                                                      }
                                                                                    });
                                                                                  },
                                                                                );
                                                                              }
                                                                            ),
                                                                            Container(
                                                                              decoration: BoxDecoration(
                                                                                  // color: Color(0xFF161927),
                                                                                  // border: Border.all(width: 1.0),
                                                                                  borderRadius: BorderRadius.circular(8)),
                                                                              padding: EdgeInsets.symmetric(horizontal: 8),
                                                                              child: Text(
                                                                                // "Category",
                                                                                // "${snapshot.data?.data?['transactions'][index].amount}",
                                                                                '${transactions[index]['nkbs_category']}',
                                                                                style: TextStyle(color: AppColors.black, fontFamily: 'Montserrat_400', fontSize: 12.0),
                                                                              ),
                                                                            ),
                                                                          ],
                                                                        ),
                                                                        SizedBox(
                                                                          height:
                                                                              12.0,
                                                                        ),
                                                                        Row(
                                                                          mainAxisAlignment:
                                                                              MainAxisAlignment.spaceBetween,
                                                                          children: [
                                                                            Text(
                                                                              '${transactions[index]['nkbs_reason']}',
                                                                              style: TextStyle(color: AppColors.black, fontFamily: 'Montserrat_400', fontSize: 16.0),
                                                                            ),
                                                                            Text(
                                                                              '₹${transactions[index]['nkbs_amount']}',
                                                                              style: TextStyle(color: AppColors.black, fontFamily: 'Montserrat_400', fontSize: 16.0),
                                                                            ),
                                                                          ],
                                                                        )
                                                                      ],
                                                                    ),
                                                                  ),
                                                                  back:
                                                                      SingleChildScrollView(
                                                                    child: Container(
                                                                        decoration: BoxDecoration(border: Border.all(width: 1.0)),
                                                                        height: 72,
                                                                        // color: Color(0xFF1D2135),
                                                                        // alignment: Alignment.center,
                                                                        padding: EdgeInsets.symmetric(vertical: 8.0, horizontal: 16.0),
                                                                        child: Text(
                                                                          '${transactions[index]['nkbs_description']}',
                                                                          style: TextStyle(
                                                                              color: AppColors.black,
                                                                              fontFamily: 'Montserrat_400'),
                                                                        )),
                                                                  ),
                                                                ),
                                                              ),
                                                            ),
                                                          ],
                                                        );
                                                      },
                                                      separatorBuilder:
                                                          (context, index) {
                                                        return SizedBox(
                                                          height: 16,
                                                        );
                                                      },
                                                    ),
                                            ],
                                          ),
                                        ),

                                      if (!_tabs)
                                        (transactions.length == 0)
                                            ? NoTransactionPage(
                                                isbuttonneeded: false)
                                            : Column(
                                                children: [
                                                  AppCard(
                                                    margin: EdgeInsets.zero,
                                                    padding:
                                                        EdgeInsets.all(8.0),
                                                    child: SizedBox(
                                                      height: 240,
                                                      child: SfCartesianChart(
                                                        title: ChartTitle(
                                                          text: 'Monthly Spend',
                                                          textStyle: TextStyle(
                                                              color: AppColors
                                                                  .black,
                                                              fontFamily:
                                                                  "Montserrat_500",
                                                              fontSize: 11),
                                                        ),
                                                        primaryXAxis:
                                                            CategoryAxis(
                                                          labelStyle: TextStyle(
                                                              color: AppColors
                                                                  .textMuted,
                                                              fontFamily:
                                                                  "Montserrat_400",
                                                              fontSize: 10),
                                                        ),
                                                        primaryYAxis:
                                                            NumericAxis(
                                                          labelStyle: TextStyle(
                                                              color: AppColors
                                                                  .textMuted,
                                                              fontFamily:
                                                                  "Montserrat_400",
                                                              fontSize: 10),
                                                        ),
                                                        series: <CartesianSeries>[
                                                          ColumnSeries<
                                                              ChartData,
                                                              String>(
                                                            dataSource:
                                                                monthlyChartData,
                                                            xValueMapper:
                                                                (ChartData data,
                                                                        _) =>
                                                                    data.x,
                                                            yValueMapper:
                                                                (ChartData data,
                                                                        _) =>
                                                                    data.y,
                                                            color: AppColors
                                                                .primary,
                                                            borderRadius:
                                                                BorderRadius
                                                                    .circular(
                                                                        4),
                                                            dataLabelSettings:
                                                                const DataLabelSettings(
                                                              isVisible: true,
                                                              textStyle: TextStyle(
                                                                  fontFamily:
                                                                      'Montserrat_400',
                                                                  fontSize: 10),
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                  ),
                                                  SizedBox(height: 16),
                                                  AppCard(
                                                    margin: EdgeInsets.zero,
                                                    padding:
                                                        EdgeInsets.all(8.0),
                                                    child: SfCircularChart(
                                                      legend: Legend(
                                                          isResponsive: true,
                                                          isVisible: true,
                                                          textStyle: TextStyle(
                                                              fontFamily:
                                                                  'Montserrat_400',
                                                              fontSize: 12,
                                                              color: AppColors
                                                                  .black),
                                                          title: LegendTitle(
                                                              text:
                                                                  'Categories',
                                                              textStyle: TextStyle(
                                                                  fontFamily:
                                                                      'Montserrat_600',
                                                                  fontSize: 16,
                                                                  color: AppColors
                                                                      .black)),
                                                        ),
                                                        series: <CircularSeries>[
                                                          // Renders doughnut chart
                                                          DoughnutSeries<
                                                                  ChartData,
                                                                  String>(
                                                              // explode: true,
                                                              // explodeIndex: 0,
                                                              // dataSource: chartData,
                                                              dataSource:
                                                                  newChartData,
                                                              // pointColorMapper: (ChartData data, _) =>
                                                              //     data.color,
                                                              xValueMapper:
                                                                  (ChartData data,
                                                                          _) =>
                                                                      data.x,
                                                              yValueMapper:
                                                                  (ChartData data,
                                                                          _) =>
                                                                      data.y,
                                                              dataLabelSettings:
                                                                  const DataLabelSettings(
                                                                showZeroValue:
                                                                    false,
                                                                textStyle: TextStyle(
                                                                    fontFamily:
                                                                        'Montserrat_400',
                                                                    fontSize:
                                                                        12),
                                                                isVisible: true,
                                                                useSeriesColor:
                                                                    false,
                                                              ))
                                                        ]),
                                                  ),
                                                ],
                                              ),

                                      //  CHILD SCREEN WIDGETS
                                    ])),
                          ),
                          // floatingActionButton: Container(
                          //   child: FloatingActionButton(
                          //       shape: RoundedRectangleBorder(
                          //         borderRadius: BorderRadius.circular(64.0),
                          //       ),
                          //       backgroundColor: Colors.grey[50],
                          //       onPressed: () {
                          //         Navigator.push(
                          //           context,
                          //           MaterialPageRoute(
                          //             builder: (context) => AddTransaction(notebookuid: widget.notebookuid, notebookname: widget.notebookname, notebookcategories: firebasecategories),
                          //           ),
                          //         );
                          //       },
                          //       child: Icon(Icons.notes)),
                        ),
                      ),
                    ));
          }
          return LoadingPage();
        });
  }
}

class ChartData {
  ChartData(this.x, this.y);
  final String x;
  final double y;
}

class CardContent extends StatelessWidget {
  final Color color;
  final String text;
  final double width;

  CardContent({required this.color, required this.text, required this.width});

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: IntrinsicWidth(
        child: Container(
          width: width,
          padding: EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(8),
            boxShadow: [
              BoxShadow(
                color: Colors.black26,
                blurRadius: 8,
                offset: Offset(2, 4),
              ),
            ],
          ),
          child: Text(
            text,
            style: TextStyle(color: Colors.white, fontSize: 16),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}
