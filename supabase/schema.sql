-- =====================================================================
-- PARAGUAY NOS AYUDAMOS · Base de datos (Supabase / PostgreSQL)
--
-- Cómo usarlo: en Supabase, abrí SQL Editor, pegá este archivo completo
-- y tocá Run. Después corré seed.sql para cargar los datos iniciales.
--
-- Reglas de seguridad que impone la base de datos (no la app):
--  * El público (rol anon) NO puede leer ni escribir ninguna tabla.
--    Solo puede ejecutar dos funciones:
--      datos_publicos()          -> departamentos, lugares, avisos, canales y finanzas publicados
--      enviar_formulario(datos)  -> guarda un pedido, oferta o reporte
--  * Pedidos, ofertas y reportes solo los ven moderadores habilitados
--    en la tabla moderadores (inician sesión con su email).
-- =====================================================================

-- ---------- Departamentos: Asunción y los 17 departamentos

do $$ begin
  if not exists (select 1 from pg_type where typname = 'lista_deptos') then
    create domain public.lista_deptos as text[]
      check (value <@ array['Alto Paraguay','Alto Paraná','Amambay','Asunción','Boquerón','Caaguazú','Caazapá','Canindeyú','Central','Concepción','Cordillera','Guairá','Itapúa','Misiones','Ñeembucú','Paraguarí','Presidente Hayes','San Pedro']::text[]);
  end if;
end $$;

create table if not exists public.departamentos (
  nombre      text primary key check (array[nombre] <@ array['Alto Paraguay','Alto Paraná','Amambay','Asunción','Boquerón','Caaguazú','Caazapá','Canindeyú','Central','Concepción','Cordillera','Guairá','Itapúa','Misiones','Ñeembucú','Paraguarí','Presidente Hayes','San Pedro']::text[]),
  emergencia  boolean not null default false,   -- incluido en una declaración oficial de emergencia
  nota        text not null default '',         -- ej.: 'Decreto 7320/2026, desde el 9 de diciembre'
  fuente_url  text not null default '' check (fuente_url = '' or fuente_url ~ '^https?://'),
  actualizado timestamptz not null default now()
);

-- ---------- Tablas públicas (se publican solo las filas con publicado = true)

create table if not exists public.puntos (
  id             text primary key default 'p-' || substr(md5(random()::text), 1, 8),
  publicado      boolean not null default false,
  cat            text not null check (cat in ('agua','refugio','salud','acopio','alimentos','energia','cajero','inundacion','corte','animales')),
  nombre         text not null check (length(nombre) between 2 and 160),
  ciudad         text not null default '',
  zona           text not null default '',
  direccion      text not null default '',
  lat            double precision check (lat between -28 and -19),   -- límites de Paraguay: evita coordenadas invertidas
  lng            double precision check (lng between -63 and -54),
  horario        text not null default '',
  telefono       text not null default '',
  estado         text not null default 'pendiente' check (estado in ('confirmado','pendiente','reporte')),
  operativo      text not null default '' check (operativo in ('si','parcial','no','')),
  detalle        text not null default '',
  fuente         text not null default '',
  fuente_url     text not null default '' check (fuente_url = '' or fuente_url ~ '^https?://'),
  verificado     text not null default '' check (verificado = '' or verificado ~ '^\d{4}-\d{2}-\d{2}'),
  verificado_por text not null default '',
  notas_internas text not null default '',
  actualizado    timestamptz not null default now(),
  check ((lat is null) = (lng is null))
);

create table if not exists public.avisos (
  id          text primary key default 'a-' || substr(md5(random()::text), 1, 8),
  publicado   boolean not null default false,
  titulo      text not null check (length(titulo) between 2 and 160),
  texto       text not null default '',
  estado      text not null default 'pendiente' check (estado in ('confirmado','pendiente','reporte')),
  fecha       text not null default '' check (fecha = '' or fecha ~ '^\d{4}-\d{2}-\d{2}'),
  fuente      text not null default '',
  fuente_url  text not null default '' check (fuente_url = '' or fuente_url ~ '^https?://'),
  orden       int not null default 100,
  actualizado timestamptz not null default now()
);

