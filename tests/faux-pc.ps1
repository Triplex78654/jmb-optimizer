# Un PC inventé pour les tests : RAM F4-3600C16 bridée à 2133, écran 60 Hz qui monte à 144, disque presque plein, une seule barrette. Renvoie les conseils.
$ErrorActionPreference = 'Stop'
$ast = [Management.Automation.Language.Parser]::ParseFile("$(Split-Path $PSScriptRoot)\Turbo.ps1", [ref]$null, [ref]$null)
foreach ($n in 'Taille', 'Get-VitesseVendue', 'Add-Conseil', 'Find-Materiel') {
    . ([scriptblock]::Create($ast.Find({ param($x) $x -is [Management.Automation.Language.FunctionDefinitionAst] -and $x.Name -eq $n }, $true).Extent.Text))
}
function Get-CimInstance([string]$ClassName, [string]$Filter, $ErrorAction) {
    switch ($ClassName) {
        'Win32_SystemEnclosure' { [pscustomobject]@{ ChassisTypes = @(3) } }
        'Win32_PhysicalMemory' { [pscustomobject]@{ ConfiguredClockSpeed = 2133; Speed = 2133; PartNumber = 'F4-3600C16-8GVKC    ' } }
        'Win32_BaseBoard' { [pscustomobject]@{ Manufacturer = 'ASUSTeK COMPUTER INC.' } }
        'Win32_LogicalDisk' { [pscustomobject]@{ Size = 500GB; FreeSpace = 20GB } }
        'Win32_PhysicalMemoryArray' { [pscustomobject]@{ MemoryDevices = 4 } }
    }
}
function Get-Ecrans { [pscustomobject]@{ L = 1920; H = 1080; Hz = 60; Max = 144 }; [pscustomobject]@{ L = 1920; H = 1080; Hz = 75; Max = 75 } }
function Get-Partition { throw 'pas de disque' }
function Get-BitLockerVolume { [pscustomobject]@{ ProtectionStatus = 'On' } }
$script:conseils = New-Object Collections.ArrayList
$null = Find-Materiel
$script:conseils
