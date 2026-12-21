/**
 * Helper minimaliste pour communiquer avec l'hôte CICADA depuis l'iframe sandboxée.
 * Aucune dépendance externe, compatible avec la CSP stricte (`script-src 'self'`).
 */
(() => {
  'use strict';

  const VALID_THEMES = new Set(['primary', 'terra-cotta', 'salmon', 'yellow']);

  /**
   * Résout l'origine parente CICADA certifiée côté serveur via `<meta name="cicada-host-origin">`.
   * Ne jamais se fier à un paramètre d'URL pour définir `targetOrigin`.
   */
  function resolveHostOrigin() {
    const fromMeta = document
      .querySelector('meta[name="cicada-host-origin"]')
      ?.getAttribute('content')
      ?.trim();
    if (fromMeta) return fromMeta;

    try {
      if (document.referrer) return new URL(document.referrer).origin;
    } catch {
      // Ignore referrer invalide
    }
    return window.location.origin;
  }

  const hostOrigin = resolveHostOrigin();
  const inIframe = window.parent && window.parent !== window;

  function postToHost(payload) {
    if (!inIframe) return false;
    window.parent.postMessage(payload, hostOrigin);
    return true;
  }

  /**
   * API minimale exposée sur `window.CicadaBridge` pour vos scripts applicatifs.
   */
  const CicadaBridge = {
    hostOrigin,
    inIframe,

    navigateHome() {
      return postToHost({ type: 'cicada:module:navigate-home' });
    },

    navigateRequests() {
      return postToHost({ type: 'cicada:module:navigate-requests' });
    },

    notify(message, duration = 3500) {
      return postToHost({
        type: 'cicada:module:notify',
        message: String(message || '').slice(0, 300),
        duration,
      });
    },

    requestAccess(resourceId, resourceLabel) {
      return postToHost({
        type: 'cicada:module:request-access',
        resourceId,
        resourceLabel,
      });
    },

    notifySessionExpired() {
      return postToHost({ type: 'cicada:module:session-expired' });
    },

    reload() {
      return postToHost({ type: 'cicada:module:reload' });
    },

    /**
     * Écoute sécurisée des messages renvoyés par CICADA (`event.origin` et `event.source` vérifiés).
     */
    onHostMessage(handler) {
      const listener = (event) => {
        if (event.source !== window.parent || event.origin !== hostOrigin) return;
        if (!event.data || typeof event.data.type !== 'string') return;
        handler(event.data);
      };
      window.addEventListener('message', listener);
      return () => window.removeEventListener('message', listener);
    },
  };

  window.CicadaBridge = CicadaBridge;

  // Applique le thème (`?color=`) et le titre (`?name=`) passés par CICADA à l'iframe
  const params = new URLSearchParams(window.location.search);
  const color = (params.get('color') || '').trim();
  if (VALID_THEMES.has(color)) {
    document.documentElement.dataset.theme = color;
    document.body.dataset.theme = color;
  }

  const moduleName = (params.get('name') || '').trim();
  if (moduleName) {
    const titleEl = document.getElementById('module-title');
    if (titleEl) titleEl.textContent = moduleName;
    document.title = `${moduleName} — CICADA`;
  }

  // Branche les boutons d'exemple de la page d'accueil
  const statusEl = document.getElementById('status-banner');
  const showStatus = (text) => {
    if (!statusEl) return;
    statusEl.textContent = text;
    statusEl.hidden = false;
  };

  document.getElementById('btn-home')?.addEventListener('click', () => {
    if (!CicadaBridge.navigateHome()) {
      showStatus("Hors iframe CICADA : l'action « Retour à l'accueil » enverra cicada:module:navigate-home une fois le module chargé dans CICADA.");
    }
  });

  document.getElementById('btn-test-notify')?.addEventListener('click', () => {
    if (!CicadaBridge.notify('Bonjour depuis votre module externe CICADA !')) {
      showStatus("Hors iframe CICADA : la notification s'affichera dans le snackbar CICADA une fois intégré.");
    }
  });

  // Exemple d'écoute des événements renvoyés par CICADA
  CicadaBridge.onHostMessage((msg) => {
    if (msg.type === 'cicada:host:access-requested') {
      showStatus(`Demande d'accès enregistrée (${msg.resourceId || 'module'}).`);
    } else if (msg.type === 'cicada:host:session-refreshed') {
      showStatus('Session proxy CICADA renouvelée.');
    }
  });
})();
