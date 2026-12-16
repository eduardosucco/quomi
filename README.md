<img src="assets/logo.svg" width="72" alt="Logo do Quomi">

# Quomi

Um widget para Windows que mostra quanto você já usou da cota de cada conta de IA e quando ela renova.

[Baixar o Quomi.cmd](https://github.com/eduardosucco/quomi/releases/latest/download/Quomi.cmd)

## Funcionalidades

| Funcionalidade | O que faz |
|---|---|
| Várias contas | Mostra contas pessoais e de trabalho lado a lado |
| Login em janela anônima | Evita misturar com a conta já aberta no navegador |
| Gerenciador de contas | Conecta, desconecta e exclui numa página local |
| Sempre visível | Fica por cima das outras janelas, se você quiser |
| Tamanho ajustável | De 80% a 250% |
| Início com o Windows | Desligado por padrão, você ativa no widget |

## Provedores

| Provedor | Ferramenta necessária | Contas | Situação |
|---|---|---|---|
| Claude | [Claude Code](https://code.claude.com) | Várias | Funciona |
| ChatGPT | [Codex CLI](https://github.com/openai/codex) | Várias | Em teste |
| Gemini | [Antigravity CLI](https://antigravity.google/docs/getting-started?tab=cli) | Uma | Em teste, a leitura da cota pode falhar |

## Instalar

1. Baixe o `Quomi.cmd`.
2. Dê duplo clique.

Funciona no Windows 10 e 11. Se faltar o PowerShell 7, o instalador pergunta se pode instalar.

O arquivo não é assinado. Se o Windows bloquear, clique em "Mais informações" e em "Executar assim mesmo".

## Conectar uma conta

1. Clique com o botão direito no widget e abra "Gerenciar contas".
2. Escolha o provedor, dê um nome e clique em "Adicionar".
3. Entre pela janela anônima e siga as instruções do terminal.
4. Reinicie o widget.

Para tirar uma conta, desconecte e depois exclua. A pasta vai para a Lixeira. A conta principal não pode ser excluída.

## Comandos

| Para | Faça |
|---|---|
| Mover | Arraste o widget |
| Esconder ou mostrar | Duplo clique no widget ou clique no ícone perto do relógio |
| Mudar o tamanho | Ctrl com a rolagem, ou botão direito em "Tamanho" |
| Fixar por cima | Botão direito, "Configurações", "Sempre visível" |
| Abrir com o Windows | Botão direito, "Configurações", "Iniciar com o Windows" |
| Atualizar agora | Botão direito, "Atualizar agora" |
| Desinstalar | Botão direito, "Desinstalar" |

As barras ficam laranja a partir de 50% e vermelhas a partir de 80%.

## Privacidade

O Quomi não tem servidor, cadastro nem telemetria, e o login é sempre o da ferramenta oficial.

No ChatGPT e no Gemini, o uso é consultado pela própria ferramenta. No Claude, o Quomi lê a sessão salva no computador e a envia somente para a Anthropic, por uma interface não documentada que pode parar de funcionar.

## Desenvolvimento

| Pasta | Conteúdo |
|---|---|
| `src` | Widget, página de contas e provedores |
| `assets` | Logo e ícone |
| `tools` | Geração do ícone e do instalador |

```bash
python3 tools/build.py
```

Para um novo provedor, crie `src/providers/<id>.ps1` seguindo o `codex.ps1` e registre em `src/common.ps1`.

---

Projeto independente, sem vínculo com Anthropic, OpenAI ou Google.
