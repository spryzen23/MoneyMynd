import 'package:flutter/cupertino.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:random_avatar/random_avatar.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:moneymynd/xtrascreens/splashscreen.dart';
import 'package:moneymynd/constants.dart';
import 'package:moneymynd/groups/group.dart';
import 'package:moneymynd/groups/groupconstants.dart';

class Account extends StatefulWidget {
  const Account({super.key});

  @override
  State<Account> createState() => _AccountState();
}

class _AccountState extends State<Account> {
  bool edit = false;
  TextEditingController _upiController = new TextEditingController();
  TextEditingController _displaynameController = new TextEditingController();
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
            final docSnapshot = snapshot.data as DocumentSnapshot;
            if (!docSnapshot.exists) {
              return ConnectingPage();
            }

            if ((snapshot.data?['auth_displayname'] == null) || (snapshot.data?['sptx_upiid'] == null) || (snapshot.data?['auth_email'] == null)) {
              return SomethingNullPage();
            }

            String displayname = snapshot.data?['auth_displayname'];
            String upiid = snapshot.data?['sptx_upiid'];
            String email = snapshot.data?['auth_email'];
            List<dynamic> mygroups = snapshot.data?['sptx_groups'] ?? [];

            return Scaffold(
                extendBody: true,
                backgroundColor: AppColors.background,
                body: SingleChildScrollView(
                  child: Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: 16.0,
                        vertical: 32.0,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.start,
                        children: [
                          Center(
                            child: RandomAvatar(
                              FirebaseAuth.instance.currentUser!.uid.toString(),
                              // DateTime.now().toIso8601String(),
                              height: 96,
                              width: 96,
                            ),
                          ),
                          SizedBox(
                            height: 24.0,
                          ),
                          if (!edit) ...[
                            Text(
                              '$displayname',
                              style: TextStyle(fontFamily: 'Montserrat_600', color: AppColors.black, fontSize: 16.0),
                            ),
                            SizedBox(
                              height: 16.0,
                            ),
                            Text(
                              '$email',
                              style: TextStyle(fontFamily: 'Montserrat_400', color: AppColors.black, fontSize: 12),
                            ),
                            SizedBox(
                              height: 8.0,
                            ),
                            if (upiid.isNotEmpty)
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    '$upiid',
                                    style: TextStyle(fontFamily: 'Montserrat_400', color: AppColors.black, fontSize: 12),
                                  ),
                                  SizedBox(width: 16),
                                  InkWell(
                                    onTap: () {
                                      Clipboard.setData(ClipboardData(text: upiid));
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text("Copied to clipboard!"),
                                          duration: Duration(seconds: 2),
                                        ),
                                      );
                                    },
                                    child: Container(
                                      padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(4),
                                        border: Border.all(color: AppColors.primary, width: 0.5),
                                      ),
                                      child: Text(
                                        'Copy',
                                        style: TextStyle(fontFamily: 'Montserrat_400', color: AppColors.black, fontSize: 12),
                                      ),
                                    ),
                                  ),
                                ],
                              )
                            else
                              Text(
                                'Add UPI ID to receive payments',
                                style: TextStyle(fontFamily: 'Montserrat_400', color: Colors.grey.shade500, fontSize: 12),
                              ),
                            
                            Column(
                              children: [
                                SizedBox(height: 32),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text("My Groups", style: TextStyle(fontFamily: 'Montserrat_600', fontSize: 18, color: AppColors.black)),
                                        SizedBox(height: 4),
                                        Text("Shared expenses", style: TextStyle(fontFamily: 'Montserrat_400', fontSize: 12, color: Colors.grey.shade600)),
                                      ],
                                    ),
                                    Text("${mygroups.length} Active", style: TextStyle(fontFamily: 'Montserrat_600', fontSize: 14, color: AppColors.primary)),
                                  ],
                                ),
                                SizedBox(height: 16),
                                mygroups.isEmpty 
                                ? Center(child: Text("No groups yet", style: TextStyle(color: Colors.grey.shade500)))
                                : ListView.separated(
                                    shrinkWrap: true,
                                    physics: NeverScrollableScrollPhysics(),
                                    itemCount: mygroups.length,
                                    itemBuilder: (context, index) {
                                      var group = mygroups[index];
                                      double deltaVal = double.tryParse(group['sptx_groupdelta'].toString()) ?? 0;
                                      return Container(
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius: BorderRadius.circular(12),
                                          boxShadow: [
                                            BoxShadow(
                                              color: Colors.black.withOpacity(0.04),
                                              blurRadius: 10,
                                              offset: Offset(0, 4),
                                            )
                                          ]
                                        ),
                                        child: ListTile(
                                          contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                                          leading: CircleAvatar(
                                            backgroundColor: AppColors.primary.withOpacity(0.1),
                                            child: Icon(Icons.people_outline, color: AppColors.primary),
                                          ),
                                          title: Text(group['sptx_groupname'], style: TextStyle(fontFamily: 'Montserrat_600', fontSize: 16, color: AppColors.black)),
                                          subtitle: Text(
                                            deltaString(group['sptx_groupdelta']), 
                                            style: TextStyle(
                                              fontFamily: 'Montserrat_500', 
                                              fontSize: 12, 
                                              color: deltaVal == 0 ? AppColors.success : AppColors.expense
                                            )
                                          ),
                                          trailing: Icon(Icons.chevron_right, color: Colors.grey.shade400),
                                          onTap: () {
                                            Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                builder: (context) => Group(
                                                  groupuid: group['sptx_groupuid'].toString(),
                                                  groupname: group['sptx_groupname'],
                                                ),
                                                settings: RouteSettings(),
                                              ),
                                            );
                                          }
                                        ),
                                      );
                                    },
                                    separatorBuilder: (context, index) => SizedBox(height: 12),
                                  ),
                                SizedBox(height: 32),
                              ],
                            ),
                          ] else ...[
                            Text(
                              '$email (Registered Email)',
                              style: TextStyle(fontFamily: 'Montserrat_400', color: Colors.grey.shade600, fontSize: 12),
                            ),
                            CustomTextField(
                              controller: _displaynameController,
                              hintText: 'John Doe',
                              labelText: 'Display Name',
                              prefixIcon: Icons.person,
                              keyboardType: TextInputType.text,
                            ),
                            CustomTextField(
                              controller: _upiController,
                              hintText: 'abc@oksbi',
                              labelText: 'UPI ID',
                              prefixIcon: Icons.money,
                              keyboardType: TextInputType.text,
                            ),
                          ],

                          SizedBox(height: 16),
                          if (!edit)
                            InkWell(
                              onTap: () {
                                _upiController.text = upiid;
                                _displaynameController.text = displayname;
                                setState(() {
                                  edit = true;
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
                                    'Edit',
                                    style: TextStyle(fontSize: 16.0, fontFamily: 'Montserrat_600', color: Colors.white),
                                  ),
                                ),
                              ),
                            ),

                          if (edit)
                            Row(
                              children: [
                                Expanded(
                                  child: Container(
                                    child: InkWell(
                                      onTap: () async {
                                        // updateDetails(context);

                                        final usersRef = FirebaseFirestore.instance.collection('users');
                                        try {
                                          await RetryPolicy.retry(() async {
                                            await FirebaseFirestore.instance.runTransaction((firebaseTransaction) async {
                                              final userDoc = usersRef.doc(FirebaseAuth.instance.currentUser!.uid.toString());
                                              firebaseTransaction.update(userDoc, {
                                                "auth_displayname": _displaynameController.text.trim().toString(),
                                                "sptx_upiid": _upiController.text.trim().toString(),
                                              });
                                            }).then((value) async {
                                                  await FirebaseAuth.instance.currentUser!.updateDisplayName(_displaynameController.text.trim().toString());
                                                  SnackbarUtils.SimpleSnackBar(context: context, message: "Profile updated successfully !!", backgroundColor: AppColors.primary, textColor: AppColors.black);
                                                });
                                          });
                                          _upiController.clear();
                                          _displaynameController.clear();
                                        } catch (error) {
                                          SnackbarUtils.SimpleSnackBar(context: context, message: "Failed update Profile, Please retry !!", backgroundColor: AppColors.white, textColor: AppColors.error);
                                        }

                                        setState(() {
                                          edit = false;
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
                                            'Save',
                                            style: TextStyle(fontSize: 16.0, fontFamily: 'Montserrat_600', color: Colors.white),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                SizedBox(
                                  width: 16,
                                ),
                                Expanded(
                                  child: Container(
                                    child: InkWell(
                                      onTap: () async {
                                        setState(() {
                                          edit = false;
                                        });
                                      },
                                      child: Container(
                                        height: 56,
                                        decoration: BoxDecoration(borderRadius: BorderRadius.circular(8.0), border: Border.all(width: 1)
                                            // color: AppColors.black,
                                            ),
                                        child: Center(
                                          child: Text(
                                            'Cancel',
                                            style: TextStyle(fontSize: 16.0, fontFamily: 'Montserrat_600', color: Colors.black),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          SizedBox(
                            height: 16,
                          ),
                          // InkWell(
                          //   onTap: () {
                          //     // updateDetails(context);
                          //     // setState(() {
                          //     //   edit = true;
                          //     // });
                          //   },
                          //   child: Container(
                          //     height: 56,
                          //     decoration: BoxDecoration(
                          //       borderRadius: BorderRadius.circular(8.0),
                          //       // border: Border.all(width: 1, color: AppColors.primary),
                          //       color: AppColors.black,
                          //     ),
                          //     child: Center(
                          //       child: Text(
                          //         'Delete',
                          //         style: TextStyle(fontSize: 16.0, fontFamily: 'Montserrat_600', color: AppColors.error),
                          //       ),
                          //     ),
                          //   ),
                          // ),
                          Center(
                            child: Text(
                              'The delete feature is yet to arrive, Thanks for your patience !!',
                              style: TextStyle(fontSize: 8),
                            ),
                          ),
                          SizedBox(height: 32),
                          InkWell(
                            onTap: () async {
                              await GoogleSignIn().signOut();
                              await FirebaseAuth.instance.signOut();
                              Navigator.of(context).pushAndRemoveUntil(
                                MaterialPageRoute(builder: (context) => const Splash()),
                                (route) => false,
                              );
                            },
                            child: Container(
                              height: 56,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(8.0),
                                border: Border.all(width: 1, color: AppColors.error),
                                color: Colors.transparent,
                              ),
                              child: Center(
                                child: Text(
                                  'Log Out',
                                  style: TextStyle(fontSize: 16.0, fontFamily: 'Montserrat_600', color: AppColors.error),
                                ),
                              ),
                            ),
                          ),
                          SizedBox(height: 100),
                          // if(edit)
                          // ElevatedButton(
                          //   onPressed: () async {
                          //     final usersRef =
                          //     FirebaseFirestore.instance.collection('users');
                          //     try {
                          //       await FirebaseFirestore.instance
                          //           .runTransaction((firebaseTransaction) async {
                          //         final userDoc = usersRef.doc(
                          //             FirebaseAuth.instance.currentUser!.uid.toString());
                          //         firebaseTransaction.update(userDoc, {
                          //           "upiId": _upiController.text.trim().toString(),
                          //         });
                          //       }).then(
                          //             (value) => showSnackBar(
                          //             'Success',
                          //             "Transaction updated successfully",
                          //             ContentType.success),
                          //         onError: (e) => showSnackBar(
                          //             "Snap !!",
                          //             "Failed to add transaction $e !!",
                          //             ContentType.failure),
                          //       );
                          //
                          //       _upiController.clear();
                          //       showSnackBar('Success', "UPI ID updated successfully !!",
                          //           ContentType.success);
                          //     } catch (error) {
                          //       showSnackBar("Snap !!", "$error !!", ContentType.failure);
                          //     }
                          //   },
                          //   child: Text(
                          //     'Update',
                          //     style: TextStyle(fontFamily: 'Montserrat_600'),
                          //   ),
                          // ),
                        ],
                      )),
                ));
          }
          return LoadingPage();
        });
  }
}

