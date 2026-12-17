(function () {
  'use strict';

  var RUNS_KEY = 'rrhh.nominas';
  var RECEIPTS_KEY = 'rrhh.recibos';
  var empleados = [
    { nombre: 'María Pérez', departamento: 'Cocina', sueldo: 160, bono: 25, deduccion: 8 },
    { nombre: 'José Rodríguez', departamento: 'Salón', sueldo: 150, bono: 25, deduccion: 7.5 },
    { nombre: 'Ana Gómez', departamento: 'Administración', sueldo: 165, bono: 40, deduccion: 8.25 }
  ];
  var inicializado = false;
  var $ = function (selector, root) { return (root || document).querySelector(selector); };
  var $$ = function (selector, root) { return Array.prototype.slice.call((root || document).querySelectorAll(selector)); };

  function leer(clave) {
    try {
      var valor = localStorage.getItem(clave);
      return valor ? JSON.parse(valor) : [];
    } catch (error) {
      throw new Error('No se pudieron leer los datos guardados de nómina.');
    }
  }

  function guardar(clave, valor) {
    try {
      localStorage.setItem(clave, JSON.stringify(valor));
    } catch (error) {
      throw new Error('No se pudieron guardar los datos de nómina en este navegador.');
    }
  }

  function parametros() {
    return {
      periodo: $('#periodo-nomina').value,
      tipo: $('#tipo-nomina').value,
      departamento: $('#departamento-nomina').value,
      sucursal: $('#sucursal-nomina').value
    };
  }

  function claveParametros(parametrosActuales) {
    return JSON.stringify([parametrosActuales.periodo, parametrosActuales.tipo, parametrosActuales.departamento, parametrosActuales.sucursal]);
  }

  function buscarNomina() {
    var clave = claveParametros(parametros());
    return leer(RUNS_KEY).find(function (nomina) { return nomina.clave === clave; }) || null;
  }

  function guardarNomina(nomina) {
    var nominas = leer(RUNS_KEY);
    var indice = nominas.findIndex(function (existente) { return existente.clave === nomina.clave; });
    if (indice < 0) nominas.push(nomina);
    else nominas[indice] = nomina;
    guardar(RUNS_KEY, nominas);
  }

  function cargarPeriodosGuardados() {
    var selector = $('#periodo-nomina');
    var disponibles = Array.prototype.map.call(selector.options, function (opcion) { return opcion.value; });
    leer(RUNS_KEY).forEach(function (nomina) {
      if (disponibles.indexOf(nomina.periodo) >= 0) return;
      var opcion = document.createElement('option');
      opcion.value = nomina.periodo;
      opcion.textContent = nomina.periodo;
      selector.appendChild(opcion);
      disponibles.push(nomina.periodo);
    });
  }

  function nuevoPeriodo() {
    var nominas = leer(RUNS_KEY);
    var usados = nominas.map(function (nomina) { return nomina.periodo; });
    var selector = $('#periodo-nomina');
    var fecha = new Date();
    fecha.setDate(1);
    fecha.setMonth(fecha.getMonth() + 1);
    for (var mes = 0; mes < 24; mes++) {
      var periodo = new Intl.DateTimeFormat('es-VE', { month: 'long', year: 'numeric' }).format(fecha);
      periodo = periodo.charAt(0).toUpperCase() + periodo.slice(1);
      for (var quincena = 1; quincena <= 2; quincena++) {
        var etiqueta = periodo + ' – Quincena ' + quincena;
        if (usados.indexOf(etiqueta) >= 0) continue;
        var opcion = document.createElement('option');
        opcion.value = etiqueta;
        opcion.textContent = etiqueta;
        selector.appendChild(opcion);
        selector.value = etiqueta;
        return;
      }
      fecha.setMonth(fecha.getMonth() + 1);
    }
    throw new Error('No se pudo encontrar un periodo nuevo.');
  }

  function moneda(valor) {
    return '$ ' + Number(valor || 0).toLocaleString('es-VE', { minimumFractionDigits: 2, maximumFractionDigits: 2 });
  }

  function mostrarMensaje(texto, error) {
    var mensaje = $('[data-nomina-mensaje]');
    mensaje.textContent = texto;
    mensaje.className = error ? 'alerta error' : 'meta-aud';
    if (texto && window.Seguridad) window.Seguridad.toast(texto, error ? 'error' : 'ok');
  }

  function esTerminal(estado) {
    return estado === 'aprobada' || estado === 'pagada' || estado === 'anulada';
  }

  function permiso(accion) {
    return !!(window.Seguridad && window.Seguridad.tienePermiso('nomina', accion));
  }

  function agregarCelda(fila, texto, clase) {
    var celda = document.createElement('td');
    celda.textContent = texto;
    if (clase) celda.className = clase;
    fila.appendChild(celda);
  }

  function totales(nomina) {
    return (nomina && nomina.detalle || []).reduce(function (total, linea) {
      total.sueldos += linea.sueldo;
      total.asignaciones += linea.asignaciones;
      total.deducciones += linea.deducciones;
      total.neto += linea.neto;
      return total;
    }, { sueldos: 0, asignaciones: 0, deducciones: 0, neto: 0 });
  }

  function renderizarDetalle(nomina) {
    var cuerpo = $('[data-nomina-detalle]');
    var lineas = nomina && nomina.detalle || [];
    cuerpo.replaceChildren();
    if (!lineas.length) {
      var vacio = document.createElement('tr');
      var celda = document.createElement('td');
      celda.colSpan = 5;
      celda.textContent = nomina ? 'Borrador guardado; todavía no se ha calculado.' : 'Seleccione los parámetros y calcule la nómina.';
      vacio.appendChild(celda);
      cuerpo.appendChild(vacio);
    } else {
      lineas.forEach(function (linea) {
        var fila = document.createElement('tr');
        agregarCelda(fila, linea.empleado);
        agregarCelda(fila, moneda(linea.sueldo), 'num');
        agregarCelda(fila, moneda(linea.asignaciones), 'num');
        agregarCelda(fila, moneda(linea.deducciones), 'num');
        agregarCelda(fila, moneda(linea.neto), 'num');
        cuerpo.appendChild(fila);
      });
    }
    var total = totales(nomina);
    $('[data-total-sueldos]').textContent = moneda(total.sueldos);
    $('[data-total-asignaciones-tabla]').textContent = moneda(total.asignaciones);
    $('[data-total-deducciones-tabla]').textContent = moneda(total.deducciones);
    $('[data-total-neto-tabla]').textContent = moneda(total.neto);
    $('[data-total-asignaciones]').textContent = moneda(total.sueldos + total.asignaciones);
    $('[data-total-deducciones]').textContent = moneda(total.deducciones);
    $('[data-total-neto]').textContent = moneda(total.neto);
  }

  function crearAccion(contenedor, accion, texto, clase) {
    var boton = document.createElement('button');
    boton.type = 'button';
    boton.className = 'btn ' + clase;
    boton.dataset.nominaAccion = accion;
    boton.textContent = texto;
    contenedor.appendChild(boton);
  }

  function renderizar() {
    var nomina = buscarNomina();
    var estado = nomina ? nomina.estado : '';
    var etiquetas = {
      borrador: 'Borrador',
      calculada: 'Calculada',
      aprobada: 'Aprobada',
      pagada: 'Pagada',
      anulada: 'Anulada'
    };
    var chip = $('[data-nomina-estado]');
    chip.textContent = etiquetas[estado] || 'Sin calcular';
    chip.className = 'chip ' + (estado === 'aprobada' || estado === 'pagada' ? 'ok' : estado === 'anulada' ? 'no' : 'pend');
    renderizarDetalle(nomina);

    var soloLectura = esTerminal(estado);
    $$('[data-nomina-control]').forEach(function (control) { control.disabled = soloLectura; });
    $$('[data-nomina-accion="calcular"], [data-nomina-accion="guardar"], [data-nomina-accion="cerrar"]').forEach(function (boton) {
      boton.hidden = !permiso('ejecutar') || soloLectura;
    });
    $('[data-nomina-accion="guardar"]').hidden = !permiso('ejecutar') || soloLectura || estado === 'calculada';
    $('[data-nomina-accion="calcular"]').disabled = !nomina || estado === 'borrador' || estado === 'calculada' ? false : true;
    $('[data-nomina-accion="cerrar"]').hidden = !permiso('ejecutar') || !nomina || estado !== 'calculada' || nomina.recibosGenerados;

    var enlaceRecibos = $('[data-nomina-recibos]');
    enlaceRecibos.hidden = !(nomina && nomina.recibosGenerados);
    var transiciones = $('[data-nomina-transiciones]');
    transiciones.replaceChildren();
    if (permiso('aprobar')) {
      if (estado === 'calculada' && nomina.recibosGenerados) crearAccion(transiciones, 'aprobar', 'Aprobar nómina', 'btn-p');
      if (estado === 'aprobada') crearAccion(transiciones, 'pagar', 'Marcar como pagada', 'btn-p');
      if (nomina && estado !== 'pagada' && estado !== 'anulada') crearAccion(transiciones, 'anular', 'Anular nómina', 'btn-d');
    }
    if (nomina && esTerminal(estado) && permiso('ejecutar')) crearAccion(transiciones, 'nueva', 'Iniciar otra nómina', 'btn-s');
  }

  function nuevoBorrador() {
    var params = parametros();
    return {
      id: 'nomina-' + Date.now(),
      clave: claveParametros(params),
      periodo: params.periodo,
      tipo: params.tipo,
      departamento: params.departamento,
      sucursal: params.sucursal,
      estado: 'borrador',
      recibosGenerados: false,
      detalle: []
    };
  }

  function calcularLineas(nomina) {
    return empleados.filter(function (empleado) {
      return nomina.departamento === 'Todos' || nomina.departamento === empleado.departamento;
    }).map(function (empleado) {
      var neto = empleado.sueldo + empleado.bono - empleado.deduccion;
      return {
        empleado: empleado.nombre,
        departamento: empleado.departamento,
        sueldo: empleado.sueldo,
        asignaciones: empleado.bono,
        deducciones: empleado.deduccion,
        neto: neto,
        conceptos: [
          { concepto: 'Sueldo base', tipo: 'Asignación', monto: empleado.sueldo },
          { concepto: 'Bono de asistencia', tipo: 'Asignación', monto: empleado.bono },
          { concepto: 'Deducción legal', tipo: 'Deducción', monto: empleado.deduccion }
        ]
      };
    });
  }

  function actualizarRecibos(nomina, estado) {
    var recibos = leer(RECEIPTS_KEY);
    recibos.forEach(function (recibo) {
      if (recibo.nominaId === nomina.id) recibo.estado = estado;
    });
    guardar(RECEIPTS_KEY, recibos);
  }

  function generarRecibos(nomina) {
    var recibos = leer(RECEIPTS_KEY).filter(function (recibo) { return recibo.nominaId !== nomina.id; });
    nomina.detalle.forEach(function (linea, indice) {
      recibos.push({
        id: nomina.id + '-' + (indice + 1),
        numero: 'R-' + nomina.id.replace('nomina-', '') + '-' + (indice + 1),
        nominaId: nomina.id,
        empleado: linea.empleado,
        periodo: nomina.periodo,
        tipo: nomina.tipo,
        asignaciones: linea.sueldo + linea.asignaciones,
        deducciones: linea.deducciones,
        neto: linea.neto,
        estado: 'Pendiente de aprobación',
        conceptos: linea.conceptos
      });
    });
    guardar(RECEIPTS_KEY, recibos);
    nomina.recibosGenerados = true;
  }

  function registrar(accion, nomina) {
    if (window.Seguridad) window.Seguridad.log(accion, nomina.tipo + ' · ' + nomina.periodo + ' · ' + nomina.estado, 'Exitoso');
  }

  function ejecutar(accion) {
    var nomina = buscarNomina();
    if (accion === 'nueva') {
      if (!permiso('ejecutar')) throw new Error('No tiene permiso para crear nóminas.');
      nuevoPeriodo();
      mostrarMensaje('Seleccione el tipo y el alcance de la nueva nómina.');
    } else if (accion === 'calcular' || accion === 'guardar') {
      if (!permiso('ejecutar')) throw new Error('No tiene permiso para ejecutar nóminas.');
      if (nomina && esTerminal(nomina.estado)) throw new Error('Una nómina aprobada, pagada o anulada no se puede modificar.');
      nomina = nomina || nuevoBorrador();
      if (accion === 'calcular') {
        if (nomina.recibosGenerados) {
          guardar(RECEIPTS_KEY, leer(RECEIPTS_KEY).filter(function (recibo) { return recibo.nominaId !== nomina.id; }));
        }
        nomina.detalle = calcularLineas(nomina);
        if (!nomina.detalle.length) throw new Error('No hay empleados para los parámetros seleccionados.');
        nomina.estado = 'calculada';
        nomina.recibosGenerados = false;
      } else {
        nomina.estado = 'borrador';
      }
      guardarNomina(nomina);
      registrar(accion === 'calcular' ? 'Calcular nómina' : 'Guardar borrador', nomina);
      mostrarMensaje(accion === 'calcular' ? 'Cálculo realizado. Revise el detalle y cierre para generar recibos.' : 'Borrador guardado correctamente.');
    } else if (accion === 'cerrar') {
      if (!permiso('ejecutar')) throw new Error('No tiene permiso para cerrar esta nómina.');
      if (!nomina || nomina.estado !== 'calculada' || !nomina.detalle.length) throw new Error('Primero calcule la nómina.');
      if (!nomina.recibosGenerados) generarRecibos(nomina);
      guardarNomina(nomina);
      registrar('Cerrar nómina y generar recibos', nomina);
      mostrarMensaje('Recibos generados. La nómina queda pendiente de aprobación.');
    } else if (accion === 'aprobar') {
      if (!permiso('aprobar')) throw new Error('No tiene permiso para aprobar nóminas.');
      if (!nomina || nomina.estado !== 'calculada' || !nomina.recibosGenerados) throw new Error('Cierre la nómina y genere los recibos antes de aprobarla.');
      nomina.estado = 'aprobada';
      actualizarRecibos(nomina, 'Aprobado');
      guardarNomina(nomina);
      registrar('Aprobar nómina', nomina);
      mostrarMensaje('Nómina aprobada. El detalle ahora es de solo lectura.');
    } else if (accion === 'pagar') {
      if (!permiso('aprobar')) throw new Error('No tiene permiso para registrar el pago.');
      if (!nomina || nomina.estado !== 'aprobada') throw new Error('Solo se puede pagar una nómina aprobada.');
      nomina.estado = 'pagada';
      actualizarRecibos(nomina, 'Pagado');
      guardarNomina(nomina);
      registrar('Pagar nómina', nomina);
      mostrarMensaje('Nómina marcada como pagada.');
    } else if (accion === 'anular') {
      if (!permiso('aprobar')) throw new Error('No tiene permiso para anular nóminas.');
      if (!nomina || nomina.estado === 'pagada' || nomina.estado === 'anulada') throw new Error('Esta nómina no se puede anular.');
      if (!window.confirm('¿Está seguro de que desea anular esta nómina?')) return;
      nomina.estado = 'anulada';
      actualizarRecibos(nomina, 'Anulado');
      guardarNomina(nomina);
      registrar('Anular nómina', nomina);
      mostrarMensaje('Nómina anulada.');
    }
    renderizar();
  }

  function iniciar() {
    if (inicializado || !document.querySelector('[data-nomina-detalle]')) return;
    inicializado = true;
    try {
      cargarPeriodosGuardados();
      renderizar();
    } catch (error) { mostrarMensaje(error.message, true); }
    document.addEventListener('change', function (evento) {
      if (evento.target.matches('[data-nomina-control]')) {
        try {
          mostrarMensaje('');
          renderizar();
        } catch (error) { mostrarMensaje(error.message, true); }
      }
    });
    document.addEventListener('click', function (evento) {
      var boton = evento.target.closest('[data-nomina-accion]');
      if (!boton) return;
      try {
        ejecutar(boton.dataset.nominaAccion);
      } catch (error) {
        mostrarMensaje(error.message, true);
      }
    });
  }

  window.addEventListener('rrhh:pagina-lista', iniciar);
})();
