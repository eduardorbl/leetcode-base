#Requires -Version 5.1
<#
============================================================================
LeetCode-style C++ Test Runner (run_tests.ps1)
----------------------------------------------------------------------------
Structure:
  main.cpp
  input\*.txt
  output\*.txt  (matching names)
  run_tests.ps1

Run:
  powershell -File .\run_tests.ps1

Options:
  -Rebuild
  -Strict
  -TimeoutMs 10000
  -Sources main.cpp,utils.cpp
  -Pattern "*.in"
  -ShowInputPreview
  -MaxPreviewBytes 4096
  -MaxPreviewLines 60
  -MaxLinePreviewChars 160
  -MaxInputPreviewBytes 1024
============================================================================
#>

[CmdletBinding()]
param(
    [string]$InputDir   = "input",
    [string]$OutputDir  = "output",
    [string]$Exe        = "main.exe",
    [string[]]$Sources  = @("main.cpp"),
    [string]$Compiler   = "C:\msys64\ucrt64\bin\g++.exe",
    [string]$CppStd     = "c++17",
    [string[]]$CxxFlags = @("-O2", "-g", "-Wall", "-Wextra"),
    [int]$TimeoutMs     = 5000,
    [switch]$Rebuild,
    [switch]$Strict,
    [string]$Pattern    = "*.txt",
    [switch]$ShowInputPreview,
    [int]$MaxPreviewBytes = 4096,
    [int]$MaxPreviewLines = 60,
    [int]$MaxLinePreviewChars = 160,
    [int]$MaxInputPreviewBytes = 1024
)

# -------------------------- printing utilities -------------------------------
function Write-Section([string]$title) {
    Write-Host ""
    Write-Host ("=" * (10 + $title.Length)) -ForegroundColor DarkCyan
    Write-Host ("== " + $title)             -ForegroundColor DarkCyan
    Write-Host ("=" * (10 + $title.Length)) -ForegroundColor DarkCyan
}

function Write-Info([string]$title, [hashtable]$hash) {
    Write-Host "[Info] $title" -ForegroundColor Cyan
    $maxLen = ($hash.Keys | ForEach-Object { $_.Length } | Measure-Object -Maximum).Maximum
    foreach ($k in ($hash.Keys | Sort-Object)) {
        Write-Host ("  {0,-$maxLen}: {1}" -f $k, $hash[$k])
    }
}

# ------------------------ text normalization & diff --------------------------
function Normalize-Text([string]$s, [switch]$TrimTrailing = $true, [switch]$NormalizeEol = $true) {
    if ($null -eq $s) { return "" }
    $t = $s
    if ($NormalizeEol) {
        $t = $t -replace "`r`n", "`n"
        $t = $t -replace "`r", "`n"
    }
    if ($TrimTrailing) {
        $t = ($t -split "`n" | ForEach-Object { $_.TrimEnd() }) -join "`n"
    }
    return $t
}

function Get-DiffDetail([string]$expected, [string]$actual) {
    $a = $expected -split "`r?`n", -1
    $b = $actual   -split "`r?`n", -1
    $max = [Math]::Max($a.Count, $b.Count)
    for ($i = 0; $i -lt $max; $i++) {
        $al = if ($i -lt $a.Count) { $a[$i] } else { "" }
        $bl = if ($i -lt $b.Count) { $b[$i] } else { "" }
        if ($al -ne $bl) {
            $minLen = [Math]::Min($al.Length, $bl.Length)
            $idx = 0
            while ($idx -lt $minLen -and $al[$idx] -eq $bl[$idx]) { $idx++ }
            return [pscustomobject]@{
                LineNumber   = $i + 1
                ExpectedLine = (if ($i -lt $a.Count) { $a[$i] } else { "<EOF>" })
                ActualLine   = (if ($i -lt $b.Count) { $b[$i] } else { "<EOF>" })
                DiffIndex    = $idx
            }
        }
    }
    return $null
}

function Truncate-AroundIndex([string]$line, [int]$index, [int]$maxChars) {
    $len = $line.Length
    if ($len -le $maxChars) { return [pscustomobject]@{ Text=$line; CaretIndex=$index } }
    $half = [Math]::Max(8, [Math]::Floor($maxChars / 2))
    $start0 = [Math]::Max(0, $index - $half)
    $end0   = [Math]::Min($len, $start0 + $maxChars)
    $start0 = [Math]::Max(0, $end0 - $maxChars)
    $slice = $line.Substring($start0, $end0 - $start0)
    $caret = $index - $start0
    if ($start0 -gt 0) { $slice = "..." + $slice; $caret += 3 }
    if ($end0 -lt $len) { $slice = $slice + "..." }
    return [pscustomobject]@{ Text=$slice; CaretIndex=$caret }
}

