# Frequency UI — Design

**Data:** 2026-12-28
**Status:** rascunho para aprovação

## 1. Contexto e intenção

Biblioteca de UI reutilizável em Luau para scripts/hubs do Roblox, chamada **Frequency UI**.
O visual pedido é uma mistura do **WindUI** (sidebar de abas, busca, seções em card, API imperativa)
com as prints do **S7x** (vidro escuro translúcido, cantos arredondados, brackets brancos nos 4 cantos,
barras de acento verticais, pills ativas brancas com texto escuro, toggles arredondados, tipografia
geométrica e layout arejado). A biblioteca precisa ser **profissional, bonita e barata em FPS**.

A entrega é um **arquivo único** `dist/FrequencyUI.lua`, carregável com
`loadstring(game:HttpGet(url))()`, com fallback para ambientes sem executor (PlayerGui), mais um
`examples/DemoHub.luau` que demonstra todos os componentes.

## 2. Objetivos e critérios de sucesso

- **API imperativa simples** (estilo WindUI) com store reativo interno: flags, `Set/Get/OnChanged`,
  callbacks disparados apenas por interação do usuário (`Set` programático não chama `Callback`).
- **Temas:** `Carbon` (escuro, padrão) e `Snow` (claro), escolhidos em `CreateWindow`; acento
  opcional (`Accent = Color3`). Sem troca de tema em runtime no v1.
- **Componentes do v1:** Window (chrome, drag, fit de viewport, toggle key, open/close), Sidebar +
  Tab, busca na sidebar, Section (colapsável, 1 ou 2 colunas), Toggle, Slider, Dropdown
  (single/multi), Input, Keybind, ColorPicker, Button, ProgressBar, Paragraph, Divider, Space,
  Notify, Dialog, OpenButton, persistência opcional de flags/config.
- **Custo de FPS baixo:** janela aberta com o demo completo (≥ 90 elementos) mantém a média de FPS
  em **≥ 95%** do baseline com a UI fechada, medido no cliente real conectado; zero erros no console.
- **Single-file:** `dist/FrequencyUI.lua` autocontido, sem dependências, gerado por
  `tools/build.ps1` a partir de `src/`.
- **Robustez:** `Destroy()` desconecta tudo e destrói instâncias; callbacks protegidos com `pcall`
  + `warn`; nenhum erro de callback derruba a UI; arquivos ausentes/inválidos são ignorados.
- **Testes:** testes unitários em Luau puro (`luau.exe`, sem datatypes do Roblox) para o núcleo;
  smoke/integração no cliente real via MCP Real (console, `dump-visible-ui`, screenshot, FPS).

## 3. Não-objetivos (v1)

- Não é plugin de Studio nem pacote Rojo; não depende de npm/darklua/React/Fusion.
- Não implementa as telas de aplicativo do S7x (servidores, exploits, loja): isso é o papel do
  `DemoHub`.
- Sem minimizar/fullscreen/topbar customizada; titlebar tem apenas o botão fechar.
- Sem layout "Dock" inferior (a navegação do v1 é sidebar).
- Sem troca de tema/acento em runtime, sem KeySystem, Localização, Media
  (Code/Video/Viewport), drag-and-drop, lock de elementos, ícones remotos.
- Sem animações por frame; sem `CanvasGroup`, `UIBlur`, partículas ou imagens de fundo.
- Sem `AllowNone` em Dropdown, sem busca interna no Dropdown, sem textarea (Input é uma linha).

## 4. Restrições

- Luau no cliente Roblox; UI criada em `gethui()` → `CoreGui` (pcall) → `PlayerGui` (fallback).
- `ScreenGui`: `ResetOnSpawn = false`, `ZIndexBehavior = Sibling`, `ScreenInsets =
  CoreUISafeInsets`; janela fechada usa `Visible = false`.
- Código puro (Signal, Util, JSON, Store, State, Config, Theme, Icons) não toca globais do Roblox
  no load, para rodar em `luau.exe`. Testes instalam `tests/lib/Shim.luau` (Color3, typeof, warn).
