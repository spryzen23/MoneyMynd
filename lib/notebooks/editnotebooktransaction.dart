import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:moneymynd/constants.dart';

class EditNotebookTrasnsaction extends StatefulWidget {
  final String notebookuid;
  final String notebookname;
  final dynamic transactiondetails;

  const EditNotebookTrasnsaction({
    required this.notebookuid,
    required this.notebookname,
    required this.transactiondetails,
    Key? key,
  }) : super(key: key);

  // const EditNotebookTrasnsaction({super.key});

  @override
  State<EditNotebookTrasnsaction> createState() => _EditNotebookTrasnsactionState();
}

class _EditNotebookTrasnsactionState extends State<EditNotebookTrasnsaction> {
  String _category = '';
  bool _showDropdown = false;
  bool _loading = false;
  TextEditingController _amountController = new TextEditingController();
  TextEditingController _reasonController = new TextEditingController();
  TextEditingController _descriptionController = new TextEditingController();

  Future<bool> edittransactions(String amount, String reason, String description, String category) async {
    if (amount.isEmpty || reason.isEmpty || category.isEmpty) {
      SnackbarUtils.SimpleSnackBar(context: context, message: "Fill out all the required fields !!", backgroundColor: AppColors.white, textColor: AppColors.error);
      return false;
    }

    // Pattern pattern = r'^\d+(\.\d{1,2})?$';
    RegExp regex = new RegExp(r'^[1-9][0-9]*(\.[0-9]{1,2})?$');

    if (!regex.hasMatch(amount)) {
      SnackbarUtils.SimpleSnackBar(context: context, message: "Invalid amount !!", backgroundColor: AppColors.white, textColor: AppColors.error);
      return false;
    }

    if (reason.length > 20) {
      SnackbarUtils.SimpleSnackBar(context: context, message: "Max length for Reason is 20 !!", backgroundColor: AppColors.white, textColor: AppColors.error);
      return false;
    }
    try {
      if (mounted) {
        setState(() {
          _loading = true;
        });
      }
      var latest = widget.transactiondetails;
      latest['nkbs_amount'] = amount;
      latest['nkbs_category'] = category;
      latest['nkbs_reason'] = reason;
      latest['nkbs_description'] = description;
      // Mark as manually edited so re-sync can detect a conflict
      if (latest['nkbs_sync'] == true) {
        latest['nkbs_manually_edited'] = true;
      }

      try {
        FirebaseFirestore.instance.runTransaction((firebaseTransaction) async {
          DocumentSnapshot userdoc = await firebaseTransaction.get(FirebaseFirestore.instance.collection('users').doc(FirebaseAuth.instance.currentUser?.uid.toString()));
          DocumentSnapshot notebookdoc = await firebaseTransaction.get(FirebaseFirestore.instance.collection('users').doc(FirebaseAuth.instance.currentUser?.uid.toString()).collection('notebooks').doc('${widget.notebookuid}'));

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
            SnackbarUtils.SimpleSnackBar(context: context, message: "Required data did not load !!", backgroundColor: AppColors.white, textColor: AppColors.error);
            throw Exception("Required data did not load");
          }

          List<dynamic> notebooktransactions = notebookdata['nkbs_notebooktransactions'];
          List<dynamic> usertransactions = userdata['nkbs_transactions'];

          List<dynamic> newNotebookTransactions = notebooktransactions.map((element) => element['nkbs_transactionuuid'] == latest['nkbs_transactionuuid'] ? latest : element).toList();
          List<dynamic> newUserTransactions = usertransactions.map((element) => element['nkbs_transactionuuid'] == latest['nkbs_transactionuuid'] ? latest : element).toList();

          firebaseTransaction.update(FirebaseFirestore.instance.collection('users').doc(FirebaseAuth.instance.currentUser?.uid.toString()).collection('notebooks').doc('${widget.notebookuid}'), {"nkbs_notebooktransactions": newNotebookTransactions});
          firebaseTransaction.update(FirebaseFirestore.instance.collection('users').doc(FirebaseAuth.instance.currentUser?.uid.toString()), {"nkbs_transactions": newUserTransactions});
        }).then((value) => {
              SnackbarUtils.SimpleSnackBar(context: context, message: "Transaction edited successfully !!", backgroundColor: AppColors.primary, textColor: AppColors.black),
            });

        return true;
      } catch (error) {
        SnackbarUtils.SimpleSnackBar(context: context, message: "Failed to edit transaction !!", backgroundColor: AppColors.white, textColor: AppColors.error);
        rethrow;
      }
    } catch (e) {
      SnackbarUtils.SimpleSnackBar(context: context, message: "Failed to edit transaction !!", backgroundColor: AppColors.white, textColor: AppColors.error);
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
        stream: FirebaseFirestore.instance.collection("users").doc(FirebaseAuth.instance.currentUser?.uid.toString()).collection('notebooks').doc('${widget.notebookuid}').snapshots(),
        builder: (BuildContext context, AsyncSnapshot snapshot) {
          if (snapshot.hasError) {
            return ErrorSnapshotPage();
          }

          if (snapshot.connectionState == ConnectionState.waiting) {
            return ConnectingPage();
          }

          if (snapshot.hasData) {
            if (snapshot.data?['nkbs_expensecategories'] == null) {
              return SomethingNullPage();
            }
            List<dynamic> _categories = snapshot.data?['nkbs_expensecategories'];

            return (_loading)
                ? LoadingPage()
                : Scaffold(
                    backgroundColor: AppColors.background,
                    extendBody: true,
                    body: SafeArea(
                      top: true,
                      child: Center(
                        child: SingleChildScrollView(
                          child: Container(
                            // height: MediaQuery.of(context).size.height,
                            padding: EdgeInsets.only(left: 12.0, right: 12.0),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  child: Center(
                                    child: Text(
                                      "Edit Transactions" /*'$name'*/,
                                      style: TextStyle(fontFamily: 'Montserrat_600', fontSize: 20, color: Colors.black87),
                                    ),
                                  ),
                                ),
                                Container(
                                  child: Center(
                                    child: Text(
                                      "This transaction will be edited in the ${widget.notebookname} notebook." /*'$description'*/,
                                      style: TextStyle(fontFamily: 'Montserrat_600', fontSize: 8, color: AppColors.black),
                                    ),
                                  ),
                                ),
                                SizedBox(
                                  height: 36,
                                ),
                                Text(
                                  'Previous details',
                                  style: TextStyle(fontFamily: 'Montserrat_500', fontSize: 12.8, color: AppColors.black),
                                ),
                                SizedBox(
                                  height: 4,
                                ),
                                Table(
                                  columnWidths: const {
                                    0: IntrinsicColumnWidth(), // Adjust column width for the first column
                                    1: FlexColumnWidth(), // Adjust for the second column
                                  },
                                  border: TableBorder.all(
                                    color: Colors.grey[300]!,
                                    width: 0.5,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  children: [
                                    _buildTableRow("Amount", widget.transactiondetails['nkbs_amount'].toString()),
                                    _buildTableRow("Reason", widget.transactiondetails['nkbs_reason'].toString()),
                                    _buildTableRow("Description", widget.transactiondetails['nkbs_description'].toString()),
                                    _buildTableRow("Category", widget.transactiondetails['nkbs_category'].toString()),
                                  ],
                                ),
                                SizedBox(
                                  height: 16,
                                ),
                                InkWell(
                                  onTap: () {
                                    setState(() {
                                      _showDropdown = !_showDropdown;
                                    });
                                  },
                                  child: Container(
                                    decoration: BoxDecoration(
                                      // color: Colors.greenAccent,
                                      borderRadius: BorderRadius.circular(48),
                                      border: Border.all(color: AppColors.black),
                                    ),
                                    padding: EdgeInsets.symmetric(horizontal: 16.0),
                                    height: 48,
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          (_category == '' ? 'Dropdown Button' : _category),
                                          style: TextStyle(fontSize: 12.8, fontFamily: 'Montserrat_400', color: AppColors.black),
                                        ),
                                        Icon(
                                          (_showDropdown ? Icons.arrow_drop_up : Icons.arrow_drop_down),
                                          color: AppColors.black,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                if (_showDropdown)
                                  Container(
                                    margin: EdgeInsets.symmetric(vertical: 16.0),
                                    padding: EdgeInsets.only(right: 16.0, left: 16.0, bottom: 16.0),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(8.0),
                                      // color: Color(0xFF1D2135),
                                      color: AppColors.secondary,
                                    ),
                                    child: ListView.builder(
                                        shrinkWrap: true,
                                        physics: NeverScrollableScrollPhysics(),
                                        itemCount: _categories.length,
                                        itemBuilder: (context, index) {
                                          return InkWell(
                                            onTap: () {
                                              setState(() {
                                                _category = _categories[index];
                                                _showDropdown = false;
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
                                              margin: EdgeInsets.only(top: 8.0),
                                              child: Text(
                                                '${_categories[index]}',
                                                style: TextStyle(color: AppColors.black, fontFamily: 'Montserrat_400', fontSize: 12.8),
                                              ),
                                            ),
                                          );
                                        }),
                                  ),
                                CustomTextField(
                                  controller: _amountController,
                                  hintText: 'Amount',
                                  labelText: 'Amount* [Enter reasonable amount]',
                                  prefixIcon: Icons.currency_rupee_rounded,
                                  keyboardType: TextInputType.number,
                                ),
                                CustomTextField(
                                  controller: _reasonController,
                                  hintText: 'Dinner with Jack',
                                  labelText: 'Reason* [Max 20 characters]',
                                  prefixIcon: Icons.catching_pokemon,
                                  keyboardType: TextInputType.text,
                                ),
                                CustomTextField(
                                  controller: _descriptionController,
                                  hintText: 'Description',
                                  labelText: 'Description',
                                  prefixIcon: Icons.description_outlined,
                                  keyboardType: TextInputType.text,
                                ),
                                Container(
                                  margin: EdgeInsets.only(top: 24.0),
                                  child: InkWell(
                                    onTap: () async {
                                      await edittransactions(_amountController.text.trim().toString(), _reasonController.text.trim().toString(), _descriptionController.text.trim().toString(), _category).then((ans) async {
                                        if (ans) {
                                          SnackbarUtils.AwesomeSnackBar(context: context, title: "Success !!", message: "Edited transaction successfully !!", contentType: ContentType.success);
                                          _amountController.clear();
                                          _reasonController.clear();
                                          _descriptionController.clear();
                                          _category = '';
                                          Navigator.pop(context);
                                        } else {
                                          SnackbarUtils.AwesomeSnackBar(context: context, title: "Snap !!", message: "Failed to edit transaction !!", contentType: ContentType.failure);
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
                              ],
                            ),
                          ),
                        ),
                      ),
                    ));
          }
          return LoadingPage();
        });
  }
}

TableRow _buildTableRow(String title, String value) {
  return TableRow(
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 4.0, horizontal: 8.0),
        child: Text(
          "$title :",
          style: const TextStyle(
            color: AppColors.black,
            fontFamily: "Montserrat_400",
            fontSize: 12,
          ),
        ),
      ),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 0.2),
        decoration: BoxDecoration(
          color: Colors.grey[300],
          borderRadius: BorderRadius.circular(4),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4.0, horizontal: 8.0),
          child: Text(
            value,
            style: const TextStyle(
              color: AppColors.black,
              fontFamily: "Montserrat_500",
              fontSize: 10.8,
            ),
          ),
        ),
      ),
    ],
  );
}

