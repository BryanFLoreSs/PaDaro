BEGIN;

INSERT INTO public.equipment_categories (category_name, description, category_status)
VALUES
    ('Farm machinery', 'Tractors, hand tractors, harvesters, threshers, and rice mills', 'active'),
    ('Heavy equipment', 'Backhoes, excavators, loaders, bulldozers, and compactors', 'active'),
    ('Vehicles & hauling', 'Dump trucks, wing vans, pickups, trailers, and cargo transport', 'active'),
    ('Generators & pumps', 'Power generators, irrigation water pumps, and air compressors', 'active'),
    ('Construction equipment', 'Concrete mixers, welding machines, scaffolding, and plate compactors', 'active'),
    ('Other equipment', 'Agricultural, industrial, and utility equipment', 'active')
ON CONFLICT (lower(btrim(category_name))) DO UPDATE
SET
    category_name = EXCLUDED.category_name,
    description = EXCLUDED.description,
    category_status = 'active';

UPDATE public.equipment_listings AS el
SET category_id = (
    SELECT ec.category_id
    FROM public.equipment_categories AS ec
    WHERE lower(btrim(ec.category_name)) = 'other equipment'
    LIMIT 1
)
WHERE el.category_id IN (
    SELECT ec.category_id
    FROM public.equipment_categories AS ec
    WHERE lower(btrim(ec.category_name)) IN (
        'power tools',
        'garden equipment',
        'ladders',
        'events & furniture',
        'hand tools'
    )
);

UPDATE public.equipment_categories
SET category_status = 'inactive'
WHERE lower(btrim(category_name)) IN (
    'power tools',
    'garden equipment',
    'ladders',
    'events & furniture',
    'hand tools'
);

COMMIT;
