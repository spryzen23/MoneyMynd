import 'dart:async';
import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_keyboard_visibility/flutter_keyboard_visibility.dart';
import 'package:moneymynd/constants.dart';
import 'package:moneymynd/groups/qr_scanner_screen.dart';
import 'package:moneymynd/groups/group.dart';
import 'package:uuid/uuid.dart';
import 'package:emoji_picker_flutter/emoji_picker_flutter.dart';
import 'package:flutter/foundation.dart' as foundation;

class CreateOrJoinGroup extends StatefulWidget {
  const CreateOrJoinGroup({super.key});

  @override
  State<CreateOrJoinGroup> createState() => _CreateOrJoinGroupState();
}

class _CreateOrJoinGroupState extends State<CreateOrJoinGroup> {
  TextEditingController _nameController = new TextEditingController();
  TextEditingController _codeController = new TextEditingController();

  TextEditingController _categoryController = new TextEditingController();
  TextEditingController _emojiController = new TextEditingController();

  late EmojiTextEditingController _controller;

  late StreamSubscription<bool> keyboardSubscription;
  late final TextStyle _textStyle;
  final bool isApple = [TargetPlatform.iOS, TargetPlatform.macOS].contains(foundation.defaultTargetPlatform);
  // bool _emojiShowing = false;

  bool toggle = true;

  List<Categories> _list = [
    Categories(name: 'Others', emoji: '🎃', showCross: false),
  ];
  List<String> categoryList = ['Others'];
  List<String> emojiList = ['🎃'];

  bool isEmojiVisible = false;
  bool isKeyboardVisible = false;
  FocusNode _textFieldFocus = FocusNode(); // Add a FocusNode

  bool _loading = false;

  @override
  void initState() {
    final fontSize = 24 * (isApple ? 1.2 : 1.0);
    // 1. Define Custom Font & Text Style
    _textStyle = DefaultEmojiTextStyle.copyWith(
      // fontFamily: GoogleFonts.notoEmoji().fontFamily,
      fontSize: fontSize,
    );

    // 2. Use EmojiTextEditingController
    _controller = EmojiTextEditingController(emojiTextStyle: _textStyle);

    var keyboardVisibilityController = KeyboardVisibilityController();
    // Query
    print('Keyboard visibility direct query: ${keyboardVisibilityController.isVisible}');

    // Subscribe
    keyboardSubscription = keyboardVisibilityController.onChange.listen((bool isKeyboardVisible) {
      setState(() {
        this.isKeyboardVisible = isKeyboardVisible;
      });

      if (isKeyboardVisible && isEmojiVisible) {
        setState(() {
          isEmojiVisible = false;
        });
      }
    });
    super.initState();
  }

  void dispose() {
    keyboardSubscription.cancel();
    super.dispose();
  }

