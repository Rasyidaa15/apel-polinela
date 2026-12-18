import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../providers/auth_provider.dart';
import '../../services/auth_service.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_text_field.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _namaController = TextEditingController();
  final _nidnController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  String? _selectedJurusan;

  @override
  void dispose() {
    _namaController.dispose();
    _nidnController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _handleRegister() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    if (_selectedJurusan == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Silakan pilih jurusan terlebih dahulu'),
          backgroundColor: AppConstants.statusAlphaColor,
        ),
      );
      return;
    }

    // Verify campus email domain explicitly on client
    final email = _emailController.text.trim();
    if (!AuthService.isCampusEmail(email)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Hanya email dengan domain resmi @${AppConstants.allowedEmailDomain} yang diizinkan untuk registrasi dosen.',
          ),
          backgroundColor: AppConstants.statusAlphaColor,
        ),
      );
      return;
    }

    final authProvider = context.read<AuthProvider>();
    final messenger = ScaffoldMessenger.of(context);

    final success = await authProvider.signUp(
      nama: _namaController.text,
      nidnNip: _nidnController.text,
      jurusan: _selectedJurusan!,
      email: email,
      password: _passwordController.text,
    );

    if (!mounted) return;

    if (success) {
      context.go('/login');
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Registrasi berhasil, silakan login'),
          backgroundColor: AppConstants.statusHadirColor,
        ),
      );
    } else {
      if (authProvider.errorMessage != null) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(authProvider.errorMessage!),
            backgroundColor: AppConstants.statusAlphaColor,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();

    return Scaffold(
      backgroundColor: AppConstants.surface,
      appBar: AppBar(
        title: const Text('Registrasi Dosen'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Daftar Akun Dosen',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: AppConstants.textDark,
                  ),
                ),
                const SizedBox(height: AppConstants.space4),
                const Text(
                  'Lengkapi data diri Anda untuk pendaftaran akun presensi apel Polinela.',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppConstants.textMuted,
                  ),
                ),
                const SizedBox(height: AppConstants.space24),

                // Nama Lengkap
                AppTextField(
                  label: 'Nama Lengkap (dengan gelar)',
                  hint: 'Dr. Ir. Budi Santoso, M.T.',
                  controller: _namaController,
                  prefixIcon: Icons.person_outline,
                  validator: (val) {
                    if (val == null || val.trim().isEmpty) {
                      return 'Nama lengkap tidak boleh kosong';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: AppConstants.space16),

                // NIDN / NIP
                AppTextField(
                  label: 'NIDN / NIP',
                  hint: 'Contoh: 0012058001 / 19800512...',
                  controller: _nidnController,
                  keyboardType: TextInputType.number,
                  prefixIcon: Icons.badge_outlined,
                  validator: (val) {
                    if (val == null || val.trim().isEmpty) {
                      return 'NIDN/NIP tidak boleh kosong';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: AppConstants.space16),

                // Jurusan Dropdown
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Jurusan',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppConstants.textDark,
                      ),
                    ),
                    const SizedBox(height: AppConstants.space8),
                    DropdownButtonFormField<String>(
                      initialValue: _selectedJurusan,
                      decoration: const InputDecoration(
                        hintText: 'Pilih Jurusan',
                        prefixIcon: Icon(
                          Icons.account_balance_outlined,
                          size: 20,
                          color: AppConstants.textMuted,
                        ),
                      ),
                      items: AppConstants.listJurusan.map((jurusan) {
                        return DropdownMenuItem<String>(
                          value: jurusan,
                          child: Text(
                            jurusan,
                            style: const TextStyle(fontSize: 13),
                          ),
                        );
                      }).toList(),
                      onChanged: (val) {
                        setState(() {
                          _selectedJurusan = val;
                        });
                      },
                      validator: (val) {
                        if (val == null || val.isEmpty) {
                          return 'Silakan pilih jurusan';
                        }
                        return null;
                      },
                    ),
                  ],
                ),
                const SizedBox(height: AppConstants.space16),

                // Email Kampus
                AppTextField(
                  label: 'Email Kampus',
                  hint: 'nama@polinela.ac.id',
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  prefixIcon: Icons.email_outlined,
                  helperText:
                      'Wajib menggunakan email berakhiran @${AppConstants.allowedEmailDomain}',
                  validator: (val) {
                    if (val == null || val.trim().isEmpty) {
                      return 'Email kampus tidak boleh kosong';
                    }
                    if (!val.contains('@')) {
                      return 'Format email tidak valid';
                    }
                    if (!AuthService.isCampusEmail(val)) {
                      return 'Hanya domain @${AppConstants.allowedEmailDomain} yang diizinkan';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: AppConstants.space16),

                // Password
                AppTextField(
                  label: 'Password',
                  hint: 'Minimal 6 karakter',
                  controller: _passwordController,
                  isPassword: true,
                  prefixIcon: Icons.lock_outline,
                  validator: (val) {
                    if (val == null || val.isEmpty) {
                      return 'Password tidak boleh kosong';
                    }
                    if (val.length < 6) {
                      return 'Password minimal 6 karakter';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: AppConstants.space16),

                // Confirm Password
                AppTextField(
                  label: 'Konfirmasi Password',
                  hint: 'Ulangi password',
                  controller: _confirmPasswordController,
                  isPassword: true,
                  prefixIcon: Icons.lock_clock_outlined,
                  validator: (val) {
                    if (val == null || val.isEmpty) {
                      return 'Konfirmasi password tidak boleh kosong';
                    }
                    if (val != _passwordController.text) {
                      return 'Konfirmasi password tidak cocok';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: AppConstants.space28),

                // Register Button
                AppButton(
                  text: 'Daftar Sekarang',
                  isLoading: authProvider.isLoading,
                  onPressed: _handleRegister,
                ),
                const SizedBox(height: AppConstants.space24),

                // Back to login
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text(
                      'Sudah memiliki akun? ',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppConstants.textMuted,
                      ),
                    ),
                    GestureDetector(
                      onTap: () => context.pop(),
                      child: const Text(
                        'Masuk',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: AppConstants.primary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppConstants.space20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
