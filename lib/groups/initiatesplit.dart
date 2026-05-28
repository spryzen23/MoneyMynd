import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:moneymynd/groups/groupconstants.dart';
import 'package:flutter/cupertino.dart';
import 'package:moneymynd/constants.dart';
import 'package:moneymynd/groups/specifysplit.dart';

class InitiateSplit extends StatefulWidget {
  final String groupuid;

  InitiateSplit({required this.groupuid});
  // const InitiateSplit({super.key});

  @override
  State<InitiateSplit> createState() => _InitiateSplitState();
}

class _InitiateSplitState extends State<InitiateSplit> {
  TextEditingController _amountController = new TextEditingController();
  TextEditingController _reasonController = new TextEditingController();
  TextEditingController _descriptionController = new TextEditingController();

  List<Category> _categorylist = [];

  // int _categorySelected = 0;

  var selectedCategoryDetails = {};

  // List<dynamic> _categories = [];

  @override
  void initState() {
    super.initState();
    fetchCategories();
  }

  Future<void> fetchCategories() async {
    try {
      await RetryPolicy.retry(() async {
        await FirebaseFirestore.instance.runTransaction((firebaseTransaction) async {
          DocumentSnapshot groupDocSnapshot = await firebaseTransaction.get(FirebaseFirestore.instance.collection('groups').doc(widget.groupuid.toString()));

          final groupdocdata = groupDocSnapshot.data() as Map<String, dynamic>;
          final categoryData = groupdocdata['sptx_groupcategories'] as List<dynamic>?;
          if (categoryData != null) {
            final List<Category> fetchedCategories = categoryData.map((data) {
              if (data is Map<String, dynamic>) {
                final name = data['name'];
                final emoji = data['icon'];
                if (name == null || emoji == null) {
                  throw Exception("Failed to get member data");
                }
                return Category(
                  name: data['name'] as String,
                  emoji: data['icon'] as String,
                );
              } else {
                throw Exception('Invalid member data format');
              }
            }).toList();

            fetchedCategories[0].isSelected = true;

            if (mounted) {
              setState(() {
                _categorylist = fetchedCategories;
                selectedCategoryDetails = {
                  "name": fetchedCategories[0].name,
                  "emoji": fetchedCategories[0].emoji,
                };
              });
            }


          }
        }).then((value) => {
              SnackbarUtils.SimpleSnackBar(context: context, message: "Successfully fetched categories !!", backgroundColor: AppColors.primary, textColor: AppColors.black),
            });
      });
    } catch (e) {
      SnackbarUtils.SimpleSnackBar(context: context, message: "Failed to fetch categories !!", backgroundColor: AppColors.white, textColor: AppColors.error);
    }
  }

