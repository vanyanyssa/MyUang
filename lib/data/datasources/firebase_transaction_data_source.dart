import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/config/firebase_bootstrap.dart';
import '../models/transaction_model.dart';

/// Sumber data cloud Firestore untuk koleksi `users/{userId}/transactions`.
class FirebaseTransactionDataSource {
  FirebaseFirestore? _firestoreInstance;

  FirebaseTransactionDataSource({FirebaseFirestore? firestore})
      : _firestoreInstance = firestore;

  FirebaseFirestore get _db {
    if (!FirebaseBootstrap.isInitialized && _firestoreInstance == null) {
      throw StateError('Firebase Firestore belum diinisialisasi.');
    }
    return _firestoreInstance ??= FirebaseFirestore.instance;
  }

  CollectionReference<Map<String, dynamic>> _collection(String userId) {
    return _db.collection('users').doc(userId).collection('transactions');
  }

  Future<void> upsertTransaction(
    String userId,
    TransactionModel transaction,
  ) async {
    await _collection(userId)
        .doc(transaction.id)
        .set(transaction.toFirestore(), SetOptions(merge: true));
  }

  Future<void> softDeleteTransaction(
    String userId,
    TransactionModel transaction,
  ) async {
    await _collection(userId).doc(transaction.id).set(
      transaction.toFirestore(),
      SetOptions(merge: true),
    );
  }

  Future<List<TransactionModel>> fetchAllTransactions(String userId) async {
    final snapshot = await _collection(userId).get();
    return snapshot.docs
        .map(
          (doc) => TransactionModel.fromFirestore(
            doc.data(),
            userId: userId,
            docId: doc.id,
          ),
        )
        .toList();
  }
}
