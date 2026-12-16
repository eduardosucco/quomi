<img src="assets/logo.svg" width="64" alt="Logo do Quomi">

# Quomi

Um widget para Windows que mostra quanto você já usou da cota do Claude Code, em todas as suas contas, e quando cada uma renova. Ele fica num canto da tela.

## Instalar

Baixe o [Quomi.cmd](https://github.com/eduardosucco/quomi/releases/latest/download/Quomi.cmd) e dê duplo clique.

Você precisa de Windows 10 ou 11 e do [Claude Code](https://code.claude.com). Se faltar o PowerShell 7, o instalador pergunta se pode instalar. Ele também pergunta se o Quomi deve abrir junto com o Windows.

O arquivo não é assinado, então o Windows pode bloquear na primeira vez. Nesse caso, clique em "Mais informações" e depois em "Executar assim mesmo".

## Conectar uma conta

Clique com o botão direito no widget e abra "Gerenciar contas". Dê um nome à conta, clique em "Adicionar" e entre pela janela anônima que abrir. Cole o código no terminal e reinicie o widget.

Para tirar uma conta, desconecte e depois exclua. A pasta dela vai para a Lixeira. A conta principal não pode ser excluída.

## Usar

Arraste para mover. Um duplo clique esconde o widget, e o ícone perto do relógio traz de volta. Ctrl com a rolagem do mouse muda o tamanho.

O botão direito abre o restante: tamanho, atualização, gerenciamento de contas, desinstalação e, em "Configurações", sempre visível e início com o Windows.

Cada conta tem duas barras, a de 5 horas e a de 7 dias. Elas ficam laranja a partir de 50% e vermelhas a partir de 80%.

## Privacidade

O Quomi não tem servidor, cadastro nem telemetria. O login é feito pelo próprio Claude Code. Para consultar o uso, o Quomi lê a sessão salva no seu computador e a envia somente para a Anthropic.

Essa consulta usa uma interface que a Anthropic não documenta. Ela pode parar de funcionar sem aviso.

ChatGPT e Gemini ainda não são suportados.

## Desenvolvimento

`src` tem o widget, a página de contas e os provedores. `assets` tem a logo. `tools` gera o ícone e o instalador:

```bash
python3 tools/build.py
```

Para um novo provedor, crie `src/providers/<id>.ps1` seguindo o `claude.ps1` e marque `Ready` em `src/common.ps1`.

---

Projeto independente, sem vínculo com Anthropic, OpenAI ou Google.
