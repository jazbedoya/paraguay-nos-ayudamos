# Paraguay Nos Ayudamos

Web app gratuita y liviana para la emergencia por inundaciones y temporales en Paraguay (diciembre de 2026). Reúne en un solo lugar:

- los números de emergencia (911, 132, 141, 147 y 137),
- avisos de situación con fuente y fecha,
- un directorio y mapa de agua, refugios, salud, centros de acopio, alimentos, puntos de carga y cajeros,
- formularios privados y moderados para **pedir** y **ofrecer** ayuda,
- guías prácticas para inundaciones, cortes de luz, agua segura, salud, batería, dinero y estafas.

Pesa 68 KB (unos 20 KB comprimida), carga rápido en 3G, funciona sin conexión una vez abierta y comparte todo por WhatsApp.

![Pantallas de la app](capturas/pantallas.png)

> **No es una app oficial.** Reúne información de fuentes oficiales y verificadas, siempre con fecha. No reemplaza a la SEN, a la Municipalidad ni a los servicios de emergencia.

## Qué hay en este repositorio

| Archivo o carpeta | Para qué sirve |
| --- | --- |
| `index.html` | La app completa: HTML, CSS, JavaScript y los datos iniciales. |
| `sw.js` | Modo sin conexión (*service worker*). |
| `manifest.webmanifest`, `icon*.png`, `icon.svg` | Instalación en la pantalla de inicio del teléfono. |
| `admin/Code.gs` | Panel de administración y API para Google Sheets (Apps Script). |
| `capturas/` | Capturas reales de la app en un teléfono. |
| `herramientas/` | Plantillas, datos iniciales (`semilla.json`) y `build.py` para regenerar `index.html` y `admin/Code.gs`. |

## Probarla ya

Abrí `index.html` en el navegador. Sin configurar nada funciona como **versión de prueba**: muestra los datos verificados incluidos y avisa que los formularios todavía no envían nada.

## Ponerla en marcha

### 1. Panel de administración (15 minutos)

1. Creá una hoja de cálculo de Google nueva y compartila **solo** con el equipo de moderación.
2. Abrí **Extensiones > Apps Script**, borrá lo que haya, pegá el contenido de `admin/Code.gs` y guardá.
3. Elegí la función `configurar` y tocá **Ejecutar**. Aceptá los permisos. Se crean seis pestañas:
   - **Públicas** (azul): `PUNTOS`, `AVISOS`, `CANALES`. La app solo lee las filas con `publicado = SI`.
   - **Privadas** (rojo): `PEDIDOS`, `OFERTAS`, `REPORTES`. La app solo agrega filas; nunca las lee.
4. Volvé a la hoja y usá el menú **Nos Ayudamos > Cargar datos iniciales**.
5. En Apps Script: **Implementar > Nueva implementación > Aplicación web**. Ejecutar como: **Yo**. Quién tiene acceso: **Cualquier usuario**. Copiá la URL que termina en `/exec`.

### 2. Conectar la app

En `index.html`, buscá el bloque `CONFIG` y completalo:

```js
const CONFIG = {
  API_URL: 'https://script.google.com/macros/s/XXXX/exec', // la URL del paso anterior
  WHATSAPP_COORD: '',   // opcional: número de coordinación, formato 5959XXXXXXXX
  APP_URL: ''           // opcional: el enlace público de la app
};
```

Si usás `herramientas/build.py`, hacé el cambio en `herramientas/plantilla-index.html` y regenerá.

### 3. Publicarla gratis

- **Cloudflare Pages** (sirve con repositorio privado): conectá el repositorio, sin comando de compilación, carpeta de salida `/`.
- **Netlify**: conectá el repositorio o arrastrá la carpeta a Netlify Drop.
- **GitHub Pages**: en planes gratuitos necesita que el repositorio sea público. Después: *Settings > Pages > Deploy from a branch > main / root*.

Las tres dan HTTPS, que el modo sin conexión necesita.

### 4. Antes de lanzar

- [ ] Hay al menos una organización que recibe las derivaciones de pedidos y ofertas.
- [ ] Hay moderadores con turnos, y solo ellos tienen acceso a la hoja.
- [ ] Cada punto publicado tiene fuente, fecha y responsable de verificación.
- [ ] Un abogado revisó el aviso de privacidad.
- [ ] Diez personas la probaron en teléfonos de gama baja y con datos móviles.
- [ ] `CONFIG.API_URL` está completo y un envío de prueba llegó a la hoja.

## Operación diaria

**Verificar.** Un punto es *Confirmado* solo si viene de una fuente oficial o alguien del equipo llamó o fue al lugar. Después de verificar, elegí la fila y usá **Nos Ayudamos > Marcar fila como verificada ahora**: guarda la fecha, la hora y quién lo hizo. La app avisa cuando un dato tiene más de 24 horas.

