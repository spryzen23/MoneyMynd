import re

def fix_specifysplit():
    path = r'd:\AndroidApplications\MoneyMynd\lib\groups\specifysplit.dart'
    with open(path, 'r', encoding='utf-8') as f:
        content = f.read()

    # Fix fetching logic
    target_fetch = """          for (int i = 0; i < groupMembersFromFireStore.length; i++) {
            DocumentSnapshot userDoc = await firebaseTransaction.get(FirebaseFirestore.instance.collection('users').doc(groupMembersFromFireStore[i]['sptx_groupmemberuid']));
            if (userDoc.exists) {
              final userData = userDoc.data() as Map<String, dynamic>;
              if (userData['sptx_groups'] == null || userData['sptx_activity'] == null) {
                throw Exception("Required data not present !!");
              }
              List<dynamic> individualGroupsData = userData['sptx_groups'];
              List<dynamic> individualActivityData = userData['sptx_activity'];
              individualGroupsList.add(individualGroupsData);
              individualActivityList.add(individualActivityData);
            } else {
              throw Exception("Unable to fetch certain user data");
            }
          }"""
    
    replace_fetch = """          for (int i = 0; i < groupMembersFromFireStore.length; i++) {
            if (groupMembersFromFireStore[i]['sptx_membertype'] == 'guest') {
              individualGroupsList.add(null);
              individualActivityList.add(null);
              continue;
            }
            DocumentSnapshot userDoc = await firebaseTransaction.get(FirebaseFirestore.instance.collection('users').doc(groupMembersFromFireStore[i]['sptx_groupmemberuid']));
            if (userDoc.exists) {
              final userData = userDoc.data() as Map<String, dynamic>;
              if (userData['sptx_groups'] == null || userData['sptx_activity'] == null) {
                throw Exception("Required data not present !!");
              }
              List<dynamic> individualGroupsData = userData['sptx_groups'];
              List<dynamic> individualActivityData = userData['sptx_activity'];
              individualGroupsList.add(individualGroupsData);
              individualActivityList.add(individualActivityData);
            } else {
              throw Exception("Unable to fetch certain user data");
            }
          }"""

    content = content.replace(target_fetch, replace_fetch)

    # Fix updating logic
    target_update = """          // Update each group member's activity and group delta
          for (int i = 0; i < groupMembersFromFireStore.length; i++) {
            double groupDelta = 0.0;
            individualActivityList[i].add(userActivityEntry);"""

    replace_update = """          // Update each group member's activity and group delta
          for (int i = 0; i < groupMembersFromFireStore.length; i++) {
            if (groupMembersFromFireStore[i]['sptx_membertype'] == 'guest') {
              continue;
            }
            double groupDelta = 0.0;
            individualActivityList[i].add(userActivityEntry);"""

    content = content.replace(target_update, replace_update)

    with open(path, 'w', encoding='utf-8') as f:
        f.write(content)


