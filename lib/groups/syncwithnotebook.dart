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
  final bool isAlreadySynced;
  // UUID of the notebook entry from the first sync, used to update in-place on re-sync
  final String? existingSyncedUuid;

  SyncWithNotebook({
    required this.myshare,
    required this.reason,
    required this.description,
    required this.groupuid,
    required this.groupname,
    required this.grouptransaction,
    this.isAlreadySynced = false,
    this.existingSyncedUuid,
  });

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
  late TextEditingController _reasonController;
  late TextEditingController _descriptionController;

  @override
  void initState() {
    super.initState();
    _reasonController = TextEditingController(text: widget.reason);
    _descriptionController = TextEditingController(text: widget.description);
  }

  @override
  void dispose() {
    _reasonController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<bool> synctransaction({bool keepNotebookVersion = false}) async {
    if (widget.myshare.isEmpty || _reasonController.text.trim().isEmpty || _category.isEmpty) {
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
      // On re-sync, reuse the original UUID so we can find & update the existing entry
      String finalUuid = (widget.isAlreadySynced && widget.existingSyncedUuid != null && widget.existingSyncedUuid!.isNotEmpty)
          ? widget.existingSyncedUuid!
          : "$transactionuuid/$_notebookuid/$seconds";

      var latest = {
        'nkbs_amount': widget.myshare,
        'nkbs_category': _category,
        'nkbs_superiorcategory': _notebook,
        'nkbs_notebookname': _notebook,
        'nkbs_notebookuid': _notebookuid,
        'nkbs_type': "expense",
        'nkbs_description': _descriptionController.text.trim(),
        'nkbs_reason': _reasonController.text.trim(),
        'nkbs_fulldate': Timestamp.now(),
        'nkbs_sync': true,
        'nkbs_syncdetails': {
          'sptx_syncgroupuid': widget.groupuid,
          'sptx_syncgroupname': widget.groupname,
          'sptx_syncgrouptransaction': widget.grouptransaction,
        },
        'nkbs_transactionuuid': finalUuid,
        'nkbs_isstar': false,
      };

      try {
        await RetryPolicy.retry(() async {
          await FirebaseFirestore.instance.runTransaction((firebaseTransaction) async {
            DocumentSnapshot userdoc = await firebaseTransaction.get(FirebaseFirestore.instance.collection('users').doc(FirebaseAuth.instance.currentUser?.uid.toString()));
            DocumentSnapshot notebookdoc = await firebaseTransaction.get(FirebaseFirestore.instance.collection('users').doc(FirebaseAuth.instance.currentUser?.uid.toString()).collection('notebooks').doc('${_notebookuid}'));
            DocumentSnapshot groupdoc = await firebaseTransaction.get(FirebaseFirestore.instance.collection('groups').doc(widget.groupuid));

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

            List<dynamic> notebooktransactions = List.from(notebookdata['nkbs_notebooktransactions']);
            List<dynamic> usertransactions = List.from(userdata['nkbs_transactions']);

            List<dynamic> newNotebookTransactions;
            List<dynamic> newUserTransactions;

            if (keepNotebookVersion) {
              // User chose to keep their manual edits — just clear the conflict flag, don't touch the data
              newNotebookTransactions = notebooktransactions.map((e) {
                if (e['nkbs_transactionuuid'] == widget.existingSyncedUuid) {
                  final updated = Map<String, dynamic>.from(e);
                  updated['nkbs_manually_edited'] = false;
                  return updated;
                }
                return e;
              }).toList();
              newUserTransactions = usertransactions.map((e) {
                if (e['nkbs_transactionuuid'] == widget.existingSyncedUuid) {
                  final updated = Map<String, dynamic>.from(e);
                  updated['nkbs_manually_edited'] = false;
                  return updated;
                }
                return e;
              }).toList();
            } else if (widget.isAlreadySynced && widget.existingSyncedUuid != null && widget.existingSyncedUuid!.isNotEmpty) {
              // RE-SYNC: find the existing entry and update it in-place — no duplicate created
              bool foundInNotebook = false;
              for (int i = 0; i < notebooktransactions.length; i++) {
                if (notebooktransactions[i]['nkbs_transactionuuid'] == widget.existingSyncedUuid) {
                  notebooktransactions[i] = Map<String, dynamic>.from(notebooktransactions[i]);
                  notebooktransactions[i].addAll({
                    'nkbs_amount': latest['nkbs_amount'],
                    'nkbs_category': latest['nkbs_category'],
                    'nkbs_superiorcategory': latest['nkbs_superiorcategory'],
                    'nkbs_notebookname': latest['nkbs_notebookname'],
                    'nkbs_notebookuid': latest['nkbs_notebookuid'],
                    'nkbs_description': latest['nkbs_description'],
                    'nkbs_reason': latest['nkbs_reason'],
                    'nkbs_fulldate': latest['nkbs_fulldate'],
                    'nkbs_manually_edited': false, // clear the conflict flag
                  });
                  foundInNotebook = true;
                  break;
                }
              }
              for (int i = 0; i < usertransactions.length; i++) {
                if (usertransactions[i]['nkbs_transactionuuid'] == widget.existingSyncedUuid) {
                  usertransactions[i] = Map<String, dynamic>.from(usertransactions[i]);
                  usertransactions[i].addAll({
                    'nkbs_amount': latest['nkbs_amount'],
                    'nkbs_category': latest['nkbs_category'],
                    'nkbs_superiorcategory': latest['nkbs_superiorcategory'],
                    'nkbs_notebookname': latest['nkbs_notebookname'],
                    'nkbs_notebookuid': latest['nkbs_notebookuid'],
                    'nkbs_description': latest['nkbs_description'],
                    'nkbs_reason': latest['nkbs_reason'],
                    'nkbs_fulldate': latest['nkbs_fulldate'],
                    'nkbs_manually_edited': false,
                  });
                  break;
                }
              }
              // Fallback: if the entry was manually deleted from notebook, just add it fresh
              if (!foundInNotebook) {
                notebooktransactions = [latest, ...notebooktransactions];
                usertransactions = [latest, ...usertransactions];
              }
              newNotebookTransactions = notebooktransactions;
              newUserTransactions = usertransactions;
            } else {
              // FIRST SYNC: prepend new entry
              newNotebookTransactions = [latest, ...notebooktransactions];
              newUserTransactions = [latest, ...usertransactions];
            }

            firebaseTransaction.update(FirebaseFirestore.instance.collection('users').doc(FirebaseAuth.instance.currentUser?.uid.toString()).collection('notebooks').doc('${_notebookuid}'), {"nkbs_notebooktransactions": newNotebookTransactions});
            firebaseTransaction.update(FirebaseFirestore.instance.collection('users').doc(FirebaseAuth.instance.currentUser?.uid.toString()), {"nkbs_transactions": newUserTransactions});

            // Mark the group activity as synced so it disappears from the SyncCenter
            if (groupdoc.exists) {
              final groupdata = groupdoc.data() as Map<String, dynamic>;
              List<dynamic> groupActivity = List.from(groupdata['sptx_groupactivity'] ?? []);
              for (int i = 0; i < groupActivity.length; i++) {
                if (groupActivity[i]['sptx_groupsplitactivityid'] == widget.grouptransaction) {
                  groupActivity[i] = Map<String, dynamic>.from(groupActivity[i]);
                  groupActivity[i]['sptx_issync'] = true;
                  groupActivity[i]['sptx_syncdetails'] = {
                    'sptx_syncgroupuid': widget.groupuid,
                    'sptx_syncgroupname': widget.groupname,
                    'sptx_syncgrouptransaction': widget.grouptransaction,
                    'sptx_syncednotebookid': _notebookuid,
                    'sptx_syncednotebookname': _notebook,
                    // Store the exact UUID so re-sync can update the same entry
                    'sptx_syncednotebookuuid': finalUuid,
                  };
                  break;
                }
              }
              firebaseTransaction.update(
                FirebaseFirestore.instance.collection('groups').doc(widget.groupuid),
                {"sptx_groupactivity": groupActivity},
              );
            }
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

  void _showWorkspaceSwitcher(BuildContext context, List<dynamic> usernotebookslist) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setModalState) {
            return Container(
              height: MediaQuery.of(context).size.height * 0.7,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Column(
                children: [
                  SizedBox(height: 12),
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey[300],
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  SizedBox(height: 24),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Row(
                      children: [
                        Text(
                          "Select Notebook",
                          style: TextStyle(
                            fontSize: 18,
                            fontFamily: "Montserrat_600",
                            color: Colors.black87,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 16),
                  Expanded(
                    child: usernotebookslist.isEmpty
                        ? Center(child: Text("No Notebooks Available", style: TextStyle(fontFamily: "Montserrat_500", color: Colors.grey)))
                        : ListView.builder(
                            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            itemCount: usernotebookslist.length,
                            itemBuilder: (context, index) {
                              final item = usernotebookslist[index];
                              final isExpanded = index == _expandedindex;
                              return Container(
                                margin: EdgeInsets.only(bottom: 12),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: Colors.grey.shade200),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.03),
                                      blurRadius: 10,
                                      offset: Offset(0, 4),
                                    )
                                  ],
                                ),
                                child: Theme(
                                  data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                                  child: ExpansionTile(
                                    initiallyExpanded: isExpanded,
                                    onExpansionChanged: (expanded) {
                                      setModalState(() {
                                        _expandedindex = expanded ? index : null;
                                      });
                                      setState(() {
                                        _expandedindex = expanded ? index : null;
                                      });
                                    },
                                    leading: CircleAvatar(
                                      backgroundColor: Colors.grey.shade100,
                                      child: Icon(Icons.book_outlined, color: Colors.black54, size: 20),
                                    ),
                                    title: Text(
                                      item['nkbs_notebookname'],
                                      style: TextStyle(
                                        fontFamily: "Montserrat_600",
                                        fontSize: 14,
                                        color: Colors.black87,
                                      ),
                                    ),
                                    iconColor: Colors.black87,
                                    collapsedIconColor: Colors.grey,
                                    children: (item['nkbs_expensecategories'] as List<dynamic>).map((subitem) {
                                      final isSelected = (_notebook == item['nkbs_notebookname'] && _category == subitem);
                                      return InkWell(
                                        onTap: () {
                                          setState(() {
                                            _notebook = item['nkbs_notebookname'];
                                            _category = subitem;
                                            _notebookuid = item['nkbs_notebookuid'];
                                          });
                                          Navigator.pop(context); // Close the modal
                                        },
                                        child: Container(
                                          width: double.infinity,
                                          padding: EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                                          margin: EdgeInsets.only(left: 56, right: 16, bottom: 8),
                                          decoration: BoxDecoration(
                                            color: isSelected ? Colors.black : Colors.grey.shade50,
                                            borderRadius: BorderRadius.circular(12),
                                          ),
                                          child: Text(
                                            '$subitem',
                                            style: TextStyle(
                                              color: isSelected ? Colors.white : Colors.black87,
                                              fontFamily: isSelected ? 'Montserrat_600' : 'Montserrat_500',
                                              fontSize: 13,
                                            ),
                                          ),
                                        ),
                                      );
                                    }).toList(),
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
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
                            Text("Sync With", style: TextStyle(fontSize: 18.0, color: AppColors.black, fontFamily: "Montserrat_600")),
                            Text("Notebook", style: TextStyle(fontSize: 18.0, color: AppColors.black, fontFamily: "Montserrat_600")),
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
                            SizedBox(height: 16),
                            Text(
                              'Reason',
                              style: TextStyle(fontSize: 12.8, color: AppColors.black, fontFamily: "Montserrat_600"),
                            ),
                            SizedBox(height: 8),
                            TextField(
                              controller: _reasonController,
                              decoration: InputDecoration(
                                hintText: "Enter reason",
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                                contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                              ),
                              style: TextStyle(fontSize: 12.8, color: AppColors.black, fontFamily: "Montserrat_400"),
                            ),
                            SizedBox(height: 16),
                            Text(
                              'Description',
                              style: TextStyle(fontSize: 12.8, color: AppColors.black, fontFamily: "Montserrat_600"),
                            ),
                            SizedBox(height: 8),
                            TextField(
                              controller: _descriptionController,
                              maxLines: 4,
                              minLines: 1,
                              decoration: InputDecoration(
                                hintText: "Enter description",
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                                contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                              ),
                              style: TextStyle(fontSize: 12.8, color: AppColors.black, fontFamily: "Montserrat_400"),
                            ),
                            SizedBox(
                              height: 16,
                            ),
                            SizedBox(height: 8),
                            Text(
                              "Workspace",
                              style: TextStyle(fontSize: 12.8, color: AppColors.black, fontFamily: "Montserrat_600"),
                            ),
                            SizedBox(height: 8),
                            InkWell(
                              onTap: () => _showWorkspaceSwitcher(context, usernotebookslist),
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: Colors.grey.shade300),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.02),
                                      blurRadius: 8,
                                      offset: Offset(0, 2),
                                    )
                                  ],
                                ),
                                child: Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 20,
                                      backgroundColor: Colors.grey.shade100,
                                      child: Icon(Icons.book_outlined, color: Colors.black54, size: 20),
                                    ),
                                    SizedBox(width: 16),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            _notebook.isNotEmpty ? _notebook : "Select Notebook",
                                            style: TextStyle(
                                              fontFamily: "Montserrat_600",
                                              fontSize: 14,
                                              color: Colors.black87,
                                            ),
                                          ),
                                          SizedBox(height: 2),
                                          Text(
                                            _category.isNotEmpty ? _category : "Choose a workspace to sync",
                                            style: TextStyle(
                                              fontFamily: "Montserrat_500",
                                              fontSize: 12,
                                              color: Colors.grey.shade600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Icon(Icons.unfold_more, color: Colors.grey.shade400, size: 24),
                                  ],
                                ),
                              ),
                            ),
                            SizedBox(height: 32),
                            if (widget.isAlreadySynced)
                              Container(
                                margin: EdgeInsets.only(bottom: 16),
                                padding: EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: Colors.orange.shade50,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: Colors.orange.shade200),
                                ),
                                child: Row(
                                  children: [
                                    Icon(Icons.warning_amber_rounded, color: Colors.orange.shade700, size: 20),
                                    SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        "This split was already synced. Re-syncing will update the existing notebook entry with the latest split data.",
                                        style: TextStyle(fontSize: 12, color: Colors.orange.shade800, fontFamily: 'Montserrat_400'),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            Container(
                              margin: EdgeInsets.only(top: 8.0),
                              child: InkWell(
                                onTap: () async {
                                  if (widget.isAlreadySynced) {
                                    // Check if the notebook entry was manually edited since last sync
                                    bool isConflict = false;
                                    if (widget.existingSyncedUuid != null && widget.existingSyncedUuid!.isNotEmpty) {
                                      try {
                                        final userDoc = await FirebaseFirestore.instance
                                            .collection('users')
                                            .doc(FirebaseAuth.instance.currentUser?.uid.toString())
                                            .get();
                                        final List<dynamic> txns = userDoc.data()?['nkbs_transactions'] ?? [];
                                        final existing = txns.firstWhere(
                                          (e) => e['nkbs_transactionuuid'] == widget.existingSyncedUuid,
                                          orElse: () => null,
                                        );
                                        if (existing != null && existing['nkbs_manually_edited'] == true) {
                                          isConflict = true;
                                        }
                                      } catch (_) {}
                                    }

                                    if (isConflict) {
                                      // Conflict dialog: user edited the notebook entry manually
                                      final choice = await showDialog<String>(
                                        context: context,
                                        builder: (ctx) => AlertDialog(
                                          title: Text("Sync Conflict", style: TextStyle(fontFamily: 'Montserrat_600')),
                                          content: Text(
                                            "You manually edited this notebook entry after the last sync.\n\nWhat would you like to do?",
                                            style: TextStyle(fontFamily: 'Montserrat_400', fontSize: 14),
                                          ),
                                          actions: [
                                            TextButton(
                                              onPressed: () => Navigator.pop(ctx, 'cancel'),
                                              child: Text("Cancel", style: TextStyle(color: Colors.grey)),
                                            ),
                                            TextButton(
                                              onPressed: () => Navigator.pop(ctx, 'keep'),
                                              child: Text("Keep my edits", style: TextStyle(color: Colors.green, fontFamily: 'Montserrat_600')),
                                            ),
                                            TextButton(
                                              onPressed: () => Navigator.pop(ctx, 'overwrite'),
                                              child: Text("Use split data", style: TextStyle(color: Colors.red, fontFamily: 'Montserrat_600')),
                                            ),
                                          ],
                                        ),
                                      );
                                      if (choice == null || choice == 'cancel') return;
                                      if (choice == 'keep') {
                                        // Keep notebook, just mark the group activity as synced
                                        await synctransaction(keepNotebookVersion: true).then((ans) async {
                                          if (ans) {
                                            SnackbarUtils.AwesomeSnackBar(context: context, title: "Done!", message: "Marked as synced. Your notebook edits are preserved.", contentType: ContentType.success);
                                            Navigator.pop(context);
                                            Navigator.pop(context);
                                          }
                                        });
                                        return;
                                      }
                                      // choice == 'overwrite': fall through to normal sync below
                                    } else {
                                      // No conflict — just confirm the update
                                      final confirmed = await showDialog<bool>(
                                        context: context,
                                        builder: (ctx) => AlertDialog(
                                          title: Text("Re-sync?", style: TextStyle(fontFamily: 'Montserrat_600')),
                                          content: Text(
                                            "This will update the existing notebook entry with the latest split details.\n\nYour current notebook entry will be overwritten.\n\nProceed?",
                                            style: TextStyle(fontFamily: 'Montserrat_400', fontSize: 14),
                                          ),
                                          actions: [
                                            TextButton(
                                              onPressed: () => Navigator.pop(ctx, false),
                                              child: Text("Cancel", style: TextStyle(color: Colors.grey)),
                                            ),
                                            TextButton(
                                              onPressed: () => Navigator.pop(ctx, true),
                                              child: Text("Update", style: TextStyle(color: Colors.orange, fontFamily: 'Montserrat_600')),
                                            ),
                                          ],
                                        ),
                                      );
                                      if (confirmed != true) return;
                                    }
                                  }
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
                                      widget.isAlreadySynced ? 'Re-Sync' : 'Submit',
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

