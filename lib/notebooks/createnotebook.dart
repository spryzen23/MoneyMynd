import 'package:flutter/material.dart';
import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:moneymynd/constants.dart';

class CreateNotebook extends StatefulWidget {
  const CreateNotebook({super.key});

  @override
  State<CreateNotebook> createState() => _CreateNotebookState();
}

class _CreateNotebookState extends State<CreateNotebook> {
  TextEditingController _nameController = new TextEditingController();
  TextEditingController _categoryController = new TextEditingController();
  TextEditingController _descriptionController = new TextEditingController();

  List<Categories> _list = [
    Categories(name: 'Others', showCross: false),
  ];
  List<String> _categorylist = ['Others'];
  bool _loading = false;

  Future<bool> addnewnotebook(List<String> setcategorylist, String notebookname, String notebookdescription) async {
    if (notebookname.isEmpty || notebookdescription.isEmpty) {
      SnackbarUtils.SimpleSnackBar(context: context, message: "Fill out required empty fields !!", backgroundColor: AppColors.white, textColor: AppColors.error);
      return false;
    }
    if (notebookname.length > 10) {
      SnackbarUtils.SimpleSnackBar(context: context, message: "Max length for notebook name is 10 !!", backgroundColor: AppColors.white, textColor: AppColors.error);
      return false;
    }
    if (notebookdescription.length > 20) {
      SnackbarUtils.SimpleSnackBar(context: context, message: "Max length for notebook description is 20 !!", backgroundColor: AppColors.white, textColor: AppColors.error);
      return false;
    }

    if (mounted) {
      setState(() {
        _loading = true;
      });
    }
    try {
      DocumentReference notebookref = FirebaseFirestore.instance.collection('users').doc(FirebaseAuth.instance.currentUser?.uid.toString()).collection('notebooks').doc();
      DocumentReference userdocref = FirebaseFirestore.instance.collection('users').doc(FirebaseAuth.instance.currentUser?.uid.toString());
      String generateduid = notebookref.id;
      try {
        await RetryPolicy.retry(() async {
          await FirebaseFirestore.instance.runTransaction((firebaseTransaction) async {
            firebaseTransaction.set(notebookref, {
              'nkbs_notebookuid': generateduid,
              'nkbs_notebookname': notebookname,
              'nkbs_notebookdescription': notebookdescription,
              'nkbs_notebooktransactions': [],
              'nkbs_expensecategories': setcategorylist,
              'nkbs_notebookcreatedat': Timestamp.now(),
            });

            firebaseTransaction.update(userdocref, {
              "nkbs_notebooks": FieldValue.arrayUnion([
                {'nkbs_notebookuid': generateduid, 'nkbs_notebookname': notebookname, 'nkbs_notebookdescription': notebookdescription, 'nkbs_expensecategories': _categorylist}
              ]),
              "nkbs_overallcategory": FieldValue.arrayUnion([notebookname]),
            });
          }).then((value) => {
                SnackbarUtils.SimpleSnackBar(context: context, message: "Created notebook successfully !!", backgroundColor: AppColors.primary, textColor: AppColors.black),
              });
        });
        return true;
      } catch (error) {
        SnackbarUtils.SimpleSnackBar(context: context, message: "Creating notebook failed !!", backgroundColor: AppColors.white, textColor: AppColors.error);
        rethrow;
      }
    } catch (e) {
      SnackbarUtils.SimpleSnackBar(context: context, message: "Creating notebook failed !!", backgroundColor: AppColors.white, textColor: AppColors.error);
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
        : GestureDetector(
            onTap: () {
              FocusScopeNode currentFocus = FocusScope.of(context);
              if (!currentFocus.hasPrimaryFocus) {
                currentFocus.unfocus();
              }
            },
            child: Scaffold(
                backgroundColor: AppColors.background,
                body: SingleChildScrollView(
                  child: Container(
                    height: (MediaQuery.of(context).size.height - 128),
                    // color: Colors.white,
                    padding: EdgeInsets.only(left: 16.0, right: 16.0, top: 64.0),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'New',
                          style: TextStyle(
                            fontSize: 20.0,
                            fontFamily: 'Montserrat_600',
                            color: AppColors.black,
                          ),
                        ),
                        Text(
                          'Notebook',
                          style: TextStyle(
                            fontSize: 20.0,
                            fontFamily: 'Montserrat_600',
                            color: AppColors.black,
                          ),
                        ),
                        CustomTextField(
                          controller: _nameController,
                          hintText: 'Notebook Name',
                          labelText: 'Notebook Name* [Max 10 characters]',
                          prefixIcon: Icons.notes,
                          keyboardType: TextInputType.text,
                        ),
                        CustomTextField(
                          controller: _descriptionController,
                          hintText: 'Notebook Description',
                          labelText: 'Notebook Description* [Max 20 characters]',
                          prefixIcon: Icons.description_outlined,
                          keyboardType: TextInputType.text,
                        ),
                        Container(
                          padding: EdgeInsets.only(left: 8.0, right: 8.0, top: 6.0, bottom: 8.0),
                          margin: EdgeInsets.only(top: 24.0),
                          decoration: BoxDecoration(color: Colors.grey[50], borderRadius: BorderRadius.circular(8.0)),
                          child: Row(
                            children: [
                              Icon(
                                Icons.info_outline_rounded,
                                color: AppColors.primary,
                              ),
                              // MaterialGap(size: 16.0),
                              SizedBox(
                                width: 8.0,
                              ),
                              Text(
                                'Choose your categories wisely !!',
                                style: TextStyle(color: AppColors.black, fontFamily: 'Montserrat_500', fontSize: 12.8),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(
                          height: 56,
                          child: Container(
                            margin: EdgeInsets.only(top: 24.0),
                            child: ListView.builder(
                                scrollDirection: Axis.horizontal,
                                itemCount: _list.length,
                                itemBuilder: (BuildContext context, int index) {
                                  return Container(
                                    // width: 56,
                                    height: 20,
                                    margin: EdgeInsets.only(right: 16.0),
                                    padding: EdgeInsets.only(top: 4.0, right: 8.0, bottom: 4.0, left: 8.0),
                                    decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(24.0),
                                        border: Border.all(
                                          color: AppColors.black,
                                        )),
                                    child: Row(
                                      children: [
                                        Text(
                                          '${_list[index].name.toString()}',
                                          style: TextStyle(
                                            color: AppColors.black,
                                            fontFamily: 'Montserrat_400',
                                            fontSize: 12.8,
                                          ),
                                        ),
                                        SizedBox(
                                          width: 4.0,
                                        ),
                                        if (_list[index].showCross)
                                          InkWell(
                                              onTap: () {
                                                List<Categories> newarr = _list;
                                                newarr.removeAt(index);
                                                List<String> xrr = _categorylist;
                                                xrr.removeAt(index);
                                                setState(() {
                                                  _list = newarr;
                                                  _categorylist = xrr;
                                                });
                                              },
                                              child: Icon(
                                                Icons.whatshot_rounded,
                                                color: AppColors.primary,
                                                size: 16.0,
                                              ))
                                      ],
                                    ),
                                  );
                                }),
                          ),
                        ),
                        Container(
                          margin: EdgeInsets.only(top: 24.0),
                          child: Row(
                            children: [
                              Expanded(
                                child: Container(
                                  // color: Colors.white,
                                  child: TextField(
                                    controller: _categoryController,
                                    cursorColor: AppColors.black,
                                    decoration: InputDecoration(
                                      hintText: 'Add Category',
                                      hintStyle: const TextStyle(color: Colors.grey, fontFamily: 'Montserrat_400', fontSize: 12.8),
                                      labelText: 'Add Category',
                                      labelStyle: const TextStyle(color: AppColors.black, fontFamily: 'Montserrat_400', fontSize: 12.8),
                                      floatingLabelBehavior: FloatingLabelBehavior.always,
                                      border: OutlineInputBorder(
                                        borderSide: BorderSide(color: AppColors.black),
                                        borderRadius: BorderRadius.all(Radius.circular(8.0)),
                                      ),
                                      enabledBorder: OutlineInputBorder(
                                        borderSide: BorderSide(color: AppColors.black),
                                        borderRadius: BorderRadius.all(Radius.circular(8.0)),
                                      ),
                                      focusedBorder: OutlineInputBorder(
                                        borderSide: BorderSide(color: AppColors.black),
                                        borderRadius: BorderRadius.all(Radius.circular(8.0)),
                                      ),
                                      contentPadding: const EdgeInsets.symmetric(
                                        vertical: 16.0,
                                        horizontal: 8.0,
                                      ),
                                    ),
                                    textAlign: TextAlign.center,
                                    keyboardType: TextInputType.text,
                                    textCapitalization: TextCapitalization.sentences,
                                    // keyboardAppearance: ,
                                    style: TextStyle(color: AppColors.black, fontSize: 12.8, fontFamily: 'Montserrat_400'),
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: 16.0,
                              ),
                              Expanded(
                                child: Container(
                                  child: InkWell(
                                    onTap: () {
                                      if (_categoryController.text.trim() == "") {
                                        SnackbarUtils.SimpleSnackBar(context: context, message: "Fill out required empty fields !!", backgroundColor: AppColors.white, textColor: AppColors.error);
                                        return;
                                      }

                                      if (_categorylist.contains(_categoryController.text.trim())) {
                                        SnackbarUtils.SimpleSnackBar(context: context, message: "Duplicate category found !!", backgroundColor: AppColors.white, textColor: AppColors.error);
                                        return;
                                      }

                                      List<Categories> newarr = _list;
                                      List<String> xrr = _categorylist;
                                      newarr.insert(0, Categories(name: _categoryController.text.trim().toString(), showCross: true));
                                      xrr.insert(0, _categoryController.text.trim().toString());
                                      setState(() {
                                        _list = newarr;
                                        _categorylist = xrr;
                                      });

                                      SnackbarUtils.SimpleSnackBar(context: context, message: "Category added successfully !!", backgroundColor: AppColors.black, textColor: AppColors.white);
                                      _categoryController.clear();
                                    },
                                    child: Container(
                                      height: 52,
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(8.0),
                                        color: AppColors.black,
                                      ),
                                      child: Center(
                                        child: Text(
                                          'Add',
                                          style: TextStyle(fontSize: 16.0, fontFamily: 'Montserrat_600', color: Colors.white),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          margin: EdgeInsets.only(top: 24.0),
                          child: InkWell(
                            onTap: () async {
                              await addnewnotebook(_categorylist, _nameController.text.trim().toString(), _descriptionController.text.trim().toString()).then((ans) async {
                                if (ans) {
                                  SnackbarUtils.AwesomeSnackBar(context: context, title: "Success !!", message: "Notebook created successfully !!", contentType: ContentType.success);
                                  _categoryController.clear();
                                  _nameController.clear();
                                  _descriptionController.clear();
                                  Navigator.pop(context);
                                } else {
                                  SnackbarUtils.AwesomeSnackBar(context: context, title: "Snap !!", message: "Notebook creation failed !!", contentType: ContentType.failure);
                                }
                              });
                            },
                            child: Container(
                              height: 64,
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
                )),
          );
  }
}

class Categories {
  final String name;
  final bool showCross;
  Categories({required this.name, required this.showCross});
}

