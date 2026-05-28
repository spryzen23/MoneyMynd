import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:moneymynd/services/firestore_service.dart';
import 'package:moneymynd/groups/groupconstants.dart';
import 'package:moneymynd/services/firestore_service.dart';

class GuestMergeService {
  static Future<bool> mergeGuestIntoUser({
    required String realUid,
    required String guestUid,
    required String groupId,
    required String emailHash,
  }) async {
    String realDisplayName = "";
    try {
      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final groupDocRef = FirebaseFirestore.instance.collection('groups').doc(groupId);
        final groupDoc = await transaction.get(groupDocRef);
        
        if (!groupDoc.exists) {
          throw Exception("Group not found");
        }

        final data = groupDoc.data() as Map<String, dynamic>;
        
        List<dynamic> members = data['sptx_groupmembers'] ?? [];
        List<dynamic> transactions = data['sptx_groupsplittransactions'] ?? [];
        List<dynamic> activities = data['sptx_groupactivity'] ?? [];

        // 1. Update Members
        bool foundGuest = false;
        
        // Fetch real user data to get display name
        final realUserDoc = await transaction.get(FirebaseFirestore.instance.collection('users').doc(realUid));
        if (!realUserDoc.exists) throw Exception("Real user not found");
        final realUserData = realUserDoc.data() as Map<String, dynamic>;
        realDisplayName = realUserData['auth_displayname'] ?? "User";
        
        bool realUserAlreadyInGroup = members.any((m) => m['sptx_groupmemberuid'] == realUid);

        if (realUserAlreadyInGroup) {
           members.removeWhere((m) => m['sptx_groupmemberuid'] == guestUid);
        } else {
            for (var m in members) {
              if (m['sptx_groupmemberuid'] == guestUid) {
                m['sptx_groupmemberuid'] = realUid;
                m['sptx_groupmemberdisplayname'] = realDisplayName;
                m['sptx_membertype'] = "member";
                m['sptx_groupuserlevel'] = "member";
                m['sptx_isresolved'] = true;
                foundGuest = true;
                break;
              }
            }
        }
        
        // 2. Update Transactions
        for (var t in transactions) {
          if (t['sptx_paykorecheuid'] == guestUid) {
            t['sptx_paykorecheuid'] = realUid;
            t['sptx_paykorechename'] = realDisplayName;
          }
          if (t['sptx_returnkorbeuid'] == guestUid) {
            t['sptx_returnkorbeuid'] = realUid;
            t['sptx_returnkorbename'] = realDisplayName;
          }
        }

        // 3. Update Activity
        for (var act in activities) {
          if (act['sptx_paykorecheuid'] == guestUid) {
            act['sptx_paykorecheuid'] = realUid;
            act['sptx_paykorechename'] = realDisplayName;
          }
          if (act['sptx_returnkorbeuid'] == guestUid) {
            act['sptx_returnkorbeuid'] = realUid;
            act['sptx_returnkorbename'] = realDisplayName;
          }
          
          if (act['sptx_splitmap'] != null) {
            var splitmap = act['sptx_splitmap'];
            if (splitmap.containsKey(guestUid)) {
              var val = splitmap[guestUid];
              splitmap.remove(guestUid);
              
              if (splitmap.containsKey(realUid)) {
                  splitmap[realUid] = (double.parse(splitmap[realUid].toString()) + double.parse(val.toString())).toString();
              } else {
                  splitmap[realUid] = val;
              }
            }
          }

          if (act['sptx_splithistory'] != null) {
             for (var hist in act['sptx_splithistory']) {
                if (hist['sptx_paykorecheuid'] == guestUid) {
                  hist['sptx_paykorecheuid'] = realUid;
                  hist['sptx_paykorechename'] = realDisplayName;
                }
                if (hist['sptx_splitsellementlist'] != null) {
                   for (var stl in hist['sptx_splitsellementlist']) {
                       if (stl['sptx_returnkorbeuid'] == guestUid) {
                          stl['sptx_returnkorbeuid'] = realUid;
                          stl['sptx_returnkorbename'] = realDisplayName;
                       }
                   }
                }
             }
          }
        }

        // 4. Add group to real user if needed
        List<dynamic> realUserGroups = realUserData['sptx_groups'] ?? [];
        if (!realUserAlreadyInGroup) {
           realUserGroups.add({
             'sptx_groupuid': groupId,
             'sptx_groupname': data['sptx_groupname'],
             'sptx_groupdelta': 0.0,
             'sptx_status': 'active',
           });
        }

        List<dynamic> realUserActivity = [];
        for (var act in activities) {
           bool involved = false;
           if (act['sptx_paykorecheuid'] == realUid || act['sptx_returnkorbeuid'] == realUid) {
               involved = true;
           } else if (act['sptx_splitmap'] != null && act['sptx_splitmap'].containsKey(realUid)) {
               involved = true;
           }
           if (involved) {
              realUserActivity.add(act);
           }
        }

        transaction.update(groupDocRef, {
          'sptx_groupmembers': members,
          'sptx_groupsplittransactions': transactions,
          'sptx_groupactivity': activities,
        });

        List<dynamic> pending = realUserData['sptx_pendingmerges'] ?? [];
        pending.removeWhere((p) => p['sptx_guestuid'] == guestUid);

        transaction.update(FirebaseFirestore.instance.collection('users').doc(realUid), {
           'sptx_groups': realUserGroups,
           'sptx_activity': realUserActivity,
           'sptx_pendingmerges': pending,
        });
      });

