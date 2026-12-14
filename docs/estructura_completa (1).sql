-- CÓMO RECUPERAR (ejecutado sin errores en un proyecto de prueba el 14 de diciembre de 2026)
-- 1. No hay que sustituir nada: los permisos salen de la tabla acceso_apps.
-- 2. Ejecutar todo en un proyecto NUEVO y vacío de Supabase.
-- 3. Crear las cuentas, y las filas de acceso_apps y duenos.
-- 4. Cargar los datos desde los respaldos.
-- 5. Crear los secretos en Vault, publicar la función de UnidadP (supabase/functions/respaldo-semanal) con el nombre bright-service
--    y activar las tareas del final, cambiando la dirección del proyecto.
-- 6. Cambiar la dirección y la clave pública en las tres apps y en el selector.
-- No incluye: datos, cuentas, fotos, comprobantes ni ajustes de inicio de sesión.

-- Estructura de las tres apps (sin datos ni claves). Para un proyecto NUEVO y vacío de Supabase.
set check_function_bodies = off;
create extension if not exists pg_net;
create extension if not exists pg_cron;

-- Secuencias
create sequence public.prestamos_respaldos_id_seq;

-- Tablas
create table public.abonos (id bigint generated always as identity not null, cliente_id bigint not null, monto numeric not null, created_at timestamp with time zone default now(), medio text);
create table public.acceso_apps (user_id uuid not null, app text not null, rol text not null);
create table public.ajustes (id integer default 1 not null, banco text, titular text, cuenta text, nota text, dinero_cuenta numeric default 0 not null, dinero_efectivo numeric default 0 not null, dinero_invertido numeric default 0 not null, invertido_desde timestamp with time zone default now() not null);
create table public.ap_datos (id integer default 1 not null, "json" jsonb default '{"people": [], "projects": []}'::jsonb not null, version integer default 1 not null, updated_at timestamp with time zone default now() not null);
create table public.ap_respaldos (id bigint generated always as identity not null, version integer, "json" jsonb, creado timestamp with time zone default now());
create table public.clientes (id bigint generated always as identity not null, nombre text not null, telefono text, created_at timestamp with time zone default now(), persona_id uuid, activo boolean default true not null);
create table public.compra_items (id bigint generated always as identity not null, compra_id bigint not null, producto_id bigint, nombre text not null, cantidad integer not null);
create table public.compras (id bigint generated always as identity not null, created_at timestamp with time zone default now(), costo numeric default 0 not null, pagada boolean default false not null, pagada_el timestamp with time zone, usuario_email text, medio_pago text);
create table public.destinatarios_lista (id bigint generated always as identity not null, nombre text not null, telefono text not null, activo boolean default true not null, orden integer default 0 not null);
create table public.duenos (email text not null);
create table public.lotes (id bigint generated always as identity not null, producto_id bigint not null, caduca date not null, cantidad integer default 0 not null, created_at timestamp with time zone default now());
create table public.personas (id uuid default gen_random_uuid() not null, nombre text not null, telefono text, activo boolean default true not null, id_prestamos text, id_aportaciones text, creado timestamp with time zone default now() not null);
create table public.prestamos_datos (id integer default 1 not null, "json" jsonb not null, version integer default 1 not null, updated_at timestamp with time zone default now() not null);
create table public.prestamos_respaldos (id bigint default nextval('public.prestamos_respaldos_id_seq'::regclass) not null, version integer, "json" jsonb, creado timestamp with time zone default now());
create table public.prestamos_socio (id integer default 1 not null, "json" jsonb default '{}'::jsonb not null, version integer default 1 not null, updated_at timestamp with time zone default now() not null);
create table public.productos (id bigint generated always as identity not null, nombre text not null, precio numeric default 0 not null, cantidad integer default 0 not null, created_at timestamp with time zone default now(), imagen_url text, minimo integer default 0 not null, posicion integer, tiene_caducidad boolean default false not null, caduca date);
create table public.tienda_respaldos (id bigint generated always as identity not null, creado timestamp with time zone default now() not null, datos jsonb not null);
create table public.venta_items (id bigint generated always as identity not null, venta_id bigint not null, producto_id bigint, nombre text not null, precio numeric not null, cantidad integer not null);
create table public.venta_lotes (id bigint generated always as identity not null, venta_item_id bigint not null, lote_id bigint, caduca date not null, cantidad integer not null);
create table public.ventas (id bigint generated always as identity not null, created_at timestamp with time zone default now(), total numeric default 0 not null, cliente_id bigint, a_credito boolean default false not null, usuario_email text, es_saldo_anterior boolean default false not null, suma_efectivo boolean default false not null);

-- Llaves y reglas
alter table public.abonos add constraint abonos_medio_check CHECK ((medio = ANY (ARRAY['efectivo'::text, 'cuenta'::text])));
alter table public.abonos add constraint abonos_monto_check CHECK ((monto > (0)::numeric));
alter table public.abonos add constraint abonos_pkey PRIMARY KEY (id);
alter table public.acceso_apps add constraint acceso_apps_app_check CHECK ((app = ANY (ARRAY['prestamos'::text, 'aportaciones'::text, 'tienda'::text])));
alter table public.acceso_apps add constraint acceso_apps_pkey PRIMARY KEY (user_id, app);
alter table public.acceso_apps add constraint acceso_apps_rol_check CHECK ((rol = ANY (ARRAY['dueno'::text, 'socio'::text, 'vendedor'::text])));
alter table public.ajustes add constraint ajustes_id_check CHECK ((id = 1));
alter table public.ajustes add constraint ajustes_pkey PRIMARY KEY (id);
alter table public.ap_datos add constraint ap_datos_id_check CHECK ((id = 1));
alter table public.ap_datos add constraint ap_datos_pkey PRIMARY KEY (id);
alter table public.ap_respaldos add constraint ap_respaldos_pkey PRIMARY KEY (id);
alter table public.clientes add constraint clientes_persona_id_key UNIQUE (persona_id);
alter table public.clientes add constraint clientes_pkey PRIMARY KEY (id);
alter table public.compra_items add constraint compra_items_cantidad_check CHECK ((cantidad > 0));
alter table public.compra_items add constraint compra_items_pkey PRIMARY KEY (id);
alter table public.compras add constraint compras_costo_check CHECK ((costo >= (0)::numeric));
alter table public.compras add constraint compras_medio_pago_check CHECK ((medio_pago = ANY (ARRAY['efectivo'::text, 'cuenta'::text])));
alter table public.compras add constraint compras_pkey PRIMARY KEY (id);
alter table public.destinatarios_lista add constraint destinatarios_lista_pkey PRIMARY KEY (id);
alter table public.destinatarios_lista add constraint destinatarios_lista_telefono_check CHECK ((telefono ~ '^[0-9]{10}$'::text));
alter table public.duenos add constraint duenos_pkey PRIMARY KEY (email);
alter table public.lotes add constraint lotes_cantidad_check CHECK ((cantidad >= 0));
alter table public.lotes add constraint lotes_pkey PRIMARY KEY (id);
alter table public.personas add constraint personas_id_aportaciones_key UNIQUE (id_aportaciones);
alter table public.personas add constraint personas_id_prestamos_key UNIQUE (id_prestamos);
alter table public.personas add constraint personas_nombre_check CHECK ((length(TRIM(BOTH FROM nombre)) > 0));
alter table public.personas add constraint personas_pkey PRIMARY KEY (id);
alter table public.personas add constraint personas_telefono_check CHECK (((telefono IS NULL) OR (telefono ~ '^[0-9]{10}$'::text)));
alter table public.prestamos_datos add constraint prestamos_datos_id_check CHECK ((id = 1));
alter table public.prestamos_datos add constraint prestamos_datos_pkey PRIMARY KEY (id);
alter table public.prestamos_respaldos add constraint prestamos_respaldos_pkey PRIMARY KEY (id);
alter table public.prestamos_socio add constraint prestamos_socio_id_check CHECK ((id = 1));
alter table public.prestamos_socio add constraint prestamos_socio_pkey PRIMARY KEY (id);
alter table public.productos add constraint productos_pkey PRIMARY KEY (id);
alter table public.productos add constraint productos_posicion_check CHECK (((posicion >= 1) AND (posicion <= 9)));
alter table public.tienda_respaldos add constraint tienda_respaldos_pkey PRIMARY KEY (id);
alter table public.venta_items add constraint venta_items_cantidad_check CHECK ((cantidad > 0));
alter table public.venta_items add constraint venta_items_pkey PRIMARY KEY (id);
alter table public.venta_lotes add constraint venta_lotes_cantidad_check CHECK ((cantidad > 0));
alter table public.venta_lotes add constraint venta_lotes_pkey PRIMARY KEY (id);
alter table public.ventas add constraint ventas_pkey PRIMARY KEY (id);
alter table public.abonos add constraint abonos_cliente_id_fkey FOREIGN KEY (cliente_id) REFERENCES public.clientes(id) ON DELETE CASCADE;
alter table public.acceso_apps add constraint acceso_apps_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;
alter table public.clientes add constraint clientes_persona_id_fkey FOREIGN KEY (persona_id) REFERENCES public.personas(id);
alter table public.compra_items add constraint compra_items_compra_id_fkey FOREIGN KEY (compra_id) REFERENCES public.compras(id) ON DELETE CASCADE;
alter table public.compra_items add constraint compra_items_producto_id_fkey FOREIGN KEY (producto_id) REFERENCES public.productos(id) ON DELETE SET NULL;
alter table public.lotes add constraint lotes_producto_id_fkey FOREIGN KEY (producto_id) REFERENCES public.productos(id) ON DELETE CASCADE;
alter table public.venta_items add constraint venta_items_producto_id_fkey FOREIGN KEY (producto_id) REFERENCES public.productos(id) ON DELETE SET NULL;
alter table public.venta_items add constraint venta_items_venta_id_fkey FOREIGN KEY (venta_id) REFERENCES public.ventas(id) ON DELETE CASCADE;
alter table public.venta_lotes add constraint venta_lotes_lote_id_fkey FOREIGN KEY (lote_id) REFERENCES public.lotes(id) ON DELETE SET NULL;
alter table public.venta_lotes add constraint venta_lotes_venta_item_id_fkey FOREIGN KEY (venta_item_id) REFERENCES public.venta_items(id) ON DELETE CASCADE;
alter table public.ventas add constraint ventas_cliente_id_fkey FOREIGN KEY (cliente_id) REFERENCES public.clientes(id) ON DELETE SET NULL;

