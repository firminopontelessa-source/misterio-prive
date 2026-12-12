# MISTÉRIO PRIVÊ

**O desejo tem um lado secreto.**

Plataforma web responsiva para conteúdo adulto legal, consensual e exclusivo para maiores de 18 anos.

## Estrutura do repositório

- `public/`: experiência pública do site, cadastro/login e integração inicial com Supabase.
- `admin/`: entrada visual independente do painel e autenticação com verificação de papéis.
- `supabase/`: script inicial do banco, políticas RLS e instruções de configuração.
- `logos/`: versões horizontal, vertical e símbolo isolado.
- `icones/`: favicon e ícone vetorial.
- `web/`: tokens CSS oficiais da marca.
- `documentacao/`: guia de aplicação da identidade.

## Ambientes Cloudflare Pages planejados

- Site público: `misterioprive.pages.dev` (diretório de saída `public/`).
- Painel administrativo: `admmisterioprive.pages.dev` (diretório de saída `admin/`).

Os nomes são requisitos do projeto; a disponibilidade e vinculação serão verificadas no Cloudflare antes da publicação.

## Estado atual

**Interface inicial e primeira integração de autenticação preparadas.** O cadastro/login por e-mail/senha, recuperação de senha e validação de papéis estão implementados no frontend, mas dependem de um projeto Supabase ainda não selecionado/configurado. O script `supabase/setup.sql` define as tabelas e políticas RLS; ele ainda não foi executado em um banco.

A declaração de maioridade não libera conteúdo: o banco mantém os perfis como pendentes até que um método real de verificação seja definido e o estado seja aprovado. Pagamentos, mídia protegida e verificação real de idade ainda não estão conectados.

A publicação de fotos e vídeos será exclusiva da administração. Usuários comuns não terão envio de conteúdo. O sistema suporta um owner e papéis administrativos individuais.

## Direção visual

Preto AMOLED, verde-esmeralda, prata e branco quente. Estética misteriosa, provocante, sofisticada e exclusiva. Consulte [o guia da marca](documentacao/guia-da-marca.md).

## Desenvolvimento

O projeto está sendo desenvolvido por etapas diretamente neste repositório. Nunca inserir service-role keys, secret keys ou credenciais do banco nos arquivos versionados.
