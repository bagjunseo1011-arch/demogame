import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../fx/pixel_fx.dart';
import '../auth/auth_providers.dart';
import 'user_profile.dart';

class CreateCharacterScreen extends StatefulWidget {
  const CreateCharacterScreen({super.key});

  @override
  State<CreateCharacterScreen> createState() => _CreateCharacterScreenState();
}

class _CreateCharacterScreenState extends State<CreateCharacterScreen> {
  String _look = heroLooks.first.id;
  bool _busy = false;
  String? _error;

  Future<void> _create() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final uid = FirebaseAuth.instance.currentUser!.uid;
      final doc = userDoc(uid);
      await FirebaseFirestore.instance.runTransaction((tx) async {
        if (!(await tx.get(doc)).exists) {
          tx.set(doc, UserProfile.newHero(_look).toMap());
        }
      });
      // The router moves on when the profile stream sees the new document.
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = '저장하지 못했습니다. 다시 시도해 주세요.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('캐릭터 만들기')),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) {
            final width = box.maxWidth.clamp(0.0, 420.0);
            return Center(
              child: SizedBox(
                width: width,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text('함께 공부할 기사를 골라 주세요.'),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          for (final look in heroLooks)
                            Expanded(child: _lookTile(look, width)),
                        ],
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        Text(_error!, style: const TextStyle(color: pixelRed)),
                      ],
                      const Spacer(),
                      FilledButton(
                        onPressed: _busy ? null : _create,
                        child: const Text('모험 시작'),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _lookTile(({String id, String label}) look, double width) {
    final selected = look.id == _look;
    return Semantics(
      button: true,
      selected: selected,
      label: look.label,
      child: InkWell(
        onTap: () => setState(() => _look = look.id),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 4),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: pixelPanel,
            border: Border.all(
              color: selected ? pixelGold : pixelLine,
              width: 2,
            ),
          ),
          child: Column(
            children: [
              PixelFx(
                name: 'hero_${look.id}_idle',
                artWidth: 64,
                artHeight: 72,
                scale: artScale(context, (width - 56) / 3, 64),
              ),
              const SizedBox(height: 8),
              ExcludeSemantics(child: Text(look.label)),
            ],
          ),
        ),
      ),
    );
  }
}