-- Índices
CREATE INDEX lotes_caduca_idx ON public.lotes USING btree (caduca) WHERE (cantidad > 0);
CREATE INDEX lotes_producto_caduca_idx ON public.lotes USING btree (producto_id, caduca);
CREATE INDEX personas_telefono_idx ON public.personas USING btree (telefono);
CREATE UNIQUE INDEX productos_posicion_unico ON public.productos USING btree (posicion) WHERE (posicion IS NOT NULL);
CREATE INDEX venta_lotes_item_idx ON public.venta_lotes USING btree (venta_item_id);

-- Funciones
CREATE OR REPLACE FUNCTION public.agregar_lote(p_producto_id bigint, p_caduca date, p_cantidad integer DEFAULT NULL::integer, p_sumar boolean DEFAULT false)
 RETURNS void
 LANGUAGE plpgsql
AS $function$
declare prod productos%rowtype; qty integer;
begin
  if not es_dueno() then raise exception 'Solo el dueño puede agregar lotes'; end if;
  if p_caduca is null then raise exception 'Falta la fecha de caducidad'; end if;
  select * into prod from productos where id = p_producto_id for update;
  if not found then raise exception 'Producto no encontrado'; end if;
  -- Sin cantidad: el lote toma las piezas que hoy no tienen fecha (inventario menos lo que ya está en lotes)
  qty := coalesce(p_cantidad, greatest(prod.cantidad - coalesce((select sum(l.cantidad) from lotes l where l.producto_id = prod.id), 0), 0)::integer);
  if qty <= 0 then return; end if;
  insert into lotes (producto_id, caduca, cantidad) values (p_producto_id, p_caduca, qty);
  if p_sumar then update productos set cantidad = cantidad + qty where id = p_producto_id; end if;
end;
$function$
;
CREATE OR REPLACE FUNCTION public.asignar_lugar(p_producto_id bigint, p_lugar integer)
 RETURNS void
 LANGUAGE plpgsql
AS $function$
declare anterior integer; otro bigint;
begin
  select posicion into anterior from productos where id = p_producto_id;
  update productos set posicion = null where id = p_producto_id;
  if p_lugar is not null then
    select id into otro from productos where posicion = p_lugar;
    if otro is not null then update productos set posicion = anterior where id = otro; end if;
    update productos set posicion = p_lugar where id = p_producto_id;
  end if;
end;
$function$
;
CREATE OR REPLACE FUNCTION public.cambiar_medio_abono(p_abono_id bigint, p_medio text)
 RETURNS void
 LANGUAGE plpgsql
AS $function$
declare a abonos%rowtype;
begin
  if not es_dueno() then raise exception 'Solo el dueño puede cambiar el medio de un abono'; end if;
  if p_medio is null or p_medio not in ('efectivo', 'cuenta') then raise exception 'Elige efectivo o cuenta'; end if;
  select * into a from abonos where id = p_abono_id for update;
  if not found then raise exception 'Abono no encontrado'; end if;
  if a.medio is not distinct from p_medio then return; end if;
  -- Un abono viejo, sin medio guardado, solo se anota: no mueve dinero
  if a.medio is not null then
    update ajustes
    set dinero_efectivo = dinero_efectivo - case when a.medio = 'efectivo' then a.monto else 0 end + case when p_medio = 'efectivo' then a.monto else 0 end,
        dinero_cuenta = dinero_cuenta - case when a.medio = 'cuenta' then a.monto else 0 end + case when p_medio = 'cuenta' then a.monto else 0 end
    where id = 1;
    if not found then raise exception 'Falta la fila de ajustes'; end if;
  end if;
  update abonos set medio = p_medio where id = a.id;
end;
$function$
;
CREATE OR REPLACE FUNCTION public.catalogo()
 RETURNS TABLE(id bigint, nombre text, precio numeric, imagen_url text, posicion integer)
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select p.id, p.nombre, p.precio, p.imagen_url, p.posicion
  from productos p where p.cantidad > 0 order by p.posicion nulls last, p.nombre;
$function$
;
CREATE OR REPLACE FUNCTION public.cliente_actualiza_persona()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare p public.personas;
begin
  select * into p from personas where id = new.persona_id;
  if not found or (p.nombre = new.nombre and p.telefono is not distinct from new.telefono) then return new; end if;
  if new.telefono is distinct from p.telefono and new.telefono is not null and exists (select 1 from personas where telefono = new.telefono and id <> p.id) then raise exception 'Ese teléfono ya es de otra persona.'; end if;
  update personas set nombre = new.nombre, telefono = new.telefono where id = p.id;
  return new;
end $function$
;
CREATE OR REPLACE FUNCTION public.cliente_desactivar()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin update clientes set activo = false where id = old.id; return null; end $function$
;
CREATE OR REPLACE FUNCTION public.cliente_ligar_persona()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare p public.personas; c public.clientes;
begin
  if coalesce(auth.role(), '') in ('anon', 'authenticated') and not public.es_dueno() then return new; end if;
  new.nombre := trim(new.nombre);
  new.telefono := nullif(regexp_replace(coalesce(new.telefono, ''), '\D', '', 'g'), '');
  if new.telefono is not null then
    select * into p from personas where telefono = new.telefono order by (nombre_norm(nombre) = nombre_norm(new.nombre)) desc, creado limit 1;
    if found and nombre_norm(p.nombre) <> nombre_norm(new.nombre) then raise exception 'Ese teléfono ya es de % en la lista de personas. Escribe ese mismo nombre.', p.nombre; end if;
  end if;
  if p.id is null then
    select * into p from personas where nombre_norm(nombre) = nombre_norm(new.nombre) order by (telefono is null) desc, creado limit 1;
    if found and new.telefono is not null and p.telefono is not null then raise exception '% ya está en la lista de personas con otro teléfono.', p.nombre; end if;
  end if;
  if p.id is null then insert into personas (nombre, telefono) values (new.nombre, new.telefono) returning * into p; end if;
  select * into c from clientes where persona_id = p.id;
  if found then
    if c.activo then raise exception 'Ese cliente ya existe: %.', c.nombre; end if;
    update clientes set activo = true, telefono = coalesce(new.telefono, telefono) where id = c.id;
    return null;
  end if;
  new.persona_id := p.id; new.nombre := p.nombre;
  if new.telefono is null then new.telefono := p.telefono;
  elsif p.telefono is null then update personas set telefono = new.telefono where id = p.id;
  end if;
  return new;
end $function$
;
CREATE OR REPLACE FUNCTION public.compras_por_cliente(p_inicio timestamp with time zone, p_fin timestamp with time zone)
 RETURNS TABLE(id_cliente bigint, nombre_cliente text, num_compras bigint, total_comprado numeric)
 LANGUAGE plpgsql
 STABLE
AS $function$
begin
  if not es_dueno() then raise exception 'Solo el dueño puede ver las compras por cliente'; end if;
  return query
  select c.id, c.nombre, count(v.id), coalesce(sum(v.total), 0)
  from clientes c
  join ventas v on v.cliente_id = c.id and v.a_credito and not v.es_saldo_anterior and v.created_at >= p_inicio and v.created_at < p_fin
  group by c.id, c.nombre order by sum(v.total) desc, c.nombre;
end;
$function$
;
CREATE OR REPLACE FUNCTION public.eliminar_abono(p_abono_id bigint)
 RETURNS void
 LANGUAGE plpgsql
AS $function$
declare a abonos%rowtype;
begin
  if not es_dueno() then raise exception 'Solo el dueño puede eliminar abonos'; end if;
  select * into a from abonos where id = p_abono_id for update;
  if not found then raise exception 'Abono no encontrado'; end if;
  delete from abonos where id = a.id;
  if a.medio is not null then
    update ajustes
    set dinero_efectivo = dinero_efectivo - case when a.medio = 'efectivo' then a.monto else 0 end,
        dinero_cuenta = dinero_cuenta - case when a.medio = 'cuenta' then a.monto else 0 end
    where id = 1;
  end if;
end;
$function$
;
CREATE OR REPLACE FUNCTION public.eliminar_compra(p_compra_id bigint)
 RETURNS void
 LANGUAGE plpgsql
