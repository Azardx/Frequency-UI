# Frequency UI

Biblioteca de interface em Luau para scripts e hubs de Roblox: **um único arquivo** (`dist/FrequencyUI.lua`), sem dependências, com API imperativa, temas `Carbon` e `Snow` e foco em custo baixo de FPS.

## O que é

Frequency UI é uma biblioteca de UI para Roblox com API imperativa no estilo WindUI (janela → abas → seções → componentes) e visual "vidro escuro" inspirado no S7x. Tudo é criado por código, sem plugins de Studio, Rojo ou bibliotecas externas:

- **Janela** arrastável pela titlebar (mouse e toque), com auto-fit à viewport, animação de abrir/fechar, botão flutuante opcional e tecla de toggle (`RightShift` por padrão).
- **Sidebar** com busca embutida (filtra elementos por título, descrição, aba e seção; clicar no resultado troca de aba, abre a seção, rola até o elemento e dá um destaque).
- **Seções** colapsáveis em card, com uma ou duas colunas.
- **Componentes:** Toggle, Slider, Dropdown (único e múltiplo), Input, Keybind, ColorPicker, Button, ProgressBar, Paragraph, Divider e Space.
- **Overlays globais:** notificações (toasts), diálogos modais com pilha e suporte a `Esc`, e popovers ancorados (Dropdown/ColorPicker).
- **Flags reativas e persistência opcional:** `GetFlag`/`SetFlag`/`OnFlag`, snapshots nomeados (`SaveConfig`/`LoadConfig`) e arquivo JSON por janela (`Folder`).
- **Robustez:** callbacks protegidos com `pcall` + `warn`, tolerância a JSON corrompido, `Destroy()` idempotente que desconecta tudo.

A referência completa da API está em [`docs/API.md`](docs/API.md).

## Visual

O tema padrão, **Carbon**, é um vidro escuro translúcido (`#0B0C0E` com transparência 0.12) e cantos arredondados (raio 20), com quatro **brackets brancos em L** colados nos cantos por fora do painel — a assinatura visual das referências do S7x. A titlebar de 48 px traz o logo "equalizador" (4 barras verticais na cor de acento), título em destaque, selo de versão e botão fechar.

```text
 ┌ sobreposições (toasts no topo à direita) ───────────────┐
 │                                              [ toast ]  │
 │                                                          │
 │   ┌── painel de vidro escuro, raio 20 ─────────────────┐ │  ← brackets brancos
 │   │ ▮▮▮  Título                          v1.0.0    ×  │ │    em L nos 4 cantos
 │   ├────────────────┬──────────────────────────────────┤ │
 │   │ ⌕ Search…      │  ┌────────────────────────────┐  │ │
 │   │ ┌────────────┐ │  │ ⌄ Seção (card translúcido) │  │ │
 │   │ │ Início   ▮ │ │  │  ▎ Título     [ controle ] │  │ │  ← barra de acento
 │   │ └────────────┘ │  │  ▎ Título     [ controle ] │  │ │    vertical à esquerda
 │   │   Aba 2        │  │    Descrição               │  │ │    da linha (56 px)
 │   │   Aba 3        │  └────────────────────────────┘  │ │
 │   └────────────────┴──────────────────────────────────┘ │
 └──────────────────────────────────────────────────────────┘
```