- Build: PowerShell 5+ (`tools/build.ps1`) e `luau.exe`/`luau-compile.exe` em
  `%LOCALAPPDATA%\Temp\opencode\luau-tools\`. `build/` é ignorado no git; `dist/` é commitado.
- Todo agente pode rodar `tools/build.ps1` e `luau.exe`/`luau-compile.exe`; **apenas o coordenador
  executa no cliente Real** (há um único cliente conectado: Feijao / YANG_FPS).
- Input: mouse e toque obrigatórios; gamepad apenas onde `Activated` cobre (botões). Alvos de toque
  ≥ 28 px de altura nos controles (o layout do hub é desktop-first).

## 5. Abordagens consideradas

- **A — Imperativa simples (estilo Rayfield):** cada elemento cria instâncias e guarda seu estado.
  Rápida de escrever, mas flags/config/busca/OnChanged viram cola entre módulos e duplicam lógica.
- **B — Árvore declarativa (estilo config JSON):** fácil de serializar, porém hostil para
  callbacks, métodos imperativos (`:Set`, `:Refresh`) e para o estilo WindUI.
- **C — Imperativa + store reativo interno (escolhida):** a API que o usuário já conhece
  (`Window:Tab`, `Tab:Section`, `Section:Toggle`, handles com `:Set/:Get/:OnChanged`) sobre um
  `Store` de flags, um `State` por elemento e um mini-`Signal`. Flags, configuração, persistência,
  busca e programação externa passam todos pelo mesmo caminho; callbacks só em interação do usuário.
  Custo: um pouco mais de núcleo (Signal/Store/State/Config) — todos testáveis em Luau puro.
- A foi rejeitada por acoplamento; B por ergonomia. **C é a escolhida**, como já proposto ao usuário.

## 6. Direção visual

As três prints do S7x fornecidas na conversa são a referência de estilo (não fazem parte do
repositório); **os valores e a anatomia escritos nesta seção são a barra acordada e verificável** —
a QA visual (Tasks 18 e 20 do plano) tira screenshots do build e compara com esta seção.

**Anatomia da janela (Carbon):** `Root` sem escala (posição em offset, centralizada ao abrir) →
`Panel` (preenchimento `#0B0C0E` com transparência 0.12, raio 20, `UIStroke` branco 1px a 0.86 de
transparência, `ClipsDescendants`) com `UIScale` para fit de viewport e animação de abrir/fechar
(0.96 → 1.0). Quatro **brackets em L** (2 barras de 2 px, comprimento 14, brancas) ficam fora do
`Panel`, colados nos cantos (−2 px), em um wrapper sem clip — a assinatura visual das prints.
Titlebar de 48 px: logo "equalizador" (4 barras verticais em `Accent`, alturas 6/12/8/14 px),
`Title` (16 Bold), `Version` ("v1.0.0", 12, muted, à direita antes do botão), botão fechar 28×28
(ícone `x`, hover `Control`). `DragArea` transparente cobre o resto da titlebar; botões ficam acima.
Arrastar move o `Root` por offset (mouse e toque), mantendo o `Panel` dentro da área segura da tela.

**Body:** `Sidebar` (208 px) + `ContentArea` (resto). Sidebar: campo de busca (34 px, raio 10,
ícone `search`, placeholder "Search…"), lista de abas (linhas 36 px, raio 10, ícone 16 + título 14
Medium; ativa = fundo `Accent` + texto/ícone `OnAccent`; inativa = texto secundário, hover
`Control`). Quando há busca, a lista de resultados substitui as abas. ContentArea: um
`ScrollingFrame` por aba (só o selecionado visível), fundo transparente, scrollbar 4 px, padding 16,
`AutomaticCanvasSize = Y`, `Content` com `UIListLayout` vertical (padding 10).