create table if not exists public.canales (
  id          text primary key default 'c-' || substr(md5(random()::text), 1, 8),
  publicado   boolean not null default false,
  grupo       text not null check (grupo in ('emergencia','oficial','organizaciones')),
  nombre      text not null,
  detalle     text not null default '',
  tel         text not null default '',
  url         text not null default '' check (url = '' or url ~ '^https?://'),
  fuente      text not null default '',
  orden       int not null default 100,
  actualizado timestamptz not null default now()
);

-- Noticias: el "diario" de la emergencia. Las carga una tarea automática cada hora
-- (origen = 'auto', siempre con fuente y enlace) o el equipo (origen = 'equipo').
-- Una noticia automática queda como 'pendiente' hasta que un moderador la confirma.
create table if not exists public.noticias (
  id            text primary key default 'n-' || substr(md5(random()::text), 1, 10),
  publicado     boolean not null default true,
  titulo        text not null check (length(titulo) between 8 and 160),
  resumen       text not null default '' check (length(resumen) <= 400),
  fuente        text not null check (length(fuente) >= 2),
  fuente_url    text not null unique check (fuente_url ~ '^https://'),
  fecha         timestamptz not null default now(),   -- cuándo lo publicó la fuente
  estado        text not null default 'pendiente' check (estado in ('confirmado','pendiente')),
  origen        text not null default 'auto' check (origen in ('auto','equipo')),
  departamentos public.lista_deptos not null default '{}',
  creado        timestamptz not null default now(),
  actualizado   timestamptz not null default now()
);
create index if not exists noticias_fecha_idx on public.noticias (fecha desc) where publicado;

-- Registro público de lo que entra y sale para mantener la app.
create table if not exists public.finanzas (
  id              bigint generated always as identity primary key,
  publicado       boolean not null default true,
  fecha           date not null default current_date,
  tipo            text not null check (tipo in ('ingreso','gasto')),
  concepto        text not null check (length(concepto) between 2 and 160),
  monto           numeric(16,2) not null check (monto > 0),
  moneda          text not null default 'PYG' check (moneda in ('PYG','USD')),
  comprobante_url text not null default '' check (comprobante_url = '' or comprobante_url ~ '^https?://'),
  notas_internas  text not null default '',
  cargado_por     text not null default '',
  actualizado     timestamptz not null default now()
);

-- ---------- Tablas privadas (nunca se publican)

create table if not exists public.pedidos (
  id             text primary key,
  recibido       timestamptz not null default now(),
  estado_gestion text not null default 'nuevo' check (estado_gestion in ('nuevo','contactado','derivado','resuelto','descartado')),
  necesidades    text not null default '',
  personas       text not null default '',
  ciudad         text not null default '',
  barrio         text not null default '',
  nombre         text not null default '',
  contacto       text not null default '',
  comentario     text not null default '',
  derivado_a     text not null default '',
  responsable    text not null default '',
  notas          text not null default '',
  resuelto_en    timestamptz
);

create table if not exists public.ofertas (
  id             text primary key,
  recibido       timestamptz not null default now(),
  estado_gestion text not null default 'nuevo' check (estado_gestion in ('nuevo','contactado','derivado','resuelto','descartado')),
  ofrece         text not null default '',
  detalle        text not null default '',
  ciudad         text not null default '',
  disponibilidad text not null default '',
  nombre         text not null default '',
  contacto       text not null default '',
  comentario     text not null default '',
  derivado_a     text not null default '',
  responsable    text not null default '',
  notas          text not null default '',
  resuelto_en    timestamptz
);

