import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:material_dialogs/material_dialogs.dart';
import 'package:material_dialogs/widgets/buttons/icon_button.dart';
import 'package:material_dialogs/widgets/buttons/icon_outline_button.dart';
import 'package:moneymynd/constants.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:random_avatar/random_avatar.dart';
import 'package:rxdart/rxdart.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';
import 'package:syncfusion_flutter_charts/charts.dart';
import 'package:uuid/uuid.dart';
import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:moneymynd/services/firestore_service.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:share_plus/share_plus.dart';

double _asDouble(dynamic value) {
  if (value is num) {
    return value.toDouble();
  }
  return double.tryParse(value?.toString() ?? '') ?? 0.0;
}

class GroupDetails extends StatefulWidget {
  final String groupuid;
  final String groupname;
  GroupDetails({required this.groupuid, required this.groupname});

  // const GroupDetails({super.key});

  @override
  State<GroupDetails> createState() => _GroupDetailsState();
}

class _GroupDetailsState extends State<GroupDetails> {
  bool _loading = false;
  final _pagecontroller = PageController();
  
  static const List<Color> _defaultPalette = <Color>[
    Color.fromRGBO(75, 135, 185, 1),
    Color.fromRGBO(192, 108, 132, 1),
    Color.fromRGBO(246, 114, 128, 1),
    Color.fromRGBO(248, 177, 149, 1),
    Color.fromRGBO(116, 180, 155, 1),
    Color.fromRGBO(0, 168, 181, 1),
    Color.fromRGBO(73, 76, 162, 1),
    Color.fromRGBO(255, 205, 96, 1),
    Color.fromRGBO(255, 240, 219, 1),
    Color.fromRGBO(238, 238, 238, 1)
  ];
  
  final List<Color> _palette1 = _defaultPalette;
  final List<Color> _palette2 = [..._defaultPalette.sublist(3), ..._defaultPalette.sublist(0, 3)];
  final List<Color> _palette3 = [..._defaultPalette.sublist(6), ..._defaultPalette.sublist(0, 6)];

  Future<bool> addGuestMember(String guestName, {String? guestEmail}) async {
    if (guestName.trim().isEmpty) return false;
    if (mounted) setState(() { _loading = true; });
    try {
      String guestId = "guest_${Uuid().v4().substring(0, 12)}";
      String? emailHash;
      if (guestEmail != null && guestEmail.trim().isNotEmpty) {
        final emailStr = guestEmail.trim().toLowerCase();
        final bytes = utf8.encode(emailStr);
        emailHash = sha256.convert(bytes).toString();
      }

      await RetryPolicy.retry(() async {
        await FirebaseFirestore.instance.runTransaction((firebaseTransaction) async {
          DocumentSnapshot groupDoc = await firebaseTransaction.get(
            FirebaseFirestore.instance.collection('groups').doc(widget.groupuid),
          );
          if (!groupDoc.exists) throw Exception("Group not found");

          final data = groupDoc.data() as Map<String, dynamic>;
          List<dynamic> members = data['sptx_groupmembers'] ?? [];

          bool alreadyExists = members.any((m) =>
            m['sptx_groupmemberdisplayname'].toString().toLowerCase() == guestName.trim().toLowerCase());
          if (alreadyExists) {
            throw Exception("A member with that name already exists");
          }

          Map<String, dynamic> guestMember = {
            "sptx_groupmemberuid": guestId,
            "sptx_groupmemberdisplayname": guestName.trim(),
            "sptx_groupuserlevel": "guest",
            "sptx_membertype": "guest",
            "sptx_createdby": FirebaseAuth.instance.currentUser?.uid ?? "",
            "sptx_guestemail_hash": emailHash,
            "sptx_isresolved": false,
          };

          members.add(guestMember);
          firebaseTransaction.update(
            FirebaseFirestore.instance.collection('groups').doc(widget.groupuid),
            {"sptx_groupmembers": members},
          );
        });
      });
      
      if (emailHash != null) {
         await FirestoreService.upsertGuestLinkIndex(emailHash, {
            "guestuid": guestId,
            "groupid": widget.groupuid,
            "groupname": widget.groupname,
            "guestname": guestName.trim()
         });
      }

      SnackbarUtils.SimpleSnackBar(context: context, message: "Guest added successfully !!", backgroundColor: AppColors.primary, textColor: AppColors.black);
      return true;
    } catch (e) {
      SnackbarUtils.SimpleSnackBar(context: context, message: "Failed to add guest, please retry !!", backgroundColor: AppColors.white, textColor: AppColors.error);
      return false;
    } finally {
      if (mounted) setState(() { _loading = false; });
    }
  }

