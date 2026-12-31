create extension if not exists pgcrypto;

create table if not exists public.menu (
  id uuid primary key default gen_random_uuid(),
  nama text not null,
  kategori text not null default 'Umum',
  deskripsi text not null default '',
  harga integer not null check (harga >= 0),
  foto_url text not null default '',
  tersedia boolean not null default true,
  created_at timestamptz not null default now()
);

create table if not exists public.pengaturan (
  key text primary key,
  value text not null default '',
  updated_at timestamptz not null default now()
);

insert into public.pengaturan (key, value) values
  ('qris_image', ''),
  ('bank_info', 'BCA 1234567890 a.n. Jalur Singgah'),
  ('kategori_list', 'Makanan,Minuman,Snack')
on conflict (key) do nothing;

create table if not exists public.pesanan (
  kode_pesanan text primary key,
  waktu timestamptz not null default now(),
  nomor_meja text not null default 'M01',
  nama_pelanggan text not null,
  no_hp text not null default '',
  metode_bayar text not null check (metode_bayar in ('bayar_di_tempat', 'qris', 'transfer')),
  status_bayar text not null default 'BELUM_BAYAR' check (status_bayar in ('BELUM_BAYAR', 'LUNAS')),
  status_pesanan text not null default 'MENUNGGU' check (status_pesanan in ('MENUNGGU', 'DIPROSES', 'SIAP', 'SELESAI')),
  subtotal integer not null check (subtotal >= 0),
  kode_unik integer not null default 0 check (kode_unik >= 0 and kode_unik <= 999),
  total integer not null check (total >= 0),
  catatan text not null default ''
);

create table if not exists public.rincian_pesanan (
  id bigserial primary key,
  kode_pesanan text not null references public.pesanan(kode_pesanan) on delete cascade,
  menu_id uuid references public.menu(id) on delete set null,
  nama_menu text not null,
  harga integer not null check (harga >= 0),
  jumlah integer not null check (jumlah > 0)
);

create index if not exists idx_pesanan_waktu on public.pesanan(waktu desc);
create index if not exists idx_rincian_kode on public.rincian_pesanan(kode_pesanan);

create or replace function public.buat_pesanan_supabase(
  p_nomor_meja text,
  p_nama_pelanggan text,
  p_no_hp text,
  p_metode_bayar text,
  p_catatan text,
  p_items jsonb
)
returns table (
  kode_pesanan text,
  subtotal integer,
  kode_unik integer,
  total integer
)
language plpgsql
security definer
set search_path = public
as $$
declare
  v_kode text;
  v_subtotal integer := 0;
  v_unik integer := 0;
  v_total integer := 0;
  v_item jsonb;
  v_harga integer;
  v_jumlah integer;
  v_menu_id uuid;
  v_tries integer := 0;
begin
  if p_items is null or jsonb_array_length(p_items) = 0 then
    raise exception 'Keranjang kosong';
  end if;

  for v_item in select * from jsonb_array_elements(p_items)
  loop
    v_harga := greatest(0, coalesce((v_item->>'harga')::integer, 0));
    v_jumlah := greatest(1, coalesce((v_item->>'jumlah')::integer, 1));
    v_subtotal := v_subtotal + (v_harga * v_jumlah);
  end loop;

  if p_metode_bayar in ('qris', 'transfer') then
    loop
      v_unik := floor(100 + random() * 900)::integer;
      exit when not exists (
        select 1 from public.pesanan
        where status_bayar = 'BELUM_BAYAR' and kode_unik = v_unik
      ) or v_tries > 25;
      v_tries := v_tries + 1;
    end loop;
  end if;

  v_total := v_subtotal + v_unik;
  v_kode := 'MSN-' || lpad((floor(random() * 900000) + 100000)::text, 6, '0');

  insert into public.pesanan (
    kode_pesanan, nomor_meja, nama_pelanggan, no_hp, metode_bayar,
    status_bayar, status_pesanan, subtotal, kode_unik, total, catatan
  ) values (
    v_kode,
    coalesce(nullif(trim(p_nomor_meja), ''), 'M01'),
    trim(p_nama_pelanggan),
    coalesce(trim(p_no_hp), ''),
    p_metode_bayar,
    'BELUM_BAYAR',
    'MENUNGGU',
    v_subtotal,
    v_unik,
    v_total,
    coalesce(trim(p_catatan), '')
  );

  for v_item in select * from jsonb_array_elements(p_items)
  loop
    begin
      v_menu_id := (v_item->>'id')::uuid;
    exception when others then
      v_menu_id := null;
    end;

    insert into public.rincian_pesanan (kode_pesanan, menu_id, nama_menu, harga, jumlah)
    values (
      v_kode,
      v_menu_id,
      coalesce(v_item->>'nama', 'Item'),
      greatest(0, coalesce((v_item->>'harga')::integer, 0)),
      greatest(1, coalesce((v_item->>'jumlah')::integer, 1))
    );
  end loop;

  return query select v_kode, v_subtotal, v_unik, v_total;
end;
$$;

grant execute on function public.buat_pesanan_supabase(text, text, text, text, text, jsonb) to anon, authenticated;

insert into storage.buckets (id, name, public)
values ('assets', 'assets', true)
on conflict (id) do nothing;

alter table public.menu enable row level security;
alter table public.pengaturan enable row level security;
alter table public.pesanan enable row level security;
alter table public.rincian_pesanan enable row level security;

drop policy if exists "public read menu" on public.menu;
create policy "public read menu" on public.menu for select using (true);

drop policy if exists "public write menu" on public.menu;
create policy "public write menu" on public.menu for all using (true) with check (true);

drop policy if exists "public read pengaturan" on public.pengaturan;
create policy "public read pengaturan" on public.pengaturan for select using (true);

drop policy if exists "public write pengaturan" on public.pengaturan;
create policy "public write pengaturan" on public.pengaturan for all using (true) with check (true);

drop policy if exists "public read pesanan" on public.pesanan;
create policy "public read pesanan" on public.pesanan for select using (true);

drop policy if exists "public update pesanan" on public.pesanan;
create policy "public update pesanan" on public.pesanan for update using (true) with check (true);

drop policy if exists "public read rincian" on public.rincian_pesanan;
create policy "public read rincian" on public.rincian_pesanan for select using (true);

-- Policy Storage untuk bucket 'assets'
drop policy if exists "public read assets" on storage.objects;
create policy "public read assets" on storage.objects for select using (bucket_id = 'assets');

drop policy if exists "public upload assets" on storage.objects;
create policy "public upload assets" on storage.objects for insert with check (bucket_id = 'assets');

drop policy if exists "public update assets" on storage.objects;
create policy "public update assets" on storage.objects for update using (bucket_id = 'assets') with check (bucket_id = 'assets');