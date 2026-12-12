const gate = document.getElementById('age-gate');
const confirmButton = document.getElementById('age-confirm');
const exitButton = document.getElementById('age-exit');
document.getElementById('year').textContent = new Date().getFullYear();

if (sessionStorage.getItem('mp-age-declared') === 'yes') gate.hidden = true;
confirmButton.addEventListener('click', () => {
  sessionStorage.setItem('mp-age-declared', 'yes');
  gate.hidden = true;
});
exitButton.addEventListener('click', () => {
  document.querySelector('.age-panel').innerHTML = '<div class="age-symbol">M</div><h2> acesso não permitido.</h2><p>Este espaço é exclusivo para maiores de 18 anos. Você não pode continuar.</p>';
});
