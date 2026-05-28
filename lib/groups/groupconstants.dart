import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

final abandoned = ["🎃", "💸"];

dynamic repaycategory = {
  "name": "Repay",
  "emoji": "💸",
};

class Category {
  String name;
  String emoji;
  bool isSelected;

  Category({
    required this.name,
    required this.emoji,
    this.isSelected = false,
  });
  factory Category.fromMap(Map<String, dynamic> data) {
    return Category(
      name: data['name'] as String,
      emoji: data['icon'] as String,
    );
  }
  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'emoji': emoji,
      'isSelected': isSelected,
    };
  }
}

class Payer {
  String id;
  String name;
  bool isSelected;

  Payer({
    required this.id,
    required this.name,
    this.isSelected = false,
  });
  factory Payer.fromMap(Map<String, dynamic> data) {
    return Payer(
      id: data['id'] as String,
      name: data['name'] as String,
    );
  }
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'isSelected': isSelected,
    };
  }
}

class Equal {
  String id;
  String name;
  bool isSelected;

  Equal({
    required this.id,
    required this.name,
    this.isSelected = true,
  });

  factory Equal.fromMap(Map<String, dynamic> data) {
    return Equal(
      id: data['id'] as String,
      name: data['name'] as String,
    );
  }
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'isSelected': isSelected,
    };
  }
}

class Unequal {
  String id;
  String name;
  String amount;

  Unequal({
    required this.id,
    required this.name,
    this.amount = "0.0",
  });

  factory Unequal.fromMap(Map<String, dynamic> data) {
    return Unequal(
      id: data['id'] as String,
      name: data['name'] as String,
      amount: data['amount'] as String, // Include amount here
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'amount': amount,
    };
  }
}

Future<bool> generateDebtListFromTheListOfTransactions(String groupid) async {
  try {
    //  Firebase Transactions To maintain ACID properties
    await FirebaseFirestore.instance.runTransaction((transaction) async {
      DocumentSnapshot doc = await transaction.get(FirebaseFirestore.instance.collection('groups').doc(groupid));

      if (doc.exists) {
        final data = doc.data() as Map<String, dynamic>;

        List<dynamic> transactionsFromFireStore = data['sptx_groupsplittransactions'] ?? [];
        List<dynamic> groupMembersFromFireStore = data['sptx_groupmembers'] ?? [];
        int n = groupMembersFromFireStore.length;
        List<List<double>> matrix = List.generate(n, (i) => List.generate(n, (j) => 0.0));

        // matrix[Creditor][Debtor] = amount
        for (int i = 0; i < n; i++) {
          for (int j = 0; j < n; j++) {
            for (int k = 0; k < transactionsFromFireStore.length; k++) {
              if (i != j && groupMembersFromFireStore[i]['sptx_groupmemberuid'] == transactionsFromFireStore[k]['sptx_paykorecheuid'] && groupMembersFromFireStore[j]['sptx_groupmemberuid'] == transactionsFromFireStore[k]['sptx_returnkorbeuid']) {
                matrix[i][j] += double.parse(transactionsFromFireStore[k]['sptx_thistransactionamount'].toString());
              }
            }
          }
        }

        // Simplify mutual debts
        for (int i = 0; i < n; i++) {
          for (int j = 0; j < n; j++) {
            if (matrix[i][j] > 0 && matrix[j][i] > 0) {
              if (matrix[i][j] > matrix[j][i]) {
                matrix[i][j] -= matrix[j][i];
                matrix[j][i] = 0;
              } else {
                matrix[j][i] -= matrix[i][j];
                matrix[i][j] = 0;
              }
            }
          }
        }

        Map<String, double> balances = {};
        for (var member in groupMembersFromFireStore) {
          balances[member['sptx_groupmemberuid']] = 0.0;
        }

        List<dynamic> directDebtList = [];
        for (int i = 0; i < n; i++) {
          for (int j = 0; j < n; j++) {
            if (matrix[i][j] > 0) {
              double amount = double.parse(matrix[i][j].toStringAsFixed(2));
              var obj = {
                'sptx_transactionamount': amount,
                'sptx_paykorecheuid': groupMembersFromFireStore[i]['sptx_groupmemberuid'],
                'sptx_paykorecheusername': groupMembersFromFireStore[i]['sptx_groupmemberdisplayname'],
                'sptx_returnkorbeuid': groupMembersFromFireStore[j]['sptx_groupmemberuid'],
                'sptx_returnkorbeusername': groupMembersFromFireStore[j]['sptx_groupmemberdisplayname'],
              };
              directDebtList.add(obj);

              balances[groupMembersFromFireStore[i]['sptx_groupmemberuid']] = (balances[groupMembersFromFireStore[i]['sptx_groupmemberuid']] ?? 0.0) + amount;
              balances[groupMembersFromFireStore[j]['sptx_groupmemberuid']] = (balances[groupMembersFromFireStore[j]['sptx_groupmemberuid']] ?? 0.0) - amount;
            }
          }
        }

        List<Map<String, dynamic>> positiveBalances = [];
        List<Map<String, dynamic>> negativeBalances = [];

        balances.forEach((key, value) {
          if (value > 0.01) {
            positiveBalances.add({'uid': key, 'amount': value});
          } else if (value < -0.01) {
            negativeBalances.add({'uid': key, 'amount': -value});
          }
        });
        
        Map<String, String> uidToName = {};
        for (var member in groupMembersFromFireStore) {
          uidToName[member['sptx_groupmemberuid']] = member['sptx_groupmemberdisplayname'];
        }

        List<dynamic> optimisedDebtList = [];

        while (positiveBalances.isNotEmpty && negativeBalances.isNotEmpty) {
          var pos = positiveBalances.removeLast();
          var neg = negativeBalances.removeLast();

          double settledAmount = (pos['amount'] < neg['amount']) ? pos['amount'] : neg['amount'];
          double roundedSettledAmount = double.parse(settledAmount.toStringAsFixed(2));

          if (roundedSettledAmount > 0.00) {
            optimisedDebtList.add({
              'sptx_transactionamount': roundedSettledAmount,
              'sptx_paykorecheuid': pos['uid'],
              'sptx_paykorecheusername': uidToName[pos['uid']],
              'sptx_returnkorbeuid': neg['uid'],
              'sptx_returnkorbeusername': uidToName[neg['uid']],
            });
          }

          if (pos['amount'] - settledAmount > 0.01) {
            positiveBalances.add({'uid': pos['uid'], 'amount': pos['amount'] - settledAmount});
          }
          if (neg['amount'] - settledAmount > 0.01) {
            negativeBalances.add({'uid': neg['uid'], 'amount': neg['amount'] - settledAmount});
          }
        }

        transaction.update(FirebaseFirestore.instance.collection('groups').doc(groupid), {
          "sptx_directbalancingtransactions": directDebtList,
          "sptx_optimizedbalancingtransactions": optimisedDebtList,
        });
      } else {
        throw Exception('Document does not exist');
      }
    });

    return true;
  } catch (error) {
    return false;
  }
}