**Section:** card branco a 0.94 de transparência, raio 14, padding 10. Header clicável de 30 px com
chevron (`chevron-down` aberto; `chevron-right` fechado) e título 13 Bold. Corpo `UIListLayout`
vertical (padding 6) ou `UIGridLayout` 2 colunas (`CellSize = UDim2.new(0.5, -3, 0, 44)`,
`CellPadding = UDim2.new(0, 6, 0, 6)`) para `Columns = 2` (nesse modo `Desc` não é renderizado).
Colapsar = `body.Visible = false` (sem tween de altura).

**Row (base de todo controle):** `Frame` 56 px (44 px sem `Desc`), fundo `Control` (branco 0.93),
raio 12; barra de acento vertical 3×16 px à esquerda (inset 10 px, `Accent`); `Content` flexível
(título 14 Medium primário, descrição 12 Regular secundária); `Control` à direita com
`AutomaticSize.X` (28 px de altura), padding lateral 10. Título com `TextTruncate = AtEnd`.

**Controles:** Toggle = trilho pill 40×22 (checado `Accent`, deschecado `Track` branco 0.86) +
knob 16 px (`OnAccent` checado, branco 0.25 deschecado), tween de posição 0.12 s; clicar na row
inteira alterna. Slider = grupo de 190×28 (área 140 px + label de valor 44 px), trilho 6 px,
preenchimento `Accent`, knob 14 px `Accent`. Dropdown = pill 170×28 (texto 13 + chevron 14); lista
em popover do overlay. Input = TextBox 170×28, raio 8, fundo `Control`, 13 px. Keybind = pill
110×28. ColorPicker = swatch 28×28 (raio 8, stroke) que abre o popover. Button = row inteira
clicável (`Default`, `Accent`, `Danger`). ProgressBar = título 12 secundário opcional + trilho
6 px `Track` + preenchimento `Accent`. Paragraph = bloco transparente com padding 4, título 14
Medium e descrição 13 Regular com `TextWrapped`/`AutomaticSize` vertical. Divider = linha 1 px
branca a 0.9. Space = espaçador vertical (padrão 4 px).

**Popovers/Dropdowns/ColorPicker:** renderizados em `Window.OverlayFrame` (acima do body, dentro do
`Root`), com fundo `Popover` (`#0F1013` a 0.02), stroke 1 px, raio 12, scrim transparente de
fechamento (clique fora fecha). Dropdown lista com até 200 px de altura, linhas de 34 px (46 px com
`Desc`), seleção marcada com ícone `check` em `Accent`; multi mantém aberto. ColorPicker: quadrado
SV 220×130 (dois `UIGradient`: branco→transparente na horizontal e preto transparente→preto na
vertical), faixa de matiz 220×12 (7 paradas RGB), prévia 22 px, hex editável (TextBox 80 px).
Arrastar dentro do pad/faixa atualiza o valor continuamente.

**Notificações e Dialog:** `Layer` em `ScreenGui` própria (`DisplayOrder = 100`), independente da
janela. Toasts no canto superior direito (largura 300, empilhados, máximo 4; excedentes descartam o
mais antigo), fundo `Popover`, barra de acento 3 px colorida por tipo (Default=`Accent`,
Success/Warning/Error/Info), ícone opcional, título 14 Bold, conteúdo 13 secundário, botão fechar,
auto-dismiss após `Duration` (padrão 4 s; `<= 0` = fixo). Dialog = scrim preto 0.45 em tela cheia +
card 380 px (raio 16, `Popover`), título 16 Bold, conteúdo 13, botões à direita (`Ghost`,
`Accent`, `Danger`); Esc fecha o dialog do topo; diálogos empilham.

**OpenButton:** pill flutuante 44 px (`Popover`, transparência 0.08, stroke, raio pill) com logo
equalizador + título; padrão no canto inferior esquerdo (16 px de margem), arrastável e com clamp
na tela; clique (sem arrastar > 4 px) alterna a janela; visível só com a janela fechada. `OnlyMobile`
mostra só quando `UserInputService.TouchEnabled`.

**Tipografia:** `Font.new("rbxasset://fonts/families/GothamSSm.json", peso)`; Regular para corpo,
Medium para labels, Bold para títulos. Tamanhos: 16/13(Bold), 14, 13, 12.