AS $function$
declare c compras%rowtype; it record;
begin
  if not es_dueno() then raise exception 'Solo el dueño puede eliminar compras'; end if;
  select * into c from compras where id = p_compra_id for update;
  if not found then raise exception 'Compra no encontrada'; end if;
  -- Se resta del inventario lo que había entrado (primero de los lotes que vencen antes)
  for it in select producto_id, cantidad from compra_items where compra_id = c.id loop
    if it.producto_id is not null then
      perform fijar_inventario(it.producto_id, (select cantidad from productos where id = it.producto_id) - it.cantidad);
    end if;
  end loop;
  -- Si estaba pagada con un medio guardado, el dinero vuelve a esa caja
  if c.pagada and c.medio_pago is not null and c.costo > 0 then
    update ajustes
    set dinero_cuenta = dinero_cuenta + case when c.medio_pago = 'cuenta' then c.costo else 0 end,
        dinero_efectivo = dinero_efectivo + case when c.medio_pago = 'efectivo' then c.costo else 0 end
    where id = 1;
  end if;
  delete from compras where id = c.id;
end;
$function$
;
CREATE OR REPLACE FUNCTION public.eliminar_venta(p_venta_id bigint)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare correo text := lower(auth.jwt() ->> 'email'); ultima bigint; it record; vl record; v ventas%rowtype;
begin
  if not es_tienda() then raise exception 'Sin acceso a la tienda'; end if;
  -- Quien no es dueño solo puede eliminar su última venta
  if not es_dueno() then
    select id into ultima from ventas where usuario_email = correo order by created_at desc, id desc limit 1;
    if ultima is distinct from p_venta_id then raise exception 'Solo puedes eliminar tu última venta'; end if;
  end if;
  select * into v from ventas where id = p_venta_id;
  for it in select producto_id, cantidad from venta_items where venta_id = p_venta_id loop
    if it.producto_id is not null then update productos set cantidad = cantidad + it.cantidad where id = it.producto_id; end if;
  end loop;
  -- Devuelve a cada lote lo que se le había descontado en esa venta
  for vl in
    select l.lote_id, l.cantidad from venta_lotes l join venta_items i on i.id = l.venta_item_id
    where i.venta_id = p_venta_id and l.lote_id is not null
  loop
    update lotes set cantidad = cantidad + vl.cantidad where id = vl.lote_id;
  end loop;
  -- Si la venta había sumado al efectivo, se resta (puede quedar negativo)
  if v.suma_efectivo then update ajustes set dinero_efectivo = dinero_efectivo - v.total where id = 1; end if;
  delete from ventas where id = p_venta_id;
end;
$function$
;
CREATE OR REPLACE FUNCTION public.enviar_respaldo()
 RETURNS bigint
 LANGUAGE plpgsql
AS $function$
declare clave text; destino text; cuerpo text; adjunto text; solicitud bigint;
begin
  select decrypted_secret into clave from vault.decrypted_secrets where name = 'resend_api_key';
  select decrypted_secret into destino from vault.decrypted_secrets where name = 'correo_respaldo';
  cuerpo := texto_respaldo() || E'\n\nSe adjunta la copia completa de la tienda. Guarda este correo; contiene nombres y teléfonos.';
  adjunto := replace(encode(convert_to(tienda_copia()::text, 'UTF8'), 'base64'), E'\n', '');
  select net.http_post(
    url := 'https://api.resend.com/emails',
    headers := jsonb_build_object('Content-Type', 'application/json', 'Authorization', 'Bearer ' || clave),
    body := jsonb_build_object('from', 'Mi tienda <onboarding@resend.dev>', 'to', jsonb_build_array(destino), 'subject', 'Respaldo semanal de la tienda', 'text', cuerpo,
      'attachments', jsonb_build_array(jsonb_build_object('filename', 'tienda-respaldo-' || to_char(now() at time zone 'America/Monterrey', 'YYYY-MM-DD') || '.json', 'content', adjunto))),
    timeout_milliseconds := 15000
  ) into solicitud;
  return solicitud;
end;
$function$
;
CREATE OR REPLACE FUNCTION public.es_dueno()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select public.tiene_rol('tienda', array['dueno']);
$function$
;
CREATE OR REPLACE FUNCTION public.es_tienda()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select public.tiene_rol('tienda', array['dueno', 'vendedor']);
$function$
;
CREATE OR REPLACE FUNCTION public.esquema_publico()
 RETURNS text
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare s text := public.esquema_sql(); correo text; n int := 0;
begin
  for correo in select distinct m[1] from regexp_matches(s, '([A-Za-z0-9._+-]+@[A-Za-z0-9-]+\.[A-Za-z.]{2,})', 'g') m
                where m[1] not like '%@resend.dev' order by 1 loop
    n := n + 1;
    s := replace(s, correo, 'CORREO_' || n);
  end loop;
  return s;
end $function$
;
CREATE OR REPLACE FUNCTION public.esquema_sql()
 RETURNS text
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare s text := ''; x text; nl text := E'\n';
  rel_pub oid := 'public'::regnamespace;
begin
  s := '-- Estructura de las tres apps (sin datos ni claves). Para un proyecto NUEVO y vacío de Supabase.' || nl
    || 'set check_function_bodies = off;' || nl
    || 'create extension if not exists pg_net;' || nl || 'create extension if not exists pg_cron;' || nl;

  select coalesce(string_agg(format('create sequence public.%I;', c.relname), nl order by c.relname), '') into x
    from pg_catalog.pg_class c where c.relnamespace = rel_pub and c.relkind = 'S'
     and not exists (select 1 from pg_catalog.pg_depend d where d.objid = c.oid and d.deptype = 'i');
  s := s || nl || '-- Secuencias' || nl || x || nl;

  select string_agg(t.def, nl order by t.relname) into x from (
    select c.relname, format('create table public.%I (%s);', c.relname, string_agg(
        format('%I %s', a.attname, pg_catalog.format_type(a.atttypid, a.atttypmod))
        || case when a.attidentity = 'a' then ' generated always as identity'
                when a.attidentity = 'd' then ' generated by default as identity'
                when a.attgenerated = 's' then ' generated always as (' || pg_catalog.pg_get_expr(d.adbin, d.adrelid) || ') stored'
                when d.adbin is not null then ' default ' || pg_catalog.pg_get_expr(d.adbin, d.adrelid) else '' end
        || case when a.attnotnull then ' not null' else '' end, ', ' order by a.attnum)) def
      from pg_catalog.pg_class c
      join pg_catalog.pg_attribute a on a.attrelid = c.oid and a.attnum > 0 and not a.attisdropped
      left join pg_catalog.pg_attrdef d on d.adrelid = c.oid and d.adnum = a.attnum
     where c.relnamespace = rel_pub and c.relkind = 'r' group by c.relname) t;
  s := s || nl || '-- Tablas' || nl || x || nl;

  select string_agg(format('alter table public.%I add constraint %I %s;', c.relname, k.conname, pg_catalog.pg_get_constraintdef(k.oid)), nl
           order by (k.contype = 'f'), c.relname, k.conname) into x
    from pg_catalog.pg_constraint k join pg_catalog.pg_class c on c.oid = k.conrelid
   where c.relnamespace = rel_pub and k.contype in ('p','u','c','x','f');
  s := s || nl || '-- Llaves y reglas' || nl || x || nl;

  select coalesce(string_agg(pg_catalog.pg_get_indexdef(i.indexrelid) || ';', nl order by c.relname), '') into x
    from pg_catalog.pg_index i join pg_catalog.pg_class c on c.oid = i.indexrelid
   where c.relnamespace = rel_pub and not exists (select 1 from pg_catalog.pg_constraint k where k.conindid = i.indexrelid);
  s := s || nl || '-- Índices' || nl || x || nl;

  select string_agg(pg_catalog.pg_get_functiondef(p.oid) || ';', nl order by p.proname, p.oid::regprocedure::text) into x
    from pg_catalog.pg_proc p where p.pronamespace = rel_pub and p.prokind = 'f';
  s := s || nl || '-- Funciones' || nl || x || nl;

  select string_agg(format('create view public.%I%s as %s', c.relname,
           case when c.reloptions is null then '' else ' with (' || array_to_string(c.reloptions, ', ') || ')' end,
           pg_catalog.pg_get_viewdef(c.oid)), nl order by c.relname) into x
    from pg_catalog.pg_class c where c.relnamespace = rel_pub and c.relkind = 'v';
  s := s || nl || '-- Vistas' || nl || x || nl;

  select coalesce(string_agg(pg_catalog.pg_get_triggerdef(t.oid) || ';', nl order by c.relname, t.tgname), '') into x
    from pg_catalog.pg_trigger t join pg_catalog.pg_class c on c.oid = t.tgrelid
   where not t.tgisinternal and c.relnamespace = rel_pub;
  s := s || nl || '-- Disparadores' || nl || x || nl;

  select string_agg(format('alter table public.%I enable row level security;', c.relname), nl order by c.relname) into x
    from pg_catalog.pg_class c where c.relnamespace = rel_pub and c.relkind = 'r' and c.relrowsecurity;
  s := s || nl || '-- Seguridad por filas' || nl || x || nl;

  select string_agg(format('create policy %I on %I.%I as %s for %s to %s%s%s;', policyname, schemaname, tablename,
           permissive, cmd, (select string_agg(case when r = 'public' then 'public' else quote_ident(r) end, ', ') from unnest(roles) r),
           case when qual is null then '' else ' using (' || qual || ')' end,
           case when with_check is null then '' else ' with check (' || with_check || ')' end), nl
           order by schemaname, tablename, policyname) into x
    from pg_catalog.pg_policies where schemaname in ('public','storage');
  s := s || nl || '-- Políticas' || nl || x || nl;

  -- Permisos: se quitan los que Supabase da por defecto y se ponen los reales
  select string_agg(q.linea, nl order by q.orden, q.obj, q.linea) into x from (
    select 1 orden, format('%s public.%I', case when c.relkind = 'S' then 'sequence' else 'table' end, c.relname) obj,
           format('revoke all on %s public.%I from public, anon, authenticated, service_role;',
             case when c.relkind = 'S' then 'sequence' else 'table' end, c.relname) linea
      from pg_catalog.pg_class c where c.relnamespace = rel_pub and c.relkind in ('r','v','S')
       and not exists (select 1 from pg_catalog.pg_depend d where d.objid = c.oid and d.deptype = 'i')
    union all
    select 2, c.relname, format('grant %s on %s public.%I to %s;', string_agg(lower(g.privilege_type), ', ' order by g.privilege_type),
             case when c.relkind = 'S' then 'sequence' else 'table' end, c.relname, r.rolname)
      from pg_catalog.pg_class c cross join lateral pg_catalog.aclexplode(c.relacl) g
      join pg_catalog.pg_roles r on r.oid = g.grantee
     where c.relnamespace = rel_pub and c.relkind in ('r','v','S') and r.rolname in ('anon','authenticated','service_role')
       and not exists (select 1 from pg_catalog.pg_depend d where d.objid = c.oid and d.deptype = 'i')
     group by c.relname, c.relkind, r.rolname
    union all
    select 3, p.oid::regprocedure::text, format('revoke all on function %s from public, anon, authenticated, service_role;', p.oid::regprocedure)
      from pg_catalog.pg_proc p where p.pronamespace = rel_pub and p.prokind = 'f'
    union all
    select 4, p.oid::regprocedure::text, format('grant execute on function %s to %s;', p.oid::regprocedure,
             case when g.grantee = 0 then 'public' else quote_ident(r.rolname) end)
      from pg_catalog.pg_proc p cross join lateral pg_catalog.aclexplode(coalesce(p.proacl, pg_catalog.acldefault('f', p.proowner))) g
      left join pg_catalog.pg_roles r on r.oid = g.grantee
     where p.pronamespace = rel_pub and p.prokind = 'f' and (g.grantee = 0 or r.rolname in ('anon','authenticated','service_role'))
  ) q;
  s := s || nl || '-- Permisos' || nl || x || nl;

  select string_agg(format('insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types) values (%L, %L, %L, %L, %L) on conflict (id) do nothing;',
           id, name, public, file_size_limit, allowed_mime_types), nl order by id) into x from storage.buckets;
  s := s || nl || '-- Almacenes de archivos' || nl || coalesce(x, '') || nl;

  select string_agg(format('alter publication supabase_realtime add table %I.%I;', schemaname, tablename), nl order by tablename) into x
    from pg_catalog.pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public';
  s := s || nl || '-- Tiempo real' || nl || coalesce(x, '') || nl;

  s := s || nl || '-- ==== FIN ESTRUCTURA ====' || nl
    || '-- Lo siguiente va comentado: activarlo a mano, después de crear los secretos en Vault.' || nl;
  select string_agg('/* select cron.schedule(' || quote_literal(jobname) || ', ' || quote_literal(schedule) || ', $c$' || command || '$c$); */', nl order by jobname)
    into x from cron.job;
  s := s || coalesce(x, '') || nl;
  select string_agg('-- Secreto en Vault: ' || name, nl order by name) into x from vault.secrets;
  return s || coalesce(x, '') || nl;
