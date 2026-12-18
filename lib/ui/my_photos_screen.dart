import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'photo_store.dart';
import 'theme.dart';
import 'widgets/game_widgets.dart';

/// Pick 6 photos from the gallery and name them. Returns [MyPhotos].
class MyPhotosScreen extends StatefulWidget {
  final MyPhotos initial;
  const MyPhotosScreen({super.key, required this.initial});

  @override
  State<MyPhotosScreen> createState() => _MyPhotosScreenState();
}

class _MyPhotosScreenState extends State<MyPhotosScreen> {
  final ImagePicker _picker = ImagePicker();
  late final Map<int, Uint8List> _images = Map.of(widget.initial.images);
  late final Map<int, String> _names = Map.of(widget.initial.names);
  bool _saving = false;

  Future<void> _pick(int i) async {
    final file = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 320,
      maxHeight: 320,
      imageQuality: 75,
    );
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    setState(() => _images[i] = bytes);
  }

  Future<void> _rename(int i) async {
    final controller = TextEditingController(text: _names[i] ?? '');
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Name for spot $i'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 14,
          decoration: const InputDecoration(hintText: 'e.g. Amma, Babai'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, controller.text.trim()),
              child: const Text('Save')),
        ],
      ),
    );
    if (result != null && result.isNotEmpty) {
      setState(() => _names[i] = result);
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final photos = MyPhotos(_images, _names);
    await PhotoStore.save(photos);
    if (!mounted) return;
    Navigator.pop(context, photos);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: kBackground),
        child: SafeArea(
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back_ios_new,
                        color: Colors.white),
                    onPressed: () => Navigator.pop(context),
                  ),
                  const Expanded(child: Text('📷  My Photos',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: GColors.turmeric,
                          fontSize: 20,
                          fontWeight: FontWeight.w900))),
                ],
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 4, 20, 12),
                child: Text(
                  'Pick 6 photos from your phone — family, friends, '
                  'anyone you like. Tap a spot to choose a photo, '
                  'tap ✏️ to give it a name.\n'
                  'Photos stay only on this phone.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white70, fontSize: 13),
                ),
              ),
              Expanded(
                child: GridView.count(
                  crossAxisCount: 3,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  mainAxisSpacing: 14,
                  crossAxisSpacing: 14,
                  childAspectRatio: 0.82,
                  children: [for (var i = 1; i <= 6; i++) _slot(i)],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: GoldButton(
                  label: _saving ? 'SAVING…' : 'SAVE MY BOARD',
                  icon: Icons.check_circle,
                  onPressed: _saving ? null : _save,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _slot(int i) {
    final img = _images[i];
    final colors = kOptionColors['$i']!;
    return GestureDetector(
      key: ValueKey('photo-slot-$i'),
      onTap: () => _pick(i),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: colors,
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
              color: img != null ? Colors.white : Colors.white38, width: 2),
        ),
        child: Column(
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: img != null
                    ? Image.memory(img,
                        fit: BoxFit.cover, width: double.infinity)
                    : Container(
                        color: Colors.black26,
                        child: const Center(
                          child: Icon(Icons.add_a_photo,
                              color: Colors.white, size: 32),
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: Text(
                    _names[i] ?? 'Photo $i',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 12),
                  ),
                ),
                GestureDetector(
                  onTap: () => _rename(i),
                  child: const Text('✏️', style: TextStyle(fontSize: 16)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