**Ícones:** conjunto curado de ~60 ícones Lucide (nomes como `house`, `settings`, `search`, `x`,
`chevron-down`, `star`, `sparkles`, `user`, `flag`, `zap`, `sliders-horizontal`, `check`,
`refresh-cw`…) com `rbxassetid://` extraídos de `Footagesus/Icons` (`lucide/dist/Icons.lua`, MIT) e
crédito no arquivo (Lucide ISC). `Icon` aceita nome embutido, `rbxassetid://…` ou URL; nome
desconhecido → sem ícone (nunca erro); `Frequency:RegisterIcons({ nome = "rbxassetid://…" })`
adiciona/sobrescreve. Ícones coloridos por `ImageColor3`.

**Tokens (Theme):** tabela `T` com `Name, Accent, OnAccent, WindowColor/WindowTransparency,
StrokeColor/StrokeTransparency, SurfaceColor/SurfaceTransparency, ControlColor/ControlTransparency,
ControlHoverTransparency, TrackColor/TrackTransparency, PopoverColor/PopoverTransparency,
PopoverStrokeTransparency, TextPrimary(+Transparency), TextSecondary(+Transparency),
TextMuted(+Transparency), Success, Warning, Error, Info, ScrimColor/ScrimTransparency,
RadiusWindow=20, RadiusCard=14, RadiusRow=12, RadiusControl=10, RadiusSmall=8, RadiusPill=999,
FontFamily, TextTitle=16, TextHeading=13, TextLabel=14, TextBody=13, TextSmall=12,
TitlebarHeight=48, SidebarWidth=208, RowHeight=56, RowCompactHeight=44, SectionPadding=10,
SectionGap=10, ElementGap=6, ContentPadding=16, MotionFast=0.12, MotionNormal=0.18`.
`OnAccent` = `Util.contrastColor(Accent)` (luminância > 0.5 → `#0B0C0E`, senão branco).
Carbon: Window `#0B0C0E`/0.12, Surface branco/0.94, Control branco/0.93 (hover 0.89), Track
branco/0.86, Popover `#0F1013`/0.02, textos brancos 0/0.38/0.55, Accent branco.
Snow: Window `#F2F3F5`/0.04, Surface preto/0.955, Control preto/0.94 (hover 0.90), Track
preto/0.85, Popover branco/0, textos `#0B0C0E` 0/0.38/0.55, Accent `#0B0C0E`, OnAccent branco.
Status iguais nos dois: Success `#30D158`, Warning `#FFD60A`, Error `#FF453A`, Info `#0A84FF`.
Scrim preto/0.45.

## 7. Arquitetura

**Fonte e bundle.** `src/Init.lua` é a entrada; módulos usam `require("Pasta.Modulo")`.
`tools/build.ps1 -Mode dist` percorre as dependências a partir de `Init`, reescreve
`require("X")` para `__require("X")`, envolve cada arquivo numa factory e emite
`dist/FrequencyUI.lua` terminando em `return __require("Init")`. `-Mode test` monta
`build/tests.luau` (núcleo + `tests/lib/*` + `tests/*.test.luau`) e roda em `luau.exe`; `-Mode demo`
embute o dist em `examples/DemoHub.luau` (substitui a linha `local Frequency = …`) gerando
`build/DemoHub.luau`; `-Mode smoke` gera `build/Smoke.luau` com `tests/live/Smoke.luau` + dist.
O bundler só resolve `require` estático (literal) — nunca usar require dinâmico.

**Camadas.**
`Core/` puro e testável: `Signal` (pub/sub), `Util`, `JSON`, `Store` (flags), `State` (valor de
um elemento ligado ou não a flag), `Config` (snapshots + arquivo JSON injetado), `Theme`, `Icons`.
`Core/New.lua` (criador de instâncias), `Core/Motion.lua` (TweenService com LowPower),
`Core/Host.lua` (gethui/CoreGui/PlayerGui) são a camada de runtime Roblox.
`UI/`: `Window` (ScreenGui, painel, brackets, titlebar, drag, fit, overlay frame, config
persistente, destroy), `Sidebar`, `Tab`, `Section`, `Search`, `OpenButton`, `Overlay` (popovers),
`Row` (linha base).
`Components/`: um arquivo por elemento, cada um retorna `function(ctx, config) -> Handle`;
`Components/Init.lua` agrega o mapa `{ Button = …, Toggle = …, … }`.
`Overlays/`: `Layer` (ScreenGui global), `Notify`, `Dialog`.

