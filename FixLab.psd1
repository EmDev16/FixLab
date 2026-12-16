@{
    # Het script dat geladen wordt bij Import-Module.
    RootModule        = 'FixLab.psm1'

    ModuleVersion     = '0.1.0'
    GUID              = 'a7d0dd7a-f254-4bb5-8158-4149a0d0e253'
    Author            = 'Emmanuel Sabu'
    CompanyName       = 'Erasmushogeschool Brussel'
    Copyright         = '(c) 2026 Emmanuel Sabu'
    Description       = 'FixLab: break/fix-trainingslabs voor Windows Server in Hyper-V, met foutinjectie en automatische beoordeling via Pester.'

    # Minimale PowerShell-versie. De Hyper-V-module zelf wordt in de preflight gecontroleerd,
    # niet hier: anders faalt Import-Module zonder duidelijke uitleg.
    PowerShellVersion = '5.1'

    # Best practice: exporteer expliciet, geen '*'. Elke nieuwe functie in Public/ voeg je hier toe,
    # bv. @('New-FixLab', 'Remove-FixLab'). Zolang de lijst leeg is, exporteert de module niets.
    FunctionsToExport = @()
    CmdletsToExport   = @()
    VariablesToExport = @()
    AliasesToExport   = @()

    PrivateData       = @{
        PSData = @{
            Tags = @('Hyper-V', 'Lab', 'Training', 'WindowsServer', 'Pester')
        }
    }
}
