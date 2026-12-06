-- HastKala Smart Product Image Capture & Workflow Engine tables

create table if not exists public.image_workflow_templates (
    id text primary key,
    user_id text not null default 'system',
    name text not null,
    category text not null,
    marketplace text not null default 'amazon_india',
    is_system boolean not null default false,
    slots jsonb not null default '[]'::jsonb,
    created_at timestamptz not null default now()
);

create table if not exists public.image_workflow_projects (
    id text primary key,
    user_id text not null default 'anonymous',
    product_name text default '',
    category text not null,
    subcategory text default '',
    marketplace text not null default 'amazon_india',
    preferred_count integer not null default 5,
    template_id text,
    status text not null default 'building',
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now()
);

create table if not exists public.image_workflow_slots (
    id text primary key,
    project_id text not null references public.image_workflow_projects(id) on delete cascade,
    sequence integer not null default 0,
    role text not null,
    title text not null,
    required boolean not null default true,
    status text not null default 'pending_capture',
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now()
);

create table if not exists public.product_original_images (
    id text primary key,
    slot_id text not null references public.image_workflow_slots(id) on delete cascade,
    image_url text not null,
    created_at timestamptz not null default now()
);

create table if not exists public.product_processed_images (
    id text primary key,
    slot_id text not null references public.image_workflow_slots(id) on delete cascade,
    image_url text not null,
    created_at timestamptz not null default now()
);

create table if not exists public.image_quality_reports (
    id text primary key,
    slot_id text not null references public.image_workflow_slots(id) on delete cascade,
    passed boolean not null,
    report jsonb not null,
    created_at timestamptz not null default now()
);

create table if not exists public.image_validation_reports (
    id text primary key,
    slot_id text not null references public.image_workflow_slots(id) on delete cascade,
    has_hard_failures boolean not null default false,
    report jsonb not null,
    created_at timestamptz not null default now()
);

create table if not exists public.image_edit_history (
    id text primary key,
    slot_id text not null references public.image_workflow_slots(id) on delete cascade,
    image_url text not null,
    operation text not null,
    prompt text default '',
    created_at timestamptz not null default now()
);
