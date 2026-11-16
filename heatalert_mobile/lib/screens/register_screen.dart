import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'email_verification_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _fullNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _mobileController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _isLoading = false;
  String _selectedRole = 'Student';

  static const Color primaryRust = Color(0xFFC04000);
  static const Color creamBg = Color(0xFFFBF8F2);
  static const Color textDark = Color(0xFF1E1E1E);
  static const Color textMuted = Color(0xFF6B6661);
  static const Color inputBorderColor = Color(0xFFE2DDD5);
  static const Color cardSelectedBg = Color(0xFFFFEFE5);

  final List<String> _roles = [
    'Student',
    'Driver',
    'Vendor',
    'Construction worker',
  ];

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _mobileController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  static const String _emailRedirectUrl =
      'com.celsiusseven.heatalert://login-callback/';

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.redAccent),
    );
  }

  Future<void> _handleRegister() async {
    if (_isLoading) return;

    final fullName = _fullNameController.text.trim();
    final email = _emailController.text.trim();
    final mobile = _mobileController.text.trim();
    final password = _passwordController.text;

    if (fullName.isEmpty || email.isEmpty || mobile.isEmpty || password.isEmpty) {
      _showError('Please fill out all required fields.');
      return;
    }

    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      _showError('Enter a valid email address.');
      return;
    }

    if (!RegExp(r'^09[0-9]{9}$').hasMatch(mobile)) {
      _showError('Enter an 11-digit mobile number starting with 09.');
      return;
    }

    // Match the password policy enabled in Supabase Authentication.
    if (password.length < 8 ||
        !RegExp(r'[a-z]').hasMatch(password) ||
        !RegExp(r'[A-Z]').hasMatch(password) ||
        !RegExp(r'[0-9]').hasMatch(password) ||
        !RegExp(r'[^a-zA-Z0-9]').hasMatch(password)) {
      _showError(
        'Use 8+ characters with uppercase, lowercase, a number and a symbol.',
      );
      return;
    }

    // Email format alone cannot detect a non-existent inbox; let the user
    // review the address before an Auth user is created.
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Confirm your email'),
        content: Text(
          'We will send a verification link to:\n\n$email\n\n'
          'Please check the spelling before continuing.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Edit email'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Confirm & register'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;

    setState(() => _isLoading = true);

    try {
      final response = await Supabase.instance.client.auth.signUp(
        email: email,
        password: password,
        emailRedirectTo: _emailRedirectUrl,
        data: {
          'full_name': fullName,
          'mobile_number': mobile,
          // Retained for compatibility with the existing backend trigger.
          'role': _selectedRole,
        },
      );

      if (!mounted) return;

      if (response.user == null) {
        _showError('Registration could not be completed. Please try again.');
        return;
      }

      if (response.session == null) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => EmailVerificationScreen(email: email),
          ),
        );
      } else {
        // If email confirmation is disabled in the Supabase project.
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Account created and signed in successfully.'),
          ),
        );
        Navigator.pop(context);
      }
    } on AuthException catch (e) {
      if (!mounted) return;
      _showError(e.message);
    } catch (_) {
      if (!mounted) return;
      _showError('Registration failed. Please try again.');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: creamBg,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back_ios_new, size: 20, color: textDark),
                    onPressed: () => Navigator.pop(context),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: primaryRust,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.wb_sunny_outlined, color: Colors.white, size: 18),
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'HeatAlert',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: textDark),
                      ),
                    ],
                  ),
                  const SizedBox(width: 20),
                ],
              ),
              const SizedBox(height: 28),
              const Text(
                'Create account',
                style: TextStyle(fontSize: 32, fontWeight: FontWeight.w800, color: textDark),
              ),
              const SizedBox(height: 24),
              const Text('Full name', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: textDark)),
              const SizedBox(height: 8),
              TextField(
                controller: _fullNameController,
                decoration: _inputDecoration(hintText: 'Juan Dela Cruz'),
              ),
              const SizedBox(height: 18),
              const Text('Email address', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: textDark)),
              const SizedBox(height: 8),
              TextField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: _inputDecoration(hintText: 'you@example.com'),
              ),
              const SizedBox(height: 18),
              const Text('Mobile number', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: textDark)),
              const SizedBox(height: 8),
              TextField(
                controller: _mobileController,
                keyboardType: TextInputType.phone,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(11),
                ],
                decoration: _inputDecoration(hintText: '09XX XXX XXXX'),
              ),
              const SizedBox(height: 18),
              const Text('Password', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: textDark)),
              const SizedBox(height: 8),
              TextField(
                controller: _passwordController,
                obscureText: _obscurePassword,
                decoration: _inputDecoration(
                  hintText: 'Create a password',
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                      color: textMuted,
                    ),
                    onPressed: () {
                      setState(() {
                        _obscurePassword = !_obscurePassword;
                      });
                    },
                  ),
                ),
              ),
              const SizedBox(height: 6),
              const Text('8+ characters, uppercase, lowercase, number and symbol.', style: TextStyle(color: textMuted, fontSize: 12)),
              const SizedBox(height: 22),
              const Text('I am a...', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: textDark)),
              const SizedBox(height: 12),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _roles.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: 2.6,
                ),
                itemBuilder: (context, index) {
                  final role = _roles[index];
                  final isSelected = _selectedRole == role;

                  return InkWell(
                    onTap: () {
                      setState(() {
                        _selectedRole = role;
                      });
                    },
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      decoration: BoxDecoration(
                        color: isSelected ? cardSelectedBg : Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isSelected ? primaryRust : inputBorderColor,
                          width: isSelected ? 1.8 : 1.2,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (isSelected) ...[
                            const Icon(Icons.check, size: 18, color: primaryRust),
                            const SizedBox(width: 6),
                          ],
                          Flexible(
                            child: Text(
                              role,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: isSelected ? primaryRust : textDark,
                                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 28),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _handleRegister,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryRust,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          height: 24,
                          width: 24,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                        )
                      : const Text(
                          'Register',
                          style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700),
                        ),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('Already registered? ', style: TextStyle(color: textMuted, fontSize: 14)),
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: const Text(
                      'Log in',
                      style: TextStyle(color: primaryRust, fontWeight: FontWeight.w700, fontSize: 14),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration({required String hintText, Widget? suffixIcon}) {
    return InputDecoration(
      hintText: hintText,
      hintStyle: const TextStyle(color: textMuted, fontSize: 15),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: inputBorderColor, width: 1.2),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: primaryRust, width: 1.5),
      ),
    );
  }
}).hasMatch(email)) {
      _showError('Enter a valid email address.');
      return;
    }

    if (!RegExp(r'^09[0-9]{9}$').hasMatch(mobile)) {
      _showError('Enter an 11-digit mobile number starting with 09.');
      return;
    }

    // Match the password policy enabled in Supabase Authentication.
    if (password.length < 8 ||
        !RegExp(r'[a-z]').hasMatch(password) ||
        !RegExp(r'[A-Z]').hasMatch(password) ||
        !RegExp(r'[0-9]').hasMatch(password) ||
        !RegExp(r'[^a-zA-Z0-9]').hasMatch(password)) {
      _showError(
        'Use 8+ characters with uppercase, lowercase, a number and a symbol.',
      );
      return;
    }

    // Email format alone cannot detect a non-existent inbox; let the user
    // review the address before an Auth user is created.
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Confirm your email'),
        content: Text(
          'We will send a verification link to:\\n\\n$email\\n\\n'
          'Please check the spelling before continuing.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Edit email'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Confirm & register'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;

    setState(() => _isLoading = true);

    try {
      final response = await Supabase.instance.client.auth.signUp(
        email: email,
        password: password,
        emailRedirectTo: _emailRedirectUrl,
        data: {
          'full_name': fullName,
          'mobile_number': mobile,
          // Retained for compatibility with the existing backend trigger.
          'role': _selectedRole,
        },
      );

      if (!mounted) return;

      if (response.user == null) {
        _showError('Registration could not be completed. Please try again.');
        return;
      }

      if (response.session == null) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => EmailVerificationScreen(email: email),
          ),
        );
      } else {
        // If email confirmation is disabled in the Supabase project.
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Account created and signed in successfully.'),
          ),
        );
        Navigator.pop(context);
      }
    } on AuthException catch (e) {
      if (!mounted) return;
      _showError(e.message);
    } catch (_) {
      if (!mounted) return;
      _showError('Registration failed. Please try again.');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: creamBg,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back_ios_new, size: 20, color: textDark),
                    onPressed: () => Navigator.pop(context),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: primaryRust,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.wb_sunny_outlined, color: Colors.white, size: 18),
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'HeatAlert',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: textDark),
                      ),
                    ],
                  ),
                  const SizedBox(width: 20),
                ],
              ),
              const SizedBox(height: 28),
              const Text(
                'Create account',
                style: TextStyle(fontSize: 32, fontWeight: FontWeight.w800, color: textDark),
              ),
              const SizedBox(height: 24),
              const Text('Full name', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: textDark)),
              const SizedBox(height: 8),
              TextField(
                controller: _fullNameController,
                decoration: _inputDecoration(hintText: 'Juan Dela Cruz'),
              ),
              const SizedBox(height: 18),
              const Text('Email address', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: textDark)),
              const SizedBox(height: 8),
              TextField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: _inputDecoration(hintText: 'you@example.com'),
              ),
              const SizedBox(height: 18),
              const Text('Mobile number', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: textDark)),
              const SizedBox(height: 8),
              TextField(
                controller: _mobileController,
                keyboardType: TextInputType.phone,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(11),
                ],
                decoration: _inputDecoration(hintText: '09XX XXX XXXX'),
              ),
              const SizedBox(height: 18),
              const Text('Password', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: textDark)),
              const SizedBox(height: 8),
              TextField(
                controller: _passwordController,
                obscureText: _obscurePassword,
                decoration: _inputDecoration(
                  hintText: 'Create a password',
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                      color: textMuted,
                    ),
                    onPressed: () {
                      setState(() {
                        _obscurePassword = !_obscurePassword;
                      });
                    },
                  ),
                ),
              ),
              const SizedBox(height: 6),
              const Text('8+ characters, uppercase, lowercase, number and symbol.', style: TextStyle(color: textMuted, fontSize: 12)),
              const SizedBox(height: 22),
              const Text('I am a...', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: textDark)),
              const SizedBox(height: 12),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _roles.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: 2.6,
                ),
                itemBuilder: (context, index) {
                  final role = _roles[index];
                  final isSelected = _selectedRole == role;

                  return InkWell(
                    onTap: () {
                      setState(() {
                        _selectedRole = role;
                      });
                    },
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      decoration: BoxDecoration(
                        color: isSelected ? cardSelectedBg : Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isSelected ? primaryRust : inputBorderColor,
                          width: isSelected ? 1.8 : 1.2,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (isSelected) ...[
                            const Icon(Icons.check, size: 18, color: primaryRust),
                            const SizedBox(width: 6),
                          ],
                          Flexible(
                            child: Text(
                              role,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: isSelected ? primaryRust : textDark,
                                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 28),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _handleRegister,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryRust,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          height: 24,
                          width: 24,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                        )
                      : const Text(
                          'Register',
                          style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700),
                        ),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('Already registered? ', style: TextStyle(color: textMuted, fontSize: 14)),
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: const Text(
                      'Log in',
                      style: TextStyle(color: primaryRust, fontWeight: FontWeight.w700, fontSize: 14),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration({required String hintText, Widget? suffixIcon}) {
    return InputDecoration(
      hintText: hintText,
      hintStyle: const TextStyle(color: textMuted, fontSize: 15),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: inputBorderColor, width: 1.2),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: primaryRust, width: 1.5),
      ),
    );
  }
}