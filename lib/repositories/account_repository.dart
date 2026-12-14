import 'package:firebase_auth/firebase_auth.dart';
import 'cloud_repository.dart';

class AccountRepository {
  final FirebaseAuth auth;
  final CloudRepository cloud;
  AccountRepository({FirebaseAuth? auth, CloudRepository? cloud})
    : auth = auth ?? FirebaseAuth.instance,
      cloud = cloud ?? CloudRepository();

  User get user => auth.currentUser ?? (throw StateError('ログインしてください'));

  Future<void> rename(String name) async {
    if (name.trim().isEmpty) throw ArgumentError('表示名を入力してください');
    await user.updateDisplayName(name.trim());
    await user.reload();
  }

  Future<void> sendVerification() => user.sendEmailVerification();
  Future<void> resetPassword() =>
      auth.sendPasswordResetEmail(email: user.email!);

  Future<void> delete(String password) async {
    await user.reauthenticateWithCredential(
      EmailAuthProvider.credential(email: user.email!, password: password),
    );
    await cloud.call('deleteAccount', {});
    await auth.signOut();
  }
}
