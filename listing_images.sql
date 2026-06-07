create table public.listing_images (
  id serial not null,
  listing_id integer not null,
  url text not null,
  alt_text text null,
  is_primary boolean null default false,
  sort_order integer null default 0,
  created_at timestamp with time zone null default now(),
  constraint listing_images_pkey primary key (id),
  constraint listing_images_listing_id_fkey foreign KEY (listing_id) references listings (id) on delete CASCADE
) TABLESPACE pg_default;