**Ubicaciones.** Nunca inventes coordenadas. Al verificar en el lugar, en Google Maps mantené presionado el punto, copiá las coordenadas y pegalas en `lat` y `lng` (por ejemplo `-25.28` y `-57.63`). Solo los puntos con coordenadas aparecen en el mapa; los demás se ven en la lista, con el botón **Cómo llegar** por dirección.

**Moderar pedidos y ofertas.** Cambiá `estado_gestion`: nuevo → contactado → derivado → resuelto o descartado. Al cerrar, la hoja anota la fecha sola. No compartas capturas de pedidos en grupos.

**Reportes de error.** Llegan a `REPORTES`. Nunca cambian un dato público solos: alguien los revisa primero.

**Borrar datos personales.** Usá **Nos Ayudamos > Borrar datos personales de más de 30 días** una vez por semana.

**Actualizar la app.** Después de cambiar `index.html`, cambiá `VERSION` en `sw.js` para que los teléfonos descarguen la versión nueva.

## Datos de la pestaña PUNTOS

| Columna | Valores |
| --- | --- |
| `cat` | `agua`, `refugio`, `salud`, `acopio`, `alimentos`, `energia`, `cajero` |
| `estado` | `confirmado`, `pendiente`, `reporte` (reporte ciudadano) |
| `operativo` | `si`, `parcial`, `no`, `sin confirmar` |
| `verificado` | Fecha y hora (la pone el menú) |
| `publicado` | `SI` o `NO` |
| `verificado_por`, `notas_internas` | Privadas: la app nunca las recibe |

## Privacidad y seguridad

- Los pedidos y ofertas no se publican nunca. La API no tiene ninguna forma de leerlos.
- El formulario pide ciudad y barrio, nunca la dirección exacta.
- Nadie pide contraseñas, datos bancarios ni dinero. La app no recibe pagos.
- Los formularios tienen un campo trampa contra bots, tiempo mínimo de llenado y un límite de 5 envíos por teléfono cada 10 minutos.
- El servidor neutraliza textos que empiezan con `=`, `+`, `-` o `@` para evitar fórmulas inyectadas en la hoja.
- Todo dato externo se muestra como texto, nunca como HTML.
- Nunca uses *Publicar en la web* en la hoja de Google.

## Límites conocidos

- Apps Script tiene un límite de ejecuciones simultáneas. La lectura se guarda en caché 2 minutos y cada teléfono guarda sus datos. Si el tráfico crece mucho, conviene servir un JSON estático o pasar a Supabase.
- El mapa usa mosaicos de OpenStreetMap y necesita conexión; la lista funciona sin ella. Si el tráfico crece, conviene usar un proveedor de mosaicos propio.
- Todavía no hay versión en guaraní. Debe hacerla un hablante nativo, no una traducción automática.
- Los datos iniciales son del 14 y 15 de diciembre de 2026. Hay que verificarlos otra vez antes de lanzar.

## Fuentes de los datos iniciales

- [Municipalidad de Asunción: nivel del río y desplazados (14-dic)](https://www.asuncion.gov.py/dggrrd/rio-paraguay-sigue-en-ascenso-y-podria-alcanzar-los-820-metros-a-finales-de-diciembre-en-asuncion)
- [Portal Municipal de Emergencia: refugios y centros de acopio](https://emergencia.asuncion.gov.py/)
- [OPS/OMS: emergencia y Decreto 7320/2026 (9-dic)](https://www.paho.org/es/monitoreo-amenazas-naturales/monitoreo-amenazas-naturales-9-diciembre-2026)
- [La Nación: usuarios sin luz según la ANDE (14-dic)](https://www.lanacion.com.py/tapa-lnpm/2026/12/14/ln-pm-edicion-del-14-de-diciembre/)
- [Revista Plus: cobertura de agua de ESSAP (11-dic)](https://revistaplus.com.py/2026/12/11/essap-recupero-hasta-75-del-servicio-de-agua-potable-y-36-barrios-siguen-afectados/)
- [ADN Digital: cisternas de ESSAP a hospitales (11-dic)](https://www.adndigital.com.py/essap-abastece-con-cisternas-a-cinco-hospitales-afectados-por-el-temporal/)
- [ABC Color: hospitales tras el temporal (11-dic)](https://www.abc.com.py/nacionales/2026/12/11/sin-agua-ni-energia-estable-asi-funcionan-los-hospitales-a-tres-dias-del-temporal/)
- [ABC Color: río en Asunción y Concepción (14-dic)](https://www.abc.com.py/clima/2026/12/14/rio-paraguay-sigue-subiendo-y-se-acerca-a-7-metros-en-asuncion/)
- [teleSUR: asistencia de la SEN (12-dic)](https://www.telesurtv.net/paraguay-temporales-muertos-damnificadas/)
- [Embajada de Alemania: números de emergencia de Paraguay](https://asuncion.diplo.de/resource/blob/2574456/e499ca532a5e1a660cd203c5f598556f/notrufnummern-data.pdf)
- [CDC: agua segura en emergencias](https://www.cdc.gov/healthywater/emergency/es/drinking/making-water-safe.html)