end $function$
;
CREATE OR REPLACE FUNCTION public.fijar_deudas_anteriores(items jsonb)
 RETURNS integer
 LANGUAGE plpgsql
AS $function$
declare it jsonb; cid bigint; monto numeric; contador integer := 0;
begin
  if not es_dueno() then raise exception 'Solo el dueño puede cargar deudas anteriores'; end if;
  for it in select value from jsonb_array_elements(items) loop
    cid := (it->>'cliente_id')::bigint;
    monto := coalesce((it->>'monto')::numeric, 0);
    if monto > 0 then
      update ventas set total = monto where cliente_id = cid and es_saldo_anterior;
      if not found then
        insert into ventas (total, cliente_id, a_credito, usuario_email, es_saldo_anterior)
        values (monto, cid, true, lower(auth.jwt() ->> 'email'), true);
      end if;
    else
      delete from ventas where cliente_id = cid and es_saldo_anterior;
    end if;
    contador := contador + 1;
  end loop;
  return contador;
end;
$function$
;
CREATE OR REPLACE FUNCTION public.fijar_inventario(p_producto_id bigint, p_cantidad integer)
 RETURNS void
 LANGUAGE plpgsql
AS $function$
declare prod productos%rowtype; lote lotes%rowtype; falta integer; tomar integer;
begin
  if not es_dueno() then raise exception 'Solo el dueño puede cambiar el inventario'; end if;
  if p_cantidad is null then raise exception 'Falta la cantidad'; end if;
  select * into prod from productos where id = p_producto_id for update;
  if not found then raise exception 'Producto no encontrado'; end if;
  -- Si el inventario baja, se descuenta primero de los lotes que vencen antes
  if p_cantidad < prod.cantidad then
    falta := prod.cantidad - p_cantidad;
    for lote in select * from lotes where producto_id = prod.id and cantidad > 0 order by caduca, id for update loop
      exit when falta <= 0;
      tomar := least(lote.cantidad, falta);
      update lotes set cantidad = cantidad - tomar where id = lote.id;
      falta := falta - tomar;
    end loop;
  end if;
  update productos set cantidad = p_cantidad where id = prod.id;
end;
$function$
;
CREATE OR REPLACE FUNCTION public.guardar_respaldo()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  insert into public.prestamos_respaldos(version, json) values (old.version, old.json);
  delete from public.prestamos_respaldos
   where id <= (select max(id) - 200 from public.prestamos_respaldos);
  return new;
end $function$
;
CREATE OR REPLACE FUNCTION public.invertido_total()
 RETURNS numeric
 LANGUAGE plpgsql
 STABLE
AS $function$
begin
  if not es_dueno() then raise exception 'Solo el dueño puede ver el dinero invertido'; end if;
  return coalesce((select sum(c.costo) from compras c where c.pagada and c.pagada_el >= (select a.invertido_desde from ajustes a where a.id = 1)), 0);
end;
$function$
;
CREATE OR REPLACE FUNCTION public.marcar_compra_pagada(p_compra_id bigint, p_medio text)
 RETURNS void
 LANGUAGE plpgsql
AS $function$
declare c compras%rowtype;
begin
  if not es_dueno() then raise exception 'Solo el dueño puede marcar compras pagadas'; end if;
  select * into c from compras where id = p_compra_id for update;
  if not found then raise exception 'Compra no encontrada'; end if;
  if c.pagada then return; end if;
  if c.costo > 0 and (p_medio is null or p_medio not in ('efectivo', 'cuenta')) then raise exception 'Elige si se pagó de cuenta o de efectivo'; end if;
  update compras set pagada = true, pagada_el = now(), medio_pago = case when c.costo > 0 then p_medio end where id = c.id;
  if c.costo > 0 then
    update ajustes
    set dinero_cuenta = dinero_cuenta - case when p_medio = 'cuenta' then c.costo else 0 end,
        dinero_efectivo = dinero_efectivo - case when p_medio = 'efectivo' then c.costo else 0 end
    where id = 1;
    if not found then raise exception 'Falta la fila de ajustes'; end if;
  end if;
end;
$function$
;
CREATE OR REPLACE FUNCTION public.nombre_norm(t text)
 RETURNS text
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO ''
AS $function$ select trim(regexp_replace(translate(lower(t), 'áéíóúüñ', 'aeiouun'), '\s+', ' ', 'g')) $function$
;
CREATE OR REPLACE FUNCTION public.pasar_dinero(p_destino text, p_monto numeric)
 RETURNS void
 LANGUAGE plpgsql
AS $function$
declare aj ajustes%rowtype;
begin
  if not es_dueno() then raise exception 'Solo el dueño puede pasar dinero'; end if;
  if p_monto is null or p_monto <= 0 then raise exception 'La cantidad debe ser mayor a cero'; end if;
  if p_destino is null or p_destino not in ('cuenta', 'efectivo') then raise exception 'Elige pasar a cuenta o a efectivo'; end if;
  select * into aj from ajustes where id = 1 for update;
  if not found then raise exception 'Falta la fila de ajustes'; end if;
  if p_destino = 'cuenta' then
    if aj.dinero_efectivo < p_monto then raise exception 'No hay suficiente dinero en efectivo'; end if;
    update ajustes set dinero_efectivo = dinero_efectivo - p_monto, dinero_cuenta = dinero_cuenta + p_monto where id = 1;
  else
    if aj.dinero_cuenta < p_monto then raise exception 'No hay suficiente dinero en cuenta'; end if;
    update ajustes set dinero_cuenta = dinero_cuenta - p_monto, dinero_efectivo = dinero_efectivo + p_monto where id = 1;
  end if;
end;
$function$
;
CREATE OR REPLACE FUNCTION public.persona_actualiza_cliente()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  update clientes set nombre = new.nombre, telefono = new.telefono where persona_id = new.id and (nombre, telefono) is distinct from (new.nombre, new.telefono);
  return new;
