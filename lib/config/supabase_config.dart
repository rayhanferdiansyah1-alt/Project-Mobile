/// Pengaturan Supabase Storage (hanya untuk menyimpan PDF SPK).
///
/// Isi dari Supabase Dashboard > Project Settings > API:
/// - url: Project URL, contoh https://abcdxyz.supabase.co (tanpa garis miring di akhir)
/// - anonKey: kunci anon / publishable (BUKAN service_role / secret key)
class SupabaseConfig {
  static const url = 'https://foadvwyjhfiyddfyszsh.supabase.co';
  static const anonKey = 'sb_publishable_nV4b9FXPQQPUSEzP1V_d7w_eYWDsWV0';
  static const bucket = 'spk';
}