  Future<Map<String, String>?> creategroup(String grpname) async {
    if (_nameController.text.trim().isEmpty) {
      SnackbarUtils.SimpleSnackBar(context: context, message: "Fill up the required fields !!", backgroundColor: AppColors.white, textColor: AppColors.error);
      return null;
    }
    if (_nameController.text.trim().length > 10) {
      SnackbarUtils.SimpleSnackBar(context: context, message: "Max length for Group name is 10 !!", backgroundColor: AppColors.white, textColor: AppColors.error);
      return null;
    }

    try {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
      var result = await RetryPolicy.retry(() async {
        return await FirebaseFirestore.instance.runTransaction((firebaseTransaction) async {
          String groupuid = FirebaseFirestore.instance.collection('groups').doc().id;

          var uuid = Uuid();
          String groupcode = uuid.v4(); // Generates a v4 (random) UUID
          String groupCode = groupcode.substring(0, 8); // Take the first 8 characters

          DocumentSnapshot userDoc = await firebaseTransaction.get(FirebaseFirestore.instance.collection('users').doc(FirebaseAuth.instance.currentUser?.uid.toString()));

          if (!userDoc.exists) {
            SnackbarUtils.SimpleSnackBar(context: context, message: "Required doc not found !!", backgroundColor: AppColors.white, textColor: AppColors.error);
            throw Exception("Required doc not found");
          }

          if (userDoc['auth_displayname'] == null) {
            SnackbarUtils.SimpleSnackBar(context: context, message: "Required values not found !!", backgroundColor: AppColors.white, textColor: AppColors.error);
            throw Exception("Required values not found");
          }

          String currentUserUsername = userDoc['auth_displayname'];

          List<dynamic> categoriesCreated = [];
          for (int i = 0; i < _list.length; i++) {
            var obj = {
              "name": _list[i].name,
              "icon": _list[i].emoji,
            };
            categoriesCreated.add(obj);
          }

          // Set group document in transaction
          firebaseTransaction.set(FirebaseFirestore.instance.collection('groups').doc(groupuid), {
            'sptx_groupuid': groupuid,
            'sptx_groupcode': groupCode,
            'sptx_groupcreatedat': Timestamp.now(),
            'sptx_groupname': grpname,
            'sptx_groupmembers': [
              {
                "sptx_groupmemberuid": FirebaseAuth.instance.currentUser?.uid.toString(),
                "sptx_groupmemberdisplayname": currentUserUsername,
                "sptx_groupuserlevel": "owner",
              }
            ],
            'sptx_groupcategories': categoriesCreated,
            'sptx_groupsplittransactions': [],
            'sptx_groupactivity': [],
            'sptx_directbalancingtransactions': [],
            'sptx_optimizedbalancingtransactions': [],
          });

          dynamic groupDataForUser = {
            "sptx_groupname": grpname,
            "sptx_groupuid": groupuid,
            "sptx_groupcode": groupCode,
            "sptx_groupdelta": 0.0,
            "sptx_groupuserlevel": "owner",
          };

          // Update user document in transaction
          firebaseTransaction.update(
            FirebaseFirestore.instance.collection('users').doc(FirebaseAuth.instance.currentUser?.uid.toString()),
            {
              "sptx_groups": FieldValue.arrayUnion([groupDataForUser])
            },
          );
          return groupuid;
        }).then((value) {
              SnackbarUtils.SimpleSnackBar(context: context, message: "Created Group successfully !!", backgroundColor: AppColors.primary, textColor: AppColors.black);
              return value;
            });
      });
      
      return {"uid": result.toString(), "name": grpname};
    } catch (e) {
      SnackbarUtils.SimpleSnackBar(context: context, message: "Failed to create group, Please retry !!", backgroundColor: AppColors.white, textColor: AppColors.error);
      return null;
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  Future<Map<String, String>?> findDocumentByGroupCodeAndUpdate(String groupcode) async {
    if (mounted) {
      setState(() {
        _loading = true;
      });
    }

    try {
      QuerySnapshot querySnapshot = await FirebaseFirestore.instance.collection('groups').where('sptx_groupcode', isEqualTo: groupcode).get();

      if (querySnapshot.docs.isNotEmpty) {
        var groupNameFromFirebase = querySnapshot.docs.first['sptx_groupname'];
        var groupIdFromFirebase = querySnapshot.docs.first.id; // Use .id to get the document ID
        // var groupCodeByUser = groupcode;
        await RetryPolicy.retry(() async {
          await FirebaseFirestore.instance.runTransaction((transaction) async {
            DocumentSnapshot userDoc = await transaction.get(FirebaseFirestore.instance.collection('users').doc(FirebaseAuth.instance.currentUser?.uid));
            String currentUserUsername = userDoc['auth_displayname'];

            // Update the group document within the transaction
            transaction.update(FirebaseFirestore.instance.collection('groups').doc(groupIdFromFirebase), {
              'sptx_groupmembers': FieldValue.arrayUnion([
                {
                  "sptx_groupmemberuid": FirebaseAuth.instance.currentUser?.uid.toString(),
                  "sptx_groupmemberdisplayname": currentUserUsername,
                  "sptx_groupuserlevel": "user",
                }
              ]),
            });

            dynamic obj = {
              "sptx_groupname": groupNameFromFirebase,
              "sptx_groupuid": groupIdFromFirebase,
              "sptx_groupcode": groupcode,
              "sptx_groupdelta": 0.0,
              "sptx_groupuserlevel": "user",
            };

            // Update the user document within the transaction
            transaction.update(FirebaseFirestore.instance.collection('users').doc(FirebaseAuth.instance.currentUser?.uid), {
              "sptx_groups": FieldValue.arrayUnion([obj])
            });
          }).then((value) => {
                SnackbarUtils.SimpleSnackBar(context: context, message: "Joined Group successfully !!", backgroundColor: AppColors.primary, textColor: AppColors.black),
                //Navigator.pop(context),
              });
        });

        return {"uid": groupIdFromFirebase.toString(), "name": groupNameFromFirebase.toString()};
      } else {
        SnackbarUtils.SimpleSnackBar(context: context, message: "Required doc could not be found", backgroundColor: AppColors.white, textColor: AppColors.error);
        throw Exception("Required doc could not be found");
      }
    } catch (error) {
      SnackbarUtils.SimpleSnackBar(context: context, message: "Could not join the group, Please retry !!", backgroundColor: AppColors.white, textColor: AppColors.error);
      return null;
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
    return
        //  SET STATES
        PopScope(
      canPop: false,
      onPopInvoked: (bool didPop) async {
        if (didPop) {
          return;
        }
        if (context.mounted && !isEmojiVisible) {
          Navigator.pop(context);
        } else {
          setState(() {
            isEmojiVisible = false;
          });
        }
      },
      child: GestureDetector(
        onTap: () {
          FocusScopeNode currentFocus = FocusScope.of(context);
          if (!currentFocus.hasPrimaryFocus) {
            currentFocus.unfocus();
          }
          if (isEmojiVisible) {
            setState(() {
              isEmojiVisible = false;
            });
          }
        },
        child: Scaffold(
          backgroundColor: AppColors.background,
          body: _loading
              ? LoadingPage()
              : LayoutBuilder(builder: (layoutContext, constraints) {
                  return SingleChildScrollView(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: constraints.maxHeight,
                      ),
                      child: IntrinsicHeight(
                        child: Container(
                          // height: (MediaQuery.of(context).size.height - 32),
                          // color: Colors.white,
                          // height: MediaQuery.of(context).size.height,
                          padding: EdgeInsets.only(left: 16.0, right: 16.0, top: 16.0),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                      child: InkWell(
                                    onTap: () {
                                      if (mounted) {
                                        setState(() {
                                          toggle = true;
                                        });
                                      }
                                    },
                                    child: Container(
                                        padding: EdgeInsets.only(top: 16.0, bottom: 16.0),
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(8),
                                          color: toggle ? AppColors.black : Colors.transparent,
                                        ),
                                        child: Center(
                                          child: Text(
                                            'Create Group',
                                            style: TextStyle(color: toggle ? Colors.white : AppColors.black, fontFamily: 'Montserrat_500', fontSize: 16.0),
                                          ),
                                        )),
                                  )),
                                  Expanded(
                                      child: InkWell(
                                    onTap: () {
                                      if (mounted) {
                                        setState(() {
                                          //_login = false;
                                          toggle = false;
                                        });
                                      }
                                      FocusScopeNode currentFocus = FocusScope.of(context);
                                      if (!currentFocus.hasPrimaryFocus) {
                                        currentFocus.unfocus();
                                      }
                                    },
                                    child: Container(
                                        padding: EdgeInsets.only(top: 16.0, bottom: 16.0),
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(8),
                                          color: toggle ? Colors.transparent : AppColors.black,
                                          // color: Color(0xFF576EE0),
                                        ),
                                        child: Center(
                                          child: Text(
                                            'Join Group',
                                            style: TextStyle(color: toggle ? AppColors.black : Colors.white, fontFamily: 'Montserrat_500', fontSize: 16.0),
                                          ),
                                        )),
                                  )),
                                ],
                              ),
                              if (toggle)
                                CustomTextField(
                                  controller: _nameController,
                                  hintText: 'Seattle',
                                  labelText: 'Group Name* [Max 10 characters]',
                                  prefixIcon: Icons.notes,
                                  keyboardType: TextInputType.text,
                                ),
                              if (toggle) SizedBox(height: 16),
                              if (toggle)
                                Container(
                                  padding: EdgeInsets.only(left: 8.0, right: 8.0, top: 6.0, bottom: 8.0),
                                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8.0)),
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
                                        style: TextStyle(color: AppColors.black, fontFamily: 'Montserrat_400'),
                                      ),
                                    ],
                                  ),
                                ),
                              if (toggle)
                                SizedBox(
                                  height: 48,
                                  child: Container(
                                    margin: EdgeInsets.only(top: 16.0),
                                    child: ListView.builder(
                                        scrollDirection: Axis.horizontal,
                                        itemCount: _list.length,
                                        itemBuilder: (BuildContext context, int index) {
                                          return Container(
                                            // width: 56,
                                            // height: 8,
                                            margin: EdgeInsets.only(right: 16.0),
                                            padding: EdgeInsets.symmetric(horizontal: 8),
                                            decoration: BoxDecoration(
                                                borderRadius: BorderRadius.circular(24.0),
                                                border: Border.all(
                                                  color: AppColors.black,
                                                )),
                                            child: Row(
                                              children: [
                                                Row(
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
                                                      width: 4,
                                                    ),
                                                    Text(
                                                      '${_list[index].emoji}',
                                                      style: TextStyle(
                                                        color: AppColors.black,
                                                        fontFamily: 'Montserrat_400',
                                                        fontSize: 16,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                if (_list[index].showCross)
                                                  SizedBox(
                                                    width: 10.8,
                                                  ),
                                                if (_list[index].showCross)
                                                  InkWell(
                                                      onTap: () {
                                                        List<Categories> newarr = _list;
                                                        newarr.removeAt(index);
                                                        List<String> xrr = categoryList;
                                                        xrr.removeAt(index);
                                                        if (mounted) {
                                                          setState(() {
                                                            _list = newarr;
                                                            categoryList = xrr;
                                                          });
                                                        }
                                                      },
                                                      child: Icon(
                                                        Icons.delete_outline_rounded,
                                                        color: AppColors.primary,
                                                        weight: 1,
                                                      ))
                                              ],
                                            ),
                                          );
                                        }),
                                  ),
                                ),
                              if (toggle)
                                SizedBox(
                                  height: 16,
                                ),
                              if (toggle)
                                Row(
                                  children: [
                                    Flexible(
                                      flex: 2,
                                      child: TextField(
                                        controller: _categoryController,
                                        cursorColor: AppColors.black,
                                        decoration: InputDecoration(
                                          hintText: 'Groceries',
                                          hintStyle: TextStyle(color: Colors.grey, fontFamily: 'Montserrat_400', fontSize: 12.8),
                                          labelText: 'Category Name',
                                          labelStyle: TextStyle(color: AppColors.black, fontFamily: 'Montserrat_400', fontSize: 12.8),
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
                                          prefixIcon: Icon(
                                            Icons.notes,
                                            color: AppColors.black,
                                          ),
                                        ),
                                        textAlign: TextAlign.left,
                                        keyboardType: TextInputType.text,
                                        textCapitalization: TextCapitalization.sentences,
                                        // keyboardAppearance: ,
                                        style: TextStyle(color: AppColors.black, fontSize: 12.8, fontFamily: 'Montserrat_400'),
                                      ),
                                    ),
                                    SizedBox(width: 4),
                                    Flexible(
                                      flex: 1,
                                      child: GestureDetector(
                                        onTap: () {
                                          FocusScope.of(context).unfocus(); // This closes the keyboard
                                        },
                                        child: TextField(
                                          controller: _emojiController,
                                          cursorColor: AppColors.black,
                                          onTap: () {
                                            // Show emoji picker when the TextField is tapped
                                            setState(() {
                                              isEmojiVisible = true;
                                            });
                                          },
                                          focusNode: _textFieldFocus,
                                          decoration: InputDecoration(
                                            hintText: '',
                                            hintStyle: TextStyle(color: Colors.grey, fontFamily: 'Montserrat_400', fontSize: 12.8),
                                            labelText: 'Emoji',
                                            labelStyle: TextStyle(color: AppColors.black, fontFamily: 'Montserrat_400', fontSize: 12.8),
                                            floatingLabelBehavior: FloatingLabelBehavior.always,
                                            border: OutlineInputBorder(
                                              borderSide: BorderSide(color: AppColors.black),
                                              borderRadius: BorderRadius.all(Radius.circular(8.0)),
                                            ),
                                            enabledBorder: OutlineInputBorder(
                                              borderSide: BorderSide(color: AppColors.black),
                                              borderRadius: BorderRadius.all(Radius.circular(8.0)),
                                            ),
                                            contentPadding: const EdgeInsets.symmetric(
                                              vertical: 10.8,
                                              horizontal: 4.0,
                                            ),
                                            focusedBorder: OutlineInputBorder(
                                              borderSide: BorderSide(color: AppColors.black),
                                              borderRadius: BorderRadius.all(Radius.circular(8.0)),
                                            ),
                                            prefixIcon: InkWell(
                                              onTap: () async {
                                                await SystemChannels.textInput.invokeMethod('TextInput.hide');
                                                await Future.delayed(Duration(milliseconds: 100));

                                                if (isKeyboardVisible) {
                                                  FocusScope.of(context).unfocus();
                                                }
                                                setState(() {
                                                  isEmojiVisible = !isEmojiVisible;
                                                });

                                                // toggleEmojiKeyboard();

                                                // if (mounted) {
                                                //   setState(() {
                                                //     _showEmoji = ((_showEmoji == false) && (_emojiController.text.trim().toString().length == 0)) ? true : false;
                                                //   });
                                                // }
                                              },
                                              child: Icon(
                                                Icons.emoji_emotions_outlined,
                                                color: AppColors.black,
                                                // size: 18,
                                              ),
                                            ),
                                          ),
                                          textAlign: TextAlign.left,
                                          keyboardType: TextInputType.none,
                                          textCapitalization: TextCapitalization.sentences,
                                          // keyboardAppearance: ,
                                          style: TextStyle(color: AppColors.black, fontSize: 19.6, fontFamily: 'Montserrat_400'),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              if (isEmojiVisible)
                                SizedBox(
                                  height: 8,
                                ),
                              // if (isEmojiVisible)
                              //   SizedBox(
                              //     height: 320,
                              //     child: EmojiPicker(
                              //       onEmojiSelected: (Category? category, Emoji emoji) {
                              //         String emojiToAdd = emoji.emoji;

                              //         // Clear the existing text before adding the new emoji
                              //         _emojiController.text = emojiToAdd;

                              //         // Ensure the cursor is placed at the end of the text
                              //         _emojiController.selection = TextSelection.fromPosition(
                              //           TextPosition(offset: _emojiController.text.length),
                              //         );
                              //       },
                              //       textEditingController: _emojiController,
                              //       config: Config(
                              //         emojiViewConfig: EmojiViewConfig(
                              //           columns: 8,
                              //           emojiSizeMax: 32,
                              //         ),
                              //       ),
                              //     ),
                              //   ),
                              if (isEmojiVisible)
                                SizedBox(
                                  height: 320,
                                  child: EmojiPicker(
                                    onEmojiSelected: (Category? category, Emoji emoji) {
                                      String emojiToAdd = emoji.emoji;

                                      // Clear the existing text before adding the new emoji
                                      _emojiController.text = emojiToAdd;

                                      // Ensure the cursor is placed at the end of the text
                                      _emojiController.selection = TextSelection.fromPosition(
                                        TextPosition(offset: _emojiController.text.length),
                                      );
                                      setState(() {
                                        isEmojiVisible = false;
                                      });
                                    },
                                    textEditingController: _emojiController, // pass here the same [TextEditingController] that is connected to your input field, usually a [TextFormField]
                                    config: Config(
                                      categoryViewConfig: CategoryViewConfig(initCategory: Category.SMILEYS),
                                      height: 256,
                                      checkPlatformCompatibility: true,
                                      bottomActionBarConfig: BottomActionBarConfig(backgroundColor: AppColors.primary, buttonColor: AppColors.primary),
                                      emojiViewConfig: EmojiViewConfig(
                                        backgroundColor: AppColors.background,
                                        columns: 5,
                                        // Issue: https://github.com/flutter/flutter/issues/28894
                                        emojiSizeMax: 28 * (foundation.defaultTargetPlatform == TargetPlatform.iOS ? 1.20 : 0.96),
                                      ),
                                    ),
                                  ),
                                ),
                              if (toggle)
                                SizedBox(
                                  height: 16,
                                ),
                              if (toggle)
                                Container(
                                  // color: Theme.of(context).colorScheme.onPrimaryContainer,
                                  child: InkWell(
                                    onTap: () {
                                      if (_categoryController.text.trim() == "" || _emojiController.text.trim() == "") {
                                        SnackbarUtils.SimpleSnackBar(context: context, message: "Fill out empty fields !!", backgroundColor: AppColors.white, textColor: AppColors.error);
                                        return;
                                      }

                                      if (categoryList.contains(_categoryController.text.toString()) || emojiList.contains(_emojiController.text.toString())) {
                                        SnackbarUtils.SimpleSnackBar(context: context, message: "Duplicate category name or category emoji found !!", backgroundColor: AppColors.white, textColor: AppColors.error);
                                        return;
                                      }

                                      List<Categories> newarr = _list;
                                      List<String> xrr = categoryList;
                                      List<String> xii = emojiList;
                                      newarr.insert(0, Categories(name: _categoryController.text.trim().toString(), emoji: _emojiController.text.trim().toString(), showCross: true));
                                      xrr.insert(0, _categoryController.text.trim().toString());
                                      xii.insert(0, _emojiController.text.trim().toString());

                                      if (mounted) {
                                        setState(() {
                                          _list = newarr;
                                          categoryList = xrr;
                                          emojiList = xii;
                                          isEmojiVisible = false;
                                        });
                                      }

                                      _categoryController.clear();
                                      _emojiController.clear();
                                    },
                                    child: Container(
                                      padding: EdgeInsets.only(top: 16.0, bottom: 16.0),
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(8.0),
                                        color: AppColors.black,
                                      ),
                                      child: Center(
                                        child: Text(
                                          'Add Category',
                                          style: TextStyle(fontSize: 16.0, fontFamily: 'Montserrat_600', color: Colors.white),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              if (!toggle)
                                CustomTextField(
                                  controller: _codeController,
                                  hintText: 'DKFOIR13',
                                  labelText: 'Enter GroupCode',
                                  prefixIcon: Icons.notes,
                                  keyboardType: TextInputType.text,
                                ),
                              if (!toggle)
                                Container(
                                  margin: EdgeInsets.only(top: 12.0),
                                  child: InkWell(
                                    onTap: () async {
                                      final scannedCode = await Navigator.push<String>(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => const QrScannerScreen(),
                                        ),
                                      );
                                      if (scannedCode != null && scannedCode.isNotEmpty) {
                                        _codeController.text = scannedCode;
                                        // Auto-join immediately after successful scan
                                        await findDocumentByGroupCodeAndUpdate(scannedCode).then((ans) async {
                                          if (!context.mounted) return;
                                          if (ans != null) {
                                            _nameController.clear();
                                            _codeController.clear();
                                            Navigator.push(this.context, MaterialPageRoute(builder: (context) => Group(groupuid: ans['uid']!, groupname: ans['name']!)));
                                            SnackbarUtils.AwesomeSnackBar(context: this.context, title: "Success !!", message: "Joined Group successfully !!", contentType: ContentType.success);
                                          } else {
                                            SnackbarUtils.AwesomeSnackBar(context: context, title: "Snap !!", message: "Could not join group !!", contentType: ContentType.failure);
                                          }
                                        });
                                      }
                                    },
                                    child: Container(
                                      padding: EdgeInsets.only(top: 14.0, bottom: 14.0),
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(8.0),
                                        color: AppColors.primary,
                                      ),
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Icon(Icons.qr_code_scanner_rounded, color: Colors.white, size: 18),
                                          SizedBox(width: 8),
                                          Text(
                                            'Scan QR Code',
                                            style: TextStyle(fontSize: 15.0, fontFamily: 'Montserrat_600', color: Colors.white),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              if (toggle)
                                Container(
                                  margin: EdgeInsets.only(top: 8.0),
                                  child: InkWell(
                                    onTap: () async {
                                      await creategroup(_nameController.text.trim().toString()).then((ans) async {
                                        if (!context.mounted) return;
                                        if (ans != null) {
                                          _nameController.clear();
                                          _codeController.clear();
                                          Navigator.push(this.context, MaterialPageRoute(builder: (context) => Group(groupuid: ans['uid']!, groupname: ans['name']!)));
                                          SnackbarUtils.AwesomeSnackBar(context: this.context, title: "Success !!", message: "Created Group successfully !!", contentType: ContentType.success);
                                        } else {
                                          SnackbarUtils.AwesomeSnackBar(context: context, title: "Snap !!", message: "Could not create group !!", contentType: ContentType.failure);
                                        }
                                      });
                                    },
                                    child: Container(
                                      // height: 64,

                                      padding: EdgeInsets.only(top: 16.0, bottom: 16.0),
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
                                ),
                              if (!toggle)
                                Container(
                                  margin: EdgeInsets.only(top: 24.0),
                                  child: InkWell(
                                    onTap: () async {
                                      if (_codeController.text.trim().isEmpty) {
                                        SnackbarUtils.SimpleSnackBar(context: context, message: "Please fill out the group code !!", backgroundColor: AppColors.white, textColor: AppColors.error);
                                        return;
                                      }

                                      await findDocumentByGroupCodeAndUpdate(_codeController.text.trim().toString()).then((ans) async {
                                        if (!context.mounted) return;
                                        if (ans != null) {
                                          _nameController.clear();
                                          _codeController.clear();
                                          Navigator.push(this.context, MaterialPageRoute(builder: (context) => Group(groupuid: ans['uid']!, groupname: ans['name']!)));
                                          SnackbarUtils.AwesomeSnackBar(context: this.context, title: "Success !!", message: "Joined Group successfully !!", contentType: ContentType.success);
                                        } else {
                                          SnackbarUtils.AwesomeSnackBar(context: context, title: "Snap !!", message: "Could not join group !!", contentType: ContentType.failure);
                                        }
                                      });
                                    },
                                    child: Container(
                                      padding: EdgeInsets.only(top: 16.0, bottom: 16.0),
                                      // height: 64,
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(8.0),
                                        color: AppColors.black,
                                      ),
                                      child: const Center(
                                        child: Text(
                                          'Join',
                                          style: TextStyle(fontSize: 16.0, fontFamily: 'Montserrat_600', color: Colors.white),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }),
        ),
      ),
    );
  }
}

class Categories {
  final String name;
  final String emoji;
  final bool showCross;
  Categories({required this.name, required this.emoji, required this.showCross});
}