-- Ofertas públicas: quien ofrece ayuda puede pedir que su oferta se publique con su contacto.
-- publicar  = la persona lo pidió y dio su permiso en el formulario.
-- publicado = se muestra en la app. Se activa sola al enviarla si tiene nombre y ciudad y no parece
--             publicidad o estafa; se apaga sola con 3 reportes. No hace falta un moderador.
alter table public.ofertas add column if not exists publicar  boolean not null default false;
alter table public.ofertas add column if not exists publicado boolean not null default false;
alter table public.ofertas drop constraint if exists ofertas_publicado_con_permiso;
alter table public.ofertas add constraint ofertas_publicado_con_permiso check (not publicado or publicar);
create index if not exists ofertas_pub_idx on public.ofertas (recibido desc) where publicado;

-- Avisos de la comunidad: tablón corto, sin respuestas. Se publican solos como "reporte ciudadano",
-- vencen a las 48 horas y se ocultan con 3 reportes. El teléfono se muestra solo si la persona lo elige.
create table if not exists public.comunidad (
  id               text primary key,
  recibido         timestamptz not null default now(),
  publicado        boolean not null default false,
  tipo             text not null check (tipo in ('lugar','aviso','app')),
  texto            text not null check (length(texto) between 10 and 300),
  nombre           text not null default '',
  ciudad           text not null default '',
  departamento     text not null default '',
  contacto         text not null default '',
  mostrar_contacto boolean not null default false
);
create index if not exists comunidad_pub_idx on public.comunidad (recibido desc) where publicado;

create table if not exists public.reportes (
  id             text primary key,
  recibido       timestamptz not null default now(),
  estado_gestion text not null default 'nuevo' check (estado_gestion in ('nuevo','contactado','derivado','resuelto','descartado')),
  punto_id       text not null default '',
  punto_nombre   text not null default '',
  motivo         text not null default '',
  texto          text not null default '',
  contacto       text not null default '',
  responsable    text not null default '',
  notas          text not null default '',
  resuelto_en    timestamptz
);

create table if not exists public.moderadores (
  email  text primary key check (email = lower(email)),
  nombre text not null default '',
  rol    text not null default 'moderador' check (rol in ('moderador','admin')),
  activo boolean not null default true
);

-- Límite de envíos por teléfono (anti abuso). Solo lo usa enviar_formulario.
create table if not exists public.limites (
  clave text primary key,
  n     int not null,
  desde timestamptz not null
);

-- Departamentos de cada fila: vacío = vale para todo el país.
alter table public.puntos  add column if not exists departamentos public.lista_deptos not null default '{}';
alter table public.avisos  add column if not exists departamentos public.lista_deptos not null default '{}';
alter table public.canales add column if not exists departamentos public.lista_deptos not null default '{}';
alter table public.pedidos add column if not exists departamento text not null default '';
alter table public.ofertas add column if not exists departamento text not null default '';
alter table public.reportes add column if not exists departamento text not null default '';
-- Bases ya creadas con la lista anterior de categorías:
alter table public.puntos drop constraint if exists puntos_cat_check;
alter table public.puntos add constraint puntos_cat_check check (cat in ('agua','refugio','salud','acopio','alimentos','energia','cajero','inundacion','corte','animales'));

create index if not exists puntos_deptos_idx on public.puntos using gin ((departamentos::text[]));
create index if not exists pedidos_depto_idx on public.pedidos (departamento, estado_gestion);
create index if not exists pedidos_estado_idx  on public.pedidos (estado_gestion, recibido desc);
create index if not exists ofertas_estado_idx  on public.ofertas (estado_gestion, recibido desc);
create index if not exists reportes_estado_idx on public.reportes (estado_gestion, recibido desc);
create index if not exists puntos_pub_idx      on public.puntos (publicado, cat);

-- ---------- Quién es moderador

create or replace function public.es_moderador(min_rol text default 'moderador')
returns boolean language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.moderadores m
    where m.email = lower(coalesce(auth.jwt() ->> 'email', ''))
      and m.activo
      and (min_rol = 'moderador' or m.rol = 'admin')
  );