- **Sidebar (208 px):** campo de busca (`Search…`, 34 px) e lista de abas em linhas de 36 px. A aba ativa é um **botão sólido com cantos arredondados** (raio 10) na cor de acento com texto e ícone em `OnAccent` (no Carbon: fundo branco, texto escuro).
- **Área de conteúdo:** fundo transparente, rolagem própria por aba, padding de 16 px. Cada seção é um card com raio 14, header com chevron e título, e corpo com espaçamento de 6 px (ou grade de 2 colunas).
- **Linhas de controle:** superfície clara translúcida com raio 12, barra de acento vertical 3×16 px à esquerda, título e descrição à esquerda e controle à direita. Altura de 56 px com descrição, 44 px sem.
- **Controles:** Toggle em trilho pill com knob animado; Slider com trilho fino, preenchimento e knob na cor de acento e valor numérico ao lado; Dropdown em botão de 28 px com cantos arredondados (raio 8); Input e Keybind em campos de 28 px; ColorPicker em amostra quadrada que abre o popover; Button em três variantes (`Default`, `Accent`, `Danger`); ProgressBar em trilho pill.
- **Popovers:** flutuam em `OverlayFrame`, acima do body e dentro do painel (acompanham a escala do auto-fit), com scrim transparente que fecha ao clicar fora. Dropdown e ColorPicker se reposicionam ao rolar a página ou arrastar a janela.
- **Snow (tema claro):** vidro claro `#F2F3F5` (transparência 0.04), texto e strokes escuros `#0B0C0E`, superfícies e controles em preto translúcido e acento `#0B0C0E` (a aba ativa fica escura com texto branco). Cores de status são iguais nos dois temas: `Success` `#30D158`, `Warning` `#FFD60A`, `Error` `#FF453A`, `Info` `#0A84FF`.
- **Acento:** qualquer `Color3` em `Accent` recolore barras do logo, aba ativa, barras laterais das linhas, toggles, sliders, progresso, checks e botões de acento; o texto sobre o acento (`OnAccent`) é escolhido automaticamente por contraste.

## Instalação

O entregável é o arquivo único [`dist/FrequencyUI.lua`](dist/FrequencyUI.lua). Em um executor com `loadstring` e `game:HttpGet`:

```lua
local DIST_URL = "https://raw.githubusercontent.com/SEU_USUARIO/Frequency-UI/main/dist/FrequencyUI.lua"
local Frequency = loadstring(game:HttpGet(DIST_URL))()
```

> Troque a URL acima pelo endereço raw do seu repositório depois de publicá-lo (o caminho aponta para `dist/FrequencyUI.lua` na branch principal).

A biblioteca escolhe o destino do `ScreenGui` nesta ordem: `gethui()` (se existir) → `CoreGui` → `PlayerGui` (fallback para ambientes sem executor). Não há dependências nem arquivos extras.

## Exemplo mínimo

```lua
local DIST_URL = "https://raw.githubusercontent.com/SEU_USUARIO/Frequency-UI/main/dist/FrequencyUI.lua"
local Frequency = loadstring(game:HttpGet(DIST_URL))()

local window = Frequency:CreateWindow({ Title = "Meu Hub", Theme = "Carbon" })
local tab = window:Tab({ Title = "Início", Icon = "house" })
local section = tab:Section({ Title = "Visuals", Opened = true })

section:Toggle({ Title = "ESP", Desc = "Destaca jogadores", Flag = "esp",
    Callback = function(v) print("ESP:", v) end })
section:Slider({ Title = "Alcance", Min = 50, Max = 500, Default = 200, Step = 10,
    Suffix = "m", Flag = "range" })
section:Button({ Title = "Aplicar", Variant = "Accent",
    Callback = function()
        Frequency:Notify({ Title = "Pronto", Content = "Configurações aplicadas", Icon = "check", Type = "Success" })
    end })

window:Open()
```

A janela começa **fechada**: sem o `window:Open()` final, abra com `RightShift` ou pelo botão flutuante no canto inferior esquerdo. A primeira aba criada é selecionada automaticamente. `Callback` de componentes só dispara em interação do usuário e quando o valor muda; `Set`, `SetFlag` e `LoadConfig` não chamam `Callback`. `Frequency` aceita ponto ou dois-pontos (`Frequency.CreateWindow(...)` equivale a `Frequency:CreateWindow(...)`).

Para ver todos os componentes juntos, use o demo: [`examples/DemoHub.luau`](examples/DemoHub.luau) (ou o bundle gerado em `build/DemoHub.luau`). Ele usa `Folder = "FrequencyDemo"`, então os botões *Save Profile* e *Load Profile* funcionam de verdade.

## Componentes

Todos os componentes são criados pelos construtores da seção (`section:Toggle{...}`, `section:Slider{...}`, …) e retornam um handle com `Instance` e `Destroy()`. Os interativos também têm `Get()`, `Set(v)` e `OnChanged(fn)` — aceitam **ponto ou dois-pontos** (`toggle.Set(true)` / `toggle:Set(true)`). Campos como `Title`, `Desc` e `Flag` são opcionais.

