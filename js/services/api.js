(function () {
  'use strict';

  var config = window.RRHH_CONFIG || {};
  var baseUrl = String(config.apiBaseUrl || '').replace(/\/+$/, '');

  function ApiError(message, status, errors) {
    this.name = 'ApiError';
    this.message = message;
    this.status = status;
    this.errors = errors || {};
  }
  ApiError.prototype = Object.create(Error.prototype);
  ApiError.prototype.constructor = ApiError;

  function url(path) {
    if (!baseUrl) throw new ApiError('No se configuró la dirección de la API.', 0);
    return baseUrl + '/' + String(path).replace(/^\/+/, '');
  }

  async function decode(response) {
    if (response.status === 204) return null;
    var type = response.headers.get('content-type') || '';
    if (type.indexOf('application/json') === -1) return null;
    try {
      return await response.json();
    } catch (error) {
      return null;
    }
  }

  async function csrfToken() {
    var response;
    try {
      response = await fetch(url('/auth/csrf'), {
        method: 'GET',
        credentials: 'include',
        headers: { Accept: 'application/json' },
        cache: 'no-store'
      });
    } catch (error) {
      throw new ApiError('No se pudo conectar con el servidor. Verifique que la API esté activa.', 0);
    }

    var payload = await decode(response);
    if (!response.ok || !payload || !payload.token) {
      throw new ApiError((payload && payload.message) || 'No se pudo iniciar la sesión segura.', response.status);
    }
    return payload.token;
  }

  async function request(path, options) {
    options = options || {};
    var method = String(options.method || 'GET').toUpperCase();
    var headers = { Accept: 'application/json' };
    var requestOptions = {
      method: method,
      credentials: 'include',
      cache: 'no-store',
      headers: headers
    };

    if (options.body !== undefined) {
      headers['Content-Type'] = 'application/json';
      requestOptions.body = JSON.stringify(options.body);
    }
    if (method !== 'GET' && method !== 'HEAD') {
      headers['X-CSRF-TOKEN'] = await csrfToken();
    }

    var response;
    try {
      response = await fetch(url(path), requestOptions);
    } catch (error) {
      throw new ApiError('No se pudo conectar con el servidor. Verifique la API y la configuración CORS.', 0);
    }

    var payload = await decode(response);
    if (!response.ok) {
      throw new ApiError(
        (payload && payload.message) || 'La solicitud no pudo completarse.',
        response.status,
        (payload && payload.errors) || {}
      );
    }
    return payload;
  }

  window.RrhhApi = {
    request: request,
    get: function (path) {
      return request(path);
    },
    post: function (path, body) {
      return request(path, { method: 'POST', body: body });
    },
    put: function (path, body) {
      return request(path, { method: 'PUT', body: body });
    },
    delete: function (path) {
      return request(path, { method: 'DELETE' });
    },
    ApiError: ApiError
  };
})();