def fix_settlement_service():
    path = r'd:\AndroidApplications\MoneyMynd\lib\services\settlement_service.dart'
    with open(path, 'r', encoding='utf-8') as f:
        content = f.read()

    # Fix fetching logic
    target_fetch = """          for (int i = 0; i < groupMembersFromFireStore.length; i++) {
            DocumentSnapshot userDoc = await firebaseTransaction.get(
                FirebaseFirestore.instance
                    .collection('users')
                    .doc(groupMembersFromFireStore[i]['sptx_groupmemberuid']));
            if (userDoc.exists) {
              individualActivityList.add(
                  (userDoc.data() as Map<String, dynamic>)['sptx_activity'] ??
                      []);
            } else {
              throw Exception("Unable to fetch certain user data");
            }
          }"""

    replace_fetch = """          for (int i = 0; i < groupMembersFromFireStore.length; i++) {
            if (groupMembersFromFireStore[i]['sptx_membertype'] == 'guest') {
              individualActivityList.add(null);
              continue;
            }
            DocumentSnapshot userDoc = await firebaseTransaction.get(
                FirebaseFirestore.instance
                    .collection('users')
                    .doc(groupMembersFromFireStore[i]['sptx_groupmemberuid']));
            if (userDoc.exists) {
              individualActivityList.add(
                  (userDoc.data() as Map<String, dynamic>)['sptx_activity'] ??
                      []);
            } else {
              throw Exception("Unable to fetch certain user data");
            }
          }"""

    content = content.replace(target_fetch, replace_fetch)

    # Fix updating logic 1
    target_update1 = """          for (int i = 0; i < groupMembersFromFireStore.length; i++) {
            individualActivityList[i].add(userActivityEntry);
            firebaseTransaction.update(
                FirebaseFirestore.instance
                    .collection('users')
                    .doc(groupMembersFromFireStore[i]['sptx_groupmemberuid']),
                {"sptx_activity": individualActivityList[i]});
          }"""
          
    replace_update1 = """          for (int i = 0; i < groupMembersFromFireStore.length; i++) {
            if (groupMembersFromFireStore[i]['sptx_membertype'] == 'guest') {
              continue;
            }
            individualActivityList[i].add(userActivityEntry);
            firebaseTransaction.update(
                FirebaseFirestore.instance
                    .collection('users')
                    .doc(groupMembersFromFireStore[i]['sptx_groupmemberuid']),
                {"sptx_activity": individualActivityList[i]});
          }"""

    content = content.replace(target_update1, replace_update1)

    # Fix updating logic 2
    target_update2 = """          for (int i = 0; i < groupMembersFromFireStore.length; i++) {
            for (int j = 0; j < individualActivityList[i].length; j++) {
              if (individualActivityList[i][j]['sptx_groupsplitactivityid'] ==
                  activityRecord['sptx_groupsplitactivityid']) {
                individualActivityList[i][j]['sptx_status'] = "rejected";
                break;
              }
            }
            firebaseTransaction.update(
                FirebaseFirestore.instance
                    .collection('users')
                    .doc(groupMembersFromFireStore[i]['sptx_groupmemberuid']),
                {"sptx_activity": individualActivityList[i]});
          }"""

    replace_update2 = """          for (int i = 0; i < groupMembersFromFireStore.length; i++) {
            if (groupMembersFromFireStore[i]['sptx_membertype'] == 'guest') {
              continue;
            }
            for (int j = 0; j < individualActivityList[i].length; j++) {
              if (individualActivityList[i][j]['sptx_groupsplitactivityid'] ==
                  activityRecord['sptx_groupsplitactivityid']) {
                individualActivityList[i][j]['sptx_status'] = "rejected";
                break;
              }
            }
            firebaseTransaction.update(
                FirebaseFirestore.instance
                    .collection('users')
                    .doc(groupMembersFromFireStore[i]['sptx_groupmemberuid']),
                {"sptx_activity": individualActivityList[i]});
          }"""

    content = content.replace(target_update2, replace_update2)
    
    # Fix updating logic 3 (delete)
    target_update3 = """          for (int i = 0; i < groupMembersFromFireStore.length; i++) {
            individualActivityList[i].removeWhere((element) =>
                element['sptx_groupsplitactivityid'] ==
                activityRecord['sptx_groupsplitactivityid']);
            firebaseTransaction.update(
                FirebaseFirestore.instance
                    .collection('users')
                    .doc(groupMembersFromFireStore[i]['sptx_groupmemberuid']),
                {"sptx_activity": individualActivityList[i]});
          }"""
          
    replace_update3 = """          for (int i = 0; i < groupMembersFromFireStore.length; i++) {
            if (groupMembersFromFireStore[i]['sptx_membertype'] == 'guest') {
              continue;
            }
            individualActivityList[i].removeWhere((element) =>
                element['sptx_groupsplitactivityid'] ==
                activityRecord['sptx_groupsplitactivityid']);
            firebaseTransaction.update(
                FirebaseFirestore.instance
                    .collection('users')
                    .doc(groupMembersFromFireStore[i]['sptx_groupmemberuid']),
                {"sptx_activity": individualActivityList[i]});
          }"""

    content = content.replace(target_update3, replace_update3)
    
    # Accept settlement logic fetching delta
    target_fetch_delta = """          for (int i = 0; i < groupMembersFromFireStore.length; i++) {
            DocumentSnapshot userDoc = await firebaseTransaction.get(
                FirebaseFirestore.instance
                    .collection('users')
                    .doc(groupMembersFromFireStore[i]['sptx_groupmemberuid']));
            if (userDoc.exists) {
              final userData = userDoc.data() as Map<String, dynamic>;
              individualActivityList.add(userData['sptx_activity'] ?? []);
              individualGroupsList.add(userData['sptx_groups'] ?? []);
            } else {
              throw Exception("Unable to fetch certain user data");
            }
          }"""
          
    replace_fetch_delta = """          for (int i = 0; i < groupMembersFromFireStore.length; i++) {
            if (groupMembersFromFireStore[i]['sptx_membertype'] == 'guest') {
              individualActivityList.add(null);
              individualGroupsList.add(null);
              continue;
            }
            DocumentSnapshot userDoc = await firebaseTransaction.get(
                FirebaseFirestore.instance
                    .collection('users')
                    .doc(groupMembersFromFireStore[i]['sptx_groupmemberuid']));
            if (userDoc.exists) {
              final userData = userDoc.data() as Map<String, dynamic>;
              individualActivityList.add(userData['sptx_activity'] ?? []);
              individualGroupsList.add(userData['sptx_groups'] ?? []);
            } else {
              throw Exception("Unable to fetch certain user data");
            }
          }"""

    content = content.replace(target_fetch_delta, replace_fetch_delta)
    
    # Accept settlement logic updating delta
    target_update_delta = """          for (int i = 0; i < groupMembersFromFireStore.length; i++) {
            double groupDelta = 0.0;
            for (int j = 0; j < individualActivityList[i].length; j++) {
              if (individualActivityList[i][j]['sptx_groupsplitactivityid'] ==
                  activityRecord['sptx_groupsplitactivityid']) {
                individualActivityList[i][j]['sptx_status'] = "success";
                break;
              }
            }"""
            
    replace_update_delta = """          for (int i = 0; i < groupMembersFromFireStore.length; i++) {
            if (groupMembersFromFireStore[i]['sptx_membertype'] == 'guest') {
              continue;
            }
            double groupDelta = 0.0;
            for (int j = 0; j < individualActivityList[i].length; j++) {
              if (individualActivityList[i][j]['sptx_groupsplitactivityid'] ==
                  activityRecord['sptx_groupsplitactivityid']) {
                individualActivityList[i][j]['sptx_status'] = "success";
                break;
              }
            }"""

    content = content.replace(target_update_delta, replace_update_delta)

    with open(path, 'w', encoding='utf-8') as f:
        f.write(content)

fix_specifysplit()
fix_settlement_service()
print("Done")