**Contexto (`ctx`).** `{ Window, Theme, Store, Motion, LowPower }`; `Row.new(ctx, config)` e todo
componente recebem esse `ctx`. `Section` é `{ Window, Tab, Body, Columns, Entries, … }` e chama
`Components.Init[name](ctx, config)`, parenteia `handle.Instance` no corpo e registra a entrada de
busca em `Window:_AddSearchEntry({Title, Tab, Section, Element})` quando `config.Title` existe.

**Reatividade.** `Store:Set(flag, value)` compara com `Util.deepEqual`, ignora valores iguais,
notifica `OnFlag(flag)` e `OnChanged`. `State.new(store, flag, default)` usa o valor do store se já
existir (flags carregadas de `Folder`), senão grava o default; `State:Set(value)` retorna se mudou;
`State:OnChanged(fn)` observa mudanças (inclusive `Window:SetFlag`, `LoadConfig` e `handle:Set`).
Componentes: interação do usuário → `State:Set` → se mudou e `config.Callback` existe,
`Util.safeCall(Callback, value)`. `handle:Set` → `State:Set` sem callback. Sem loops, sem polling.

**Overlay.** `Overlay.new(window)` gerido em `Window.Overlay`; `Overlay:Open{Anchor, Width,
Content, OnClose}` fecha o anterior, cria scrim clicável e posiciona o conteúdo abaixo (ou acima)
do `Anchor` em coordenadas locais do `Root` (dividindo pelo `UIScale.Scale`). Reposiciona quando
`Anchor.AbsolutePosition/AbsoluteSize` ou a posição do `Root` mudam (drag/scroll); fecha em clique
fora, `Window:Close`, troca de aba, colapso de seção e `Destroy`. `Overlay:Close()` fecha o atual.

**Persistência.** `Config.new{folder, read, write}`; arquivo `Frequency/<Folder>.json` com
`{version = 1, flags = {...}, configs = {[nome] = {...}}}`. `Color3` é codificado como
`{__type = "Color3", r, g, b}` (0..1) e decodificado com `Color3.new`. O `Window` injeta
`read`/`write` baseados em `readfile`/`writefile` quando existirem (tudo em pcall; ausência de
fs = só memória). Com `Folder`, flags persistidas são carregadas antes dos elementos existirem;
mudanças no store agendam `Persist` com debounce de 0.4 s. `SaveConfig/LoadConfig/DeleteConfig`
agem sobre snapshots; `LoadConfig` faz merge no store (atualiza visuais, não chama callbacks).

**Erros e limpeza.** `Util.safeCall(fn, ...)` = pcall + `warn("[Frequency] …")`. Toda conexão
criada (sinais, `UIS.InputBegan/Changed/Ended`, `GetPropertyChangedSignal`, tweens) é guardada e
desconectada em `Destroy()`; `Destroy` de seção remove suas entradas de busca; `Window:Destroy`
destrói `ScreenGui`, `OpenButton`, overlay e store. `Frequency:Destroy()` destrói janelas, toasts,
dialogs e o `Layer`.

## 8. API pública

