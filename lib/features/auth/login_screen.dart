import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../core/theme.dart';
import 'title_scene.dart';

String authErrorMessage(String code) => switch (code) {
  'invalid-email' => '이메일 형식이 올바르지 않습니다.',
  'invalid-credential' ||
  'wrong-password' ||
  'user-not-found' => '이메일 또는 비밀번호가 맞지 않습니다.',
  'email-already-in-use' => '이미 가입된 이메일입니다.',
  'weak-password' => '비밀번호는 6자 이상이어야 합니다.',
  'network-request-failed' => '네트워크 연결을 확인해 주세요.',
  _ => '로그인에 실패했습니다. 잠시 후 다시 시도해 주세요.',
};

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _signUp = false, _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final auth = FirebaseAuth.instance;
    final email = _email.text.trim(), password = _password.text;
    try {
      if (_signUp) {
        await auth.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
      } else {
        await auth.signInWithEmailAndPassword(email: email, password: password);
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) setState(() => _error = authErrorMessage(e.code));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF241C3A), pixelBg],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: AutofillGroup(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const TitleScene(),
                      const SizedBox(height: 28),
                      const Center(child: ExtrudedTitle('스터디 퀘스트')),
                      const SizedBox(height: 16),
                      const Text(
                        '공부로 성장하고, 전투로 확인하자',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: pixelDim),
                      ),
                      const SizedBox(height: 24),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: const BoxDecoration(
                          color: pixelPanel,
                          border: Border.fromBorderSide(
                            BorderSide(color: pixelLine, width: 2),
                          ),
                          boxShadow: pixelShadow,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            TextField(
                              controller: _email,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.next,
                              autofillHints: const [AutofillHints.email],
                              decoration: const InputDecoration(
                                labelText: '이메일',
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _password,
                              obscureText: true,
                              autofillHints: const [AutofillHints.password],
                              onSubmitted: (_) => _busy ? null : _submit(),
                              decoration: const InputDecoration(
                                labelText: '비밀번호',
                              ),
                            ),
                            if (_error != null) ...[
                              const SizedBox(height: 12),
                              Text(
                                _error!,
                                style: const TextStyle(color: pixelRed),
                                // Screen readers announce the failure.
                                semanticsLabel: '오류: $_error',
                              ),
                            ],
                            const SizedBox(height: 20),
                            FilledButton(
                              onPressed: _busy ? null : _submit,
                              child: Text(_signUp ? '가입하기' : '로그인'),
                            ),
                            TextButton(
                              onPressed: _busy
                                  ? null
                                  : () => setState(() {
                                      _signUp = !_signUp;
                                      _error = null;
                                    }),
                              child: Text(
                                _signUp ? '이미 계정이 있어요' : '처음이에요, 가입할게요',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