  void transferToSpecifySplit(String amount, String reason, String description) {
    if (amount.isEmpty || reason.isEmpty) {
      SnackbarUtils.SimpleSnackBar(context: context, message: "Fill out the required fields !!", backgroundColor: AppColors.white, textColor: AppColors.error);
      return;
    }

    // Pattern pattern = r'^\d+(\.\d{1,2})?$';
    RegExp regex = new RegExp(r'^[1-9][0-9]*(\.[0-9]{1,2})?$');
    if (!regex.hasMatch(amount)) {
      SnackbarUtils.SimpleSnackBar(context: context, message: "Invalid amount !!", backgroundColor: AppColors.white, textColor: AppColors.error);
      return;
    }

    if (reason.length > 20) {
      SnackbarUtils.SimpleSnackBar(context: context, message: "Max length for Reason is 20 !!", backgroundColor: AppColors.white, textColor: AppColors.error);
      return;
    }

    final selectedCategory = _categorylist.where((member) => member.isSelected).toList();
    final selectedCategoryCount = selectedCategory.length;

    if (selectedCategoryCount == 0) {
      SnackbarUtils.SimpleSnackBar(context: context, message: "No category selected !!", backgroundColor: AppColors.white, textColor: AppColors.error);
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => SpecifySplit(
          groupid: widget.groupuid.toString(),
          amount: amount,
          reason: reason,
          category: selectedCategoryDetails,
          description: description,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder(
        stream: FirebaseFirestore.instance.collection("groups").doc('${widget.groupuid}').snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return ErrorSnapshotPage();
          }

          if (snapshot.connectionState == ConnectionState.waiting) {
            return ConnectingPage();
          }

          if (snapshot.hasData) {
            if (snapshot.data?['sptx_groupcategories'] == null) {
              return SomethingNullPage();
            }
            //  INITIALIZATIONS
            // List<dynamic> firebasebooks = snapshot.data?['notebooks'];

            // List<dynamic> allnames = snapshot.data?['sptx_groupmembers'] ?? [];
            // List<dynamic> _categories = snapshot.data?['sptx_groupcategories'] ?? [];
            //  SET STATES

            return GestureDetector(
              onTap: () {
                FocusScopeNode currentFocus = FocusScope.of(context);
                if (!currentFocus.hasPrimaryFocus) {
                  currentFocus.unfocus();
                }
              },
              child: Scaffold(
                  extendBody: true,
                  backgroundColor: Theme.of(context).colorScheme.background,
                  body: SingleChildScrollView(
                    child: Container(
                      height: (MediaQuery.of(context).size.height - 64),
                      // color: Colors.white,
                      padding: EdgeInsets.only(left: 16.0, right: 16.0, top: 64.0),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Initiate',
                            style: TextStyle(
                              fontSize: 20.0,
                              fontFamily: 'Montserrat_600',
                              color: AppColors.black,
                            ),
                          ),
                          Text(
                            'Split',
                            style: TextStyle(
                              fontSize: 20.0,
                              fontFamily: 'Montserrat_600',
                              color: AppColors.black,
                            ),
                          ),
                          SizedBox(
                            height: 10.8,
                          ),
                          CustomTextField(
                            controller: _amountController,
                            hintText: '₹ 0.00',
                            labelText: 'INR ₹* [Enter reasonable amount]',
                            prefixIcon: Icons.description_outlined,
                            keyboardType: TextInputType.number,
                          ),
                          CustomTextField(
                            controller: _reasonController,
                            hintText: 'Volcano Pizza',
                            labelText: 'Reason* [Max 20 characters]',
                            prefixIcon: Icons.abc,
                            keyboardType: TextInputType.text,
                          ),
                          CustomTextField(
                            controller: _descriptionController,
                            hintText: 'Lunch with Alex, 25 Dec 2024.',
                            labelText: 'Description',
                            prefixIcon: Icons.notes,
                            keyboardType: TextInputType.text,
                          ),
                          SizedBox(
                            height: 16.0,
                          ),
                          Text("Select Category", style: TextStyle(color: AppColors.black, fontFamily: 'Montserrat_500')),
                          SizedBox(
                            height: 12.0,
                          ),
                          Container(
                            height: 96,
                            child: ListView.separated(
                              shrinkWrap: true,
                              scrollDirection: Axis.horizontal,
                              physics: AlwaysScrollableScrollPhysics(),
                              itemCount: _categorylist.length,
                              // reverse: true,
                              itemBuilder: (context, index) {
                                return InkWell(
                                  onTap: () {
                                    for (int i = 0; i < _categorylist.length; i++) {
                                      if (mounted) {
                                        setState(() {
                                          _categorylist[i].isSelected = false;
                                        });
                                      }
                                    }
                                    if (mounted) {
                                      setState(() {
                                        _categorylist[index].isSelected = true;
                                        selectedCategoryDetails = {
                                          "name": _categorylist[index].name,
                                          "emoji": _categorylist[index].emoji,
                                        };
                                      });
                                    }
                                  },
                                  child: Container(
                                    child: Column(
                                      children: [
                                        Container(
                                          height: 48,
                                          width: 48,
                                          decoration: BoxDecoration(borderRadius: BorderRadius.all(Radius.circular(36)), border: _categorylist[index].isSelected ? Border.all(color: AppColors.primary, width: 1) : Border.all(color: AppColors.background, width: 1)
                                              // color: Colors.greenAccent,
                                              ),
                                          child: Center(
                                              child: Text(
                                            '${_categorylist[index].emoji}',
                                            style: TextStyle(fontSize: 24),
                                          )),
                                        ),
                                        SizedBox(
                                          height: 8,
                                        ),
                                        Text(
                                          "${_categorylist[index].name}",
                                          style: TextStyle(color: AppColors.black, fontFamily: 'Montserrat_400', fontSize: 12.8),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                              separatorBuilder: (context, index) {
                                return SizedBox(
                                  width: 16, // Adjust the width as needed for your spacing
                                );
                              },
                            ),
                          ),
                          Container(
                            margin: EdgeInsets.only(top: 8.0),
                            child: InkWell(
                              onTap: () {
                                transferToSpecifySplit(_amountController.text.trim(), _reasonController.text.trim(), _descriptionController.text.trim());
                              },
                              child: Container(
                                height: 56,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(8.0),
                                  color: AppColors.black,
                                ),
                                child: Center(
                                  child: Text(
                                    'Specify Split',
                                    style: TextStyle(fontSize: 16.0, fontFamily: 'Montserrat_600', color: Colors.white),
                                  ),
                                ),
                              ),
                            ),
                          )
                        ],
                      ),
                    ),
                  )),
            );
          }

          return LoadingPage();
        });
  }
}

class Categories {
  final String name;
  final bool showCross;
  Categories({required this.name, required this.showCross});
}

