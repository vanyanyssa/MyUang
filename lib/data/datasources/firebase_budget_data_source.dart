import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/config/firebase_bootstrap.dart';
import '../models/budget_model.dart';

/// Sumber data cloud Firestore untuk koleksi `users/{userId}/budgets`.
class FirebaseBudgetDataSource {
  FirebaseFirestore? _firestoreInstance;

  FirebaseBudgetDataSource({FirebaseFirestore? firestore})
      : _firestoreInstance = firestore;

  FirebaseFirestore get _db {
    if (!FirebaseBootstrap.isInitialized && _firestoreInstance == null) {
      throw StateError('Firebase Firestore belum diinisialisasi.');
    }
    return _firestoreInstance ??= FirebaseFirestore.instance;
  }

  CollectionReference<Map<String, dynamic>> _collection(String userId) {
    return _db.collection('users').doc(userId).collection('budgets');
  }

  Future<void> upsertBudget(String userId, BudgetModel budget) async {
    await _collection(userId)
        .doc(budget.id)
        .set(budget.toFirestore(), SetOptions(merge: true));
  }

  Future<void> softDeleteBudget(String userId, BudgetModel budget) async {
    await _collection(userId)
        .doc(budget.id)
        .set(budget.toFirestore(), SetOptions(merge: true));
  }

  Future<List<BudgetModel>> fetchAllBudgets(String userId) async {
    final snapshot = await _collection(userId).get();
    return snapshot.docs
        .map(
          (doc) => BudgetModel.fromFirestore(
            doc.data(),
            userId: userId,
            docId: doc.id,
          ),
        )
        .toList();
  }
}
