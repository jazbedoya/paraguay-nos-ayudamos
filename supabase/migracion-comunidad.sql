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
alter table public.comunidad enable row level security;
revoke all on public.comunidad from anon, authenticated;
grant select, update, delete on public.comunidad to authenticated;
drop policy if exists mod_select on public.comunidad;
drop policy if exists mod_update on public.comunidad;
drop policy if exists admin_delete on public.comunidad;
create policy mod_select on public.comunidad for select to authenticated using ((select public.es_moderador()));
create policy mod_update on public.comunidad for update to authenticated using ((select public.es_moderador())) with check ((select public.es_moderador()));
create policy admin_delete on public.comunidad for delete to authenticated using ((select public.es_moderador('admin')));
do $mig$
declare d text;
begin
  d := pg_get_functiondef('public.enviar_formulario(jsonb)'::regprocedure);
  if position($a$v_tipo not in ('pedido','oferta','reporte')$a$ in d) = 0 then raise exception 'ancla public.enviar_ 0'; end if;
  d := replace(d, $a$v_tipo not in ('pedido','oferta','reporte')$a$, $b$v_tipo not in ('pedido','oferta','reporte','comunidad')$b$);
  if position($a$  else
    insert into public.reportes (id,$a$ in d) = 0 then raise exception 'ancla public.enviar_ 1'; end if;
  d := replace(d, $a$  else
    insert into public.reportes (id,$a$, $b$  elsif v_tipo = 'comunidad' then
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
    insert into public.reportes (id,$b$);
  if position($a$    if (datos ->> 'punto_id') = 'cajero'$a$ in d) = 0 then raise exception 'ancla public.enviar_ 2'; end if;
  d := replace(d, $a$    if (datos ->> 'punto_id') = 'cajero'$a$, $b$    if (datos ->> 'punto_id') like 'aviso:%' then
      update public.comunidad c set publicado = false
       where 'aviso:' || c.id = datos ->> 'punto_id'
         and (select count(*) from public.reportes r where r.punto_id = datos ->> 'punto_id') >= 3;
    end if;
    if (datos ->> 'punto_id') = 'cajero'$b$);
  execute d;
  d := pg_get_functiondef('public.datos_publicos()'::regprocedure);
  if position($a$    'deptos', coalesce(($a$ in d) = 0 then raise exception 'ancla public.datos_p 0'; end if;
  d := replace(d, $a$    'deptos', coalesce(($a$, $b$    'comunidad', coalesce((
      select json_agg(json_build_object('id', id, 'tipo', tipo, 'texto', texto, 'nombre', nombre, 'ciudad', ciudad,
                                        'departamento', departamento, 'contacto', case when mostrar_contacto then contacto else '' end,
                                        'fecha', to_char(recibido at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"')) order by recibido desc)
      from (select * from public.comunidad where publicado and recibido > now() - interval '48 hours' order by recibido desc limit 100) c), '[]'::json),
    'deptos', coalesce(($b$);
  execute d;
  d := pg_get_functiondef('public.borrar_datos_vencidos()'::regprocedure);
  if position($a$  delete from public.limites  where desde < now() - interval '1 day';$a$ in d) = 0 then raise exception 'ancla public.borrar_ 0'; end if;
  d := replace(d, $a$  delete from public.limites  where desde < now() - interval '1 day';$a$, $b$  delete from public.comunidad where recibido < now() - interval '30 days';
  delete from public.limites  where desde < now() - interval '1 day';$b$);
  execute d;
end $mig$;
revoke execute on all functions in schema public from public, anon, authenticated;
grant execute on function public.datos_publicos() to anon, authenticated;
grant execute on function public.enviar_formulario(jsonb) to anon, authenticated;
grant execute on function public.es_moderador(text) to authenticated;
grant execute on function public.verificar(text, text) to authenticated;
do $mig$
declare d text;
begin
  d := pg_get_functiondef('public.enviar_formulario(jsonb)'::regprocedure);
  if position($a$if v_tipo <> 'reporte' and length(v_digitos) < 6 then$a$ in d) = 0 then raise exception 'ancla'; end if;
  execute replace(d, $a$if v_tipo <> 'reporte' and length(v_digitos) < 6 then$a$, $b$if v_tipo not in ('reporte','comunidad') and length(v_digitos) < 6 then$b$);
end $mig$;
