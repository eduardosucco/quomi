<p align="center">
  <img src="assets/logo.svg" width="96" alt="Kota">
</p>

<h1 align="center">Kota</h1>

<p align="center">
  <b>Todas as suas cotas de IA num relance.</b><br>
  Um widget leve para Windows que mostra quanto ainda resta em cada conta de IA, e quando ela renova.
</p>

<p align="center">
  <a href="https://github.com/eduardosucco/kota/releases/latest"><b>⬇ Baixar a última versão</b></a>
</p>

---

## Por que existe

Quem usa várias IAs, ou várias contas da mesma IA, descobre o limite do pior jeito: no meio da tarefa. O Kota fica no canto da tela e responde, sem abrir nada, a pergunta *"em qual conta eu ainda tenho fôlego?"*.

- **Rápido:** os números aparecem no canto da tela, sem abrir site nem terminal.
- **Leve:** alguns scripts nativos do Windows, sem Electron, sem servidor e sem conta no Kota.
- **Discreto:** fica semitransparente, some com um clique e reaparece pela bandeja.
- **Local:** seus logins nunca saem do seu computador.

## Provedores

| Provedor | Status | Limites exibidos |
|---|---|---|
| Claude (Claude Code) | ✅ Disponível | sessão de 5h e semana |
| ChatGPT (Codex) | 🔜 Em breve | — |
| Gemini (Gemini CLI) | 🔜 Em breve | — |

Quer outro? [Abra uma issue](https://github.com/eduardosucco/kota/issues).

## Instalação

**Requisitos:** Windows 10 ou 11, [PowerShell 7](https://learn.microsoft.com/powershell/scripting/install/installing-powershell-on-windows) e a ferramenta oficial de cada provedor (por exemplo, o [Claude Code](https://code.claude.com)).

1. Baixe o `Kota.zip` da [última versão](https://github.com/eduardosucco/kota/releases/latest).
2. Extraia o zip.
3. Dê duplo clique em **`instalar.cmd`**.

Pronto: o Kota abre no canto inferior direito, ganha um atalho na área de trabalho e passa a iniciar com o Windows.

> O Windows pode avisar que o arquivo veio da internet. O instalador desbloqueia os arquivos do Kota e não altera nada do sistema.

## Conectar contas

Botão direito no widget → **Gerenciar contas**. A página abre no seu navegador, só no seu computador.

1. Escolha o provedor e dê um nome à conta (ex.: `trabalho`, `pessoal`).
2. Clique em **Adicionar**: o login oficial do provedor abre numa **janela anônima**, para não misturar com a conta já aberta no navegador.
3. Cole o código exibido na janela do terminal que abriu.
4. Clique em **Atualizar** na página e reinicie o widget.

Para remover uma conta, use **Desconectar** na mesma página.

## Usar

| Quero... | Faça |
|---|---|
| Mover | Arraste o widget |
| Ocultar ou mostrar | Duplo clique no widget, ou clique no ícone da bandeja |
| Mudar o tamanho | `Ctrl` + rolagem do mouse, ou botão direito → **Tamanho** |
| Fixar por cima das janelas | Botão direito → **Sempre visível** |
| Atualizar agora | Botão direito → **Atualizar agora** |

As barras mudam de cor conforme o uso: verde até 50%, laranja até 80%, vermelho acima disso. Ao lado de cada barra aparece o tempo até renovar.

## Privacidade

- O Kota não tem servidor, conta, telemetria nem anúncios.
- Os logins são feitos pela ferramenta oficial de cada provedor e ficam onde ela já guarda (por exemplo, `%USERPROFILE%\.claude`).
- Para mostrar o uso, o Kota lê a sessão local dessa ferramenta e consulta apenas o servidor do próprio provedor (`api.anthropic.com`, no caso do Claude).
- A página de contas roda em `localhost` e só aceita pedidos dela mesma.

## Desinstalar

Dê duplo clique em **`desinstalar.cmd`**, que fica na pasta extraída. O Kota é removido e seus logins continuam intactos.

## Perguntas frequentes

**Funciona com planos Team e Enterprise?**
Depende do que o provedor informa para cada plano. Se a conta não mostrar números, abra uma issue com o tipo de plano.

**Gasta meus limites?**
Não. O Kota apenas consulta o uso, a cada 3 minutos, e espera mais se o provedor pedir.

**Por que precisa do PowerShell 7?**
Para continuar leve: o Kota é feito em PowerShell e WPF, que já vêm com o Windows. Um instalador `.exe` está nos planos.

## Roteiro

- [ ] ChatGPT (Codex) e Gemini
- [ ] Atualizar o widget sozinho ao conectar ou desconectar contas
- [ ] Renomear contas na página
- [ ] Instalador `.exe` assinado
- [ ] macOS e Linux

## Estrutura

```
src/
  usage-widget.ps1      widget, bandeja e tamanhos
  accounts-server.ps1   página local de contas (localhost:8765)
  accounts.html
  common.ps1            registro de provedores e utilidades
  providers/
    claude.ps1          contas, login e leitura de uso do Claude
    claude-connect.ps1  login oficial em janela anônima
assets/                 logo e ícone
tools/make-icon.py      gera o ícone a partir do logo
```

**Adicionar um provedor:** crie `src/providers/<id>.ps1` com as funções `Get-<id>Accounts`, `Get-<id>Details`, `Connect-<id>Account`, `Disconnect-<id>Account`, `New-<id>UsageRequest` e `ConvertFrom-<id>Usage`, e marque o provedor como `Ready` em `common.ps1`.

---

<sub>O Kota é um projeto independente, sem vínculo com Anthropic, OpenAI ou Google. Os nomes dos provedores aparecem apenas para indicar compatibilidade.</sub>
