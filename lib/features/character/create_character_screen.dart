import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../auth/auth_providers.dart';
import 'hero_sprite.dart';
import 'user_profile.dart';

class CreateCharacterScreen extends StatefulWidget {
  const CreateCharacterScreen({super.key});

  @override
  State<CreateCharacterScreen> createState() => _CreateCharacterScreenState();
}

class _CreateCharacterScreenState extends State<CreateCharacterScreen> {
  final _name = TextEditingController();
  String _look = heroLooks.first.id;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = '이름을 입력해 주세요.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final uid = FirebaseAuth.instance.currentUser!.uid;
      final doc = userDoc(uid);
      await FirebaseFirestore.instance.runTransaction((tx) async {
        if (!(await tx.get(doc)).exists) {
          tx.set(doc, UserProfile.newHero(_look, name: name).toMap());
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
                  child: ListView(
                    children: [
                      TextField(
                        controller: _name,
                        maxLength: heroNameMax,
                        textInputAction: TextInputAction.done,
                        decoration: const InputDecoration(labelText: '이름'),
                      ),
                      const SizedBox(height: 8),
                      const Text('함께 공부할 캐릭터를 골라 주세요.'),
                      const SizedBox(height: 16),
                      GridView.count(
                        crossAxisCount: 2,
                        shrinkWrap: true,
                        childAspectRatio: 1.15,
                        physics: const NeverScrollableScrollPhysics(),
                        children: [for (final l in heroLooks) _lookTile(l)],
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        Text(_error!, style: const TextStyle(color: pixelRed)),
                      ],
                      const SizedBox(height: 16),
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

  Widget _lookTile(({String id, String label}) look) {
    final selected = look.id == _look;
    return Semantics(
      button: true,
      selected: selected,
      label: look.label,
      child: InkWell(
        onTap: () => setState(() => _look = look.id),
        child: Container(
          margin: const EdgeInsets.all(4),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: pixelPanel,
            border: Border.all(
              color: selected ? pixelGold : pixelLine,
              width: 2,
            ),
          ),
          child: Column(
            children: [
              HeroSprite(look.id, height: 96),
              const SizedBox(height: 8),
              ExcludeSemantics(child: Text(look.label)),
            ],
          ),
        ),
      ),
    );
  }
}
