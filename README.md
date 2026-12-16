<img src="assets/logo.svg" width="80" alt="Logo do Quomi">

# Quomi

**Quanto ainda dá para usar das suas IAs, sem abrir nenhuma delas.**

Um widget pequeno no canto da tela que mostra a cota de cada conta de Claude, ChatGPT e Gemini, e quanto falta para renovar.

## Download

| Sistema | Arquivo | Situação |
|---|---|---|
| **Windows 10 e 11** | [Quomi.zip](https://github.com/eduardosucco/quomi/releases/latest/download/Quomi.zip) | Estável |
| Windows 10 e 11 (app novo) | [Quomi_0.9.0_x64-setup.exe](https://github.com/eduardosucco/quomi/releases/download/windows-v0.9.0-beta.1/Quomi_0.9.0_x64-setup.exe) | Teste |
| **macOS** (Intel e Apple Silicon) | [Quomi_0.9.0_universal.dmg](https://github.com/eduardosucco/quomi/releases/download/macos-v0.9.0-beta.1/Quomi_0.9.0_universal.dmg) | Teste |
| **Linux** (Ubuntu, Mint, Debian) | [Quomi_0.9.0_amd64.deb](https://github.com/eduardosucco/quomi/releases/download/linux-v0.9.0-beta.1/Quomi_0.9.0_amd64.deb) | Teste |
| **Linux** (outras distros) | [Quomi_0.9.0_amd64.AppImage](https://github.com/eduardosucco/quomi/releases/download/linux-v0.9.0-beta.1/Quomi_0.9.0_amd64.AppImage) | Teste |

Grátis. As versões de teste ainda não são assinadas: veja como abrir em [app/TESTE.md](app/TESTE.md).

---

## Por que eu fiz

Eu uso duas contas do Claude, uma da empresa e uma pessoal. Para saber quanto restava de cada uma, tinha que abrir o site, trocar de conta e repetir isso várias vezes por dia.

Procurei algo pronto. A maioria das ferramentas era para Mac ou mostrava um provedor só. Nenhuma juntava várias contas de provedores diferentes num lugar só, do jeito simples que eu queria.

Então fiz a minha, conversando com IA do começo ao fim. Começou como um script colado no PowerShell e virou o Quomi.

## O que ele faz

| | |
|---|---|
| **Várias contas, vários provedores** | Empresa e pessoal, Claude, ChatGPT e Gemini, na mesma janelinha |
| **Cota real** | Os números vêm do provedor, não de estimativa por tokens |
| **Contagem até a renovação** | Você sabe se vale esperar ou trocar de conta |
| **Cores que avisam** | Verde até 50%, laranja até 80%, vermelho depois disso |
| **Login oficial** | Cada conta entra pelo login do próprio Claude Code, Codex ou Antigravity CLI, sem senha passando pelo Quomi |
| **Configurações numa página só** | Contas (conectar, reconectar, renomear, excluir), tema, transparência, tamanho, atualização e inicialização, numa página local |
| **Temas e transparência** | Quomi, Dracula, Nord e One Dark no escuro; Solarized Light, GitHub Light e Catppuccin Latte no claro. Fundo com 0, 25, 50, 75 ou 90% de transparência, com prévia de cada tema |
| **Atualização no seu ritmo** | Agora, a cada 5, 10, 15 ou 30 min, a cada 1 h ou no intervalo que você escolher (mínimo de 5 min, para não ser bloqueado) |
| **Discreto** | Semitransparente, arrastável, do tamanho que você quiser, e some com um duplo clique |
| **Instalação expressa** | Um zip, um duplo clique, nada para configurar |

## Provedores

| Provedor | O que precisa estar instalado | Contas | Situação |
|---|---|---|---|
| Claude | [Claude Code](https://code.claude.com) | Várias | Funciona |
| ChatGPT | [Codex CLI](https://github.com/openai/codex) | Várias | Funciona |
| Gemini | [Antigravity CLI](https://antigravity.google/docs/cli/install) 1.5.22 ou mais novo | Uma | Funciona (experimental) |

## Como começar

1. Instale pelo arquivo do seu sistema na tabela de [Download](#download). No Windows estável, abra o `Quomi.zip` e dê duplo clique no **Quomi.cmd**, sem extrair.
2. Clique com o botão direito no widget e abra **Configurações**.
3. Escolha o provedor, dê um nome à conta e entre pelo navegador que abrir.

No Windows estável, se faltar o PowerShell 7, o instalador oferece instalar. Para remover, use o menu do widget. O instalador ainda não é assinado, então o Windows pode pedir confirmação: clique em "Mais informações" e em "Executar assim mesmo".

## Atalhos

| Para | Faça |
|---|---|
| Mover | Arraste |
| Esconder ou mostrar | Duplo clique no widget ou no ícone perto do relógio |
| Mudar o tamanho | Configurações > Tamanho, ou Ctrl com a rolagem do mouse |
| Fixar por cima das janelas | Configurações > Sempre visível |
| Abrir com o Windows | Configurações > Iniciar com o Windows |
| Desinstalar | Botão direito > Desinstalar |

## Privacidade

O Quomi roda só no seu computador. Não tem servidor, cadastro, anúncio nem telemetria, e o login é sempre feito pela ferramenta oficial de cada provedor.

O que ele lê, para ficar claro:

- **Claude:** consulta a cota com a sessão que o Claude Code já salvou no seu computador, numa interface não documentada da Anthropic. Os termos da Anthropic não permitem esse uso por apps de terceiros; use sabendo disso.
- **ChatGPT:** pergunta a cota ao Codex CLI oficial instalado no seu computador.
- **Gemini (experimental):** pergunta a cota ao Antigravity CLI oficial (`agy usage`). Antes de adicionar a conta, o Quomi explica o risco: o Google diz que esse uso por apps de terceiros não é suportado nos planos pessoais. O Antigravity guarda um login por computador, por isso o Gemini tem uma conta só.

## Próximos passos

- Alerta quando uma conta chegar perto do limite
- Previsão de quando a cota acaba no ritmo atual
- Instalador assinado
- Versão em inglês

Ideias e problemas são bem-vindos nas [issues](https://github.com/eduardosucco/quomi/issues).

## Para quem quer mexer no código

PowerShell 7 com WPF, sem dependências externas.

| Pasta | Conteúdo |
|---|---|
| `src` | Widget, gerenciador de contas e um arquivo por provedor |
| `assets` | Logo e ícone |
| `tools` | Geração do ícone e do instalador |

```bash
python3 tools/build.py
```

Para adicionar um provedor, crie `src/providers/<id>.ps1` seguindo o `codex.ps1` e registre em `src/common.ps1`.

---

Feito por [Eduardo Succo](https://github.com/eduardosucco), engenheiro de dados que resolve com código os problemas que encontra no dia a dia.

Licença MIT. Projeto independente, sem vínculo com Anthropic, OpenAI ou Google. Claude, ChatGPT e Gemini são marcas dos seus donos.
