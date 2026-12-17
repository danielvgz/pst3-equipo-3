/*
 * RRHH Admin – interfaz de sesión y flujos de demostración
 * ---------------------------------------------------------------------------
 * Este archivo simula sesión, permisos, 2FA y bitácora para que la plantilla
 * funcione sin servidor. NADA de esto es seguridad real: todo lo que está en
 * el navegador se puede saltar. Su servidor debe volver a validar sesión,
 * permisos (por módulo y acción), el código TOTP y los códigos de recuperación.
 */
(function () {
  'use strict';

  /* ===================== Configuración ===================== */
  var CFG = {
    inactividadMin: 15,      // minutos sin actividad antes de cerrar la sesión
    avisoSeg: 60,            // aviso previo: segundos antes del cierre
    intentosMax: 5,          // intentos fallidos antes de bloquear
    bloqueoMin: 15,          // minutos de bloqueo
    demo: false,
    codigoDemo: '123456',
    secretoTotp: 'JBSWY3DPEHPK3PXP' // el mismo del QR de configurar-2fa.html (demo)
  };

  var K = {
    sesion: 'rrhh.sesion', actividad: 'rrhh.actividad', pend: 'rrhh.pendiente',
    bitacora: 'rrhh.bitacora', intentos: 'rrhh.intentos', recup: 'rrhh.recup',
    flash: 'rrhh.flash', nuevos: 'rrhh.nuevosCodigos', dosFactores: 'rrhh.2fa',
    contratos: 'rrhh.contratos', contratoHistorial: 'rrhh.contratos.historial',
    permisosHistorial: 'rrhh.permisos.historial'
  };

  /* ===================== Permisos por perfil ===================== */
  var ACC = ['ver', 'crear', 'actualizar', 'eliminar', 'ejecutar'];
  function todos() { var o = {}; ACC.forEach(function (a) { o[a] = true; }); return o; }
  function solo(l) { var o = {}; l.forEach(function (a) { o[a] = true; }); return o; }
  var MODS = ['empleados', 'organizacion', 'asistencia', 'nomina', 'vacaciones', 'reclutamiento', 'capacitacion', 'reportes', 'configuracion', 'auditoria'];
  function perfil(def) { var o = {}; MODS.forEach(function (m) { o[m] = def[m] || {}; }); return o; }

  function conAprobacion(permisos) {
    permisos.aprobar = true;
    return permisos;
  }
  var PERFILES = {
    RRHH: perfil({ empleados: todos(), organizacion: todos(), asistencia: todos(), nomina: solo(['ver', 'ejecutar']), vacaciones: todos(), reclutamiento: todos(), capacitacion: todos(), reportes: solo(['ver', 'ejecutar']), configuracion: solo(['ver']) }),
    DIRECCION: perfil({ empleados: solo(['ver']), organizacion: solo(['ver']), asistencia: solo(['ver']), nomina: conAprobacion(solo(['ver', 'ejecutar'])), vacaciones: solo(['ver']), reclutamiento: solo(['ver']), capacitacion: solo(['ver']), reportes: solo(['ver', 'ejecutar']) }),
    SUPERVISOR: perfil({ empleados: solo(['ver']), asistencia: solo(['ver']), vacaciones: solo(['ver', 'actualizar']), reportes: solo(['ver']) }),
    CONSULTA: perfil({ empleados: solo(['ver']), organizacion: solo(['ver']), asistencia: solo(['ver']), vacaciones: solo(['ver']), reclutamiento: solo(['ver']), capacitacion: solo(['ver']), reportes: solo(['ver']) }),
    EMPLEADOS: perfil({ empleados: solo(['ver', 'actualizar']), organizacion: {}, asistencia: {}, nomina: {}, vacaciones: solo(['ver', 'crear']), reclutamiento: {}, capacitacion: {}, reportes: solo(['ver']), configuracion: {}, auditoria: {} }),
    ADMIN: perfil({ empleados: todos(), organizacion: todos(), asistencia: todos(), nomina: conAprobacion(todos()), vacaciones: todos(), reclutamiento: todos(), capacitacion: todos(), reportes: todos(), configuracion: todos(), auditoria: todos() })
  };

  /* Usuarios de demostración */
  var USUARIOS = {
    'admin@empresa.com': { clave: 'Admin2026!', nombre: 'Administrador del Sistema', perfil: 'ADMIN', primerAcceso: false },
    'rrhh@empresa.com': { clave: 'Rrhh2026!', nombre: 'Ana Gómez', perfil: 'RRHH', primerAcceso: false },
    'supervisor@empresa.com': { clave: 'Super2026!', nombre: 'Pedro Silva', perfil: 'SUPERVISOR', primerAcceso: false },
    'consulta@empresa.com': { clave: 'Consulta2026!', nombre: 'Usuario Consulta', perfil: 'CONSULTA', primerAcceso: false },
    'nuevo@empresa.com': { clave: 'Temporal1!', nombre: 'Empleado Nuevo', perfil: 'RRHH', primerAcceso: true }
  };
  var RECUP_DEMO = ['ABCD-1234', 'EFGH-5678', 'JKLM-9012', 'NPQR-3456', 'STUV-7890'];

  /* ===================== Utilidades ===================== */
  var body = document.body;
  var $ = function (s, r) { return (r || document).querySelector(s); };
  var $$ = function (s, r) { return Array.prototype.slice.call((r || document).querySelectorAll(s)); };
  function modoDemo() { return !!(window.RRHH_CONFIG && window.RRHH_CONFIG.demoMode === true); }
  function leer(k, sess) { try { return JSON.parse((sess ? sessionStorage : localStorage).getItem(k)); } catch (e) { return null; } }
  function guardar(k, v, sess) { try { (sess ? sessionStorage : localStorage).setItem(k, JSON.stringify(v)); } catch (e) { /* almacenamiento no disponible */ } }
  function borrar(k, sess) { try { (sess ? sessionStorage : localStorage).removeItem(k); } catch (e) { /* nada */ } }
  function ahora() { return Date.now(); }
  function paginaActual() { return location.pathname.split('/').pop() || 'index.html'; }
  function iniciales(n) { return (n || '?').split(/\s+/).slice(0, 2).map(function (p) { return p.charAt(0).toUpperCase(); }).join(''); }
  function params() { return new URLSearchParams(location.search); }

  function sesion() { return leer(K.sesion); }
  function pendiente() { return leer(K.pend, true); }

  function dosFactoresActivo(email) {
    var estados = leer(K.dosFactores) || {};
    if (!email) return true;
    return Object.prototype.hasOwnProperty.call(estados, email) ? estados[email] !== false : true;
  }
  function guardarDosFactores(email, activo) {
    var estados = leer(K.dosFactores) || {};
    estados[email] = activo;
    guardar(K.dosFactores, estados);
  }

  function tienePermiso(modulo, accion) {
    var s = sesion();
    if (!s) return false;
    if (!modulo) return true;
    var p = PERFILES[s.perfil];
    return !!(p && p[modulo] && p[modulo][accion]);
  }

  /* ===================== Bitácora local (demo) ===================== */
  function log(accion, detalle, resultado) {
    var s = sesion() || pendiente() || {};
    var lista = leer(K.bitacora) || [];
    lista.unshift({
      f: new Date().toLocaleString('es-VE'), u: s.email || 'anónimo', ip: '192.168.1.25',
      m: body.getAttribute('data-modulo') || 'sesión', a: accion, d: detalle || '', r: resultado || 'Exitoso'
    });
    guardar(K.bitacora, lista.slice(0, 200));
  }

  function leerContratos() {
    var contratos = leer(K.contratos);
    if (contratos) return contratos;
    contratos = [
      { n: 'C-001', empleado: 'María Pérez', tipo: 'Indeterminado', inicio: '2024-03-10', vence: '', estado: 'Vigente' },
      { n: 'C-002', empleado: 'José Rodríguez', tipo: 'Determinado', inicio: '2026-06-01', vence: '2026-12-31', estado: 'Por vencer' },
      { n: 'C-003', empleado: 'Ana Gómez', tipo: 'Indeterminado', inicio: '2025-01-15', vence: '', estado: 'Vigente' },
      { n: 'C-004', empleado: 'Luis Torres', tipo: 'Por obra', inicio: '2026-09-01', vence: '2027-02-28', estado: 'Vigente' },
      { n: 'C-005', empleado: 'Carla Mendoza', tipo: 'Determinado', inicio: '2026-01-01', vence: '2026-11-30', estado: 'Vencido' }
    ];
    guardar(K.contratos, contratos);
    return contratos;
  }
  function guardarContratos(contratos) { guardar(K.contratos, contratos); }
  function leerHistorialContratos() { return leer(K.contratoHistorial) || []; }
  function agregarHistorialContrato(evento) {
    var historial = leerHistorialContratos();
    historial.unshift(evento);
    guardar(K.contratoHistorial, historial.slice(0, 500));
  }
  function fechaContrato(valor) {
    if (!valor) return '—';
    var p = String(valor).split('-');
    return p.length === 3 ? p[2] + '/' + p[1] + '/' + p[0] : valor;
  }

  function leerHistorialPermisos() {
    var historial = leer(K.permisosHistorial);
    if (historial) return historial;
    historial = [
      { fecha: '07/12/2026 10:18:33', perfil: 'CONSULTA', modulo: 'Empleados', accion: 'Actualizar', movimiento: 'Revocado', detalle: 'Permiso actualizar revocado', usuario: 'admin@empresa.com' },
      { fecha: '06/12/2026 15:42:10', perfil: 'RRHH', modulo: 'Nómina', accion: 'Ejecutar', movimiento: 'Otorgado', detalle: 'Permiso ejecutar otorgado', usuario: 'admin@empresa.com' },
      { fecha: '05/12/2026 11:25:48', perfil: 'SUPERVISOR', modulo: 'Vacaciones y permisos', accion: 'Actualizar', movimiento: 'Otorgado', detalle: 'Permiso actualizar otorgado', usuario: 'admin@empresa.com' }
    ];
    guardar(K.permisosHistorial, historial);
    return historial;
  }
  function registrarCambioPermiso(perfil, modulo, accion, otorgado, detalle) {
    var historial = leerHistorialPermisos();
    historial.unshift({
      fecha: new Date().toLocaleString('es-VE'),
      perfil: perfil,
      modulo: modulo,
      accion: accion,
      movimiento: otorgado ? 'Otorgado' : 'Revocado',
      detalle: detalle || '',
      usuario: (sesion() || {}).email || 'Sistema'
    });
    guardar(K.permisosHistorial, historial.slice(0, 500));
  }

  /* ===================== Sesión ===================== */
  function crearSesion(u) {
    guardar(K.sesion, { email: u.email, nombre: u.nombre, perfil: u.perfil, inicio: ahora() });
    localStorage.setItem(K.actividad, String(ahora()));
    borrar(K.pend, true);
    log('Inicio de sesión', 'Perfil ' + u.perfil, 'Exitoso');
  }
  function cerrarSesion(motivo) {
    var s = sesion();
    if (s) log(motivo === 'inactividad' ? 'Cierre por inactividad' : 'Cierre de sesión', '', 'Exitoso');
    function finalizar() {
      borrar(K.sesion); borrar(K.actividad); borrar(K.pend, true);
      location.replace('login.html?motivo=' + (motivo || 'salir'));
    }
    if (!modoDemo() && window.RrhhApi) {
      window.RrhhApi.post('/auth/logout', {}).then(finalizar).catch(function () {
        toast('No se pudo confirmar el cierre de sesión con el servidor. Intente nuevamente.', 'error');
      });
      return;
    }
    finalizar();
  }
  function toast(msg, tipo) {
    var t = document.createElement('div');
    t.className = 'toast ' + (tipo || 'ok');
    t.setAttribute('role', 'status');
    t.textContent = msg;
    document.body.appendChild(t);
    setTimeout(function () { t.classList.add('fuera'); }, 3000);
    setTimeout(function () { t.remove(); }, 3500);
  }
  function irA(url, ms) { setTimeout(function () { location.href = url; }, ms || 0); }

  /* ===================== TOTP (Google Authenticator) ===================== */
  function base32(s) {
    var a = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567', bits = '', out = [];
    s.replace(/=+$/, '').toUpperCase().split('').forEach(function (c) {
      var v = a.indexOf(c);
      if (v >= 0) bits += ('00000' + v.toString(2)).slice(-5);
    });
    for (var i = 0; i + 8 <= bits.length; i += 8) out.push(parseInt(bits.substr(i, 8), 2));
    return new Uint8Array(out);
  }
  function totp(secreto, contador) {
    return crypto.subtle.importKey('raw', base32(secreto), { name: 'HMAC', hash: 'SHA-1' }, false, ['sign']).then(function (key) {
      var buf = new ArrayBuffer(8), dv = new DataView(buf);
      dv.setUint32(0, Math.floor(contador / 4294967296));
      dv.setUint32(4, contador >>> 0);
      return crypto.subtle.sign('HMAC', key, buf);
    }).then(function (sig) {
      var h = new Uint8Array(sig), o = h[19] & 15;
      var n = ((h[o] & 0x7f) << 24) | (h[o + 1] << 16) | (h[o + 2] << 8) | h[o + 3];
      return ('000000' + (n % 1000000)).slice(-6);
    });
  }
  function validarTotp(codigo) {
    if (modoDemo() && codigo === CFG.codigoDemo) return Promise.resolve(true);
    if (!(window.crypto && crypto.subtle)) return Promise.resolve(false);
    var c = Math.floor(Date.now() / 30000);
    return Promise.all([c - 1, c, c + 1].map(function (x) { return totp(CFG.secretoTotp, x); })).then(function (l) { return l.indexOf(codigo) >= 0; });
  }

  /* ===================== Validación de formularios ===================== */
  function claveValida(v) { return v.length >= 8 && /[A-Z]/.test(v) && /[a-z]/.test(v) && /[0-9]/.test(v) && /[^A-Za-z0-9]/.test(v); }

  function mensaje(el) {
    var v = el.validity;
    if (el.validationMessage && el.validity.customError) return el.validationMessage;
    if (v.valueMissing) return el.type === 'checkbox' ? 'Debe aceptar esta opción' : el.type === 'file' ? 'Seleccione un archivo' : 'Este campo es obligatorio';
    if (v.typeMismatch) return el.type === 'email' ? 'Ingrese un correo válido (ej. nombre@empresa.com)' : 'Formato no válido';
    if (v.patternMismatch) return el.getAttribute('data-msg') || 'Formato no válido';
    if (v.tooShort) return 'Use al menos ' + el.minLength + ' caracteres';
    if (v.tooLong) return 'Máximo ' + el.maxLength + ' caracteres';
    if (v.rangeUnderflow) return 'El valor mínimo es ' + el.min;
    if (v.rangeOverflow) return 'El valor máximo es ' + el.max;
    if (v.badInput) return 'Valor no válido';
    return el.validationMessage || 'Valor no válido';
  }
  function cajaMensaje(el) {
    var cont = el.closest('div') || el.parentElement;
    var m = cont.querySelector('.msg-error');
    if (!m) { m = document.createElement('span'); m.className = 'msg-error'; m.setAttribute('aria-live', 'polite'); el.insertAdjacentElement('afterend', m); }
    return m;
  }
  function validarCampo(el) {
    el.setCustomValidity('');
    var form = el.form;
    var regla = el.getAttribute('data-regla');
    if (regla === 'clave' && el.value && !claveValida(el.value)) el.setCustomValidity('Mínimo 8 caracteres, con mayúscula, minúscula, número y símbolo');
    var igual = el.getAttribute('data-igual');
    if (igual && form && form.elements[igual] && el.value !== form.elements[igual].value) el.setCustomValidity('Las contraseñas no coinciden');
    var distinto = el.getAttribute('data-distinto');
    if (distinto && form && form.elements[distinto] && el.value && el.value === form.elements[distinto].value) el.setCustomValidity('La contraseña nueva debe ser distinta de la actual');
    if (el.getAttribute('data-distinto-temporal') && el.value === 'Temporal1!') el.setCustomValidity('No puede reutilizar la contraseña temporal');
    var ok = el.checkValidity();
    el.classList.toggle('invalido', !ok);
    el.setAttribute('aria-invalid', ok ? 'false' : 'true');
    cajaMensaje(el).textContent = ok ? '' : mensaje(el);
    return ok;
  }
  function actualizarReglas(el) {
    $$('ul.reglas[data-para="' + el.name + '"] li').forEach(function (li) {
      var v = el.value, r = li.getAttribute('data-regla'), ok = false;
      if (r === 'len') ok = v.length >= 8;
      if (r === 'may') ok = /[A-Z]/.test(v);
      if (r === 'min') ok = /[a-z]/.test(v);
      if (r === 'num') ok = /[0-9]/.test(v);
      if (r === 'sim') ok = /[^A-Za-z0-9]/.test(v);
      li.classList.toggle('cumple', ok);
    });
  }
  function alerta(form, texto, tipo) {
    var a = form.querySelector('.alerta-form');
    if (!a) { a = document.createElement('div'); a.className = 'alerta alerta-form'; a.setAttribute('role', 'alert'); form.insertBefore(a, form.firstChild); }
    a.className = 'alerta alerta-form ' + (tipo || 'error');
    a.textContent = texto;
    a.hidden = !texto;
  }

  /* ===================== Flujos de autenticación ===================== */
  function bloqueado() {
    var i = leer(K.intentos) || { n: 0, hasta: 0 };
    return i.hasta > ahora() ? Math.ceil((i.hasta - ahora()) / 60000) : 0;
  }
  function falla() {
    var i = leer(K.intentos) || { n: 0, hasta: 0 };
    i.n += 1;
    if (i.n >= CFG.intentosMax) { i.hasta = ahora() + CFG.bloqueoMin * 60000; i.n = 0; }
    guardar(K.intentos, i);
    return i;
  }
  function limpiarIntentos() { borrar(K.intentos); }

  function nuevosCodigos() {
    var abc = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789', l = [];
    while (l.length < 10) {
      var c = '';
      for (var i = 0; i < 8; i++) {
        c += abc.charAt(Math.floor((window.crypto ? crypto.getRandomValues(new Uint32Array(1))[0] / 4294967296 : Math.random()) * abc.length));
        if (i === 3) c += '-';
      }
      l.push(c);
    }
    return l;
  }

  function enviarLoginServidor(form, valores) {
    var boton = $('button[type="submit"]', form);
    var codigo = $('#codigo-login', form);
    var mfa = form.getAttribute('data-paso-auth') === 'mfa';
    var operacion = mfa
      ? window.RrhhApi.post('/auth/verify-mfa', { code: valores.codigo })
      : window.RrhhApi.post('/auth/login', { email: valores.correo, password: valores.clave });

    form.setAttribute('aria-busy', 'true');
    if (boton) { boton.disabled = true; boton.textContent = 'Verificando…'; }

    operacion.then(function (resultado) {
      if (resultado && resultado.mfa_required) {
        form.setAttribute('data-paso-auth', 'mfa');
        $('#credenciales-login', form).hidden = true;
        $('#campo-codigo', form).hidden = false;
        codigo.required = true;
        form.setAttribute('data-texto-submit', 'Verificar código');
        if (boton) boton.textContent = 'Verificar código';
        alerta(form, 'Ingrese el código de seis dígitos de su autenticador.');
        codigo.focus();
        return;
      }

      var usuario = resultado && resultado.user;
      if (!usuario || !usuario.email || !usuario.role) {
        throw new Error('El servidor devolvió una respuesta de autenticación incompleta.');
      }

      crearSesion({ email: usuario.email, nombre: usuario.name, perfil: usuario.role });
      if (usuario.must_change_password) {
        guardar(K.pend, {
          email: usuario.email,
          nombre: usuario.name,
          perfil: usuario.role,
          primerAcceso: true
        }, true);
        irA('cambiar-clave-inicial.html');
        return;
      }
      location.href = 'tablero.html';
    }).catch(function (error) {
      var errores = error && error.errors || {};
      var clave = Object.keys(errores)[0];
      var detalle = clave && errores[clave];
      alerta(form, Array.isArray(detalle) ? detalle[0] : (error.message || 'No se pudo iniciar sesión.'), 'error');
    }).finally(function () {
      form.removeAttribute('aria-busy');
      if (boton) {
        boton.disabled = false;
        boton.textContent = form.getAttribute('data-texto-submit') || 'Ingresar';
      }
    });
  }

  var FLUJOS = {
    'guardar-permisos': function (form, v) {
      var perfil = v.nombre || v.perfil || 'Perfil';
      var snapshot = form.getAttribute('data-snapshot');
      var anterior = snapshot ? JSON.parse(snapshot) : {};
      var cambios = 0;
      $$('.permisos tbody tr', form).forEach(function (fila) {
        var modulo = $('td', fila).textContent.trim();
        $$('input[type="checkbox"]', fila).forEach(function (check, i) {
          var acciones = ['Seleccionar', 'Ver', 'Crear', 'Actualizar', 'Eliminar', 'Ejecutar'];
          var accion = acciones[i];
          if (!accion) return;
          var clave = modulo + '|' + accion;
          if (Boolean(anterior[clave]) !== check.checked) {
            registrarCambioPermiso(perfil, modulo, accion, check.checked, 'Permiso ' + accion.toLowerCase() + ' ' + (check.checked ? 'otorgado' : 'revocado'));
            cambios++;
          }
        });
      });
      log('Actualizar permisos', perfil + (cambios ? ' · ' + cambios + ' cambio(s)' : ' · Sin cambios'), 'Exitoso');
      toast(cambios ? 'Permisos actualizados correctamente' : 'No hubo cambios en los permisos');
      irA('perfiles.html', 900);
    },
    'crear-contrato': function (form, v) {
      var contratos = leerContratos();
      if (contratos.some(function (c) { return c.n.toLowerCase() === v.n.toLowerCase(); })) {
        alerta(form, 'Ya existe un contrato con ese número.');
        return;
      }
      var contrato = { n: v.n.trim(), empleado: v.empleado.trim(), tipo: v.tipo, inicio: v.inicio, vence: v.vence || '', estado: v.estado || 'Vigente' };
      contratos.push(contrato);
      guardarContratos(contratos);
      agregarHistorialContrato({ contrato: contrato.n, empleado: contrato.empleado, accion: 'Creado', fecha: contrato.inicio, detalle: contrato.tipo, usuario: (sesion() || {}).email || 'Sistema' });
      log('Crear contrato', contrato.n + ' · ' + contrato.empleado, 'Exitoso');
      toast('Contrato creado correctamente');
      irA('contratos.html', 900);
    },
    'editar-contrato': function (form, v) {
      var contratos = leerContratos();
      var contrato = contratos.find(function (c) { return c.n === v.n_original || c.n === v.n; });
      if (!contrato) { alerta(form, 'No se encontró el contrato.'); return; }
      contrato.n = v.n.trim(); contrato.empleado = v.empleado.trim(); contrato.tipo = v.tipo; contrato.inicio = v.inicio; contrato.vence = v.vence || ''; contrato.estado = v.estado;
      guardarContratos(contratos);
      agregarHistorialContrato({ contrato: contrato.n, empleado: contrato.empleado, accion: 'Actualizado', fecha: new Date().toISOString().slice(0, 10), detalle: 'Datos del contrato modificados', usuario: (sesion() || {}).email || 'Sistema' });
      log('Actualizar contrato', contrato.n + ' · ' + contrato.empleado, 'Exitoso');
      toast('Contrato actualizado correctamente');
      irA('contratos.html', 900);
    },
    login: function (form, v) {
      if (!modoDemo()) { enviarLoginServidor(form, v); return; }
      var min = bloqueado();
      if (min) { alerta(form, 'Cuenta bloqueada temporalmente por intentos fallidos. Intente de nuevo en ' + min + ' min.'); log('Intento bloqueado', v.correo, 'Denegado'); return; }
      var u = USUARIOS[v.correo.toLowerCase()];
      if (!u || u.clave !== v.clave) {
        var i = falla();
        log('Intento de inicio de sesión', v.correo, 'Fallido');
        alerta(form, i.hasta > ahora() ? 'Demasiados intentos. Cuenta bloqueada por ' + CFG.bloqueoMin + ' minutos.' : 'Correo o contraseña incorrectos.');
        return;
      }
      limpiarIntentos();
      guardar(K.pend, { email: v.correo.toLowerCase(), nombre: u.nombre, perfil: u.perfil, primerAcceso: u.primerAcceso }, true);
      if (u.primerAcceso) irA('cambiar-clave-inicial.html');
      else if (dosFactoresActivo(v.correo.toLowerCase())) irA('verificar-codigo.html');
      else { crearSesion(pendiente()); irA('tablero.html'); }
    },
    codigo: function (form, v) {
      validarTotp(v.codigo).then(function (ok) {
        if (!ok) {
          var i = falla(); log('Código 2FA inválido', '', 'Fallido');
          if (i.hasta > ahora()) { borrar(K.pend, true); location.replace('login.html?motivo=bloqueo'); return; }
          alerta(form, 'El código no es válido o ya venció. Revise la hora de su teléfono e intente de nuevo.'); return;
        }
        limpiarIntentos();
        crearSesion(pendiente());
        irA('tablero.html');
      });
    },
    recuperacion: function (form, v) {
      var codigo = v.recuperacion.toUpperCase().trim();
      var lista = leer(K.recup) || RECUP_DEMO.slice();
      var idx = lista.indexOf(codigo);
      if (idx < 0) { falla(); log('Código de recuperación inválido', '', 'Fallido'); alerta(form, 'Código de recuperación no válido o ya utilizado.'); return; }
      lista.splice(idx, 1); guardar(K.recup, lista);
      limpiarIntentos();
      crearSesion(pendiente());
      log('Acceso con código de recuperación', 'Quedan ' + lista.length, 'Exitoso');
      guardar(K.flash, { m: 'Acceso con código de recuperación. Le quedan ' + lista.length + ' códigos; configure su autenticador cuando pueda.', t: 'aviso' }, true);
      irA('tablero.html');
    },
    'clave-inicial': function (form, v) {
      if (!modoDemo()) {
        window.RrhhApi.post('/auth/change-password', {
          password: v.nueva,
          password_confirmation: v.confirmar
        }).then(function () {
          borrar(K.pend, true);
          toast('Contraseña actualizada correctamente');
          irA('tablero.html');
        }).catch(function (error) {
          var errores = error && error.errors || {};
          var clave = Object.keys(errores)[0];
          var detalle = clave && errores[clave];
          alerta(form, Array.isArray(detalle) ? detalle[0] : (error.message || 'No se pudo actualizar la contraseña.'), 'error');
        });
        return;
      }
      var p = pendiente(); p.claveCambiada = true; guardar(K.pend, p, true);
      log('Cambio obligatorio de contraseña inicial', '', 'Exitoso');
      irA('configurar-2fa.html');
    },
    'confirmar-2fa': function (form, v) {
      validarTotp(v.codigo).then(function (ok) {
        if (!ok) { alerta(form, 'El código no coincide. Verifique que escaneó el QR y que la hora del teléfono sea automática.'); return; }
        var cod = nuevosCodigos();
        guardar(K.recup, cod); guardar(K.nuevos, cod, true);
        var usuario = pendiente() || sesion();
        if (usuario) guardarDosFactores(usuario.email, true);
        log('Alta de Google Authenticator', '', 'Exitoso');
        irA('codigos-recuperacion.html');
      });
    },
    'finalizar-2fa': function () {
      crearSesion(pendiente());
      guardar(K.flash, { m: 'Cuenta configurada. Bienvenido.', t: 'ok' }, true);
      irA('tablero.html');
    },
    recuperar: function () {
      log('Solicitud de recuperación de contraseña', '', 'Exitoso');
      toast('Si el correo existe, recibirá un enlace para crear una contraseña nueva.');
      irA('login.html', 1800);
    },
    'cambiar-clave': function () {
      log('Cambio de contraseña', '', 'Exitoso');
      toast('Contraseña actualizada correctamente');
      irA('perfil.html', 1200);
    }
  };

  function valores(form) {
    var o = {};
    Array.prototype.forEach.call(form.elements, function (e) { if (e.name) o[e.name] = e.value; });
    return o;
  }

  function iniciarFormularios() {
    $$('form.validar').forEach(function (form) {
      form.noValidate = true;
      form.addEventListener('input', function (e) {
        if (e.target.name && e.target.getAttribute('data-regla') === 'clave') actualizarReglas(e.target);
        if (e.target.classList && (e.target.classList.contains('tocado') || e.target.classList.contains('invalido'))) validarCampo(e.target);
        // revalida la confirmación al cambiar la contraseña
        var conf = form.querySelector('[data-igual="' + e.target.name + '"]');
        if (conf && conf.classList.contains('tocado')) validarCampo(conf);
      });
      form.addEventListener('focusout', function (e) {
        if (e.target.matches && e.target.matches('input,select,textarea')) { e.target.classList.add('tocado'); validarCampo(e.target); }
      });
      form.addEventListener('submit', function (e) {
        e.preventDefault();
        var primero = null, ok = true;
        Array.prototype.forEach.call(form.elements, function (el) {
          if (!el.willValidate || el.type === 'submit' || el.type === 'button') return;
          el.classList.add('tocado');
          if (!validarCampo(el)) { ok = false; if (!primero) primero = el; }
        });
        if (!ok) { primero.focus(); alerta(form, ''); return; }
        alerta(form, '');
        var flujo = form.getAttribute('data-flujo');
        if (flujo && FLUJOS[flujo]) { FLUJOS[flujo](form, valores(form)); return; }
        // Formulario genérico: aquí iría la llamada a su API
        toast('Guardado correctamente');
        log('Guardar registro', paginaActual(), 'Exitoso');
        if (form.closest('.modal')) { location.hash = ''; form.reset(); } else if (form.getAttribute('data-volver')) irA(form.getAttribute('data-volver'), 900);
      });
    });
    // Botones de eliminar dentro de los modales de confirmación
    $$('[data-accion="eliminar"]').forEach(function (b) {
      b.addEventListener('click', function () { log('Eliminar registro', paginaActual(), 'Exitoso'); toast('Registro eliminado'); location.hash = ''; });
    });
  }

  /* ===================== Protección de rutas y botones ===================== */
  function aplicarPermisos() {
    var mod = body.getAttribute('data-modulo');
    $$('[data-permiso]').forEach(function (el) {
      if (!tienePermiso(mod, el.getAttribute('data-permiso'))) {
        el.hidden = true; el.setAttribute('aria-hidden', 'true'); el.setAttribute('tabindex', '-1'); el.classList.add('sin-permiso');
      }
    });
    $$('[data-permiso-modulo]').forEach(function (el) {
      if (!tienePermiso(el.getAttribute('data-permiso-modulo'), 'ver')) el.hidden = true;
    });
    $$('.menu a[data-modulo]').forEach(function (a) { if (!tienePermiso(a.getAttribute('data-modulo'), 'ver')) a.hidden = true; });
    $$('.menu details[data-grupo]').forEach(function (d) { if (!$$('a', d).some(function (a) { return !a.hidden; })) d.hidden = true; });
  }
  function pintarUsuario() {
    var s = sesion(); if (!s) return;
    $$('[data-usuario-nombre]').forEach(function (e) { e.textContent = s.nombre; });
    $$('[data-usuario-rol]').forEach(function (e) { e.textContent = s.perfil; });
    $$('[data-usuario-correo]').forEach(function (e) { e.textContent = s.perfil + ' · ' + s.email; });
    $$('[data-usuario-iniciales]').forEach(function (e) { e.textContent = iniciales(s.nombre); });
  }

  function iniciarGestionPermisos() {
    if (paginaActual() !== 'perfil-editar.html') return;
    var form = $('form.validar');
    if (!form) return;
    var snapshot = {};
    $$('.permisos tbody tr', form).forEach(function (fila) {
      var modulo = $('td', fila).textContent.trim();
      $$('input[type="checkbox"]', fila).forEach(function (check, i) {
        var acciones = ['Seleccionar', 'Ver', 'Crear', 'Actualizar', 'Eliminar', 'Ejecutar'];
        var accion = acciones[i];
        if (accion) snapshot[modulo + '|' + accion] = check.checked;
      });
    });
    form.setAttribute('data-snapshot', JSON.stringify(snapshot));
  }

  function iniciarGestionDosFactores() {
    var caja = $('#seguridad-2fa');
    if (!caja) return;
    var s = sesion();
    if (!s) return;
    var activo = dosFactoresActivo(s.email);
    var estado = $('[data-2fa-estado]', caja);
    var activar = $('[data-2fa-accion="activar"]', caja);
    var desactivar = $('[data-2fa-accion="desactivar"]', caja);
    var reiniciar = $('[data-2fa-accion="reiniciar"]', caja);

    function pintar() {
      activo = dosFactoresActivo(s.email);
      estado.textContent = activo ? 'Activo' : 'Desactivado';
      estado.className = 'chip ' + (activo ? 'ok' : 'pend');
      activar.hidden = activo;
      desactivar.hidden = !activo;
      reiniciar.hidden = !activo;
    }

    activar.addEventListener('click', function () {
      guardar(K.pend, { email: s.email, nombre: s.nombre, perfil: s.perfil, primerAcceso: false, claveCambiada: true }, true);
      irA('configurar-2fa.html');
    });
    desactivar.addEventListener('click', function () {
      if (!window.confirm('¿Desactivar la verificación en dos pasos?')) return;
      guardarDosFactores(s.email, false);
      log('Desactivación de Google Authenticator', '', 'Exitoso');
      toast('Verificación en dos pasos desactivada');
      pintar();
    });
    reiniciar.addEventListener('click', function () {
      if (!window.confirm('¿Reiniciar 2FA y generar una nueva configuración?')) return;
      guardar(K.pend, { email: s.email, nombre: s.nombre, perfil: s.perfil, primerAcceso: false, claveCambiada: true }, true);
      log('Reinicio de Google Authenticator', '', 'Exitoso');
      irA('configurar-2fa.html');
    });
    pintar();
  }

  function iniciarContratos() {
    if (paginaActual() !== 'contratos.html') return;
    var tabla = $('.tarjeta table.resp');
    if (!tabla) return;
    var cuerpo = $('tbody', tabla);
    var contratos = leerContratos();

    contratos.forEach(function (contrato) {
      var fila = $('[data-contrato-n="' + contrato.n + '"]');
      if (!fila) {
        fila = document.createElement('tr');
        fila.setAttribute('data-contrato-n', contrato.n);
        fila.setAttribute('data-contrato-empleado', contrato.empleado);
        fila.innerHTML =
          '<td data-label="N.º"></td><td data-label="Empleado"></td><td data-label="Tipo"></td>' +
          '<td data-label="Inicio"></td><td data-label="Vence"></td><td data-label="Estado"></td><td class="acc" data-label="Acciones"></td>';
        var vacio = $('.sin-resultados', cuerpo);
        cuerpo.insertBefore(fila, vacio);
      }
      var celdas = $$('td', fila);
      celdas[0].textContent = contrato.n;
      celdas[1].textContent = contrato.empleado;
      celdas[2].textContent = contrato.tipo;
      celdas[3].textContent = fechaContrato(contrato.inicio);
      celdas[4].textContent = contrato.vence ? fechaContrato(contrato.vence) : '—';
      var tipoChip = contrato.estado === 'Vigente' ? 'ok' : contrato.estado === 'Finalizado' || contrato.estado === 'Vencido' ? 'no' : 'pend';
      celdas[5].innerHTML = '<span class="chip ' + tipoChip + '">' + contrato.estado + '</span>';
      var acc = celdas[6];
      var nombre = encodeURIComponent(contrato.empleado);
      acc.innerHTML =
        '<a href="#" title="Ver" aria-label="Ver" data-ver-contrato="' + contrato.n + '" data-permiso="ver">👁</a>' +
        '<a href="contratos-historial.html?empleado=' + nombre + '" title="Historial" aria-label="Historial" data-permiso="ver">▤</a>';
      if (contrato.estado !== 'Finalizado') {
        acc.innerHTML += '<a href="#" title="Finalizar" aria-label="Finalizar" data-finalizar-contrato="' + contrato.n + '" data-permiso="actualizar">■</a>';
      }
    });

    $$('[data-finalizar-contrato]').forEach(function (b) {
      b.addEventListener('click', function (e) {
        e.preventDefault();
        var numero = b.getAttribute('data-finalizar-contrato');
        var contrato = leerContratos().find(function (c) { return c.n === numero; });
        if (!contrato || contrato.estado === 'Finalizado') return;
        if (!window.confirm('¿Finalizar el contrato ' + numero + ' de ' + contrato.empleado + '?')) return;
        var fecha = window.prompt('Fecha de finalización', new Date().toISOString().slice(0, 10));
        if (!fecha) return;
        var motivo = window.prompt('Motivo de la finalización', 'Vencimiento o renuncia');
        contrato.estado = 'Finalizado';
        contrato.vence = fecha;
        guardarContratos(leerContratos());
        agregarHistorialContrato({ contrato: contrato.n, empleado: contrato.empleado, accion: 'Finalizado', fecha: fecha, detalle: motivo || 'Sin motivo indicado', usuario: (sesion() || {}).email || 'Sistema' });
        log('Finalizar contrato', contrato.n + ' · ' + contrato.empleado + ' · ' + (motivo || 'Sin motivo'), 'Exitoso');
        toast('Contrato finalizado');
        location.reload();
      });
    });
  }

  function iniciarDetalleContrato() {
    if (paginaActual() !== 'contratos-ver.html') return;
    var boton = $('[data-finalizar-contrato]');
    var estado = $('[data-estado-contrato]');
    var contratos = leerContratos();
    var numero = boton ? boton.getAttribute('data-finalizar-contrato') : '';
    var contrato = contratos.find(function (c) { return c.n === numero; });
    if (contrato) {
      if (estado) {
        estado.textContent = contrato.estado;
        estado.className = 'chip ' + (contrato.estado === 'Vigente' ? 'ok' : contrato.estado === 'Finalizado' || contrato.estado === 'Vencido' ? 'no' : 'pend');
      }
      if (contrato.estado === 'Finalizado' && boton) boton.hidden = true;
    }
    if (!boton) return;
    boton.addEventListener('click', function () {
      var actual = leerContratos().find(function (c) { return c.n === numero; });
      if (!actual || actual.estado === 'Finalizado') return;
      if (!window.confirm('¿Finalizar el contrato ' + numero + ' de ' + actual.empleado + '?')) return;
      var fecha = window.prompt('Fecha de finalización', new Date().toISOString().slice(0, 10));
      if (!fecha) return;
      var motivo = window.prompt('Motivo de la finalización', 'Vencimiento o renuncia');
      actual.estado = 'Finalizado'; actual.vence = fecha;
      guardarContratos(leerContratos());
      agregarHistorialContrato({ contrato: actual.n, empleado: actual.empleado, accion: 'Finalizado', fecha: fecha, detalle: motivo || 'Sin motivo indicado', usuario: (sesion() || {}).email || 'Sistema' });
      log('Finalizar contrato', actual.n + ' · ' + actual.empleado + ' · ' + (motivo || 'Sin motivo'), 'Exitoso');
      toast('Contrato finalizado');
      location.reload();
    });
  }

  function iniciarHistorialPermisos() {
    if (paginaActual() !== 'permisos-historial.html') return;
    var tabla = $('#tabla-historial-permisos');
    var cuerpo = tabla ? $('tbody', tabla) : null;
    var filtroPerfil = $('#filtro-perfil-permisos');
    var filtroMovimiento = $('#filtro-movimiento-permisos');
    if (!cuerpo || !filtroPerfil || !filtroMovimiento) return;

    var historial = leerHistorialPermisos();
    var perfiles = [];
    historial.forEach(function (e) { if (perfiles.indexOf(e.perfil) < 0) perfiles.push(e.perfil); });
    ['RRHH', 'DIRECCION', 'EMPLEADOS'].forEach(function (nombre) {
      if (perfiles.indexOf(nombre) < 0) perfiles.push(nombre);
    });
    perfiles.forEach(function (nombre) {
      var opt = document.createElement('option');
      opt.value = nombre; opt.textContent = nombre;
      filtroPerfil.appendChild(opt);
    });

    function pintar() {
      var perfil = filtroPerfil.value;
      var movimiento = filtroMovimiento.value;
      var eventos = historial.filter(function (e) {
        return (!perfil || e.perfil === perfil) && (!movimiento || e.movimiento === movimiento);
      });
      cuerpo.innerHTML = '';
      if (!eventos.length) {
        cuerpo.innerHTML = '<tr><td colspan="7">No hay movimientos de permisos registrados con estos filtros.</td></tr>';
        return;
      }
      eventos.forEach(function (e) {
        var tr = document.createElement('tr');
        tr.innerHTML = '<td data-label="Fecha"></td><td data-label="Usuario"></td><td data-label="Perfil"></td><td data-label="Módulo"></td><td data-label="Permiso"></td><td data-label="Movimiento"></td><td data-label="Detalle"></td>';
        var celdas = $$('td', tr);
        celdas[0].textContent = e.fecha;
        celdas[1].textContent = e.usuario;
        celdas[2].textContent = e.perfil;
        celdas[3].textContent = e.modulo;
        celdas[4].textContent = e.accion;
        celdas[5].innerHTML = '<span class="chip ' + (e.movimiento === 'Otorgado' ? 'ok' : 'no') + '">' + e.movimiento + '</span>';
        celdas[6].textContent = e.detalle;
        cuerpo.appendChild(tr);
      });
    }
    filtroPerfil.addEventListener('change', pintar);
    filtroMovimiento.addEventListener('change', pintar);
    pintar();
  }

  function iniciarHistorialContratos() {
    if (paginaActual() !== 'contratos-historial.html') return;
    var tabla = $('#tabla-historial-contratos');
    var cuerpo = tabla ? $('tbody', tabla) : null;
    if (!cuerpo) return;
    var parametro = params().get('empleado');
    var empleadoSelect = $('#empleado-historial');
    var contratos = leerContratos();
    var empleados = [];
    contratos.forEach(function (c) { if (empleados.indexOf(c.empleado) < 0) empleados.push(c.empleado); });
    empleadoSelect.innerHTML = '<option value="">Todos los trabajadores</option>';
    empleados.forEach(function (nombre) {
      var opt = document.createElement('option');
      opt.value = nombre; opt.textContent = nombre;
      if (parametro === nombre) opt.selected = true;
      empleadoSelect.appendChild(opt);
    });

    function pintar() {
      var nombre = empleadoSelect.value;
      var historial = leerHistorialContratos();
      var base = historial.filter(function (e) { return !nombre || e.empleado === nombre; });
      var existentes = [];
      contratos.forEach(function (c) {
        if (nombre && c.empleado !== nombre) return;
        existentes.push({ contrato: c.n, empleado: c.empleado, accion: 'Registro vigente', fecha: c.inicio, detalle: c.tipo + ' · ' + c.estado, usuario: 'Sistema' });
      });
      var eventos = base.concat(existentes);
      cuerpo.innerHTML = '';
      if (!eventos.length) {
        cuerpo.innerHTML = '<tr><td colspan="6">No hay movimientos registrados para este trabajador.</td></tr>';
        return;
      }
      eventos.forEach(function (e) {
        var tr = document.createElement('tr');
        tr.innerHTML = '<td data-label="Fecha"></td><td data-label="Contrato"></td><td data-label="Trabajador"></td><td data-label="Acción"></td><td data-label="Detalle"></td><td data-label="Usuario"></td>';
        var tds = $$('td', tr);
        tds[0].textContent = fechaContrato(e.fecha);
        tds[1].textContent = e.contrato;
        tds[2].textContent = e.empleado;
        tds[3].textContent = e.accion;
        tds[4].textContent = e.detalle || '—';
        tds[5].textContent = e.usuario || 'Sistema';
        cuerpo.appendChild(tr);
      });
    }
    empleadoSelect.addEventListener('change', pintar);
    pintar();
  }

  /* ===================== Inactividad (15 min) ===================== */
  function iniciarInactividad() {
    var limite = CFG.inactividadMin * 60000, aviso = CFG.avisoSeg * 1000, modal = null, ultimaMarca = 0;
    function marcar() {
      if (modal) return;
      var t = ahora();
      if (t - ultimaMarca > 1000) { ultimaMarca = t; localStorage.setItem(K.actividad, String(t)); }
    }
    ['mousemove', 'mousedown', 'keydown', 'scroll', 'touchstart', 'click'].forEach(function (ev) { window.addEventListener(ev, marcar, { passive: true }); });

    function mostrar(seg) {
      if (!modal) {
        modal = document.createElement('div');
        modal.className = 'modal abierto';
        modal.setAttribute('role', 'alertdialog'); modal.setAttribute('aria-modal', 'true'); modal.setAttribute('aria-labelledby', 'aviso-t');
        modal.innerHTML = '<div class="modal-fondo"></div><div class="modal-caja" style="max-width:440px"><div class="modal-cab"><h2 id="aviso-t">¿Sigue ahí?</h2></div>' +
          '<div class="modal-cuerpo"><p>Por seguridad, su sesión se cerrará en <strong id="aviso-seg"></strong> segundos por inactividad (límite: ' + CFG.inactividadMin + ' minutos).</p></div>' +
          '<div class="modal-pie"><button type="button" class="btn btn-s" id="aviso-salir">Cerrar sesión</button><button type="button" class="btn btn-p" id="aviso-seguir">Continuar conectado</button></div></div>';
        document.body.appendChild(modal);
        $('#aviso-seguir', modal).addEventListener('click', function () { localStorage.setItem(K.actividad, String(ahora())); cerrar(); log('Sesión extendida', 'Aviso de inactividad', 'Exitoso'); });
        $('#aviso-salir', modal).addEventListener('click', function () { cerrarSesion('salir'); });
        $('#aviso-seguir', modal).focus();
      }
      $('#aviso-seg', modal).textContent = seg;
    }
    function cerrar() { if (modal) { modal.remove(); modal = null; } }

    setInterval(function () {
      if (!sesion()) { location.replace('login.html?motivo=salir'); return; } // cerrada en otra pestaña
      var ult = Number(localStorage.getItem(K.actividad)) || ahora();
      var inactivo = ahora() - ult;
      if (inactivo >= limite) cerrarSesion('inactividad');
      else if (inactivo >= limite - aviso) mostrar(Math.ceil((limite - inactivo) / 1000));
      else cerrar();
    }, 1000);
  }

  /* ===================== Bitácora, errores y otros ===================== */
  function pintarBitacora() {
    var cuerpo = $('#bitacora-dinamica'); if (!cuerpo) return;
    var cols = ['Fecha y hora', 'Usuario', 'IP', 'Módulo', 'Acción', 'Detalle', 'Resultado'];
    (leer(K.bitacora) || []).slice(0, 50).forEach(function (r) {
      var tr = document.createElement('tr');
      var vals = [r.f, r.u, r.ip, r.m, r.a, r.d || '—', null];
      vals.forEach(function (v, i) {
        var td = document.createElement('td'); td.setAttribute('data-label', cols[i]);
        if (i === 6) { var s = document.createElement('span'); s.className = 'chip ' + (r.r === 'Exitoso' ? 'ok' : r.r === 'Fallido' ? 'pend' : 'no'); s.textContent = r.r; td.appendChild(s); } else td.textContent = v;
        tr.appendChild(td);
      });
      cuerpo.appendChild(tr);
    });
  }
  function iniciarFiltros() {
    var ctl = $$('[data-filtro]'); if (!ctl.length) return;
    function aplicar() {
      var tabla = $(ctl[0].getAttribute('data-filtro'));
      var texto = ($('[data-filtro-texto]') || { value: '' }).value.toLowerCase();
      $$('tbody tr', tabla).forEach(function (tr) {
        var ok = !texto || tr.textContent.toLowerCase().indexOf(texto) >= 0;
        $$('select[data-col]').forEach(function (s) {
          if (!s.value) return;
          var td = tr.children[Number(s.getAttribute('data-col'))];
          if (!td || td.textContent.trim() !== s.value) ok = false;
        });
        tr.hidden = !ok;
      });
    }
    ctl.forEach(function (c) { c.addEventListener('input', aplicar); c.addEventListener('change', aplicar); });
  }
  function rellenarParametros() {
    var p = params();
    $$('[data-param]').forEach(function (e) { e.textContent = p.get(e.getAttribute('data-param')) || '—'; });
    var desde = $('[data-volver-a]');
    if (desde && /^[a-z0-9\-]+\.html$/.test(p.get('desde') || '')) desde.setAttribute('href', p.get('desde'));
  }
  function avisoMotivo() {
    var el = $('#aviso-motivo'); if (!el) return;
    var t = {
      inactividad: ['Su sesión se cerró por ' + CFG.inactividadMin + ' minutos de inactividad. Inicie sesión nuevamente.', 'aviso'],
      vencida: ['Su sesión venció. Inicie sesión nuevamente.', 'aviso'],
      salir: ['Cerró sesión correctamente.', 'ok'],
      bloqueo: ['Demasiados intentos fallidos. Intente más tarde.', 'error'],
      sesion: ['La sesión no está activa. Inicie sesión nuevamente.', 'aviso'],
      api: ['No se pudo validar la sesión con el servidor. Verifique que la API esté disponible.', 'error']
    }[params().get('motivo')];
    if (t) { el.className = 'alerta ' + t[1]; el.textContent = t[0]; el.hidden = false; }
  }
  function pintarCodigos() {
    var ul = $('#lista-codigos'); if (!ul) return;
    if (!CFG.demo) { ul.innerHTML = ''; return; }
    var l = leer(K.nuevos, true) || leer(K.recup) || RECUP_DEMO;
    ul.innerHTML = ''; l.forEach(function (c) { var li = document.createElement('li'); li.textContent = c; ul.appendChild(li); });
    var copiar = $('#copiar-codigos'), bajar = $('#bajar-codigos');
    if (copiar) copiar.addEventListener('click', function () { (navigator.clipboard ? navigator.clipboard.writeText(l.join('\n')) : Promise.reject()).then(function () { toast('Códigos copiados'); }, function () { toast('No se pudo copiar', 'error'); }); });
    if (bajar) bajar.addEventListener('click', function () {
      var a = document.createElement('a'); a.href = URL.createObjectURL(new Blob(['Códigos de recuperación RRHH Admin\n\n' + l.join('\n') + '\n\nCada código sirve una sola vez.\n'], { type: 'text/plain' })); a.download = 'codigos-recuperacion.txt'; a.click();
    });
  }
  function flash() { var f = leer(K.flash, true); if (f) { borrar(K.flash, true); toast(f.m, f.t); } }

  function protegerAccionesDemo(publica) {
    var mensaje = 'Este módulo aún no está conectado a la API. No se guardaron cambios.';
    if (!publica) {
      var aviso = document.createElement('div');
      aviso.className = 'alerta aviso';
      aviso.setAttribute('role', 'status');
      aviso.textContent = 'Las operaciones de datos de esta plantilla siguen en demostración y no se guardan en el servidor.';
      body.insertBefore(aviso, body.firstChild);
    }

    document.addEventListener('submit', function (evento) {
      var formulario = evento.target;
      var flujo = formulario.getAttribute('data-flujo');
      if (flujo === 'login' || flujo === 'clave-inicial') return;
      evento.preventDefault();
      evento.stopImmediatePropagation();
      alerta(formulario, mensaje, 'aviso');
    }, true);

    document.addEventListener('click', function (evento) {
      var objetivo = evento.target;
      if (!objetivo.closest) return;
      if (!objetivo.closest('[data-accion="eliminar"], [data-decision], [data-descargar-reporte], [data-reporte], [data-2fa-accion], [data-permiso="crear"], [data-permiso="actualizar"], [data-permiso="eliminar"], [data-permiso="ejecutar"]')) return;
      evento.preventDefault();
      evento.stopImmediatePropagation();
      toast(mensaje, 'aviso');
    }, true);
  }

  /* ===================== Arranque ===================== */
  function arrancar() {
    var publica = body.hasAttribute('data-publica');
    var requiere = body.getAttribute('data-requiere');
    CFG.demo = modoDemo();
    $$('[data-demo-only]').forEach(function (el) { el.hidden = !CFG.demo; });

    // Botones "Cerrar sesión"
    $$('[data-salir]').forEach(function (a) { a.addEventListener('click', function (e) { e.preventDefault(); cerrarSesion('salir'); }); });
    // Entrar sin datos (modo demostración)
    if (CFG.demo) {
      $$('[data-demo-entrar]').forEach(function (a) {
        a.addEventListener('click', function (e) { e.preventDefault(); crearSesion({ email: 'admin@empresa.com', nombre: 'Administrador del Sistema', perfil: 'ADMIN' }); location.href = 'tablero.html'; });
      });
    }

    if (!publica && !CFG.demo) {
      window.RrhhApi.get('/auth/me').then(function (respuesta) {
        var usuario = respuesta && respuesta.user;
        if (!usuario || !usuario.email || !usuario.role) throw new Error('Respuesta de sesión inválida.');
        guardar(K.sesion, {
          email: usuario.email,
          nombre: usuario.name,
          perfil: usuario.role,
          inicio: ahora()
        });
        inicializarPagina(publica, requiere, sesion());
      }).catch(function (error) {
        console.error('No se pudo validar la sesión del servidor.', error);
        if (error && error.status === 403 && pendiente() && pendiente().primerAcceso) {
          location.replace('cambiar-clave-inicial.html');
          return;
        }
        borrar(K.sesion); borrar(K.actividad);
        location.replace('login.html?motivo=' + (error && error.status === 401 ? 'sesion' : 'api'));
      });
      return;
    }

    inicializarPagina(publica, requiere, sesion());
  }

  function inicializarPagina(publica, requiere, s) {
    if (!CFG.demo) protegerAccionesDemo(publica);
    if (requiere === 'pendiente' && !pendiente()) { location.replace('login.html?motivo=vencida'); return; }
    if (requiere === 'pendiente-clave' && !(pendiente() && pendiente().claveCambiada)) { location.replace('login.html?motivo=vencida'); return; }

    if (!publica) {
      if (!s) { log('Acceso sin sesión', paginaActual(), 'Denegado'); location.replace('401.html?desde=' + encodeURIComponent(paginaActual())); return; }
      var ult = Number(localStorage.getItem(K.actividad)) || 0;
      if (ult && ahora() - ult >= CFG.inactividadMin * 60000) { cerrarSesion('inactividad'); return; }
      var mod = body.getAttribute('data-modulo'), acc = body.getAttribute('data-permiso-pagina') || 'ver';
      if (mod && !tienePermiso(mod, acc)) {
        log('Acceso denegado', mod + ' / ' + acc, 'Denegado');
        location.replace('403.html?modulo=' + encodeURIComponent(mod) + '&accion=' + encodeURIComponent(acc) + '&desde=' + encodeURIComponent(paginaActual()));
        return;
      }
      aplicarPermisos(); pintarUsuario(); iniciarGestionDosFactores(); iniciarGestionPermisos(); iniciarContratos(); iniciarDetalleContrato(); iniciarHistorialContratos(); iniciarHistorialPermisos(); iniciarInactividad(); pintarBitacora();
    }
    document.documentElement.classList.remove('verificando');
    iniciarFormularios(); rellenarParametros(); avisoMotivo(); pintarCodigos(); flash();
    window.dispatchEvent(new CustomEvent('rrhh:pagina-lista'));
  }

  /* API pública para conectar con su backend */
  window.Seguridad = {
    config: CFG,
    tienePermiso: tienePermiso,
    cerrarSesion: cerrarSesion,
    log: log,
    toast: toast,
    /** Úsela con fetch(): Seguridad.manejarRespuesta(await fetch(url)) */
    manejarRespuesta: function (res) {
      if (res.status === 401) { borrar(K.sesion); location.href = '401.html?desde=' + encodeURIComponent(paginaActual()); }
      else if (res.status === 403) { location.href = '403.html?desde=' + encodeURIComponent(paginaActual()); }
      return res;
    }
  };

  function cargarScript(src) {
    return new Promise(function (resolve, reject) {
      var script = document.createElement('script');
      script.src = src;
      script.onload = resolve;
      script.onerror = function () { reject(new Error('No se pudo cargar ' + src)); };
      document.head.appendChild(script);
    });
  }

  function cargarServicios() {
    var config = window.RRHH_CONFIG ? Promise.resolve() : cargarScript('js/config.js');
    return config.then(function () {
      return window.RrhhApi ? null : cargarScript('js/services/api.js');
    });
  }

  function iniciar() {
    cargarServicios().then(arrancar).catch(function (error) {
      console.error('No se pudo inicializar la capa de servicios.', error);
      document.documentElement.classList.remove('verificando');
      var aviso = $('#aviso-motivo');
      if (aviso) {
        aviso.className = 'alerta error';
        aviso.textContent = 'No se pudo cargar la configuración de la aplicación o la capa de servicios.';
        aviso.hidden = false;
      } else if (!body.hasAttribute('data-publica')) {
        location.replace('login.html?motivo=api');
      }
    });
  }

  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', iniciar); else iniciar();
})();
