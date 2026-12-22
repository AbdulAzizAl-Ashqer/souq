-- ================================================================
-- 004: أقسام للمنتجات + بضاعة أكتر (عشان المتجر ما يبيّن فاضي)
-- ================================================================

-- 1) عمود "القسم" — check = بس هالقيم مسموحة (زي قائمة منسدلة بالقاعدة)
alter table public.products
  add column category text not null default 'home'
  check (category in ('tech', 'accessories', 'home', 'stationery'));

-- index = "فهرس" ← لما نفلتر حسب القسم، القاعدة بتلاقي بسرعة
create index products_category_idx on public.products (category);

-- 2) نحط المنتجات القديمة بأقسامها
update public.products set category = 'accessories' where name like '%ساعة%' or name like '%حقيبة%';
update public.products set category = 'tech'        where name like '%سماع%';
update public.products set category = 'home'        where name like '%كوب%';
update public.products set category = 'stationery'  where name like '%دفتر%';

-- 3) بضاعة جديدة (الأسعار بالسنتات)
insert into public.products (name, description, price_cents, stock, category) values
  ('سماعة بلوتوث صغيرة', 'صوت قوي بحجم كف اليد، مقاومة للرذاذ',        3900, 12, 'tech'),
  ('شاحن سريع 30 واط',   'بيشحن الموبايل 50% بنص ساعة',                2200, 30, 'tech'),
  ('كيبورد لاسلكي',      'أزرار هادية وبطارية بتطوّل شهور',             5400,  6, 'tech'),
  ('ماوس مريح',          'تصميم بيريّح الإيد بالشغل الطويل',            2800, 15, 'tech'),
  ('نظارة شمسية',        'عدسات بتحمي من الأشعة، إطار خفيف',            3600,  9, 'accessories'),
  ('محفظة جلد',          'جلد طبيعي، فيها مكان لـ 8 بطاقات',            2900, 14, 'accessories'),
  ('قبعة قطن',           'قطن 100%، بتتعدّل على كل المقاسات',            1800, 20, 'accessories'),
  ('شمعة معطّرة',         'ريحة عود وفانيلا، بتشتعل 40 ساعة',            1600, 18, 'home'),
  ('نبتة صغيرة بأصيص',    'نبتة صبّار ما بدها سقاية كتير',               1400,  7, 'home'),
  ('إبريق شاي زجاج',      'زجاج مقاوم للحرارة مع مصفاة',                 2600, 11, 'home'),
  ('مجموعة أقلام ملونة', '24 لون، رصاص ناعم',                          1100, 40, 'stationery'),
  ('مخطط أسبوعي',        'خطط أسبوعك صفحة بصفحة، 52 أسبوع',             1300,  3, 'stationery');
