# Frequency UI — Referência da API

Versão da biblioteca: **1.0.0** (`Frequency.Version`).
Documentação em português; os textos internos da interface (placeholders como `Search…`, `Select…`, `No results`, `Press a key…`, `None`) são em inglês.

## Índice

- [Convenções](#convenções)
- [Frequency](#frequency)
- [Window](#window)
- [Tab](#tab)
- [Section](#section)
- [Componentes](#componentes)
  - [Button](#button) · [Toggle](#toggle) · [Slider](#slider) · [Dropdown](#dropdown) · [Input](#input) · [Keybind](#keybind) · [ColorPicker](#colorpicker) · [ProgressBar](#progressbar) · [Paragraph](#paragraph) · [Divider](#divider) · [Space](#space)
- [Notify](#notify)
- [Dialog](#dialog)
- [Overlay (window.Overlay)](#overlay-windowoverlay)
- [Ícones](#ícones)
- [Temas e tokens](#temas-e-tokens)
- [Persistência e formato do arquivo](#persistência-e-formato-do-arquivo)

---

## Convenções

### Estilo de chamada

- **`Frequency` (tabela de entrada), Window, Tab, Section, Overlay e OpenButton** usam **dois-pontos**; `Frequency` também aceita **ponto**, para quem trata o retorno de `loadstring(...)()` como um módulo:

  ```lua
  Frequency:CreateWindow({ Title = "Meu Hub" })
  Frequency.CreateWindow({ Title = "Meu Hub" }) -- equivalente
  window:Open()
  local tab = window:Tab({ Title = "Home" })
  local section = tab:Section({ Title = "Visuals" })
  window.Overlay:Close()
  window.OpenButton:SetVisible(false) -- nil quando OpenButton = false
  ```

- **Handles de componentes** (retornados pelas fábricas da `Section` e por `Notify`/`Dialog`/`Overlay:Open`) aceitam **ponto ou dois-pontos** em todos os métodos:

  ```lua
  toggle.Set(true)          -- forma recomendada
  toggle:Set(true)          -- equivalente
  local value = toggle.Get()
  local conn = toggle.OnChanged(function(v) print(v) end)
  toggle.Destroy()
  ```

  O mesmo vale para `toast.Dismiss()` / `toast:Dismiss()`, `dialog.Close()` / `dialog:Close()` e os handles de popover (`handle.Close()`). `Window`, `Tab`, `Section`, `Overlay` e `OpenButton` continuam métodos de dois-pontos.

### Mapa rápido de métodos

| Objeto | Métodos |
| --- | --- |
| `Frequency` | `CreateWindow(config?)`, `Notify(config)`, `Dialog(config)`, `RegisterIcons(map)`, `Destroy()` |
| `Window` | `Open()`, `Close()`, `Toggle()`, `IsOpen()`, `Tab(config)`, `SelectTab(tabOrIndex)`, `SetToggleKey(key)`, `GetFlag(name)`, `SetFlag(name, value)`, `OnFlag(name, fn)`, `SaveConfig(name)`, `LoadConfig(name)`, `ListConfigs()`, `DeleteConfig(name)`, `OnOpen(fn)`, `OnClose(fn)`, `OnDestroy(fn)`, `Destroy()` |
| `Tab` | `Section(config)`, `Select()`, `Destroy()` |
| `Section` | `SetOpen(open)`, `IsOpen()`, `Destroy()`, `Button(config)`, `Toggle(config)`, `Slider(config)`, `Dropdown(config)`, `Input(config)`, `Keybind(config)`, `ColorPicker(config)`, `ProgressBar(config)`, `Paragraph(config)`, `Divider(config?)`, `Space(config?)` |
| `window.Overlay` | `Open(opts)`, `Close()`, `IsOpen()`, `Destroy()` |
| `window.OpenButton` | `SetVisible(visible)`, `Destroy()` |
| Handle de componente | `Instance`, `Destroy()`, e nos interativos `Get()`, `Set(value)`, `OnChanged(fn)` (`ProgressBar` não tem `OnChanged`) |
| `Notify` / `Dialog` / popover | `Instance`, `Dismiss()` (toast), `Close()` (diálogo/popover) |

### Regra de callbacks

- **Interação do usuário** → `State:Set(valor)` → se o estado **mudou** e `config.Callback` existe, `Callback(valor)` é chamado.
- **Programático nunca chama `Callback`**: `handle.Set(v)`, `window:SetFlag(...)`, `window:LoadConfig(...)` e `dropdown.Refresh(...)` atualizam o estado e os visuais, mas **não** disparam `Callback`.
- Exceções sem estado: `Button.Callback` e o `Callback` de cada botão de `Dialog` disparam em todo clique (o botão não tem estado).
- `handle.OnChanged(fn)` e `window:OnFlag(name, fn)` disparam em **qualquer** mudança real de valor — inclusive programática (`Set`, `SetFlag`, `LoadConfig`) — e **não** disparam quando o novo valor é deep-equal ao atual (inclusive tabelas e `Color3`).
- Todos os callbacks e listeners rodam dentro de `pcall` + `warn("[Frequency] ...")`; um erro no seu callback nunca derruba a UI.

### Conexões

`handle.OnChanged(fn)`, `window:OnFlag(name, fn)`, `window:OnOpen(fn)`, `window:OnClose(fn)` e `window:OnDestroy(fn)` retornam uma conexão:

```lua
local conn = toggle.OnChanged(function(value, oldValue) end)
conn.Connected   -- boolean
conn.Disconnect()
```

### Flags e estado

- `Flag` é opcional em Toggle, Slider, Dropdown, Input, Keybind e ColorPicker.
- **Com `Flag`**: o valor vive no store da janela (`window.Store`). Se a flag já existir (por exemplo, carregada do arquivo via `Folder` ou definida antes com `SetFlag`), o elemento usa esse valor em vez de `Default`; caso contrário grava `Default` no store. `handle.Set`, `SetFlag` e `LoadConfig` mantêm o visual sincronizado, e elementos que compartilham a mesma `Flag` ficam sincronizados entre si.
- **Sem `Flag`**: o estado é local ao elemento (`GetFlag` não o enxerga).
- Valores de flag devem ser serializáveis: `boolean`, `number` finito, `string`, `Color3` e tabelas (arrays/mapas) desses valores. Funções e Instances não são suportadas (falham na serialização — veja [Persistência](#persistência-e-formato-do-arquivo)).
- Dados inválidos no arquivo são descartados no carregamento (o elemento usa o `Default`; veja [Tolerância a dados inválidos](#tolerância-a-dados-inválidos)). Valores de tipo inesperado em flags não derrubam a UI: cada componente valida/coage o valor (Toggle usa `not not`, Slider ignora não-números, ColorPicker exige `Color3`, Input/Keybind convertem). O Dropdown valida contra `Values` em `Set`/`Select`/`Refresh`/`Default`; porém, um valor que já esteja no store (carregado do arquivo ou definido com `SetFlag`) é adotado como está por `State.new`, então `Get()` pode retornar um valor fora de `Values` (no modo único o rótulo mostra `"Select…"` quando o valor não está em `Values`; no multi, a contagem). Limpar uma flag (por exemplo, um Keybind para `nil`) grava um marcador interno `Nil` no snapshot, de modo que o valor limpo continua `nil` após `LoadConfig`/recarregamento.

### Erros e limpeza

- Todo `Destroy()` é idempotente e desconecta sinais, tweens e listeners que criou.
- Destruir uma janela, seção ou elemento com popover, captura de tecla ou notificação ativa não gera erro nem conexão órfã.
- `Util.safeCall` registra falhas como `[Frequency] <mensagem>` via `warn`.

### LowPower

`LowPower = true` (fixado na criação da janela) troca animações por atribuições diretas:

- abrir/fechar a janela sem tween de escala (mostra/oculta na hora);
- knob do Toggle sem tween; hover do Button sem tween;
- hovers animados removidos em abas, itens de Dropdown e resultados de busca;
- sem animação de entrada (escala) em `Notify` e `Dialog`;
- sem flash na revelação de resultado de busca (o scroll até o elemento continua).

O layout e os recursos não mudam.

---

## Frequency

Tabela global retornada pelo bundle (`dist/FrequencyUI.lua`). Todos os seus métodos aceitam ponto ou dois-pontos (`Frequency.CreateWindow(...)` e `Frequency:CreateWindow(...)` são equivalentes).

### Campos

| Campo | Tipo | Descrição |
| --- | --- | --- |
| `Version` | string | `"1.0.0"` (versão da biblioteca; o texto da titlebar é `config.Version`, padrão `"v1.0.0"`). |
| `windows` | array | Janelas vivas criadas por `CreateWindow`. Uma janela é removida sozinha ao ser destruída. |
| `theme` | table? | Tokens do tema da **última janela criada**. Continua apontando para essa janela mesmo depois que ela é destruída; `Frequency:Destroy()` reseta para `nil`. |
| `lowPower` | boolean | `LowPower` da **última janela criada**. Continua com o valor da última janela mesmo após destruí-la; `Frequency:Destroy()` reseta para `false`. |

`theme` e `lowPower` são usados por `Frequency:Notify` e `Frequency:Dialog`.

### `Frequency:CreateWindow(config?)` → Window

Cria uma janela (fechada) e a registra em `Frequency.windows`. Também guarda `window.Theme` em `Frequency.theme` e `window.LowPower` em `Frequency.lowPower`. Veja [Window](#window).

### `Frequency:Notify(config)` → handle

Cria um toast na camada global de overlays. Veja [Notify](#notify).

### `Frequency:Dialog(config)` → handle

Cria um diálogo modal na camada global de overlays. Veja [Dialog](#dialog).

### `Frequency:RegisterIcons(map)`

Registra ou sobrescreve ícones embutidos: `map` é uma tabela `{ [nome] = "rbxassetid://..." }` (apenas chaves e valores string são aceitos). Veja [Ícones](#ícones).

### `Frequency:Destroy()`

- Copia `Frequency.windows`, limpa a lista e chama `Destroy()` em cada janela (com proteção de erro).
- Destrói a camada global de overlays (`Layer.destroy()`): fecha diálogos abertos, descarta toasts e destrói o `ScreenGui` `FrequencyUIOverlay`.
- Reseta `Frequency.theme = nil` e `Frequency.lowPower = false`.
- Ícones registrados com `RegisterIcons` **não** são removidos; a tabela `Frequency` continua utilizável (é possível criar novas janelas depois).

---

## Window

### `Frequency:CreateWindow(config?)`

| Campo | Tipo | Padrão | Descrição |
| --- | --- | --- | --- |
| `Title` | string | `"Frequency"` | Texto da titlebar. Também é o título padrão do OpenButton. |
| `Version` | string | `"v1.0.0"` | Selo de versão à direita da titlebar. |
| `Icon` | string? | `nil` | Ícone do logo (nome embutido, `rbxassetid://…` ou URL `http(s)://…`). Ausente ou nome desconhecido → logo "equalizador" (4 barras verticais em `Accent`). |
| `Theme` | `"Carbon"` \| `"Snow"` | `"Carbon"` | Tema fixado na criação (não há troca em runtime). Nome desconhecido emite `warn` e usa `Carbon`. |
| `Accent` | Color3? | `nil` | Sobrescreve a cor de acento do tema; `OnAccent` é recalculado por contraste. Valores que não sejam `Color3` são ignorados. |
| `Size` | UDim2 | `UDim2.fromOffset(760, 520)` | Tamanho base do painel antes do auto-fit. |
| `ToggleKey` | Enum.KeyCode \| string \| `false` | `Enum.KeyCode.RightShift` | Tecla que abre/fecha a janela. Aceita `Enum.KeyCode` ou o nome da tecla (ex.: `"F"`, `"RightShift"`); nome desconhecido emite `warn` e desliga. `false` desliga. |
| `OpenButton` | boolean \| table | `true` | `true`/`nil`: pill flutuante com `Title = config.Title`. `false`: sem botão. table: `{ Title = string?, OnlyMobile = boolean? }` (`OnlyMobile = true` só aparece com `UserInputService.TouchEnabled`). |
| `Folder` | string? | `nil` | Nome do arquivo de persistência em `Frequency/<Folder>.json`. Com `nil` (ou string vazia) **nenhuma persistência é criada**: `SaveConfig`/`LoadConfig`/`DeleteConfig` retornam `false`, `ListConfigs` retorna `{}` e nenhum arquivo é escrito. |
| `LowPower` | boolean | `false` | `true` desliga tweens e animações de hover (veja [LowPower](#lowpower)). |

Comportamento na criação:

- A janela **começa fechada** (`IsOpen() == false`, `Root.Visible == false`).
- O `ScreenGui` `FrequencyUI` (`ResetOnSpawn = false`, `ZIndexBehavior = Sibling`, `ScreenInsets = CoreUISafeInsets`, `DisplayOrder = 10`) é parenteado em `gethui()` → `CoreGui` → `PlayerGui`, nessa ordem.
- O painel é centralizado e ajustado à viewport: `fit = clamp(min((vw − 32) / largura, (vh − 32) / altura), 0.3, 1)`, reaplicado quando `Camera.ViewportSize` muda.
- Se `Folder` for uma string não vazia, o arquivo é lido antes de qualquer elemento existir e as flags carregadas já valem para os elementos criados em seguida.
- A primeira aba criada é selecionada automaticamente.
- `Frequency.theme` e `Frequency.lowPower` passam a refletir esta janela.

### Campos públicos

| Campo | Tipo | Descrição |
| --- | --- | --- |
| `Instance` | ScreenGui | `FrequencyUI` — raiz de tudo que pertence à janela (inclusive o OpenButton). |
| `Root` | Frame | `Root` — container posicionado por offset; fica invisível enquanto a janela está fechada. |
| `Panel` | Frame | `Panel` — vidro com canto arredondado, stroke, brackets, titlebar, body e overlay. |
| `Scale` | UIScale | Escala de fit/animação aplicada ao painel. |
| `Titlebar` | Frame | Barra de título (48 px): logo, título, versão, botão fechar e área de arrasto. |
| `Body` | Frame | Região abaixo da titlebar (sidebar + área de conteúdo). |
| `OverlayFrame` | Frame | Camada de popovers da janela (`ZIndex = 40`), acima do body. |
| `Overlay` | Overlay | Gerenciador de popovers da janela. Veja [Overlay](#overlay-windowoverlay). |
| `ContentArea` | Frame | Região à direita da sidebar onde ficam os `Scroller` das abas. |
| `Sidebar` | Sidebar | Handle da sidebar: `Instance`, `Window`, `SearchContainer`, `SearchBox`, `SearchIcon`, `TabList`, `Results`, `Tabs` (além de `AddTab`/`SetActive`/`Destroy`, internos). |
| `Theme` | table | Tokens do tema resolvido (snapshot). Veja [Temas e tokens](#temas-e-tokens). |
| `Store` | Store | Store reativo de flags (avançado): `Get(flag)`, `Has(flag)`, `Set(flag, value)`, `All()`, `Load(snapshot)`, `OnFlag(flag, fn)`, `OnChanged(fn)`, `Destroy()`. Prefira `GetFlag`/`SetFlag`/`OnFlag`. |
| `Config` | Config? | Instância de persistência quando `Folder` está definido; `nil` caso contrário. |
| `Motion` | Motion | Wrapper de tween: `Tween(instance, duration, props, easingStyle?, easingDirection?)` → Tween ou `nil` (em `LowPower` atribui direto e retorna `nil`). |
| `LowPower` | boolean | `config.LowPower == true`. |
| `ToggleKey` | Enum.KeyCode \| `false` \| `nil` | Tecla de toggle atual (strings são resolvidas para `Enum.KeyCode` na criação/definição). Prefira `SetToggleKey`. |
| `Tabs` | array | Handles de `Tab` na ordem de criação. |
| `SearchEntries` | array | Entradas de busca `{ Title, Desc, Tab, Section, Element }` dos elementos com `Title` string. |
| `SelectedTab` | Tab? | Aba selecionada no momento. |
| `CapturingKey` | boolean | `true` enquanto um `Keybind` está capturando a próxima tecla; a tecla de toggle da janela é ignorada nesse estado. |
| `OpenButton` | OpenButton? | Handle do botão flutuante (`Instance`, `Window`, `SetVisible(visible)`, `Destroy()` — métodos de dois-pontos) ou `nil` quando `OpenButton = false`. A janela o cria, mostra/oculta e destrói sozinha. |

Os campos `Instance`, `Root`, `Panel`, `Scale`, `Titlebar`, `Body`, `OverlayFrame`, `ContentArea` e `Sidebar.Instance` são objetos Roblox reais para customizações avançadas; estilos aplicados pelo tema/estado podem sobrescrever alterações manuais.

### Ciclo de vida

#### `window:Open()`

Abre a janela. No-op se já estiver aberta ou destruída.

- Reaplica o fit e mantém a última posição (a janela é centralizada na criação e lembra a posição após arrastos, sempre limitada à viewport com margem de 8 px).
- Anima `Scale` de `fit × 0.96` até `fit` em `MotionNormal` (0.18 s); em `LowPower` mostra direto.
- Oculta o `OpenButton` (se existir) e dispara `OnOpen`.

#### `window:Close()`

Fecha a janela. No-op se já estiver fechada ou destruída.

- Fecha o popover aberto (`Overlay:Close()`), dispara `OnClose`, mostra o `OpenButton` e anima a escala até `fit × 0.96` em `MotionFast` (0.12 s), depois oculta o `Root` e restaura a escala para `fit`. Em `LowPower` oculta imediatamente.
- Se um handler de `OnClose` reabrir ou destruir a janela, o restante do fechamento é abortado com segurança.

#### `window:Toggle()`

Chama `Close()` se aberta, `Open()` se fechada.

#### `window:IsOpen()` → boolean

Estado atual de abertura.

#### `window:SetToggleKey(keyCode)`

Define a tecla de toggle (`Enum.KeyCode` ou nome da tecla, ex.: `"F"`), ou `false`/`nil` para desligar; nome desconhecido emite `warn` e desliga. A tecla é ouvida em `UserInputService.InputBegan` (eventos com `gameProcessed == true` são ignorados) e alterna a janela via `Toggle()`; também é ignorada enquanto `window.CapturingKey` for `true`.

#### `window:Destroy()`

Idempotente. Encerra tweens e arrasto, destrói o overlay, todas as abas e seções, a sidebar, o OpenButton, desconecta sinais, grava alterações de persistência pendentes, destrói o `ScreenGui` e o store, dispara `OnDestroy` e desconecta seus listeners. A janela é removida de `Frequency.windows`.

### Abas

#### `window:Tab(config)` → Tab

Cria uma aba (botão na sidebar + `ScrollingFrame` próprio). `config = { Title = string?, Icon = string? }`. Veja [Tab](#tab). Retorna `nil` se a janela estiver destruída. A primeira aba criada é selecionada automaticamente.

#### `window:SelectTab(target)` → Tab?

Seleciona a aba por índice (1-based) ou pelo handle. Retorna a aba selecionada ou `nil` se o alvo não existir, estiver destruído ou pertencer a outra janela. Fechar o overlay atual faz parte da troca. Se a aba já estiver selecionada, fecha o overlay atual e retorna a aba.

### Flags

#### `window:GetFlag(name)` → any

Valor atual da flag no store (ou `nil`).

#### `window:SetFlag(name, value)` → boolean

Grava a flag no store. Retorna `true` se o valor mudou; valores deep-equal ao atual são ignorados (retorna `false`, não notifica listeners nem persiste). Atualiza os visuais dos elementos ligados à flag e dispara `OnFlag`/`OnChanged`, mas **nunca** chama `Callback`.

#### `window:OnFlag(name, fn)` → Connection

Observa uma flag específica. `fn(value, oldValue)` é chamado quando o valor muda (interação do usuário, `Set`, `SetFlag`, `LoadConfig`).

### Configurações salvas (persistência)

Detalhes do arquivo em [Persistência e formato do arquivo](#persistência-e-formato-do-arquivo).

| Método | Retorno | Com `Folder = nil` (padrão) | Com `Folder` definido |
| --- | --- | --- | --- |
| `window:SaveConfig(name)` | boolean | `false` | Salva um snapshot de **todas** as flags atuais em `configs[name]` e persiste na hora. `true` se salvou; `false` se `name` não for string não vazia. |
| `window:LoadConfig(name)` | boolean | `false` | Faz **merge** do snapshot `configs[name]` no store (flags ausentes no snapshot permanecem). Visuais e `OnChanged`/`OnFlag` são atualizados; `Callback` não é chamado. `true` se carregou; `false` se não existe ou `name` é inválido. |
| `window:ListConfigs()` | array | `{}` | Nomes dos snapshots em ordem alfabética. |
| `window:DeleteConfig(name)` | boolean | `false` | Remove o snapshot e persiste na hora. `true` se removeu; `false` se não existe ou `name` é inválido. |

`Folder = nil` (ou string vazia) torna os quatro métodos inertes: retornam `false`/`{}`/`false` e **nenhum arquivo é lido ou escrito**.

### Eventos

| Método | Descrição |
| --- | --- |
| `window:OnOpen(fn)` | `fn()` é chamado ao abrir (depois de o painel ficar visível e o OpenButton ser ocultado). Retorna Connection. |
| `window:OnClose(fn)` | `fn()` é chamado ao iniciar o fechamento (depois de fechar o overlay). Retorna Connection. |
| `window:OnDestroy(fn)` | `fn()` é chamado ao final de `Destroy()`. Retorna Connection. |

---

## Tab

```lua
local tab = window:Tab({ Title = "Home", Icon = "house" })
```

| Campo | Tipo | Padrão | Descrição |
| --- | --- | --- | --- |
| `Title` | string | `""` | Texto do botão da aba (e metadado da busca). |
| `Icon` | string? | `nil` | Nome embutido, `rbxassetid://…` ou URL. Nome desconhecido → aba sem ícone (sem erro). |

### Campos do handle

| Campo | Tipo | Descrição |
| --- | --- | --- |
| `Window` | Window | Janela dona. |
| `Title` | string | Título da aba. |
| `Icon` | string? | Valor original de `Icon`. |
| `IconId` | string? | ID resolvido do ícone (ou `nil`). |
| `Index` | number | Posição na lista de abas (1-based; recalculada ao destruir abas). |
| `LayoutOrder` | number | Ordem de layout do botão. |
| `Button` | TextButton | Botão na sidebar (36 px de altura; ativo = fundo `Accent` + texto/ícone `OnAccent`). |
| `Label` | TextLabel | Rótulo do botão. |
| `IconLabel` | ImageLabel? | Ícone do botão, se houver. |
| `Scroller` | ScrollingFrame | Página rolável da aba (só a aba selecionada fica visível). |
| `Content` | Frame | Container vertical das seções (`UIListLayout`). |
| `Active` | boolean | `true` se a aba está selecionada. |
| `Sections` | array | Handles de `Section` na ordem de criação. |

### Métodos

#### `tab:Section(config)` → Section

Cria uma seção na aba. Veja [Section](#section). Retorna `nil` se a aba estiver destruída.

#### `tab:Select()` → Tab?

Atalho para `window:SelectTab(tab)`.

#### `tab:Destroy()`

Destrói as seções, remove as entradas de busca da aba, remove-a de `Window.Tabs`/`Sidebar.Tabs` e destrói botão e scroller. Se a aba destruída era a selecionada e ainda restam outras, a primeira aba restante é selecionada automaticamente (`window:SelectTab(window.Tabs[1])`); se era a única, `window.SelectedTab` fica `nil`.

---

## Section

```lua
local section = tab:Section({ Title = "Visuals", Opened = true, Columns = 1 })
```

Card colapsável com cabeçalho clicável (chevron + título) e corpo com os elementos.

| Campo | Tipo | Padrão | Descrição |
| --- | --- | --- | --- |
| `Title` | string | `""` | Título do card. |
| `Opened` | boolean | `true` | `false` começa recolhida (`Body.Visible = false`). |
| `Columns` | number | `1` | `2` usa grade de duas colunas (células de 44 px). Qualquer valor diferente de `2` usa uma coluna. |

Em `Columns = 2`: `Desc` dos elementos **não é renderizado** (`Row` compacto de 44 px com título e controle). Recolher a seção (`SetOpen(false)` ou clique no cabeçalho) fecha o overlay/popover da janela.

### Campos do handle

| Campo | Tipo | Descrição |
| --- | --- | --- |
| `Window` | Window | Janela dona. |
| `Tab` | Tab | Aba dona. |
| `Title` | string | Título. |
| `Open` | boolean | Estado atual (aberta/recolhida). |
| `Columns` | number | `1` ou `2`. |
| `Instance` | Frame | Card da seção. |
| `Header` | TextButton | Cabeçalho clicável. |
| `Chevron` | ImageLabel | `chevron-down` (aberta) / `chevron-right` (recolhida). |
| `Label` | TextLabel | Rótulo do título. |
| `Body` | Frame | Corpo (visível só quando aberta). |
| `Entries` | array | Entradas de busca registradas por esta seção. |

### Métodos

| Método | Descrição |
| --- | --- |
| `section:SetOpen(open)` | Abre (`open == true`) ou recolhe a seção; recolher fecha o overlay da janela. |
| `section:IsOpen()` | Retorna `boolean`. |
| `section:Destroy()` | Destrói os elementos, remove as entradas de busca e o card, e remove a seção de `Tab.Sections`. |
| `section:Button(config)` | Cria um Button; retorna o handle. |
| `section:Toggle(config)` | Cria um Toggle. |
| `section:Slider(config)` | Cria um Slider. |
| `section:Dropdown(config)` | Cria um Dropdown. |
| `section:Input(config)` | Cria um Input. |
| `section:Keybind(config)` | Cria um Keybind. |
| `section:ColorPicker(config)` | Cria um ColorPicker. |
| `section:ProgressBar(config)` | Cria um ProgressBar. |
| `section:Paragraph(config)` | Cria um Paragraph. |
| `section:Divider(config)` | Cria um Divider. |
| `section:Space(config)` | Cria um Space. |

Os construtores retornam `nil` se a seção estiver destruída ou se a fábrica falhar (com `warn("[Frequency] section element '<nome>' failed: ...")`). Os elementos entram no corpo na ordem de criação (`LayoutOrder` automático).

**Busca:** todo elemento criado com `Title` string é indexado na busca da sidebar. A busca casa por `Title`/`Desc` do elemento e `Title` da aba/seção (até 40 resultados). Clicar em um resultado seleciona a aba, abre a seção, rola até o elemento e o destaca com um flash (sem flash em `LowPower`). `Esc` limpa a busca quando o campo está focado.

---

## Componentes

Todos os componentes são criados pelos construtores da `Section` e retornam um handle com `Instance` (o Frame raiz do componente; `Row` nos controles de linha) e `Destroy()`. Os interativos também têm `Get()`, `Set(value)` e `OnChanged(fn)` — todos aceitam **ponto ou dois-pontos** (`handle.Set(v)` / `handle:Set(v)`). `Title`, `Desc` e `Flag` são opcionais salvo indicação; `Desc` define a altura da linha (56 px com descrição, 44 px sem).

### Button

Linha inteira clicável (`Row` + overlay transparente). Não tem estado, `Flag`, `Get`, `Set` nem `OnChanged`.

| Config | Tipo | Padrão | Descrição |
| --- | --- | --- | --- |
| `Title` | string | `""` | Texto principal. |
| `Desc` | string? | `nil` | Descrição secundária. |
| `Variant` | `"Default"` \| `"Accent"` \| `"Danger"` | `"Default"` | `Default`: superfície com hover. `Accent`: preenchimento `Accent`, texto `OnAccent`, sem hover. `Danger`: título e barra de acento em `Error`, superfície com hover. |
| `Callback` | function? | `nil` | `Callback()` sem argumentos, chamado a cada clique. |

Handle: `Instance`, `Destroy()`. Não tem `Get`, `Set`, `OnChanged` nem `Flag`.

### Toggle

Linha inteira clicável; trilho pill 40×22 com knob animado (0.12 s; sem tween em `LowPower`).

| Config | Tipo | Padrão | Descrição |
| --- | --- | --- | --- |
| `Title` | string | `""` | Título. |
| `Desc` | string? | `nil` | Descrição. |
| `Default` | boolean | `false` | Valor inicial quando a flag ainda não existe. |
| `Flag` | string? | `nil` | Flag no store. |
| `Callback` | function? | `nil` | `Callback(value: boolean)` na interação do usuário quando o valor mudou. |

Handle:

| Método | Retorno | Descrição |
| --- | --- | --- |
| `Get()` | boolean | Valor atual (`not not` do estado). |
| `Set(value)` | — | `state:Set(not not value)`; não chama `Callback`. Aceita ponto ou dois-pontos. |
| `OnChanged(fn)` | Connection | `fn(value, oldValue)`; dispara em qualquer mudança real (inclusive `Set`/`SetFlag`/`LoadConfig`). Aceita ponto ou dois-pontos. |
| `Destroy()` | — | Desconecta tudo e destrói a linha. |

### Slider

Trilho arrastável (140 px) com preenchimento e knob em `Accent` e rótulo de valor com `Suffix`.

| Config | Tipo | Padrão | Descrição |
| --- | --- | --- | --- |
| `Title` | string | `""` | Título. |
| `Desc` | string? | `nil` | Descrição. |
| `Min` | number | `0` | Valor mínimo (não finito → `0`). |
| `Max` | number | `100` | Valor máximo (não finito → `100`; se `Max < Min`, vira `Min`). |
| `Default` | number | `Min` | Valor inicial, ajustado ao passo (`Step`) e ao intervalo. Não finito → `Min`. |
| `Step` | number | `1` | Passo de arredondamento (não finito ou `<= 0` → `1`). |
| `Suffix` | string | `""` | Texto colado ao valor exibido (ex.: `"m"`, `"%"`). Convertido com `tostring`. |
| `Flag` | string? | `nil` | Flag no store. |
| `Callback` | function? | `nil` | `Callback(value: number)` a cada mudança de valor durante o arrasto do usuário. |

O rótulo usa `formatNumber`: até 3 casas decimais, sem zeros à direita (`200` → `200`, `12.5` → `12.5`).

Handle:

| Método | Retorno | Descrição |
| --- | --- | --- |
| `Get()` | number | Valor atual (se o estado não for número finito, retorna o `Default` ajustado). |
| `Set(value)` | — | Ignora não finitos; aplica `clamp` e `snap` ao passo. Não chama `Callback`. Aceita ponto ou dois-pontos. |
| `OnChanged(fn)` | Connection | `fn(value, oldValue)` em qualquer mudança real. Aceita ponto ou dois-pontos. |
| `Destroy()` | — | Encerra arrasto, desconecta tudo e destrói a linha. |

### Dropdown

Botão de controle arredondado (raio 8, `RadiusSmall`) de 170×28 que abre uma lista em popover no overlay da janela. Suporta seleção única ou múltipla.

| Config | Tipo | Padrão | Descrição |
| --- | --- | --- | --- |
| `Title` | string | `""` | Título. |
| `Desc` | string? | `nil` | Descrição. |
| `Values` | array | `{}` | Itens: string (`Title = Value = string`) ou tabela `{ Title?, Desc?, Icon?, Value? }` (`Value` ausente usa `Title`; `Title` ausente usa `Value`; itens sem nenhum dos dois são ignorados; `Icon` precisa resolver). |
| `Default` | any | primeiro item | Único: precisa existir em `Values`, senão usa o primeiro item (ou `nil` se a lista estiver vazia). Multi: array de valores; filtrado para valores válidos e ordenado conforme `Values` (padrão `{}`). |
| `Multi` | boolean | `false` | `true` = múltipla seleção (lista permanece aberta; rótulo mostra `"N selected"`). |
| `Flag` | string? | `nil` | Flag no store (string/valor no único; array no multi). |
| `Callback` | function? | `nil` | `Callback(value)` na interação do usuário quando a seleção mudou: único recebe o valor; multi recebe uma cópia do array. |

Comportamento: único selecionado mostra o `Title` do item (ou `"Select…"` quando `nil` ou quando o valor no store não existe em `Values`); multi mostra `"N selected"` ou `"Select…"`. Com `Values` vazio o botão não abre popover. A lista tem largura 170 e altura máxima 200 (linhas de 34 px, ou 46 px com `Desc`/`Icon`); o item selecionado exibe o ícone `check` em `Accent`. Selecionar no modo único fecha o popover; no multi ele permanece aberto. O popover fecha em clique fora, troca de aba, colapso de seção, fechamento da janela e `Destroy`.

Handle:

| Método | Retorno | Descrição |
| --- | --- | --- |
| `Get()` | any | Único: valor selecionado ou `nil`. Multi: **cópia** do array selecionado. |
| `Set(value)` | — | Único: só aplica se `value ~= nil` e existir em `Values` (não há como limpar para `nil`). Multi: aceita tabela e mantém os valores válidos na ordem de `Values`; não-tabela vira `{}`. Não chama `Callback`. |
| `Select(value)` | — | Mesma função de `Set`. |
| `Refresh(values)` | — | Substitui `Values` (mesmas regras de normalização), fecha o popover e renormaliza a seleção atual (único: se o valor sumiu, escolhe o primeiro item ou `nil`; multi: mantém a interseção válida). Não chama `Callback`. |
| `OnChanged(fn)` | Connection | `fn(value, oldValue)` em qualquer mudança real. Aceita ponto ou dois-pontos. |
| `Destroy()` | — | Fecha o popover e destrói a linha. |

### Input

Campo de texto de uma linha (`TextBox` 170×28) que confirma o valor em `FocusLost` (quando o campo perde o foco).

| Config | Tipo | Padrão | Descrição |
| --- | --- | --- | --- |
| `Title` | string | `""` | Título. |
| `Desc` | string? | `nil` | Descrição. |
| `Default` | string | `""` | Texto inicial (`tostring(Default or "")`). |
| `Placeholder` | string | `""` | Placeholder exibido quando vazio. |
| `Flag` | string? | `nil` | Flag no store (string). |
| `Callback` | function? | `nil` | `Callback(text: string)` ao perder o foco, somente se o texto mudou. |

Handle:

| Método | Retorno | Descrição |
| --- | --- | --- |
| `Get()` | string | Texto atual. |
| `Set(value)` | — | `state:Set(tostring(value or ""))`; não chama `Callback`. Aceita ponto ou dois-pontos. |
| `OnChanged(fn)` | Connection | `fn(value, oldValue)` em qualquer mudança real. Aceita ponto ou dois-pontos. |
| `Destroy()` | — | Desconecta e destrói. |

### Keybind

Botão de controle arredondado (raio 8, `RadiusSmall`) de 110×28 que captura a próxima tecla do teclado.

| Config | Tipo | Padrão | Descrição |
| --- | --- | --- | --- |
| `Title` | string | `""` | Título. |
| `Desc` | string? | `nil` | Descrição. |
| `Default` | Enum.KeyCode \| string? | `nil` | Valor inicial; convertido para o nome da tecla (`"E"`, `"LeftShift"`…). `nil` = `"None"`. |
| `Flag` | string? | `nil` | Flag no store (string ou `nil`). |
| `Callback` | function? | `nil` | `Callback(name: string | nil)` quando a tecla muda por interação do usuário. |

Interação: clicar no botão inicia a captura (`"Press a key…"`, stroke em `Accent`) e marca `window.CapturingKey = true` (a tecla de toggle da janela é ignorada). `Esc` cancela sem alterar e **não** fecha diálogos abertos nesse instante; `Backspace`/`Delete` limpam para `nil` (confirma se mudou); qualquer outra tecla confirma `KeyCode.Name`. Sem captura, exibe o nome da tecla ou `"None"`. Limpar a tecla grava um marcador `Nil` no snapshot persistido; `LoadConfig`/recarregamento mantêm o Keybind em `nil` (`"None"`) em vez de restaurar o `Default`.

Handle:

| Método | Retorno | Descrição |
| --- | --- | --- |
| `Get()` | string? | Nome da tecla ou `nil`. |
| `Set(value)` | — | Aceita nome de tecla (string) ou `Enum.KeyCode`; `nil` limpa. Não chama `Callback`. Aceita ponto ou dois-pontos. |
| `OnChanged(fn)` | Connection | `fn(value, oldValue)` em qualquer mudança real. Aceita ponto ou dois-pontos. |
| `Destroy()` | — | Cancela captura, libera `window.CapturingKey` e destrói. |

### ColorPicker

Amostra de cor 28×28 que abre um popover com quadrado SV 220×130, faixa de matiz 220×12, prévia 22 px e campo hexadecimal.

| Config | Tipo | Padrão | Descrição |
| --- | --- | --- | --- |
| `Title` | string | `""` | Título. |
| `Desc` | string? | `nil` | Descrição. |
| `Default` | Color3 | branco | Cor inicial. Se não for `Color3`, usa `Color3.fromRGB(255, 255, 255)`. |
| `Flag` | string? | `nil` | Flag no store (`Color3`). |
| `Callback` | function? | `nil` | `Callback(color: Color3)` quando a cor muda por interação do usuário (arrastar SV/matiz, ou confirmar hex). |

Interação: arrastar no quadrado SV ou na faixa de matiz atualiza a cor continuamente e chama `Callback` a cada mudança real. O campo hex (`#RRGGBB`, aceita com ou sem `#`, maiúsculas ou minúsculas) confirma em `FocusLost`; hex inválido reverte para a cor atual. Gravação por matiz (HSV) pode gerar `Color3` com pequenas diferenças de ponto flutuante. O popover fecha em clique fora, troca de aba, colapso de seção, fechamento da janela e `Destroy`.

Handle:

| Método | Retorno | Descrição |
| --- | --- | --- |
| `Get()` | Color3 | Cor atual (ou `Default` se o estado não for `Color3`). |
| `Set(color)` | — | Ignora valores que não sejam `Color3`; não chama `Callback`. Aceita ponto ou dois-pontos. |
| `OnChanged(fn)` | Connection | `fn(value, oldValue)` em qualquer mudança real. Aceita ponto ou dois-pontos. |
| `Destroy()` | — | Fecha o popover e destrói a linha. |

### ProgressBar

Barra de progresso sem estado no store (não aceita `Flag`, `Callback` nem `OnChanged`).

| Config | Tipo | Padrão | Descrição |
| --- | --- | --- | --- |
| `Title` | string? | `nil` | Rótulo opcional acima do trilho (12 px, `TextSecondary`). |
| `Value` | number | `0` | Valor inicial, limitado a `[0, Max]` (não finito → `0`). |
| `Max` | number | `100` | Valor máximo (não finito → `100`; `<= 0` deixa a barra em 0%). |

Handle:

| Método | Retorno | Descrição |
| --- | --- | --- |
| `Set(value)` | — | Ignora não finitos; limita a `[0, Max]` (ou 0 se `Max <= 0`). Aceita ponto ou dois-pontos. |
| `Get()` | number | Valor atual. |
| `SetMax(max)` | — | Ignora não finitos; define `Max` e reajusta o valor (se `max <= 0`, valor vira 0). Aceita ponto ou dois-pontos. |
| `Destroy()` | — | Destrói o componente. |

### Paragraph

Bloco de texto com quebra automática de linha (`TextWrapped` + altura automática).

| Config | Tipo | Padrão | Descrição |
| --- | --- | --- | --- |
| `Title` | string? | `nil` | Título em `TextPrimary`, 14 Medium. |
| `Desc` | string? | `nil` | Texto em `TextSecondary`, 13 Regular. |

Handle: `Instance`, `Destroy()`.

### Divider

Linha horizontal de 1 px (`TextPrimary` com transparência 0.9). Não usa configuração.

Handle: `Instance`, `Destroy()`.

### Space

Espaçador vertical invisível.

| Config | Tipo | Padrão | Descrição |
| --- | --- | --- | --- |
| `Size` | number | `4` | Altura em pixels (não número → `4`). |

Handle: `Instance`, `Destroy()`.

---

## Notify

Toast empilhado no canto superior direito da camada global (`ScreenGui` `FrequencyUIOverlay`, `DisplayOrder = 100`), independente das janelas.

```lua
local toast = Frequency:Notify({
    Title = "Ready",
    Content = "Loaded",
    Icon = "check",
    Type = "Success",
    Duration = 4,
})
toast.Dismiss()
```

| Config | Tipo | Padrão | Descrição |
| --- | --- | --- | --- |
| `Title` | string | `""` | Título (14 Bold). Convertido com `tostring`. |
| `Content` | string? | `nil` | Texto secundário (13 Regular). String vazia é omitida. |
| `Icon` | string? | `nil` | Ícone opcional à esquerda (nome embutido, `rbxassetid://…` ou URL); não resolvido → sem ícone. |
| `Type` | string | `Default` | Cor da barra de acento: `"Success"`, `"Warning"`, `"Error"`, `"Info"`; qualquer outro valor (ou ausente) usa `Accent`. |
| `Duration` | number | `4` | Segundos até fechar sozinho. Não número/NaN → `4`. `<= 0`, `math.huge` ou `-math.huge` → não fecha sozinho. |
| `CanClose` | boolean | `true` | `false` oculta o botão `x` de fechar. |

Handle:

| Campo/Método | Descrição |
| --- | --- |
| `Instance` | Frame `Toast` do card. |
| `Dismiss()` | Fecha e destrói o toast (idempotente). Aceita ponto ou dois-pontos. |

Comportamento:

- Largura 300, margem 12 da borda, espaçamento 8, no máximo **4 toasts**; ao abrir o 5º, o mais antigo é descartado.
- Container (`Frame` `FrequencyToasts`) é criado sob demanda e destruído quando o último toast fecha.
- Cores e fonte vêm de `Frequency.theme` (tema da última janela criada) ou de um tema `Carbon` novo se nenhuma janela existir; `Frequency.lowPower` desliga a animação de entrada (escala 0.96 → 1).
- Tema/acento só mudam criando outra janela depois (o toast copia os valores no momento em que é criado).

## Dialog

Diálogo modal centralizado com scrim em tela cheia na camada global de overlays.

```lua
local dialog = Frequency:Dialog({
    Title = "Confirmar?",
    Content = "Recarregar o script?",
    Icon = "circle-alert",
    Dismissible = true,
    Buttons = {
        { Title = "Cancelar", Variant = "Ghost" },
        { Title = "Recarregar", Variant = "Accent", Callback = function() end },
    },
})
```

| Config | Tipo | Padrão | Descrição |
| --- | --- | --- | --- |
| `Title` | string | `""` | Título (16 Bold). Convertido com `tostring`. |
| `Content` | string? | `nil` | Texto secundário (13 Regular). String vazia é omitida. |
| `Icon` | string? | `nil` | Ícone opcional ao lado do título; não resolvido → sem ícone. |
| `Dismissible` | boolean | `true` | `false` impede fechar por clique no scrim e por `Esc`. |
| `Buttons` | array | `{}` | Lista de `{ Title = string?, Variant = "Accent" \| "Danger" \| "Ghost", Callback = function? }`. Itens que não sejam tabela são ignorados. Variante diferente de `"Accent"`/`"Danger"` usa o estilo padrão (`Ghost`, fundo `Control`). |

Handle:

| Campo/Método | Descrição |
| --- | --- |
| `Instance` | Frame `DialogCard` (card de 380 px, centralizado). |
| `Dismissible` | boolean espelhando a configuração. |
| `Close()` | Fecha e destrói o diálogo e o scrim (idempotente). Pode ser chamado com ponto ou dois-pontos. |

Comportamento:

- Card de 380 px com raio 16, fundo `Popover`; scrim preto com transparência 0.45 cobrindo a tela.
- Clique no scrim fecha se `Dismissible ~= false`.
- `Esc` fecha o diálogo **do topo** da pilha (via `Layer`), se não for `Dismissible == false`; é ignorado enquanto um Keybind está capturando a próxima tecla ou quando um `TextBox` está focado. Diálogos empilham com `ZIndex` crescente.
- Clicar em um botão fecha o diálogo **antes** de chamar `spec.Callback()` (sem argumentos, protegido por `safeCall`).
- Cores e fonte vêm de `Frequency.theme` (ou `Carbon` se nenhuma janela existir); `Frequency.lowPower` desliga a animação de entrada.
- `Frequency:Destroy()` fecha todos os diálogos abertos (via `Layer.destroy()`).

---

## Overlay (window.Overlay)

Gerenciador de popovers da janela (usado por Dropdown e ColorPicker; disponível para popovers próprios). Mantém **um** popover por vez em `window.OverlayFrame`, acima do body e dentro do `Root` (acompanha o `UIScale`).

```lua
local handle = window.Overlay:Open({
    Anchor = anchorGuiObject,   -- obrigatório
    Width = 170,                -- opcional (número); padrão: largura absoluta do Content / escala
    Content = frame,            -- obrigatório: Frame já criado, sem parent
    OnClose = function() end,   -- opcional
})
handle.Close()
```

| Método | Retorno | Descrição |
| --- | --- | --- |
| `window.Overlay:Open(opts)` | handle? | Fecha o popover atual (se houver), cria um scrim transparente em `OverlayFrame` (`ZIndex = 41`), parenteia `Content` em `OverlayFrame` (`ZIndex = 42`) e o posiciona. Retorna `{ Instance = Content, Close = function() }` ou `nil` se opções/objetos forem inválidos ou o overlay estiver destruído. |
| `window.Overlay:Close()` | — | Fecha o popover atual: desconecta listeners, destrói o scrim, desparenteia `Content` (sem destruí-lo) e chama `OnClose`. |
| `window.Overlay:IsOpen()` | boolean | `true` se há popover aberto. |
| `window.Overlay:Destroy()` | — | Marca como destruído e fecha o atual. |

Comportamento:

- Posicionamento: centralizado horizontalmente sobre o `Anchor` e limitado às bordas do painel; abre **abaixo** do anchor (gap de 4 px) e, se ultrapassar a borda inferior do painel, **acima** dele (limitado ao topo do painel quando não há espaço acima). Medidas são convertidas para coordenadas locais dividindo pela escala atual do `UIScale`.
- Reposiciona em tempo real quando `Anchor.AbsolutePosition`/`AbsoluteSize` ou `Panel.AbsolutePosition`/`AbsoluteSize` mudam (scroll da página, arrasto da janela, mudança de viewport). O conteúdo dos popovers internos não rola junto com a página, mas continua ancorado ao controle.
- Fecha por: clique fora (scrim), `window:Close()`, `window:SelectTab(...)`, colapso de seção, `window:Destroy()`, `Overlay:Destroy()` e `handle.Close()`. Abrir outro popover fecha o anterior (disparando o `OnClose` do anterior).
- `OnClose` é chamado depois da limpeza; quem abriu o popover é responsável por destruir o `Content` (Dropdown e ColorPicker fazem isso no próprio `OnClose`).
- Abrir um popover fecha o anterior antes de validar o novo; se a validação falhar, retorna `nil`.

---

## Ícones

Ícones são `rbxassetid://` do conjunto Lucide embutido (63 nomes). `Icon` aceita:

1. Um nome embutido (veja a lista abaixo) ou registrado via `Frequency:RegisterIcons`.
2. Uma string crua iniciando com `rbxassetid://`, `http://` ou `https://` — usada como está em `Image`.
3. Qualquer outro valor/nome desconhecido → `nil` (sem ícone, sem erro).

```lua
Frequency:RegisterIcons({
    pump = "rbxassetid://1234567890",
    logo = "rbxassetid://9876543210",
})
```

`RegisterIcons(map)` ignora entradas cujo nome ou valor não sejam string; nomes já existentes podem ser sobrescritos. Registros persistem até o fim da sessão (não são removidos por `Frequency:Destroy()`).

Onde `Icon` é aceito: `Window.Icon` (logo da titlebar), `Tab.Icon`, `Dropdown` (`Values[i].Icon`), `Notify.Icon`, `Dialog.Icon`.

### Nomes embutidos

```
activity, bell, bolt, box, check, chevron-down, chevron-right, chevron-up,
circle-alert, clock, code, compass, copy, download, eye, flag, folder,
gamepad-2, gauge, globe, house, image, info, keyboard, layers,
layout-dashboard, list, lock, log-out, monitor, moon, mouse-pointer-2,
music, palette, pause, pin, play, plus, power, puzzle, refresh-cw, save,
search, server, settings, shield, sliders-horizontal, sparkles, star, sun,
terminal, timer, trash-2, triangle-alert, type, upload, user, users,
volume-2, wifi, wrench, x, zap
```

Créditos: Lucide (ISC) — asset IDs de `Footagesus/Icons` (MIT).

---

## Temas e tokens

Temas disponíveis: **`Carbon`** (escuro, padrão) e **`Snow`** (claro). O tema (e o `Accent` opcional) é fixado em `CreateWindow`; não há troca em runtime. Nome desconhecido emite `warn` e cai para `Carbon`.

`Accent` pode ser qualquer `Color3`; `OnAccent` é derivado por contraste: luminância `0.2126·R + 0.7152·G + 0.0722·B`; se `> 0.5` → `#0B0C0E`, senão branco. `Accent`/`OnAccent` são usados nas barras do logo, aba ativa, barras de acento e títulos em `Button` `Accent`, trilho/knob do Toggle, preenchimento/knob do Slider, ícone `check`, barra do ProgressBar, barra de toast `Default`, botões `Accent` de Dialog e flash de busca.

### Paletas

| Token | Carbon | Snow |
| --- | --- | --- |
| `Accent` | `#FFFFFF` | `#0B0C0E` |
| `OnAccent` | `#0B0C0E` | `#FFFFFF` |
| `WindowColor` / `WindowTransparency` | `#0B0C0E` / 0.12 | `#F2F3F5` / 0.04 |
| `StrokeColor` / `StrokeTransparency` | `#FFFFFF` / 0.86 | `#0B0C0E` / 0.86 |
| `SurfaceColor` / `SurfaceTransparency` | `#FFFFFF` / 0.94 | `#000000` / 0.955 |
| `ControlColor` / `ControlTransparency` | `#FFFFFF` / 0.93 | `#000000` / 0.94 |
| `ControlHoverTransparency` | 0.89 | 0.90 |
| `TrackColor` / `TrackTransparency` | `#FFFFFF` / 0.86 | `#000000` / 0.85 |
| `PopoverColor` / `PopoverTransparency` | `#0F1013` / 0.02 | `#FFFFFF` / 0 |
| `PopoverStrokeTransparency` | 0.86 | 0.86 |
| `TextPrimary` / `TextPrimaryTransparency` | `#FFFFFF` / 0 | `#0B0C0E` / 0 |
| `TextSecondary` / `TextSecondaryTransparency` | `#FFFFFF` / 0.38 | `#0B0C0E` / 0.38 |
| `TextMuted` / `TextMutedTransparency` | `#FFFFFF` / 0.55 | `#0B0C0E` / 0.55 |
| `Success` / `Warning` / `Error` / `Info` | `#30D158` / `#FFD60A` / `#FF453A` / `#0A84FF` | iguais |
| `ScrimColor` / `ScrimTransparency` | `#000000` / 0.45 | `#000000` / 0.45 |

`TextSecondary` e `TextMuted` compartilham a mesma cor base de `TextPrimary`, diferenciando-se pela transparência.

### Tokens de layout, tipografia e movimento

| Token | Valor |
| --- | --- |
| `Name` | `"Carbon"` ou `"Snow"` |
| `RadiusWindow` / `RadiusCard` / `RadiusRow` / `RadiusControl` / `RadiusSmall` / `RadiusPill` | 20 / 14 / 12 / 10 / 8 / 999 |
| `FontFamily` | `"rbxasset://fonts/families/GothamSSm.json"` |
| `TextTitle` / `TextHeading` / `TextLabel` / `TextBody` / `TextSmall` | 16 / 13 / 14 / 13 / 12 |
| `TitlebarHeight` / `SidebarWidth` | 48 / 208 |
| `RowHeight` / `RowCompactHeight` | 56 / 44 |
| `SectionPadding` / `SectionGap` / `ElementGap` / `ContentPadding` | 10 / 10 / 6 / 16 |
| `MotionFast` / `MotionNormal` | 0.12 / 0.18 |

`window.Theme` expõe todos esses campos já resolvidos (cores como `Color3`).

---

## Persistência e formato do arquivo

Ativada apenas quando `CreateWindow` recebe `Folder = "<nome>"` (string não vazia).

- **Arquivo:** `Frequency/<Folder>.json` (criado no diretório de trabalho do executor).
- **Leitura/escrita:** funções `isfile`, `readfile` e `writefile` do ambiente do executor (`getfenv()`), sempre dentro de `pcall`. Sem essas funções, ou se falharem, a persistência opera só em memória (snapshots continuam funcionando; gravar em disco falha silenciosamente).
- **Carga inicial:** o arquivo é lido em `CreateWindow`, antes de qualquer elemento existir; as flags carregadas valem como valor inicial dos elementos com `Flag`.
- **Gravação:** mudanças de flag (inclusive defaults gravados ao criar elementos com `Flag`, `SetFlag`, `LoadConfig` e `handle.Set`) agendam uma gravação com **debounce de 0.4 s** (só a última gravação agendada roda). `SaveConfig` e `DeleteConfig` gravam imediatamente e cancelam agendamentos pendentes. `window:Destroy()` grava imediatamente qualquer alteração pendente.
- **`Folder = nil` (padrão):** nenhum arquivo é criado ou lido; `SaveConfig`/`LoadConfig`/`DeleteConfig` retornam `false` e `ListConfigs` retorna `{}`.
- **Cópias profundas:** `GetFlags`, `SetFlags`, `SaveConfig` e `LoadConfig` copiam tabelas aninhadas em profundidade; mutações posteriores no objeto retornado ou no snapshot não vazam para o store nem para os snapshots salvos. Flags limpas (`nil`) são preservadas como marcadores `{ "__type": "Nil" }` (veja [Codificação de valores](#codificação-de-valores)).

### Estrutura do JSON

Exemplo ilustrativo (o arquivo real é gravado compacto, sem quebras de linha nem espaços):

```json
{
  "version": 1,
  "flags": {
    "esp": true,
    "range": 200,
    "speed": 16.5,
    "tags": ["a", "b"],
    "color": { "__type": "Color3", "r": 1, "g": 0.5, "b": 0.25 }
  },
  "configs": {
    "pvp": { "esp": true, "range": 320 },
    "farm": { "esp": false, "range": 120 }
  }
}
```

| Campo | Descrição |
| --- | --- |
| `version` | Sempre `1`. Não é validado na leitura. |
| `flags` | Mapa `nome → valor` de todas as flags do store no momento da gravação. |
| `configs` | Mapa `nome → snapshot` criado por `window:SaveConfig(name)`. |

### Codificação de valores

- `Color3` → `{ "__type": "Color3", r = R, g = G, b = B }` com canais em `0..1`; na leitura volta a ser `Color3.new(r, g, b)`.
- Flag limpa (`nil`, ex.: Keybind apagado com `Backspace`/`Set(nil)`) → `{ "__type": "Nil" }`; na leitura volta a ser um marcador de `nil`, então `GetFlag` continua retornando `nil` após recarregar e o valor não reverte para o `Default` do elemento. `Store:Has(flag)` retorna `true` para flags limpas, e `Store:All()`/snapshots preservam esses marcadores; `LoadConfig`/`SetFlag(name, nil)` restauram o estado limpo.
- Snapshots e `GetFlags`/`SetFlags` fazem **cópia profunda** das tabelas: alterar uma tabela aninhada depois de `SaveConfig`/`LoadConfig`/`GetFlags` não corrompe o estado interno nem os snapshots salvos.
- Tabelas → objetos JSON (chaves string/número) ou arrays (chaves inteiras `1..n` consecutivas).
- `number` finito, `string` e `boolean` são gravados como estão.
- Outros tipos (funções, Instances, números não finitos e chaves de tabela que não sejam string/número) fazem a codificação falhar; `Persist` retorna `false` e o arquivo **não** é gravado (a UI continua funcionando; o snapshot em memória permanece).

### Tolerância a dados inválidos

Na leitura, quatro situações descartam o **arquivo inteiro** (todas as flags e configs voltam aos padrões, ou seja, os elementos usam seus `Default`): JSON malformado, raiz que não seja um objeto, número fora do intervalo representável (ex.: `1e999` — `JSON.decode` falha e retorna `nil`) e falha na leitura do arquivo. Nada do conteúdo é aproveitado nesses casos.

Dentro de um objeto JSON válido, entradas com tipo ou estrutura errada são ignoradas individualmente, sem afetar as demais:

- `flags` que não seja objeto → `{}`.
- Valores que não sejam `string`/`number` finito/`boolean`/tabela (por exemplo, `null`) → descartados.
- `{ "__type": "Color3", r, g, b }` com `r`/`g`/`b` não numéricos ou fora de `0..1` → descartado (não vira cor parcial).
- `configs` que não seja objeto → `{}`; snapshots cujo nome não seja string não vazia, ou que não sejam tabela, ou que sejam marcadores `Color3` → descartados.
- Flags desconhecidas são mantidas no store (não causam erro em nenhum elemento) e voltam a ser gravadas.

Em todos os casos de falha, os elementos usam seus valores `Default` e nenhum erro é lançado.