function Write-ColoredDiffLine {
    param(
        [string]$Label,
        [string]$Line,
        [int]$DiffIndex,
        [int]$MaxChars,
        [string]$MismatchColor # "Green" (EXPECTED) / "Red" (ACTUAL)
    )
    $t = Truncate-AroundIndex -line $Line -index $DiffIndex -maxChars $MaxChars
    $text = $t.Text
    $ci = [Math]::Min([Math]::Max($t.CaretIndex,0), [Math]::Max($text.Length-1,0))

    $labelPart = ("{0,-9}: " -f $Label)
    Write-Host $labelPart -NoNewline -ForegroundColor DarkGray

    if ($text.Length -eq 0) {
        Write-Host "<empty>" -ForegroundColor White
        Write-Host (' ' * $labelPart.Length + '^') -ForegroundColor $MismatchColor
        return
    }

    $prefix = if ($ci -gt 0) { $text.Substring(0, $ci) } else { "" }
    $mid    = $text.Substring($ci, 1)
    $suffix = if ($ci + 1 -le $text.Length) { $text.Substring($ci + 1) } else { "" }

    if ($prefix) { Write-Host $prefix -NoNewline -ForegroundColor Gray }
    if ($mid)    { Write-Host $mid    -NoNewline -ForegroundColor $MismatchColor }
    if ($suffix) { Write-Host $suffix -NoNewline -ForegroundColor White }
    Write-Host ""
    Write-Host (' ' * ($labelPart.Length + $ci) + '^') -ForegroundColor $MismatchColor
}

# --------------------- process execution with stdin --------------------------
function Invoke-ProcessWithInput {
    param(
        [string]$FilePath,
        [string]$WorkingDir,
        [string]$StdinText,
        [int]$TimeoutMs = 5000
    )
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName               = $FilePath
    $psi.WorkingDirectory       = $WorkingDir
    $psi.UseShellExecute        = $false
    $psi.RedirectStandardInput  = $true
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError  = $true
    $psi.CreateNoWindow         = $true

    $p = New-Object System.Diagnostics.Process
    $p.StartInfo = $psi
    $null = $p.Start()

    if ($StdinText) { $p.StandardInput.Write($StdinText) }
    $p.StandardInput.Close()

    $exited = $p.WaitForExit($TimeoutMs)
    if (-not $exited) { try { $p.Kill() } catch {} }

    $stdout = $p.StandardOutput.ReadToEnd()
    $stderr = $p.StandardError.ReadToEnd()
    $exit   = if ($exited) { $p.ExitCode } else { 124 }  # 124 ~ timeout

    return [pscustomobject]@{
        TimedOut = (-not $exited)
        ExitCode = $exit
        StdOut   = $stdout
        StdErr   = $stderr
    }
}

# -------------------------------- environment --------------------------------
$workspace = (Get-Location).Path
$exePath   = Join-Path $workspace $Exe
$inputPath = Join-Path $workspace $InputDir
$outputPath= Join-Path $workspace $OutputDir

Write-Section "Environment"
$compilerPath = $Compiler
if (-not (Test-Path $compilerPath)) {
    $gpp = Get-Command g++.exe -ErrorAction SilentlyContinue
    if ($gpp) { $compilerPath = $gpp.Path }
}
$compareMode = if ($Strict.IsPresent) { "STRICT (byte-for-byte)" } else { "RELAXED (normalized EOL + trim)" }

Write-Info "Config" @{
    workspace     = $workspace
    compiler      = $compilerPath
    exe           = $exePath
    sources       = ($Sources -join ", ")
    inputDir      = $inputPath
    outputDir     = $outputPath
    cpp_standard  = $CppStd
    cxx_flags     = ($CxxFlags -join " ")
    timeout_ms    = $TimeoutMs
    compare_mode  = $compareMode
}

if (-not (Test-Path $inputPath))  { Write-Error "Input folder not found: $inputPath";  exit 2 }
if (-not (Test-Path $outputPath)) { Write-Error "Output folder not found: $outputPath"; exit 2 }
if (-not (Test-Path $compilerPath)) { Write-Error "g++ not found. Adjust -Compiler or install MSYS2 UCRT64."; exit 2 }

# discover sources
$sourcePaths = @()
foreach ($s in $Sources) {
    $full = Join-Path $workspace $s
    if (Test-Path $full) { $sourcePaths += $full }
}
if ($sourcePaths.Count -eq 0) {
    $fallback = Get-ChildItem -Path $workspace -Filter *.cpp | Select-Object -Expand FullName
    if ($fallback.Count -gt 0) {
        $sourcePaths = $fallback
        Write-Host "[Info] 'Sources' not found; compiling all .cpp in workspace root." -ForegroundColor Yellow
    } else {
        Write-Error "No .cpp files found."
        exit 2
    }
}

