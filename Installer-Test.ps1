param(
    [string] $ForeverPath = (Join-Path ${env:ProgramFiles(x86)} 'World of Warcraft\_forever_')
)

$ErrorActionPreference = 'Stop'
$addonName = 'WardrobeForever'
$source = (Get-Item -LiteralPath (Join-Path $PSScriptRoot $addonName)).FullName
$manifest = Join-Path $source "$addonName.toc"

if (!(Test-Path -LiteralPath $manifest -PathType Leaf)) {
    throw "Manifeste introuvable : $manifest"
}

$client = (Get-Item -LiteralPath $ForeverPath).FullName
$flavor = Join-Path $client '.flavor.info'
if (!(Test-Path -LiteralPath $flavor -PathType Leaf) -or
    !(Get-Content -LiteralPath $flavor | Where-Object { $_.Trim() -eq 'wowf' })) {
    throw "Le dossier ne correspond pas au client WoW Forever : $client"
}

$addons = (Get-Item -LiteralPath (Join-Path $client 'Interface\AddOns')).FullName
$destination = Join-Path $addons $addonName
$existing = Get-Item -LiteralPath $destination -Force -ErrorAction SilentlyContinue

if ($null -ne $existing) {
    $target = [string] (@($existing.Target) | Select-Object -First 1)
    if ($existing.LinkType -ne 'Junction' -or $target.TrimEnd('\') -ine $source.TrimEnd('\')) {
        throw "Ce dossier existe deja et ne pointe pas vers le projet : $destination"
    }
} else {
    New-Item -ItemType Junction -Path $destination -Target $source | Out-Null
}

if (!(Test-Path -LiteralPath (Join-Path $destination "$addonName.toc") -PathType Leaf)) {
    throw "Le manifeste est inaccessible depuis le lien : $destination"
}

Write-Output "$destination -> $source"
