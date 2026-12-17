# Plantilla RRHH

Interfaz HTML/CSS/JavaScript de demostración. La API y las instrucciones de configuración están en [../api/README.md](../api/README.md).

La autenticación usa Laravel cuando `js/config.js` deja `demoMode` desactivado. Los módulos de datos restantes siguen siendo prototipos locales y no deben considerarse una aplicación lista para producción.

El flujo de nómina permite seleccionar un tipo, calcular y guardar borradores, generar recibos, aprobar, pagar o anular. Los cálculos y recibos se guardan en `localStorage`; aprobar está limitado a ADMIN y DIRECCION, y las nóminas aprobadas, pagadas o anuladas se muestran como solo lectura. Este flujo todavía no está conectado a la API y sus permisos del navegador no sustituyen la autorización del servidor.