      // Update transactions subcollection
      final transactionsSnapshot = await FirebaseFirestore.instance.collection('groups').doc(groupId).collection('transactions').get();
      WriteBatch batch = FirebaseFirestore.instance.batch();
      for (var doc in transactionsSnapshot.docs) {
        var tData = doc.data();
        bool needsUpdate = false;
        
        if (tData['sptx_paykorecheuid'] == guestUid) {
          tData['sptx_paykorecheuid'] = realUid;
          tData['sptx_paykorechename'] = realDisplayName;
          needsUpdate = true;
        }
        if (tData['sptx_returnkorbeuid'] == guestUid) {
          tData['sptx_returnkorbeuid'] = realUid;
          tData['sptx_returnkorbename'] = realDisplayName;
          needsUpdate = true;
        }
        
        if (tData['sptx_splitmap'] != null) {
            var splitmap = Map<String, dynamic>.from(tData['sptx_splitmap']);
            if (splitmap.containsKey(guestUid)) {
              var val = splitmap[guestUid];
              splitmap.remove(guestUid);
              
              if (splitmap.containsKey(realUid)) {
                  splitmap[realUid] = (double.parse(splitmap[realUid].toString()) + double.parse(val.toString())).toString();
              } else {
                  splitmap[realUid] = val;
              }
              tData['sptx_splitmap'] = splitmap;
              needsUpdate = true;
            }
        }

        if (tData['sptx_splithistory'] != null) {
           List<dynamic> history = List.from(tData['sptx_splithistory']);
           for (var hist in history) {
              if (hist['sptx_paykorecheuid'] == guestUid) {
                hist['sptx_paykorecheuid'] = realUid;
                hist['sptx_paykorechename'] = realDisplayName;
                needsUpdate = true;
              }
              if (hist['sptx_splitsellementlist'] != null) {
                 List<dynamic> settlements = List.from(hist['sptx_splitsellementlist']);
                 for (var stl in settlements) {
                    if (stl['sptx_returnkorbeuid'] == guestUid) {
                       stl['sptx_returnkorbeuid'] = realUid;
                       stl['sptx_returnkorbename'] = realDisplayName;
                       needsUpdate = true;
                    }
                 }
                 hist['sptx_splitsellementlist'] = settlements;
              }
           }
           tData['sptx_splithistory'] = history;
        }

        if (needsUpdate) {
           batch.update(doc.reference, tData);
        }
      }
      await batch.commit();

      await generateDebtListFromTheListOfTransactions(groupId);
      await FirestoreService.removeGuestEntryFromIndex(emailHash, guestUid);

      return true;
    } catch (e) {
      print("Merge error: $e");
      return false;
    }
  }
}