# ------------------------------------ build ----------------------------------
$needBuild = $Rebuild.IsPresent -or (-not (Test-Path $exePath))
if (-not $needBuild) {
    $exeTime = (Get-Item $exePath).LastWriteTimeUtc
    foreach ($sp in $sourcePaths) {
        if ((Get-Item $sp).LastWriteTimeUtc -gt $exeTime) { $needBuild = $true; break }
    }
}

if ($needBuild) {
    Write-Section "Build"
    $args = @("-std=$CppStd") + $CxxFlags + $sourcePaths + @("-o", $exePath)
    Write-Info "Compiling" @{ command = "$compilerPath $($args -join ' ')" }

    # capture stdout+stderr do g++
    $buildLog = & $compilerPath @args 2>&1
    $code = $LASTEXITCODE

    if ($code -ne 0) {
        Write-Host "[Error] Build failed (exit $code)" -ForegroundColor Red
        if ($buildLog) {
            Write-Host "--- compiler output ---" -ForegroundColor Red
            $buildLog | ForEach-Object { Write-Host $_ }
        }
        exit 1
    } else {
        if ($buildLog) {
            # alguns warnings ainda podem vir; mostramos em cinza
            Write-Host $buildLog -ForegroundColor DarkGray
        }
    }
} else {
    Write-Host "[Info] Build up-to-date" -ForegroundColor DarkGray
}

# ----------------------------------- tests -----------------------------------
$inputFiles = Get-ChildItem -Path $inputPath -Filter $Pattern | Sort-Object Name
if ($inputFiles.Count -eq 0) {
    Write-Host "[Info] No input files found in $inputPath (pattern '$Pattern')." -ForegroundColor Yellow
    exit 1
}

$summary = New-Object System.Collections.Generic.List[object]
$counts  = @{ pass = 0; fail = 0; missing = 0; timeout = 0 }

