import { supabase, supabaseReady } from './supabase-client.js';

const signupForm = document.getElementById('signup-form');
const loginForm = document.getElementById('login-form');
const resetForm = document.getElementById('reset-form');
const message = document.getElementById('auth-message');
const memberStatus = document.getElementById('member-status');
const memberText = document.getElementById('member-status-text');
const authForms = document.getElementById('auth-forms');
const logoutButton = document.getElementById('member-logout');

function showMessage(text, type = 'info') {
  message.textContent = text;
  message.dataset.type = type;
  message.hidden = false;
}

async function refreshSession(session) {
  if (!session?.user) {
    memberStatus.hidden = true;
    authForms.hidden = false;
    return;
  }

  authForms.hidden = true;
  memberStatus.hidden = false;
  memberText.textContent = 'Verificando o estado do seu cadastro…';

  const { data: profile, error } = await supabase
    .from('profiles')
    .select('display_name, age_verification_status, age_verified_at')
    .eq('user_id', session.user.id)
    .maybeSingle();

  if (error || !profile) {
    memberText.textContent = 'Sua conta foi autenticada, mas ainda não foi possível consultar o perfil. Tente atualizar a página.';
    return;
  }

  if (profile.age_verification_status === 'verified' && profile.age_verified_at) {
    memberText.textContent = 'Acesso adulto verificado. Sua conta está pronta para acessar os conteúdos liberados.';
  } else if (profile.age_verification_status === 'rejected') {
    memberText.textContent = 'A verificação de maioridade não foi aprovada. O catálogo permanece bloqueado.';
  } else {
    memberText.textContent = 'Conta criada. A verificação efetiva de maioridade ainda está pendente; o catálogo permanece bloqueado até a aprovação.';
  }
}

if (!supabaseReady) {
  showMessage('Backend ainda não configurado. O projeto Supabase e a Publishable Key precisam ser informados nos arquivos de configuração antes de ativar o cadastro.', 'warning');
} else {
  signupForm.addEventListener('submit', async (event) => {
    event.preventDefault();
    const name = document.getElementById('signup-name').value.trim();
    const email = document.getElementById('signup-email').value.trim();
    const password = document.getElementById('signup-password').value;
    const ageAttested = document.getElementById('age-attestation').checked;

    if (!ageAttested) {
      showMessage('É necessário declarar que você tem 18 anos ou mais para criar uma conta.', 'warning');
      return;
    }

    const submit = signupForm.querySelector('button[type="submit"]');
    submit.disabled = true;
    submit.textContent = 'Criando sua conta…';

    const { data, error } = await supabase.auth.signUp({
      email,
      password,
      options: {
        data: { display_name: name, age_attested: true },
        emailRedirectTo: location.origin + '/'
      }
    });

    submit.disabled = false;
    submit.textContent = 'Criar minha conta';

    if (error) {
      showMessage(error.message, 'error');
      return;
    }

    if (data.session) {
      showMessage('Conta criada. Confirme seu e-mail e aguarde a verificação de maioridade para acessar o catálogo.', 'success');
      await refreshSession(data.session);
    } else {
      showMessage('Cadastro iniciado. Confira seu e-mail e confirme o endereço para ativar sua conta. A confirmação de idade será uma etapa separada.', 'success');
    }
  });

  loginForm.addEventListener('submit', async (event) => {
    event.preventDefault();
    const email = document.getElementById('login-email').value.trim();
    const password = document.getElementById('login-password').value;
    const submit = loginForm.querySelector('button[type="submit"]');
    submit.disabled = true;
    submit.textContent = 'Entrando…';

    const { data, error } = await supabase.auth.signInWithPassword({ email, password });

    submit.disabled = false;
    submit.textContent = 'Entrar na minha conta';

    if (error) {
      showMessage(error.message, 'error');
      return;
    }

    showMessage('Login realizado. Consultando o estado da sua conta…', 'success');
    await refreshSession(data.session);
  });

  document.getElementById('forgot-password').addEventListener('click', async (event) => {
    event.preventDefault();
    const email = document.getElementById('login-email').value.trim();
    if (!email) {
      showMessage('Informe seu e-mail no campo de login antes de solicitar a recuperação de senha.', 'warning');
      return;
    }
    const { error } = await supabase.auth.resetPasswordForEmail(email, {
      redirectTo: location.origin + '/#redefinir-senha'
    });
    if (error) showMessage(error.message, 'error');
    else showMessage('Enviamos as instruções de recuperação para o e-mail informado.', 'success');
  });

  resetForm.addEventListener('submit', async (event) => {
    event.preventDefault();
    const password = document.getElementById('new-password').value;
    const { error } = await supabase.auth.updateUser({ password });
    if (error) showMessage(error.message, 'error');
    else {
      resetForm.hidden = true;
      showMessage('Senha alterada com sucesso. Entre novamente com sua nova senha.', 'success');
    }
  });

  logoutButton.addEventListener('click', async () => {
    const { error } = await supabase.auth.signOut();
    if (error) showMessage(error.message, 'error');
    else {
      showMessage('Você saiu da sua conta.', 'success');
      await refreshSession(null);
    }
  });

  supabase.auth.onAuthStateChange((event, session) => {
    if (event === 'PASSWORD_RECOVERY') resetForm.hidden = false;
    queueMicrotask(() => refreshSession(session));
  });

  const { data: { session } } = await supabase.auth.getSession();
  await refreshSession(session);
}

if (location.hash === '#redefinir-senha') resetForm.hidden = false;
