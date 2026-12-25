# Host adapter for the Windows VM, which cannot create directories or spawn processes.
# Dependency resolution and the ordered argument vectors come from the Moi client.
$ErrorActionPreference = 'Stop'
$compiler = if ($env:MOIL) { $env:MOIL } else { 'moil.exe' }
$image = Join-Path $PSScriptRoot 'mpkg.mlbc'
if (!(Test-Path -LiteralPath $image -PathType Leaf)) {
    throw 'Build the client first with moil build Main.moi -o mpkg.mlbc'
}
# Only the Moi resolver chooses object names. No credentials or redirects.
function Invoke-MpkgClient {
    $arguments = $args
    $url = $env:MOIL_REGISTRY
    if (!$url) { $url = 'https://pub-aad4f2f2b08d47fe9c3ea1c04b421152.r2.dev/v1' }
    $previous = $env:MPKG_VM_MIRROR
    $mirror = $null
    try {
        $env:MPKG_VM_MIRROR = $null
        if ($arguments.Count -and $arguments[0] -cin 'add','fetch','update','search','metadata','build','run','test','check' -and
            $url -cmatch '^(https://|http://(127\.0\.0\.1|localhost):)') {
            $mirror = (New-Item -ItemType Directory -Path (Join-Path ([IO.Path]::GetTempPath()) ([IO.Path]::GetRandomFileName()))).FullName
            $env:MPKG_VM_MIRROR = $mirror
            $requestFile = Join-Path $mirror 'request'
        }
        while ($true) {
            $output = & $compiler $image run @arguments
            $script:clientStatus = $LASTEXITCODE
            if ($script:clientStatus -ne 1 -or !$mirror -or !(Test-Path -LiteralPath $requestFile)) { $output; return }
            $key = [IO.File]::ReadAllText($requestFile)
            Remove-Item -LiteralPath $requestFile
            if ($key -cnotmatch '\A(index|\.moil-[0-9a-f]{64}-[A-Za-z_][A-Za-z_0-9]{0,95}\.moipkg)\z') { throw 'Invalid object key' }
            $target = Join-Path $mirror $key
            if (Test-Path -LiteralPath $target) { throw 'Repeated object request' }
            & curl.exe -q -fsS --globoff --max-time 30 --max-filesize 2097152 --output $target --url ($url.TrimEnd('/') + '/' + $key)
            if ($LASTEXITCODE -ne 0) { throw "Download failed for $key" }
        }
    } finally {
        $env:MPKG_VM_MIRROR = $previous
        if ($mirror) { Remove-Item -LiteralPath $mirror -Recurse -Force }
    }
}
if ($args.Count -eq 2 -and $args[0] -ceq 'new') {
    $name = $args[1]
    & $compiler $image run new --validate $name
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    $directory = New-Item -ItemType Directory -Path $name
    Push-Location -LiteralPath $directory.FullName
    try {
        & $compiler $image run init $name
        $status = $LASTEXITCODE
    } finally { Pop-Location }
    exit $status
}
if ($args.Count -gt 0 -and $args[0] -cin 'build','check','run','test') {
    $plan = $true
    for ($i = 1; $i -lt $args.Count; $i++) {
        if ($args[$i] -ceq '--') { break }
        if ($args[$i] -ceq '--plan') { $plan = $false }
    }
    if ($plan) {
        $request = @($args[0], '--plan')
        if ($args.Count -gt 1) { $request += $args[1..($args.Count-1)] }
        $result = Invoke-MpkgClient @request
        $status = $script:clientStatus
        if ($status -ne 0) { $result; exit $status }
        if ($result.Count -lt 4 -or $result[0] -cne 'formatVersion: 1' -or $result[1] -cne 'commands:') {
            throw 'Invalid mpkg YAML plan'
        }
        $commands = @()
        $command = @()
        foreach ($line in $result[2..($result.Count-1)]) {
            if ($line -ceq ('  - - "' + $args[0] + '"')) {
                if ($command.Count) { $commands += ,$command }
                $command = @($args[0])
            } elseif ($command.Count -and $line -cmatch '^    - "([^"]*)"$') {
                $command += [regex]::Replace($Matches[1], '\\x([0-9a-f]{2})', {
                    param($escape)
                    [char][Convert]::ToInt32($escape.Groups[1].Value,16)
                })
            } else { throw 'Unexpected command in mpkg YAML plan' }
        }
        $commands += ,$command
        foreach ($command in $commands) {
            $driver = $compiler
            if ($command[0] -ceq 'test') {
                $executable = (Get-Command $compiler -CommandType Application -ErrorAction Stop).Source
                $testDriver = Join-Path (Split-Path -Parent $executable) 'moil.ps1'
                if (Test-Path -LiteralPath $testDriver -PathType Leaf) { $driver = $testDriver }
            }
            & $driver @command
            if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
        }
        exit 0
    }
}
Invoke-MpkgClient @args
exit $script:clientStatus
