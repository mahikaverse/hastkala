-- HastKala AI Product Photography Studio tables for Supabase PostgreSQL

create table if not exists public.product_studio_projects (
    id text primary key,
    user_id text not null default 'anonymous',
    product_id text,
    marketplace text not null default 'amazon_india',
    category text not null default 'handicrafts',
    status text not null default 'draft',
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now()
);

create table if not exists public.product_studio_images (
    id text primary key,
    project_id text not null references public.product_studio_projects(id) on delete cascade,
    original_url text not null,
    generated_url text,
    role text not null default 'main_image',
    position integer not null default 0,
    status text not null default 'uploaded',
    validation_result jsonb,
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now()
);

create table if not exists public.product_studio_jobs (
    id text primary key,
    project_id text not null references public.product_studio_projects(id) on delete cascade,
    image_id text,
    job_type text not null,
    status text not null default 'queued',
    progress integer not null default 0,
    error_message text,
    created_at timestamptz not null default now()
);

create table if not exists public.product_studio_history (
    id text primary key,
    image_id text not null references public.product_studio_images(id) on delete cascade,
    image_url text not null,
    prompt text default '',
    operation text default 'upload',
    created_at timestamptz not null default now()
);

create index if not exists idx_ps_projects_user on public.product_studio_projects(user_id);
create index if not exists idx_ps_images_project on public.product_studio_images(project_id, position);
create index if not exists idx_ps_jobs_project on public.product_studio_jobs(project_id);
create index if not exists idx_ps_history_image on public.product_studio_history(image_id, created_at);