$$;

-- ---------- Seguridad por filas (RLS)

alter table public.departamentos enable row level security;
alter table public.puntos      enable row level security;
alter table public.avisos      enable row level security;
alter table public.canales     enable row level security;
alter table public.finanzas    enable row level security;
alter table public.pedidos     enable row level security;
alter table public.ofertas     enable row level security;
alter table public.reportes    enable row level security;
alter table public.moderadores enable row level security;
alter table public.limites     enable row level security;
alter table public.noticias    enable row level security;

-- Supabase da por defecto TODOS los permisos (incluido TRUNCATE, que RLS no frena)
-- a anon y authenticated. Se quitan todos y se dan solo los necesarios.
-- El público no toca las tablas: todo pasa por las dos funciones.
revoke all on all tables in schema public from anon, authenticated;
revoke all on all sequences in schema public from anon, authenticated;

-- Moderadores: leen y editan contenido público y gestionan pedidos.
grant select, insert, update on public.puntos, public.avisos, public.canales, public.finanzas, public.departamentos, public.noticias to authenticated;
grant select, update on public.pedidos, public.ofertas, public.reportes to authenticated;
grant select on public.moderadores to authenticated;
grant delete on public.puntos, public.avisos, public.canales, public.finanzas, public.noticias, public.pedidos, public.ofertas, public.reportes to authenticated;

do $$
declare t text;
begin
  foreach t in array array['puntos','avisos','canales','finanzas','departamentos','noticias'] loop
    execute format('drop policy if exists mod_select on public.%I', t);
    execute format('drop policy if exists mod_insert on public.%I', t);
    execute format('drop policy if exists mod_update on public.%I', t);
    execute format('drop policy if exists admin_delete on public.%I', t);
    execute format('create policy mod_select on public.%I for select to authenticated using (public.es_moderador())', t);
    execute format('create policy mod_insert on public.%I for insert to authenticated with check (public.es_moderador())', t);
    execute format('create policy mod_update on public.%I for update to authenticated using (public.es_moderador()) with check (public.es_moderador())', t);
    execute format('create policy admin_delete on public.%I for delete to authenticated using (public.es_moderador(''admin''))', t);
  end loop;
  foreach t in array array['pedidos','ofertas','reportes'] loop
    execute format('drop policy if exists mod_select on public.%I', t);
    execute format('drop policy if exists mod_update on public.%I', t);
    execute format('drop policy if exists admin_delete on public.%I', t);
    execute format('create policy mod_select on public.%I for select to authenticated using (public.es_moderador())', t);
    execute format('create policy mod_update on public.%I for update to authenticated using (public.es_moderador()) with check (public.es_moderador())', t);
    execute format('create policy admin_delete on public.%I for delete to authenticated using (public.es_moderador(''admin''))', t);
  end loop;
end $$;

alter table public.comunidad enable row level security;
revoke all on public.comunidad from anon, authenticated;
grant select, update, delete on public.comunidad to authenticated;
drop policy if exists mod_select on public.comunidad;
drop policy if exists mod_update on public.comunidad;
drop policy if exists admin_delete on public.comunidad;
create policy mod_select on public.comunidad for select to authenticated using ((select public.es_moderador()));
create policy mod_update on public.comunidad for update to authenticated using ((select public.es_moderador())) with check ((select public.es_moderador()));
create policy admin_delete on public.comunidad for delete to authenticated using ((select public.es_moderador('admin')));

drop policy if exists ver_propio on public.moderadores;
create policy ver_propio on public.moderadores for select to authenticated
  using (email = lower(coalesce((select auth.jwt()) ->> 'email', '')) or (select public.es_moderador('admin')));

-- ---------- Disparadores: fecha de cierre y de actualización

create or replace function public.al_cerrar() returns trigger language plpgsql set search_path = '' as $$
begin
  if new.estado_gestion in ('resuelto','descartado') and new.resuelto_en is null then new.resuelto_en := now(); end if;
  if new.estado_gestion not in ('resuelto','descartado') then new.resuelto_en := null; end if;
  return new;
