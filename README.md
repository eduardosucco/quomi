<img src="assets/logo.svg" width="80" alt="Logo do Quomi">

# Quomi

**Quanto ainda dá para usar das suas IAs, sem abrir nenhuma delas.**

Um widget pequeno no canto da tela do Windows que mostra a cota de cada conta de Claude, ChatGPT e Gemini, e quanto falta para renovar.

[**Baixar o Quomi**](https://github.com/eduardosucco/quomi/releases/latest/download/Quomi-Setup.exe) · Windows 10 e 11 · grátis

---

## Por que eu fiz

Eu uso duas contas do Claude, uma da empresa e uma pessoal. Para saber quanto restava de cada uma, tinha que abrir o site, trocar de conta e repetir isso várias vezes por dia.

Procurei algo pronto. A maioria das ferramentas era para Mac ou mostrava um provedor só. Nenhuma juntava várias contas de provedores diferentes num lugar só, do jeito simples que eu queria.

Então fiz a minha, conversando com IA do começo ao fim. Começou como um script colado no PowerShell e virou o Quomi.

## O que ele faz

| | |
|---|---|
| **Várias contas, vários provedores** | Empresa e pessoal, Claude e ChatGPT, na mesma janelinha |
| **Cota real** | Os números vêm do provedor, não de estimativa por tokens |
| **Contagem até a renovação** | Você sabe se vale esperar ou trocar de conta |
| **Cores que avisam** | Verde até 50%, laranja até 80%, vermelho depois disso |
| **Login em janela anônima** | Conecta uma conta nova sem misturar com a que já está aberta no navegador |
| **Gerenciador de contas** | Conecta, desconecta e exclui contas numa página local |
| **Discreto** | Semitransparente, arrastável, do tamanho que você quiser, e some com um duplo clique |
| **Instalação expressa** | Um instalador, um duplo clique, nada para configurar |

## Provedores

| Provedor | O que precisa estar instalado | Contas | Situação |
|---|---|---|---|
| Claude | [Claude Code](https://code.claude.com) | Várias | Funciona |
| ChatGPT | [Codex CLI](https://github.com/openai/codex) | Várias | Em teste |
| Gemini | [Antigravity CLI](https://antigravity.google/docs/getting-started?tab=cli) | Uma | Experimental, desligado por padrão |

## Como começar

1. Baixe o [`Quomi-Setup.exe`](https://github.com/eduardosucco/quomi/releases/latest/download/Quomi-Setup.exe) e dê duplo clique.
2. Clique com o botão direito no widget e abra **Gerenciar contas**.
3. Escolha o provedor, dê um nome à conta e entre pela janela anônima que abrir.

Se faltar o PowerShell 7, o instalador oferece instalar. Para remover, use "Aplicativos instalados" do Windows ou o menu do widget. O instalador ainda não é assinado, então o Windows pode pedir confirmação: clique em "Mais informações" e em "Executar assim mesmo".

## Atalhos

| Para | Faça |
|---|---|
| Mover | Arraste |
| Esconder ou mostrar | Duplo clique no widget ou no ícone perto do relógio |
| Mudar o tamanho | Ctrl com a rolagem do mouse |
| Fixar por cima das janelas | Botão direito > Configurações > Sempre visível |
| Abrir com o Windows | Botão direito > Configurações > Iniciar com o Windows |
| Desinstalar | Botão direito > Desinstalar |

## Privacidade

O Quomi roda só no seu computador. Não tem servidor, cadastro, anúncio nem telemetria, e o login é sempre feito pela ferramenta oficial de cada provedor.

O que ele lê, para ficar claro:

- **Claude:** usa a cota que o próprio Claude Code informa à sua statusline, nos planos Pro, Max e Ultra. O Quomi configura isso sozinho e mantém a statusline que você já tinha. Os números se atualizam enquanto você usa o Claude Code.
- **ChatGPT:** pergunta a cota ao Codex CLI oficial instalado no seu computador.
- **Opções experimentais:** a leitura direta do Claude, para planos como o Team, e o Gemini vêm desligados. Antes de ativar, o Quomi explica o risco: os termos da Anthropic e do Google não permitem esse uso por apps de terceiros.

## Próximos passos

- Alerta quando uma conta chegar perto do limite
- Previsão de quando a cota acaba no ritmo atual
- Instalação pelo `winget` e instalador assinado
- Versão em inglês

Ideias e problemas são bem-vindos nas [issues](https://github.com/eduardosucco/quomi/issues).

## Para quem quer mexer no código

PowerShell 7 com WPF, sem dependências externas.

| Pasta | Conteúdo |
|---|---|
| `src` | Widget, gerenciador de contas e um arquivo por provedor |
| `assets` | Logo e ícone |
| `tools` | Geração do ícone, do instalador e dos manifestos do winget |

Para gerar o instalador é preciso o [NSIS](https://nsis.sourceforge.io).

```bash
python3 tools/build.py
```

Para adicionar um provedor, crie `src/providers/<id>.ps1` seguindo o `codex.ps1` e registre em `src/common.ps1`.

---

Feito por [Eduardo Succo](https://github.com/eduardosucco), engenheiro de dados que resolve com código os problemas que encontra no dia a dia.

Licença MIT. Projeto independente, sem vínculo com Anthropic, OpenAI ou Google. Claude, ChatGPT e Gemini são marcas dos seus donos.
