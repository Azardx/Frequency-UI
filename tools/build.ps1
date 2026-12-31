[CmdletBinding()]
param(
	[Parameter(Mandatory = $true)]
	[ValidateSet("dist", "test", "demo", "smoke")]
	[string]$Mode
)

$ErrorActionPreference = "Stop"

$Root = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)
$RequirePattern = [regex]'require\("([\w\.]+)"\)'
$DistSizeLimit = 200000

function Get-FullPath([string]$RelativePath) {
	return [System.IO.Path]::Combine($Root, $RelativePath.Replace("/", "\"))
}

function Read-TextFile([string]$RelativePath) {
	$full = Get-FullPath $RelativePath
	if (-not [System.IO.File]::Exists($full)) {
		throw "Missing input: $RelativePath"
	}
	$text = [System.IO.File]::ReadAllText($full, [System.Text.Encoding]::UTF8)
	return $text.Replace("`r`n", "`n").Replace("`r", "`n")
}

function Write-TextFile([string]$RelativePath, [string]$Content) {
	$full = Get-FullPath $RelativePath
	$dir = [System.IO.Path]::GetDirectoryName($full)
	if (-not [System.IO.Directory]::Exists($dir)) {
		[void][System.IO.Directory]::CreateDirectory($dir)
	}
	[System.IO.File]::WriteAllText($full, $Content, $Utf8NoBom)
}

function Resolve-ModulePath([string]$Key) {
	if ($Key.Contains(".")) {
		$relative = "src/" + $Key.Replace(".", "/") + ".lua"
		if ([System.IO.File]::Exists((Get-FullPath $relative))) {
			return $relative
		}
	} else {
		$libRelative = "tests/lib/$Key.luau"
		if ([System.IO.File]::Exists((Get-FullPath $libRelative))) {
			return $libRelative
		}
		$srcRelative = "src/$Key.lua"
		if ([System.IO.File]::Exists((Get-FullPath $srcRelative))) {
			return $srcRelative
		}
	}
	throw "Unresolved module '$Key'"
}

function Rewrite-Requires([string]$Source) {
	return $RequirePattern.Replace($Source, '__require("$1")')
}

$TokenPattern = [regex]::new(
	'(?<ws>[ \t\r\n]+)' +
	'|(?<lcomment>--\[(?<leq>=*)\[[\s\S]*?\]\k<leq>\]|--[^\n]*)' +
	'|(?<longstr>\[(?<seq>=*)\[[\s\S]*?\]\k<seq>\])' +
	'|(?<str>"(?:\\[\s\S]|[^"\\\n])*"|''(?:\\[\s\S]|[^''\\\n])*'')' +
	'|(?<bt>`(?:\\[\s\S]|[^`\\])*`)' +
	'|(?<num>0[xX][0-9a-fA-F_]+|0[bB][01_]+|\d[\d_]*(?:\.(?!\.)[\d_]*)?(?:[eE][+-]?\d[\d_]*)?|\.\d[\d_]*(?:[eE][+-]?\d[\d_]*)?)' +
	'|(?<id>[A-Za-z_][A-Za-z0-9_]*)' +
	'|(?<op>\.\.\.|\.\.=|\.\.|==|~=|<=|>=|::|->|\+=|-=|\*=|/=|//=|%=|\^=|//|<<|>>|[+\-*/%^#=~<>{}\[\]().,:;])',
	[System.Text.RegularExpressions.RegexOptions]::Compiled
)

$DangerousPairs = @{}
foreach ($pair in @("..", "==", "~=", "<=", ">=", "::", "->", "+=", "-=", "*=", "/=", "%=", "^=", ".=", "//", "<<", ">>", "[[", "[=", "--")) {
	$DangerousPairs[$pair] = $true
}

function Test-WordCharCode([int]$Code) {
	return (($Code -ge 97 -and $Code -le 122) -or ($Code -ge 65 -and $Code -le 90) -or ($Code -ge 48 -and $Code -le 57) -or $Code -eq 95)
}

function Test-NeedsSeparator([string]$Prev, [bool]$PrevIsNumber, [string]$Next) {
	$p = [int]$Prev[$Prev.Length - 1]
	$n = [int]$Next[0]
	if ((Test-WordCharCode $p) -and (Test-WordCharCode $n)) {
		return $true
	}
	if ($PrevIsNumber -and $n -eq 46) {
		return $true
	}
	if ($Prev -eq "." -and ($n -ge 48 -and $n -le 57)) {
		return $true
	}
	if ($p -eq 46 -and $n -eq 46) {
		return $true
	}
	return $DangerousPairs.ContainsKey(([string][char]$p) + [char]$n)
}

$NonExpressionKeywords = @{}
foreach ($keyword in @("and", "or", "not", "then", "do", "else", "elseif", "if", "while", "until", "for", "in", "function", "local", "repeat", "end", "break", "continue", "goto")) {
	$NonExpressionKeywords[$keyword] = $true
}

function Test-CanEndExpression([string]$Prev, [string]$PrevKind) {
	if ($PrevKind -eq "num" -or $PrevKind -eq "str" -or $PrevKind -eq "longstr" -or $PrevKind -eq "bt") {
		return $true
	}
	if ($PrevKind -eq "id") {
		if ($Prev -eq "return") {
			return $true
		}
		return (-not $NonExpressionKeywords.ContainsKey($Prev))
	}
	if ($PrevKind -eq "op") {
		return ($Prev -eq ")" -or $Prev -eq "]" -or $Prev -eq "}" -or $Prev -eq "...")
	}
	return $false
}

$GlobalNames = New-Object 'System.Collections.Hashtable' ([System.StringComparer]::Ordinal)
foreach ($name in @("and","break","do","else","elseif","end","false","for","function","if","in","local","nil","not","or","repeat","return","then","true","until","while","continue","goto","game","workspace","script","Enum","Instance","Color3","UDim","UDim2","Vector2","Vector3","Font","TweenInfo","ColorSequence","NumberSequence","ColorSequenceKeypoint","NumberSequenceKeypoint","task","warn","require","typeof","tostring","tonumber","pcall","xpcall","setmetatable","getmetatable","pairs","ipairs","next","select","type","string","table","math","os","coroutine","debug","utf8","bit32","buffer","vector","print","error","assert","rawget","rawset","rawequal","rawlen","unpack","loadstring","_G","shared","self")) {
	$GlobalNames[$name] = $true
}

function ConvertTo-MinifiedLuau([string]$Source) {
	$tokens = $TokenPattern.Matches($Source)
	$texts = New-Object 'System.Collections.Generic.List[string]'
	$kinds = New-Object 'System.Collections.Generic.List[int]'
	$newlines = New-Object 'System.Collections.Generic.List[bool]'
	$allIds = New-Object 'System.Collections.Hashtable' ([System.StringComparer]::Ordinal)
	$pos = 0
	$pendingNewline = $false
	foreach ($m in $tokens) {
		if ($m.Index -ne $pos) {
			throw "Minifier: unrecognized character at offset $pos"
		}
		$pos = $m.Index + $m.Length
		$tok = $m.Value
		if ($m.Groups["ws"].Success -or $m.Groups["lcomment"].Success) {
			if ($tok.IndexOf("`n") -ge 0) {
				$pendingNewline = $true
			}
			continue
		}
		$kind = 0
		if ($m.Groups["str"].Success -or $m.Groups["longstr"].Success -or $m.Groups["bt"].Success) {
			$kind = 1
		} elseif ($m.Groups["num"].Success) {
			$kind = 2
		} elseif ($m.Groups["id"].Success) {
			$kind = 3
			$allIds[$tok] = $true
		}
		$texts.Add($tok)
		$kinds.Add($kind)
		$newlines.Add($pendingNewline)
		$pendingNewline = $false
	}
	if ($pos -ne $Source.Length) {
		throw "Minifier: unrecognized character at offset $pos"
	}

	$stack = New-Object 'System.Collections.Generic.List[string]'
	$skip = New-Object 'System.Collections.Generic.List[bool]'
	$counts = New-Object 'System.Collections.Hashtable' ([System.StringComparer]::Ordinal)
	$pendingDo = 0
	$count = $texts.Count
	for ($i = 0; $i -lt $count; $i++) {
		$tok = $texts[$i]
		$kind = $kinds[$i]
		$skipThis = $false
		if ($kind -eq 3) {
			$prev = if ($i -gt 0) { $texts[$i - 1] } else { "" }
			$next = if ($i + 1 -lt $count) { $texts[$i + 1] } else { "" }
			$isField = ($prev -eq "." -or $prev -eq ":" -or $prev -eq "::")
			$isLabel = ($next -eq "::")
			$isTableKey = $false
			if ($next -eq "=" -and ($prev -eq "{" -or $prev -eq "," -or $prev -eq ";") -and $stack.Count -gt 0 -and $stack[$stack.Count - 1] -eq "T") {
				$isTableKey = $true
			}
			$shortName = ($tok.Length -lt 4 -or $tok.StartsWith("_"))
			if ($isField -or $isLabel -or $isTableKey -or $shortName -or $GlobalNames.ContainsKey($tok)) {
				$skipThis = $true
			}
		} else {
			$skipThis = $true
		}
		$skip.Add($skipThis)
		if (-not $skipThis) {
			$counts[$tok] = [int]$counts[$tok] + 1
		}
		switch ($tok) {
			"{" { $stack.Add("T") }
			"}" { if ($stack.Count -gt 0 -and $stack[$stack.Count - 1] -eq "T") { $stack.RemoveAt($stack.Count - 1) } }
			"(" { $stack.Add("P") }
			")" { if ($stack.Count -gt 0 -and $stack[$stack.Count - 1] -eq "P") { $stack.RemoveAt($stack.Count - 1) } }
			"[" { $stack.Add("K") }
			"]" { if ($stack.Count -gt 0 -and $stack[$stack.Count - 1] -eq "K") { $stack.RemoveAt($stack.Count - 1) } }
			"function" { $stack.Add("B") }
			"if" { $stack.Add("B") }
			"for" { $stack.Add("B"); $pendingDo++ }
			"while" { $stack.Add("B"); $pendingDo++ }
			"repeat" { $stack.Add("B") }
			"do" {
				if ($pendingDo -gt 0) {
					$pendingDo--
				} else {
					$stack.Add("B")
				}
			}
			"end" { if ($stack.Count -gt 0 -and $stack[$stack.Count - 1] -eq "B") { $stack.RemoveAt($stack.Count - 1) } }
			"until" { if ($stack.Count -gt 0 -and $stack[$stack.Count - 1] -eq "B") { $stack.RemoveAt($stack.Count - 1) } }
		}
	}

	$candidates = @()
	foreach ($name in $counts.Keys) {
		$c = [int]$counts[$name]
		$save = $c * ($name.Length - 2)
		if ($c -ge 2 -and $save -ge 8) {
			$candidates += [PSCustomObject]@{ Name = $name; Save = $save }
		}
	}
	$candidates = @($candidates | Sort-Object -Property @{ Expression = "Save"; Descending = $true }, @{ Expression = "Name"; Descending = $false })
	$aliasPool = New-Object 'System.Collections.Generic.List[string]'
	$letters = "abcdefghijklmnopqrstuvwxyz"
	for ($a = 0; $a -lt 26; $a++) {
		for ($b = 0; $b -lt 26; $b++) {
			$cand = [string]$letters[$a] + [string]$letters[$b]
			if (-not $allIds.ContainsKey($cand) -and -not $GlobalNames.ContainsKey($cand)) {
				$aliasPool.Add($cand)
			}
		}
	}
	$renames = New-Object 'System.Collections.Hashtable' ([System.StringComparer]::Ordinal)
	$aliasIndex = 0
	foreach ($entry in $candidates) {
		if ($aliasIndex -ge $aliasPool.Count) {
			break
		}
		$renames[$entry.Name] = $aliasPool[$aliasIndex]
		$aliasIndex++
	}

	$sb = New-Object System.Text.StringBuilder($Source.Length)
	$prev = $null
	$prevCanEnd = $false
	$prevIsNumber = $false
	for ($i = 0; $i -lt $count; $i++) {
		$tok = $texts[$i]
		$kind = $kinds[$i]
		if ($kind -eq 3 -and -not $skip[$i] -and $renames.ContainsKey($tok)) {
			$tok = $renames[$tok]
		}
		$kindName = "op"
		if ($kind -eq 1) { $kindName = "str" } elseif ($kind -eq 2) { $kindName = "num" } elseif ($kind -eq 3) { $kindName = "id" }
		$isString = ($kind -eq 1)
		$isNumber = ($kind -eq 2)
		if ($null -ne $prev) {
			$first = [int]$tok[0]
			$startsExpressionCarrier = ($first -eq 40 -or $first -eq 91 -or $first -eq 123 -or $isString)
			if ($newlines[$i] -and $startsExpressionCarrier -and $prevCanEnd) {
				[void]$sb.Append("`n")
			} elseif (Test-NeedsSeparator $prev $prevIsNumber $tok) {
				[void]$sb.Append(" ")
			}
		}
		[void]$sb.Append($tok)
		$prev = $tok
		$prevCanEnd = Test-CanEndExpression $tok $kindName
		$prevIsNumber = $isNumber
	}
	return $sb.ToString()
}

$Modules = New-Object System.Collections.Specialized.OrderedDictionary

function Add-Module([string]$Key) {
	if ($Modules.Contains($Key)) {
		return
	}
	$source = Read-TextFile (Resolve-ModulePath $Key)
	$Modules.Add($Key, $source)
	foreach ($match in $RequirePattern.Matches($source)) {
		Add-Module $match.Groups[1].Value
	}
}

function Add-RawModule([string]$Key, [string]$RelativePath) {
	$source = Read-TextFile $RelativePath
	$Modules.Add($Key, $source)
	foreach ($match in $RequirePattern.Matches($source)) {
		Add-Module $match.Groups[1].Value
	}
}

function Get-Prelude {
	$lines = @(
		"local __modules = {}",
		"local __cache = {}",
		"local __loaded = {}",
		"",
		"local function __require(name)",
		"`tif __loaded[name] then",
		"`t`treturn __cache[name]",
		"`tend",
		"`tlocal loader = __modules[name]",
		"`tif not loader then",
		"`t`terror(`"module not found: `" .. name, 2)",
		"`tend",
		"`t__loaded[name] = true",
		"`tlocal ok, result = pcall(loader, __require)",
		"`tif not ok then",
		"`t`t__loaded[name] = nil",
		"`t`terror(result, 2)",
		"`tend",
		"`t__cache[name] = result",
		"`treturn __cache[name]",
		"end"
	)
	return ($lines -join "`n") + "`n"
}

function Get-ModuleSources {
	$sb = New-Object System.Text.StringBuilder
	foreach ($key in $Modules.Keys) {
		$body = (Rewrite-Requires $Modules[$key]).TrimEnd("`n")
		[void]$sb.Append("`n__modules[`"$key`"] = function(__require)`n")
		[void]$sb.Append($body)
		[void]$sb.Append("`nend`n")
	}
	return $sb.ToString()
}

$AliasAlphabet = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
$DistRequirePattern = [regex]'__require\("([\w\.]+)"\)'
$DistReservedPattern = [regex]'\b(_r|_m|_c|_l|_[A-Za-z0-9])\b'
$DistAliases = [ordered]@{
	"Enum.SortOrder.LayoutOrder" = "_a"
	"Enum.FontWeight.Regular" = "_d"
	"Enum.TextYAlignment.Center" = "_e"
	"Enum.TextXAlignment.Left" = "_f"
	"Enum.FillDirection.Vertical" = "_i"
	"Enum.TextTruncate.AtEnd" = "_j"
	"Enum.FontWeight.Medium" = "_y"
	"Enum.AutomaticSize.Y" = "_H"
	"Enum.AutomaticSize.X" = "_L"
	"Enum.EasingStyle.Quad" = "_O"
	"Enum.EasingDirection.Out" = "_P"
	"Enum.FontWeight.Bold" = "_FB"
	"Enum.TextYAlignment.Top" = "_YT"
	"Enum.TextXAlignment.Right" = "_XR"
	"Color3.fromHSV" = "_HV"
	"UDim2.new" = "_A"
	"UDim2.fromOffset" = "_B"
	"UDim2.fromScale" = "_C"
	"Vector2.new" = "_D"
	"Color3.fromRGB" = "_E"
	"Enum.TextXAlignment" = "_G"
	"Enum.AutomaticSize" = "_J"
	"Enum.FillDirection" = "_K"
	"Enum.HorizontalAlignment" = "_M"
	"Enum.VerticalAlignment" = "_N"
	"table.insert" = "_Q"
	"table.remove" = "_R"
	"table.clear" = "_S"
	"table.find" = "_T"
	"table.concat" = "_U"
	"math.floor" = "_V"
	"math.max" = "_W"
	"math.min" = "_X"
	"math.huge" = "_Y"
	"UDim.new" = "_0"
	"Enum.UserInputType.MouseButton1" = "_1"
	"Enum.UserInputType.Touch" = "_2"
	"ColorSequenceKeypoint.new" = "_3"
	"tostring" = "_4"
	"pcall" = "_5"
	"string.byte" = "_6"
	"string.sub" = "_7"
	"setmetatable" = "_8"
	"Enum.ScaleType.Fit" = "_9"
	"Enum.UserInputType.MouseMovement" = "_Z"
	"Font.new" = "_F"
	"Enum.ApplyStrokeMode.Border" = "_I"
	"Enum.KeyCode" = "_b"
	"NumberSequenceKeypoint.new" = "_g"
	"string.format" = "_h"
	"pairs" = "_k"
	"typeof" = "_n"
	"Enum.ScrollingDirection.Y" = "_o"
	"workspace.CurrentCamera" = "_p"
	"string.char" = "_q"
	"TweenInfo.new" = "_s"
	"Enum.ScreenInsets.CoreUISafeInsets" = "_t"
	"Enum.UserInputType" = "_u"
	"ColorSequence.new" = "_v"
	"tonumber" = "_w"
	"game" = "_x"
	"Enum.ZIndexBehavior.Sibling" = "_z"
	'"Frame"' = "_FR"
	'"UICorner"' = "_UC"
	'"UIStroke"' = "_US"
	'"TextLabel"' = "_TL"
	'"TextButton"' = "_TB"
	'"UIListLayout"' = "_UL"
	'"UIPadding"' = "_UP"
}

function Get-DistAliasLine {
	$names = @()
	$defs = @()
	foreach ($key in $DistAliases.Keys) {
		$names += $DistAliases[$key]
		$defs += $key
	}
	return "local " + ($names -join ",") + " = " + ($defs -join ",")
}

function Convert-DistAliases([string]$Source) {
	foreach ($key in $DistAliases.Keys) {
		$pattern = '(?<![\w.:])' + [regex]::Escape($key) + '(?![\w])'
		$Source = [regex]::Replace($Source, $pattern, $DistAliases[$key])
	}
	return $Source
}

function Get-ModuleAlias([int]$Index) {
	$n = $Index
	$out = ""
	while ($true) {
		$out = [string]$AliasAlphabet[$n % 62] + $out
		$n = [int][Math]::Floor($n / 62) - 1
		if ($n -lt 0) {
			break
		}
	}
	return $out
}

function Get-ModuleAliasMap {
	$map = @{}
	$index = 0
	foreach ($key in $Modules.Keys) {
		$map[$key] = Get-ModuleAlias $index
		$index += 1
	}
	return $map
}

function Get-DistPrelude {
	$lines = @(
		(Get-DistAliasLine),
		"local _m = {}",
		"local _c = {}",
		"local _l = {}",
		"",
		"local function _r(n)",
		"`tif _l[n] then",
		"`t`treturn _c[n]",
		"`tend",
		"`tlocal f = _m[n]",
		"`tif not f then",
		"`t`terror(`"module not found: `" .. n, 2)",
		"`tend",
		"`t_l[n] = true",
		"`tlocal ok, r = _5(f, _r)",
		"`tif not ok then",
		"`t`t_l[n] = nil",
		"`t`terror(r, 2)",
		"`tend",
		"`t_c[n] = r",
		"`treturn _c[n]",
		"end"
	)
	return ($lines -join "`n") + "`n"
}

function Replace-DistRequires([string]$Source, $AliasMap, [string]$OwnerKey) {
	$sb = New-Object System.Text.StringBuilder($Source.Length)
	$last = 0
	foreach ($m in $DistRequirePattern.Matches($Source)) {
		$target = $m.Groups[1].Value
		if (-not $AliasMap.ContainsKey($target)) {
			throw "Unknown required module '$target' in '$OwnerKey'"
		}
		[void]$sb.Append($Source.Substring($last, $m.Index - $last))
		[void]$sb.Append('_r("')
		[void]$sb.Append($AliasMap[$target])
		[void]$sb.Append('")')
		$last = $m.Index + $m.Length
	}
	if ($last -eq 0) {
		return $Source
	}
	[void]$sb.Append($Source.Substring($last))
	return $sb.ToString()
}

function Get-DistModuleSources($AliasMap) {
	$sb = New-Object System.Text.StringBuilder
	foreach ($key in $Modules.Keys) {
		$alias = $AliasMap[$key]
		$withRequires = Rewrite-Requires $Modules[$key]
		$body = (Convert-DistAliases (Replace-DistRequires $withRequires $AliasMap $key)).TrimEnd("`n")
		[void]$sb.Append("`n_m[`"$alias`"] = function(_r)`n")
		[void]$sb.Append($body)
		[void]$sb.Append("`nend`n")
	}
	return $sb.ToString()
}

function Assert-DistSize([string]$Output) {
	$size = $Utf8NoBom.GetByteCount($Output)
	if ($size -gt $DistSizeLimit) {
		$excess = $size - $DistSizeLimit
		[Console]::Error.WriteLine("Size gate failed: dist/FrequencyUI.lua bundle generated $size bytes, limit $DistSizeLimit bytes ($($DistSizeLimit.ToString('N0', [Globalization.CultureInfo]::InvariantCulture))), excess $excess bytes (margin -$excess bytes).")
		exit 1
	}
}

function Get-DistBody {
	$Modules.Clear()
	Add-Module "Init"
	foreach ($key in $Modules.Keys) {
		if ($DistReservedPattern.IsMatch($Modules[$key])) {
			throw "Reserved dist bundle identifier (_r/_m/_c/_l/_A.._Z/_0.._9) occurs in module '$key'"
		}
	}
	$aliasMap = Get-ModuleAliasMap
	$initAlias = $aliasMap["Init"]
	$bundle = (Get-DistPrelude) + (Get-DistModuleSources $aliasMap) + "`nreturn _r(`"$initAlias`")`n"
	$output = ConvertTo-MinifiedLuau $bundle
	Assert-DistSize $output
	return $output
}

function Get-TestFiles {
	$testsDir = Get-FullPath "tests"
	if (-not [System.IO.Directory]::Exists($testsDir)) {
		throw "Missing input: tests/"
	}
	$names = New-Object 'System.Collections.Generic.List[string]'
	foreach ($file in [System.IO.Directory]::GetFiles($testsDir, "*.test.luau")) {
		$names.Add([System.IO.Path]::GetFileName($file))
	}
	$names.Sort([System.StringComparer]::Ordinal)
	if ($names.Count -eq 0) {
		throw "Missing input: no tests/*.test.luau files found"
	}
	return $names
}

function Build-Dist {
	$output = Get-DistBody
	Write-TextFile "dist/FrequencyUI.lua" $output
	Write-Host "Built dist/FrequencyUI.lua"
}

function Build-Test {
	$testFiles = Get-TestFiles
	$Modules.Clear()
	Add-Module "Shim"
	Add-Module "Test"
	foreach ($name in $testFiles) {
		Add-RawModule "tests/$name" "tests/$name"
	}
	$footer = New-Object System.Text.StringBuilder
	[void]$footer.Append("`n__require(`"Shim`").install()`n")
	[void]$footer.Append("local __loadFailed = false`n")
	[void]$footer.Append("local function __runTest(key)`n")
	[void]$footer.Append("`tlocal ok, err = xpcall(function()`n")
	[void]$footer.Append("`t`t__require(key)`n")
	[void]$footer.Append("`tend, function(e)`n")
	[void]$footer.Append("`t`treturn tostring(e)`n")
	[void]$footer.Append("`tend)`n")
	[void]$footer.Append("`tif not ok then`n")
	[void]$footer.Append("`t`t__loadFailed = true`n")
	[void]$footer.Append("`t`tprint(`"LOAD ERROR `" .. key .. `": `" .. err)`n")
	[void]$footer.Append("`tend`n")
	[void]$footer.Append("end`n")
	foreach ($name in $testFiles) {
		[void]$footer.Append("__runTest(`"tests/$name`")`n")
	}
	[void]$footer.Append("__require(`"Test`").finish()`n")
	[void]$footer.Append("if __loadFailed then`n")
	[void]$footer.Append("`terror(`"test load failed`", 0)`n")
	[void]$footer.Append("end`n")
	$output = (Get-Prelude) + (Get-ModuleSources) + $footer.ToString()
	Write-TextFile "build/tests.luau" $output
	Write-Host "Built build/tests.luau"
}

function Get-EmbeddedBundle {
	return "local Frequency = (function()`n" + (Get-DistBody) + "end)()`n`n"
}

function Build-Demo {
	$demoSource = Read-TextFile "examples/DemoHub.luau"
	$frequencyLine = New-Object System.Text.RegularExpressions.Regex('(?m)^local Frequency =[^\n]*\n?')
	$demoSource = $frequencyLine.Replace($demoSource, '', 1)
	$output = (Get-EmbeddedBundle) + $demoSource
	if (-not $output.EndsWith("`n")) {
		$output += "`n"
	}
	Write-TextFile "build/DemoHub.luau" $output
	Write-Host "Built build/DemoHub.luau"
}

function Build-Smoke {
	$smokeSource = Read-TextFile "tests/live/Smoke.luau"
	$output = (Get-EmbeddedBundle) + $smokeSource
	if (-not $output.EndsWith("`n")) {
		$output += "`n"
	}
	Write-TextFile "build/Smoke.luau" $output
	Write-Host "Built build/Smoke.luau"
}

switch ($Mode) {
	"dist" { Build-Dist }
	"test" { Build-Test }
	"demo" { Build-Demo }
	"smoke" { Build-Smoke }
}
