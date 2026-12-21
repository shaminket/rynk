/**
 * Configuración centralizada de rynk.shaminket.com
 * Permite escalar la descarga del APK, versiones y módulos futuros
 * (como apoyo voluntario con Clip) sin modificar el HTML.
 */
window.RYNK_CONFIG = Object.freeze({
  brand: 'Rynk',
  studio: 'ShaMynKet',
  domain: 'https://rynk.shaminket.com',
  versionEndpoint: './version.json',
  // Ruta relativa al APK oficial en docs/
  apkDownloadUrl: './rynk.apk',
  fallbackVersion: {
    latest_version: '1.0.0',
    download_url: 'https://rynk.shaminket.com/instalar.html',
    notes: 'Lanzamiento oficial de Rynk v1.0.'
  },
  // Módulo escalable para futuras donaciones voluntarias con Clip (inactivo por defecto)
  support: {
    enabled: false,
    provider: 'clip',
    url: ''
  }
});
