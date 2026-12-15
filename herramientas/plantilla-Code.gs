/**
 * PARAGUAY NOS AYUDAMOS · Panel de administración y API (Google Apps Script)
 *
 * Instalación (15 minutos, ver README):
 *  1. Crear una hoja de cálculo de Google nueva, compartida SOLO con el equipo de moderación.
 *  2. Extensiones > Apps Script. Borrar el contenido y pegar este archivo completo. Guardar.
 *  3. Elegir la función "configurar" y tocar Ejecutar (aceptar permisos). Crea las pestañas.
 *  4. Volver a la hoja: menú "Nos Ayudamos" > "Cargar datos iniciales".
 *  5. Implementar > Nueva implementación > Tipo: Aplicación web.
 *     Ejecutar como: Yo. Quién tiene acceso: Cualquier usuario.
 *     Copiar la URL que termina en /exec y pegarla en CONFIG.API_URL de index.html.
 *
 * Qué es público y qué no:
 *  - La app solo puede LEER las filas con publicado = SI de PUNTOS, AVISOS y CANALES,
 *    y solo las columnas de PUBLIC_COLS. Nunca lee PEDIDOS, OFERTAS ni REPORTES.
 *  - La app solo puede AGREGAR filas en PEDIDOS, OFERTAS y REPORTES.
 *  - Nunca uses "Archivo > Compartir > Publicar en la web" en esta hoja.
 */

const TZ = 'America/Asuncion';

const COLS = {
  PUNTOS: ['id', 'publicado', 'cat', 'nombre', 'ciudad', 'zona', 'direccion', 'lat', 'lng', 'horario', 'telefono', 'estado', 'operativo', 'detalle', 'fuente', 'fuente_url', 'verificado', 'verificado_por', 'notas_internas'],
  AVISOS: ['id', 'publicado', 'titulo', 'texto', 'estado', 'fecha', 'fuente', 'fuente_url', 'orden'],
  CANALES: ['id', 'publicado', 'grupo', 'nombre', 'detalle', 'tel', 'url', 'fuente', 'orden'],
  PEDIDOS: ['id', 'recibido', 'estado_gestion', 'necesidades', 'personas', 'ciudad', 'barrio', 'nombre', 'contacto', 'comentario', 'derivado_a', 'responsable', 'notas', 'resuelto_en'],
  OFERTAS: ['id', 'recibido', 'estado_gestion', 'ofrece', 'detalle', 'ciudad', 'disponibilidad', 'nombre', 'contacto', 'comentario', 'derivado_a', 'responsable', 'notas', 'resuelto_en'],
  REPORTES: ['id', 'recibido', 'estado_gestion', 'punto_id', 'punto_nombre', 'motivo', 'texto', 'contacto', 'responsable', 'notas', 'resuelto_en']
};

const PUBLIC_COLS = {
  PUNTOS: ['id', 'cat', 'nombre', 'ciudad', 'zona', 'direccion', 'lat', 'lng', 'horario', 'telefono', 'estado', 'operativo', 'detalle', 'fuente', 'fuente_url', 'verificado'],
  AVISOS: ['id', 'titulo', 'texto', 'estado', 'fecha', 'fuente', 'fuente_url'],
  CANALES: ['id', 'grupo', 'nombre', 'detalle', 'tel', 'url', 'fuente']
};

const LISTS = {
  publicado: ['SI', 'NO'],
  cat: ['agua', 'refugio', 'salud', 'acopio', 'alimentos', 'energia', 'cajero'],
  estado: ['confirmado', 'pendiente', 'reporte'],
  operativo: ['si', 'parcial', 'no', 'sin confirmar'],
  grupo: ['emergencia', 'oficial', 'organizaciones'],
  estado_gestion: ['nuevo', 'contactado', 'derivado', 'resuelto', 'descartado']
};

const FORM_SHEET = { pedido: 'PEDIDOS', oferta: 'OFERTAS', reporte: 'REPORTES' };
const PRIVATE = ['PEDIDOS', 'OFERTAS', 'REPORTES'];
const RETENCION_DIAS = 30;

// Datos verificados al 14-15 de diciembre de 2026 (los mismos que trae la app).
const SEED = /*SEED*/;

/* ================= Instalación ================= */

function configurar() {
  const ss = SpreadsheetApp.getActive();
  ss.setSpreadsheetTimeZone(TZ);
  Object.keys(COLS).forEach(function (name) {
    let sh = ss.getSheetByName(name) || ss.insertSheet(name);
    const cols = COLS[name];
    sh.getRange(1, 1, 1, cols.length).setValues([cols]).setFontWeight('bold').setBackground(PRIVATE.indexOf(name) > -1 ? '#fce8e6' : '#e6edfc');
    sh.setFrozenRows(1);
    sh.getRange(2, 1, 999, cols.length).setNumberFormat('@'); // todo como texto: evita fechas y fórmulas automáticas
    cols.forEach(function (c, i) {
      if (LISTS[c]) {
        const rule = SpreadsheetApp.newDataValidation().requireValueInList(LISTS[c], true).setAllowInvalid(false).build();
        sh.getRange(2, i + 1, 999, 1).setDataValidation(rule);
      }
    });
    if (PRIVATE.indexOf(name) > -1) sh.setTabColor('#B3261E'); else sh.setTabColor('#0038A8');
  });
  const def = ss.getSheetByName('Hoja 1') || ss.getSheetByName('Sheet1');
  if (def && ss.getSheets().length > 1) ss.deleteSheet(def);
  SpreadsheetApp.getUi && toast_('Pestañas creadas. Ahora: menú Nos Ayudamos > Cargar datos iniciales.');
}

