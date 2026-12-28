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
		"`t__cache[name] = loader(__require)",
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

function Get-DistBody {
	$Modules.Clear()
	Add-Module "Init"
	return (Get-Prelude) + (Get-ModuleSources) + "`nreturn __require(`"Init`")`n"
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
