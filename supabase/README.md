# Backend Supabase — MISTÉRIO PRIVÊ

O site público e o painel administrativo usam o **mesmo projeto Supabase** para Auth e PostgreSQL. Cada aplicação terá sua própria origem Cloudflare Pages, mas compartilhará o mesmo backend.

## O que esta base prepara

- Cadastro e login por e-mail/senha; confirmação de e-mail e redefinição de senha pelo Supabase Auth.
- Perfil criado automaticamente no cadastro.
- Papéis individuais: `owner`, `admin`, `editor` e `moderator`.
- O papel `owner` é único; só o owner pode conceder/remover papéis.
- Catálogo livre/VIP, categorias, assinaturas e registro de autorização/consentimento.
- RLS em todas as tabelas públicas e permissões explícitas.
- Conteúdo só aparece para adultos com verificação aprovada; VIP exige assinatura ativa.
- O banco impede publicação sem aprovação registrada de consentimento e direitos de uso.
- Auditoria de alterações em conteúdo, papéis, assinaturas e registros de direitos.

## Configuração no projeto Supabase

1. Criar um projeto Supabase novo chamado `MISTERIO-PRIVE`. Não reutilizar bancos de outros projetos.
2. No SQL Editor, executar `setup.sql` **uma única vez**.
3. Em **Project Settings → API**, copiar a Project URL e a chave **Publishable** (`sb_publishable_...`). Nunca usar `service_role`, secret key, JWT secret ou credenciais do banco no navegador/GitHub.
4. Colocar a mesma URL e a mesma Publishable Key nos dois arquivos `public/supabase-config.js` e `admin/supabase-config.js`.
5. Em **Authentication → URL Configuration**, definir como Site URL `https://misterioprive.pages.dev` e incluir também `https://admmisterioprive.pages.dev/**` e `https://misterioprive.pages.dev/**` nas Redirect URLs.
6. Em **Authentication → Providers → Email**, manter o provedor por e-mail habilitado e a confirmação de e-mail ativa.
7. Em **Data API**, confirmar que o schema `public` está exposto. A partir da mudança de exposição automática do Supabase em 30 de outubro de 2026, tabelas novas podem exigir habilitação explícita. Os GRANTs deste script não substituem essa configuração do painel.
8. Criar a conta proprietária pelo formulário público, confirmar o e-mail e só então promovê-la a owner pelo script abaixo.

## Promover o primeiro owner

Substitua o e-mail de exemplo pelo e-mail da conta que será a proprietária inicial e execute no SQL Editor depois que essa conta existir:

```sql
insert into public.user_roles (user_id, role)
select id, 'owner'::public.mp_role
from auth.users
where lower(email) = lower('COLOQUE-SEU-EMAIL-AQUI')
on conflict (user_id, role) do nothing;
```

O índice único impede a criação de um segundo owner. Administradores futuros terão contas próprias e poderão receber papéis individuais. Usuários comuns não conseguem alterar seu próprio papel.

## Cloudflare Pages

Conectar o mesmo repositório e branch `main` em dois projetos Pages independentes:

| Configuração | Site público | Painel |
|---|---|---|
| Nome do projeto Pages | `misterioprive` | `admmisterioprive` |
| Build command | deixar vazio | deixar vazio |
| Build output directory | `public` | `admin` |
| Domínio Pages pretendido | `misterioprive.pages.dev` | `admmisterioprive.pages.dev` |

Os nomes exatos são requisitos deste projeto. A disponibilidade dos subdomínios e sua vinculação precisam ser confirmadas no Cloudflare antes da publicação.

## Observações de segurança e pendências

- A caixa de idade no cadastro é apenas uma autodeclaração. Ela não libera o catálogo. O perfil começa com `age_verification_status = 'pending'` e só poderá acessar conteúdo depois de uma verificação real e aprovação administrativa.
- O método de verificação de idade ainda precisa ser escolhido. Não coletar documentos de identidade nem dados biométricos até escolher um fornecedor e definir retenção/privacidade.
- `user_metadata` só armazena nome e autodeclaração; **nunca** é usado para decidir permissões.
- Assinaturas não podem ser ativadas pelo próprio usuário. O estado VIP só será alterado por owner/admin ou por futura integração segura de servidor/webhook.
- O banco armazena apenas referências/caminhos de mídia. Nenhum bucket nem pipeline de vídeo foi criado; o serviço de entrega/armazenamento ainda precisa ser aprovado.
- O painel já valida a função do usuário após o login; os módulos de gestão serão adicionados em etapas seguintes.
- O uso de CDN para o SDK JavaScript está fixado em `@supabase/supabase-js 2.120.0`. Para produção, uma etapa de build empacotado pode substituir o carregamento por CDN.