Write-Section "Run tests"
foreach ($inFile in $inputFiles) {
    $base = $inFile.BaseName
    $expectedFile = Join-Path $outputPath ("$base.txt")

    Write-Host ("`n==== Test: {0} ====" -f $base) -ForegroundColor Yellow
    Write-Host ("Input file : {0}" -f $inFile.FullName) -ForegroundColor DarkGray
    $expPathShown = if (Test-Path $expectedFile) { $expectedFile } else { "<missing>" }
    Write-Host ("Expected   : {0}" -f $expPathShown) -ForegroundColor DarkGray

    $inputRaw = Get-Content -Raw -LiteralPath $inFile.FullName -Encoding UTF8

    $start   = Get-Date
    $result  = Invoke-ProcessWithInput -FilePath $exePath -WorkingDir $workspace -StdinText $inputRaw -TimeoutMs $TimeoutMs
    $end     = Get-Date
    $elapsed = [math]::Round(($end - $start).TotalMilliseconds, 2)

    $stdout = $result.StdOut
    $stderr = $result.StdErr
    $exit   = $result.ExitCode

    $stdoutBytes = [System.Text.Encoding]::UTF8.GetByteCount($stdout)
    $stderrBytes = [System.Text.Encoding]::UTF8.GetByteCount($stderr)

    Write-Info "Run summary" @{
        timestamp    = (Get-Date).ToString("yyyy-MM-ddTHH:mm:ss.fff")
        exe          = $exePath
        exit         = $exit
        elapsed_ms   = $elapsed
        stdout_bytes = $stdoutBytes
        stderr_bytes = $stderrBytes
        timed_out    = $result.TimedOut
    }

    if ($result.TimedOut) {
        Write-Host "[TIMEOUT]" -ForegroundColor Magenta
        $summary.Add([pscustomobject]@{ test=$base; status='timeout'; ms=$elapsed; exit=$exit })
        $counts.timeout++
        continue
    }

    if (-not (Test-Path $expectedFile)) {
        Write-Host "[Warn] Expected output missing." -ForegroundColor Magenta
        if ($stdoutBytes -le $MaxPreviewBytes) {
            Write-Host "[STDOUT]" -ForegroundColor DarkGray
            Write-Host $stdout
        } else {
            Write-Host ("[STDOUT suppressed: {0} bytes]" -f $stdoutBytes) -ForegroundColor DarkGray
        }
        if ($stderr) { Write-Host "[STDERR]"; Write-Host $stderr }
        if ($ShowInputPreview) {
            $inBytes = [System.Text.Encoding]::UTF8.GetByteCount($inputRaw)
            if ($inBytes -le $MaxInputPreviewBytes) {
                Write-Host "[INPUT]" -ForegroundColor DarkGray
                Write-Host $inputRaw
            } else {
                Write-Host ("[INPUT suppressed: {0} bytes]" -f $inBytes) -ForegroundColor DarkGray
            }
        }
        $summary.Add([pscustomobject]@{ test=$base; status='missing'; ms=$elapsed; exit=$exit })
        $counts.missing++
        continue
    }

    $expectedRaw = Get-Content -Raw -LiteralPath $expectedFile -Encoding UTF8

    if ($Strict) {
        $cmpStdout   = $stdout
        $cmpExpected = $expectedRaw
        $ok = ($cmpStdout -eq $cmpExpected)
    } else {
        $cmpStdout   = Normalize-Text $stdout
        $cmpExpected = Normalize-Text $expectedRaw
        $ok = ($cmpStdout -eq $cmpExpected)
    }

    if ($ok) {
        Write-Host "[PASS]" -ForegroundColor Green
        $summary.Add([pscustomobject]@{ test=$base; status='pass'; ms=$elapsed; exit=$exit })
        $counts.pass++
    } else {
        Write-Host ("[FAIL] {0} - INPUT: {1}" -f $base, $inFile.Name) -ForegroundColor Red
        Write-Host ("Input path: {0}" -f $inFile.FullName) -ForegroundColor Red

        $detail = Get-DiffDetail -expected $cmpExpected -actual $cmpStdout
        if ($null -ne $detail) {
            Write-Host ("First difference at line: {0}" -f $detail.LineNumber) -ForegroundColor DarkYellow
            Write-ColoredDiffLine -Label "EXPECTED" -Line $detail.ExpectedLine -DiffIndex $detail.DiffIndex -MaxChars $MaxLinePreviewChars -MismatchColor "Green"
            Write-ColoredDiffLine -Label "ACTUAL"   -Line $detail.ActualLine   -DiffIndex $detail.DiffIndex -MaxChars $MaxLinePreviewChars -MismatchColor "Red"
        } else {
            Write-Host "Outputs have same line content but different lengths." -ForegroundColor DarkYellow
        }

        $linesStdout   = ($cmpStdout -split "`n").Count
        $linesExpected = ($cmpExpected -split "`n").Count
        $stdoutSmall   = ($stdoutBytes -le $MaxPreviewBytes -and $linesStdout -le $MaxPreviewLines)
        $expBytes      = [System.Text.Encoding]::UTF8.GetByteCount($cmpExpected)
        $expectedSmall = ($expBytes -le $MaxPreviewBytes -and $linesExpected -le $MaxPreviewLines)

        $normFlag = if ($Strict) { "OFF" } else { "ON" }

        if ($stdoutSmall) {
            Write-Host ("--- STDOUT (normalized: {0})" -f $normFlag)
            Write-Host $cmpStdout
        } else {
            Write-Host ("[STDOUT suppressed: {0} bytes, {1} lines]" -f $stdoutBytes, $linesStdout) -ForegroundColor DarkGray
        }

        if ($expectedSmall) {
            Write-Host ("--- EXPECTED (normalized: {0})" -f $normFlag)
            Write-Host $cmpExpected
        } else {
            Write-Host ("[EXPECTED suppressed: {0} bytes, {1} lines]" -f $expBytes, $linesExpected) -ForegroundColor DarkGray
        }

        if ($stderr) { Write-Host "--- STDERR ---"; Write-Host $stderr }

        if ($ShowInputPreview) {
            $inBytes = [System.Text.Encoding]::UTF8.GetByteCount($inputRaw)
            if ($inBytes -le $MaxInputPreviewBytes) {
                Write-Host "[INPUT]" -ForegroundColor DarkGray
                Write-Host $inputRaw
            } else {
                Write-Host ("[INPUT suppressed: {0} bytes]" -f $inBytes) -ForegroundColor DarkGray
            }
        }

        $summary.Add([pscustomobject]@{ test=$base; status='fail'; ms=$elapsed; exit=$exit })
        $counts.fail++
    }
}

# ----------------------------------- summary ---------------------------------
Write-Section "Summary"
foreach ($row in $summary) {
    $color = switch ($row.status) {
        'pass'    { 'Green' }
        'fail'    { 'Red' }
        'missing' { 'Magenta' }
        'timeout' { 'DarkYellow' }
        default   { 'Gray' }
    }
    Write-Host ("  {0,-20} {1,-8} {2,6} ms (exit {3})" -f $row.test, $row.status, $row.ms, $row.exit) -ForegroundColor $color
}

Write-Host ""
Write-Info "Totals" @{
    passed   = $counts.pass
    failed   = $counts.fail
    missing  = $counts.missing
    timeout  = $counts.timeout
    total    = ($counts.pass + $counts.fail + $counts.missing + $counts.timeout)
}

if ($counts.fail -eq 0 -and $counts.missing -eq 0 -and $counts.timeout -eq 0) { exit 0 } else { exit 1 }
