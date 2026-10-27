-- Create Auth users through the Supabase dashboard or admin API, then replace UUIDs below.
-- Bootstrap sample login users are created by scripts/seed-users.mjs using SUPABASE_SERVICE_ROLE_KEY.
insert into public.sections(id,name,description,sort_order) values
('10000000-0000-4000-8000-000000000001','Dining hall','Main dining room',1),
('10000000-0000-4000-8000-000000000002','Garden patio','Outdoor buffet and seating',2),
('10000000-0000-4000-8000-000000000003','Guest rooms','Room service section',3) on conflict do nothing;
insert into public.dining_tables(section_id,name,capacity) values
('10000000-0000-4000-8000-000000000001','Table 01',4),('10000000-0000-4000-8000-000000000001','Table 02',4),('10000000-0000-4000-8000-000000000001','Table 03',4),('10000000-0000-4000-8000-000000000001','Table 04',6),
('10000000-0000-4000-8000-000000000001','Table 05',2),('10000000-0000-4000-8000-000000000002','Patio 01',4),('10000000-0000-4000-8000-000000000002','Patio 02',4),('10000000-0000-4000-8000-000000000002','Patio 03',6),
('10000000-0000-4000-8000-000000000002','Patio 04',2),('10000000-0000-4000-8000-000000000003','Room 101',2),('10000000-0000-4000-8000-000000000003','Room 102',2),('10000000-0000-4000-8000-000000000003','Room 103',2) on conflict do nothing;
insert into public.menu_categories(id,name_en,name_ml,name_ta,sort_order) values
('20000000-0000-4000-8000-000000000001','Breakfast','പ്രഭാതഭക്ഷണം','காலை உணவு',1),('20000000-0000-4000-8000-000000000002','Meals','ഊണ്','சாப்பாடு',2),('20000000-0000-4000-8000-000000000003','Snacks','ലഘുഭക്ഷണം','சிற்றுண்டி',3),('20000000-0000-4000-8000-000000000004','Drinks','പാനീയങ്ങൾ','பானங்கள்',4) on conflict do nothing;
insert into public.menu_items(category_id,name_en,name_ml,name_ta,description,price,gst_rate,is_vegetarian) values
('20000000-0000-4000-8000-000000000001','Appam with Stew','അപ്പവും സ്റ്റൂവും','ஆப்பம் மற்றும் ஸ்டூ','Soft fermented rice pancakes with vegetable stew',150,5,true),
('20000000-0000-4000-8000-000000000001','Puttu and Kadala Curry','പുട്ടും കടലക്കറിയും','புட்டு கடலைக் கறி','Steamed rice flour with black chickpea curry',120,5,true),
('20000000-0000-4000-8000-000000000001','Masala Dosa','മസാല ദോശ','மசாலா தோசை','Crisp dosa with potato masala',110,5,true),
('20000000-0000-4000-8000-000000000001','Idiyappam (3 pcs)','ഇടിയപ്പം','இடியாப்பம்','String hoppers served with coconut milk',90,5,true),
('20000000-0000-4000-8000-000000000002','Kerala Sadya','കേരള സദ്യ','கேரள சத்யா','Traditional vegetarian feast on banana leaf',320,5,true),
('20000000-0000-4000-8000-000000000002','Malabar Chicken Biryani','മലബാർ ചിക്കൻ ബിരിയാണി','மலபார் சிக்கன் பிரியாணி','Fragrant kaima rice and spiced chicken',280,5,false),
('20000000-0000-4000-8000-000000000002','Fish Curry Meals','മീൻ കറി ഊണ്','மீன் குழம்பு சாப்பாடு','Rice with Kerala style fish curry',260,5,false),
('20000000-0000-4000-8000-000000000002','Beef Ularthiyathu','ബീഫ് ഉലർത്തിയത്','மாட்டிறைச்சி உலர்த்தியது','Slow roasted Kerala beef with coconut',290,5,false),
('20000000-0000-4000-8000-000000000003','Pazham Pori (2 pcs)','പഴംപൊരി','வாழைக்காய் பஜ்ஜி','Banana fritters',60,5,true),
('20000000-0000-4000-8000-000000000003','Parippu Vada (2 pcs)','പരിപ്പ് വട','பருப்பு வடை','Crispy lentil fritters',50,5,true),
('20000000-0000-4000-8000-000000000004','Sulaimani Tea','സുലൈമാനി ചായ','சுலைமானி தேநீர்','Black tea with lemon and spices',35,5,true),
('20000000-0000-4000-8000-000000000004','Fresh Lime Soda','നാരങ്ങ സോഡ','எலுமிச்சை சோடா','Fresh lime with soda, sweet or salted',70,5,true) on conflict do nothing;

