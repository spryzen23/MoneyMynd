import 'package:cloud_firestore/cloud_firestore.dart';

class FirestoreService {
  // --- User ---
  static Future<Map<String, dynamic>?> getUser(String uid) async {
    final doc = await FirebaseFirestore.instance.collection('users').doc(uid).get();
    if (doc.exists) {
      return doc.data() as Map<String, dynamic>;
    }
    return null;
  }

  static Stream<DocumentSnapshot> watchUser(String uid) {
    return FirebaseFirestore.instance.collection('users').doc(uid).snapshots();
  }

  static Future<void> updateUser(String uid, Map<String, dynamic> data) async {
    await FirebaseFirestore.instance.collection('users').doc(uid).update(data);
  }

  // --- Groups ---
  static Future<Map<String, dynamic>?> getGroup(String groupId) async {
    final doc = await FirebaseFirestore.instance.collection('groups').doc(groupId).get();
    if (doc.exists) {
      return doc.data() as Map<String, dynamic>;
    }
    return null;
  }

  static Stream<DocumentSnapshot> watchGroup(String groupId) {
    return FirebaseFirestore.instance.collection('groups').doc(groupId).snapshots();
  }

  static Future<void> updateGroup(String groupId, Map<String, dynamic> data) async {
    await FirebaseFirestore.instance.collection('groups').doc(groupId).update(data);
  }

  // --- Guest Email Link Index ---
  static Future<void> upsertGuestLinkIndex(String emailHash, Map<String, dynamic> entry) async {
    final docRef = FirebaseFirestore.instance.collection('guest_link_index').doc(emailHash);
    
    await FirebaseFirestore.instance.runTransaction((transaction) async {
      final docSnapshot = await transaction.get(docRef);
      if (docSnapshot.exists) {
        List<dynamic> entries = (docSnapshot.data() as Map<String, dynamic>)['entries'] ?? [];
        bool exists = entries.any((e) => e['guestuid'] == entry['guestuid']);
        if (!exists) {
          entries.add(entry);
          transaction.update(docRef, {'entries': entries});
        }
      } else {
        transaction.set(docRef, {
          'entries': [entry]
        });
      }
    });
  }

  static Future<List<dynamic>> getGuestEntriesForEmail(String emailHash) async {
    final doc = await FirebaseFirestore.instance.collection('guest_link_index').doc(emailHash).get();
    if (doc.exists) {
      return (doc.data() as Map<String, dynamic>)['entries'] ?? [];
    }
    return [];
  }

  static Future<void> removeGuestEntryFromIndex(String emailHash, String guestUid) async {
    final docRef = FirebaseFirestore.instance.collection('guest_link_index').doc(emailHash);
    await FirebaseFirestore.instance.runTransaction((transaction) async {
      final docSnapshot = await transaction.get(docRef);
      if (docSnapshot.exists) {
        List<dynamic> entries = (docSnapshot.data() as Map<String, dynamic>)['entries'] ?? [];
        entries.removeWhere((e) => e['guestuid'] == guestUid);
        if (entries.isEmpty) {
          transaction.delete(docRef);
        } else {
          transaction.update(docRef, {'entries': entries});
        }
      }
    });
  }

  // --- Pending Merges (on User doc) ---
  static Future<List<dynamic>> getPendingMerges(String uid) async {
    final user = await getUser(uid);
    if (user != null) {
      return user['sptx_pendingmerges'] ?? [];
    }
    return [];
  }

  static Future<void> addPendingMerge(String uid, Map<String, dynamic> mergeEntry) async {
    await FirebaseFirestore.instance.runTransaction((transaction) async {
      final docRef = FirebaseFirestore.instance.collection('users').doc(uid);
      final docSnapshot = await transaction.get(docRef);
      if (docSnapshot.exists) {
        List<dynamic> merges = (docSnapshot.data() as Map<String, dynamic>)['sptx_pendingmerges'] ?? [];
        bool exists = merges.any((m) => m['sptx_guestuid'] == mergeEntry['sptx_guestuid']);
        if (!exists) {
          merges.add(mergeEntry);
          transaction.update(docRef, {'sptx_pendingmerges': merges});
        }
      }
    });
  }

  static Future<void> removePendingMerge(String uid, String guestUid) async {
     await FirebaseFirestore.instance.runTransaction((transaction) async {
      final docRef = FirebaseFirestore.instance.collection('users').doc(uid);
      final docSnapshot = await transaction.get(docRef);
      if (docSnapshot.exists) {
        List<dynamic> merges = (docSnapshot.data() as Map<String, dynamic>)['sptx_pendingmerges'] ?? [];
        merges.removeWhere((m) => m['sptx_guestuid'] == guestUid);
        transaction.update(docRef, {'sptx_pendingmerges': merges});
      }
    });
  }
}
