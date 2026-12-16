<p align="center">
  <img src="assets/logo.svg" width="96" alt="Quomi">
</p>

<h1 align="center">Quomi</h1>

<p align="center">
  <b>Medição da sua cota de IA, num relance.</b><br>
  <sub><i>Quomi</i> vem de <b>quo</b>ta + <b>mi</b> (medição).</sub><br>
  Um widget leve para Windows que mostra quanto ainda resta em cada conta de IA, e quando ela renova.
</p>

<p align="center">
  <a href="https://github.com/eduardosucco/quomi/releases/latest"><b>⬇ Baixar a última versão</b></a>
</p>

---

## Por que existe

Quem usa várias IAs, ou várias contas da mesma IA, descobre o limite do pior jeito: no meio da tarefa. O Quomi fica no canto da tela e responde, sem abrir nada, a pergunta *"em qual conta eu ainda tenho fôlego?"*.

- **Rápido:** os números aparecem no canto da tela, sem abrir site nem terminal.
- **Leve:** alguns scripts nativos do Windows, sem Electron, sem servidor e sem conta no Quomi.
- **Discreto:** fica semitransparente, some com um clique e reaparece pela bandeja.
- **Local:** seus logins nunca saem do seu computador.

## Provedores

| Provedor | Status | Limites exibidos |
|---|---|---|
| Claude (Claude Code) | ✅ Disponível | sessão de 5h e semana |
| ChatGPT (Codex) | 🔜 Em breve | — |
| Gemini (Gemini CLI) | 🔜 Em breve | — |

Quer outro? [Abra uma issue](https://github.com/eduardosucco/quomi/issues).

## Instalação

1. Baixe o **[`Quomi.cmd`](https://github.com/eduardosucco/quomi/releases/latest/download/Quomi.cmd)**.
2. Dê duplo clique nele.

Pronto: o Quomi abre no canto inferior direito, ganha um atalho na área de trabalho. O instalador pergunta se ele deve iniciar com o Windows. Para atualizar, baixe a versão nova e rode de novo.

**Requisitos:** Windows 10 ou 11 e a ferramenta oficial de cada provedor (por exemplo, o [Claude Code](https://code.claude.com)). Se faltar o PowerShell 7, o instalador pergunta se pode instalá-lo.

> Como o arquivo ainda não é assinado, o Windows pode mostrar "O Windows protegeu o computador". Clique em **Mais informações → Executar assim mesmo**.

## Conectar contas

Botão direito no widget → **Gerenciar contas**. A página abre no seu navegador, só no seu computador.

1. Escolha o provedor e dê um nome à conta (ex.: `trabalho`, `pessoal`).
2. Clique em **Adicionar**: o login oficial do provedor abre numa **janela anônima**, para não misturar com a conta já aberta no navegador.
3. Cole o código exibido na janela do terminal que abriu.
4. Clique em **Atualizar** na página e reinicie o widget.

Para remover uma conta, use **Desconectar** e depois **Excluir**: a pasta da conta vai para a Lixeira. A conta principal não pode ser excluída.

## Usar

| Quero... | Faça |
|---|---|
| Mover | Arraste o widget |
| Ocultar ou mostrar | Duplo clique no widget, ou clique no ícone da bandeja |
| Mudar o tamanho | `Ctrl` + rolagem do mouse, ou botão direito → **Tamanho** |
| Fixar por cima das janelas | Botão direito → **Configurações → Sempre visível** |
| Ligar ou desligar o início com o Windows | Botão direito → **Configurações → Iniciar com o Windows** |
| Atualizar agora | Botão direito → **Atualizar agora** |

As barras mudam de cor conforme o uso: verde até 50%, laranja até 80%, vermelho acima disso. Ao lado de cada barra aparece o tempo até renovar.

## Privacidade

- O Quomi não tem servidor, conta, telemetria nem anúncios.
- Os logins são feitos pela ferramenta oficial de cada provedor e ficam onde ela já guarda (por exemplo, `%USERPROFILE%\.claude`).
- Para mostrar o uso, o Quomi lê a sessão local dessa ferramenta e consulta apenas o servidor do próprio provedor (`api.anthropic.com`, no caso do Claude).
- A página de contas roda em `localhost` e só aceita pedidos dela mesma.

## Desinstalar

Botão direito no widget ou no ícone da bandeja → **Desinstalar**. Seus logins continuam intactos.

## Perguntas frequentes

**Funciona com planos Team e Enterprise?**
Depende do que o provedor informa para cada plano. Se a conta não mostrar números, abra uma issue com o tipo de plano.

**Gasta meus limites?**
Não. O Quomi apenas consulta o uso, a cada 3 minutos, e espera mais se o provedor pedir.

**Por que precisa do PowerShell 7?**
Para continuar leve: o Quomi é feito em PowerShell e WPF, que já vêm com o Windows. Um instalador `.exe` está nos planos.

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
tools/
  build.py              gera o instalador release/Quomi.cmd
  installer.cmd         modelo do instalador
  make-icon.py          gera o ícone
```

**Adicionar um provedor:** crie `src/providers/<id>.ps1` com as funções `Get-<id>Accounts`, `Get-<id>Details`, `Connect-<id>Account`, `Disconnect-<id>Account`, `Remove-<id>Account`, `New-<id>UsageRequest` e `ConvertFrom-<id>Usage`, e marque o provedor como `Ready` em `common.ps1`.

---

<sub>O Quomi é um projeto independente, sem vínculo com Anthropic, OpenAI ou Google. Os nomes dos provedores aparecem apenas para indicar compatibilidade.</sub>