```lua
local Frequency = loadstring(game:HttpGet(DIST_URL))()
Frequency.Version            -- "1.0.0"
Frequency:RegisterIcons({ pump = "rbxassetid://123" })
local window = Frequency:CreateWindow({
    Title = "Frequency", Version = "v1.0.0", Icon = nil,
    Theme = "Carbon",          -- "Carbon" | "Snow"
    Accent = nil,              -- Color3 opcional
    Size = UDim2.fromOffset(760, 520),
    ToggleKey = Enum.KeyCode.RightShift,   -- false desliga
    OpenButton = true,         -- false | true | { Title = "Frequency", OnlyMobile = false }
    Folder = nil,              -- string: persiste em Frequency/<Folder>.json
    LowPower = false,
})
local tab = window:Tab({ Title = "Home", Icon = "house" })
local section = tab:Section({ Title = "Visuals", Opened = true, Columns = 1 })
local toggle = section:Toggle({ Title = "ESP", Desc = "Highlights players", Default = false,
    Flag = "esp", Callback = function(v) end })
toggle:Set(true); toggle:Get(); local conn = toggle:OnChanged(function(v) end); toggle:Destroy()

window:Open(); window:Close(); window:Toggle(); window:IsOpen()
window:SelectTab(1); window:SetToggleKey(Enum.KeyCode.RightShift)
window:GetFlag("esp"); window:SetFlag("esp", false)
window:SaveConfig("pvp"); window:LoadConfig("pvp"); window:ListConfigs(); window:DeleteConfig("pvp")
window:OnOpen(fn); window:OnClose(fn); window:OnDestroy(fn); window:Destroy()

local toast = Frequency:Notify({ Title = "Ready", Content = "Loaded", Icon = "check",
    Type = "Success", Duration = 4 })       -- toast:Dismiss()
local dialog = Frequency:Dialog({ Title = "Confirm?", Content = "Reload?",
    Buttons = { { Title = "Cancel", Variant = "Ghost" },
                { Title = "Reload", Variant = "Accent", Callback = function() end } } }) -- dialog:Close()
Frequency:Destroy()
```

**Elementos de `Section` e handles.** Todos retornam handle com `Instance`, `Destroy()`;
interativos também têm `Get()`, `Set(valor)`, `OnChanged(fn) -> Connection`.
- `Button{Title, Desc?, Variant="Default"|"Accent"|"Danger", Callback}` (sem estado; sem ícone na linha no v1).
- `Toggle{Title, Desc?, Default=false, Flag?, Callback}` — `Set(bool)`.
- `Slider{Title, Desc?, Min=0, Max=100, Default=Min, Step=1, Suffix="", Flag?, Callback}`.
- `Dropdown{Title, Desc?, Values, Default?, Multi=false, Flag?, Callback}` — `Values` strings ou
  `{Title, Desc?, Icon?, Value?}`; `Set/Select`, `Refresh(values)`; single → string, multi → array.
- `Input{Title, Desc?, Default="", Placeholder="", Flag?, Callback}` — commit em `FocusLost`.
- `Keybind{Title, Desc?, Default?, Flag?, Callback}` — string do KeyCode ou nil; captura no
  clique, Esc cancela, Backspace/Delete limpa; `Window.CapturingKey` bloqueia o toggle key.
- `ColorPicker{Title, Desc?, Default=Color3, Flag?, Callback}` — popover; valor `Color3`.
- `ProgressBar{Title?, Value=0, Max=100}` — `Set(v)`, `Get()`, `SetMax(max)`.
- `Paragraph{Title?, Desc?}`; `Divider{}`; `Space{Size=4}`.
- Flags: `Flag` opcional; sem Flag o estado é local. `LoadConfig`/`SetFlag` atualizam visuais.

**Persistência por elemento:** valores devem ser serializáveis (boolean, number, string, tabelas
de strings, Color3); funções/Instances não são suportadas em flags.

## 9. Orçamento de performance

- Zero `RenderStepped`/`Heartbeat`/`Stepped`; tudo por eventos e tweens (0.12–0.18 s) e apenas em
  interação/abertura; `LowPower` aplica mudanças sem tween.
- Abas não selecionadas: `Page.Visible = false` (nunca recriar); janela fechada: `ScreenGui`
  permanece, `Root.Visible = false` e overlay fechado.
- Por linha: `Frame` + barra + 2 labels + 1 controle + 1 `UIStroke` no máximo; sem gradientes
  (exceto ColorPicker) e sem `CanvasGroup`/`UIBlur`.
