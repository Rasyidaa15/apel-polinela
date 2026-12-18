import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_text_field.dart';

class ForgotPasswordSheet extends StatefulWidget {
  const ForgotPasswordSheet({super.key});

  @override
  State<ForgotPasswordSheet> createState() => _ForgotPasswordSheetState();
}

class _ForgotPasswordSheetState extends State<ForgotPasswordSheet> {
  final _emailController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _isSuccess = false;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final authProvider = context.read<AuthProvider>();
    final success = await authProvider.sendPasswordReset(_emailController.text);

    if (mounted) {
      if (success) {
        setState(() {
          _isSuccess = true;
        });
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(authProvider.errorMessage ?? 'Gagal mengirim email reset.'),
            backgroundColor: AppConstants.statusAlphaColor,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();

    return Padding(
      padding: EdgeInsets.only(
        left: 24,
        right: 24,
        top: 24,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppConstants.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: AppConstants.space16),
            const Text(
              'Lupa Password',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppConstants.textDark,
              ),
            ),
            const SizedBox(height: AppConstants.space8),
            const Text(
              'Masukkan email resmi kampus Polinela Anda. Kami akan mengirimkan tautan untuk mengatur ulang password.',
              style: TextStyle(
                fontSize: 13,
                color: AppConstants.textMuted,
                height: 1.4,
              ),
            ),
            const SizedBox(height: AppConstants.space20),
            if (_isSuccess) ...[
              Container(
                padding: const EdgeInsets.all(AppConstants.space16),
                decoration: BoxDecoration(
                  color: AppConstants.primaryLight,
                  borderRadius: BorderRadius.circular(AppConstants.radius12),
                  border: Border.all(color: AppConstants.primary.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.check_circle, color: AppConstants.primary),
                    const SizedBox(width: AppConstants.space12),
                    Expanded(
                      child: Text(
                        'Tautan reset password berhasil dikirim ke ${_emailController.text}. Silakan periksa inbox/spam email Anda.',
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppConstants.primaryDark,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppConstants.space20),
              AppButton(
                text: 'Tutup',
                onPressed: () => Navigator.pop(context),
              ),
            ] else ...[
              AppTextField(
                label: 'Email Kampus',
                hint: 'nama@polinela.ac.id',
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                prefixIcon: Icons.email_outlined,
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Email tidak boleh kosong';
                  }
                  if (!val.contains('@')) {
                    return 'Format email tidak valid';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppConstants.space24),
              AppButton(
                text: 'Kirim Tautan Reset',
                isLoading: authProvider.isLoading,
                onPressed: _handleSubmit,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
