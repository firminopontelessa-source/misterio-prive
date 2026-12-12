import { supabase, supabaseReady } from './supabase-client.js';

const form = document.getElementById('admin-login');
const notice = document.getElementById('notice');
const card = document.querySelector('.login-card');

function setNotice(text, type = 'info') {
  notice.textContent = text;
  notice.dataset.type = type;
}

function roleLabel(role) {
  return ({
    owner: 'Proprietário',
    admin: 'Administrador',
    editor: 'Editor de conteúdo',
    moderator: 'Moderador'
  })[role] || role;
}

async function openAdminArea(user) {
  const { data: roles, error } = await supabase
    .from('user_roles')
    .select('role')
    .eq('user_id', user.id);

  if (error) {
    setNotice('Não foi possível validar as permissões administrativas. Verifique o backend e as políticas de acesso.', 'error');
    return false;
  }

  const allowedRoles = ['owner', 'admin', 'editor', 'moderator'];
  const role = roles?.map((item) => item.role).find((item) => allowedRoles.includes(item));

  if (!role) {
    await supabase.auth.signOut();
    setNotice('Esta conta não possui permissão para acessar a administração. Somente usuários cadastrados pela administração podem entrar.', 'error');
    return false;
  }

  card.innerHTML = `
    <span class="eyebrow">ACESSO AUTORIZADO</span>
    <h1>Olá,<br><em>equipe.</em></h1>
    <p>Sessão autenticada como <strong>${roleLabel(role)}</strong>.</p>
    <div class="notice">A autenticação e a validação de papel estão conectadas ao backend. Os módulos de gestão de conteúdo, membros, VIP e auditoria serão habilitados nas próximas etapas.</div>
    <button id="admin-logout" type="button">Sair do painel <span>↗</span></button>
  `;
  document.getElementById('admin-logout').addEventListener('click', async () => {
    await supabase.auth.signOut();
    location.reload();
  });
  return true;
}

if (!supabaseReady) {
  setNotice('Backend ainda não configurado. Informe a Project URL e a Publishable Key do Supabase em admin/supabase-config.js.', 'warning');
} else {
  form.addEventListener('submit', async (event) => {
    event.preventDefault();
    const email = document.getElementById('email').value.trim();
    const password = document.getElementById('password').value;
    const submit = form.querySelector('button[type="submit"]');
    submit.disabled = true;
    submit.textContent = 'Validando acesso…';

    const { data, error } = await supabase.auth.signInWithPassword({ email, password });

    submit.disabled = false;
    submit.textContent = 'Acessar painel';

    if (error) {
      setNotice(error.message, 'error');
      return;
    }

    await openAdminArea(data.user);
  });

  supabase.auth.onAuthStateChange((event, session) => {
    if (event === 'SIGNED_IN' && session?.user) {
      queueMicrotask(() => openAdminArea(session.user));
    }
  });

  const { data: { session } } = await supabase.auth.getSession();
  if (session?.user) await openAdminArea(session.user);
}