String revealNickName(String memberuid, String membername, List<dynamic> userNicknameList, bool showyou) {
  if (memberuid == FirebaseAuth.instance.currentUser?.uid.toString()) {
    return showyou ? "You" : membername;
  }

  if (userNicknameList.indexWhere((user) => user['sptx_nickuid'] == memberuid) != (-1)) {
    return userNicknameList[userNicknameList.indexWhere((user) => user['sptx_nickuid'] == memberuid)]['sptx_nickname'];
  }
  return membername;
}

String deltaString(dynamic rawDelta) {
  final double delta = rawDelta is num ? rawDelta.toDouble() : double.tryParse(rawDelta.toString()) ?? 0.0;

  if (delta == 0.0) {
    return "Settled";
  }

  return (delta > 0.0) ? "You are owed ₹ ${delta}" : "You owe ₹ ${delta.abs()}";
}

double getShare(dynamic splitmap) {
  if (splitmap[FirebaseAuth.instance.currentUser?.uid.toString()] != null) {
    return double.parse(splitmap[FirebaseAuth.instance.currentUser?.uid.toString()]);
  }
  return 0.0;
}

String involvedString(String paykorecheuid, String paykorechename, double amount, dynamic splitmap, String type) {
  if (type == "pay") {
    if (paykorecheuid == FirebaseAuth.instance.currentUser?.uid.toString()) {
      return ((amount - getShare(splitmap)) > 0.0) ? "You lent ₹ ${(amount - getShare(splitmap))}" : "Settled";
    }
    if (getShare(splitmap) > 0.0) {
      return "You owe $paykorechename ₹ ${getShare(splitmap)}";
    }

    return "You are not involved";
  } else {
    if (getShare(splitmap) > 0.0) {
      return "You repaid ₹ ${getShare(splitmap)}";
    } else {
      return "You are not involved";
    }
  }

  return "Settled";
}

String removeLastCharacterToGetFloorAmountUpto2DecimalPlaces(String str) {
  if (str.isNotEmpty) {
    return str.substring(0, str.length - 1);
  } else {
    return str;
  }
}

List<double> distributeAmount(double amount, int members) {
  double baseAmount = double.parse(removeLastCharacterToGetFloorAmountUpto2DecimalPlaces((amount / members).toStringAsFixed(3))); // Ensuring at least two decimal places

  List<double> distributionList = List.generate(members, (index) => baseAmount);

  double totalDistributed = baseAmount * members;
  double remainder = ((amount * 100.00) - (totalDistributed * 100.00)) / 100.00;
  int remaining = (remainder * 100).floor();

  List<int> randomList = List.generate(members, (index) => index + 1);
  randomList.shuffle(Random());

  for (int i = 0; i < remaining; i++) {
    distributionList[randomList[i]] += 0.01;
  }

  return distributionList;
}

