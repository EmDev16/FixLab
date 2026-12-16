# FixLab.psm1
# Laadt alle functies uit Private/ en Public/ (elk bestand = een functie).
# Private-functies zijn hulpfuncties voor binnen de module; welke functies de gebruiker ziet,
# bepaalt FunctionsToExport in FixLab.psd1.

$privateFiles = @(Get-ChildItem -Path (Join-Path -Path $PSScriptRoot -ChildPath 'Private') -Filter '*.ps1' -File -ErrorAction SilentlyContinue)
$publicFiles  = @(Get-ChildItem -Path (Join-Path -Path $PSScriptRoot -ChildPath 'Public')  -Filter '*.ps1' -File -ErrorAction SilentlyContinue)

foreach ($file in @($privateFiles + $publicFiles)) {
    try {
        . $file.FullName
    }
    catch {
        throw "FixLab: kon $($file.Name) niet laden: $_"
    }
}
