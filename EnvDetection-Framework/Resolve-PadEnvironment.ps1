# Resolve-PadEnvironment.ps1
# Resolves which environment (Development, Testing, Production) a Power Automate Desktop
# flow is running in, from the Windows account that runs it and a shared JSON config file.
# Unknown accounts fail safe: the script returns "Unknown" and the flow should stop.

# Path to the shared configuration file. Change it to your shared location,
# or set the PAD_ENV_CONFIG environment variable on each machine.
$ConfigPath = if ($env:PAD_ENV_CONFIG) { $env:PAD_ENV_CONFIG } else { "C:\Automation\Config\envconfig.json" }

$values = [ordered]@{ Environment = "Unknown"; SiteURL = $null; User = $env:USERNAME; Error = $null }

if (-not (Test-Path -Path $ConfigPath)) {
    $values["Error"] = "Configuration file not found: $ConfigPath"
    Write-Output ($values | ConvertTo-Json -Compress)
    exit 1
}

$config = Get-Content -Path $ConfigPath -Raw | ConvertFrom-Json
$currentUser = $env:USERNAME

# -contains is case insensitive in PowerShell
if ($config.ProdUserList -contains $currentUser) {
    $values["Environment"] = "Production"
    $values["SiteURL"]     = $config.ProdURL
}
elseif ($config.TestUserList -contains $currentUser) {
    $values["Environment"] = "Testing"
    $values["SiteURL"]     = $config.TestURL
}
elseif ($config.DevUserList -contains $currentUser) {
    $values["Environment"] = "Development"
    $values["SiteURL"]     = $config.DevURL
}
else {
    # Fail safe: never assume Production for an account that is not listed.
    $values["Error"] = "Account '$currentUser' is not listed in any environment in $ConfigPath"
    Write-Output ($values | ConvertTo-Json -Compress)
    exit 1
}

Write-Output ($values | ConvertTo-Json -Compress)