end $$;

create or replace function public.al_actualizar() returns trigger language plpgsql set search_path = '' as $$
begin new.actualizado := now(); return new; end $$;

drop trigger if exists t_cierre on public.pedidos;  create trigger t_cierre before update on public.pedidos  for each row execute function public.al_cerrar();
drop trigger if exists t_cierre on public.ofertas;  create trigger t_cierre before update on public.ofertas  for each row execute function public.al_cerrar();
drop trigger if exists t_cierre on public.reportes; create trigger t_cierre before update on public.reportes for each row execute function public.al_cerrar();
drop trigger if exists t_act on public.puntos;   create trigger t_act before update on public.puntos   for each row execute function public.al_actualizar();
drop trigger if exists t_act on public.avisos;   create trigger t_act before update on public.avisos   for each row execute function public.al_actualizar();
drop trigger if exists t_act on public.canales;  create trigger t_act before update on public.canales  for each row execute function public.al_actualizar();
drop trigger if exists t_act on public.finanzas; create trigger t_act before update on public.finanzas for each row execute function public.al_actualizar();
drop trigger if exists t_act on public.noticias; create trigger t_act before update on public.noticias for each row execute function public.al_actualizar();
drop trigger if exists t_act on public.departamentos; create trigger t_act before update on public.departamentos for each row execute function public.al_actualizar();

-- ---------- Función pública 1: datos para la app (una sola consulta)