  void showAddGuestDialog(BuildContext context) {
    final TextEditingController _guestNameController = TextEditingController();
    final TextEditingController _guestEmailController = TextEditingController();
    Dialogs.materialDialog(
      title: null,
      msg: null,
      color: Colors.white,
      context: context,
      customView: Container(
        padding: EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(height: 32),
            Text(
              'Add a guest member',
              style: TextStyle(fontSize: 14, fontFamily: 'Montserrat_600', color: Colors.black),
            ),
            SizedBox(height: 4),
            Text(
              'They don\'t need an account to be added to expenses.',
              style: TextStyle(fontSize: 11, fontFamily: 'Montserrat_400', color: Colors.grey[600]),
            ),
            SizedBox(height: 24),
            TextField(
              controller: _guestNameController,
              decoration: InputDecoration(
                hintText: 'Rahul',
                hintStyle: TextStyle(color: Colors.grey, fontFamily: 'Montserrat_400'),
                labelText: 'Guest Name*',
                labelStyle: TextStyle(color: AppColors.black, fontFamily: 'Montserrat_400'),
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
                prefixIcon: Icon(Icons.person_add_outlined, color: AppColors.black, size: 20),
                contentPadding: EdgeInsets.symmetric(vertical: 4.0, horizontal: 8.0),
              ),
              style: TextStyle(fontSize: 13, fontFamily: 'Montserrat_400'),
              textCapitalization: TextCapitalization.words,
            ),
            SizedBox(height: 16),
            TextField(
              controller: _guestEmailController,
              decoration: InputDecoration(
                hintText: 'rahul@example.com',
                hintStyle: TextStyle(color: Colors.grey, fontFamily: 'Montserrat_400'),
                labelText: 'Guest Email (Optional)',
                labelStyle: TextStyle(color: AppColors.black, fontFamily: 'Montserrat_400'),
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
                prefixIcon: Icon(Icons.email_outlined, color: AppColors.black, size: 20),
                contentPadding: EdgeInsets.symmetric(vertical: 4.0, horizontal: 8.0),
              ),
              style: TextStyle(fontSize: 13, fontFamily: 'Montserrat_400'),
              keyboardType: TextInputType.emailAddress,
            ),
            SizedBox(height: 16),
          ],
        ),
      ),
      actions: [
        IconsOutlineButton(
          onPressed: () => Navigator.of(context).pop(),
          text: 'Cancel',
          iconData: Icons.cancel_outlined,
          textStyle: TextStyle(color: Colors.grey, fontFamily: 'Montserrat_500'),
          iconColor: Colors.grey,
        ),
        IconsButton(
          onPressed: () async {
            String name = _guestNameController.text.trim();
            String email = _guestEmailController.text.trim();
            Navigator.of(context).pop();
            await addGuestMember(name, guestEmail: email);
          },
          text: "Add Guest",
          iconData: Icons.person_add,
          color: AppColors.primary,
          textStyle: TextStyle(color: Colors.white, fontFamily: 'Montserrat_600'),
          iconColor: Colors.white,
        ),
      ],
    );
  }


  Future<bool> addnickname(String uid, String newnickname) async {
    if (mounted) {
      setState(() {
        _loading = true;
      });
    }
    try {
      await RetryPolicy.retry(() async {
        await FirebaseFirestore.instance.runTransaction((firebaseTransaction) async {
          DocumentSnapshot userdoc = await firebaseTransaction.get(
            FirebaseFirestore.instance.collection('users').doc(FirebaseAuth.instance.currentUser?.uid.toString()),
          );
          if (!userdoc.exists) {
            SnackbarUtils.SimpleSnackBar(context: context, message: "Couldn't find user doc !!", backgroundColor: AppColors.white, textColor: AppColors.error);
            throw Exception("Couldn't find user doc");
          }

          if (userdoc['sptx_nicknames'] == null) {
            throw Exception("Couldnot fetch nicknames list");
          }

          // Safely handle the case where 'sptx_nicknames' is null
          List<dynamic> nicknames = (userdoc['sptx_nicknames'] as List<dynamic>? ?? []).where((item) => item['sptx_nickuid'] != uid).toList(); // Convert WhereIterable to List

          // Add the new nickname
          nicknames.add({'sptx_nickuid': uid, 'sptx_nickname': newnickname});

          // Update Firestore
          firebaseTransaction.update(
            FirebaseFirestore.instance.collection('users').doc(FirebaseAuth.instance.currentUser?.uid.toString()),
            {
              "sptx_nicknames": nicknames,
            },
          );
        }).then((value) => {
              SnackbarUtils.SimpleSnackBar(context: context, message: "Nickname set successfully !!", backgroundColor: AppColors.primary, textColor: AppColors.black),
              //Navigator.pop(context),
            });
      });

      return true;
    } catch (e) {
      SnackbarUtils.SimpleSnackBar(context: context, message: "Setting nickname failed !!", backgroundColor: AppColors.white, textColor: AppColors.error);
      return false;
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  void showInputDialog(BuildContext context, String displayname, String uid) {
    final TextEditingController _inputController = TextEditingController();

    Dialogs.materialDialog(
      title: null, // Title at the top
      msg: null,
      color: Colors.white,
      context: context,
      customView: Container(
        padding: EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(height: 32),
            Wrap(
              children: [
                Text(
                  'Please enter the nickname for ',
                  style: TextStyle(fontSize: 12, color: Colors.black, fontFamily: 'Montserrat_400'),
                ),
                Text(
                  '${displayname}',
                  style: TextStyle(fontSize: 12, color: Colors.black, fontFamily: 'Montserrat_500'),
                ),
              ],
            ),
            SizedBox(height: 32), // Spacing between the message and the input field
            TextField(
              controller: _inputController,
              decoration: InputDecoration(
                hintText: 'Akshay S. Raju',
                hintStyle: TextStyle(color: Colors.grey, fontFamily: 'Montserrat_400'),
                labelText: 'DisplayName*',
                labelStyle: TextStyle(color: AppColors.black, fontFamily: 'Montserrat_400'),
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
                prefixIcon: Icon(
                  Icons.supervised_user_circle_rounded,
                  color: AppColors.black,
                  size: 20,
                ),
                contentPadding: EdgeInsets.symmetric(vertical: 4.0, horizontal: 8.0),
              ),
              style: TextStyle(fontSize: 12, fontFamily: 'Montserrat_400'),
            ),
          ],
        ),
      ),
      actions: [
        IconsOutlineButton(
          onPressed: () {
            Navigator.of(context).pop(); // Close dialog
          },
          text: 'Cancel',
          iconData: Icons.cancel_outlined,
          textStyle: TextStyle(color: Colors.grey, fontFamily: 'Montserrat_500'),
          iconColor: Colors.grey,
        ),
        IconsButton(
          onPressed: () {

            addnickname(uid, _inputController.text.toString().trim());
            Navigator.of(context).pop(); // Close dialog
          },
          text: "Submit",
          iconData: Icons.check,
          color: AppColors.primary,
          textStyle: TextStyle(color: Colors.white, fontFamily: 'Montserrat_600'),
          iconColor: Colors.white,
        ),
      ],
    );
  }

  void _showQrBottomSheet(BuildContext context, String groupcode, String groupname) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Drag handle
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              groupname,
              style: const TextStyle(
                fontFamily: 'Montserrat_600',
                fontSize: 18,
                color: Colors.black,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Share this QR code to invite members',
              style: TextStyle(
                fontFamily: 'Montserrat_400',
                fontSize: 12,
                color: Colors.grey[600],
              ),
            ),
            const SizedBox(height: 24),
            // QR code with subtle card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.grey.shade200, width: 1.5),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.06),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: QrImageView(
                data: groupcode,
                version: QrVersions.auto,
                size: 200,
                eyeStyle: const QrEyeStyle(
                  eyeShape: QrEyeShape.square,
                  color: Colors.black,
                ),
                dataModuleStyle: const QrDataModuleStyle(
                  dataModuleShape: QrDataModuleShape.square,
                  color: Colors.black,
                ),
              ),
            ),
            const SizedBox(height: 20),
            // Code badge
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Code: ',
                    style: TextStyle(
                      fontFamily: 'Montserrat_400',
                      fontSize: 13,
                      color: Colors.grey[600],
                    ),
                  ),
                  Text(
                    groupcode,
                    style: const TextStyle(
                      fontFamily: 'Montserrat_600',
                      fontSize: 13,
                      color: Colors.black,
                      letterSpacing: 1.2,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            // Copy fallback button
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: groupcode));
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Group code copied to clipboard!', style: TextStyle(fontFamily: 'Montserrat_500')),
                      duration: Duration(seconds: 2),
                    ),
                  );
                },
                icon: const Icon(Icons.copy_rounded, size: 16),
                label: const Text(
                  'Copy Code',
                  style: TextStyle(fontFamily: 'Montserrat_500'),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.black,
                  side: const BorderSide(color: Colors.black, width: 1),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder(
        stream: _combinestreams(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return ErrorSnapshotPage();
          }

          if (snapshot.connectionState == ConnectionState.waiting) {
            return ConnectingPage();
          }

          if (snapshot.hasData) {
            if ((snapshot.data?['group'] == null) || (snapshot.data?['user'] == null)) {
              return SomethingNullPage();
            }

            final groupdata = snapshot.data?['group'] as Map<String, dynamic>;
            final userdata = snapshot.data?['user'] as Map<String, dynamic>;

            if ((groupdata['sptx_groupmembers'] == null) || (userdata['sptx_nicknames'] == null) || (groupdata['sptx_groupactivity'] == null) || (groupdata['sptx_groupcategories'] == null) || (groupdata['sptx_directbalancingtransactions'] == null)) {
              return SomethingNullPage();
            }

            String groupname = groupdata['sptx_groupname'];
            String groupcode = groupdata['sptx_groupcode'];
            List<dynamic> groupmembers = groupdata['sptx_groupmembers'];
            List<dynamic> nicknames = userdata['sptx_nicknames'];
            List<dynamic> firebasetransactions = groupdata['sptx_groupactivity'];
            List<dynamic> firebasecategories = groupdata['sptx_groupcategories'];
            List<dynamic> debtlist = groupdata['sptx_directbalancingtransactions'];

            Map<String, dynamic> expenses = (firebasetransactions.isNotEmpty)
                ? firebasetransactions.reduce((value, element) {
                    return {
                      'sptx_splittotalamount': double.parse(value['sptx_splittotalamount'].toString()) + double.parse(element['sptx_splittotalamount'].toString()),
                    };
                  })
                : {'sptx_splittotalamount': 0};

            Map<String, dynamic> unresolvedexpenses = (debtlist.isNotEmpty)
                ? debtlist.reduce((value, element) {
                    return {
                      'sptx_transactionamount': double.parse(value['sptx_transactionamount'].toString()) + double.parse(element['sptx_transactionamount'].toString()),
                    };
                  })
                : {'sptx_transactionamount': 0};

            Map<String, dynamic> myexpenses = (firebasetransactions.isNotEmpty)
                ? firebasetransactions.reduce((value, element) {
                    return {
                      'sptx_splittotalamount': double.parse(value['sptx_splittotalamount'].toString()) + double.parse(element['sptx_splitmap'][FirebaseAuth.instance.currentUser?.uid.toString()] ?? "0.0"),
                    };
                  })
                : {'sptx_splittotalamount': 0};

            //List<double> result = (firebasetransactions.isNotEmpty) ? List.generate(firebasetransactions.length, (i) => firebasetransactions.where((t) => (t['sptx_splitcategory']['name'] == firebasecategories[i]['name'])).fold(0, (sum, t) => sum + double.parse(t['sptx_splittotalamount'].toString()))) : List.filled(firebasecategories.length, 0);
            List<double> result = (firebasetransactions.isNotEmpty)
                ? List.generate(
                    firebasecategories.length, // Use `firebasecategories.length` instead of `firebasetransactions.length`
                    (i) => firebasetransactions.where((t) => (t['sptx_splitcategory']['name'] == firebasecategories[i]['name'])).fold(0, (sum, t) => sum + double.parse(t['sptx_splittotalamount'].toString())),
                  )
                : List.filled(firebasecategories.length, 0);

            List<double> result2 = List.filled(groupmembers.length, 0.0);
            for (int i = 0; i < groupmembers.length; i++) {
              firebasetransactions.forEach((element) {
                if (element['sptx_activitytype'] == "pay") {
                  result2[i] += double.parse(element['sptx_splitmap'][groupmembers[i]['sptx_groupmemberuid']] ?? "0.0");
                }
              });
            }

            List<ChartData> newChartData = List.generate(firebasecategories.length, (i) => ChartData(firebasecategories[i]['name'], result[i]));
            List<ChartData> newChartData2 = List.generate(groupmembers.length, (i) => ChartData(groupmembers[i]['sptx_groupmemberdisplayname'], result2[i]));
            final double totalExpense = _asDouble(expenses['sptx_splittotalamount']);
            final double unresolvedExpense = _asDouble(unresolvedexpenses['sptx_transactionamount']);
            List<ChartData> chart3 = [
              ChartData(
                "Resolved",
                totalExpense - unresolvedExpense,
              ),
              ChartData(
                "Unresolved",
                unresolvedExpense,
              ),
            ];

            return Scaffold(
              appBar: AppBar(
                automaticallyImplyLeading: false,
                title: Text(
                  "Group Details",
                  style: TextStyle(color: AppColors.black, fontFamily: 'Montserrat_600', fontSize: 16),
                ),
                backgroundColor: AppColors.surface,
                elevation: 0,
                centerTitle: false,
                iconTheme: IconThemeData(color: AppColors.black),
              ),
              extendBody: true,
              backgroundColor: AppColors.background,
              body: _loading
                  ? LoadingPage()
                  : SingleChildScrollView(
                      child: Container(
                          padding: EdgeInsets.symmetric(horizontal: 16.0, vertical: 16.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              AppCard(
                                margin: EdgeInsets.zero,
                                padding: EdgeInsets.all(20),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            "$groupname",
                                            style: TextStyle(color: AppColors.black, fontFamily: 'Montserrat_600', fontSize: 20),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          SizedBox(height: 4),
                                          Row(
                                            children: [
                                              Text(
                                                "Code: ",
                                                style: TextStyle(color: AppColors.textMuted, fontFamily: 'Montserrat_500', fontSize: 12),
                                              ),
                                              Text(
                                                "$groupcode",
                                                style: TextStyle(color: AppColors.black, fontFamily: 'Montserrat_600', fontSize: 13, letterSpacing: 1.0),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          decoration: BoxDecoration(
                                            color: AppColors.surfaceMuted,
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: IconButton(
                                            padding: EdgeInsets.all(8),
                                            constraints: BoxConstraints(),
                                            onPressed: () {
                                              Clipboard.setData(ClipboardData(text: "$groupcode"));
                                              ScaffoldMessenger.of(context).showSnackBar(
                                                SnackBar(content: Text('Copied to clipboard!', style: TextStyle(fontFamily: 'Montserrat_500')), duration: Duration(seconds: 2)),
                                              );
                                            },
                                            icon: Icon(Icons.copy_rounded, color: AppColors.primary, size: 18),
                                            tooltip: "Copy Code",
                                          ),
                                        ),
                                        SizedBox(width: 8),
                                        Container(
                                          decoration: BoxDecoration(
                                            color: AppColors.surfaceMuted,
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: IconButton(
                                            padding: EdgeInsets.all(8),
                                            constraints: BoxConstraints(),
                                            onPressed: () => _showQrBottomSheet(context, groupcode, groupname),
                                            icon: Icon(Icons.qr_code_rounded, color: AppColors.primary, size: 18),
                                            tooltip: "Show QR Code",
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              SizedBox(height: 16),
                              Row(
                                children: [
                                  Expanded(
                                    child: AppCard(
                                      padding: EdgeInsets.symmetric(vertical: 16, horizontal: 12),
                                      margin: EdgeInsets.only(right: 8),
                                      child: Column(
                                        children: [
                                          Text(
                                            "₹${expenses['sptx_splittotalamount']}",
                                            style: TextStyle(fontFamily: 'Montserrat_600', color: AppColors.black, fontSize: 18),
                                          ),
                                          SizedBox(height: 4),
                                          Text(
                                            "Total Expense",
                                            style: TextStyle(color: AppColors.textMuted, fontFamily: 'Montserrat_500', fontSize: 11),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: AppCard(
                                      padding: EdgeInsets.symmetric(vertical: 16, horizontal: 12),
                                      margin: EdgeInsets.only(left: 8),
                                      child: Column(
                                        children: [
                                          Text(
                                            "₹${myexpenses['sptx_splittotalamount']}",
                                            style: TextStyle(fontFamily: 'Montserrat_600', color: AppColors.primary, fontSize: 18),
                                          ),
                                          SizedBox(height: 4),
                                          Text(
                                            "My Expenses",
                                            style: TextStyle(color: AppColors.textMuted, fontFamily: 'Montserrat_500', fontSize: 11),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              SizedBox(height: 16),
                              AppCard(
                                margin: EdgeInsets.zero,
                                padding: EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      "Expense Analytics",
                                      style: TextStyle(color: AppColors.black, fontFamily: 'Montserrat_600', fontSize: 14),
                                    ),
                                    SizedBox(height: 16),
                                    SizedBox(
                                      height: 256,
                                      child: Column(
                                        children: [
                                          Expanded(
                                            child: PageView(controller: _pagecontroller, children: [
                                              SfCircularChart(
                                                  palette: _palette1,
                                                  title: ChartTitle(
                                                    text: 'Splits category wise',
                                                    textStyle: TextStyle(color: AppColors.black, fontFamily: "Montserrat_500", fontSize: 10.8),
                                                  ),
                                                  legend: Legend(
                                                    isResponsive: true,
                                                    isVisible: true,
                                                    textStyle: TextStyle(fontFamily: 'Montserrat_400', fontSize: 9.6, color: AppColors.black),
                                                    title: LegendTitle(text: 'Categories', textStyle: TextStyle(fontFamily: 'Montserrat_600', fontSize: 12, color: AppColors.black)),
                                                  ),
                                                  series: <CircularSeries>[
                                                    DoughnutSeries<ChartData, String>(
                                                        dataSource: newChartData,
                                                        xValueMapper: (ChartData data, _) => data.x,
                                                        yValueMapper: (ChartData data, _) => data.y,
                                                        dataLabelSettings: const DataLabelSettings(
                                                          showZeroValue: false,
                                                          textStyle: TextStyle(fontFamily: 'Montserrat_400', fontSize: 9.6),
                                                          isVisible: true,
                                                          useSeriesColor: false,
                                                        ))
                                                  ]),
                                              SfCircularChart(
                                                  palette: _palette2,
                                                  title: ChartTitle(
                                                    text: 'Distribution member wise',
                                                    textStyle: TextStyle(color: AppColors.black, fontFamily: "Montserrat_500", fontSize: 10.8),
                                                  ),
                                                  legend: Legend(
                                                    isResponsive: true,
                                                    isVisible: true,
                                                    textStyle: TextStyle(fontFamily: 'Montserrat_400', fontSize: 9.6, color: AppColors.black),
                                                    title: LegendTitle(text: 'Members', textStyle: TextStyle(fontFamily: 'Montserrat_600', fontSize: 12, color: AppColors.black)),
                                                  ),
                                                  series: <CircularSeries>[
                                                    DoughnutSeries<ChartData, String>(
                                                        dataSource: newChartData2,
                                                        xValueMapper: (ChartData data, _) => data.x,
                                                        yValueMapper: (ChartData data, _) => data.y,
                                                        dataLabelSettings: const DataLabelSettings(
                                                          showZeroValue: false,
                                                          textStyle: TextStyle(fontFamily: 'Montserrat_400', fontSize: 9.6),
                                                          isVisible: true,
                                                          useSeriesColor: false,
                                                        ))
                                                  ]),
                                              SfCircularChart(
                                                  palette: _palette3,
                                                  title: ChartTitle(
                                                    text: 'Ratio of unresolved transactions',
                                                    textStyle: TextStyle(color: AppColors.black, fontFamily: "Montserrat_500", fontSize: 10.8),
                                                  ),
                                                  legend: Legend(
                                                    isResponsive: true,
                                                    isVisible: true,
                                                    textStyle: TextStyle(fontFamily: 'Montserrat_400', fontSize: 9.6, color: AppColors.black),
                                                    title: LegendTitle(text: 'Types', textStyle: TextStyle(fontFamily: 'Montserrat_600', fontSize: 12, color: AppColors.black)),
                                                  ),
                                                  series: <CircularSeries>[
                                                    DoughnutSeries<ChartData, String>(
                                                        dataSource: chart3,
                                                        xValueMapper: (ChartData data, _) => data.x,
                                                        yValueMapper: (ChartData data, _) => data.y,
                                                        dataLabelSettings: const DataLabelSettings(
                                                          showZeroValue: false,
                                                          textStyle: TextStyle(fontFamily: 'Montserrat_400', fontSize: 9.6),
                                                          isVisible: true,
                                                          useSeriesColor: false,
                                                        ))
                                                  ]),
                                            ]),
                                          ),
                                          SmoothPageIndicator(
                                            controller: _pagecontroller,
                                            count: 3,
                                            effect: const ExpandingDotsEffect(
                                              dotHeight: 6.4,
                                              dotWidth: 6.4,
                                              activeDotColor: AppColors.primary,
                                              dotColor: AppColors.lightgrey,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              SizedBox(height: 24),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    "Members (${groupmembers.length})",
                                    style: TextStyle(color: AppColors.black, fontFamily: 'Montserrat_600', fontSize: 14),
                                  ),
                                  InkWell(
                                    onTap: () => showAddGuestDialog(context),
                                    child: Container(
                                      padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                      decoration: BoxDecoration(
                                        color: AppColors.primary.withOpacity(0.1),
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(Icons.person_add_rounded, size: 16, color: AppColors.primary),
                                          SizedBox(width: 4),
                                          Text(
                                            "Add Guest",
                                            style: TextStyle(color: AppColors.primary, fontFamily: 'Montserrat_600', fontSize: 13),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              SizedBox(height: 12),
                              AppCard(
                                margin: EdgeInsets.zero,
                                padding: EdgeInsets.zero,
                                child: ListView.separated(
                                  padding: EdgeInsets.zero,
                                  shrinkWrap: true,
                                  physics: NeverScrollableScrollPhysics(),
                                  itemCount: groupmembers.length,
                                  separatorBuilder: (context, index) => Divider(height: 0.5, color: AppColors.surfaceMuted),
                                  itemBuilder: (context, index) {
                                    final item = groupmembers[index];
                                    final bool isGuest = item['sptx_membertype'] == 'guest';
                                    final isCurrentUser = item['sptx_groupmemberuid'] == FirebaseAuth.instance.currentUser?.uid.toString();
                                    
                                    String subtitleText = "";
                                    if (isCurrentUser) {
                                      subtitleText = "You";
                                    } else if (!isGuest) {
                                      int nickIndex = nicknames.indexWhere((user) => user['sptx_nickuid'] == item['sptx_groupmemberuid']);
                                      subtitleText = nickIndex != -1 ? nicknames[nickIndex]['sptx_nickname'] : "[No nickname set]";
                                    }

                                    return ListTile(
                                      contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                                      leading: RandomAvatar(
                                        item['sptx_groupmemberuid'],
                                        height: 36,
                                        width: 36,
                                      ),
                                      title: Row(
                                        children: [
                                          Flexible(
                                            child: Text(
                                              "${item['sptx_groupmemberdisplayname']}",
                                              style: TextStyle(color: AppColors.black, fontFamily: 'Montserrat_500', fontSize: 13),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          if (isGuest) ...[
                                            SizedBox(width: 8),
                                            Container(
                                              padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: Colors.orange.shade50,
                                                border: Border.all(color: Colors.orange.shade300, width: 0.5),
                                                borderRadius: BorderRadius.circular(4),
                                              ),
                                              child: Text(
                                                "Guest",
                                                style: TextStyle(color: Colors.orange.shade700, fontFamily: 'Montserrat_600', fontSize: 9),
                                              ),
                                            ),
                                          ]
                                        ],
                                      ),
                                      subtitle: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          if (!isGuest || isCurrentUser)
                                            Padding(
                                              padding: const EdgeInsets.only(top: 2.0),
                                              child: Text(
                                                subtitleText,
                                                style: TextStyle(color: AppColors.textMuted, fontFamily: 'Montserrat_400', fontSize: 11),
                                              ),
                                            ),
                                          if (isGuest)
                                            Padding(
                                              padding: const EdgeInsets.only(top: 2.0),
                                              child: Text(
                                                "No account — can be claimed later",
                                                style: TextStyle(color: AppColors.textMuted, fontFamily: 'Montserrat_400', fontSize: 10),
                                              ),
                                            ),
                                          if (isGuest)
                                            InkWell(
                                              onTap: () {
                                                final emailQuery = item['sptx_guestemail_hash'] != null ? "&email=${item['sptx_guestemail_hash']}" : "";
                                                final link = "https://fir-1cd3c.web.app/merge.html?token=${item['sptx_groupmemberuid']}&group=${widget.groupuid}$emailQuery";
                                                Share.share('Hey! Join our group on MoneyMynd to track our shared expenses and claim your guest account! Click here to join:\n\n$link');
                                              },
                                              child: Padding(
                                                padding: const EdgeInsets.only(top: 6.0, bottom: 2.0),
                                                child: Row(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    Icon(Icons.ios_share_rounded, size: 14, color: AppColors.primary),
                                                    SizedBox(width: 4),
                                                    Text(
                                                      "Share Invite Link",
                                                      style: TextStyle(color: AppColors.primary, fontFamily: 'Montserrat_600', fontSize: 11),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                      trailing: (!isGuest && !isCurrentUser) 
                                        ? IconButton(
                                            onPressed: () => showInputDialog(context, item['sptx_groupmemberdisplayname'], item['sptx_groupmemberuid']),
                                            icon: Icon(Icons.edit_outlined, size: 16, color: AppColors.textMuted),
                                            tooltip: "Set Nickname",
                                          )
                                        : null,
                                    );
                                  },
                                ),
                              ),
                            ],
                          ))),
            );

          }

          return LoadingPage();
        });
  }

  Stream<Map<String, dynamic>> _combinestreams() {
    final groupstream = FirebaseFirestore.instance.collection("groups").doc(widget.groupuid).snapshots();
    final userstream = FirebaseFirestore.instance.collection("users").doc(FirebaseAuth.instance.currentUser?.uid.toString()).snapshots();
    return Rx.combineLatest2<DocumentSnapshot<Map<String, dynamic>>, DocumentSnapshot<Map<String, dynamic>>, Map<String, dynamic>>(
      groupstream,
      userstream,
      (DocumentSnapshot<Map<String, dynamic>> groupSnapshot, DocumentSnapshot<Map<String, dynamic>> userSnapshot) {
        // Extract data from the snapshots
        final groupdata = groupSnapshot.data();
        final userdata = userSnapshot.data();

        // Combine the data
        return {
          'group': groupdata,
          'user': userdata,
        };
      },
    );
  }
}

class ChartData {
  ChartData(this.x, this.y);
  final String x;
  final double y;
}
