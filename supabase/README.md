# Backend Supabase — MISTÉRIO PRIVÊ

O site público e o painel administrativo usam o **mesmo projeto Supabase** para Auth e PostgreSQL. Cada aplicação tem a sua própria origem Cloudflare Pages, mas partilha o mesmo backend.

## O que esta base prepara

- Cadastro e login por e-mail/senha; confirmação de e-mail e redefinição de senha pelo Supabase Auth.
- Perfil criado automaticamente no cadastro.
- Papéis individuais: `owner`, `admin`, `editor` e `moderator`.
- O papel `owner` é único; só o owner pode conceder/remover papéis.
- Catálogo livre/VIP, categorias, assinaturas e registro de autorização/consentimento.
- RLS em todas as tabelas públicas.
- Conteúdo só aparece para adultos com verificação aprovada; VIP exige assinatura ativa.
- Auditoria de alterações em conteúdo, funções, assinaturas e direitos.

## Configuração no projeto Supabase

1. Criar um projeto novo para MISTÉRIO PRIVÊ (não reutilizar bancos de outros projetos).
2. No SQL Editor, executar `setup.sql` uma única vez.
3. Em **Project Settings → API**, copiar a Project URL e a chave **Publishable** (`sb_publishable_...`). Nunca usar `service_role`, secret key, JWT secret ou credenciais do banco no navegador/GitHub.
4. Colocar a mesma URL e a mesma Publishable Key nos dois arquivos `public/supabase-config.js` e `admin/supabase-config.js`.
5. Em **Authentication → URL Configuration**, definir como Site URL `https://misterioprive.pages.dev` e incluir também `https://admmisterioprive.pages.dev/**` e `https://misterioprive.pages.dev/**` nas Redirect URLs.
6. Em **Authentication → Providers → Email**, manter o provedor por e-mail habilitado e a confirmação de e-mail ativa.
7. Em **Data API**, confirmar que o schema `public` está exposto. A partir das mudanças de exposição automática do Supabase em 2026, novas tabelas podem exigir habilitação explícita. Os GRANTs deste script não substituem essa configuração do painel.
8. Criar o primeiro usuário pelo formulário público, confirmar o e-mail e só então promover o usuário a owner usando o script abaixo.

## Promover o primeiro owner

Substitua o e-mail de exemplo pelo e-mail da conta que será a proprietária inicial e execute no SQL Editor depois que essa conta existir:

```sql
insert into public.user_roles (user_id, role)
select id, 'owner'::public.mp_role
from auth.users
where lower(email) = lower('COLOQUE-SEU-EMAIL-AQUI')
on conflict (user_id, role) do nothing;
```

O índice único impede a criação de um segundo owner. Administradores futuros terão contas próprias e poderão receber os papéis apropriados. O usuário comum não consegue alterar seu próprio papel.

## Observações importantes de segurança

- A declaração de idade no cadastro é apenas uma autodeclaração. Não libera o catálogo. O perfil começa com `age_verification_status = 'pending'` e só poderá acessar conteúdo depois de uma verificação real e aprovação administrativa.
- O método de verificação de idade ainda precisa ser escolhido. Não coletar documentos de identidade nem dados biométricos até escolher um fornecedor e definir retenção/privacidade.
- O campo `user_metadata` só armazena o nome e a declaração; **nunca** é usado para decidir permissões.
- Não há endpoint de cliente para ativar VIP: estado de assinatura só pode ser alterado por admin/owner ou futura integração de servidor/webhook.
- Não foi criado bucket nem pipeline de vídeo. O provedor de entrega/armazenamento de mídia deve ser aprovado separadamente.
- O painel administrativo ainda está na etapa de autenticação; as telas de gestão serão adicionadas depois.
