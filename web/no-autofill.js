// Keeps browser password managers out of the app's text fields. Flutter
// creates a new input element for each field being edited, so each one gets
// the attributes the common password managers read as "leave this alone".
(() => {
  const ignore = {
    autocomplete: 'off',
    'data-1p-ignore': 'true',
    'data-lpignore': 'true',
    'data-bwignore': 'true',
    'data-protonpass-ignore': 'true',
    'data-form-type': 'other',
  };
  // Flutter's accessibility layer also renders a Form as a real form.
  const fields = 'input, textarea, form';
  const mark = (element) => {
    for (const [name, value] of Object.entries(ignore)) {
      element.setAttribute(name, value);
    }
  };
  const visit = (node) => {
    if (node.nodeType !== Node.ELEMENT_NODE) return;
    if (node.matches(fields)) mark(node);
    node.querySelectorAll(fields).forEach(mark);
  };
  new MutationObserver((changes) => {
    for (const change of changes) change.addedNodes.forEach(visit);
  }).observe(document.documentElement, { childList: true, subtree: true });
})();
