document.getElementById('year').textContent = new Date().getFullYear();
document.getElementById('admin-login').addEventListener('submit', (event) => {
  event.preventDefault();
  document.getElementById('notice').textContent = 'A autenticação ainda não está ativa. A integração segura e as permissões administrativas serão implementadas na próxima etapa.';
});