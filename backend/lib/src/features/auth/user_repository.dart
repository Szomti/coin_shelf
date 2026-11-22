import 'package:postgres/postgres.dart';
import 'package:shared/shared.dart';

/// A user together with the stored password hash (internal, never serialized).
class UserRecord {
  /// Creates a record.
  const UserRecord(this.user, this.passwordHash);

  /// Public user data.
  final User user;

  /// bcrypt hash of the password.
  final String passwordHash;
}

/// Thrown by [UserRepository.create] when the email is already registered.
class DuplicateEmailException implements Exception {
  /// Creates the exception.
  const DuplicateEmailException();
}

/// Storage of users.
abstract class UserRepository {
  /// Finds a user by email, ignoring case.
  Future<UserRecord?> findByEmail(String email);

  /// Finds a user by id.
  Future<User?> findById(int id);

  /// Creates a user.
  ///
  /// Throws [DuplicateEmailException] if the email is taken (also when two
  /// requests race: the unique index decides).
  Future<User> create({
    required String email,
    required String passwordHash,
    required String displayName,
  });
}

/// PostgreSQL implementation of [UserRepository].
class PostgresUserRepository implements UserRepository {
  /// Creates a repository working on the given database session.
  PostgresUserRepository(this._session);

  final Session _session;

  static User _user(ResultRow row) => User(
    id: row[0] as int,
    email: row[1] as String,
    displayName: row[2] as String,
  );

  @override
  Future<UserRecord?> findByEmail(String email) async {
    final rows = await _session.execute(
      Sql.named(
        'SELECT id, email, display_name, password_hash FROM users '
        'WHERE lower(email) = lower(@email)',
      ),
      parameters: {'email': email},
    );
    if (rows.isEmpty) return null;
    return UserRecord(_user(rows.first), rows.first[3] as String);
  }

  @override
  Future<User?> findById(int id) async {
    final rows = await _session.execute(
      Sql.named('SELECT id, email, display_name FROM users WHERE id = @id'),
      parameters: {'id': id},
    );
    return rows.isEmpty ? null : _user(rows.first);
  }

  @override
  Future<User> create({
    required String email,
    required String passwordHash,
    required String displayName,
  }) async {
    try {
      final rows = await _session.execute(
        Sql.named(
          'INSERT INTO users (email, password_hash, display_name) '
          'VALUES (@email, @hash, @name) '
          'RETURNING id, email, display_name',
        ),
        parameters: {'email': email, 'hash': passwordHash, 'name': displayName},
      );
      return _user(rows.first);
    } on ServerException catch (e) {
      if (e.code == '23505') throw const DuplicateEmailException();
      rethrow;
    }
  }
}