| Componente | O que faz | Config principal | Handle |
| --- | --- | --- | --- |
| `Button` | Linha clicável; variantes `Default`, `Accent` (preenchido) e `Danger` | `Title`, `Desc?`, `Variant`, `Callback()` | `Instance`, `Destroy()` |
| `Toggle` | Interruptor booleano (linha inteira clicável) | `Title`, `Desc?`, `Default=false`, `Flag?`, `Callback(v)` | `Get()`, `Set(v)`, `OnChanged(fn)`, `Destroy()` |
| `Slider` | Valor numérico arrastável com passo e sufixo | `Title`, `Desc?`, `Min=0`, `Max=100`, `Default=Min`, `Step=1`, `Suffix=""`, `Flag?`, `Callback(v)` | `Get()`, `Set(v)`, `OnChanged(fn)`, `Destroy()` |
| `Dropdown` | Seleção única ou múltipla em popover; itens string ou `{Title, Desc?, Icon?, Value?}` | `Title`, `Desc?`, `Values`, `Default?`, `Multi=false`, `Flag?`, `Callback(v)` | `Get()`, `Set(v)`/`Select(v)`, `Refresh(values)`, `OnChanged(fn)`, `Destroy()` |
| `Input` | Campo de texto de uma linha; confirma ao perder o foco (`FocusLost`) | `Title`, `Desc?`, `Default=""`, `Placeholder=""`, `Flag?`, `Callback(text)` | `Get()`, `Set(v)`, `OnChanged(fn)`, `Destroy()` |
| `Keybind` | Captura a próxima tecla (`Esc` cancela sem fechar diálogos abertos, `Backspace`/`Delete` limpa e o valor limpo persiste) | `Title`, `Desc?`, `Default?`, `Flag?`, `Callback(name)` | `Get()`, `Set(v)`, `OnChanged(fn)`, `Destroy()` |
| `ColorPicker` | Amostra que abre popover com quadrado SV, faixa de matiz e hex | `Title`, `Desc?`, `Default=Color3`, `Flag?`, `Callback(color)` | `Get()`, `Set(color)`, `OnChanged(fn)`, `Destroy()` |
| `ProgressBar` | Barra de progresso com rótulo opcional | `Title?`, `Value=0`, `Max=100` | `Get()`, `Set(v)`, `SetMax(max)`, `Destroy()` |
| `Paragraph` | Texto com quebra de linha automática | `Title?`, `Desc?` | `Instance`, `Destroy()` |
| `Divider` | Linha horizontal de 1 px | — | `Instance`, `Destroy()` |
| `Space` | Espaçador vertical | `Size=4` (px) | `Instance`, `Destroy()` |

Além dos componentes, a biblioteca oferece `Frequency:Notify{...}` (toasts no canto superior direito, até 4 simultâneos, `Dismiss()`) e `Frequency:Dialog{...}` (modal com scrim, botões e fechamento por `Esc`). Detalhes de cada campo e método em [`docs/API.md`](docs/API.md).

## Temas e acento

```lua
local window = Frequency:CreateWindow({
    Theme = "Snow",                              -- "Carbon" (padrão) ou "Snow"
    Accent = Color3.fromRGB(10, 132, 255),       -- opcional; OnAccent é calculado por contraste
})
```

