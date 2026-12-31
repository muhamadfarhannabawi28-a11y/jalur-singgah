(function () {
  const SUPABASE_URL = "https://qbzcqjevsjtlpvcebpnc.supabase.co";
  const SUPABASE_ANON_KEY = "sb_publishable_JExRfS1EtM_Xpn9WByt4Kg_Uls-2o-b";
  const PIN_KASIR = "1234";

  const siap =
    SUPABASE_URL.startsWith("https://") &&
    SUPABASE_URL.includes(".supabase.co") &&
    !SUPABASE_URL.includes("GANTI_") &&
    SUPABASE_ANON_KEY.trim().length > 20 &&
    !SUPABASE_ANON_KEY.includes("GANTI_");

  window.KONFIG_SB = {
    SUPABASE_URL: SUPABASE_URL.trim(),
    SUPABASE_ANON_KEY: SUPABASE_ANON_KEY.trim(),
    BUCKET_ASSETS: "assets",
    DEFAULT_MEJA: "M01",
    PIN_KASIR,
    LOGO_URL: "./assets/logo.png", // kosongkan "" untuk pakai emblem bawaan
    sudahDikonfigurasi: siap
  };
})();