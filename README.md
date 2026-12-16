<p align="center">
  <img src="assets/logo.svg" width="88" alt="Quomi">
</p>

<h1 align="center">Quomi</h1>

<p align="center">
  <b>Sua cota de IA, sempre à vista.</b><br>
  Widget para Windows que mostra o uso de cada conta e quando ele renova.
</p>

<p align="center">
  <a href="https://github.com/eduardosucco/quomi/releases/latest/download/Quomi.cmd"><b>⬇ Baixar Quomi.cmd</b></a>
</p>

## Instalar

1. Baixe o `Quomi.cmd`.
2. Dê duplo clique.

Requer Windows 10 ou 11 e o [Claude Code](https://code.claude.com). O PowerShell 7 é instalado se faltar, com sua confirmação.

Se o Windows bloquear o arquivo: **Mais informações → Executar assim mesmo**.

## Conectar uma conta

1. Botão direito no widget → **Gerenciar contas**.
2. Informe um nome e clique em **Adicionar**.
3. Entre na janela anônima que abrir.
4. Cole o código no terminal.
5. Reinicie o widget.

Para remover: **Desconectar** → **Excluir**. A conta principal não pode ser excluída.

## Usar

| Ação | Como |
|---|---|
| Mover | Arrastar |
| Ocultar ou mostrar | Duplo clique, ou clique no ícone da bandeja |
| Redimensionar | `Ctrl` + rolagem, ou botão direito → **Tamanho** |
| Sempre visível | Botão direito → **Configurações** |
| Iniciar com o Windows | Botão direito → **Configurações** |
| Atualizar | Botão direito → **Atualizar agora** |
| Desinstalar | Botão direito → **Desinstalar** |

**Barras:** verde até 49%, laranja de 50% a 79%, vermelho a partir de 80%.

## Compatibilidade

| Provedor | Status |
|---|---|
| Claude (5h e semana) | Disponível |
| ChatGPT | Em breve |
| Gemini | Em breve |

## Privacidade

- Sem servidor próprio, cadastro ou telemetria.
- O login é feito pela ferramenta oficial do provedor.
- O Quomi lê a sessão local e a envia somente ao próprio provedor.
- A página de contas funciona apenas no seu computador.

A consulta de uso utiliza uma interface não documentada do provedor e pode parar de funcionar sem aviso.

## Desenvolvimento

```
src/        widget, página de contas e provedores
assets/     logo e ícone
tools/      geração do ícone e do instalador
```

```bash
python3 tools/build.py    # gera release/Quomi.cmd
```

Novo provedor: criar `src/providers/<id>.ps1` seguindo `claude.ps1` e marcar `Ready` em `src/common.ps1`.

---

<sub>Projeto independente, sem vínculo com Anthropic, OpenAI ou Google.</sub>