- **`Carbon`** (padrão): vidro escuro `#0B0C0E`, superfícies e controles brancos translúcidos, acento branco.
- **`Snow`**: vidro claro `#F2F3F5`, superfícies e controles pretos translúcidos, acento `#0B0C0E`.
- Tema e acento são **fixados na criação da janela** (não há troca em runtime no v1). Nome de tema desconhecido emite `warn` e usa `Carbon`; `Accent` que não seja `Color3` é ignorado.
- `Frequency:Notify` e `Frequency:Dialog` usam o tema e o modo `LowPower` da última janela criada (ou `Carbon` se nenhuma janela existir).
- Os tokens completos (cores, transparências, raios, tipografia, tempos de animação) estão em [`docs/API.md#temas-e-tokens`](docs/API.md#temas-e-tokens).

## Persistência: `Folder` e `SaveConfig`

Por padrão (`Folder = nil`) a janela **não** persiste nada: `SaveConfig`/`LoadConfig`/`DeleteConfig` retornam `false`, `ListConfigs()` retorna `{}` e nenhum arquivo é escrito. Para ativar, passe um nome de pasta:

```lua
-- continuação do exemplo de instalação (Frequency já está definido)
local window = Frequency:CreateWindow({ Title = "Meu Hub", Folder = "MeuHub" })
local tab = window:Tab({ Title = "Início", Icon = "house" })
local section = tab:Section({ Title = "Visuals" })

local toggle = section:Toggle({ Title = "ESP", Flag = "esp", Default = false })
local slider = section:Slider({ Title = "Alcance", Min = 50, Max = 500, Flag = "range", Default = 200 })

window:SetFlag("esp", true)         -- atualiza o Toggle, sem chamar Callback
print(window:GetFlag("range"))      -- 200 (ou valor carregado do arquivo)
window:OnFlag("esp", function(v) print("esp =", v) end)

window:SaveConfig("pvp")            -- snapshot de todas as flags atuais
window:ListConfigs()                -- { "pvp" }
window:LoadConfig("pvp")            -- faz merge no store; não chama Callback
window:DeleteConfig("pvp")
```

- **Arquivo:** `Frequency/<Folder>.json`, com `{"version": 1, "flags": {...}, "configs": {...}}`. `Color3` é gravado como `{"__type": "Color3", "r": ..., "g": ..., "b": ...}`; uma flag limpa (`nil`, ex.: Keybind apagado) é gravada como `{"__type": "Nil"}` e volta como `nil` ao carregar (não reverte para o `Default`). Snapshots e `GetFlags`/`SetFlags` copiam tabelas aninhadas em profundidade.
- **Flags carregadas** valem como valor inicial dos elementos com `Flag` (têm prioridade sobre `Default`). Elementos sem `Flag` guardam estado local.
- **Gravação:** mudanças de flag são gravadas com debounce de 0,4 s; `SaveConfig`/`DeleteConfig` gravam imediatamente; `window:Destroy()` grava pendências. A leitura/escrita usa `isfile`/`readfile`/`writefile` do executor dentro de `pcall`; sem essas funções, os snapshots funcionam só em memória.
- **Tolerância:** entradas com tipo ou estrutura errada e `Color3` fora de `0..1` são ignoradas individualmente (o elemento usa o `Default`). Já um JSON malformado, incluindo um número fora do intervalo representável como `1e999`, invalida o **arquivo inteiro**: todas as flags e configs voltam aos padrões e nada do arquivo é aproveitado.
- **Serialização:** use apenas `boolean`, `number` finito, `string`, `Color3` e tabelas desses valores em flags; funções e Instances fazem a gravação falhar silenciosamente.
- `LoadConfig` nunca chama `Callback`, mas atualiza os visuais e dispara `OnChanged`/`OnFlag` das flags que mudaram.

Formato completo e regras de retorno em [`docs/API.md#persistência-e-formato-do-arquivo`](docs/API.md#persistência-e-formato-do-arquivo).

## OpenButton

O botão flutuante (pill na parte inferior esquerda, com logo + título) vem **ligado por padrão**. Ele é arrastável pela tela (com clamp nas bordas), alterna a janela quando clicado sem arrastar e fica visível apenas enquanto a janela está fechada.

```lua
Frequency:CreateWindow({ Title = "Meu Hub", OpenButton = true })                 -- padrão
Frequency:CreateWindow({ Title = "Meu Hub", OpenButton = false })                -- sem botão flutuante
Frequency:CreateWindow({ Title = "Meu Hub", OpenButton = { Title = "Menu", OnlyMobile = true } }) -- só em telas de toque
```

O handle fica em `window.OpenButton` (`Instance`, `SetVisible(visible)`, `Destroy()` — métodos de dois-pontos); a janela o cria, mostra/oculta e destrói sozinha. Também é possível abrir/fechar pela tecla de toggle — padrão `RightShift`, configurável com `ToggleKey = Enum.KeyCode.X`, com o nome da tecla (`ToggleKey = "X"`) ou `false` para desligar, e ajustável depois com `window:SetToggleKey(...)`. Um nome desconhecido emite `warn` e desliga a tecla.

## LowPower

`LowPower = true` é um modo de economia para dispositivos fracos. Ele **não** remove recursos nem muda o layout: apenas troca animações por atribuições diretas de propriedade.

```lua
local window = Frequency:CreateWindow({ LowPower = true })
```

O que muda:

- abrir/fechar a janela sem tween de escala (mostra/oculta na hora);
- knob do Toggle e hover do Button sem tween;
- hovers animados removidos nas abas, nos itens do Dropdown e nos resultados da busca;
- `Notify` e `Dialog` aparecem sem animação de entrada;
- busca rola até o elemento sem o flash de destaque.

## Performance

- **Zero loops por frame:** o código não usa `RenderStepped`, `Heartbeat` ou `Stepped`. Toda reatividade é por eventos (`Activated`, `InputBegan`, `FocusLost`, `GetPropertyChangedSignal`) e os tweens são pontuais: abertura/fechamento da janela e de toasts/diálogos (0,12 s e 0,18 s), knob do Toggle (0,12 s), hover do Button (0,12 s) e flash de busca (0,45 s).
- **Sem efeitos caros:** não usa `CanvasGroup`, `UIBlur`, partículas nem `GuiObject.Draggable`; o arrasto da janela e do OpenButton é manual.
- **Abas inativas** ficam apenas com `Scroller.Visible = false` (nunca são recriadas); com a janela fechada, o `ScreenGui` permanece, o `Root` fica invisível e o overlay fechado.
- **Sob demanda:** o popover de Dropdown/ColorPicker só é construído ao abrir; a busca roda apenas no evento de texto e usa um pool de até 40 linhas; menus e listas usam rolagem nativa.
- **Meta de desempenho:** com o demo completo (100 elementos, >= 90), aberto, manter em média **≥ 95% dos FPS** medidos com a UI fechada, sem erros no console. Ative `LowPower = true` para cortar os tweens restantes.

## Como buildar e testar

Pré-requisitos: **PowerShell 5+** e as ferramentas Luau em `%LOCALAPPDATA%\Temp\opencode\luau-tools\` (`luau.exe` e `luau-compile.exe`). O bundler só resolve `require("...")` estático (literal).

```powershell
# Testes unitários do núcleo puro (Signal, Util, JSON, Store, State, Config, Theme, Icons)
powershell -ExecutionPolicy Bypass -File tools\build.ps1 -Mode test
& "$env:LOCALAPPDATA\Temp\opencode\luau-tools\luau.exe" build\tests.luau

# Bundle final: gera dist\FrequencyUI.lua a partir de src\Init.lua
powershell -ExecutionPolicy Bypass -File tools\build.ps1 -Mode dist

# Demo: embute o dist em examples\DemoHub.luau e gera build\DemoHub.luau
powershell -ExecutionPolicy Bypass -File tools\build.ps1 -Mode demo

# Smoke live: embute o dist em tests\live\Smoke.luau e gera build\Smoke.luau
powershell -ExecutionPolicy Bypass -File tools\build.ps1 -Mode smoke

# Checagem de sintaxe (Luau)
& "$env:LOCALAPPDATA\Temp\opencode\luau-tools\luau-compile.exe" --binary build\DemoHub.luau
```

| Modo | Entrada | Saída |
| --- | --- | --- |
| `test` | `tests/lib/{Shim,Test}.luau` + `tests/*.test.luau` | `build/tests.luau` (rode com `luau.exe`; imprime `N passed, 0 failed`) |
| `dist` | `src/Init.lua` e dependências | `dist/FrequencyUI.lua` (commitado) |
| `demo` | `examples/DemoHub.luau` + dist embutido | `build/DemoHub.luau` |
| `smoke` | `tests/live/Smoke.luau` + dist embutido | `build/Smoke.luau` |

`build/` é ignorado pelo git; `dist/` é versionado. Os módulos de núcleo puro (`Signal`, `Util`, `JSON`, `Store`, `State`, `Config`, `Theme`, `Icons`) não tocam globais do Roblox no carregamento, por isso os testes unitários rodam em Luau puro com o shim de `Color3`/`typeof`/`warn`. Os bundles gerados por `-Mode demo` e `-Mode smoke` são executados no cliente Roblox (executor).

O build aplica um gate de tamanho em toda geração do bundle `FrequencyUI` (usado em `dist`, `demo` e `smoke`): se o resultado ultrapassar **156.000 bytes**, o script falha com exit code diferente de zero e informa o tamanho gerado, o limite de 156.000 bytes, o excesso e a margem em bytes. O limite é fixo e não possui bypass.

## Estrutura de pastas

```text
tools/build.ps1                  bundler: -Mode dist|test|demo|smoke
src/Init.lua                     entrada pública: Frequency, CreateWindow, Notify, Dialog, RegisterIcons, Destroy
src/Core/Signal.lua              pub/sub + Connection
src/Core/Util.lua                clamp, snap, deepEqual, copy, safeCall, formatNumber, keyName, contraste
src/Core/JSON.lua                encode/decode JSON em Luau puro
src/Core/Store.lua               store reativo de flags
src/Core/State.lua               estado de um elemento (ligado a flag ou local)
src/Core/Config.lua              snapshots + persistência JSON com fs injetado
src/Core/Theme.lua               tokens Carbon/Snow + acento
src/Core/Icons.lua               mapa curado de ícones Lucide + register/resolve
src/Core/New.lua                 construtor de instâncias
src/Core/Motion.lua              wrapper de TweenService (respeita LowPower)
src/Core/Host.lua                destino do ScreenGui: gethui -> CoreGui -> PlayerGui
src/UI/Overlay.lua               popovers da janela (scrim, posicionamento, fechamento)
src/UI/Row.lua                   linha base (barra de acento, título, descrição, controle)
src/UI/Window.lua                ScreenGui, painel, brackets, titlebar, drag, fit, flags/config, ciclo de vida
src/UI/Sidebar.lua               busca, lista de abas e resultados
src/UI/Tab.lua                   página da aba, botão, Select, Section
src/UI/Section.lua               card colapsável, 1/2 colunas, construtores de elementos, busca
src/UI/Search.lua                índice de busca, resultados, scroll e destaque
src/UI/OpenButton.lua            pill flutuante arrastável que alterna a janela
src/Components/Init.lua          mapa nome -> fábrica de componente
src/Components/*.lua             Button, Toggle, Slider, Dropdown, Input, Keybind, ColorPicker, ProgressBar, Paragraph, Divider, Space
src/Overlays/Layer.lua           ScreenGui global (toasts + diálogos) e pilha do Esc
src/Overlays/Notify.lua          pilha de toasts
src/Overlays/Dialog.lua          card modal
tests/lib/Shim.luau              shim de CLI: Color3, typeof, warn
tests/lib/Test.luau              micro framework de testes
tests/*.test.luau                testes unitários do núcleo
tests/live/Smoke.luau            smoke de integração live
examples/DemoHub.luau            hub de demonstração com todos os componentes
docs/API.md                      referência completa da API (português)
docs/superpowers/                spec e plano de implementação
dist/FrequencyUI.lua             bundle único gerado (commitado)
```

## Créditos

- **Inspiração:** [WindUI](https://github.com/Footagesus/WindUI) pela API imperativa, sidebar com busca e seções em card; visual das referências do **S7x** (vidro escuro translúcido, brackets nos cantos, pills de acento e barras verticais).
- **Ícones:** [Lucide](https://lucide.dev) (licença ISC); os asset IDs embutidos vêm do pacote [Footagesus/Icons](https://github.com/Footagesus/Icons) (licença MIT).
- **Fonte:** Gotham SSm via `rbxasset://fonts/families/GothamSSm.json` (fonte padrão do Roblox).

## Licença

MIT © 2026 Frequency UI contributors. Veja [`LICENSE`](LICENSE).

Avisos completos de licenças de terceiros: [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
