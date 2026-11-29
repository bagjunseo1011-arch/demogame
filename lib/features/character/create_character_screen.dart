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
                        decoration: const InputDecoration(
                          labelText: '이름 (최대 $heroNameMax자)',
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text('함께 공부할 캐릭터를 골라 주세요.'),
                      const SizedBox(height: 16),
                      GridView.count(
                        crossAxisCount: 2,
                        shrinkWrap: true,
                        childAspectRatio: 1.05,
                        physics: const NeverScrollableScrollPhysics(),
                        children: [
                          for (final l in heroLooks)
                            _LookTile(
                              look: l,
                              selected: l.id == _look,
                              onTap: () => setState(() => _look = l.id),
                            ),
                        ],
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
}

/// A hero to choose: idles in its box; chosen, it rises a little and swings
/// its weapon once.
class _LookTile extends StatefulWidget {
  const _LookTile({
    required this.look,
    required this.selected,
    required this.onTap,
  });
  final ({String id, String label}) look;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_LookTile> createState() => _LookTileState();
}

class _LookTileState extends State<_LookTile> {
  bool _swinging = false;

  @override
  void didUpdateWidget(_LookTile old) {
    super.didUpdateWidget(old);
    if (widget.selected != old.selected) {
      _swinging = widget.selected && !MediaQuery.disableAnimationsOf(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;
    final anim = _swinging ? 'attack' : 'idle';
    return Semantics(
      button: true,
      selected: selected,
      label: widget.look.label,
      excludeSemantics: true,
      onTap: widget.onTap,
      child: InkWell(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 120),
          margin: EdgeInsets.fromLTRB(4, selected ? 0 : 4, 4, selected ? 8 : 4),
          decoration: BoxDecoration(
            color: pixelPanel,
            border: Border.all(
              color: selected ? pixelGold : pixelLine,
              width: selected ? 3 : 2,
            ),
            boxShadow: selected ? pixelShadow : null,
          ),
          child: LayoutBuilder(
            builder: (context, box) => Column(
              children: [
                Expanded(
                  child: ClipRect(
                    child: OverflowBox(
                      maxWidth: double.infinity,
                      maxHeight: double.infinity,
                      alignment: Alignment.bottomCenter,
                      child: PixelFx(
                        key: ValueKey(anim),
                        name: 'hero_${widget.look.id}_$anim',
                        artWidth: 130,
                        artHeight: 110,
                        origin: const Offset(60, 100),
                        scale: artScale(context, box.maxWidth, 100),
                        onDone: _swinging
                            ? () => setState(() => _swinging = false)
                            : null,
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    widget.look.label,
                    style: TextStyle(color: selected ? pixelGold : null),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
