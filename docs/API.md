# Frequency UI — Referência da API

Versão da biblioteca: **1.0.0** (`Frequency.Version`).
Documentação em português; os textos internos da interface (placeholders como `Search…`, `Select…`, `No results`, `Press a key…`, `None`) são em inglês.

## Índice

- [Convenções](#convenções)
- [Frequency](#frequency)
- [Window](#window)
- [OpenButton (window.OpenButton)](#openbutton-windowopenbutton)
- [Tab](#tab)
- [Section](#section)
- [Sidebar (window.Sidebar)](#sidebar-windowsidebar)
- [Search (interno)](#search-interno)
- [Componentes](#componentes)
  - [Button](#button) · [Toggle](#toggle) · [Slider](#slider) · [Dropdown](#dropdown) · [Input](#input) · [Keybind](#keybind) · [ColorPicker](#colorpicker) · [ProgressBar](#progressbar) · [Paragraph](#paragraph) · [Divider](#divider) · [Space](#space)
- [Notify](#notify)
- [Dialog](#dialog)
- [Overlay (window.Overlay)](#overlay-windowoverlay)
- [Ícones](#ícones)
- [Temas e tokens](#temas-e-tokens)
- [Config (window.Config)](#config-windowconfig)
- [Store (window.Store)](#store-windowstore)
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
| `window.Sidebar` | Campos `Instance`, `Window`, `SearchContainer`, `SearchBox`, `SearchIcon`, `TabList`, `Results`, `Tabs`; métodos internos `AddTab(tab)`, `SetActive(activeTab)`, `Destroy()` |
| `window.Config` | `GetFlags()`, `SetFlags(flags)`, `SaveConfig(name, flags)`, `LoadConfig(name)`, `ListConfigs()`, `DeleteConfig(name)`, `Persist()` (`nil` sem `Folder`) |
| `window.Store` | `Get(flag)`, `Has(flag)`, `Set(flag, value)`, `All()`, `Load(snapshot)`, `OnFlag(flag, fn)`, `OnChanged(fn)`, `Destroy()` |
| Handle de componente | `Instance`, `Destroy()`, e nos interativos `Get()`, `Set(value)`, `OnChanged(fn)` (`ProgressBar` não tem `OnChanged`); nos controles com estado `Disabled`: `GetDisabled()`, `SetDisabled(disabled)` |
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
print(conn.Connected) -- boolean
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
| `Accent` | Color3? | `nil` | Sobrescreve a cor de acento do tema; `OnAccent` é recalculado pela regra de contraste WCAG (luminância linear), escolhendo entre `#0B0C0E` e `#FFFFFF`. Valores que não sejam `Color3` são ignorados. |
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
| `Panel` | Frame | `Panel` — vidro com canto arredondado, stroke, titlebar, body e overlay. |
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
| `CapturingKey` | boolean | `true` apenas na janela dona enquanto um `Keybind` dela captura a próxima tecla. Enquanto há captura ativa, a tecla de toggle é suprimida em todas as janelas; o evento que encerra a captura também é suprimido para todas e eventos posteriores voltam ao normal (veja a seção Keybind). |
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

Define a tecla de toggle (`Enum.KeyCode` ou nome da tecla, ex.: `"F"`), ou `false`/`nil` para desligar; nome desconhecido emite `warn` e desliga. A tecla é ouvida em `UserInputService.InputBegan` (eventos com `gameProcessed == true` são ignorados) e alterna a janela via `Toggle()`. Quando várias janelas usam a mesma tecla, cada pressionamento pertence a uma única dona: a janela ativa com essa tecla, ou a de maior ordem de ativação entre as demais; as outras janelas ignoram o evento e apenas uma janela alterna por pressionamento. Enquanto há captura ativa em qualquer janela, a tecla de toggle é suprimida em todas as janelas; o evento de tecla que encerra a captura também é suprimido para todas, e eventos posteriores voltam ao comportamento normal (veja a seção Keybind).

#### `window:Destroy()`

Idempotente. Encerra tweens e arrasto, destrói o overlay, todas as abas e seções, a sidebar, o OpenButton, desconecta sinais, grava alterações de persistência pendentes, destrói o `ScreenGui` e o store, dispara `OnDestroy` e desconecta seus listeners. A janela é removida de `Frequency.windows`.

### Foco e teclado (PC)

Controles com foco por teclado registram-se na ordem de criação da janela. A navegação usa apenas a janela ativa (veja [Múltiplas janelas](#múltiplas-janelas)). A ordem inclui o botão de cada aba na sidebar, o cabeçalho de cada seção, os controles `Button`, `Toggle`, `Slider`, `Input` e `Keybind` visíveis e, por último, o `CloseButton` da titlebar (item final do ciclo `Tab`). Abas não selecionadas, seções recolhidas, itens invisíveis, removidos, destruídos ou `Disabled` ficam fora do ciclo.

- `Tab` avança para o próximo controle focado; `Tab` com `LeftShift` ou `RightShift` pressionado retrocede. Sem foco atual, `Tab` vai ao primeiro item e `Shift+Tab` ao último; a navegação é circular e lista vazia limpa o foco. Itens `Disabled` são pulados; o `CloseButton` é sempre o último item do ciclo normal.
- `Return`, `KeypadEnter` e `Space` ativam o item focado pelo mesmo caminho do clique (`Activated`), preservando `Callback`, `State:Set`, `OnChanged` e `Util.safeCall`. Em `Slider`, essas três teclas não ativam o controle (no-op seguro: não alteram o valor nem chamam `Callback`). No `CloseButton`, fecham a janela via `window:Close()`.
- `Slider` focado é operado por teclado: `Left`/`Down` diminuem 1 `Step`; `Right`/`Up` aumentam 1 `Step`; `PageDown`/`PageUp` diminuem/aumentam `10 * Step`; `Home`/`End` vão a `Min`/`Max`. O ajuste passa por `clamp`/`snap` conforme `Min`, `Max` e `Step` e usa o mesmo caminho de estado do arrasto (`State:Set` → `Store`/flag, `OnChanged`, `Callback` quando o valor muda).
- `Input` focado (o anel aparece na linha) captura o `TextBox` com `Return`, `KeypadEnter` ou `Space`; a confirmação continua acontecendo em `FocusLost` (veja [Input](#input)). Com o `TextBox` focado, a janela ignora as teclas de foco.
- `Keybind` focado (o anel aparece na linha) inicia a captura da próxima tecla com `Return`, `KeypadEnter` ou `Space`. A captura, o commit e o cancelamento mantêm o anel de foco no item; `Escape` cancela sem alterar, `Backspace`/`Delete` limpam e qualquer outra tecla confirma (veja [Keybind](#keybind)).
- O foco é desenhado por um único `UIStroke` compartilhado por janela (`Thickness = 2`, cor `theme.FocusRing`), reposicionado entre os controles sem alterar layout.
- Conflitos: `ToggleKey` tem precedência sobre o foco (se a tecla for o `ToggleKey` da janela, executa `Toggle()` e não navega/ativa/ajusta); `KeyCapture` ativo/consumido suprime a entrada do foco (Tab, Enter/Espaço, teclado do Slider e Escape); `ToggleKey` e `KeyCapture` seguem os guards globais existentes. Com `UserInputService:GetFocusedTextBox() ~= nil`, `Layer.hasDialog()` verdadeiro ou `window.Overlay:IsOpen()` verdadeiro, o foco é limpo e a entrada é ignorada sem navegar/ativar/ajustar.
- `Escape` limpa o foco (desliga o anel) da janela ativa sem fechar a janela. `ToggleKey` mantém a precedência (se Escape for o `ToggleKey` da janela, executa `Toggle()`); `KeyCapture` ativo/consumido suprime a entrada; com `TextBox` focado, `Layer.hasDialog()` ou `window.Overlay:IsOpen()`, o foco é limpo e a entrada é ignorada, então Escape continua com Layer/Search/KeyCapture.
- `Window:SelectTab()` valida o foco (um controle da aba anterior, agora oculto, perde o foco; o botão da aba na sidebar permanece se visível). `Section:SetOpen(false)` valida o foco após esconder o Body. `Close()` e `Destroy()` limpam o foco; `Destroy` de um controle remove seu registro e limpa o foco se era o atual. `Overlay:Open()` guarda o foco da janela e usa o escopo de foco próprio do overlay (veja [Overlay](#overlay-windowoverlay)).
- `SetDisabled(true)` em um controle remove seu item do ciclo `Tab` (quando existe item de foco) e limpa o foco se ele era o atual; `SetDisabled(false)` o devolve ao ciclo.
- Com um `Dialog` aberto, o foco de teclado pertence ao diálogo (veja [Dialog](#dialog)): abrir guarda e limpa o foco atual da janela ativa; `Tab`/`Shift+Tab` percorrem apenas botões habilitados, `Return`/`KeypadEnter`/`Espaço` ativam o botão focado e fechar o diálogo (por botão, `Esc`, scrim ou `Close()`) restaura o foco anterior se a janela, o item e a visibilidade/disabled ainda permitirem. Enquanto o diálogo está aberto, a janela não navega nem ativa por teclado.
- Fora do ciclo: `Dropdown` e `ColorPicker`, resultados de busca, `Notify` (transitório) e `OpenButton` (usa `ToggleKey`). Botões de `Dialog` usam o escopo modal próprio do diálogo. Não há restauração automática de foco de controle ao ativar outra janela por clique/toque; gamepad/console/D-pad não são suportados.

### Múltiplas janelas

O registro de janelas criadas por `Frequency:CreateWindow` é interno e alimenta `Frequency.windows`. Quando há várias janelas abertas:

- A janela **ativa** fica com `Instance.DisplayOrder = 99`; as demais ficam em `10`. `window:Open()` ativa a janela e desativa a anterior.
- Trocar a janela ativa chama `_BlurFocus()` na anterior (o anel de foco some e o foco de controle é limpo) e **não** move o foco de controle para a janela clicada.
- Um pressionamento de ponteiro (`MouseButton1` ou `Touch`, inclusive com `gameProcessed == true`) sobre a janela aberta mais ao topo sob o ponteiro ativa essa janela, considerando a posição do input contra `Root.AbsolutePosition`/`Root.AbsoluteSize` e a ordem (`DisplayOrder` e ordem de ativação) entre janelas sobrepostas. O clique/toque é apenas de ativação: não é consumido e não altera o foco de controle. Com `Layer.hasDialog()` verdadeiro (diálogo aberto), a ativação por ponteiro é ignorada.
- `Close()` de uma janela inativa não altera a janela ativa nem seu `DisplayOrder`. `Close()` da janela ativa promove a janela aberta mais recentemente ativada (maior ordem de ativação) para ativa e `DisplayOrder = 99`, ou deixa nenhuma ativa se não restar outra aberta.
- `Destroy()` segue a mesma promoção da janela ativa, remove a janela do registro e a deixa com `DisplayOrder = 10`; destruir uma janela inativa não altera a ativa.
- O `ToggleKey` continua funcionando mesmo com outra janela ativa (cada janela ouve a própria tecla) e a supressão global por `KeyCapture` é preservada. Quando duas ou mais janelas usam a mesma tecla, a posse é determinística: a janela ativa com essa tecla vence; senão, vence a de maior ordem de ativação; um mesmo pressionamento alterna no máximo uma janela. As teclas de foco só são tratadas pela janela ativa.
- Abrir um `Dialog` guarda e limpa o foco da janela ativa; fechar o diálogo restaura esse foco quando a janela e o item continuam válidos.
- `Notify` e `Dialog` permanecem na camada global de overlays (`Layer`, `DisplayOrder = 100`), acima das janelas ativas (99) e inativas (10).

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
| `window:SaveConfig(name)` | boolean | `false` | Salva um snapshot de **todas** as flags atuais em `configs[name]` (em memória) e chama `Persist()` imediatamente. Retorna `true` se o snapshot foi aceito; `false` se `name` não for string não vazia. O retorno não indica se a gravação em disco teve sucesso. |
| `window:LoadConfig(name)` | boolean | `false` | Faz **merge** do snapshot `configs[name]` no store (flags ausentes no snapshot permanecem). Visuais e `OnChanged`/`OnFlag` são atualizados; `Callback` não é chamado. `true` se carregou; `false` se não existe ou `name` é inválido. Se alguma flag mudar, a atualização do snapshot em memória e a gravação agendada (0.4 s) ocorrem via Store; não grava em disco imediatamente. |
| `window:ListConfigs()` | array | `{}` | Nomes dos snapshots em ordem alfabética. |
| `window:DeleteConfig(name)` | boolean | `false` | Remove o snapshot em memória e chama `Persist()` imediatamente. Retorna `true` se removeu; `false` se não existe ou `name` é inválido. O retorno não indica se a gravação em disco teve sucesso. |

`Folder = nil` (ou string vazia) torna os quatro métodos inertes: retornam `false`/`{}`/`false` e **nenhum arquivo é lido ou escrito**. `Persist()` retorna `false` em falha de escrita/codificação; `SaveConfig`/`DeleteConfig` continuam retornando `true` quando a operação em memória teve sucesso, e o snapshot/flags em memória permanecem.

### Eventos

| Método | Descrição |
| --- | --- |
| `window:OnOpen(fn)` | `fn()` é chamado ao abrir (depois de o painel ficar visível e o OpenButton ser ocultado). Retorna Connection. |
| `window:OnClose(fn)` | `fn()` é chamado ao iniciar o fechamento (depois de fechar o overlay). Retorna Connection. |
| `window:OnDestroy(fn)` | `fn()` é chamado ao final de `Destroy()`. Retorna Connection. |

### Exemplo mínimo (Window → Tab → Section)

```lua
local window = Frequency:CreateWindow({ Title = "Meu Hub", Folder = "meu_hub" })
local tab = window:Tab({ Title = "Home", Icon = "house" })
local section = tab:Section({ Title = "Visuals", Opened = true })
section:Toggle({ Title = "ESP", Desc = "Destaca jogadores", Flag = "esp" })
window:Open()
```

---

## OpenButton (window.OpenButton)

Botão flutuante em formato de pill, arrastável, que abre/fecha a janela ao ser clicado ou tocado. É criado automaticamente pela janela; não existe construtor público nem método em `Frequency`.

### Como acessar / criação

- Configurado em `CreateWindow` pelo campo `OpenButton` (veja [Window](#window)): `true`/`nil` cria com `Title = config.Title or "Frequency"` e `OnlyMobile = false`; `false` desabilita; tabela `{ Title = string?, OnlyMobile = boolean? }` personaliza (`Title` cai para `config.Title` e depois `"Frequency"`; `OnlyMobile == true` só exibe quando `UserInputService.TouchEnabled`).
- Acesse o handle em `window.OpenButton`; é `nil` quando `OpenButton = false` ou após `window:Destroy()`.
- A janela mostra/oculta o botão sozinha: `Open()` chama `SetVisible(false)`, `Close()` chama `SetVisible(true)` e `Destroy()` destrói o handle.

### Campos e métodos

| Campo/Método | Retorno | Descrição |
| --- | --- | --- |
| `Instance` | TextButton | Botão `OpenButton` (pill com logo de 4 barras e título). |
| `Window` | Window | Janela dona. |
| `SetVisible(visible)` | — | Mostra (`true`) ou oculta (`false`) o botão. Método de dois-pontos. Com `OnlyMobile = true`, continua oculto quando `UserInputService.TouchEnabled` é `false`. Ocultar durante um arrasto cancela o arrasto sem alternar a janela. |
| `Destroy()` | — | Idempotente; desconecta listeners, cancela arrasto e destrói o `Instance`. Método de dois-pontos. |

Comportamento: clique/toque sem arrasto (limiar de 4 px) chama `window:Toggle()` ao soltar; arrastar move o botão com mouse esquerdo ou toque, limitado à viewport com margem de 8 px. Não há callbacks próprios. O botão é destruído junto com a janela em `window:Destroy()`.

### Exemplo mínimo

```lua
local window = Frequency:CreateWindow({
    Title = "Meu Hub",
    OpenButton = { Title = "Abrir", OnlyMobile = false },
})
window.OpenButton:SetVisible(true)
```

---

## Tab

```lua
local tab = window:Tab({ Title = "Home", Icon = "house" })
```

| Campo | Tipo | Padrão | Descrição |
| --- | --- | --- | --- |
| `Title` | string | `""` | Texto do botão da aba, título da página e metadado da busca. |
| `Subtitle` | string? | `nil` | Subtítulo opcional exibido sob o título da página (`PageSubtitle`). |
| `Icon` | string? | `nil` | Nome embutido, `rbxassetid://…` ou URL. Nome desconhecido → aba sem ícone (sem erro). |

### Campos do handle

| Campo | Tipo | Descrição |
| --- | --- | --- |
| `Window` | Window | Janela dona. |
| `Title` | string | Título da aba. |
| `Subtitle` | string? | Subtítulo opcional da página. |
| `PageHeader` | Frame | Cabeçalho da página com `PageTitle` (e `PageSubtitle` quando houver `Subtitle`). |
| `Icon` | string? | Valor original de `Icon`. |
| `IconId` | string? | ID resolvido do ícone (ou `nil`). |
| `Index` | number | Posição na lista de abas (1-based; recalculada ao destruir abas). |
| `LayoutOrder` | number | Ordem de layout do botão. |
| `Button` | TextButton | Botão na sidebar (40 px de altura): linha de vidro `Accent` com rótulo e ícone realçados e mini espectro quando ativo; linha limpa com hover suave quando inativo. Participa do foco por teclado (PC); `tab:Destroy()` remove o registro. |
| `Label` | TextLabel | Rótulo do botão. |
| `IconLabel` | ImageLabel? | Ícone do botão, se houver. |
| `Spectrum` | Frame | Mini espectro de quatro barras em `Accent` à direita (visível na aba ativa). |
| `IndexLabel` | TextLabel | Índice de canal `01`..`NN` em pílula à direita (visível na aba inativa; dá lugar ao espectro na ativa). |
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

Card colapsável com cabeçalho clicável (título à esquerda, chevron à direita, divisor hairline) e corpo com os elementos. Linhas de uma coluna são separadas por hairlines e botões (pílulas) recebem espaçamento vertical.

| Campo | Tipo | Padrão | Descrição |
| --- | --- | --- | --- |
| `Title` | string | `""` | Título do card. |
| `Opened` | boolean | `true` | `false` começa recolhida (`Body.Visible = false`). |
| `Columns` | number | `1` | `2` usa grade de duas colunas (células de 44 px). Qualquer valor diferente de `2` usa uma coluna. |

Em `Columns = 2`, o corpo usa um `UIGridLayout` de duas colunas (`CellSize = 0.5, -3` por 44 px, `CellPadding` 6 px). Cada elemento é criado no modo compacto (`_compact`): `Desc` **não é renderizado**, a linha tem 44 px (`RowCompactHeight`), o título fica em uma única linha de 18 px com `TextTruncate.AtEnd` e o controle mantém sua largura fixa à direita (ex.: Slider 190 px; Dropdown e Input 170 px; Toggle 40 px; ColorPicker 28 px). Em células estreitas, títulos longos são truncados e controles largos como Slider, Dropdown e Input ocupam a maior parte da célula, comprimindo o espaço do título. Recolher a seção (`SetOpen(false)` ou clique no cabeçalho) fecha o overlay/popover da janela.

### Campos do handle

| Campo | Tipo | Descrição |
| --- | --- | --- |
| `Window` | Window | Janela dona. |
| `Tab` | Tab | Aba dona. |
| `Title` | string | Título. |
| `Open` | boolean | Estado atual (aberta/recolhida). |
| `Columns` | number | `1` ou `2`. |
| `Instance` | Frame | Card da seção. |
| `Header` | TextButton | Cabeçalho clicável; participa do foco por teclado (PC) pelo mesmo caminho do clique. |
| `Chevron` | ImageLabel | `chevron-down` (aberta) / `chevron-right` (recolhida). |
| `Label` | TextLabel | Rótulo do título. |
| `Body` | Frame | Corpo (visível só quando aberta). |
| `Entries` | array | Entradas de busca registradas por esta seção. |

### Métodos

| Método | Descrição |
| --- | --- |
| `section:SetOpen(open)` | Abre (`open == true`) ou recolhe a seção; recolher fecha o overlay da janela e valida o foco (limpa se estava dentro do Body). |
| `section:IsOpen()` | Retorna `boolean`. |
| `section:Destroy()` | Destrói os elementos, remove as entradas de busca e o card, remove a seção de `Tab.Sections` e remove o Header do foco por teclado. |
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

## Sidebar (window.Sidebar)

Barra lateral da janela: campo de busca, lista de abas e área de resultados da busca. É criada automaticamente por `Window.new`; não há construtor público. Acesse por `window.Sidebar` (fica `nil` após `window:Destroy()`). As abas são adicionadas quando você chama `window:Tab(config)` e estilizadas quando `window:SelectTab(tab)` é chamado.

A navegação segue o visual minimalista quente da biblioteca: fundo `SidebarColor`/`SidebarTransparency` em painel próprio com divisor direito de 1 px, campo de busca em pílula com contorno hairline e o rótulo discreto `Navigation` acima da lista. Cada aba inativa mostra um índice de canal `01`..`NN` em pílula à direita; a aba ativa vira um canal sintonizado — pílula com véu `Accent` (transparência 0.84), rótulo e ícone em `Accent`/`TextPrimary` e mini espectro de quatro barras em `Accent` (5/10/7/12 px) no lugar do índice. Tudo deriva do tema, incluindo `Snow` e `Accent` customizados.

### Campos

| Campo | Tipo | Descrição |
| --- | --- | --- |
| `Instance` | Frame | Frame `Sidebar` (largura `theme.SidebarWidth`, 208 px). |
| `Window` | Window | Janela dona. |
| `SearchContainer` | Frame | Container do campo de busca (fundo `ControlColor`). |
| `SearchBox` | TextBox | Campo de busca (`PlaceholderText = "Search…"`, cor `TextPlaceholder`). Alterar `Text` atualiza os resultados. |
| `SearchIcon` | ImageLabel | Ícone de busca. |
| `TabList` | Frame | Lista vertical de botões de aba (`UIListLayout`). |
| `Results` | ScrollingFrame | Lista de resultados da busca; invisível com busca vazia. |
| `Tabs` | array | Handles de `Tab` na ordem de criação. |

### Métodos (internos, usados pelo Window)

| Método | Retorno | Descrição |
| --- | --- | --- |
| `AddTab(tab)` | — | Chamado por `window:Tab`; adiciona o botão da aba à `TabList` e o handle a `Tabs`. |
| `SetActive(activeTab)` | — | Chamado por `window:SelectTab`; marca `tab.Active` e aplica o estilo ativo/inativo de botão, rótulo, ícone, índice de canal e mini espectro. |
| `Destroy()` | — | Destrói a busca anexada, limpa `Tabs` e destrói `Instance`. Chamado por `window:Destroy()`. |

Não há callbacks próprios. A Sidebar é destruída junto com a janela (`window:Destroy()`).

### Exemplo mínimo

```lua
local sidebar = window.Sidebar
print(#sidebar.Tabs, sidebar.SearchBox.Text)
sidebar.SearchBox.Text = "ESP" -- filtra abas e elementos indexados
```

---

## Search (interno)

A busca é um subsistema interno da `Sidebar` (`src/UI/Search.lua`), não exportado por `Frequency`; não há construtor, método ou campo público para acioná-la diretamente. O caminho público é o campo `window.Sidebar.SearchBox` e o índice `window.SearchEntries`, alimentado pelos elementos com `Title` string criados nas seções.

Comportamento:

- O texto é normalizado com `string.lower(Util.trim(Text))`; busca vazia mostra a `TabList` e oculta `Results`.
- Com texto, a lista de abas é ocultada e `Results` mostra até **40** resultados (linhas de 44 px), casando por substring literal, sem diferenciar maiúsculas/minúsculas, em `Title` e `Desc` do elemento e `Title` da aba e da seção. Só entram entradas de abas/seções vivas com `Element` não nulo. Sem correspondências, exibe o rótulo `No results`.
- Clicar em um resultado limpa o campo de busca, seleciona a aba, abre a seção e, em `task.defer`, rola até o elemento e aplica um flash de destaque (sem flash em `LowPower`).
- `Esc` limpa a busca quando o `SearchBox` está focado.
- O índice é mantido por `Section`: qualquer construtor de elemento com `config.Title` string adiciona uma entrada `{ Title, Desc, Tab, Section, Element }` em `window.SearchEntries` e em `Section.Entries`; `Destroy()` do elemento ou da seção remove a entrada. `window.SearchEntries` é exposto como array.

Métodos/callbacks públicos: nenhum (o controller interno é criado por `Sidebar` e destruído com ela).

### Exemplo mínimo

```lua
local window = Frequency:CreateWindow({ Folder = "meu_hub" })
local tab = window:Tab({ Title = "Home", Icon = "house" })
local section = tab:Section({ Title = "Visuals" })
section:Toggle({ Title = "ESP", Desc = "Destaca jogadores", Flag = "esp" })
window:Open()
window.Sidebar.SearchBox.Text = "ESP" -- a busca reage à mudança de Text
```

---

## Componentes

Todos os componentes são criados pelos construtores da `Section` e retornam um handle com `Instance` (o Frame raiz do componente; `Row` nos controles de linha) e `Destroy()`. Os interativos também têm `Get()`, `Set(value)` e `OnChanged(fn)` — todos aceitam **ponto ou dois-pontos** (`handle.Set(v)` / `handle:Set(v)`). `Title`, `Desc` e `Flag` são opcionais salvo indicação; `Desc` define a altura da linha (56 px com descrição, 44 px sem).

Controles com estado `Disabled` (Button, Toggle, Slider, Input, Keybind, Dropdown e ColorPicker) aceitam `Disabled = true` (booleano estrito; padrão `false`) na configuração e expõem `GetDisabled()`/`SetDisabled(disabled)` no handle (aceitam ponto ou dois-pontos; depois de `Destroy()`, `GetDisabled()` retorna `false` e `SetDisabled` é no-op). Enquanto disabled, o controle bloqueia toda interação do usuário — ponteiro, toque, arrasto, teclado e animações de hover/press —, sai do ciclo de foco por teclado (perdendo o foco se estava focado) e aplica o visual muted com os tokens `Disabled*` (título/descrição da Row, fundo do controle, texto e ícones). `SetDisabled(true)` também fecha popover/arrasto/captura ativos (no Input, libera o TextBox via `pcall`; o `FocusLost` existente confirma o texto pendente uma única vez). `Get`, `Set`, `OnChanged` e `Refresh` programáticos continuam funcionando com o controle disabled, atualizando estado e UI sem disparar `Callback` extras; `SetDisabled(false)` restaura visual e interação preservando o estado. Limitações específicas de cada controle estão nas seções abaixo.

Nos exemplos de componentes abaixo, `section` é uma `Section` criada como no fluxo [Window → Tab → Section](#window).

### Button

Linha inteira clicável (`Row` + overlay transparente). A superfície reage a hover e pressed em `Default`/`Danger`; `Accent` não tem hover, mas tem feedback de pressed com cor própria. Não tem estado, `Flag`, `Get`, `Set` nem `OnChanged`. Com foco por teclado (PC), Return/KeypadEnter/Space disparam o mesmo `Callback` do clique e o anel `FocusRing` indica o foco.

| Config | Tipo | Padrão | Descrição |
| --- | --- | --- | --- |
| `Title` | string | `""` | Texto principal. |
| `Desc` | string? | `nil` | Descrição secundária. |
| `Variant` | `"Default"` \| `"Accent"` \| `"Danger"` | `"Default"` | `Default`: superfície com hover e pressed. `Accent`: preenchimento `Accent`, texto `OnAccent`, sem hover; pressed mantém transparência 0 e troca o fundo para `AccentPressed`. `Danger`: título em `Error`, contorno `ErrorFill` translúcido e superfície com hover e pressed. Botões sem descrição usam pílula (`RadiusPill`); com descrição, raio `RadiusRow`. |
| `Callback` | function? | `nil` | `Callback()` sem argumentos, chamado a cada clique. |
| `Disabled` | boolean | `false` | Estado inicial desabilitado (booleano estrito; só `true` desabilita). |

Handle: `Instance`, `Destroy()`, `GetDisabled()`, `SetDisabled(disabled)`. Não tem `Get`, `Set`, `OnChanged` nem `Flag`.

Disabled: bloqueia clique, hover/press, foco e ativação por teclado (o `Callback` não é chamado); `SetDisabled(false)` restaura o visual da variante e a interação. Não há estado programático para atualizar.

Pressed (mouse esquerdo ou toque) tem prioridade sobre hover. Em `Default`/`Danger` o fundo usa `ControlPressedTransparency`; em `Accent` o fundo troca para `AccentPressed` com `BackgroundTransparency = 0`, preservando o contraste de `OnAccent` (veja [Temas e tokens](#temas-e-tokens)). Ao soltar, a superfície volta ao hover se o ponteiro ainda estiver sobre o botão, ou ao estado normal (em `Accent`, `Accent`); sair durante o pressionamento limpa ambos. As transições usam `MotionFast` (imediatas em `LowPower`). `Destroy()` cancela qualquer pressed pendente.

```lua
local button = section:Button({
    Title = "Aplicar",
    Desc = "Salva as alterações",
    Variant = "Accent",
    Callback = function() print("Aplicado") end,
})
```

### Toggle

Linha inteira clicável; o fundo da linha tem hover (`ControlHoverTransparency`) e pressed (`ControlPressedTransparency`), com pressed tendo prioridade sobre hover. Trilho pill 40×22 com knob animado (0.12 s; sem tween em `LowPower`). Com foco por teclado (PC), Return/KeypadEnter/Space alternam o estado pelo mesmo caminho de `State:Set`, `OnChanged` e `Callback`, com anel `FocusRing`.

| Config | Tipo | Padrão | Descrição |
| --- | --- | --- | --- |
| `Title` | string | `""` | Título. |
| `Desc` | string? | `nil` | Descrição. |
| `Default` | boolean | `false` | Valor inicial quando a flag ainda não existe. |
| `Flag` | string? | `nil` | Flag no store. |
| `Callback` | function? | `nil` | `Callback(value: boolean)` na interação do usuário quando o valor mudou. |
| `Disabled` | boolean | `false` | Estado inicial desabilitado (booleano estrito; só `true` desabilita). |

Handle:

| Método | Retorno | Descrição |
| --- | --- | --- |
| `Get()` | boolean | Valor atual (`not not` do estado). |
| `Set(value)` | — | `state:Set(not not value)`; não chama `Callback`. Aceita ponto ou dois-pontos. |
| `OnChanged(fn)` | Connection | `fn(value, oldValue)`; dispara em qualquer mudança real (inclusive `Set`/`SetFlag`/`LoadConfig`). Aceita ponto ou dois-pontos. |
| `GetDisabled()` | boolean | Estado disabled atual (`false` depois de `Destroy()`). Aceita ponto ou dois-pontos. |
| `SetDisabled(disabled)` | — | Liga/desliga o estado disabled; `SetDisabled(true)` bloqueia interação e remove o foco, `SetDisabled(false)` restaura visual e interação. Aceita ponto ou dois-pontos. |
| `Destroy()` | — | Desconecta tudo e destrói a linha. |

Pressed (mouse esquerdo ou toque) tem prioridade sobre hover; ao soltar, o fundo volta ao hover se o ponteiro permanecer sobre a linha, ou ao normal; sair durante o pressionamento limpa ambos. As transições de superfície usam `MotionFast` (imediatas em `LowPower`) e não alteram o estado, o knob, o trilho nem o `Callback`. `Destroy()` cancela qualquer pressed pendente.

Disabled: bloqueia clique/toque, hover/press, teclado e foco (o item sai do ciclo Tab e perde o foco se estava focado). `Set(true)`/`Set(false)` e `OnChanged` continuam funcionando programaticamente com o visual muted (trilho/knob com tokens `Disabled*`); somente a interação do usuário chama `Callback`.

```lua
local toggle = section:Toggle({
    Title = "ESP",
    Desc = "Destaca jogadores",
    Default = false,
    Flag = "esp",
    Callback = function(value) print("ESP:", value) end,
})
toggle:Set(true)
```

### Slider

Trilho arrastável (140 px) com preenchimento e knob em `Accent` e rótulo de valor com `Suffix`. Participa do foco por teclado (PC) com o anel `FocusRing`.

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
| `Callback` | function? | `nil` | `Callback(value: number)` a cada mudança de valor durante o arrasto ou operação por teclado do usuário. |
| `Disabled` | boolean | `false` | Estado inicial desabilitado (booleano estrito; só `true` desabilita). |

O rótulo usa `formatNumber`: até 3 casas decimais, sem zeros à direita (`200` → `200`, `12.5` → `12.5`).

Teclado (PC): com o `Slider` focado, `Left`/`Down` diminuem 1 `Step`; `Right`/`Up` aumentam 1 `Step`; `PageDown`/`PageUp` diminuem/aumentam `10 * Step`; `Home`/`End` vão a `Min`/`Max`. Todo ajuste passa por `clamp`/`snap` conforme `Min`, `Max` e `Step` e atualiza pelo mesmo caminho do arrasto (`State:Set` → `Store`/flag, `OnChanged`, `Callback` quando o valor muda). `Return`, `KeypadEnter` e `Space` não ativam o `Slider` (no-op seguro: não alteram o valor nem chamam `Callback`).

Handle:

| Método | Retorno | Descrição |
| --- | --- | --- |
| `Get()` | number | Valor atual (se o estado não for número finito, retorna o `Default` ajustado). |
| `Set(value)` | — | Ignora não finitos; aplica `clamp` e `snap` ao passo. Não chama `Callback`. Aceita ponto ou dois-pontos. |
| `OnChanged(fn)` | Connection | `fn(value, oldValue)` em qualquer mudança real. Aceita ponto ou dois-pontos. |
| `GetDisabled()` | boolean | Estado disabled atual (`false` depois de `Destroy()`). Aceita ponto ou dois-pontos. |
| `SetDisabled(disabled)` | — | Liga/desliga o estado disabled; `SetDisabled(true)` cancela arrasto e remove o foco. Aceita ponto ou dois-pontos. |
| `Destroy()` | — | Encerra arrasto, desconecta tudo e destrói a linha. |

Disabled: bloqueia ponteiro/toque, arrasto, teclado e foco; `SetDisabled(true)` cancela um arrasto ativo. `Set(value)` e `OnChanged` programáticos continuam atualizando preenchimento, knob e rótulo com o visual muted, sem chamar `Callback`.

```lua
local slider = section:Slider({
    Title = "Distância",
    Min = 50,
    Max = 500,
    Step = 10,
    Default = 200,
    Suffix = "m",
    Flag = "range",
    Callback = function(value) print("Distância:", value) end,
})
slider:Set(250)
```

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
| `Disabled` | boolean | `false` | Estado inicial desabilitado (booleano estrito; só `true` desabilita). |

Comportamento: único selecionado mostra o `Title` do item (ou `"Select…"` quando `nil` ou quando o valor no store não existe em `Values`); multi mostra `"N selected"` ou `"Select…"`. Com `Values` vazio o botão não abre popover. A lista tem largura 170 e altura máxima 200 (linhas de 34 px, ou 46 px com `Desc`/`Icon`); o item selecionado exibe o ícone `check` em `Accent`. Selecionar no modo único fecha o popover; no multi ele permanece aberto. O popover fecha em clique fora, troca de aba, colapso de seção, fechamento da janela e `Destroy`.

Handle:

| Método | Retorno | Descrição |
| --- | --- | --- |
| `Get()` | any | Único: valor selecionado ou `nil`. Multi: **cópia** do array selecionado. |
| `Set(value)` | — | Único: só aplica se `value ~= nil` e existir em `Values` (não há como limpar para `nil`). Multi: aceita tabela e mantém os valores válidos na ordem de `Values`; não-tabela vira `{}`. Não chama `Callback`. |
| `Select(value)` | — | Mesma função de `Set`. |
| `Refresh(values)` | — | Substitui `Values` (mesmas regras de normalização), fecha o popover e renormaliza a seleção atual (único: se o valor sumiu, escolhe o primeiro item ou `nil`; multi: mantém a interseção válida). Não chama `Callback`. |
| `OnChanged(fn)` | Connection | `fn(value, oldValue)` em qualquer mudança real. Aceita ponto ou dois-pontos. |
| `GetDisabled()` | boolean | Estado disabled atual (`false` depois de `Destroy()`). Aceita ponto ou dois-pontos. |
| `SetDisabled(disabled)` | - | Liga/desliga o estado disabled; `SetDisabled(true)` fecha o popover e bloqueia interação/foco. Aceita ponto ou dois-pontos. |
| `Destroy()` | — | Fecha o popover e destrói a linha. |

Disabled: bloqueia clique/toque, hover, teclado e foco; `SetDisabled(true)` fecha o popover. `Set`, `Select`, `Refresh` e `OnChanged` programáticos continuam funcionando com o visual muted, sem chamar `Callback`. Dropdown é operado apenas por ponteiro/toque e não participa do foco por teclado.

```lua
local dropdown = section:Dropdown({
    Title = "Modo",
    Values = { "Baixo", "Médio", "Alto" },
    Default = "Médio",
    Flag = "modo",
    Callback = function(value) print("Modo:", value) end,
})
```

### Input

Campo de texto de uma linha (`TextBox` 170×28) que confirma o valor em `FocusLost` (quando o campo perde o foco).

| Config | Tipo | Padrão | Descrição |
| --- | --- | --- | --- |
| `Title` | string | `""` | Título. |
| `Desc` | string? | `nil` | Descrição. |
| `Default` | string | `""` | Texto inicial (`tostring(Default or "")`). |
| `Placeholder` | string | `""` | Placeholder exibido quando vazio, renderizado com `TextPlaceholder`. |
| `Flag` | string? | `nil` | Flag no store (string). |
| `Callback` | function? | `nil` | `Callback(text: string)` ao perder o foco, somente se o texto mudou. |
| `Disabled` | boolean | `false` | Estado inicial desabilitado (booleano estrito; só `true` desabilita). |

Handle:

| Método | Retorno | Descrição |
| --- | --- | --- |
| `Get()` | string | Texto atual. |
| `Set(value)` | — | `state:Set(tostring(value or ""))`; não chama `Callback`. Aceita ponto ou dois-pontos. |
| `OnChanged(fn)` | Connection | `fn(value, oldValue)` em qualquer mudança real. Aceita ponto ou dois-pontos. |
| `GetDisabled()` | boolean | Estado disabled atual (`false` depois de `Destroy()`). Aceita ponto ou dois-pontos. |
| `SetDisabled(disabled)` | - | Liga/desliga o estado disabled; `SetDisabled(true)` libera o TextBox focado via `pcall` (o `FocusLost` confirma o texto pendente uma única vez) e bloqueia clique/captura por teclado. Aceita ponto ou dois-pontos. |
| `Destroy()` | — | Desconecta e destrói. |

Foco por teclado (PC): o item fica registrado no `row.Root`; com o item focado, `Return`, `KeypadEnter` ou `Space` chamam `CaptureFocus()` no TextBox (somente se não destruído e não disabled). Com o TextBox focado, o controlador da janela continua ignorando as teclas. O `FocusLost` existente confirma o texto pendente uma única vez. Disabled: `TextEditable = false` e `Active = false`, bloqueia clique e teclado; `SetDisabled(false)` restaura ambos. `Set`/`OnChanged` programáticos continuam atualizando o texto com o visual muted, sem chamar `Callback`.

```lua
local input = section:Input({
    Title = "Apelido",
    Placeholder = "Digite um nome",
    Default = "",
    Flag = "apelido",
    Callback = function(text) print("Apelido:", text) end,
})
```

### Keybind

Botão de controle arredondado (raio 8, `RadiusSmall`) de 110×28 que captura a próxima tecla do teclado.

| Config | Tipo | Padrão | Descrição |
| --- | --- | --- | --- |
| `Title` | string | `""` | Título. |
| `Desc` | string? | `nil` | Descrição. |
| `Default` | Enum.KeyCode \| string? | `nil` | Valor inicial; convertido para o nome da tecla (`"E"`, `"LeftShift"`…). `nil` = `"None"`. |
| `Flag` | string? | `nil` | Flag no store (string ou `nil`). |
| `Callback` | function? | `nil` | `Callback(name: string | nil)` quando a tecla muda por interação do usuário. |
| `Disabled` | boolean | `false` | Estado inicial desabilitado (booleano estrito; só `true` desabilita). |

Interação: clicar no botão inicia a captura (`"Press a key…"`, stroke em `Accent`) e marca `window.CapturingKey = true` (a tecla de toggle da janela é ignorada). `Esc` cancela sem alterar e **não** fecha diálogos abertos nesse instante; `Backspace`/`Delete` limpam para `nil` (confirma se mudou); qualquer outra tecla confirma `KeyCode.Name`. Sem captura, exibe o nome da tecla ou `"None"`. Limpar a tecla grava um marcador `Nil` no snapshot persistido; `LoadConfig`/recarregamento mantêm o Keybind em `nil` (`"None"`) em vez de restaurar o `Default`. Com foco por teclado (PC) no `row.Root`, `Return`/`KeypadEnter`/`Space` iniciam a captura; após commit, cancelamento ou limpeza, o anel de foco permanece no item (sem blur manual).

Cancelamento e captura única: fechar a janela, trocar de aba, recolher a seção do Keybind ou destruir o elemento/janela cancela a captura sem alterar o valor nem chamar `Callback`. Existe no máximo uma captura ativa no cliente; iniciar a captura em outro Keybind cancela a anterior (sem `Callback`) e transfere `window.CapturingKey` para a janela dona. Enquanto há captura ativa, a tecla de toggle de nenhuma janela alterna; o evento de tecla que encerra a captura também é suprimido para todas as janelas, e eventos posteriores voltam ao comportamento normal.

Disabled: bloqueia clique/toque e foco por teclado; `SetDisabled(true)` durante a captura cancela via `KeyCapture` sem commitar a tecla e impede nova captura. `Set`/`OnChanged` programáticos continuam atualizando o botão com o visual muted, sem chamar `Callback`.

Handle:

| Método | Retorno | Descrição |
| --- | --- | --- |
| `Get()` | string? | Nome da tecla ou `nil`. |
| `Set(value)` | — | Aceita nome de tecla (string) ou `Enum.KeyCode`; `nil` limpa. Não chama `Callback`. Aceita ponto ou dois-pontos. |
| `OnChanged(fn)` | Connection | `fn(value, oldValue)` em qualquer mudança real. Aceita ponto ou dois-pontos. |
| `GetDisabled()` | boolean | Estado disabled atual (`false` depois de `Destroy()`). Aceita ponto ou dois-pontos. |
| `SetDisabled(disabled)` | - | Liga/desliga o estado disabled; `SetDisabled(true)` cancela a captura ativa via `KeyCapture` sem commitar tecla e bloqueia nova captura. Aceita ponto ou dois-pontos. |
| `Destroy()` | — | Cancela captura, libera `window.CapturingKey` e destrói. |

```lua
local keybind = section:Keybind({
    Title = "Tecla de pânico",
    Default = "F",
    Flag = "panicKey",
    Callback = function(name) print("Tecla:", name) end,
})
```

### ColorPicker

Amostra de cor 28×28 que abre um popover com quadrado SV 220×130, faixa de matiz 220×12, prévia 22 px e campo hexadecimal.

| Config | Tipo | Padrão | Descrição |
| --- | --- | --- | --- |
| `Title` | string | `""` | Título. |
| `Desc` | string? | `nil` | Descrição. |
| `Default` | Color3 | branco | Cor inicial. Se não for `Color3`, usa `Color3.fromRGB(255, 255, 255)`. |
| `Flag` | string? | `nil` | Flag no store (`Color3`). |
| `Callback` | function? | `nil` | `Callback(color: Color3)` quando a cor muda por interação do usuário (arrastar SV/matiz, ou confirmar hex). |
| `Disabled` | boolean | `false` | Estado inicial desabilitado (booleano estrito; só `true` desabilita). |

Interação: arrastar no quadrado SV ou na faixa de matiz atualiza a cor continuamente e chama `Callback` a cada mudança real. O campo hex (`#RRGGBB`, aceita com ou sem `#`, maiúsculas ou minúsculas) confirma em `FocusLost`; hex inválido reverte para a cor atual. Gravação por matiz (HSV) pode gerar `Color3` com pequenas diferenças de ponto flutuante. O popover fecha em clique fora, troca de aba, colapso de seção, fechamento da janela e `Destroy`.

Handle:

| Método | Retorno | Descrição |
| --- | --- | --- |
| `Get()` | Color3 | Cor atual (ou `Default` se o estado não for `Color3`). |
| `Set(color)` | — | Ignora valores que não sejam `Color3`; não chama `Callback`. Aceita ponto ou dois-pontos. |
| `OnChanged(fn)` | Connection | `fn(value, oldValue)` em qualquer mudança real. Aceita ponto ou dois-pontos. |
| `GetDisabled()` | boolean | Estado disabled atual (`false` depois de `Destroy()`). Aceita ponto ou dois-pontos. |
| `SetDisabled(disabled)` | - | Liga/desliga o estado disabled; `SetDisabled(true)` fecha o popover e bloqueia interação/foco. Aceita ponto ou dois-pontos. |
| `Destroy()` | — | Fecha o popover e destrói a linha. |

Disabled: bloqueia ponteiro/toque, arrasto, hex e foco; `SetDisabled(true)` fecha o popover; `Set`/`OnChanged` programáticos atualizam a amostra com visual muted, sem chamar `Callback`. ColorPicker é operado apenas por ponteiro/toque e não participa do foco por teclado.

```lua
local picker = section:ColorPicker({
    Title = "Cor",
    Default = Color3.fromRGB(10, 132, 255),
    Flag = "cor",
    Callback = function(color) print("Cor:", color) end,
})
```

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

```lua
local bar = section:ProgressBar({ Title = "Progresso", Value = 40, Max = 100 })
bar:Set(75)
```

### Paragraph

Bloco de texto com quebra automática de linha (`TextWrapped` + altura automática).

| Config | Tipo | Padrão | Descrição |
| --- | --- | --- | --- |
| `Title` | string? | `nil` | Título em `TextPrimary`, 14 Medium. |
| `Desc` | string? | `nil` | Texto em `TextSecondary`, 13 Regular. |

Handle: `Instance`, `Destroy()`.

```lua
local paragraph = section:Paragraph({
    Title = "Aviso",
    Desc = "As alterações são salvas na pasta selecionada.",
})
```

### Divider

Linha horizontal de 1 px (`TextPrimary` com transparência 0.9). Não usa configuração.

Handle: `Instance`, `Destroy()`.

```lua
local divider = section:Divider()
```

### Space

Espaçador vertical invisível.

| Config | Tipo | Padrão | Descrição |
| --- | --- | --- | --- |
| `Size` | number | `4` | Altura em pixels; não número, `NaN` ou `±math.huge` → `4`; valor negativo → `0`; os demais valores (inclusive fracionários) são usados como estão. |

Handle: `Instance`, `Destroy()`.

```lua
local space = section:Space({ Size = 12 })
```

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
| `Type` | string | `Default` | Cor da barra de acento: token de status do tema `"Success"`, `"Warning"`, `"Error"` ou `"Info"`; qualquer outro valor (ou ausente) usa `Accent`. |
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
| `Buttons` | array | `{}` | Lista de `{ Title = string?, Variant = "Accent" \| "Danger" \| "Ghost", Disabled = boolean?, Callback = function? }`. Itens que não sejam tabela são ignorados. Variante diferente de `"Accent"`/`"Danger"` usa o estilo padrão (`Ghost`, fundo `Control`). `Disabled = true` (booleano estrito) mantém a cor de fundo da variante, mas aplica `DisabledControlTransparency` ao fundo e `DisabledText`/`DisabledTextTransparency` ao texto; o botão fica com `Active = false`. |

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
- Clicar em um botão fecha o diálogo **antes** de chamar `spec.Callback()` (sem argumentos, protegido por `safeCall`). Botões com `Disabled = true` bloqueiam clique/toque, não fecham o diálogo, não chamam `Callback` e ficam fora do foco por teclado.
- Foco por teclado: abrir um diálogo guarda o foco atual da janela ativa e o limpa (o anel da janela some). `Tab` e `Shift+Tab` percorrem em ciclo apenas os botões habilitados, `Return`/`KeypadEnter`/`Espaço` ativam o botão focado (mesmo caminho do clique) e o anel `FocusStroke` usa `theme.FocusRing`. Sem botões habilitados, essas teclas são no-op. Fechar o diálogo restaura o foco salvo na janela se ela continuar aberta, não destruída, e o item continuar presente, visível e habilitado.
- Cores e fonte vêm de `Frequency.theme` (ou `Carbon` se nenhuma janela existir); `Frequency.lowPower` desliga a animação de entrada. Diálogos simultâneos recebem `ZIndex` crescente sem colisão mesmo após fechar e reabrir.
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
- Reposiciona quando `Anchor.AbsolutePosition`/`AbsoluteSize` ou `Panel.AbsolutePosition`/`AbsoluteSize` mudam (scroll da página, arrasto da janela, mudança de viewport), agrupando várias mudanças do mesmo frame num único reposicionamento agendado (`task.defer`). O conteúdo dos popovers internos não rola junto com a página, mas continua ancorado ao controle.
- Fecha por: clique fora (scrim), `window:Close()`, `window:SelectTab(...)`, colapso de seção, `window:Destroy()`, `Overlay:Destroy()` e `handle.Close()`. Abrir outro popover fecha o anterior (disparando o `OnClose` do anterior).
- `OnClose` é chamado depois da limpeza; quem abriu o popover é responsável por destruir o `Content` (Dropdown e ColorPicker fazem isso no próprio `OnClose`).
- Abrir um popover fecha o anterior antes de validar o novo; se a validação falhar, retorna `nil`.
- Foco com escopo próprio: o Overlay mantém uma lista interna de itens de foco (`_AddFocus(visual, activate, key)`, `_RemoveFocus(item)` e `_ClearFocus()`, no formato `{ v, a, k }`; não é API pública). `Overlay:Open()` guarda o item de foco atual da janela (`prevFocus`) **antes** de chamar `window:_BlurFocus()` e zera a lista de foco do overlay anterior. Enquanto `IsOpen()` for verdadeiro, `_HandleFocusInput` delega a `Overlay:_HandleKey(input)`: o handler `k(key, input)` do item focado do overlay roda primeiro; `Tab`/`Shift+Tab` ciclam os itens focáveis do overlay; `Return`/`KeypadEnter`/`Espaço` ativam o item focado; `Esc` fecha o overlay mesmo quando ele não tem itens de foco. Sem itens, `Tab`/`Return`/`Espaço` não fazem nada e `_HandleKey` retorna `false` (o foco da janela continua limpo).
- `Overlay:Close()`/limpeza: antes de destruir o conteúdo, se o foco atual pertence à lista do overlay, chama `window:_BlurFocus()` e limpa a lista; após o cleanup/`OnClose`, restaura `prevFocus` somente se a janela continua aberta/não destruída, o item ainda está em `_fItems`, não está disabled e é focável, e `window._fCur == nil` (nunca rouba foco). Dropdown e ColorPicker não registram itens de foco no overlay; controles internos de popovers ficam fora do foco por teclado.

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

## Recursos estendidos (opcionais)

Todos os recursos abaixo são opcionais e lazy: uma janela que não os usa não paga custo de criação, conexões ou listeners.

### Config: versão, exportação e importação

- O formato atual grava `version = 2`; arquivos `version = 1` (ou sem versão) são aceitos e migrados identicamente na leitura. Versões desconhecidas/inválidas retornam falha.
- `Config.encodeText(flags, configs)` → string JSON ou `nil` em erro (tabela circular etc.).
- `Config.decodeText(text)` → `flags, configs` ou `nil` para JSON inválido/versão não suportada.
- `config:Export()` → JSON versionado do estado atual; `config:Import(text)` → valida e substitui flags/configs (retorna `bool`).
- Em `Window`: `window:ExportConfig()` inclui flags atuais e todos os configs nomeados; `window:ImportConfig(text, options?)` aceita `{ Flags = boolean, Configs = boolean }` (ambos `true` por padrão), retorna `false` para dados inválidos, e não dispara callbacks de interação. `LoadConfig` e `ImportConfig` limpam o histórico de Undo quando ele está ativo.

### Motion

`Motion.list()` → `{ "Default", "Fast", "Slow", "Instant" }`. `Motion.preset(name, { Scale?, Duration?, Disabled?, EasingStyle?, EasingDirection? })` registra/consulta um preset; `Motion.new(lowPower, preset)`, `motion:SetPreset(preset)`, `motion:Tween(instance, duration, props, easingStyle?, easingDirection?)`. Em `Window`: `config.Motion` (nome ou tabela) e `window:SetMotion(preset)` (retorna a janela). `LowPower`, `Disabled` ou duração zero aplicam as propriedades diretamente.

### Undo/Redo e Store

`Store:EnableHistory(limit?)` (padrão 50, faixa 1..500), `DisableHistory()`, `ClearHistory()`, `CanUndo()`, `CanRedo()`, `Undo()`, `Redo()`. Registra alterações efetivas de `Set` (inclusive tombstones de `nil`); escritas iguais (deepEqual) não são registradas, como já era o contrato do Store. `Undo`/`Redo` usam o mesmo caminho de eventos do Store (OnFlag/OnChanged), mas não executam os `Callback` de interação dos componentes. Na janela: `window:EnableUndo(limit?)`, `DisableUndo()`, `Undo()`, `Redo()`, `CanUndo()`, `CanRedo()`; `config.Undo` (número ou `true`) ativa na criação.

### Command Palette

`window:RegisterCommand({ Title, Desc?, Icon?, Run })` → handle `{ Remove() }`. `window:OpenCommandPalette()`, `CloseCommandPalette()`, `ToggleCommandPalette()`, `IsCommandPaletteOpen()`, `EnableCommandPalette(key?)`, `DisableCommandPalette()`. Em `CreateWindow`, `CommandPalette = "K"` (ou `true`, ou `false`) habilita o atalho `Ctrl + tecla` (padrão `Ctrl+K`). A interface é criada no primeiro uso e lista comandos registrados, abas, entradas de busca (seções/componentes) e configs salvas; navegação com Up/Down, Enter executa, Esc fecha.

### Context Menu

`window:CreateContextMenu({ Items = { { Title, Desc?, Icon?, Disabled?, Callback? } } })` → menu com `Open(x?, y?)`, `Close()`, `IsOpen()`, `SetItems(config)`, `SetOpen(aberto)`, `Destroy()`. Itens também podem ser passados como array direto; `OnClick` é aceito como sinônimo de `Callback`. `window:BindContextMenu(instance, config)` → `{ Menu, Open, Close, Destroy }`, abrindo com botão direito (`MouseButton2`). A interface é criada sob demanda e usa o Layer global com scrim (clique fora fecha) e teclado (Up/Down/Enter/Esc).

### Resize, dock e bounds

`config.Resizable = true` (ou `window:SetResizable(bool)`) cria uma alça 18×18 no canto inferior direito; o arrasto atualiza o tamanho base (mínimo 320×220, máximo 4096×4096) e faz snap de bordas ao soltar. `config.RememberBounds = true` persiste `{ x, y, w, h }` normalizados na flag interna `_freq_bounds` e restaura na criação seguinte.

- `window:GetBounds()` → `x, y, w, h` em pixels do viewport (ou `nil` sem câmera).
- `window:SetBounds(x, y, w, h)` → `bool`; valida números finitos, aplica clamp e persiste se `RememberBounds`.
- `window:Dock(zone)` → `bool`; `"Left"`, `"Right"`, `"Top"`, `"Bottom"`, `"Full"`, `"Center"` (qualquer outro valor centraliza); usa margem 8 e gap 4.

### Componentes

- **Slider:** `Input = true` transforma o rótulo de valor em um `TextBox` editável (aceita vírgula ou ponto decimal, aplica snap Min/Max/Step no `FocusLost`; valor inválido restaura o atual). `Get`, `Set`, `GetDisabled`, `SetDisabled`, `OnChanged`, `Destroy` inalterados.
- **Input:** novas opções `Validate(text)` (retorna truthy ou `false, mensagem`), `Pattern` (padrão Lua; ancorado com `^...$` se não tiver âncoras), `MaxLength` (inteiro > 0) e `ErrorMessage` (padrão de `Locale.invalidValue`). No `FocusLost` inválido não faz commit, exibe erro inline e aumenta a linha em 14 px; valor válido limpa o erro. Handle adiciona `Box`, `ErrorLabel`, `Validate()` (`bool`), `SetError(msg?)`, `GetError()`. `Set` programático continua sem callback e limpa erro.
- **Dropdown:** `Searchable = true` cria campo de busca no topo do popover, filtra por título/descrição (case-insensitive), recalcula alturas/CanvasSize e habilita Up/Down/Enter/Escape com o popover aberto (respeitando `KeyCapture`). `Actions = true` (padrão em multi) adiciona botões `Select all`/`Clear` para os itens visíveis; `Actions = false` desliga. Textos vêm de `Locale`. API existente preservada.
- **ColorPicker:** o campo de hex aceita `#RGB`, `#RRGGBB`, `rgb(r,g,b)` (0..255) e `hsv(h,s,v)` (h em graus, s/v em 0..1); a exibição continua em hex. A conversão HSV usa o modelo padrão de setores; valores s/v são limitados a 0..1.

### Notify, Locale, Strict e Stats

- `Notify` mantém histórico limitado a 100 entradas com `Id`, `Title`, `Content`, `Type`, `Timestamp` e `Dismissed`. APIs em `Frequency`: `GetNotifications()` (cópias), `RemoveNotification(id)`, `ClearNotifications()`. `Notify.history()`, `Notify.remove(id)`, `Notify.clear()` também existem no módulo interno. Não há painel visual de central de notificações nesta versão.
- `Locale`: registro opcional com `Frequency.RegisterLocale(code, strings)`, `Frequency.SetLocale(code)`, `Frequency.GetLocale()`; módulo `Core.Locale` expõe `register`, `set`, `get`, `list`, `t(key, fallback?)`. Inglês é o padrão e fallback; chaves usadas incluem busca, navegação, botões de dropdown, validação e títulos da Command Palette. Elementos já criados não são retraduzidos.
- `Strict`: `Frequency.SetStrict(bool)` liga `Util.checkKeys`, que emite `warn("[Frequency] Strict: unknown option ...")` para chaves desconhecidas. Nesta versão valida `Slider`, `Input` e `Dropdown`; o comportamento padrão (desligado) não muda.
- `Frequency.Stats()` → `{ Windows, Open, Tabs, Components, Connections, Notifications }` calculado sob demanda (sem coleta contínua). `Components` conta componentes vivos via `window._compCount`; `Connections` é a soma de `#window._connections`; `Notifications` é o tamanho do histórico.

### Limitações conhecidas desta versão

Não foram implementados: Runtime Theme Editor (exigiria sistema de re-render/rebind de cores em todos os componentes já criados), listas virtualizadas, UI Inspector visual, docking completo com múltiplas janelas/minimizar/maximizar, e controles separados de RGB/HSV no ColorPicker (apenas entrada textual por enquanto).

## Temas e tokens

Temas disponíveis: **`Carbon`** (escuro, padrão) e **`Snow`** (claro). O tema (e o `Accent` opcional) é fixado em `CreateWindow`; não há troca em runtime. Nome desconhecido emite `warn` e cai para `Carbon`.

`Accent` pode ser qualquer `Color3`; `OnAccent` é derivado pela regra de contraste WCAG: cada canal sRGB é linearizado (`c <= 0.04045 ? c / 12.92 : ((c + 0.055) / 1.055)^2.4`), a luminância relativa é `0.2126·R + 0.7152·G + 0.0722·B` e escolhe-se a cor de maior razão de contraste entre `#0B0C0E` e `#FFFFFF`. `Accent`/`OnAccent` são usados no badge/barras do logo, aba ativa, títulos e ícones ativos, botões `Accent`, trilho/knob do Toggle, preenchimento/knob do Slider, ícone `check`, barra do ProgressBar, barra de toast `Default`, botões `Accent` de Dialog e flash de busca. O estado pressed do `Button` `Accent` usa `AccentPressed = Accent:Lerp(OnAccent, 0.14)`, derivado do `Accent` efetivo (inclusive override); nos dois temas, `OnAccent` sobre `Accent` e `AccentPressed` mantém contraste `>= 4.5:1`.

### Paletas

| Token | Carbon | Snow |
| --- | --- | --- |
| `Accent` | `#EDE0B4` | `#1C1B18` |
| `OnAccent` | `#0B0C0E` | `#FFFFFF` |
| `AccentPressed` | `Accent:Lerp(OnAccent, 0.14)` (`≈ #CDC29D`) | `Accent:Lerp(OnAccent, 0.14)` (`≈ #3C3B38`) |
| `WindowColor` / `WindowTransparency` | `#141413` / 0.04 | `#F4F2ED` / 0.04 |
| `StrokeColor` / `StrokeTransparency` | `#FFFAF0` / 0.88 | `#1C1B18` / 0.86 |
| `SurfaceColor` / `SurfaceTransparency` | `#FFFAF0` / 0.945 | `#000000` / 0.955 |
| `ControlColor` / `ControlTransparency` | `#FFFAF0` / 0.935 | `#000000` / 0.94 |
| `ControlHoverTransparency` | 0.90 | 0.90 |
| `ControlPressedTransparency` | 0.88 | 0.88 |
| `RowHoverTransparency` / `RowPressedTransparency` | 0.93 / 0.90 | 0.92 / 0.88 |
| `TrackColor` / `TrackTransparency` | `#FFFAF0` / 0.88 | `#000000` / 0.85 |
| `PopoverColor` / `PopoverTransparency` | `#1A1917` / 0.02 | `#FCFBF8` / 0 |
| `PopoverStrokeTransparency` | 0.86 | 0.86 |
| `SidebarColor` / `SidebarTransparency` | `#201E1B` / 0.32 | `#EEECE6` / 0.50 |
| `DividerColor` / `DividerTransparency` | `#FFFAF0` / 0.82 | `#0B0C0E` / 0.88 |
| `CardStrokeColor` / `CardStrokeTransparency` | `#FFFAF0` / 0.87 | `#0B0C0E` / 0.88 |
| `ControlStrokeColor` / `ControlStrokeTransparency` | `#FFFAF0` / 0.84 | `#0B0C0E` / 0.86 |
| `GlowColor` / `GlowTransparency` | `Accent` (`#EDE0B4`) / 0.90 | `Accent` (`#1C1B18`) / 0.90 |
| `TextPrimary` / `TextPrimaryTransparency` | `#F5F3EE` / 0 | `#0B0C0E` / 0 |
| `TextSecondary` / `TextSecondaryTransparency` | `#F5F3EE` / 0.34 | `#0B0C0E` / 0.28 |
| `TextMuted` / `TextMutedTransparency` | `#F5F3EE` / 0.43 | `#0B0C0E` / 0.36 |
| `DisabledText` / `DisabledTextTransparency` | `#F5F3EE` / 0.68 | `#0B0C0E` / 0.61 |
| `DisabledControlTransparency` | 1 | 1 |
| `DisabledIconTransparency` | 0.64 | 0.58 |
| `TextPlaceholder` | `#A8A49C` | `#4A4F57` |
| `Success` / `Warning` / `Error` / `Info` | `#30D158` / `#FFD60A` / `#FF9E96` / `#6CB8FF` | `#0A5E27` / `#6B4A00` / `#A31B16` / `#0B4A91` |
| `FocusRing` | `Accent` (`#EDE0B4`) | `Accent` (`#1C1B18`) |
| `ErrorFill` / `OnError` | `#FF5A50` / `#0B0C0E` | `#C62828` / `#FFFFFF` |
| `ScrimColor` / `ScrimTransparency` | `#000000` / 0.45 | `#000000` / 0.45 |

`TextSecondary` e `TextMuted` compartilham a mesma cor base de `TextPrimary`, diferenciando-se pela transparência. `TextPlaceholder` é uma cor opaca dedicada, distinta de `TextPrimary`/`TextSecondary`, usada nos placeholders de `Input`, `ColorPicker` e da busca da `Sidebar`. `Success`/`Warning`/`Error`/`Info` são cores de foreground (texto/ícone); `ErrorFill` é preenchimento de ações/barras de perigo e `OnError` é o conteúdo sobre `ErrorFill`. `ControlPressedTransparency` é o estado pressionado de `Button` `Default`/`Danger` e `Toggle`, mais opaco que hover e normal; `AccentPressed` é o fundo opaco do pressed do `Button` `Accent` (derivado de `Accent` e `OnAccent`, sem usar `ControlPressedTransparency`). Os tokens aditivos de superfície (`Sidebar*`, `Divider*`, `CardStroke*`, `ControlStroke*`, `Glow*`, `RowHoverTransparency`, `RowPressedTransparency`) mantêm as cores-base dos temas e alimentam o visual quente e minimalista: a Sidebar recebe fundo próprio, divisor direito, busca em pílula, rótulo `Navigation`, índice em pílula na aba inativa e mini espectro na ativa; cards e linhas usam separadores hairline; os controles (`Input`, `Dropdown`, `Keybind`, `Slider`, `Toggle`, `Tab`) usam pílulas e strokes de baixa opacidade; e o logo fica sobre um badge translúcido. `GlowColor` deriva de `Accent` e `FocusRing` também deriva de `Accent`, usado pelo anel `UIStroke` compartilhado da janela para indicar o foco de teclado (PC). Os tokens `Disabled*` são aditivos e derivados sem alterar os tokens existentes: `DisabledText` usa a mesma cor de `TextMuted`; `DisabledTextTransparency = min(1, TextMutedTransparency + 0.25)`; `DisabledControlTransparency = min(1, ControlTransparency + 0.30)`; `DisabledIconTransparency = min(1, TextSecondaryTransparency + 0.30)`. Eles são aplicados ao título/descrição da Row, ao fundo/texto/ícones de controles desabilitados e aos botões desabilitados de `Dialog`.

O contraste é avaliado na composição alfa real: `Window` sobre backdrops `#000000`, `#808080` e `#FFFFFF`, e `Surface`/`Control` (incluindo hover e pressed)/`Popover` sobre `Window`. `TextPrimary`, `TextSecondary`, `TextMuted`, `TextPlaceholder` e os foregrounds de status `Success`/`Warning`/`Error`/`Info` mantêm `>= 4.5:1` em ambos os temas; preenchimentos/gráficos de status como `ErrorFill` mantêm `>= 3:1` contra as superfícies; `OnError` sobre `ErrorFill` e `OnAccent` sobre `Accent`/`AccentPressed` mantêm `>= 4.5:1`. `FocusRing` mantém >= 3:1 contra Window, Surface, Control, ControlHover, ControlPressed e Popover nos dois temas e nos três backdrops de teste.

### Tokens de layout, tipografia e movimento

| Token | Valor |
| --- | --- |
| `Name` | `"Carbon"` ou `"Snow"` |
| `RadiusWindow` / `RadiusCard` / `RadiusRow` / `RadiusControl` / `RadiusSmall` / `RadiusPill` | 16 / 14 / 12 / 10 / 8 / 999 |
| `FontFamily` | `"rbxasset://fonts/families/GothamSSm.json"` |
| `TextTitle` / `TextHeading` / `TextLabel` / `TextBody` / `TextSmall` | 16 / 13 / 14 / 13 / 12 |
| `TitlebarHeight` / `SidebarWidth` | 48 / 208 |
| `RowHeight` / `RowCompactHeight` | 56 / 44 |
| `SectionPadding` / `SectionGap` / `ElementGap` / `ContentPadding` | 12 / 10 / 8 / 16 |
| `MotionFast` / `MotionNormal` | 0.12 / 0.18 |

`window.Theme` expõe todos esses campos já resolvidos (cores como `Color3`).

---

## Config (window.Config)

Módulo de núcleo interno (`src/Core/Config.lua`) responsável pelo arquivo JSON de persistência. Não é exportado por `Frequency`; a instância pública fica em `window.Config` quando `CreateWindow` recebe `Folder` string não vazia (caso contrário é `nil`). Normalmente use os métodos da Window (`SaveConfig`, `LoadConfig`, `DeleteConfig`, `ListConfigs`).

### Como acessar / criação

`Window.new` cria `Config.new({ folder = Folder, read = defaultRead, write = defaultWrite })` quando `Folder` é uma string não vazia. `defaultRead`/`defaultWrite` usam `isfile`, `readfile` e `writefile` de `getfenv()` dentro de `pcall`. Na criação, se houver arquivo legível, ele é decodificado antes de o Store receber `GetFlags()`; por isso as flags carregadas já valem para os elementos criados depois.

### Campo e métodos

| Membro | Retorno | Descrição |
| --- | --- | --- |
| `path` | string? | `"Frequency/<Folder>.json"` (em `window.Config` é sempre string; uma instância interna sem `folder` teria `nil`). |
| `GetFlags()` | table | Cópia profunda das flags em memória. |
| `SetFlags(flags)` | — | Substitui as flags em memória por uma cópia profunda; valor não-tabela vira `{}`. Não valida nem grava em disco. |
| `SaveConfig(name, flags)` | boolean | Guarda `flags` (cópia profunda) em `configs[name]` **em memória** e retorna `true`; `false` se `name` não for string não vazia ou `flags` não for tabela. Não grava em disco. |
| `LoadConfig(name)` | table? | Cópia profunda do snapshot salvo ou `nil` se não existir/nome inválido. Não altera o Store nem grava em disco. |
| `ListConfigs()` | array | Nomes dos snapshots em ordem alfabética. |
| `DeleteConfig(name)` | boolean | Remove o snapshot **em memória** e retorna `true`; `false` se inválido/inexistente. Não grava em disco. |
| `Persist()` | boolean | Codifica `{ version = 1, flags, configs }` (JSON compacto) e chama `write(path, content)` dentro de `pcall`. Retorna `true` se a escrita retornar valor verdadeiro; `false` se `path`/`write` faltarem, se a codificação falhar (valor não serializável, tabela circular etc.) ou se `write` lançar erro/retornar falso. Não lança erro. |

`Config:SaveConfig`, `LoadConfig` e `DeleteConfig` operam apenas em memória; quem grava em disco é `Persist()` (ou os métodos da Window, que o chamam). `Window:SaveConfig` e `Window:DeleteConfig` chamam a persistência imediatamente após a operação em memória, mas retornam apenas o resultado da operação em memória: uma falha de escrita em disco (`Persist()` retornando `false`) não altera esse retorno e mantém o estado/snapshot em memória. `Window:LoadConfig` aplica o snapshot no Store e retorna `true`; se os valores mudarem, o Store notifica e a janela agenda a gravação com debounce de 0.4 s (não é gravação imediata). Detalhes do arquivo e limites em [Persistência e formato do arquivo](#persistência-e-formato-do-arquivo).

Ciclo de vida: criado em `Window.new` quando `Folder` está definido; não tem `Destroy()`; permanece em `window.Config` até a janela ser destruída. No `Window:Destroy()`, se houver alteração pendente, a janela sincroniza `SetFlags(Store:All())` e chama `Persist()` uma última vez (o retorno é ignorado). Não há callbacks.

### Exemplo mínimo

```lua
local window = Frequency:CreateWindow({ Folder = "meu_hub" })
local config = window.Config
if config ~= nil then
    print(config.path) -- Frequency/meu_hub.json
    print(config:ListConfigs())
    config:SetFlags(config:GetFlags()) -- altera apenas o estado em memória
    print("persistiu:", config:Persist())
end
```

---

## Store (window.Store)

Módulo de núcleo interno (`src/Core/Store.lua`) que mantém as flags reativas da janela. Não é exportado por `Frequency`; a instância fica em `window.Store` e é usada internamente pelos elementos com `Flag`. Para o uso comum prefira `window:GetFlag`, `window:SetFlag` e `window:OnFlag`.

### Como acessar / criação

Criado por `Window.new`; `window:Destroy()` chama `Store:Destroy()`. Não há campos públicos documentados além dos métodos abaixo.

### Métodos

| Método | Retorno | Descrição |
| --- | --- | --- |
| `Get(flag)` | any | Valor atual ou `nil` (também para `flag == nil`). Flags limpas para `nil` retornam `nil`. |
| `Has(flag)` | boolean | `true` se a flag existe no store, inclusive uma flag limpa para `nil` (marcador interno). |
| `Set(flag, value)` | boolean | Retorna `true` se mudou; `false` se `flag == nil`, store destruído ou valor igual (identidade ou deep-equal, tabelas e `Color3` inclusive). Grava `nil` como marcador interno, atualiza e notifica sincronamente `OnFlag(flag)` e `OnChanged` (com fila para reentrância). |
| `All()` | table | Cópia rasa (`Util.copy`) do mapa bruto de flags; flags limpas aparecem como marcador interno de `nil`; tabelas aninhadas são compartilhadas, não copiadas em profundidade. |
| `Load(snapshot)` | — | Aplica cada par `flag, valor` via `Set` (desembrulha marcadores de `nil`); não retorna valor. |
| `OnFlag(flag, fn)` | Connection | `fn(value, oldValue)` a cada mudança real da flag. Se `flag == nil` ou o store estiver destruído, retorna conexão inerte (`Connected = false`, `Disconnect()` vazio). |
| `OnChanged(fn)` | Connection | `fn(flag, value, oldValue)` a cada mudança real de qualquer flag. |
| `Destroy()` | — | Idempotente; limpa a fila e desconecta todos os listeners. Depois disso `Set`/`Load` viram no-op, `OnFlag` retorna conexão inerte e `Get`/`Has` continuam lendo o mapa. |

Conexões têm `Connected` e `Disconnect()` (veja [Conexões](#conexões)); os callbacks são chamados via `pcall`/`warn`. A ligação com persistência é feita pela janela: cada mudança no Store atualiza `window.Config:SetFlags(Store:All())` e agenda gravação com debounce de 0.4 s (quando `Folder` está definido).

### Exemplo mínimo

```lua
local store = window.Store
local connection = store:OnFlag("esp", function(value, oldValue)
    print("esp:", oldValue, "->", value)
end)
store:Set("esp", true)
print(store:Get("esp"), store:Has("esp"))
connection:Disconnect()
```

---

## Persistência e formato do arquivo

Ativada apenas quando `CreateWindow` recebe `Folder = "<nome>"` (string não vazia).

- **Arquivo:** `Frequency/<Folder>.json` (criado no diretório de trabalho do executor).
- **Leitura/escrita:** funções `isfile`, `readfile` e `writefile` do ambiente do executor (`getfenv()`), dentro de `pcall`. A escrita padrão considera sucesso quando a chamada a `writefile` termina sem erro (o valor retornado por `writefile` não é inspecionado); sem essas funções, ou se lançarem erro, a persistência opera só em memória: o estado e os snapshots continuam funcionando, `Persist()` retorna `false` e a falha é silenciosa. Veja [Config (window.Config)](#config-windowconfig).
- **Carga inicial:** o arquivo é lido em `CreateWindow`, antes de qualquer elemento existir; as flags carregadas valem como valor inicial dos elementos com `Flag`.
- **Snapshot em memória vs. disco:** cada mudança de flag no Store (inclusive defaults gravados ao criar elementos com `Flag`, `SetFlag`, `handle.Set`, `LoadConfig` e interações) marca a janela como dirty e agenda (se ainda não houver um agendamento pendente) uma gravação em disco com atraso de **0.4 s** (`task.delay`). A cópia profunda `window.Config:SetFlags(Store:All())` só acontece no flush agendado, em `SaveConfig`/`DeleteConfig` (`Persist()` imediato) e em `Destroy()` quando há alteração pendente; várias mudanças dentro da janela de 0.4 s viram um único snapshot/gravação.
- **`SaveConfig`/`DeleteConfig`/`LoadConfig`:** `window:SaveConfig` e `window:DeleteConfig` copiam o snapshot e chamam `Persist()` imediatamente, cancelando agendamentos pendentes pela geração; seus retornos booleanos indicam apenas se o snapshot foi salvo/removido em memória, e uma falha de escrita (`Persist()` retornando `false`) não é propagada. `window:LoadConfig` faz merge no Store e retorna `true`/`false`; se os valores mudarem, o Store marca dirty e agenda o flush de 0.4 s, sem gravação imediata. `window:Destroy()` grava imediatamente se houver alteração pendente.
- **`Folder = nil` (padrão):** nenhum arquivo é criado ou lido; `SaveConfig`/`LoadConfig`/`DeleteConfig` retornam `false` e `ListConfigs` retorna `{}`.
- **Cópias profundas:** `GetFlags`, `SetFlags`, `SaveConfig` e `LoadConfig` copiam tabelas aninhadas em profundidade; mutações posteriores no objeto retornado ou no snapshot não vazam para o store nem para os snapshots salvos. Flags limpas (`nil`) são preservadas como marcadores `{ "__type": "Nil" }` (veja [Codificação de valores](#codificação-de-valores)).

### Estrutura do JSON

Exemplo ilustrativo (o arquivo real é gravado compacto, sem quebras de linha nem espaços):

```json
{
  "version": 2,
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
| `version` | Gravado como `2`; leitura aceita `1` ou ausente (migração identidade) e rejeita versões inválidas ou maiores que `2`. |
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
