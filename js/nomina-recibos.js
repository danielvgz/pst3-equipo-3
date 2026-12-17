(function () {
  'use strict';

  function leerRecibos() {
    try {
      return JSON.parse(localStorage.getItem('rrhh.recibos') || '[]');
    } catch (error) {
      throw new Error('No se pudieron leer los recibos guardados.');
    }
  }

  function moneda(valor) {
    return '$ ' + Number(valor || 0).toLocaleString('es-VE', { minimumFractionDigits: 2, maximumFractionDigits: 2 });
  }

  function celda(fila, etiqueta, valor, clase) {
    var td = document.createElement('td');
    td.dataset.label = etiqueta;
    td.textContent = valor;
    if (clase) td.className = clase;
    fila.appendChild(td);
    return td;
  }

  function mostrarError(mensaje) {
    if (window.Seguridad) window.Seguridad.toast(mensaje, 'error');
    else console.error(mensaje);
  }

  function listarRecibos() {
    var cuerpo = document.querySelector('[data-recibos-generados]');
    if (!cuerpo) return;
    try {
      var recibos = leerRecibos();
      cuerpo.replaceChildren();
      if (!recibos.length) {
        var vacio = document.createElement('tr');
        var mensaje = document.createElement('td');
        mensaje.colSpan = 8;
        mensaje.textContent = 'No hay recibos generados desde el cálculo de nómina.';
        vacio.appendChild(mensaje);
        cuerpo.appendChild(vacio);
      }
      recibos.forEach(function (recibo) {
        var fila = document.createElement('tr');
        celda(fila, 'N.º', recibo.numero);
        celda(fila, 'Empleado', recibo.empleado);
        celda(fila, 'Periodo', recibo.periodo + ' · ' + recibo.tipo);
        celda(fila, 'Asignaciones', moneda(recibo.asignaciones), 'num');
        celda(fila, 'Deducciones', moneda(recibo.deducciones), 'num');
        celda(fila, 'Neto', moneda(recibo.neto), 'num');
        var estado = celda(fila, 'Estado', '');
        var chip = document.createElement('span');
        chip.className = 'chip ' + (recibo.estado === 'Pagado' ? 'ok' : recibo.estado === 'Anulado' ? 'no' : 'pend');
        chip.textContent = recibo.estado;
        estado.appendChild(chip);
        var acciones = celda(fila, 'Acciones', '', 'acc');
        var enlace = document.createElement('a');
        enlace.href = 'recibos-ver.html?recibo=' + encodeURIComponent(recibo.id);
        enlace.setAttribute('aria-label', 'Ver recibo de ' + recibo.empleado);
        enlace.title = 'Ver detalle';
        enlace.textContent = '👁';
        acciones.appendChild(enlace);
        cuerpo.appendChild(fila);
      });
    } catch (error) {
      mostrarError(error.message);
    }
  }

  function verRecibo() {
    var panel = document.querySelector('[data-recibo-dinamico]');
    var id = new URLSearchParams(location.search).get('recibo');
    if (!panel || !id) return;
    try {
      var recibo = leerRecibos().find(function (actual) { return actual.id === id; });
      if (!recibo) throw new Error('No se encontró el recibo solicitado.');
      panel.hidden = false;
      document.querySelector('[data-recibo-titulo]').textContent = 'Recibo: ' + recibo.empleado;
      document.title = 'Recibo: ' + recibo.empleado + ' – RRHH';
      document.querySelector('[data-recibo-editar]').hidden = true;
      panel.querySelector('[data-recibo-numero]').textContent = recibo.numero;
      panel.querySelector('[data-recibo-empleado]').textContent = recibo.empleado;
      panel.querySelector('[data-recibo-periodo]').textContent = recibo.periodo;
      panel.querySelector('[data-recibo-tipo]').textContent = recibo.tipo;
      panel.querySelector('[data-recibo-asignaciones]').textContent = moneda(recibo.asignaciones);
      panel.querySelector('[data-recibo-deducciones]').textContent = moneda(recibo.deducciones);
      panel.querySelector('[data-recibo-neto]').textContent = moneda(recibo.neto);
      var estado = panel.querySelector('[data-recibo-estado]');
      estado.textContent = recibo.estado;
      estado.className = 'chip ' + (recibo.estado === 'Pagado' ? 'ok' : recibo.estado === 'Anulado' ? 'no' : 'pend');

      var cuerpo = panel.querySelector('[data-recibo-lineas]');
      cuerpo.replaceChildren();
      recibo.conceptos.forEach(function (concepto) {
        var fila = document.createElement('tr');
        celda(fila, 'Concepto', concepto.concepto);
        celda(fila, 'Tipo', concepto.tipo);
        celda(fila, 'Monto', moneda(concepto.monto), 'num');
        cuerpo.appendChild(fila);
      });
      document.querySelector('[data-recibo-estatico]').hidden = true;
    } catch (error) {
      mostrarError(error.message);
      panel.hidden = false;
      panel.querySelector('[data-recibo-dinamico-error]').textContent = error.message;
      panel.querySelector('[data-recibo-dinamico-error]').hidden = false;
    }
  }

  function iniciar() {
    listarRecibos();
    verRecibo();
  }

  window.addEventListener('rrhh:pagina-lista', iniciar);
})();
