# Paraguay Nos Ayudamos

Web app gratuita y liviana para la emergencia por inundaciones y temporales en Paraguay (diciembre de 2026). Todo está organizado **por departamento**:

- números de emergencia (911, 132, 141, 147 y 137),
- **últimas noticias** que se actualizan solas, siempre con fuente y hora,
- **zonas inundadas** y **calles y rutas cortadas**, con desvíos cuando la fuente los informa,
- agua, refugios, salud, alimentos, centros de acopio y puntos de carga,
- **cajeros que funcionan**: avisos de la gente, mostrados como reporte ciudadano, que vencen a las 6 horas,
- **animales**: refugios, rescate y cómo ayudar,
- **personas que ofrecen ayuda**: cada una publica cómo puede ayudar, su ciudad y su teléfono, y quien necesita le escribe directo,
- guías prácticas y un registro público de donaciones para mantener la app.

Pesa unos 105 KB (cerca de 28 KB comprimida), funciona sin conexión una vez abierta y comparte por WhatsApp.

![Pantallas de la app](capturas/pantallas.png)

> **No es una app oficial.** No reemplaza a la SEN, a las municipalidades ni a los servicios de emergencia.

## Qué hay en este repositorio

| Archivo o carpeta | Para qué sirve |
| --- | --- |
| `index.html` | La app completa, ya conectada a la base de datos. |
| `admin.html` | Panel de moderación (pedidos, ofertas, reportes, lugares, avisos, noticias, canales, departamentos y finanzas). |
| `sw.js`, `manifest.webmanifest`, `icon*` | Modo sin conexión e instalación en el teléfono. |
| `supabase/schema.sql` | Tablas, permisos y funciones de la base de datos. Se puede ejecutar más de una vez. |
| `supabase/seed.sql` | Datos iniciales con sus fuentes. |
| `functions/api/datos.js` | Caché de 60 segundos para Cloudflare Pages (opcional, para mucho tráfico). |
| `herramientas/` | Plantillas sin configurar y datos iniciales. |

## Cómo funciona

- **Base de datos:** Supabase (Postgres). El público no puede leer ni escribir tablas: solo puede llamar a dos funciones, `datos_publicos()` (lo publicado) y `enviar_formulario()` (pedidos, ofertas y reportes, con límite de envíos).
- **La clave que está en `index.html` es pública por diseño** (clave publicable). La seguridad está en los permisos de la base, no en esconderla.
- **Pedidos, ofertas y reportes** solo los ven los moderadores. Se borran 30 días después de cerrados.
- **Noticias:** una tarea automática busca cada hora en fuentes oficiales y medios conocidos y las carga como `pendiente` con su enlace. La app las muestra como "automático, sin verificar por el equipo" hasta que un moderador toca **Verificado ahora**. Para ocultar una, desmarcá `publicado`.
- **La app se actualiza sola** cada 5 minutos mientras está abierta y cada vez que se vuelve a ella.
- **Cajeros, refugios y lugares de ayuda nunca se publican en automático:** los carga y verifica una persona.

## Funciona sin moderadores

La app está pensada para andar sola:

- **Ofertas de ayuda:** se publican al instante con la autorización de quien ofrece y bajo su responsabilidad. Tienen que llevar nombre y ciudad. No se publican si traen enlaces o palabras típicas de estafas, se quitan solas a los 14 días y se ocultan solas con 3 reportes.
- **Avisos de la comunidad:** cualquiera publica un aviso corto (un lugar de ayuda que falta, un dato útil, algo sobre la app) con su ciudad. Sale como "reporte ciudadano", sin correo y sin teléfono salvo que la persona lo elija; vence a las 48 horas y se oculta con 3 reportes. No hay respuestas ni hilos.
- **Quien necesita ayuda no deja datos:** ve la lista y elige a quién escribir.
- **Cajeros:** cada aviso se publica como "reporte ciudadano" y vence a las 6 horas.
- **Noticias:** las carga la tarea automática, con enlace a la fuente.
- Hay un límite de 5 envíos por teléfono cada 10 minutos.

El panel `admin.html` es opcional: sirve para ocultar algo a mano o corregir un dato. Los pasos 1 y 2 de abajo solo hacen falta si lo vas a usar.

## Publicar en 2 minutos, sin GitHub

1. Entrá a [app.netlify.com/drop](https://app.netlify.com/drop) (o a Cloudflare Pages > Create > Upload assets).
2. Arrastrá la carpeta descomprimida de este proyecto.
3. Te da un enlace público: esa es la app, ya conectada a la base de datos.

## Pasos para lanzar

1. **Moderadores.** En Supabase > SQL Editor:
   ```sql
   insert into public.moderadores (email, nombre, rol) values ('tu-email@ejemplo.com', 'Tu nombre', 'admin');
   ```
   Los demás moderadores van con rol `moderador`.
2. **Inicio de sesión del panel.** En Supabase > Authentication:
   - creá un usuario por cada moderador (Users > Add user, con su email),
   - desactivá el registro público (Sign In / Providers > "Allow new users to sign up"),
   - en URL Configuration poné la dirección pública de `admin.html` en *Site URL* y *Redirect URLs*.
   El panel manda un enlace al email; no hay contraseñas.
3. **Publicar.**
   - *GitHub Pages* (el repositorio tiene que ser público): Settings > Pages > rama `main`, carpeta `/`.
   - *Cloudflare Pages* (sirve con repositorio privado y aguanta más tráfico): conectá el repositorio, sin comando de compilación, carpeta de salida `/`. Agregá las variables `SUPABASE_URL` y `SUPABASE_KEY`, y en `index.html` poné `DATA_URL: '/api/datos'`. Así, aunque entren miles de personas a la vez, la base recibe cerca de una consulta por minuto.
4. **Opcional.** En `CONFIG` de `index.html`: `WHATSAPP_COORD` (número de coordinación), `APP_URL` (enlace público) y `DONAR`.
5. **Limpieza diaria.** Activá la extensión `pg_cron` y programá `select public.borrar_datos_vencidos();` (el ejemplo está al final de `schema.sql`).
6. Cada vez que cambies `index.html`, cambiá `VERSION` en `sw.js`.

## Donaciones para mantener la app

El botón de donar aparece solo si `CONFIG.DONAR` tiene `url` y `titular`. Antes de activarlo:

- la cuenta tiene que estar a nombre de una organización con personería jurídica, no de una persona;
- el cobro lo hace la plataforma de pagos: la app nunca pide ni guarda datos de tarjetas o cuentas;
- cada ingreso y cada gasto se carga en la pestaña **Finanzas** del panel, con comprobante, y se ve en la app.

Estas donaciones pagan solo el mantenimiento de la app. La ayuda a las familias va por los centros de acopio y las organizaciones.

## Reglas de moderación

- No publicar datos personales ni domicilios exactos de personas damnificadas.
- Verificar un lugar antes de marcarlo como operativo, y volver a verificarlo cada día (cajeros: cada 6 horas).
- No presentar un reporte ciudadano como hecho confirmado.
- No enviar voluntarios a zonas inundadas o peligrosas.
- No pedir contraseñas ni datos bancarios.
- Nunca inventar coordenadas: un lugar aparece en el mapa solo si alguien confirmó su ubicación.

## Licencia

Código libre para uso humanitario y sin fines de lucro.
