/*
 * RRHH Admin – tablas funcionales (búsqueda, filtros, orden, paginación y exportación)
 * Trabaja sobre las tablas que ya están en el HTML. Para conectar su API, cargue las filas
 * en la tabla antes de que este script se inicialice, o llame a su backend para filtrar/ordenar.
 */
(function () {
  'use strict';

  var $ = function (s, r) { return (r || document).querySelector(s); };
  var $$ = function (s, r) { return Array.prototype.slice.call((r || document).querySelectorAll(s)); };
  function norm(s) { return String(s == null ? '' : s).normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase().trim(); }
  function slug(s) { return norm(s).replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '') || 'datos'; }
  function celdaTexto(td) {
    var b = td.querySelector('.barra i');
    if (b) return b.style.width || '0%';
    return td.textContent.replace(/\s+/g, ' ').trim();
  }
  function tituloPagina() { var h = $('.pagina-titulo h1'); return h ? h.textContent.trim() : document.title.split('–')[0].trim(); }
  function fechaHoy() { var d = new Date(); return d.getFullYear() + '-' + ('0' + (d.getMonth() + 1)).slice(-2) + '-' + ('0' + d.getDate()).slice(-2); }
  function toast(m, t) { if (window.Seguridad && window.Seguridad.toast) window.Seguridad.toast(m, t); }

  /* ---------- Orden ---------- */
  function clave(v) {
    v = String(v).trim();
    if (!v || v === '—') return { t: 2, v: 0 };
    var m = v.match(/^(\d{1,2})\/(\d{1,2})\/(\d{4})(?:[ ,]+(\d{1,2}):(\d{2})(?::(\d{2}))?)?$/);
    if (m) return { t: 0, v: new Date(+m[3], +m[2] - 1, +m[1], +(m[4] || 0), +(m[5] || 0), +(m[6] || 0)).getTime() };
    m = v.match(/^(\d{1,2}):(\d{2})$/);
    if (m) return { t: 0, v: +m[1] * 60 + +m[2] };
    if (/^[\s$]*-?\d[\d.,]*\s*(%|min)?(\s*\/\s*\d+)?$/.test(v)) {
      var n = v.replace(/\/.*$/, '').replace(/[^\d.,-]/g, '');
      if (n.indexOf(',') >= 0) n = n.replace(/\./g, '').replace(',', '.');
      else if ((n.match(/\./g) || []).length > 1) n = n.replace(/\./g, '');
      var f = parseFloat(n);
      if (!isNaN(f)) return { t: 0, v: f };
    }
    return { t: 1, v: norm(v) };
  }
  function comparar(a, b, dir) {
    var x = clave(a), y = clave(b);
    if (x.t === 2 || y.t === 2) return x.t === y.t ? 0 : (x.t === 2 ? 1 : -1); // vacíos siempre al final
    if (x.t === 1 || y.t === 1) return String(x.v).localeCompare(String(y.v), 'es', { numeric: true }) * dir;
    return (x.v - y.v) * dir;
  }

  /* ---------- Tabla con búsqueda, filtros, orden y páginas ---------- */
  function fechaDe(txt) {
    var m = /(\d{1,2})\/(\d{1,2})\/(\d{4})/.exec(txt || '');
    return m ? new Date(+m[3], +m[2] - 1, +m[1]).getTime() : null;
  }

  function iniciarTabla(sec) {
    var tabla = $('table.resp', sec);
    if (!tabla) return;
    var ths = $$('thead th', tabla);
    var cols = ths.map(function (th) {
      var c = th.cloneNode(true);
      $$('span', c).forEach(function (s) { s.remove(); });
      return c.textContent.trim();
    });
    var iAcc = cols.indexOf('Acciones');
    var filas = $$('tbody tr', tabla).map(function (tr, i) {
      var celdas = $$('td', tr).map(celdaTexto);
      return { tr: tr, i: i, celdas: celdas, busq: norm(celdas.join(' ')) };
    });
    var buscar = $('input.buscar', sec);
    var selOrden = $('[data-orden-col]', sec), selDir = $('[data-orden-dir]', sec), selFilas = $('[data-filas]', sec);
    var info = $('[data-info]', sec), nav = $('[data-pag]', sec);
    var fechas = $$('input[type=date][data-fecha]', sec);
    var est = { orden: -1, dir: 1, pag: 1, vis: filas.slice() };

    // Filtros (selects que no son de orden/filas): la columna se detecta por las opciones
    var filtros = $$('select.campo', sec).filter(function (s) { return !s.hasAttribute('data-orden-col') && !s.hasAttribute('data-orden-dir') && !s.hasAttribute('data-filas'); }).map(function (s) {
      var col = s.getAttribute('data-col');
      if (col !== null) return { sel: s, col: Number(col) };
      var ops = Array.prototype.slice.call(s.options, 1).map(function (o) { return norm(o.textContent); }), mejor = -1, max = 0;
      cols.forEach(function (_, c) {
        var n = filas.filter(function (f) { return ops.indexOf(norm(f.celdas[c])) >= 0; }).length;
        if (n > max) { max = n; mejor = c; }
      });
      return { sel: s, col: mejor };
    });

    var vacio = document.createElement('tr');
    vacio.className = 'sin-resultados'; vacio.hidden = true;
    vacio.innerHTML = '<td colspan="' + cols.length + '">No se encontraron registros con esos criterios.</td>';
    $$('tbody', tabla).pop().appendChild(vacio);

    function tam() { return selFilas ? parseInt(selFilas.value, 10) || 10 : 10; }

    function pintarNav(paginas) {
      if (!nav) return;
      nav.innerHTML = '';
      function enlace(t, p, actual, off) {
        var a = document.createElement('a');
        a.href = '#'; a.textContent = t;
        if (actual) a.className = 'actual';
        if (off) a.setAttribute('aria-disabled', 'true');
        a.addEventListener('click', function (e) { e.preventDefault(); if (off || actual) return; est.pag = p; aplicar(false); });
        nav.appendChild(a);
      }
      enlace('‹', est.pag - 1, false, est.pag <= 1);
      var ult = 0;
      for (var p = 1; p <= paginas; p++) {
        if (p === 1 || p === paginas || Math.abs(p - est.pag) <= 1) {
          if (ult && p - ult > 1) { var s = document.createElement('span'); s.textContent = '…'; s.style.padding = '5px 4px'; nav.appendChild(s); }
          enlace(String(p), p, p === est.pag, false); ult = p;
        }
      }
      enlace('›', est.pag + 1, false, est.pag >= paginas);
    }

    function aplicar(reiniciar) {
      var q = norm(buscar ? buscar.value : '');
      var desde = null, hasta = null;
      fechas.forEach(function (f) {
        if (!f.value) return;
        var p = f.value.split('-'), t = new Date(+p[0], +p[1] - 1, +p[2]).getTime();
        if (f.getAttribute('data-fecha') === 'desde') desde = t; else hasta = t;
      });
      var colFecha = fechas.length ? Number(fechas[0].getAttribute('data-col') || 0) : 0;

      var vis = filas.filter(function (f) {
        if (q && f.busq.indexOf(q) < 0) return false;
        for (var k = 0; k < filtros.length; k++) {
          var fl = filtros[k];
          if (fl.sel.selectedIndex > 0) {
            var val = norm(fl.sel.value);
            if (fl.col >= 0 ? norm(f.celdas[fl.col]) !== val : f.busq.indexOf(val) < 0) return false;
          }
        }
        if (desde !== null || hasta !== null) {
          var t = fechaDe(f.celdas[colFecha]);
          if (t === null || (desde !== null && t < desde) || (hasta !== null && t > hasta)) return false;
        }
        return true;
      });
      vis.sort(function (a, b) { return est.orden >= 0 ? (comparar(a.celdas[est.orden], b.celdas[est.orden], est.dir) || a.i - b.i) : a.i - b.i; });
      est.vis = vis;

      var n = tam(), total = vis.length, paginas = Math.max(1, Math.ceil(total / n));
      if (reiniciar) est.pag = 1;
      if (est.pag > paginas) est.pag = paginas;
      var ini = (est.pag - 1) * n, fin = Math.min(ini + n, total);

      var cuerpo = $$('tbody', tabla).pop();
      filas.forEach(function (f) { f.tr.hidden = true; });
      vis.slice(ini, fin).forEach(function (f) { f.tr.hidden = false; cuerpo.insertBefore(f.tr, vacio); });
      vacio.hidden = total > 0;

      if (info) info.textContent = 'Mostrando ' + (total ? ini + 1 : 0) + ' a ' + fin + ' de ' + total + ' registros' + (total !== filas.length ? ' (filtrado de ' + filas.length + ')' : '');
      pintarNav(paginas);
      ths.forEach(function (th, i) {
        var a = $('a.ord', th); if (!a) return;
        var s = $('span', a), act = i === est.orden;
        a.classList.toggle('activo', act);
        if (s) s.textContent = act ? (est.dir === 1 ? '▲' : '▼') : '↕';
      });
    }

    ths.forEach(function (th, i) {
      var a = $('a.ord', th);
      if (!a) return;
      a.addEventListener('click', function (e) {
        e.preventDefault();
        if (est.orden === i) est.dir = -est.dir; else { est.orden = i; est.dir = 1; }
        if (selOrden) selOrden.selectedIndex = i + 1;
        if (selDir) selDir.selectedIndex = est.dir === 1 ? 0 : 1;
        aplicar(true);
      });
    });
    if (selOrden) selOrden.addEventListener('change', function () { est.orden = selOrden.selectedIndex - 1; aplicar(true); });
    if (selDir) selDir.addEventListener('change', function () { est.dir = selDir.selectedIndex === 0 ? 1 : -1; aplicar(true); });
    if (selFilas) selFilas.addEventListener('change', function () { aplicar(true); });
    if (buscar) {
      buscar.addEventListener('input', function () { aplicar(true); });
      buscar.addEventListener('keydown', function (e) { if (e.key === 'Enter') e.preventDefault(); });
    }
    filtros.forEach(function (f) { f.sel.addEventListener('change', function () { aplicar(true); }); });
    fechas.forEach(function (f) { f.addEventListener('change', function () { aplicar(true); }); });

    sec._tabla = {
      datos: function () {
        var idx = cols.map(function (_, i) { return i; }).filter(function (i) { return i !== iAcc; });
        return { titulo: tituloPagina(), cols: idx.map(function (i) { return cols[i]; }), filas: est.vis.map(function (f) { return idx.map(function (i) { return f.celdas[i] || ''; }); }) };
      }
    };
    aplicar(true);
  }

  /* ---------- Tarjetas (candidatos, cursos) ---------- */
  function iniciarTarjetas(cont) {
    var buscar = $('input.buscar', cont);
    var selects = $$('select.campo', cont);
    function aplicar() {
      var q = norm(buscar ? buscar.value : '');
      $$('[data-fila]', cont).forEach(function (el) {
        var t = norm(el.textContent), ok = !q || t.indexOf(q) >= 0;
        selects.forEach(function (s) { if (s.selectedIndex > 0 && t.indexOf(norm(s.value)) < 0) ok = false; });
        el.classList.toggle('oculto-busqueda', !ok);
      });
    }
    if (buscar) { buscar.addEventListener('input', aplicar); buscar.addEventListener('keydown', function (e) { if (e.key === 'Enter') e.preventDefault(); }); }
    selects.forEach(function (s) { s.addEventListener('change', aplicar); });
  }

  /* ---------- Buscador del menú lateral ---------- */
  function iniciarBuscadorMenu() {
    var inp = $('.menu input[type=search]');
    if (!inp) return;
    inp.addEventListener('input', function () {
      var q = norm(inp.value);
      $$('.menu > a:not(.salir-menu)').forEach(function (a) { a.classList.toggle('oculto-busqueda', !!q && norm(a.textContent).indexOf(q) < 0); });
      $$('.menu details').forEach(function (d) {
        var grupoCoincide = q && norm($('summary', d).textContent).indexOf(q) >= 0, alguno = false;
        $$('a', d).forEach(function (a) {
          var coincide = !q || grupoCoincide || norm(a.textContent).indexOf(q) >= 0;
          a.classList.toggle('oculto-busqueda', !coincide);
          if (coincide && !a.hidden) alguno = true;
        });
        d.classList.toggle('oculto-busqueda', !!q && !alguno);
        if (q && alguno) d.open = true;
      });
    });
  }

  /* ---------- Exportación ---------- */
  function leerJSON(id) { var e = document.getElementById(id); try { return e ? JSON.parse(e.textContent) : null; } catch (x) { return null; } }

  function datosTablaSimple(t) {
    var cols = $$('thead th', t).map(function (th) { return th.textContent.trim(); });
    var filas = $$('tbody tr, tfoot tr', t).filter(function (tr) { return !tr.hidden; }).map(function (tr) { return $$('td', tr).map(celdaTexto); });
    return { titulo: tituloPagina(), cols: cols, filas: filas };
  }

  function datosDe(a) {
    var sec = a.closest('section');
    if (sec && sec._tabla) return sec._tabla.datos();
    var t = sec && $('table', sec);
    if (t) return datosTablaSimple(t);
    var j = leerJSON('datos-export');
    if (!j) return null;
    var visibles = $$('[data-fila]').filter(function (e) { return !e.classList.contains('oculto-busqueda'); }).map(function (e) { return Number(e.getAttribute('data-fila')); });
    return { titulo: j.titulo, cols: j.cols, filas: j.filas.filter(function (_, i) { return visibles.indexOf(i) >= 0; }) };
  }

  function csv(d) {
    var linea = function (a) { return a.map(function (v) { v = String(v == null ? '' : v); return /[";\n\r]/.test(v) ? '"' + v.replace(/"/g, '""') + '"' : v; }).join(';'); };
    return '\ufeff' + [linea(d.cols)].concat(d.filas.map(linea)).join('\r\n') + '\r\n';
  }

  var enc = new TextEncoder();
  function crc32(buf) {
    var t = crc32.t;
    if (!t) { t = crc32.t = []; for (var n = 0, c; n < 256; n++) { c = n; for (var k = 0; k < 8; k++) c = c & 1 ? 0xEDB88320 ^ (c >>> 1) : c >>> 1; t[n] = c >>> 0; } }
    var r = 0xFFFFFFFF;
    for (var i = 0; i < buf.length; i++) r = t[(r ^ buf[i]) & 255] ^ (r >>> 8);
    return (r ^ 0xFFFFFFFF) >>> 0;
  }
  function zip(files) {
    var partes = [], central = [], offset = 0;
    files.forEach(function (f) {
      var nom = enc.encode(f.name), crc = crc32(f.data), tam = f.data.length;
      var h = new DataView(new ArrayBuffer(30));
      h.setUint32(0, 0x04034b50, true); h.setUint16(4, 20, true); h.setUint16(6, 0x0800, true); h.setUint16(8, 0, true); h.setUint16(10, 0, true); h.setUint16(12, 0x21, true);
      h.setUint32(14, crc, true); h.setUint32(18, tam, true); h.setUint32(22, tam, true); h.setUint16(26, nom.length, true); h.setUint16(28, 0, true);
      partes.push(new Uint8Array(h.buffer), nom, f.data);
      var c = new DataView(new ArrayBuffer(46));
      c.setUint32(0, 0x02014b50, true); c.setUint16(4, 20, true); c.setUint16(6, 20, true); c.setUint16(8, 0x0800, true); c.setUint16(10, 0, true); c.setUint16(12, 0, true); c.setUint16(14, 0x21, true);
      c.setUint32(16, crc, true); c.setUint32(20, tam, true); c.setUint32(24, tam, true); c.setUint16(28, nom.length, true);
      c.setUint32(42, offset, true);
      central.push(new Uint8Array(c.buffer), nom);
      offset += 30 + nom.length + tam;
    });
    var cd = 0; central.forEach(function (p) { cd += p.length; });
    var e = new DataView(new ArrayBuffer(22));
    e.setUint32(0, 0x06054b50, true); e.setUint16(8, files.length, true); e.setUint16(10, files.length, true); e.setUint32(12, cd, true); e.setUint32(16, offset, true);
    return new Blob(partes.concat(central, [new Uint8Array(e.buffer)]), { type: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet' });
  }
  function xml(s) { return String(s == null ? '' : s).replace(/[\u0000-\u0008\u000B\u000C\u000E-\u001F]/g, '').replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;'); }
  function letra(i) { var s = ''; i++; while (i > 0) { var m = (i - 1) % 26; s = String.fromCharCode(65 + m) + s; i = Math.floor((i - 1) / 26); } return s; }
  function xlsx(d) {
    var NS = 'http://schemas.openxmlformats.org/spreadsheetml/2006/main', R = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships', PR = 'http://schemas.openxmlformats.org/package/2006/relationships';
    var cab = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>';
    var anchos = d.cols.map(function (c, i) { var m = c.length; d.filas.forEach(function (f) { m = Math.max(m, String(f[i] || '').length); }); return Math.min(Math.max(m + 3, 10), 50); });
    var filas = [d.cols].concat(d.filas).map(function (f, r) {
      return '<row r="' + (r + 1) + '">' + f.map(function (v, c) { return '<c r="' + letra(c) + (r + 1) + '" t="inlineStr"' + (r === 0 ? ' s="1"' : '') + '><is><t xml:space="preserve">' + xml(v) + '</t></is></c>'; }).join('') + '</row>';
    }).join('');
    var hoja = cab + '<worksheet xmlns="' + NS + '"><cols>' + anchos.map(function (w, i) { return '<col min="' + (i + 1) + '" max="' + (i + 1) + '" width="' + w + '" customWidth="1"/>'; }).join('') + '</cols><sheetData>' + filas + '</sheetData></worksheet>';
    var estilos = cab + '<styleSheet xmlns="' + NS + '"><fonts count="2"><font><sz val="11"/><name val="Calibri"/></font><font><b/><sz val="11"/><name val="Calibri"/></font></fonts><fills count="2"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill></fills><borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders><cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs><cellXfs count="2"><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/><xf numFmtId="0" fontId="1" fillId="0" borderId="0" xfId="0" applyFont="1"/></cellXfs><cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles></styleSheet>';
    var f = function (n, t) { return { name: n, data: enc.encode(t) }; };
    return zip([
      f('[Content_Types].xml', cab + '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/><Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/><Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/></Types>'),
      f('_rels/.rels', cab + '<Relationships xmlns="' + PR + '"><Relationship Id="rId1" Type="' + R + '/officeDocument" Target="xl/workbook.xml"/></Relationships>'),
      f('xl/workbook.xml', cab + '<workbook xmlns="' + NS + '" xmlns:r="' + R + '"><sheets><sheet name="Datos" sheetId="1" r:id="rId1"/></sheets></workbook>'),
      f('xl/_rels/workbook.xml.rels', cab + '<Relationships xmlns="' + PR + '"><Relationship Id="rId1" Type="' + R + '/worksheet" Target="worksheets/sheet1.xml"/><Relationship Id="rId2" Type="' + R + '/styles" Target="styles.xml"/></Relationships>'),
      f('xl/styles.xml', estilos),
      f('xl/worksheets/sheet1.xml', hoja)
    ]);
  }

  function descargar(blob, nombre) {
    var a = document.createElement('a');
    a.href = URL.createObjectURL(blob); a.download = nombre;
    document.body.appendChild(a); a.click();
    setTimeout(function () { URL.revokeObjectURL(a.href); a.remove(); }, 1500);
  }

  function imprimir(d) {
    var div = document.createElement('div');
    div.className = 'solo-impresion';
    var h = document.createElement('h1'); h.textContent = d.titulo;
    var s = document.createElement('small'); s.textContent = 'Generado el ' + new Date().toLocaleString('es-VE') + ' · ' + d.filas.length + ' registros';
    var t = document.createElement('table'), th = document.createElement('thead'), tr = document.createElement('tr');
    d.cols.forEach(function (c) { var x = document.createElement('th'); x.textContent = c; tr.appendChild(x); });
    th.appendChild(tr); t.appendChild(th);
    var tb = document.createElement('tbody');
    d.filas.forEach(function (f) { var r = document.createElement('tr'); f.forEach(function (v) { var x = document.createElement('td'); x.textContent = v; r.appendChild(x); }); tb.appendChild(r); });
    t.appendChild(tb); div.appendChild(h); div.appendChild(s); div.appendChild(t);
    document.body.appendChild(div);
    document.body.classList.add('imprimiendo');
    var limpiar = function () { document.body.classList.remove('imprimiendo'); div.remove(); window.removeEventListener('afterprint', limpiar); };
    window.addEventListener('afterprint', limpiar);
    window.print();
    setTimeout(limpiar, 1000);
  }

  function exportarDatos(d, formato) {
    if (!d) return false;
    var base = slug(d.titulo) + '-' + fechaHoy();
    if (!d.filas.length) { toast('No hay registros para exportar con los filtros actuales', 'aviso'); return false; }
    if (formato === 'csv') descargar(new Blob([csv(d)], { type: 'text/csv;charset=utf-8' }), base + '.csv');
    else if (formato === 'xlsx') descargar(xlsx(d), base + '.xlsx');
    else if (formato === 'pdf') imprimir(d);
    else return false;
    if (window.Seguridad) window.Seguridad.log('Exportar', d.titulo + ' (' + formato.toUpperCase() + ', ' + d.filas.length + ' filas)', 'Exitoso');
    if (formato !== 'pdf') toast('Exportado: ' + base + '.' + formato);
    return true;
  }

  function reporte(el) {
    var todos = leerJSON('datos-reportes') || {}, d = todos[el.getAttribute('data-reporte')];
    if (!d) return;
    var copia = { titulo: el.getAttribute('data-titulo') || d.titulo, cols: d.cols, filas: d.filas.slice() };
    var filtro = el.getAttribute('data-filtrar');
    if (filtro) {
      var ci = copia.cols.indexOf('Estado'), ok = filtro.split(',');
      copia.filas = copia.filas.filter(function (f) { return ok.indexOf(f[ci]) >= 0; });
    }
    exportarDatos(copia, el.getAttribute('data-formato') || 'xlsx');
  }

  document.addEventListener('click', function (e) {
    var a = e.target.closest('[data-exportar]');
    if (a) {
      e.preventDefault();
      var det = a.closest('details'); if (det) det.removeAttribute('open');
      exportarDatos(datosDe(a), a.getAttribute('data-exportar'));
      return;
    }
    var r = e.target.closest('[data-reporte]');
    if (r) {
      e.preventDefault();
      if (!document.body.hasAttribute('data-reportes-historial')) reporte(r);
      return;
    }
    $$('details.exportar[open]').forEach(function (d) { if (!d.contains(e.target)) d.removeAttribute('open'); });
  });

  function arrancar() {
    $$('section.tarjeta').forEach(function (sec) { if ($('table.resp', sec)) iniciarTabla(sec); });
    $$('[data-tarjetas]').forEach(iniciarTarjetas);
    iniciarBuscadorMenu();
  }
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', arrancar); else arrancar();

  window.Tablas = { exportar: exportarDatos };
})();