insert into public.room_types(id,name,description,capacity) values
('30000000-0000-4000-8000-000000000001','Standard Double','Air-conditioned room with one double bed',2),
('30000000-0000-4000-8000-000000000002','Family Suite','Family room with two sleeping areas',4) on conflict do nothing;
insert into public.rooms(room_type_id,room_number,floor_label,status) values
('30000000-0000-4000-8000-000000000001','101','First floor','clean'),
('30000000-0000-4000-8000-000000000001','102','First floor','clean'),
('30000000-0000-4000-8000-000000000001','103','First floor','clean'),
('30000000-0000-4000-8000-000000000001','104','First floor','clean'),
('30000000-0000-4000-8000-000000000002','201','Second floor','clean'),
('30000000-0000-4000-8000-000000000002','202','Second floor','clean') on conflict do nothing;
insert into public.room_rates(room_type_id,name,rate,rate_kind,valid_from,valid_to,days_of_week,priority) values
('30000000-0000-4000-8000-000000000001','Standard weekday',2400,'weekday',null,null,null,1),
('30000000-0000-4000-8000-000000000001','Standard weekend',2800,'weekend',null,null,null,1),
('30000000-0000-4000-8000-000000000002','Family weekday',4200,'weekday',null,null,null,1),
('30000000-0000-4000-8000-000000000002','Family weekend',4800,'weekend',null,null,null,1),
('30000000-0000-4000-8000-000000000001','Onam season',3200,'seasonal','2026-08-20','2026-09-10',null,20) on conflict do nothing;

-- Phase 3 inventory demo: small, repeatable FEFO stock lots and supplier price history.
insert into public.suppliers(name,contact_name,email,phone) values('Malabar Fresh Foods','Asha Nair','orders@malabarfresh.example','+91-480-555-0101') on conflict do nothing;
insert into public.ingredients(name,unit_id,stock_on_hand,reorder_level,is_key,default_supplier_id)
select v.name,u.id,0,v.reorder,v.is_key,s.id from (values('Kaima rice','kg',12::numeric,true),('Chicken','kg',8::numeric,true),('Coconut milk','L',5::numeric,true),('Curry leaves','g',250::numeric,false),('Banana','ea',12::numeric,true)) v(name,unit,reorder,is_key)
join public.measure_units u on u.abbreviation=v.unit cross join lateral (select id from public.suppliers where name='Malabar Fresh Foods' limit 1) s on conflict(name) do nothing;
insert into public.inventory_batches(ingredient_id,supplier_id,batch_code,purchase_date,expiry_date,quantity_received,quantity_remaining,unit_cost)
select i.id,s.id,'DEMO-'||replace(i.name,' ','-')||'-A',current_date-2,current_date+case i.name when 'Curry leaves' then 3 else 30 end,case i.name when 'Curry leaves' then 500 else 20 end,case i.name when 'Curry leaves' then 500 else 20 end,case i.name when 'Kaima rice' then 85 when 'Chicken' then 240 when 'Coconut milk' then 95 when 'Curry leaves' then 0.25 else 8 end
from public.ingredients i cross join lateral (select id from public.suppliers where name='Malabar Fresh Foods' limit 1) s where i.name in ('Kaima rice','Chicken','Coconut milk','Curry leaves','Banana') and not exists(select 1 from public.inventory_batches b where b.batch_code='DEMO-'||replace(i.name,' ','-')||'-A');
insert into public.measure_unit_conversions(from_unit_id,to_unit_id,factor) select a.id,b.id,case when a.abbreviation='g' then .001 else .001 end from public.measure_units a join public.measure_units b on (a.abbreviation,b.abbreviation) in (('g','kg'),('ml','L')) on conflict(from_unit_id,to_unit_id) do nothing;
insert into public.recipes(menu_item_id,version,is_active,notes)
select mi.id,1,true,'Phase 3 sample recipe' from public.menu_items mi where mi.name_en='Malabar Chicken Biryani' and not exists(select 1 from public.recipes r where r.menu_item_id=mi.id and r.version=1);
insert into public.recipe_ingredients(recipe_id,ingredient_id,quantity,unit_id,is_key)
select r.id,i.id,v.qty,u.id,true from public.recipes r join public.menu_items mi on mi.id=r.menu_item_id join (values('Kaima rice',0.18::numeric,'kg'),('Chicken',0.22::numeric,'kg'),('Coconut milk',0.05::numeric,'L')) v(ingredient,qty,unit) on mi.name_en='Malabar Chicken Biryani' join public.ingredients i on i.name=v.ingredient join public.measure_units u on u.abbreviation=v.unit where not exists(select 1 from public.recipe_ingredients ri where ri.recipe_id=r.id and ri.ingredient_id=i.id);
