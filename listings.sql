create table public.listings (
  id serial not null,
  seller_id uuid not null,
  title character varying(255) not null,
  description text not null,
  category character varying(100) not null,
  condition character varying(50) null default 'Good'::character varying,
  price numeric(10, 2) not null default 0,
  location character varying(255) not null,
  images text[] null default '{}'::text[],
  tags text[] null default '{}'::text[],
  preferred_items text[] null default '{}'::text[],
  is_available boolean null default true,
  is_featured boolean null default false,
  view_count integer null default 0,
  favorite_count integer null default 0,
  trade_count integer null default 0,
  coordinates point null,
  metadata jsonb null,
  created_at timestamp with time zone null default now(),
  updated_at timestamp with time zone null default now(),
  interest text[] null default '{}'::text[],
  preferred_swap_district character varying(255) null,
  type character varying(20) not null default 'item'::character varying,
  constraint listings_pkey primary key (id),
  constraint listings_seller_id_fkey foreign KEY (seller_id) references profiles (id) on delete CASCADE,
  constraint valid_condition check (
    (
      (condition)::text = any (
        (
          array[
            'New'::character varying,
            'Like New'::character varying,
            'Good'::character varying,
            'Fair'::character varying,
            'Poor'::character varying
          ]
        )::text[]
      )
    )
  ),
  constraint valid_price check ((price >= (0)::numeric)),
  constraint valid_view_count check ((view_count >= 0))
)
with
  (autovacuum_vacuum_scale_factor = 0.1) TABLESPACE pg_default;

create index IF not exists idx_listings_seller on public.listings using btree (seller_id) TABLESPACE pg_default;

create index IF not exists idx_listings_category on public.listings using btree (category) TABLESPACE pg_default;

create index IF not exists idx_listings_available on public.listings using btree (is_available) TABLESPACE pg_default;

create index IF not exists idx_listings_location on public.listings using btree (location) TABLESPACE pg_default;

create index IF not exists idx_listings_created on public.listings using btree (created_at desc) TABLESPACE pg_default;

create index IF not exists idx_listings_price on public.listings using btree (price) TABLESPACE pg_default;

create index IF not exists idx_listings_featured on public.listings using btree (is_featured) TABLESPACE pg_default;

create index IF not exists idx_listings_full_text on public.listings using gin (
  to_tsvector(
    'english'::regconfig,
    (((title)::text || ' '::text) || description)
  )
) TABLESPACE pg_default;

create trigger update_listings_updated_at BEFORE
update on listings for EACH row
execute FUNCTION update_updated_at_column ();