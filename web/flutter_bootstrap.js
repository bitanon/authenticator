{{flutter_js}}
{{flutter_build_config}}

// CanvasKit and the fallback fonts are served by the app itself, so the
// page never loads anything from another origin.
_flutter.loader.load({
  config: {
    canvasKitBaseUrl: new URL('canvaskit/', document.baseURI).href,
    fontFallbackBaseUrl: new URL('fallback-fonts/', document.baseURI).href,
  },
});