end $function$
;
CREATE OR REPLACE FUNCTION public.reducir_para_socio(j jsonb)
 RETURNS jsonb
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO ''
AS $function$
  select jsonb_strip_nulls(jsonb_build_object(
    'fondo', j->'fondo',
    'ancla', j->'ancla',
    'clientes', coalesce((
      select jsonb_agg(jsonb_build_object('id', c->'id', 'nombre', c->'nombre'))
      from jsonb_array_elements(coalesce(j->'clientes', '[]'::jsonb)) c
    ), '[]'::jsonb),
    'loans', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', l->'id', 'cid', l->'cid', 'monto', l->'monto', 'tasa', l->'tasa', 'fecha', l->'fecha',
        'tr', l->'tr', 'rs', l->'rs', 'rs0', l->'rs0',
        'mx', (select jsonb_agg(jsonb_build_object('h', m->'h')) from jsonb_array_elements(coalesce(l->'mx', '[]'::jsonb)) m),
        'pagos', coalesce((
          select jsonb_agg(jsonb_build_object('id', p->'id', 'fecha', p->'fecha', 'monto', p->'monto', 'ix', p->'ix'))
          from jsonb_array_elements(coalesce(l->'pagos', '[]'::jsonb)) p
        ), '[]'::jsonb)
      ))
      from jsonb_array_elements(coalesce(j->'loans', '[]'::jsonb)) l
    ), '[]'::jsonb)
  ));
$function$
;
CREATE OR REPLACE FUNCTION public.registrar_abono(p_cliente_id bigint, p_monto numeric, p_medio text)
 RETURNS void
 LANGUAGE plpgsql
AS $function$
begin
  if not es_dueno() then raise exception 'Solo el dueño puede registrar abonos'; end if;
  if p_monto is null or p_monto <= 0 then raise exception 'El abono debe ser mayor a cero'; end if;
  if p_medio is null or p_medio not in ('efectivo', 'cuenta') then raise exception 'Elige efectivo o cuenta'; end if;
  insert into abonos (cliente_id, monto, medio) values (p_cliente_id, p_monto, p_medio);
  update ajustes
  set dinero_efectivo = dinero_efectivo + case when p_medio = 'efectivo' then p_monto else 0 end,
      dinero_cuenta = dinero_cuenta + case when p_medio = 'cuenta' then p_monto else 0 end
  where id = 1;
  if not found then raise exception 'Falta la fila de ajustes'; end if;
end;
$function$
;
CREATE OR REPLACE FUNCTION public.registrar_compra(items jsonb, p_costo numeric, p_pagada boolean, p_medio text DEFAULT NULL::text)
 RETURNS bigint
 LANGUAGE plpgsql
AS $function$
declare nueva bigint; it jsonb; prod productos%rowtype; qty integer; fecha date; paga boolean := p_pagada and coalesce(p_costo, 0) > 0;
begin
  if paga and (p_medio is null or p_medio not in ('efectivo', 'cuenta')) then raise exception 'Elige si se pagó de cuenta o de efectivo'; end if;
  insert into compras (costo, pagada, pagada_el, usuario_email, medio_pago)
  values (coalesce(p_costo, 0), p_pagada, case when p_pagada then now() end, lower(auth.jwt() ->> 'email'), case when paga then p_medio end)
  returning id into nueva;
  for it in select value from jsonb_array_elements(items) loop
    qty := (it->>'cantidad')::integer;
    fecha := nullif(it->>'caduca', '')::date;
    select * into prod from productos where id = (it->>'producto_id')::bigint for update;
    if not found then raise exception 'Producto no encontrado'; end if;
    update productos set cantidad = cantidad + qty where id = prod.id;
    insert into compra_items (compra_id, producto_id, nombre, cantidad) values (nueva, prod.id, prod.nombre, qty);
    if fecha is not null then insert into lotes (producto_id, caduca, cantidad) values (prod.id, fecha, qty); end if;
  end loop;
  -- Una compra pagada se resta de la caja elegida (puede quedar negativa)
  if paga then
    update ajustes
    set dinero_cuenta = dinero_cuenta - case when p_medio = 'cuenta' then p_costo else 0 end,
        dinero_efectivo = dinero_efectivo - case when p_medio = 'efectivo' then p_costo else 0 end
    where id = 1;
    if not found then raise exception 'Falta la fila de ajustes'; end if;
  end if;
  return nueva;
end;
$function$
;
CREATE OR REPLACE FUNCTION public.registrar_venta(items jsonb, p_cliente_id bigint DEFAULT NULL::bigint, p_a_credito boolean DEFAULT false)
 RETURNS bigint
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare nueva_venta bigint; it jsonb; prod productos%rowtype; qty integer; total_venta numeric := 0; item_id bigint; lote lotes%rowtype; falta integer; tomar integer;
begin
  if not es_tienda() then raise exception 'Sin acceso a la tienda'; end if;
  if p_a_credito and p_cliente_id is null then raise exception 'Elige un cliente para vender a crédito'; end if;
  insert into ventas (total, cliente_id, a_credito, usuario_email) values (0, p_cliente_id, p_a_credito, lower(auth.jwt() ->> 'email')) returning id into nueva_venta;
  for it in select value from jsonb_array_elements(items) loop
    qty := (it->>'cantidad')::integer;
    select * into prod from productos where id = (it->>'producto_id')::bigint for update;
    if not found then raise exception 'Producto no encontrado'; end if;
    update productos set cantidad = cantidad - qty where id = prod.id;
    insert into venta_items (venta_id, producto_id, nombre, precio, cantidad) values (nueva_venta, prod.id, prod.nombre, prod.precio, qty) returning id into item_id;
    -- Se descuenta primero del lote que vence antes. Si se vende más de lo que hay en lotes
    -- (piezas sin fecha o inventario negativo), el resto solo baja el inventario.
    falta := qty;
    for lote in select * from lotes where producto_id = prod.id and cantidad > 0 order by caduca, id for update loop
      exit when falta <= 0;
      tomar := least(lote.cantidad, falta);
      update lotes set cantidad = cantidad - tomar where id = lote.id;
      insert into venta_lotes (venta_item_id, lote_id, caduca, cantidad) values (item_id, lote.id, lote.caduca, tomar);
      falta := falta - tomar;
    end loop;
    total_venta := total_venta + prod.precio * qty;
  end loop;
  update ventas set total = total_venta where id = nueva_venta;
  -- Una venta en efectivo suma al dinero en efectivo. Si faltara la fila de dinero,
  -- la venta se guarda igual (una venta nunca se bloquea) y no queda marcada.
  if not p_a_credito and total_venta > 0 then
    update ajustes set dinero_efectivo = dinero_efectivo + total_venta where id = 1;
    if found then update ventas set suma_efectivo = true where id = nueva_venta; end if;
  end if;
  return nueva_venta;
end;
$function$
;
CREATE OR REPLACE FUNCTION public.reiniciar_historial(p_conservar_deudas boolean)
 RETURNS void
 LANGUAGE plpgsql
AS $function$
declare ventas_ok bigint[]; abonos_ok bigint[];
begin
  if not es_dueno() then raise exception 'Solo el dueño puede reiniciar el historial'; end if;
  if p_conservar_deudas then
    -- Se conservan los movimientos pendientes de cada cliente (desde la última vez que quedó en cero)
    with mov as (
      select v.cliente_id, v.created_at, 'v'::text as tipo, v.id, v.total as monto from ventas v where v.a_credito and v.cliente_id is not null
      union all
      select a.cliente_id, a.created_at, 'a'::text, a.id, -a.monto from abonos a
    ),
    orden as (
      select mov.*, row_number() over (partition by cliente_id order by created_at, tipo, id) as n,
             sum(monto) over (partition by cliente_id order by created_at, tipo, id) as acumulado
      from mov
    ),
    corte as (
      select cliente_id, coalesce(max(n) filter (where round(acumulado) <= 0), 0) as ultimo from orden group by cliente_id
    )
    select coalesce(array_agg(o.id) filter (where o.tipo = 'v'), '{}'), coalesce(array_agg(o.id) filter (where o.tipo = 'a'), '{}')
    into ventas_ok, abonos_ok
    from orden o join corte c on c.cliente_id = o.cliente_id where o.n > c.ultimo;
    delete from abonos where id <> all (abonos_ok);
    delete from ventas where id <> all (ventas_ok);
  else
    delete from abonos where id is not null;
    delete from ventas where id is not null;
  end if;
end;
$function$
;
CREATE OR REPLACE FUNCTION public.resumen_general()
 RETURNS TABLE(en_cuenta numeric, en_efectivo numeric, invertido numeric)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if not es_tienda() then raise exception 'Sin acceso a la tienda'; end if;
  return query
  select a.dinero_cuenta, a.dinero_efectivo,
         coalesce((select sum(c.costo) from compras c where c.pagada and c.pagada_el >= a.invertido_desde), 0)
  from ajustes a where a.id = 1;
end;
$function$
;
CREATE OR REPLACE FUNCTION public.resumen_periodo(p_inicio timestamp with time zone, p_fin timestamp with time zone)
 RETURNS TABLE(num_ventas bigint, total numeric, contado numeric, credito numeric, abonos numeric)
 LANGUAGE sql
AS $function$
  select count(*), coalesce(sum(v.total), 0),
         coalesce(sum(v.total) filter (where not v.a_credito), 0),
         coalesce(sum(v.total) filter (where v.a_credito), 0),
         (select coalesce(sum(a.monto), 0) from abonos a where a.created_at >= p_inicio and a.created_at < p_fin)
  from ventas v where v.created_at >= p_inicio and v.created_at < p_fin and not v.es_saldo_anterior;
$function$
;
CREATE OR REPLACE FUNCTION public.retirar_lote(p_lote_id bigint)
 RETURNS void
 LANGUAGE plpgsql
AS $function$
declare l lotes%rowtype;
begin
  if not es_dueno() then raise exception 'Solo el dueño puede retirar lotes'; end if;
  select * into l from lotes where id = p_lote_id for update;
  if not found then raise exception 'Lote no encontrado'; end if;
  if l.cantidad > 0 then
    update productos set cantidad = cantidad - l.cantidad where id = l.producto_id;
    update lotes set cantidad = 0 where id = l.id;
  end if;
