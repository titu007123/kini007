-- KINI007 Catalog Category Mapping — safe, additive and repeatable.
-- Run once in Supabase SQL Editor after enterprise-category-system.sql.
begin;
alter table public.products add column if not exists category_id bigint;
do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conname='products_category_id_fkey'
      and conrelid='public.products'::regclass
  ) then
    alter table public.products
      add constraint products_category_id_fkey
      foreign key(category_id) references public.product_categories(id)
      on delete set null;
  end if;
end $$;
create index if not exists products_category_id_idx on public.products(category_id);

-- First map explicit legacy subcategory slugs to the exact category node.
update public.products p
set category_id = c.id
from public.product_categories c
where p.category_id is null
  and nullif(trim(p.subcategory),'') is not null
  and lower(trim(p.subcategory)) = c.slug;

-- Map legacy root names/aliases only when a matching root exists.
with aliases(legacy, canonical) as (values
 ('tech','electronics'),('technology','electronics'),('electronic','electronics'),
 ('mobile','electronics'),('mobiles','electronics'),('smartphone','electronics'),
 ('home','home-living'),('health','health-wellness'),('fitness','health-wellness'),
 ('books','books-education'),('book','books-education'),('study','books-education'),
 ('diamond','jewelry-watches'),('jewellery','jewelry-watches'),('jewelry','jewelry-watches'),
 ('clothing','fashion'),('apparel','fashion'),('beauty','beauty-personal-care'),
 ('sports','sports-outdoors'),('outdoors','sports-outdoors'),('car','automotive'),
 ('grocery','groceries-household'),('games','gaming')
)
update public.products p
set category_id = c.id
from aliases a
join public.product_categories c on c.slug=a.canonical and c.parent_id is null
where p.category_id is null
  and lower(trim(coalesce(p.category,'')))=a.legacy;

-- Finally map exact canonical root slug/name values.
update public.products p
set category_id = c.id
from public.product_categories c
where p.category_id is null
  and c.parent_id is null
  and (lower(trim(coalesce(p.category,'')))=c.slug
       or lower(trim(coalesce(p.category,'')))=lower(c.name));

create index if not exists products_category_id_active_idx
  on public.products(category_id,is_active);
commit;
notify pgrst,'reload schema';
