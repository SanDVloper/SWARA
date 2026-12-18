import 'dart:convert';
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:swara/features/listing/models/item_model.dart';

/// Repository untuk modul Listing (akses Supabase DB/Storage & SharedPreferences).
class ListingRepository {
  ListingRepository({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;
  static const String _draftKey = 'swara_upload_item_draft';
  static const String _bucketName = 'item-photos';

  String? get currentUserId => _client.auth.currentUser?.id;

  /// Mengunggah foto barang ke Supabase Storage bucket `item-photos`.
  Future<String> uploadItemPhoto(XFile file, String userId) async {
    final Uint8List bytes = await file.readAsBytes();
    final String ext = file.name.contains('.')
        ? file.name.split('.').last.toLowerCase()
        : 'jpg';
    final String path =
        '$userId/${DateTime.now().millisecondsSinceEpoch}.$ext';

    await _client.storage.from(_bucketName).uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: 'image/$ext', upsert: true),
        );

    return _client.storage.from(_bucketName).getPublicUrl(path);
  }

  /// Menyimpan barang baru ke tabel `items`.
  Future<ItemModel> createItem(ItemModel item) async {
    final response = await _client
        .from('items')
        .insert(item.toInsertJson())
        .select()
        .single();
    return ItemModel.fromJson(response);
  }

  /// Mengambil daftar barang milik pengguna saat ini.
  Future<List<ItemModel>> fetchMyItems(String userId) async {
    final response = await _client
        .from('items')
        .select()
        .eq('owner_id', userId)
        .order('created_at', ascending: false);

    return (response as List<dynamic>)
        .map((e) => ItemModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Memperbarui data barang milik pengguna.
  Future<void> updateItem(String itemId, Map<String, dynamic> updates) async {
    await _client.from('items').update(updates).eq('id', itemId);
  }

  /// Menghapus barang milik pengguna.
  Future<void> deleteItem(String itemId) async {
    await _client.from('items').delete().eq('id', itemId);
  }

  /// Menyimpan draft form upload barang ke penyimpanan lokal.
  Future<void> saveDraft(Map<String, dynamic> draft) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_draftKey, jsonEncode(draft));
  }

  /// Memuat draft form upload barang dari penyimpanan lokal.
  Future<Map<String, dynamic>?> loadDraft() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_draftKey);
    if (raw == null || raw.isEmpty) return null;
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  /// Menghapus draft lokal setelah barang berhasil diunggah.
  Future<void> clearDraft() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_draftKey);
  }
}
