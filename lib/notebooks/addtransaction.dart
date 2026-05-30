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
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            decoration: BoxDecoration(
                              color: Colors.grey.shade50,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.grey.shade300),
                            ),
                            padding: EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
                            child: Row(
                              children: [
                                // Avatar block
                                Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    color: _category.isEmpty ? Colors.grey.shade200 : AppColors.primary.withOpacity(0.15),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Center(
                                    child: Text(
                                      _category.isEmpty ? '?' : _category[0].toUpperCase(),
                                      style: TextStyle(fontFamily: 'Montserrat_600', fontSize: 16, color: _category.isEmpty ? Colors.grey.shade600 : AppColors.primary),
                                    ),
                                  ),
                                ),
                                SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        "Category",
                                        style: TextStyle(fontSize: 11, fontFamily: 'Montserrat_500', color: Colors.grey.shade500),
                                      ),
                                      SizedBox(height: 2),
                                      Text(
                                        _category.isEmpty ? 'Select category...' : _category,
                                        style: TextStyle(
                                          fontSize: 15, 
                                          fontFamily: _category.isEmpty ? 'Montserrat_400' : 'Montserrat_600', 
                                          color: _category.isEmpty ? Colors.grey.shade600 : AppColors.black,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Icon(
                                  _showDropdown ? Icons.keyboard_arrow_up_rounded : Icons.unfold_more_rounded,
                                  color: Colors.grey.shade400,
                                  size: 24,
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (_showDropdown)
                          Container(
                            margin: EdgeInsets.only(top: 8.0, bottom: 16.0),
                            padding: EdgeInsets.all(8.0),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12.0),
                              color: Colors.white,
                              border: Border.all(color: Colors.grey.shade200),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.04),
                                  blurRadius: 12,
                                  offset: Offset(0, 4),
                                ),
                              ],
                            ),
                            child: ListView.builder(
                              shrinkWrap: true,
                              physics: NeverScrollableScrollPhysics(),
                              itemCount: widget.notebookcategories.length,
                              itemBuilder: (context, index) {
                                String cat = widget.notebookcategories[index];
                                bool isSelected = _category == cat;
                                return InkWell(
                                  onTap: () {
                                    setState(() {
                                      _category = cat;
                                      _showDropdown = false;
                                    });
                                  },
                                  borderRadius: BorderRadius.circular(8),
                                  child: Container(
                                    padding: EdgeInsets.symmetric(horizontal: 12.0, vertical: 10.0),
                                    decoration: BoxDecoration(
                                      color: isSelected ? Colors.grey.shade50 : Colors.transparent,
                                      borderRadius: BorderRadius.circular(8.0),
                                    ),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 32,
                                          height: 32,
                                          decoration: BoxDecoration(
                                            color: isSelected ? AppColors.primary.withOpacity(0.15) : Colors.grey.shade100,
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: Center(
                                            child: Text(
                                              cat[0].toUpperCase(),
                                              style: TextStyle(fontFamily: 'Montserrat_600', fontSize: 13, color: isSelected ? AppColors.primary : Colors.grey.shade600),
                                            ),
                                          ),
                                        ),
                                        SizedBox(width: 12),
                                        Expanded(
                                          child: Text(
                                            cat,
                                            style: TextStyle(color: isSelected ? AppColors.black : Colors.grey.shade700, fontFamily: isSelected ? 'Montserrat_600' : 'Montserrat_500', fontSize: 14),
                                          ),
                                        ),
                                        if (isSelected)
                                          Icon(
                                            Icons.check_circle_rounded,
                                            color: AppColors.primary,
                                            size: 20,
                                          ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        CustomTextField(
                          controller: _amountController,
                          hintText: 'Amount',
                          labelText: 'Amount* [Enter reasonable amount]',
                          prefixIcon: Icons.account_balance_wallet_outlined,
                          keyboardType: TextInputType.number,
                        ),
                        CustomTextField(
                          controller: _reasonController,
                          hintText: 'Dinner with Jack',
                          labelText: 'Reason* [Max 20 characters]',
                          prefixIcon: Icons.label_outline_rounded,
                          keyboardType: TextInputType.text,
                        ),
                        CustomTextField(
                          controller: _descriptionController,
                          hintText: 'Description',
                          labelText: 'Description',
                          prefixIcon: Icons.notes_rounded,
                          keyboardType: TextInputType.text,
                        ),
                        SizedBox(height: 16),
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: 16.0),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('Recurring Expense?', style: TextStyle(fontFamily: 'Montserrat_500', color: Colors.grey.shade600, fontSize: 13)),
                              Transform.scale(
                                scale: 0.8,
                                child: Switch(
                                  value: _isRecurring,
                                  activeColor: AppColors.primary,
                                  onChanged: (value) {
                                    setState(() {
                                      _isRecurring = value;
                                    });
                                  },
                                ),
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
                              border: Border.all(color: Colors.grey.shade300),
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String>(
                                isExpanded: true,
                                value: _recurringInterval,
                                icon: Icon(Icons.keyboard_arrow_down_rounded, color: Colors.grey.shade500),
                                items: _intervals.map((String value) {
                                  return DropdownMenuItem<String>(
                                    value: value,
                                    child: Text(value.toUpperCase(), style: TextStyle(fontFamily: 'Montserrat_500', fontSize: 13, color: AppColors.black)),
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