end;
$function$
;
CREATE OR REPLACE FUNCTION public.sumar_inventario(items jsonb)
 RETURNS void
 LANGUAGE plpgsql
AS $function$
declare it jsonb;
begin
  for it in select value from jsonb_array_elements(items) loop
    update productos set cantidad = cantidad + (it->>'cantidad')::integer where id = (it->>'producto_id')::bigint;
  end loop;
end;
$function$
;
CREATE OR REPLACE FUNCTION public.sync_socio()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
                                                                                                                                      begin
                                                                                                                                        insert into public.prestamos_socio (id, json, version, updated_at)
                                                                                                                                          values (1, public.reducir_para_socio(new.json), new.version, now())
                                                                                                                                            on conflict (id) do update
                                                                                                                                                set json = excluded.json, version = excluded.version, updated_at = excluded.updated_at;
                                                                                                                                                  return new;
                                                                                                                                                  exception when others then
                                                                                                                                                    raise warning 'sync_socio falló: %', sqlerrm;
                                                                                                                                                      return new;
                                                                                                                                                      end;
                                                                                                                                                      $function$
;
CREATE OR REPLACE FUNCTION public.texto_respaldo()
 RETURNS text
 LANGUAGE plpgsql
AS $function$
declare zona text := 'America/Mexico_City'; salida text; total_deuda numeric := 0; hay boolean := false; c record; m record;
begin
  salida := 'Respaldo de cuentas por cobrar - ' || to_char(now() at time zone zona, 'DD/MM/YYYY') || E'\n';
  for c in
    select cl.id, cl.nombre,
           coalesce((select sum(v.total) from ventas v where v.cliente_id = cl.id and v.a_credito), 0)
           - coalesce((select sum(a.monto) from abonos a where a.cliente_id = cl.id), 0) as saldo
    from clientes cl order by cl.nombre
  loop
    if round(c.saldo) > 0 then
      hay := true;
      total_deuda := total_deuda + c.saldo;
      salida := salida || E'\n' || c.nombre || ' - Debe $' || round(c.saldo) || E'\n';
      for m in
        with mov as (
          select v.created_at, v.id as ref, 'Compra'::text as tipo, v.total as monto,
                 case when v.es_saldo_anterior then 'Saldo anterior'
                      else (select string_agg(vi.cantidad || ' x ' || vi.nombre, ', ') from venta_items vi where vi.venta_id = v.id) end as detalle
          from ventas v where v.cliente_id = c.id and v.a_credito
          union all
          select a.created_at, a.id, 'Abono'::text, -a.monto, null::text from abonos a where a.cliente_id = c.id
        ),
        orden as (
          select mov.*, row_number() over (order by created_at, tipo, ref) as n, sum(monto) over (order by created_at, tipo, ref) as acumulado from mov
        ),
        corte as (select coalesce(max(n) filter (where round(acumulado) <= 0), 0) as ultimo from orden)
        select o.created_at, o.tipo, o.monto, o.detalle from orden o, corte where o.n > corte.ultimo order by o.n
      loop
        if m.tipo = 'Compra' then
          salida := salida || '  ' || to_char(m.created_at at time zone zona, 'DD/MM') || ' Compra: ' || coalesce(m.detalle, '') || ' = $' || round(m.monto) || E'\n';
        else
          salida := salida || '  ' || to_char(m.created_at at time zone zona, 'DD/MM') || ' Abono: -$' || round(-m.monto) || E'\n';
        end if;
      end loop;
    end if;
  end loop;
  if hay then salida := salida || E'\nTotal por cobrar: $' || round(total_deuda) || E'\n';
  else salida := salida || E'\nNingun cliente debe dinero.\n'; end if;
  return salida;
end;
$function$
;
CREATE OR REPLACE FUNCTION public.tienda_copia()
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare t text; filas jsonb; todo jsonb := '{}';
begin
  foreach t in array array['personas','duenos','ajustes','destinatarios_lista','productos','clientes','compras','lotes','ventas','compra_items','venta_items','venta_lotes','abonos'] loop
    execute format('select coalesce(jsonb_agg(to_jsonb(x)), ''[]'') from public.%I x', t) into filas;
    todo := todo || jsonb_build_object(t, filas);
  end loop;
  return jsonb_build_object('app', 'tienda', 'fecha', now(), 'tablas', todo);
end $function$
;
CREATE OR REPLACE FUNCTION public.tienda_guardar_respaldo()
 RETURNS void
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
begin
  insert into public.tienda_respaldos (datos) values (public.tienda_copia());
  delete from public.tienda_respaldos where id not in (select id from public.tienda_respaldos order by id desc limit 30);
end $function$
;
CREATE OR REPLACE FUNCTION public.tienda_restaurar(copia jsonb, esquema text DEFAULT 'public'::text)
 RETURNS text
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
  t text; n bigint; identidad boolean; resumen text := '';
  tablas text[] := array['personas','duenos','ajustes','destinatarios_lista','productos','clientes','compras','lotes','ventas','compra_items','venta_items','venta_lotes','abonos'];
begin
  foreach t in array tablas loop
    if copia->'tablas'->t is null then raise exception 'La copia no trae la tabla %', t; end if;
    if t <> 'personas' then
      execute format('select count(*) from %I.%I', esquema, t) into n;
      if n > 0 then raise exception 'La tabla % no está vacía; no se restaura nada', t; end if;
    end if;
  end loop;
  execute format('alter table %I.clientes disable trigger user', esquema);
  foreach t in array tablas loop
    identidad := exists (select 1 from information_schema.columns where table_schema = esquema and table_name = t and is_identity = 'YES');
    execute format('insert into %I.%I %s select * from jsonb_populate_recordset(null::public.%I, $1) %s', esquema, t, case when identidad then 'overriding system value' else '' end, t, case when t = 'personas' then 'on conflict (id) do nothing' else '' end) using copia->'tablas'->t;
    get diagnostics n = row_count;
    resumen := resumen || t || ':' || n || ' ';
    if identidad then
      execute format('select setval(pg_get_serial_sequence(%L, ''id''), coalesce(max(id), 0) + 1, false) from %I.%I', esquema || '.' || t, esquema, t);
    end if;
  end loop;
  execute format('alter table %I.clientes enable trigger user', esquema);
  return resumen;
end $function$
;
CREATE OR REPLACE FUNCTION public.tiene_rol(p_app text, p_roles text[])
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select exists (select 1 from public.acceso_apps a
                 where a.user_id = auth.uid() and a.app = p_app and a.rol = any (p_roles));
$function$
;

-- Vistas
create view public.saldo_clientes with (security_invoker=true) as  SELECT id,
    nombre,
    telefono,
    (COALESCE(( SELECT sum(v.total) AS sum
           FROM public.ventas v
          WHERE ((v.cliente_id = c.id) AND v.a_credito)), (0)::numeric) - COALESCE(( SELECT sum(a.monto) AS sum
           FROM public.abonos a
          WHERE (a.cliente_id = c.id)), (0)::numeric)) AS saldo,
    activo
   FROM public.clientes c;

-- Disparadores
CREATE TRIGGER trg_cliente_alta BEFORE INSERT ON public.clientes FOR EACH ROW EXECUTE FUNCTION public.cliente_ligar_persona();
CREATE TRIGGER trg_cliente_baja BEFORE DELETE ON public.clientes FOR EACH ROW EXECUTE FUNCTION public.cliente_desactivar();
CREATE TRIGGER trg_cliente_cambio AFTER UPDATE OF nombre, telefono ON public.clientes FOR EACH ROW EXECUTE FUNCTION public.cliente_actualiza_persona();
CREATE TRIGGER trg_persona_cambio AFTER UPDATE OF nombre, telefono ON public.personas FOR EACH ROW EXECUTE FUNCTION public.persona_actualiza_cliente();
CREATE TRIGGER trg_respaldo BEFORE UPDATE ON public.prestamos_datos FOR EACH ROW EXECUTE FUNCTION public.guardar_respaldo();
CREATE TRIGGER trg_socio AFTER INSERT OR UPDATE OF "json" ON public.prestamos_datos FOR EACH ROW EXECUTE FUNCTION public.sync_socio();

-- Seguridad por filas
alter table public.abonos enable row level security;
alter table public.acceso_apps enable row level security;
alter table public.ajustes enable row level security;
alter table public.ap_datos enable row level security;
alter table public.ap_respaldos enable row level security;
alter table public.clientes enable row level security;
alter table public.compra_items enable row level security;
alter table public.compras enable row level security;
alter table public.destinatarios_lista enable row level security;
alter table public.duenos enable row level security;
alter table public.lotes enable row level security;
alter table public.personas enable row level security;
alter table public.prestamos_datos enable row level security;
alter table public.prestamos_respaldos enable row level security;
alter table public.prestamos_socio enable row level security;
alter table public.productos enable row level security;
alter table public.tienda_respaldos enable row level security;
alter table public.venta_items enable row level security;
alter table public.venta_lotes enable row level security;
alter table public.ventas enable row level security;

