(function () {
  'use strict';

  var API = window.RrhhApi;
  function apiError(error) {
    var errors = error && error.errors || {};
    var first = Object.keys(errors)[0];
    return first && errors[first] && errors[first][0] || error.message || 'La solicitud no pudo completarse.';
  }
  function textCell(row, value) {
    var cell = document.createElement('td');
    cell.textContent = value || '—';
    row.appendChild(cell);
  }
  function showError(text) {
    var box = document.getElementById('form-errors');
    if (!box) return;
    box.className = 'alerta error';
    box.textContent = text;
  }

  function startList() {
    if (location.pathname.split('/').pop() !== 'empleados.html' || !API) return;
    var body = document.querySelector('.tarjeta table.resp tbody');
    if (!body) return;
    API.get('/v1/trabajadores').then(function (response) {
      var employees = response && response.data;
      if (!Array.isArray(employees)) throw new Error('Respuesta inválida de trabajadores.');
      body.replaceChildren();
      if (!employees.length) {
        var empty = document.createElement('tr');
        var cell = document.createElement('td');
        cell.colSpan = 7;
        cell.textContent = 'No hay trabajadores registrados en PostgreSQL.';
        empty.appendChild(cell);
        body.appendChild(empty);
        return;
      }
      employees.forEach(function (employee) {
        var row = document.createElement('tr');
        textCell(row, employee.code);
        textCell(row, employee.name);
        textCell(row, employee.position);
        textCell(row, employee.department);
        textCell(row, employee.start_date);
        textCell(row, employee.status);
        var actions = document.createElement('td');
        actions.className = 'acc';
        var edit = document.createElement('a');
        edit.textContent = 'Editar';
        edit.href = 'empleados-editar.html?id=' + encodeURIComponent(employee.id);
        edit.setAttribute('data-permiso', 'actualizar');
        actions.appendChild(edit);
        var remove = document.createElement('button');
        remove.type = 'button';
        remove.textContent = 'Desactivar';
        remove.setAttribute('data-permiso', 'eliminar');
        remove.addEventListener('click', function () {
          if (!window.confirm('¿Desactivar a ' + employee.name + '?')) return;
          API.delete('/v1/trabajadores/' + encodeURIComponent(employee.id)).then(startList).catch(function (error) {
            window.alert(apiError(error));
          });
        });
        actions.appendChild(remove);
        row.appendChild(actions);
        body.appendChild(row);
      });
    }).catch(function (error) {
      var row = document.createElement('tr');
      var cell = document.createElement('td');
      cell.colSpan = 7;
      cell.textContent = error && error.status === 401 ? 'Inicie sesión para consultar trabajadores.' : apiError(error);
      row.appendChild(cell);
      body.replaceChildren(row);
    });
  }

  function startForm() {
    var page = location.pathname.split('/').pop();
    if ((page !== 'empleado-form.html' && page !== 'empleados-editar.html') || !API) return;
    var form = document.getElementById('worker-form');
    if (!form) return;
    var editing = page === 'empleados-editar.html';
    var id = new URLSearchParams(location.search).get('id');
    if (editing && !id) {
      showError('Falta el identificador del trabajador.');
      return;
    }

    function fill(name, value) {
      var field = form.elements[name];
      if (field && value != null) field.value = value;
    }
    function fillSites(items, selected) {
      var select = form.elements.sede_id;
      select.replaceChildren();
      items.forEach(function (site) {
        var option = document.createElement('option');
        option.value = site.id;
        option.textContent = site.nombre;
        select.appendChild(option);
      });
      if (selected != null) select.value = String(selected);
    }

    Promise.all([
      API.get('/v1/catalogos/trabajadores'),
      editing ? API.get('/v1/trabajadores/' + encodeURIComponent(id)) : Promise.resolve(null)
    ]).then(function (results) {
      fillSites(results[0].data.sedes || [], results[1] && results[1].data.sede_id);
      if (results[1]) {
        var worker = results[1].data;
        ['code', 'cedula', 'nombres', 'apellidos', 'email', 'telefono', 'rif', 'fecha_nacimiento', 'status'].forEach(function (key) {
          fill(key, worker[key]);
        });
      }
    }).catch(function (error) {
      showError(apiError(error));
    });

    form.addEventListener('submit', function (event) {
      event.preventDefault();
      var values = {
        sede_id: Number(form.elements.sede_id.value),
        code: form.elements.code.value.trim(),
        cedula: form.elements.cedula.value.trim(),
        nombres: form.elements.nombres.value.trim(),
        apellidos: form.elements.apellidos.value.trim(),
        fecha_nacimiento: form.elements.fecha_nacimiento.value || null,
        email: form.elements.email.value.trim() || null,
        telefono: form.elements.telefono.value.trim() || null,
        rif: form.elements.rif.value.trim() || null,
        status: form.elements.status.value,
        activo: form.elements.status.value.toLowerCase() === 'activo'
      };
      if (!form.reportValidity()) return;
      var save = editing
        ? API.put('/v1/trabajadores/' + encodeURIComponent(id), values)
        : API.post('/v1/trabajadores', values);
      save.then(function () { location.href = 'empleados.html'; })
        .catch(function (error) { showError(apiError(error)); });
    });
  }

  function start() {
    startList();
    startForm();
  }
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', start);
  else start();
})();
