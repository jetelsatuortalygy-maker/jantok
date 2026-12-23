(() => {
  const $ = (id) => document.getElementById(id);
  // Opened from the home screen: go straight to the app.
  if (matchMedia('(display-mode: standalone)').matches || navigator.standalone) {
    location.replace('/app/');
    return;
  }
  if ('serviceWorker' in navigator) navigator.serviceWorker.register('/sw.js').catch(() => {});

  // Menu tabs. Without scripts all three groups stay visible.
  const tabs = [...document.querySelectorAll('[role=tab]')];
  const choose = (tab, focus) => {
    for (const item of tabs) {
      const active = item === tab;
      item.setAttribute('aria-selected', active);
      item.tabIndex = active ? 0 : -1;
      $(item.getAttribute('aria-controls')).hidden = !active;
    }
    if (focus) tab.focus();
  };
  tabs[0].parentElement.hidden = false;
  for (const tab of tabs) {
    const group = $(tab.getAttribute('aria-controls'));
    group.setAttribute('role', 'tabpanel');
    group.setAttribute('aria-labelledby', tab.id);
    group.querySelector('h3').hidden = true;
    tab.onclick = () => choose(tab);
    tab.onkeydown = (event) => {
      const step = { ArrowRight: 1, ArrowLeft: -1 }[event.key];
      if (step) choose(tabs[(tabs.indexOf(tab) + step + tabs.length) % tabs.length], true);
    };
  }
  choose(tabs[0]);

  // The note about payment requests goes away once card payments work.
  fetch('/api/v1/public/catalog')
    .then((response) => response.json())
    .then((catalog) => { if (catalog.payment.online) $('offline').hidden = true; })
    .catch(() => {});

  const ios = /iPhone|iPad|iPod/.test(navigator.userAgent) ||
    (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1);
  let prompt = null;
  addEventListener('beforeinstallprompt', (event) => { event.preventDefault(); prompt = event; });
  addEventListener('appinstalled', () => { $('installed').hidden = false; });
  $('install').onclick = async () => {
    if (!prompt) {
      $(ios ? 'ios-help' : 'other-help').hidden = false;
      return;
    }
    prompt.prompt();
    await prompt.userChoice;
    prompt = null;
  };
})();