create or replace function public.datos_publicos()
returns json language sql stable security definer set search_path = public as $$
  select json_build_object(
    'generado', to_char(now() at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"'),
    'avisos', coalesce((
      select json_agg(json_build_object('id', id, 'titulo', titulo, 'texto', texto, 'estado', estado,
                                        'fecha', fecha, 'fuente', fuente, 'fuente_url', fuente_url,
                                        'departamentos', array_to_string(departamentos, ', ')) order by orden, fecha desc)
      from public.avisos where publicado), '[]'::json),
    'puntos', coalesce((
      select json_agg(json_build_object('id', id, 'cat', cat, 'nombre', nombre, 'ciudad', ciudad, 'zona', zona,
                                        'direccion', direccion, 'lat', coalesce(lat::text, ''), 'lng', coalesce(lng::text, ''),
                                        'horario', horario, 'telefono', telefono, 'estado', estado, 'operativo', operativo,
                                        'detalle', detalle, 'fuente', fuente, 'fuente_url', fuente_url, 'verificado', verificado,
                                        'departamentos', array_to_string(departamentos, ', '))
                      order by cat, nombre)
      from public.puntos where publicado
        and not (cat = 'cajero' and estado = 'reporte' and actualizado < now() - interval '6 hours')), '[]'::json),
    'canales', coalesce((
      select json_agg(json_build_object('id', id, 'grupo', grupo, 'nombre', nombre, 'detalle', detalle,
                                        'tel', tel, 'url', url, 'fuente', fuente,
                                        'departamentos', array_to_string(departamentos, ', ')) order by orden, nombre)
      from public.canales where publicado), '[]'::json),
    'noticias', coalesce((
      select json_agg(json_build_object('id', id, 'titulo', titulo, 'resumen', resumen, 'fuente', fuente, 'fuente_url', fuente_url,
                                        'fecha', to_char(fecha at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"'),
                                        'estado', estado, 'origen', origen,
                                        'departamentos', array_to_string(departamentos, ', ')) order by fecha desc)
      from (select * from public.noticias where publicado and fecha > now() - interval '10 days' order by fecha desc limit 40) n), '[]'::json),
    'ofertas', coalesce((
      select json_agg(json_build_object('id', id, 'ofrece', ofrece, 'detalle', detalle, 'departamento', departamento, 'ciudad', ciudad,
                                        'disponibilidad', disponibilidad, 'nombre', nombre, 'contacto', contacto,
                                        'fecha', to_char(recibido at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"')) order by recibido desc)
      from (select * from public.ofertas
            where publicar and publicado and estado_gestion not in ('resuelto','descartado') and recibido > now() - interval '14 days'
            order by recibido desc limit 200) o), '[]'::json),
    'comunidad', coalesce((
      select json_agg(json_build_object('id', id, 'tipo', tipo, 'texto', texto, 'nombre', nombre, 'ciudad', ciudad,
                                        'departamento', departamento, 'contacto', case when mostrar_contacto then contacto else '' end,
                                        'fecha', to_char(recibido at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"')) order by recibido desc)
      from (select * from public.comunidad where publicado and recibido > now() - interval '48 hours' order by recibido desc limit 100) c), '[]'::json),
    'deptos', coalesce((
      select json_agg(json_build_object('nombre', nombre, 'emergencia', emergencia, 'nota', nota, 'fuente_url', fuente_url) order by nombre)
      from public.departamentos), '[]'::json),
    'finanzas', json_build_object(
      'totales', coalesce((
        select json_agg(json_build_object('moneda', moneda, 'ingresos', ing, 'gastos', gas))
        from (select moneda,
                     coalesce(sum(monto) filter (where tipo = 'ingreso'), 0) as ing,
                     coalesce(sum(monto) filter (where tipo = 'gasto'), 0)   as gas
              from public.finanzas where publicado group by moneda) s), '[]'::json),
      'movimientos', coalesce((
        select json_agg(json_build_object('fecha', fecha, 'tipo', tipo, 'concepto', concepto, 'monto', monto,
                                          'moneda', moneda, 'comprobante_url', comprobante_url) order by fecha desc, id desc)
        from (select * from public.finanzas where publicado order by fecha desc, id desc limit 30) f), '[]'::json)
    )
  );
$$;

-- Texto plano de largo máximo, sin caracteres de control ni fórmulas de planilla.
create or replace function public.texto(v text, maximo int)
returns text language sql immutable set search_path = '' as $$
  select case when t ~ '^[=+\-@]' then '''' || t else t end
  from (select left(btrim(regexp_replace(coalesce(v, ''), '[[:cntrl:][:space:]]+', ' ', 'g')), maximo) as t) s;
$$;

-- ---------- Función pública 2: recibir formularios con validación y límite

create or replace function public.enviar_formulario(datos jsonb)
returns json language plpgsql volatile security definer set search_path = public as $$
declare
  v_tipo     text := datos ->> 'tipo';
  v_contacto text := left(btrim(regexp_replace(coalesce(datos ->> 'contacto', ''), '[^0-9+() -]', '', 'g')), 20);  -- solo caracteres de teléfono
  v_digitos  text;
  v_clave    text;
  v_limite   int;
  v_usado    public.limites;
  v_id       text;
  v_depto    text := coalesce(datos ->> 'departamento', '');
begin
  if not exists (select 1 from public.departamentos d where d.nombre = v_depto) then v_depto := ''; end if;
  v_digitos := regexp_replace(v_contacto, '\D', '', 'g');
  if coalesce(datos ->> 'web', '') <> '' then
    return json_build_object('ok', true, 'id', 'OK');      -- campo trampa: un bot, no se guarda
  end if;
  if v_tipo is null or v_tipo not in ('pedido','oferta','reporte','comunidad') then
    return json_build_object('ok', false, 'error', 'tipo');
  end if;
  if v_tipo not in ('reporte','comunidad') and length(v_digitos) < 6 then
    return json_build_object('ok', false, 'error', 'contacto');
  end if;

  -- Hasta 5 envíos por teléfono cada 10 minutos (60 para reportes sin contacto).
  v_clave  := case when v_digitos <> '' then 'tel:' || v_digitos else 'anon:' || v_tipo end;
  v_limite := case when v_digitos <> '' then 5 else 60 end;
  insert into public.limites as l (clave, n, desde) values (v_clave, 0, now())
    on conflict (clave) do nothing;
  select * into v_usado from public.limites l where l.clave = v_clave for update;
  if v_usado.desde < now() - interval '10 minutes' then
    update public.limites l set n = 1, desde = now() where l.clave = v_clave;
  elsif v_usado.n >= v_limite then
    return json_build_object('ok', false, 'error', 'limite');
  else
    update public.limites l set n = l.n + 1 where l.clave = v_clave;
  end if;

  v_id := upper(left(v_tipo, 1)) || '-' || upper(substr(md5(random()::text || clock_timestamp()::text), 1, 6));

  if v_tipo = 'pedido' then
    insert into public.pedidos (id, departamento, necesidades, personas, ciudad, barrio, nombre, contacto, comentario)
    values (v_id, v_depto, public.texto(datos ->> 'necesidades', 200), public.texto(datos ->> 'personas', 20),
            public.texto(datos ->> 'ciudad', 60), public.texto(datos ->> 'barrio', 80), public.texto(datos ->> 'nombre', 60),
            v_contacto, public.texto(datos ->> 'comentario', 300));
  elsif v_tipo = 'oferta' then
    insert into public.ofertas (id, departamento, ofrece, detalle, ciudad, disponibilidad, nombre, contacto, comentario, publicar)
    values (v_id, v_depto, public.texto(datos ->> 'ofrece', 200), public.texto(datos ->> 'detalle', 120),
            public.texto(datos ->> 'ciudad', 60), public.texto(datos ->> 'disponibilidad', 40), public.texto(datos ->> 'nombre', 60),
            v_contacto, public.texto(datos ->> 'comentario', 300), coalesce(datos ->> 'publicar', '') = 'true');
    -- Publicación automática: con permiso, nombre y ciudad, y sin enlaces ni palabras típicas de estafas.
    update public.ofertas o set publicado = true
     where o.id = v_id and o.publicar and o.nombre <> '' and o.ciudad <> ''
       and (o.ofrece || ' ' || o.detalle || ' ' || o.nombre || ' ' || o.ciudad) !~* '(https?:|www\.|\.com|\.net|\.py/|t\.me|pr[eé]stamo|cr[eé]dito|inversi[oó]n|cripto|bitcoin|gan[aá] dinero|casino|apuesta)';
  elsif v_tipo = 'comunidad' then
    if (datos ->> 'clase') is null or (datos ->> 'clase') not in ('lugar','aviso','app')
       or length(public.texto(datos ->> 'texto', 300)) < 10 or public.texto(datos ->> 'ciudad', 60) = '' or v_depto = '' then
      return json_build_object('ok', false, 'error', 'aviso');
    end if;
    insert into public.comunidad (id, tipo, texto, nombre, ciudad, departamento, contacto, mostrar_contacto, publicado)
    values (v_id, datos ->> 'clase', public.texto(datos ->> 'texto', 300), public.texto(datos ->> 'nombre', 40),
            public.texto(datos ->> 'ciudad', 60), v_depto, v_contacto, coalesce(datos ->> 'mostrar_contacto', '') = 'true',
            (public.texto(datos ->> 'texto', 300) || ' ' || public.texto(datos ->> 'nombre', 40) || ' ' || public.texto(datos ->> 'ciudad', 60))
              !~* '(https?:|www\.|\.com|\.net|\.py/|t\.me|pr[eé]stamo|cr[eé]dito|inversi[oó]n|cripto|bitcoin|gan[aá] dinero|casino|apuesta|transfer[ií]|dep[oó]sit[aáeo]|giro)');
  else
    insert into public.reportes (id, departamento, punto_id, punto_nombre, motivo, texto, contacto)
    values (v_id, v_depto, public.texto(datos ->> 'punto_id', 40), public.texto(datos ->> 'punto_nombre', 160),
            public.texto(datos ->> 'motivo', 80), public.texto(datos ->> 'texto', 300), v_contacto);
    -- Una oferta con 3 reportes se oculta sola.
    if (datos ->> 'punto_id') like 'oferta:%' then
      update public.ofertas o set publicado = false
       where 'oferta:' || o.id = datos ->> 'punto_id'
         and (select count(*) from public.reportes r where r.punto_id = datos ->> 'punto_id') >= 3;
    end if;
    -- Aviso de cajero: se publica al instante como "reporte ciudadano" y vence a las 6 horas.
    if (datos ->> 'punto_id') like 'aviso:%' then
      update public.comunidad c set publicado = false
       where 'aviso:' || c.id = datos ->> 'punto_id'
         and (select count(*) from public.reportes r where r.punto_id = datos ->> 'punto_id') >= 3;
    end if;
    if (datos ->> 'punto_id') = 'cajero' and v_depto <> '' and length(public.texto(datos ->> 'punto_nombre', 160)) >= 3 then
      insert into public.puntos (id, publicado, cat, nombre, estado, operativo, detalle, fuente, verificado, verificado_por, departamentos)
      values ('k-' || lower(substr(v_id, 3)), true, 'cajero', public.texto(datos ->> 'punto_nombre', 160), 'reporte',
              case when (datos ->> 'motivo') ilike '%entrega dinero%' then 'si' when (datos ->> 'motivo') ilike '%no tiene dinero%' then 'parcial' else 'no' end,
              'Lo avisó una persona desde la app. Nadie lo verificó.', 'Reporte ciudadano',
              to_char(now() at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"'), 'aviso ciudadano', array[v_depto]);
    end if;
  end if;
  return json_build_object('ok', true, 'id', v_id);
end $$;

-- ---------- Funciones para moderadores

-- Marca un lugar o aviso como verificado ahora, con el email de quien verificó.
create or replace function public.verificar(tabla text, fila text)
returns text language plpgsql security definer set search_path = public as $$
declare ahora text := to_char(now() at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"');
begin
  if not public.es_moderador() then raise exception 'No autorizado'; end if;
  if tabla = 'puntos' then
    update public.puntos set verificado = ahora, verificado_por = coalesce(auth.jwt() ->> 'email', '') where id = fila;
  elsif tabla = 'avisos' then
    update public.avisos set fecha = ahora where id = fila;
  elsif tabla = 'noticias' then
    update public.noticias set estado = 'confirmado' where id = fila;
  else
    raise exception 'Tabla no válida';
  end if;
  return ahora;
end $$;

-- Borra pedidos, ofertas y reportes cerrados hace más de 30 días.
create or replace function public.borrar_datos_vencidos()
returns int language plpgsql security definer set search_path = public as $$
declare n int := 0; k int;
begin
  delete from public.pedidos  where resuelto_en < now() - interval '30 days'; get diagnostics k = row_count; n := n + k;
  delete from public.ofertas  where resuelto_en < now() - interval '30 days'; get diagnostics k = row_count; n := n + k;
  delete from public.reportes where resuelto_en < now() - interval '30 days'; get diagnostics k = row_count; n := n + k;
  delete from public.comunidad where recibido < now() - interval '30 days';
  delete from public.limites  where desde < now() - interval '1 day';
  return n;
end $$;

-- ---------- Permisos de ejecución

revoke execute on all functions in schema public from public, anon, authenticated;
grant execute on function public.datos_publicos() to anon, authenticated;
grant execute on function public.enviar_formulario(jsonb) to anon, authenticated;
grant execute on function public.es_moderador(text) to authenticated;
grant execute on function public.verificar(text, text) to authenticated;

-- ---------- Limpieza automática diaria (opcional)
-- En Supabase: Database > Extensions > activar pg_cron. Después ejecutar:
--   select cron.schedule('borrar-datos-vencidos', '0 9 * * *', 'select public.borrar_datos_vencidos()');
