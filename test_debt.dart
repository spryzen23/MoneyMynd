import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Test Debt Optimization', () {
    List<Map<String, dynamic>> groupMembersFromFireStore = [
      {'sptx_groupmemberuid': 'A', 'uid': 'A', 'sptx_groupmemberdisplayname': 'Alice'},
      {'sptx_groupmemberuid': 'B', 'uid': 'B', 'sptx_groupmemberdisplayname': 'Bob'},
      {'sptx_groupmemberuid': 'C', 'uid': 'C', 'sptx_groupmemberdisplayname': 'Charlie'},
    ];
    
    // A paid 30 for A, B, C. So B owes A 10, C owes A 10.
    // In original terms: paykorecheuid (Creditor) = A. returnkorbeuid (Debtor) = B and C.
    List<Map<String, dynamic>> transactionsFromFireStore = [
      {'sptx_returnkorbeuid': 'B', 'sptx_paykorecheuid': 'A', 'sptx_thistransactionamount': '10'},
      {'sptx_returnkorbeuid': 'C', 'sptx_paykorecheuid': 'A', 'sptx_thistransactionamount': '10'},
      // C paid 10 for B. B owes C 10.
      {'sptx_returnkorbeuid': 'B', 'sptx_paykorecheuid': 'C', 'sptx_thistransactionamount': '10'},
    ];

    int n = groupMembersFromFireStore.length;
    List<List<double>> matrix = List.generate(n, (i) => List.generate(n, (j) => 0.0));

    for (int i = 0; i < n; i++) {
      for (int j = 0; j < n; j++) {
        for (int k = 0; k < transactionsFromFireStore.length; k++) {
          if (i != j && groupMembersFromFireStore[i]['sptx_groupmemberuid'] == transactionsFromFireStore[k]['sptx_returnkorbeuid'] && groupMembersFromFireStore[j]['sptx_groupmemberuid'] == transactionsFromFireStore[k]['sptx_paykorecheuid']) {
            matrix[j][i] += double.parse(transactionsFromFireStore[k]['sptx_thistransactionamount']);
          }
        }
      }
    }
    
    print("Initial matrix (row is Creditor, col is Debtor):");
    print(matrix);

    for (int i = 0; i < n; i++) {
      for (int j = 0; j < n; j++) {
        if (i != j) {
          if (matrix[i][j] > 0 && matrix[j][i] > 0) {
            if (matrix[i][j] > matrix[j][i]) {
              matrix[i][j] = matrix[i][j] - matrix[j][i];
              matrix[j][i] = 0;
            } else if (matrix[i][j] < matrix[j][i]) {
              matrix[j][i] = matrix[j][i] - matrix[i][j];
              matrix[i][j] = 0;
            } else {
              matrix[i][j] = 0;
              matrix[j][i] = 0;
            }
          }
        }
      }
    }

    Map<String, int> mp = {};
    for (int i = 0; i < n; i++) {
      mp[groupMembersFromFireStore[i]['sptx_groupmemberuid'] as String] = i;
    }

    for (int i = 0; i < n; i++) {
      for (int j = 0; j < n; j++) {
        for (int k = 0; k < n; k++) {
          if (i != j && i != k && j != k) {
            List<dynamic> debtList = [];
            for (int i2 = 0; i2 < n; i2++) {
              for (int j2 = 0; j2 < n; j2++) {
                if (i2 != j2 && matrix[i2][j2] > 0) {
                  var obj = {
                    'sptx_transactionamount': matrix[i2][j2],
                    'sptx_returnkorbeuid': groupMembersFromFireStore[i2]['sptx_groupmemberuid'],
                    'sptx_paykorecheuid': groupMembersFromFireStore[j2]['sptx_groupmemberuid'],
                  };
                  debtList.add(obj);
                }
              }
            }

            Map<String, double> balances = {'${groupMembersFromFireStore[i]['uid']}': 0, '${groupMembersFromFireStore[j]['uid']}': 0, '${groupMembersFromFireStore[k]['uid']}': 0};

            debtList.forEach((transi) {
              final double amount = transi['sptx_transactionamount'];
              balances[transi['sptx_returnkorbeuid']] = (balances[transi['sptx_returnkorbeuid']] ?? 0.0) + amount;
              balances[transi['sptx_paykorecheuid']] = (balances[transi['sptx_paykorecheuid']] ?? 0.0) - amount;
            });

            List<Map<String, dynamic>> positiveBalances = [];
            List<Map<String, dynamic>> negativeBalances = [];

            balances.forEach((key, value) {
              if (value > 0) {
                positiveBalances.add({'uid': key, 'amount': value});
              } else if (value < 0) {
                negativeBalances.add({'uid': key, 'amount': -value});
              }
            });

            List<Map<String, dynamic>> updatedTransactionsfor3 = [];

            while (positiveBalances.isNotEmpty && negativeBalances.isNotEmpty) {
              var pos = positiveBalances.removeLast();
              var neg = negativeBalances.removeLast();
              double settledAmount = (pos['amount'] < neg['amount']) ? pos['amount'] : neg['amount'];
              updatedTransactionsfor3.add({'from': neg['uid'], 'to': pos['uid'], 'amount': settledAmount});

              if (pos['amount'] > settledAmount) {
                positiveBalances.add({'uid': pos['uid'], 'amount': pos['amount'] - settledAmount});
              }
              if (neg['amount'] > settledAmount) {
                negativeBalances.add({'uid': neg['uid'], 'amount': neg['amount'] - settledAmount});
              }
            }

            matrix[i][j] = 0;
            matrix[j][i] = 0;
            matrix[i][k] = 0;
            matrix[k][i] = 0;
            matrix[j][k] = 0;
            matrix[k][j] = 0;

            for (int x = 0; x < updatedTransactionsfor3.length; x++) {
              matrix[mp[updatedTransactionsfor3[x]['from']]!][mp[updatedTransactionsfor3[x]['to']]!] = updatedTransactionsfor3[x]['amount'];
            }
          }
        }
      }
    }
    
    print("Final optimized matrix:");
    print(matrix);
  });
}
