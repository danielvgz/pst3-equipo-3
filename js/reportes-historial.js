(function () {
  'use strict';

  var CLAVE = 'rrhh.reportes.historial';
  var VIGENCIA_DIAS = 30;
  var cuerpo = document.getElementById('historial-reportes');
  var mensaje = document.getElementById('mensaje-reportes');
  var listos = true;
  var reportes;

  function escapar(valor) {
    return String(valor == null ? '' : valor).replace(/[&<>"']/g, function (caracter) {
      return { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[caracter];
    });
  }

  function avisar(texto, tipo) {
    mensaje.textContent = texto;
    mensaje.className = 'alerta ' + tipo;
    mensaje.hidden = false;
  }

  function tienePermiso() {
    return !window.Seguridad || window.Seguridad.tienePermiso('reportes', 'ejecutar');
  }

  function guardar() {
    try {
      localStorage.setItem(CLAVE, JSON.stringify(reportes));
      return true;
    } catch (error) {
      avisar('No se pudo guardar el historial en este navegador: ' + error.message, 'error');
      return false;
    }
  }

  function cargar() {
    var valor = localStorage.getItem(CLAVE);
    if (valor === null) return [];
    var datos = JSON.parse(valor);
    if (!Array.isArray(datos) || datos.some(function (item) {
      return !item || typeof item.id !== 'string' || typeof item.titulo !== 'string' ||
        typeof item.formato !== 'string' || typeof item.autor !== 'string' ||
        typeof item.generado !== 'string' || !Number.isFinite(Date.parse(item.generado)) ||
        typeof item.vence !== 'string' || !Number.isFinite(Date.parse(item.vence)) ||
        (item.estado !== 'Vencido' && (!item.datos || !Array.isArray(item.datos.cols) || !Array.isArray(item.datos.filas)));
    })) {
      throw new Error('El historial guardado tiene un formato no válido.');
    }
    return datos;
  }

  function formatearFecha(valor) {
    return new Intl.DateTimeFormat('es-VE', { dateStyle: 'medium', timeStyle: 'short' }).format(new Date(valor));
  }

  function estadoReporte(reporte) {
    if (new Date(reporte.vence).getTime() <= Date.now()) return 'Vencido';
    if (reporte.estado === 'Fallido') return 'Fallido';
    if (reporte.estado === 'Sin datos') return 'Sin datos';
    return 'Disponible';
  }

  function claseEstado(estado) {
    if (estado === 'Disponible') return 'ok';
    if (estado === 'Vencido' || estado === 'Fallido') return 'no';
    return 'pend';
  }

  function limpiarVencidos() {
    var cambio = false;
    reportes.forEach(function (reporte) {
      if (reporte.datos && new Date(reporte.vence).getTime() <= Date.now()) {
        reporte.estado = 'Vencido';
        reporte.datos = null;
        cambio = true;
      }
    });
    if (cambio) guardar();
  }

  function dibujar() {
    limpiarVencidos();
    reportes.sort(function (a, b) { return new Date(b.generado) - new Date(a.generado); });
    document.getElementById('sin-reportes').hidden = reportes.length > 0;
    cuerpo.innerHTML = reportes.map(function (reporte) {
      var estado = estadoReporte(reporte);
      var puedeDescargar = estado === 'Disponible' && tienePermiso();
      var boton = puedeDescargar
        ? '<button class="btn btn-s" type="button" data-descargar-reporte="' + escapar(reporte.id) + '">Descargar ' + escapar(reporte.formato.toUpperCase()) + '</button>'
        : '<button class="btn btn-s" type="button" disabled>' + (estado === 'Vencido' ? 'Archivo vencido' : estado === 'Disponible' ? 'Sin permiso' : 'No disponible') + '</button>';
      return '<tr>' +
        '<td data-label="Reporte">' + escapar(reporte.titulo) + '</td>' +
        '<td data-label="Formato">' + escapar(reporte.formato.toUpperCase()) + '</td>' +
        '<td data-label="Estado"><span class="chip ' + claseEstado(estado) + '">' + escapar(estado) + '</span></td>' +
        '<td data-label="Autor">' + escapar(reporte.autor) + '</td>' +
        '<td data-label="Fecha de generación">' + escapar(formatearFecha(reporte.generado)) + '</td>' +
        '<td data-label="Vence">' + escapar(formatearFecha(reporte.vence)) + '</td>' +
        '<td class="num" data-label="Descargas">' + escapar(reporte.descargas) + '</td>' +
        '<td data-label="Archivo">' + boton + '</td></tr>';
    }).join('');
  }

  function datosReporte(enlace) {
    var todos = JSON.parse(document.getElementById('datos-reportes').textContent);
    var original = todos[enlace.getAttribute('data-reporte')];
    if (!original) throw new Error('No se encontró la información del reporte solicitado.');
    var datos = {
      titulo: enlace.getAttribute('data-titulo') || original.titulo,
      cols: original.cols.slice(),
      filas: original.filas.map(function (fila) { return fila.slice(); })
    };
    var filtro = enlace.getAttribute('data-filtrar');
    if (filtro) {
      var indiceEstado = datos.cols.indexOf('Estado');
      var permitidos = filtro.split(',');
      datos.filas = datos.filas.filter(function (fila) { return permitidos.indexOf(fila[indiceEstado]) >= 0; });
    }
    return datos;
  }

  function generar(enlace) {
    if (!listos) {
      avisar('No se puede generar el reporte porque no se pudo cargar el historial.', 'error');
      return;
    }
    if (!tienePermiso()) {
      avisar('No tiene permiso para generar reportes.', 'error');
      return;
    }

    var datos;
    try {
      datos = datosReporte(enlace);
    } catch (error) {
      avisar('No se pudo preparar el reporte: ' + error.message, 'error');
      return;
    }

    var ahora = new Date();
    var vence = new Date(ahora.getTime() + VIGENCIA_DIAS * 24 * 60 * 60 * 1000);
    var reporte = {
      id: 'REP-' + Date.now() + '-' + Math.random().toString(36).slice(2, 7),
      titulo: datos.titulo,
      formato: enlace.getAttribute('data-formato') || 'xlsx',
      estado: datos.filas.length ? 'Disponible' : 'Sin datos',
      autor: document.querySelector('[data-usuario-nombre]').textContent.trim(),
      generado: ahora.toISOString(),
      vence: vence.toISOString(),
      descargas: 0,
      datos: datos
    };
    reportes.unshift(reporte);
    if (!guardar()) {
      reportes.shift();
      return;
    }

    if (reporte.estado === 'Sin datos') {
      dibujar();
      avisar('El reporte se guardó en el historial, pero no tiene filas para descargar.', 'aviso');
      return;
    }

    try {
      if (!window.Tablas.exportar(reporte.datos, reporte.formato)) {
        reporte.estado = 'Fallido';
        guardar();
        dibujar();
        avisar('No se pudo generar el archivo del reporte.', 'error');
        return;
      }
      reporte.descargas = 1;
      if (!guardar()) return;
      if (window.Seguridad) window.Seguridad.log('Generar reporte', reporte.titulo + ' (' + reporte.formato.toUpperCase() + ')', 'Exitoso');
      dibujar();
      avisar('Reporte generado y agregado al historial. Estará disponible durante 30 días.', 'ok');
    } catch (error) {
      reporte.estado = 'Fallido';
      guardar();
      dibujar();
      avisar('Falló la generación del reporte: ' + error.message, 'error');
    }
  }

  function descargar(id) {
    var reporte = reportes.find(function (item) { return item.id === id; });
    if (!reporte) {
      avisar('No se encontró el archivo en el historial.', 'error');
      return;
    }
    if (estadoReporte(reporte) !== 'Disponible' || !tienePermiso()) {
      dibujar();
      avisar(estadoReporte(reporte) === 'Vencido' ? 'El plazo de descarga de este archivo ya venció.' : 'No tiene permiso para descargar este reporte.', 'aviso');
      return;
    }
    try {
      if (!window.Tablas.exportar(reporte.datos, reporte.formato)) {
        avisar('No se pudo descargar el archivo del reporte.', 'error');
        return;
      }
      reporte.descargas++;
      reporte.ultimaDescarga = new Date().toISOString();
      if (!guardar()) return;
      if (window.Seguridad) window.Seguridad.log('Descargar reporte', reporte.titulo + ' (' + reporte.formato.toUpperCase() + ')', 'Exitoso');
      dibujar();
      avisar('Descarga del reporte iniciada.', 'ok');
    } catch (error) {
      avisar('Falló la descarga del reporte: ' + error.message, 'error');
    }
  }

  try {
    reportes = cargar();
    listos = true;
  } catch (error) {
    reportes = [];
    listos = false;
    avisar('No se pudo cargar el historial de reportes: ' + error.message, 'error');
  }

  dibujar();
  document.addEventListener('click', function (evento) {
    var enlace = evento.target.closest('[data-reporte]');
    if (enlace) {
      evento.preventDefault();
      generar(enlace);
      return;
    }
    var boton = evento.target.closest('[data-descargar-reporte]');
    if (boton) {
      descargar(boton.getAttribute('data-descargar-reporte'));
    }
  });
})();
