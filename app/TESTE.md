# Quomi multiplataforma: guia de teste

O Quomi mostra num widget quanto da cota do Claude, do ChatGPT e do Gemini você já usou. Esta é a primeira versão para macOS e Linux; no Windows ele já existia. Ela ainda não é assinada, então o sistema vai pedir confirmação na primeira abertura.

## Antes de começar

O Quomi lê a cota pelas ferramentas de linha de comando de cada serviço. Instale pelo menos uma e faça login nela:

| Serviço | Ferramenta | Como instalar |
|---|---|---|
| Claude (Pro/Max) | Claude Code (`claude`) | https://code.claude.com/docs/en/setup |
| ChatGPT (Plus/Pro) | Codex CLI (`codex`) | https://developers.openai.com/codex/cli |
| Gemini | Antigravity CLI (`agy`) | https://antigravity.google/docs/cli/install |

## Instalar

### Windows 10 e 11
1. Baixe o `Quomi.zip`, abra e dê duplo clique no **Quomi.cmd**. Não precisa extrair.
2. Se o Windows pedir confirmação, clique em **Mais informações** e em **Executar assim mesmo**.
3. O ícone do Quomi aparece na bandeja, perto do relógio.

### macOS (Intel e Apple Silicon)
1. Baixe `Quomi.dmg`, abra e arraste o Quomi para **Aplicativos**.
2. Na primeira abertura o macOS bloqueia. Abra **Ajustes do Sistema > Privacidade e Segurança**, role até o aviso do Quomi e clique em **Abrir Mesmo Assim**.
   - Se aparecer "o app está danificado", rode no Terminal: `xattr -dr com.apple.quarantine /Applications/Quomi.app`
3. O Quomi fica na barra de menus, no alto da tela, sem ícone no Dock.
4. Para ler o Claude, o macOS pode pedir acesso ao item "Claude Code-credentials" do Keychain. Clique em **Sempre Permitir**.

### Linux
- **Ubuntu, Mint, Debian:** baixe o `.deb` e instale com `sudo apt install ./Quomi.deb`.
- **Outras distros:** baixe o `.AppImage`, rode `chmod +x Quomi.AppImage` e abra.
- **GNOME:** o ícone na bandeja só aparece com a extensão "AppIndicator and KStatusNotifierItem Support".
- **Wayland:** a posição do widget e a opção "Sempre visível" podem não funcionar. No X11 funcionam.

## O que testar

1. **Primeira abertura:** sem nenhuma conta conectada, as Configurações abrem sozinhas.
2. **Conectar:** em **Contas > Adicionar conta**, escolha o serviço, dê um nome (ex.: `pessoal`) e clique em **Adicionar**. Abre um terminal com o login. Conclua o login no navegador. Em até alguns segundos a conta deve aparecer como conectada.
3. **Widget:** aparece no canto inferior direito com uma barra por limite (5h, 7d etc.), a porcentagem usada e o tempo até zerar.
   - Arraste para mudar de lugar. Ele lembra a posição.
   - Clique duplo esconde. O ícone da bandeja ou da barra de menus mostra de novo.
   - Botão direito abre o menu.
   - Ctrl + roda do mouse muda o tamanho.
4. **Aparência:** troque tema, transparência e tamanho. O widget deve mudar na hora.
5. **Atualização:** mude o intervalo e use **Atualizar agora**.
6. **Comportamento:** ligue "Iniciar com o sistema", reinicie o computador e veja se o Quomi abre.
7. **Renomear, Reconectar, Desconectar e Excluir** numa conta.

## Limites conhecidos

- **Claude:** se a conta ficar horas sem uso no Claude Code, o login vence e o widget mostra "Login vencido". Use essa conta no Claude Code ou clique em **Reconectar**.
- **Gemini:** uma conta só, e o formato da cota ainda é experimental.
- **Transparência no Linux:** precisa de compositor de janelas. Sem ele, o fundo do widget fica sólido.

## Como reportar

Mande para o Eduardo:
- sistema e versão (ex.: macOS 15.2, Ubuntu 24.04, Windows 11);
- o que você fez, o que esperava e o que aconteceu;
- print do widget e das Configurações.

Não mande prints que mostrem tokens ou o conteúdo de arquivos de credenciais.