-- Políticas
create policy "escribir solo dueño" on public.abonos as PERMISSIVE for ALL to authenticated using (public.es_dueno()) with check (public.es_dueno());
create policy "leer tienda" on public.abonos as PERMISSIVE for SELECT to authenticated using (public.es_tienda());
create policy "ver mi acceso" on public.acceso_apps as PERMISSIVE for SELECT to authenticated using ((user_id = auth.uid()));
create policy "solo dueño" on public.ajustes as PERMISSIVE for ALL to authenticated using (public.es_dueno()) with check (public.es_dueno());
create policy "solo cuenta aportaciones" on public.ap_datos as PERMISSIVE for ALL to authenticated using (public.tiene_rol('aportaciones'::text, ARRAY['dueno'::text])) with check (public.tiene_rol('aportaciones'::text, ARRAY['dueno'::text]));
create policy "solo cuenta aportaciones" on public.ap_respaldos as PERMISSIVE for ALL to authenticated using (public.tiene_rol('aportaciones'::text, ARRAY['dueno'::text])) with check (public.tiene_rol('aportaciones'::text, ARRAY['dueno'::text]));
create policy "escribir solo dueño" on public.clientes as PERMISSIVE for ALL to authenticated using (public.es_dueno()) with check (public.es_dueno());
create policy "leer tienda" on public.clientes as PERMISSIVE for SELECT to authenticated using (public.es_tienda());
create policy "solo dueño" on public.compra_items as PERMISSIVE for ALL to authenticated using (public.es_dueno()) with check (public.es_dueno());
create policy "solo dueño" on public.compras as PERMISSIVE for ALL to authenticated using (public.es_dueno()) with check (public.es_dueno());
create policy "solo dueño" on public.destinatarios_lista as PERMISSIVE for ALL to authenticated using (public.es_dueno()) with check (public.es_dueno());
create policy "ver duenos" on public.duenos as PERMISSIVE for SELECT to authenticated using (public.es_tienda());
create policy "solo dueño" on public.lotes as PERMISSIVE for ALL to authenticated using (public.es_dueno()) with check (public.es_dueno());
create policy "personas: dueños agregan" on public.personas as PERMISSIVE for INSERT to authenticated with check ((public.tiene_rol('prestamos'::text, ARRAY['dueno'::text]) OR public.tiene_rol('aportaciones'::text, ARRAY['dueno'::text])));
create policy "personas: dueños editan" on public.personas as PERMISSIVE for UPDATE to authenticated using ((public.tiene_rol('prestamos'::text, ARRAY['dueno'::text]) OR public.tiene_rol('aportaciones'::text, ARRAY['dueno'::text]))) with check ((public.tiene_rol('prestamos'::text, ARRAY['dueno'::text]) OR public.tiene_rol('aportaciones'::text, ARRAY['dueno'::text])));
create policy "personas: dueños leen" on public.personas as PERMISSIVE for SELECT to authenticated using ((public.tiene_rol('prestamos'::text, ARRAY['dueno'::text]) OR public.tiene_rol('aportaciones'::text, ARRAY['dueno'::text])));
create policy "solo las 2 cuentas de prestamos" on public.prestamos_datos as PERMISSIVE for ALL to authenticated using (public.tiene_rol('prestamos'::text, ARRAY['dueno'::text])) with check (public.tiene_rol('prestamos'::text, ARRAY['dueno'::text]));
create policy "solo las 2 cuentas de prestamos" on public.prestamos_respaldos as PERMISSIVE for ALL to authenticated using (public.tiene_rol('prestamos'::text, ARRAY['dueno'::text])) with check (public.tiene_rol('prestamos'::text, ARRAY['dueno'::text]));
create policy "solo el socio lee" on public.prestamos_socio as PERMISSIVE for SELECT to authenticated using (public.tiene_rol('prestamos'::text, ARRAY['socio'::text]));
create policy "escribir solo dueño" on public.productos as PERMISSIVE for ALL to authenticated using (public.es_dueno()) with check (public.es_dueno());
create policy "leer tienda" on public.productos as PERMISSIVE for SELECT to authenticated using (public.es_tienda());
create policy "escribir solo dueño" on public.venta_items as PERMISSIVE for ALL to authenticated using (public.es_dueno()) with check (public.es_dueno());
create policy "leer tienda" on public.venta_items as PERMISSIVE for SELECT to authenticated using (public.es_tienda());
create policy "solo dueño" on public.venta_lotes as PERMISSIVE for ALL to authenticated using (public.es_dueno()) with check (public.es_dueno());
create policy "escribir solo dueño" on public.ventas as PERMISSIVE for ALL to authenticated using (public.es_dueno()) with check (public.es_dueno());
create policy "leer tienda" on public.ventas as PERMISSIVE for SELECT to authenticated using (public.es_tienda());
create policy "comprobantes: las 2 cuentas borran" on storage.objects as PERMISSIVE for DELETE to authenticated using (((bucket_id = 'comprobantes'::text) AND public.tiene_rol('prestamos'::text, ARRAY['dueno'::text])));
create policy "comprobantes: las 2 cuentas suben" on storage.objects as PERMISSIVE for INSERT to authenticated with check (((bucket_id = 'comprobantes'::text) AND public.tiene_rol('prestamos'::text, ARRAY['dueno'::text])));
create policy "comprobantes: las 2 cuentas ven" on storage.objects as PERMISSIVE for SELECT to authenticated using (((bucket_id = 'comprobantes'::text) AND public.tiene_rol('prestamos'::text, ARRAY['dueno'::text])));
create policy "fotos productos borrar" on storage.objects as PERMISSIVE for DELETE to authenticated using (((bucket_id = 'productos'::text) AND public.es_dueno()));
create policy "fotos productos cambiar" on storage.objects as PERMISSIVE for UPDATE to authenticated using (((bucket_id = 'productos'::text) AND public.es_dueno())) with check (((bucket_id = 'productos'::text) AND public.es_dueno()));
create policy "fotos productos subir" on storage.objects as PERMISSIVE for INSERT to authenticated with check (((bucket_id = 'productos'::text) AND public.es_dueno()));
create policy "fotos productos ver" on storage.objects as PERMISSIVE for SELECT to authenticated using (((bucket_id = 'productos'::text) AND public.es_tienda()));

