# Optional developer test: run on a real Windows system, after building.
# No PowerShell dependency for normal BitJS use or smoke-native.cmd.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$compiler = Join-Path $root 'bin\bitjs.exe'
if (!(Test-Path -LiteralPath $compiler -PathType Leaf)) { throw 'Build bin\bitjs.exe first' }
$dir = Join-Path $root ('bin\publish-test-' + [Guid]::NewGuid().ToString('N'))
[void](New-Item -ItemType Directory -Path $dir)
$src = Join-Path $dir 'source.bjs'
$out = Join-Path $dir 'result.exe'
$log = Join-Path $dir 'stderr.txt'
$stdout = Join-Path $dir 'stdout.txt'
[IO.File]::WriteAllText($src, 'function main(): void { print(42); }', [Text.Encoding]::ASCII)
[IO.File]::WriteAllText($out, 'old output', [Text.Encoding]::ASCII)
# FILE_SHARE_READ denies delete/replace while handle is held; allow the
# compiler's metadata probe to succeed where the OS permits it.
$lock = [IO.File]::Open($out, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::Read)
try {
    $p = Start-Process -FilePath $compiler -ArgumentList @(('"' + $src + '"'), '-o', ('"' + $out + '"')) -PassThru -Wait -NoNewWindow -RedirectStandardError $log -RedirectStandardOutput $stdout
    if ($p.ExitCode -ne 1) { throw "Expected locked destination failure, got $($p.ExitCode)" }
    $diagnostic = [IO.File]::ReadAllText($log)
    if ($diagnostic -notmatch 'MoveFileExW, Win32 error (5|32|33)\b') { throw "Unexpected diagnostic: $diagnostic" }
} finally {
    $lock.Dispose()
}
if ([IO.File]::ReadAllText($out) -ne 'old output') { throw 'Old destination not preserved' }
if (Get-ChildItem -LiteralPath $dir -Filter 'result.exe.bitjs-*.tmp') { throw 'Temporary file remains' }
# Once the lock is gone, exactly the same requested destination must publish.
& $compiler $src -o $out
if ($LASTEXITCODE -ne 0) { throw 'Publication after releasing lock failed' }
$result = & $out
if ($LASTEXITCODE -ne 0 -or "$result" -ne '42') { throw 'Generated executable failed' }
Write-Host 'PASS: locked destination preserved; publication after unlock succeeded.'
Remove-Item -LiteralPath $dir -Recurse -Force
