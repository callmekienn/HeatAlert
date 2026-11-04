class MockUser {
  final String fullName;
  final String email;
  final String mobileNumber;
  final String password;
  final String role;

  MockUser({
    required this.fullName,
    required this.email,
    required this.mobileNumber,
    required this.password,
    required this.role,
  });
}

class MockAuthService {
  // Tiyaking may hayagang type na List<MockUser>
  static final List<MockUser> _registeredUsers = <MockUser>[
    MockUser(
      fullName: 'Juan Dela Cruz',
      email: 'test@example.com',
      mobileNumber: '09123456789',
      password: 'password123',
      role: 'Student',
    ),
  ];

  static MockUser? currentUser;

  static Future<bool> register({
    required String fullName,
    required String email,
    required String mobileNumber,
    required String password,
    required String role,
  }) async {
    await Future.delayed(const Duration(milliseconds: 600));

    final exists = _registeredUsers.any(
      (MockUser u) => u.email.toLowerCase() == email.toLowerCase(),
    );
    if (exists) {
      throw Exception('An account with this email already exists.');
    }

    _registeredUsers.add(
      MockUser(
        fullName: fullName,
        email: email,
        mobileNumber: mobileNumber,
        password: password,
        role: role,
      ),
    );
    return true;
  }

  static Future<MockUser> login({
    required String email,
    required String password,
  }) async {
    await Future.delayed(const Duration(milliseconds: 600));

    final userIndex = _registeredUsers.indexWhere(
      (MockUser u) => u.email.toLowerCase() == email.toLowerCase(),
    );

    if (userIndex == -1) {
      throw Exception('No account found. Please create an account first.');
    }

    final user = _registeredUsers[userIndex];
    if (user.password != password) {
      throw Exception('Incorrect password. Please try again.');
    }

    currentUser = user;
    return user;
  }
}