-- Permisos
revoke all on sequence public.prestamos_respaldos_id_seq from public, anon, authenticated, service_role;
revoke all on table public.abonos from public, anon, authenticated, service_role;
revoke all on table public.acceso_apps from public, anon, authenticated, service_role;
revoke all on table public.ajustes from public, anon, authenticated, service_role;
revoke all on table public.ap_datos from public, anon, authenticated, service_role;
revoke all on table public.ap_respaldos from public, anon, authenticated, service_role;
revoke all on table public.clientes from public, anon, authenticated, service_role;
revoke all on table public.compra_items from public, anon, authenticated, service_role;
revoke all on table public.compras from public, anon, authenticated, service_role;
revoke all on table public.destinatarios_lista from public, anon, authenticated, service_role;
revoke all on table public.duenos from public, anon, authenticated, service_role;
revoke all on table public.lotes from public, anon, authenticated, service_role;
revoke all on table public.personas from public, anon, authenticated, service_role;
revoke all on table public.prestamos_datos from public, anon, authenticated, service_role;
revoke all on table public.prestamos_respaldos from public, anon, authenticated, service_role;
revoke all on table public.prestamos_socio from public, anon, authenticated, service_role;
revoke all on table public.productos from public, anon, authenticated, service_role;
revoke all on table public.saldo_clientes from public, anon, authenticated, service_role;
revoke all on table public.tienda_respaldos from public, anon, authenticated, service_role;
revoke all on table public.venta_items from public, anon, authenticated, service_role;
revoke all on table public.venta_lotes from public, anon, authenticated, service_role;
revoke all on table public.ventas from public, anon, authenticated, service_role;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.abonos to anon;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.abonos to authenticated;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.abonos to service_role;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.acceso_apps to anon;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.acceso_apps to authenticated;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.acceso_apps to service_role;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.ajustes to anon;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.ajustes to authenticated;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.ajustes to service_role;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.ap_datos to anon;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.ap_datos to authenticated;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.ap_datos to service_role;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.ap_respaldos to anon;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.ap_respaldos to authenticated;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.ap_respaldos to service_role;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.clientes to anon;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.clientes to authenticated;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.clientes to service_role;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.compra_items to anon;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.compra_items to authenticated;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.compra_items to service_role;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.compras to anon;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.compras to authenticated;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.compras to service_role;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.destinatarios_lista to anon;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.destinatarios_lista to authenticated;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.destinatarios_lista to service_role;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.duenos to anon;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.duenos to authenticated;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.duenos to service_role;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.lotes to anon;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.lotes to authenticated;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.lotes to service_role;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.personas to anon;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.personas to authenticated;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.personas to service_role;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.prestamos_datos to service_role;
grant insert, maintain, select, update on table public.prestamos_datos to authenticated;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.prestamos_respaldos to service_role;
grant select on table public.prestamos_respaldos to authenticated;
grant select, update, usage on sequence public.prestamos_respaldos_id_seq to anon;
grant select, update, usage on sequence public.prestamos_respaldos_id_seq to authenticated;
grant select, update, usage on sequence public.prestamos_respaldos_id_seq to service_role;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.prestamos_socio to service_role;
grant select on table public.prestamos_socio to authenticated;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.productos to anon;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.productos to authenticated;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.productos to service_role;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.saldo_clientes to anon;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.saldo_clientes to authenticated;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.saldo_clientes to service_role;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.tienda_respaldos to service_role;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.venta_items to anon;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.venta_items to authenticated;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.venta_items to service_role;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.venta_lotes to anon;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.venta_lotes to authenticated;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.venta_lotes to service_role;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.ventas to anon;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.ventas to authenticated;
grant delete, insert, maintain, references, select, trigger, truncate, update on table public.ventas to service_role;
revoke all on function public.agregar_lote(bigint,date,integer,boolean) from public, anon, authenticated, service_role;
revoke all on function public.asignar_lugar(bigint,integer) from public, anon, authenticated, service_role;
revoke all on function public.cambiar_medio_abono(bigint,text) from public, anon, authenticated, service_role;
revoke all on function public.catalogo() from public, anon, authenticated, service_role;
revoke all on function public.cliente_actualiza_persona() from public, anon, authenticated, service_role;
revoke all on function public.cliente_desactivar() from public, anon, authenticated, service_role;
revoke all on function public.cliente_ligar_persona() from public, anon, authenticated, service_role;
revoke all on function public.compras_por_cliente(timestamp with time zone,timestamp with time zone) from public, anon, authenticated, service_role;
revoke all on function public.eliminar_abono(bigint) from public, anon, authenticated, service_role;
revoke all on function public.eliminar_compra(bigint) from public, anon, authenticated, service_role;
revoke all on function public.eliminar_venta(bigint) from public, anon, authenticated, service_role;
revoke all on function public.enviar_respaldo() from public, anon, authenticated, service_role;
revoke all on function public.es_dueno() from public, anon, authenticated, service_role;
revoke all on function public.es_tienda() from public, anon, authenticated, service_role;
revoke all on function public.esquema_publico() from public, anon, authenticated, service_role;
revoke all on function public.esquema_sql() from public, anon, authenticated, service_role;
revoke all on function public.fijar_deudas_anteriores(jsonb) from public, anon, authenticated, service_role;
revoke all on function public.fijar_inventario(bigint,integer) from public, anon, authenticated, service_role;
revoke all on function public.guardar_respaldo() from public, anon, authenticated, service_role;
revoke all on function public.invertido_total() from public, anon, authenticated, service_role;
revoke all on function public.marcar_compra_pagada(bigint,text) from public, anon, authenticated, service_role;
revoke all on function public.nombre_norm(text) from public, anon, authenticated, service_role;
revoke all on function public.pasar_dinero(text,numeric) from public, anon, authenticated, service_role;
revoke all on function public.persona_actualiza_cliente() from public, anon, authenticated, service_role;
revoke all on function public.reducir_para_socio(jsonb) from public, anon, authenticated, service_role;
revoke all on function public.registrar_abono(bigint,numeric,text) from public, anon, authenticated, service_role;
revoke all on function public.registrar_compra(jsonb,numeric,boolean,text) from public, anon, authenticated, service_role;
revoke all on function public.registrar_venta(jsonb,bigint,boolean) from public, anon, authenticated, service_role;
revoke all on function public.reiniciar_historial(boolean) from public, anon, authenticated, service_role;
revoke all on function public.resumen_general() from public, anon, authenticated, service_role;
revoke all on function public.resumen_periodo(timestamp with time zone,timestamp with time zone) from public, anon, authenticated, service_role;
revoke all on function public.retirar_lote(bigint) from public, anon, authenticated, service_role;
revoke all on function public.sumar_inventario(jsonb) from public, anon, authenticated, service_role;
revoke all on function public.sync_socio() from public, anon, authenticated, service_role;
revoke all on function public.texto_respaldo() from public, anon, authenticated, service_role;
revoke all on function public.tienda_copia() from public, anon, authenticated, service_role;
revoke all on function public.tienda_guardar_respaldo() from public, anon, authenticated, service_role;
revoke all on function public.tienda_restaurar(jsonb,text) from public, anon, authenticated, service_role;
revoke all on function public.tiene_rol(text,text[]) from public, anon, authenticated, service_role;
grant execute on function public.agregar_lote(bigint,date,integer,boolean) to authenticated;
grant execute on function public.agregar_lote(bigint,date,integer,boolean) to service_role;
grant execute on function public.asignar_lugar(bigint,integer) to authenticated;
grant execute on function public.asignar_lugar(bigint,integer) to service_role;
grant execute on function public.cambiar_medio_abono(bigint,text) to authenticated;
grant execute on function public.cambiar_medio_abono(bigint,text) to service_role;
grant execute on function public.catalogo() to anon;
grant execute on function public.catalogo() to authenticated;
grant execute on function public.catalogo() to service_role;
grant execute on function public.cliente_actualiza_persona() to service_role;
grant execute on function public.cliente_desactivar() to service_role;
grant execute on function public.cliente_ligar_persona() to service_role;
grant execute on function public.compras_por_cliente(timestamp with time zone,timestamp with time zone) to authenticated;
grant execute on function public.compras_por_cliente(timestamp with time zone,timestamp with time zone) to service_role;
grant execute on function public.eliminar_abono(bigint) to authenticated;
grant execute on function public.eliminar_abono(bigint) to service_role;
grant execute on function public.eliminar_compra(bigint) to authenticated;
grant execute on function public.eliminar_compra(bigint) to service_role;
grant execute on function public.eliminar_venta(bigint) to authenticated;
grant execute on function public.eliminar_venta(bigint) to service_role;
grant execute on function public.enviar_respaldo() to authenticated;
grant execute on function public.enviar_respaldo() to service_role;
grant execute on function public.es_dueno() to authenticated;
grant execute on function public.es_dueno() to service_role;
grant execute on function public.es_tienda() to authenticated;
grant execute on function public.es_tienda() to service_role;
grant execute on function public.esquema_publico() to service_role;
grant execute on function public.esquema_sql() to service_role;
grant execute on function public.fijar_deudas_anteriores(jsonb) to authenticated;
grant execute on function public.fijar_deudas_anteriores(jsonb) to service_role;
grant execute on function public.fijar_inventario(bigint,integer) to authenticated;
grant execute on function public.fijar_inventario(bigint,integer) to service_role;
grant execute on function public.guardar_respaldo() to service_role;
grant execute on function public.invertido_total() to authenticated;
grant execute on function public.invertido_total() to service_role;
grant execute on function public.marcar_compra_pagada(bigint,text) to authenticated;
grant execute on function public.marcar_compra_pagada(bigint,text) to service_role;
grant execute on function public.nombre_norm(text) to anon;
grant execute on function public.nombre_norm(text) to authenticated;
grant execute on function public.nombre_norm(text) to public;
grant execute on function public.nombre_norm(text) to service_role;
grant execute on function public.pasar_dinero(text,numeric) to authenticated;
grant execute on function public.pasar_dinero(text,numeric) to service_role;
grant execute on function public.persona_actualiza_cliente() to service_role;
grant execute on function public.reducir_para_socio(jsonb) to service_role;
grant execute on function public.registrar_abono(bigint,numeric,text) to authenticated;
grant execute on function public.registrar_abono(bigint,numeric,text) to service_role;
grant execute on function public.registrar_compra(jsonb,numeric,boolean,text) to authenticated;
grant execute on function public.registrar_compra(jsonb,numeric,boolean,text) to service_role;
grant execute on function public.registrar_venta(jsonb,bigint,boolean) to authenticated;
grant execute on function public.registrar_venta(jsonb,bigint,boolean) to service_role;
grant execute on function public.reiniciar_historial(boolean) to authenticated;
grant execute on function public.reiniciar_historial(boolean) to service_role;
grant execute on function public.resumen_general() to authenticated;
grant execute on function public.resumen_general() to service_role;
grant execute on function public.resumen_periodo(timestamp with time zone,timestamp with time zone) to authenticated;
grant execute on function public.resumen_periodo(timestamp with time zone,timestamp with time zone) to service_role;
grant execute on function public.retirar_lote(bigint) to authenticated;
grant execute on function public.retirar_lote(bigint) to service_role;
grant execute on function public.sumar_inventario(jsonb) to authenticated;
grant execute on function public.sumar_inventario(jsonb) to service_role;
grant execute on function public.sync_socio() to service_role;
grant execute on function public.texto_respaldo() to authenticated;
grant execute on function public.texto_respaldo() to service_role;
grant execute on function public.tienda_copia() to service_role;
grant execute on function public.tienda_guardar_respaldo() to service_role;
grant execute on function public.tienda_restaurar(jsonb,text) to service_role;
grant execute on function public.tiene_rol(text,text[]) to authenticated;
grant execute on function public.tiene_rol(text,text[]) to service_role;

-- Almacenes de archivos
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types) values ('comprobantes', 'comprobantes', 'f', '1048576', '{image/jpeg,image/png,image/webp,image/gif,application/pdf}') on conflict (id) do nothing;
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types) values ('productos', 'productos', 't', NULL, NULL) on conflict (id) do nothing;

-- Tiempo real
alter publication supabase_realtime add table public.prestamos_datos;

-- ==== FIN ESTRUCTURA ====
-- Lo siguiente va comentado: activarlo a mano, después de crear los secretos en Vault.
/* select cron.schedule('respaldo-semanal', '0 14 * * 0', $c$
  select net.http_post(
    url := 'https://jkbkqsklajbfrfwilvfa.supabase.co/functions/v1/bright-service',
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'x-respaldo-key', (select decrypted_secret from vault.decrypted_secrets where name = 'respaldo_key')
    ),
    body := '{}'::jsonb,
    timeout_milliseconds := 30000
  );
  $c$); */
/* select cron.schedule('respaldo-tienda-diario', '0 9 * * *', $c$select public.tienda_guardar_respaldo()$c$); */
/* select cron.schedule('respaldo-tienda-martes', '0 14 * * 2', $c$select public.enviar_respaldo()$c$); */
-- Secreto en Vault: correo_respaldo
-- Secreto en Vault: resend_api_key
-- Secreto en Vault: respaldo_key