function cargarDatosIniciales() {
  const ss = SpreadsheetApp.getActive();
  [['PUNTOS', SEED.puntos], ['AVISOS', SEED.avisos], ['CANALES', SEED.canales]].forEach(function (pair) {
    const sh = ss.getSheetByName(pair[0]);
    if (!sh) throw new Error('Primero ejecutá "configurar".');
    if (sh.getLastRow() > 1) return; // no pisa datos existentes
    const cols = COLS[pair[0]];
    const rows = pair[1].map(function (o, i) {
      return cols.map(function (c) {
        if (c === 'publicado') return 'SI';
        if (c === 'orden') return String(i + 1);
        if (c === 'verificado_por') return 'carga inicial';
        if (c === 'operativo' && !o[c]) return 'sin confirmar';
        return o[c] == null ? '' : String(o[c]);
      });
    });
    if (rows.length) sh.getRange(2, 1, rows.length, cols.length).setValues(rows);
  });
  limpiarCache_();
  toast_('Datos iniciales cargados. Revisalos y verificalos antes de lanzar.');
}

/* ================= Menú para moderadores ================= */

function onOpen() {
  SpreadsheetApp.getUi().createMenu('Nos Ayudamos')
    .addItem('Marcar fila como verificada ahora', 'marcarVerificado')
    .addItem('Publicar fila', 'publicarFila')
    .addItem('Ocultar fila', 'ocultarFila')
    .addSeparator()
    .addItem('Borrar datos personales de más de ' + RETENCION_DIAS + ' días', 'limpiarDatosPersonales')
    .addItem('Cargar datos iniciales', 'cargarDatosIniciales')
    .addToUi();
}

function marcarVerificado() {
  const sh = SpreadsheetApp.getActiveSheet();
  if (sh.getName() !== 'PUNTOS' && sh.getName() !== 'AVISOS') return toast_('Usalo en la pestaña PUNTOS o AVISOS.');
  const r = sh.getActiveRange().getRow();
  if (r < 2) return toast_('Elegí una fila de datos.');
  const cols = COLS[sh.getName()];
  const ahora = Utilities.formatDate(new Date(), TZ, "yyyy-MM-dd'T'HH:mm:ssXXX");
  if (sh.getName() === 'PUNTOS') {
    sh.getRange(r, cols.indexOf('verificado') + 1).setValue(ahora);
    sh.getRange(r, cols.indexOf('verificado_por') + 1).setValue(Session.getActiveUser().getEmail() || 'equipo');
  } else {
    sh.getRange(r, cols.indexOf('fecha') + 1).setValue(ahora);
  }
  limpiarCache_();
  toast_('Fila ' + r + ' verificada: ' + ahora);
}

function publicarFila() { cambiarPublicado_('SI'); }
function ocultarFila() { cambiarPublicado_('NO'); }

function cambiarPublicado_(v) {
  const sh = SpreadsheetApp.getActiveSheet();
  const cols = COLS[sh.getName()];
  if (!cols || cols.indexOf('publicado') < 0) return toast_('Usalo en PUNTOS, AVISOS o CANALES.');
  const range = sh.getActiveRange();
  for (let r = Math.max(2, range.getRow()); r <= range.getLastRow(); r++) sh.getRange(r, cols.indexOf('publicado') + 1).setValue(v);
  limpiarCache_();
  toast_(v === 'SI' ? 'Publicado. La app lo muestra en unos 2 minutos.' : 'Oculto de la app.');
}

/** Borra pedidos, ofertas y reportes resueltos o descartados hace más de RETENCION_DIAS días. */
function limpiarDatosPersonales() {
  const ss = SpreadsheetApp.getActive();
  const limite = Date.now() - RETENCION_DIAS * 864e5;
  let borradas = 0;
  PRIVATE.forEach(function (name) {
    const sh = ss.getSheetByName(name); if (!sh || sh.getLastRow() < 2) return;
    const cols = COLS[name], iE = cols.indexOf('estado_gestion'), iR = cols.indexOf('resuelto_en');
    const vals = sh.getRange(2, 1, sh.getLastRow() - 1, cols.length).getValues();
    for (let i = vals.length - 1; i >= 0; i--) {
      const cerrado = vals[i][iE] === 'resuelto' || vals[i][iE] === 'descartado';
      const t = Date.parse(vals[i][iR]);
      if (cerrado && t && t < limite) { sh.deleteRow(i + 2); borradas++; }
    }
  });
  toast_('Filas borradas: ' + borradas);
}

