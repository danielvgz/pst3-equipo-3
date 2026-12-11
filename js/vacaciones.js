(function () {
  'use strict';

  var CLAVE = 'rrhh.vacaciones.solicitudes';
  var empleados = ['María Pérez', 'José Rodríguez', 'Ana Gómez', 'Luis Torres', 'Carla Mendoza'];
  var ejemplos = [
    { id: 'VAC-001', empleado: 'María Pérez', desde: '2026-12-14', hasta: '2026-12-18', dias: 5, bono: 250, motivo: 'Vacaciones de fin de año', estado: 'Pendiente', creado: '2026-12-01T10:00:00.000Z', resuelto: '', aprobador: '', detalle: '' },
    { id: 'VAC-002', empleado: 'José Rodríguez', desde: '2026-11-02', hasta: '2026-11-06', dias: 5, bono: 180, motivo: '', estado: 'Aprobada', creado: '2026-10-12T10:00:00.000Z', resuelto: '2026-10-13T15:00:00.000Z', aprobador: 'Ana Gómez', detalle: '' },
    { id: 'VAC-003', empleado: 'Ana Gómez', desde: '2026-09-14', hasta: '2026-09-18', dias: 5, bono: 200, motivo: 'Viaje familiar', estado: 'Rechazada', creado: '2026-08-20T10:00:00.000Z', resuelto: '2026-08-21T15:00:00.000Z', aprobador: 'Administrador', detalle: 'Fechas no disponibles' }
  ];

  var formulario = document.getElementById('form-vacaciones');
  var mensaje = document.getElementById('vacaciones-mensaje');
  var desde = document.getElementById('vac-desde');
  var hasta = document.getElementById('vac-hasta');
  var dias = document.getElementById('vac-dias');
  var moneda = new Intl.NumberFormat('es-VE', { minimumFractionDigits: 2, maximumFractionDigits: 2 });

  function leerSolicitudes() {
    var valor = localStorage.getItem(CLAVE);
    if (valor === null) {
      localStorage.setItem(CLAVE, JSON.stringify(ejemplos));
      return ejemplos.slice();
    }
    var datos = JSON.parse(valor);
    if (!Array.isArray(datos)) throw new Error('El historial guardado de vacaciones no tiene un formato válido.');
    return datos;
  }

  var solicitudes;
  try {
    solicitudes = leerSolicitudes();
  } catch (error) {
    mensaje.textContent = 'No se pudieron cargar las solicitudes de vacaciones: ' + error.message;
    mensaje.className = 'alerta error';
    mensaje.hidden = false;
    formulario.querySelector('[type="submit"]').disabled = true;
    return;
  }

  function guardarSolicitudes() {
    try {
      localStorage.setItem(CLAVE, JSON.stringify(solicitudes));
      return true;
    } catch (error) {
      mostrarMensaje('No se pudo guardar el cambio en este navegador: ' + error.message, 'error');
      return false;
    }
  }

  function escapar(valor) {
    return String(valor == null ? '' : valor).replace(/[&<>"']/g, function (caracter) {
      return { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[caracter];
    });
  }

  function fechaLocal(valor) {
    if (!valor) return null;
    var partes = valor.split('-').map(Number);
    return new Date(partes[0], partes[1] - 1, partes[2], 12);
  }

  function fechaTexto(valor) {
    var fecha = fechaLocal(valor);
    return fecha ? new Intl.DateTimeFormat('es-VE').format(fecha) : '—';
  }

  function rangoTexto(solicitud) {
    return fechaTexto(solicitud.desde) + ' – ' + fechaTexto(solicitud.hasta);
  }

  function contarDiasHabiles(inicio, fin) {
    var primero = fechaLocal(inicio);
    var ultimo = fechaLocal(fin);
    if (!primero || !ultimo || ultimo < primero) return 0;
    var cantidad = 0;
    for (var dia = primero; dia <= ultimo; dia.setDate(dia.getDate() + 1)) {
      if (dia.getDay() !== 0 && dia.getDay() !== 6) cantidad++;
    }
    return cantidad;
  }

  function actualizarDias() {
    dias.value = contarDiasHabiles(desde.value, hasta.value);
    hasta.setCustomValidity(hasta.value && desde.value && hasta.value < desde.value ? 'La fecha de fin debe ser igual o posterior a la de inicio.' : '');
  }

  function tienePermiso(accion) {
    return !window.Seguridad || window.Seguridad.tienePermiso('vacaciones', accion);
  }

  function mostrarMensaje(texto, tipo) {
    mensaje.textContent = texto;
    mensaje.className = 'alerta ' + tipo;
    mensaje.hidden = false;
    mensaje.scrollIntoView({ behavior: 'smooth', block: 'nearest' });
  }

  function chip(estado) {
    var clase = estado === 'Aprobada' ? 'ok' : estado === 'Rechazada' ? 'no' : 'pend';
    return '<span class="chip ' + clase + '">' + escapar(estado) + '</span>';
  }

  function dibujar() {
    var pendientes = solicitudes.filter(function (solicitud) { return solicitud.estado === 'Pendiente'; });
    var consulta = document.getElementById('buscar-pendientes').value.trim().toLocaleLowerCase('es');
    var puedeActualizar = tienePermiso('actualizar');
    var filtradas = pendientes.filter(function (solicitud) {
      return solicitud.empleado.toLocaleLowerCase('es').includes(consulta);
    });

    document.getElementById('total-pendientes').textContent = pendientes.length;
    document.getElementById('total-aprobadas').textContent = solicitudes.filter(function (s) { return s.estado === 'Aprobada'; }).length;
    document.getElementById('total-solicitudes').textContent = solicitudes.length;
    var sinPendientes = document.getElementById('sin-pendientes');
    sinPendientes.textContent = pendientes.length
      ? 'No se encontraron solicitudes pendientes para esa búsqueda.'
      : 'No hay solicitudes pendientes de aprobación.';
    sinPendientes.hidden = filtradas.length > 0;
    document.getElementById('tabla-pendientes').innerHTML = filtradas.map(function (solicitud) {
      return '<tr>' +
        '<td data-label="Trabajador">' + escapar(solicitud.empleado) + '</td>' +
        '<td data-label="Fechas">' + rangoTexto(solicitud) + '</td>' +
        '<td class="num" data-label="Días hábiles">' + escapar(solicitud.dias) + '</td>' +
        '<td class="num" data-label="Bono">' + moneda.format(Number(solicitud.bono)) + '</td>' +
        '<td data-label="Observaciones">' + (escapar(solicitud.motivo) || '—') + '</td>' +
        '<td class="vacaciones-acciones" data-label="Acciones">' + (puedeActualizar ?
          '<button class="btn btn-p" type="button" data-decision="Aprobada" data-id="' + escapar(solicitud.id) + '" data-permiso="actualizar" aria-label="Aprobar solicitud de ' + escapar(solicitud.empleado) + '">Aprobar</button>' +
          '<button class="btn btn-d" type="button" data-decision="Rechazada" data-id="' + escapar(solicitud.id) + '" data-permiso="actualizar" aria-label="Rechazar solicitud de ' + escapar(solicitud.empleado) + '">Rechazar</button>' : 'Solo lectura') +
        '</td></tr>';
    }).join('');

    var trabajador = document.getElementById('filtro-trabajador').value;
    var historial = solicitudes.filter(function (solicitud) { return !trabajador || solicitud.empleado === trabajador; });
    document.getElementById('sin-historial').hidden = historial.length > 0;
    document.getElementById('tabla-historial').innerHTML = historial.map(function (solicitud) {
      var decision = solicitud.resuelto
        ? escapar(solicitud.aprobador) + '<br><small>' + escapar(new Intl.DateTimeFormat('es-VE', { dateStyle: 'medium' }).format(new Date(solicitud.resuelto))) + '</small>'
        : '—';
      return '<tr>' +
        '<td data-label="N.º">' + escapar(solicitud.id) + '</td>' +
        '<td data-label="Trabajador">' + escapar(solicitud.empleado) + '</td>' +
        '<td data-label="Fechas">' + rangoTexto(solicitud) + '</td>' +
        '<td class="num" data-label="Días hábiles">' + escapar(solicitud.dias) + '</td>' +
        '<td class="num" data-label="Bono">' + moneda.format(Number(solicitud.bono)) + '</td>' +
        '<td data-label="Estado">' + chip(solicitud.estado) + (solicitud.detalle ? '<small class="vacaciones-detalle">' + escapar(solicitud.detalle) + '</small>' : '') + '</td>' +
        '<td data-label="Resuelto por / fecha">' + decision + '</td></tr>';
    }).join('');
  }

  desde.addEventListener('change', actualizarDias);
  hasta.addEventListener('change', actualizarDias);
  function fechaMinima() {
    var hoy = new Date();
    return hoy.getFullYear() + '-' + String(hoy.getMonth() + 1).padStart(2, '0') + '-' + String(hoy.getDate()).padStart(2, '0');
  }
  desde.min = fechaMinima();
  hasta.min = fechaMinima();
  document.getElementById('buscar-pendientes').addEventListener('input', dibujar);
  document.getElementById('filtro-trabajador').addEventListener('change', dibujar);

  formulario.addEventListener('submit', function (evento) {
    evento.preventDefault();
    if (!tienePermiso('crear')) {
      mostrarMensaje('No tiene permiso para crear solicitudes de vacaciones.', 'error');
      return;
    }
    actualizarDias();
    if (!formulario.reportValidity()) return;
    if (Number(dias.value) < 1) {
      hasta.setCustomValidity('El rango debe incluir al menos un día hábil.');
      hasta.reportValidity();
      return;
    }
    var solicitud = {
      id: 'VAC-' + Date.now(),
      empleado: document.getElementById('vac-empleado').value,
      desde: desde.value,
      hasta: hasta.value,
      dias: Number(dias.value),
      bono: Number(document.getElementById('vac-bono').value),
      motivo: document.getElementById('vac-motivo').value.trim(),
      estado: 'Pendiente',
      creado: new Date().toISOString(),
      resuelto: '',
      aprobador: '',
      detalle: ''
    };
    solicitudes.unshift(solicitud);
    if (!guardarSolicitudes()) {
      solicitudes.shift();
      return;
    }
    if (window.Seguridad) window.Seguridad.log('Crear solicitud de vacaciones', solicitud.id, 'Exitoso');
    formulario.reset();
    dias.value = '0';
    hasta.setCustomValidity('');
    dibujar();
    mostrarMensaje('La solicitud quedó registrada en la bandeja de aprobación.', 'ok');
  });

  document.getElementById('tabla-pendientes').addEventListener('click', function (evento) {
    var boton = evento.target.closest('button[data-decision]');
    if (!boton) return;
    var solicitud = solicitudes.find(function (item) { return item.id === boton.dataset.id; });
    if (!tienePermiso('actualizar') || !solicitud || solicitud.estado !== 'Pendiente') return;
    var decision = boton.dataset.decision;
    if (!window.confirm('¿Confirma ' + (decision === 'Aprobada' ? 'aprobar' : 'rechazar') + ' las vacaciones de ' + solicitud.empleado + '?')) return;
    solicitud.estado = decision;
    solicitud.resuelto = new Date().toISOString();
    solicitud.aprobador = document.querySelector('[data-usuario-nombre]').textContent.trim();
    solicitud.detalle = decision === 'Rechazada' ? 'Rechazada desde la bandeja de aprobación' : '';
    if (!guardarSolicitudes()) {
      solicitud.estado = 'Pendiente';
      solicitud.resuelto = '';
      solicitud.aprobador = '';
      solicitud.detalle = '';
      return;
    }
    if (window.Seguridad) window.Seguridad.log(decision === 'Aprobada' ? 'Aprobar vacaciones' : 'Rechazar vacaciones', solicitud.id, 'Exitoso');
    dibujar();
    mostrarMensaje('La solicitud fue ' + (decision === 'Aprobada' ? 'aprobada' : 'rechazada') + '.', 'ok');
  });

  dibujar();
})();
