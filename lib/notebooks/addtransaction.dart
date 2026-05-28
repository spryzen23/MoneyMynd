import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:moneymynd/constants.dart';
import 'package:uuid/uuid.dart';

class AddTransaction extends StatefulWidget {
  // final List<String> categories;
  final String notebookuid;
  final String notebookname;
  final List<dynamic> notebookcategories;

  const AddTransaction({
    required this.notebookuid,
    required this.notebookname,
    required this.notebookcategories,
    Key? key,
  }) : super(key: key);

  @override
  State<AddTransaction> createState() => _AddTransactionState();
}

class _AddTransactionState extends State<AddTransaction> {
  String _category = '';
  bool _showDropdown = false;
  bool _loading = false;
  TextEditingController _amountController = new TextEditingController();
  TextEditingController _reasonController = new TextEditingController();
  TextEditingController _descriptionController = new TextEditingController();
  bool _isRecurring = false;
  String _recurringInterval = 'monthly';
  final List<String> _intervals = ['daily', 'weekly', 'monthly', 'yearly'];

  Future<bool> addexpensetransactions(String amount, String reason, String description, String category) async {
    if (amount.isEmpty || reason.isEmpty || category.isEmpty) {
      SnackbarUtils.SimpleSnackBar(context: context, message: "Fill out the required fields !!", backgroundColor: AppColors.white, textColor: AppColors.error);
      return false;
    }

    RegExp regex = new RegExp(r'^[1-9][0-9]*(\.[0-9]{1,2})?$');
    if (!regex.hasMatch(amount)) {
      SnackbarUtils.SimpleSnackBar(context: context, message: "Invalid Amount !!", backgroundColor: AppColors.white, textColor: AppColors.error);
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

      var uuid = Uuid();
      String transactionuuid = uuid.v4(); // Generate a random unique ID
      int seconds = Timestamp.now().millisecondsSinceEpoch ~/ 1000;

      var latest = {
        'nkbs_amount': amount,
        'nkbs_category': category,
        'nkbs_superiorcategory': widget.notebookname,
        'nkbs_notebookname': widget.notebookname,
        'nkbs_notebookuid': widget.notebookuid,
        'nkbs_type': "expense",
        'nkbs_description': description,
        'nkbs_reason': reason,
        'nkbs_fulldate': Timestamp.now(),
        'nkbs_sync': false,
        'nkbs_syncdetails': {},
        'nkbs_transactionuuid': "$transactionuuid/${widget.notebookuid}/$seconds",
        'nkbs_isstar': false,
        'nkbs_is_recurring': _isRecurring,
        'nkbs_recurring_interval': _isRecurring ? _recurringInterval : null,
        'nkbs_last_added_date': _isRecurring ? Timestamp.now() : null,
      };
      try {
        await RetryPolicy.retry(() async {
          await FirebaseFirestore.instance.runTransaction((firebaseTransaction) async {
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
              SnackbarUtils.SimpleSnackBar(context: context, message: "Required data failed to load !!", backgroundColor: AppColors.white, textColor: AppColors.error);
              throw Exception("Required data failed to load !!");
            }

            List<dynamic> notebooktransactions = notebookdata['nkbs_notebooktransactions'];
            List<dynamic> usertransactions = userdata['nkbs_transactions'];

            List<dynamic> newNotebookTransactions = [latest, ...notebooktransactions];
            List<dynamic> newUserTransactions = [latest, ...usertransactions];

            firebaseTransaction.update(FirebaseFirestore.instance.collection('users').doc(FirebaseAuth.instance.currentUser?.uid.toString()).collection('notebooks').doc('${widget.notebookuid}'), {"nkbs_notebooktransactions": newNotebookTransactions});
            firebaseTransaction.update(FirebaseFirestore.instance.collection('users').doc(FirebaseAuth.instance.currentUser?.uid.toString()), {"nkbs_transactions": newUserTransactions});
          }).then((value) => {
                SnackbarUtils.SimpleSnackBar(context: context, message: "Added transaction successfully !!", backgroundColor: AppColors.primary, textColor: AppColors.black),
              });
        });

        return true;
      } catch (error) {
        SnackbarUtils.SimpleSnackBar(context: context, message: "Failed to add transaction !!", backgroundColor: AppColors.white, textColor: AppColors.error);
        rethrow;
      }
    } catch (e) {
      SnackbarUtils.SimpleSnackBar(context: context, message: "Failed to add transaction !!", backgroundColor: AppColors.white, textColor: AppColors.error);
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
                      children: [
                        Container(
                          child: Text(
                            "Add Transactions" /*'$name'*/,
                            style: TextStyle(fontFamily: 'Montserrat_600', fontSize: 20, color: Colors.black87),
                          ),
                        ),
                        Container(
                          child: Text(
                            "This transaction will be entered in the ${widget.notebookname} notebook." /*'$description'*/,
                            style: TextStyle(fontFamily: 'Montserrat_600', fontSize: 8, color: Colors.black87),
                          ),
                        ),
                        SizedBox(
                          height: 32,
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
                                itemCount: widget.notebookcategories.length,
                                itemBuilder: (context, index) {
                                  return InkWell(
                                    onTap: () {
                                      setState(() {
                                        _category = widget.notebookcategories[index];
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
                                        '${widget.notebookcategories[index]}',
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
                        SizedBox(height: 16),
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: 16.0),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('Recurring Expense?', style: TextStyle(fontFamily: 'Montserrat_500', color: AppColors.black)),
                              Switch(
                                value: _isRecurring,
                                activeColor: AppColors.primary,
                                onChanged: (value) {
                                  setState(() {
                                    _isRecurring = value;
                                  });
                                },
                              )
                            ],
                          ),
                        ),
                        if (_isRecurring)
                          Container(
                            margin: EdgeInsets.symmetric(vertical: 8.0, horizontal: 16.0),
                            padding: EdgeInsets.symmetric(horizontal: 16.0),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppColors.black),
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String>(
                                isExpanded: true,
                                value: _recurringInterval,
                                items: _intervals.map((String value) {
                                  return DropdownMenuItem<String>(
                                    value: value,
                                    child: Text(value.toUpperCase(), style: TextStyle(fontFamily: 'Montserrat_400', fontSize: 14)),
                                  );
                                }).toList(),
                                onChanged: (newValue) {
                                  setState(() {
                                    _recurringInterval = newValue!;
                                  });
                                },
                              ),
                            ),
                          ),
                        Container(
                          margin: EdgeInsets.only(top: 24.0),
                          child: InkWell(
                            onTap: () async {
                              await addexpensetransactions(_amountController.text.trim().toString(), _reasonController.text.trim().toString(), _descriptionController.text.trim().toString(), _category).then((ans) async {
                                if (ans) {
                                  SnackbarUtils.AwesomeSnackBar(context: context, title: "Success !!", message: "Transaction added successfully !!", contentType: ContentType.success);
                                  _amountController.clear();
                                  _reasonController.clear();
                                  _descriptionController.clear();
                                  _category = '';
                                  Navigator.pop(context);
                                } else {
                                  SnackbarUtils.AwesomeSnackBar(context: context, title: "Snap !!", message: "Transaction adding failed !!", contentType: ContentType.failure);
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
}