/** Registra la fecha de cierre y refresca la caché cuando alguien edita. */
function onEdit(e) {
  const sh = e.range.getSheet(), name = sh.getName(), cols = COLS[name];
  if (!cols) return;
  if (PRIVATE.indexOf(name) > -1) {
    const iE = cols.indexOf('estado_gestion') + 1, iR = cols.indexOf('resuelto_en') + 1;
    if (e.range.getColumn() === iE && (e.value === 'resuelto' || e.value === 'descartado')) {
      sh.getRange(e.range.getRow(), iR).setValue(Utilities.formatDate(new Date(), TZ, "yyyy-MM-dd'T'HH:mm:ssXXX"));
    }
  } else {
    limpiarCache_();
  }
}

/* ================= API pública ================= */

function doGet() {
  const cache = CacheService.getScriptCache();
  let body = cache.get('data');
  if (!body) {
    const ss = SpreadsheetApp.getActive();
    const data = { generado: Utilities.formatDate(new Date(), TZ, "yyyy-MM-dd'T'HH:mm:ssXXX") };
    [['PUNTOS', 'puntos'], ['AVISOS', 'avisos'], ['CANALES', 'canales']].forEach(function (pair) {
      data[pair[1]] = filasPublicas_(ss.getSheetByName(pair[0]), pair[0]);
    });
    body = JSON.stringify(data);
    if (body.length < 90000) cache.put('data', body, 120); // 2 minutos
  }
  return ContentService.createTextOutput(body).setMimeType(ContentService.MimeType.JSON);
}

function filasPublicas_(sh, name) {
  if (!sh || sh.getLastRow() < 2) return [];
  const cols = COLS[name], pub = PUBLIC_COLS[name];
  const vals = sh.getRange(2, 1, sh.getLastRow() - 1, cols.length).getDisplayValues();
  const iP = cols.indexOf('publicado'), iO = cols.indexOf('orden');
  return vals
    .filter(function (r) { return String(r[iP]).trim().toUpperCase() === 'SI' && String(r[0]).trim(); })
    .sort(function (a, b) { return iO < 0 ? 0 : (Number(a[iO]) || 999) - (Number(b[iO]) || 999); })
    .map(function (r) {
      const o = {};
      pub.forEach(function (c) { let v = String(r[cols.indexOf(c)]).trim(); if (c === 'operativo' && v === 'sin confirmar') v = ''; o[c] = v; });
      return o;
    });
}

function doPost(e) {
  try {
    const p = JSON.parse((e && e.postData && e.postData.contents) || '{}');
    if (p.web) return json_({ ok: true, id: 'OK' }); // campo trampa: bots
    const name = FORM_SHEET[p.tipo];
    if (!name) return json_({ ok: false, error: 'tipo' });
    const contacto = limpiar_(p.contacto, 20);
    const digitos = contacto.replace(/\D/g, '');
    if (p.tipo !== 'reporte' && digitos.length < 6) return json_({ ok: false, error: 'contacto' });

    const cache = CacheService.getScriptCache();
    const key = 'rl:' + (digitos || 'anon');
    const n = Number(cache.get(key) || 0);
    if (n >= (digitos ? 5 : 60)) return json_({ ok: false, error: 'limite' });
    cache.put(key, String(n + 1), 600);

    const id = { pedido: 'P', oferta: 'O', reporte: 'R' }[p.tipo] + '-' + Utilities.getUuid().slice(0, 6).toUpperCase();
    const ahora = Utilities.formatDate(new Date(), TZ, "yyyy-MM-dd'T'HH:mm:ssXXX");
    const max = { comentario: 300, texto: 300, detalle: 120, nombre: 60, barrio: 80, necesidades: 200, ofrece: 200 };
    const row = COLS[name].map(function (c) {
      if (c === 'id') return id;
      if (c === 'recibido') return ahora;
      if (c === 'estado_gestion') return 'nuevo';
      if (c === 'contacto') return contacto;
      if (['derivado_a', 'responsable', 'notas', 'resuelto_en'].indexOf(c) > -1) return '';
      return limpiar_(p[c], max[c] || 60);
    });
    const lock = LockService.getScriptLock();
    lock.waitLock(10000);
    try { SpreadsheetApp.getActive().getSheetByName(name).appendRow(row); }
    finally { lock.releaseLock(); }
    return json_({ ok: true, id: id });
  } catch (err) {
    return json_({ ok: false, error: 'servidor' });
  }
}

/* ================= Utilidades ================= */

/** Texto plano, largo máximo y sin fórmulas: evita que alguien inyecte =FÓRMULAS en la hoja. */
function limpiar_(v, max) {
  let s = String(v == null ? '' : v).replace(/[\u0000-\u001f\u007f]/g, ' ').replace(/\s+/g, ' ').trim().slice(0, max);
  if (/^[=+\-@]/.test(s)) s = "'" + s;
  return s;
}
function json_(o) { return ContentService.createTextOutput(JSON.stringify(o)).setMimeType(ContentService.MimeType.JSON); }
function limpiarCache_() { CacheService.getScriptCache().remove('data'); }
function toast_(m) { try { SpreadsheetApp.getActive().toast(m, 'Nos Ayudamos', 6); } catch (e) {} }
