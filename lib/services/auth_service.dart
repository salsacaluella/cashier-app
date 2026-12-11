import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  User? get currentUser => _auth.currentUser;

  Future<void> register({
    required String name,
    required String storeName,
    required String email,
    required String password,
  }) async {
    final cred = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    await cred.user!.updateDisplayName(name);
    await _db.collection('users').doc(cred.user!.uid).set({
      'name': name,
      'email': email,
      'storeName': storeName,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> login({required String email, required String password}) async {
    await _auth.signInWithEmailAndPassword(email: email, password: password);
  }

  /// Return false jika user membatalkan pop-up Google.
  Future<bool> signInWithGoogle() async {
    try {
      final cred = await _auth.signInWithProvider(GoogleAuthProvider());
      final user = cred.user!;
      if (cred.additionalUserInfo?.isNewUser ?? false) {
        await _db.collection('users').doc(user.uid).set({
          'name': user.displayName ?? '',
          'email': user.email ?? '',
          'storeName': '', // bisa diisi nanti di pengaturan toko
          'createdAt': FieldValue.serverTimestamp(),
        });
      }
      return true;
    } on FirebaseAuthException catch (e) {
      if (e.code.contains('cancel'))
        return false; // [Guessing] kode persisnya bisa beda
      rethrow;
    }
  }

    Stream<Map<String, dynamic>?> profileStream() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return const Stream.empty();
    return _db.collection('users').doc(uid).snapshots().map((s) => s.data());
  }

  Future<void> updateProfile({
    required String name,
    required String storeName,
  }) async {
    final user = _auth.currentUser!;
    await user.updateDisplayName(name);
    await _db.collection('users').doc(user.uid).set({
      'name': name,
      'storeName': storeName,
    }, SetOptions(merge: true));
  }
  
  Future<void> logout() => _auth.signOut();

  /// Ubah error Firebase jadi pesan Indonesia.
  static String errorMessage(Object e) {
    if (e is FirebaseAuthException) {
      switch (e.code) {
        case 'invalid-credential':
        case 'wrong-password':
        case 'user-not-found':
          return 'Email atau password salah.';
        case 'email-already-in-use':
          return 'Email sudah terdaftar.';
        case 'weak-password':
          return 'Password terlalu lemah (minimal 6 karakter).';
        case 'invalid-email':
          return 'Format email tidak valid.';
        case 'network-request-failed':
          return 'Tidak ada koneksi internet.';
        case 'too-many-requests':
          return 'Terlalu banyak percobaan. Coba lagi nanti.';
      }
      return 'Gagal: ${e.message ?? e.code}';
    }
    return 'Terjadi kesalahan: $e';
  }
}
