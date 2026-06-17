import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/cupertino.dart';
class ParentProvider extends ChangeNotifier {
  bool loading = true;
  String? error;

  Map<String, dynamic>? parentData;
  List<Map<String, dynamic>> children = [];

  Future<void> loadParent() async {
    try {
      loading = true;
      error = null;
      notifyListeners();

      final uid = FirebaseAuth.instance.currentUser!.uid;

      final parentSnap = await FirebaseFirestore.instance
          .collection('parent_details')
          .doc(uid)
          .get();

      if (!parentSnap.exists) {
        throw Exception("Parent profile not found");
      }

      parentData = parentSnap.data();

      final List<dynamic> childIds =
      List.from(parentData?['children'] ?? []);

      if (childIds.isNotEmpty) {
        final childSnaps = await Future.wait(
          childIds.map(
                (id) => FirebaseFirestore.instance
                .collection('child_details')
                .doc(id)
                .get(),
          ),
        );

        children = childSnaps
            .where((doc) => doc.exists)
            .map((doc) => doc.data()!)
            .toList();
      } else {
        children = [];
      }
    } catch (e) {
      error = e.toString();
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  /// 🔄 Call this when you want fresh data
  Future<void> refresh() async {
    parentData = null;
    children = [];
    await loadParent();
  }
}