- Busca: só no evento de texto; lista de resultados com pool de até 40 linhas; dropdown recria a
  lista só ao abrir/atualizar (`Refresh`), com rolagem nativa.
- Tween único por interação; nada de atualizar propriedades por frame.
- Alvo: ≥ 90 elementos no demo; FPS médio aberto ≥ 95% do baseline fechado; memória de instâncias
  do ScreenGui do demo ≤ ~1200 instâncias; bundle ≤ 150 KB.

## 10. Testes e verificação

- **Unitários (luau.exe):** `tools/build.ps1 -Mode test` + `luau.exe build/tests.luau` → imprime
  "N passed, 0 failed". Cobrem Signal, Util, JSON, Store, State, Config (fs fake + Color3 via
  shim), Theme (tokens Carbon/Snow/acento), Icons (nomes/IDs/formato/resolve).
- **Sintaxe:** `luau-compile.exe --binary <arquivo>` em todo `.lua`/`.luau` tocado.
- **Smoke live (Real MCP, coordenador):** `build/Smoke.luau` via `execute-file` cria janela + todos
  os componentes, exercita Set/Get/OnChanged/flags/config/Destroy e imprime "SMOKE OK" sem erros
  no console (`get-console-output`).
- **Demo visual (Real MCP, coordenador):** `build/DemoHub.luau` via `live-reload` com label
  estável (`FrequencyDemo`); screenshots (`screenshot-window`), árvore (`dump-visible-ui`),
  interação programática via `eval`, console limpo. Cleanup em `STATE.onCleanup` destruindo a UI.
- **Performance (Real MCP):** medir intervalo médio de frames com UI fechada e aberta (demo com
  ≥ 90 elementos, ~2 s cada), comparar; alvo ≥ 95%.
- **Revisão:** `code-reviewer` no diff final (correção, leaks, performance, segurança de inputs),
  correções e re-execução dos testes.

## 11. Decisões minhas (calls) para o usuário conferir

- Nome/versão: `Frequency`, `Version = "1.0.0"`, `dist/FrequencyUI.lua` (URL real do raw fica como
  placeholder até o usuário publicar o repo).
- Janela inicia fechada; `OpenButton` habilitado por padrão; primeira aba criada é selecionada.
- Sem minimizar/fullscreen/Dock; titlebar só com fechar. Tema/acento fixos na criação.
- Drag manual na titlebar (clamp na tela) em vez de `UIDragDetector` — evita conflito com controles
  e funciona em toque; `Draggable` depreciado não é usado.
- Ícones Lucide embutidos via asset IDs do pacote `Footagesus/Icons` (MIT/Lucide ISC) + ícone
  desconhecido omitido silenciosamente.
- Persistência em um único JSON `Frequency/<Folder>.json`, debounce 0.4 s, sem fs = memória.
- Flags não aceitam funções/Instances; Color3 serializa como `{__type="Color3"}`.
- Sem `Locked`/KeySystem/busca interna em dropdown no v1.

## 12. Riscos e mitigações

- IDs de ícones quebrados em runtime → QA live confere os ícones usados no demo; `resolve` nunca
  lança erro; troca de IDs é um one-liner em `Icons.lua`.
- Posicionamento de popover com scroll/scale → listener em `AbsolutePosition` + fechamento em
  mudanças de visibilidade; teste live de dropdown/colorpicker dentro de scroll.
- `readfile`/`writefile` ausentes/errando em algum executor → adapter em pcall; opera em memória.
- VM do cliente wedga com `GetDescendants()` ilimitado → QA usa `dump-visible-ui`/
  `get-descendants-tree`, nunca `GetDescendants()` no jogo inteiro.
- Interface divergente entre agentes paralelos → contratos deste design + blocos **Interfaces**
  do plano; integração só começa depois de todas as tarefas da fase verdes.

## 13. Fora do v1 (backlog embrionário)

Dock inferior estilo S7x; troca de tema/acento em runtime; `Locked` por elemento; KeySystem;
busca dentro do Dropdown; Input `Textarea`; ícones via URL remota; Minimizar; temas customizados
do usuário (`Frequency.Themes.register`).

