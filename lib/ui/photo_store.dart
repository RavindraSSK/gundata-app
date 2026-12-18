import 'dart:convert';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

import 'board_themes.dart';

/// The player's own 6 photos + names. Stored only on this phone.
class MyPhotos {
  final Map<int, Uint8List> images;
  final Map<int, String> names;

  const MyPhotos(this.images, this.names);

  static const empty = MyPhotos({}, {});

  bool get hasAny => images.isNotEmpty;

  String nameFor(int i) => names[i] ?? 'Photo $i';

  BoardTheme toTheme() => BoardTheme(
        id: 'photos',
        name: 'My Photos',
        preview: '📷',
        faces: {
          for (var i = 1; i <= 6; i++)
            i: FaceArt(nameFor(i), '📷', null, images[i]),
        },
      );
}

class PhotoStore {
  static String _img(int i) => 'my_photo_$i';
  static String _name(int i) => 'my_photo_name_$i';

  static Future<MyPhotos> load() async {
    final prefs = await SharedPreferences.getInstance();
    final images = <int, Uint8List>{};
    final names = <int, String>{};
    for (var i = 1; i <= 6; i++) {
      final img = prefs.getString(_img(i));
      if (img != null) images[i] = base64Decode(img);
      final name = prefs.getString(_name(i));
      if (name != null) names[i] = name;
    }
    return MyPhotos(images, names);
  }

  static Future<void> save(MyPhotos photos) async {
    final prefs = await SharedPreferences.getInstance();
    for (var i = 1; i <= 6; i++) {
      final img = photos.images[i];
      if (img == null) {
        await prefs.remove(_img(i));
      } else {
        await prefs.setString(_img(i), base64Encode(img));
      }
      final name = photos.names[i];
      if (name == null) {
        await prefs.remove(_name(i));
      } else {
        await prefs.setString(_name(i), name);
      }
    }
  }
}
