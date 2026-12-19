import 'dart:convert';
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:swara/core/config/supabase_config.dart';
import 'package:swara/features/listing/models/item_model.dart';

/// Repository untuk modul Listing (akses Supabase DB/Storage & SharedPreferences).
class ListingRepository {
  ListingRepository({SupabaseClient? client}) : _overrideClient = client;

  final SupabaseClient? _overrideClient;
  static const String _draftKeyPrefix = 'swara_upload_item_draft';
  static const String _bucketName = 'item-photos';

  SupabaseClient get _client {
    if (_overrideClient != null) return _overrideClient;
    if (!SupabaseConfig.isConfigured) {
      throw StateError('Koneksi Supabase belum aktif.');
    }
    return Supabase.instance.client;
  }

  String? get currentUserId {
    if (_overrideClient == null && !SupabaseConfig.isConfigured) return null;
    return _client.auth.currentUser?.id;
  }

  String _resolvedDraftKey() {
    final uid = currentUserId;
    return (uid != null && uid.isNotEmpty)
        ? '${_draftKeyPrefix}_$uid'
        : _draftKeyPrefix;
  }

  String _mimeTypeForExtension(String ext) {
    switch (ext) {
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      default:
        return 'image/jpeg';
    }
  }

  /// Mengunggah foto barang ke Supabase Storage bucket `item-photos`.
  Future<String> uploadItemPhoto(XFile file, String userId) async {
    final Uint8List bytes = await file.readAsBytes();
    final rawExt = file.name.contains('.')
        ? file.name.split('.').last.toLowerCase()
        : 'jpg';
    final ext = const {'jpg', 'jpeg', 'png', 'webp'}.contains(rawExt)
        ? rawExt
        : 'jpg';
    final uniqueTag =
        '${DateTime.now().microsecondsSinceEpoch}_${file.name.hashCode.abs()}';
    final String path = '$userId/$uniqueTag.$ext';

    await _client.storage.from(_bucketName).uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(
            contentType: _mimeTypeForExtension(ext),
            upsert: false,
          ),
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

  /// Menyimpan draft form upload barang ke penyimpanan lokal per user.
  Future<void> saveDraft(Map<String, dynamic> draft) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_resolvedDraftKey(), jsonEncode(draft));
  }

  /// Memuat draft form upload barang dari penyimpanan lokal per user.
  Future<Map<String, dynamic>?> loadDraft() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_resolvedDraftKey());
    if (raw == null || raw.isEmpty) return null;
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  /// Menghapus draft lokal setelah barang berhasil diunggah.
  Future<void> clearDraft() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_resolvedDraftKey());
  }
}
