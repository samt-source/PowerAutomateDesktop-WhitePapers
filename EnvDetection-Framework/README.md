# A Systems Approach to Environment-Aware Automation in Power Automate Desktop

[![DOI](https://zenodo.org/badge/DOI/10.5281/zenodo.17470280.svg)](https://doi.org/10.5281/zenodo.17470280)

A systems engineering framework for environment-aware automation in Power Automate Desktop. A flow resolves which environment it runs in (Development, Testing or Production) from the Windows account that runs it and a shared configuration file, then loads that environment's settings. Unknown accounts stop the flow instead of defaulting to Production. Developed by Sysfleet Consulting LLC (d/b/a Sysfleet Tech Solutions).

**Author:** Sam Timothy ([ORCID 0009-0007-2851-9401](https://orcid.org/0009-0007-2851-9401))  
**Version:** 1.1 (January 2027). First published October 29, 2025 as v1.0.0.  
**DOI (all versions):** [10.5281/zenodo.17470280](https://doi.org/10.5281/zenodo.17470280) · **v1.1:** [10.5281/zenodo.25859594](https://doi.org/10.5281/zenodo.25859594) · **v1.0.0:** [10.5281/zenodo.17470281](https://doi.org/10.5281/zenodo.17470281)

---

## Abstract
This paper presents a structured method for resolving, at run time, which environment a Microsoft Power Automate Desktop (PAD) flow is running in, using a shared JSON configuration file that maps the Windows accounts running flows to environments. The flow then loads environment-specific settings (Development, UAT or Production) without hard-coded values, improving deployment consistency and maintainability across enterprise RPA systems. Accounts that are not listed fail safe and stop the flow.

## 1. Introduction
Power Automate Desktop (PAD) provides an intuitive interface for automating repetitive tasks. However, one common limitation is the inability to natively determine the current environment context (such as Dev, Test, or Prod) at runtime.  
This challenge complicates deployment pipelines, where flows require different connection references, credentials, or paths per environment.

This paper introduces a **configuration-based Environment Resolution Framework**, enabling PAD flows to read environment metadata at run time so they behave correctly in multi-environment setups.

## 2. Problem Statement
In enterprise RPA deployments:
- Environment names are **not directly accessible** in PAD.  
- Developers often **hard-code file paths, URLs, credentials, trigger PAD flow from Power Automate Cloud flow etc**, leading to additional work and maintainability issues.  
- Import/export processes between environments cause **workflow breakages** if variable values differ.  

Hence, a method is required to dynamically identify the environment name and apply the correct configurations automatically.

## 3. Microsoft Idea Submission and Independent Resolution
Before developing this solution, the author submitted an enhancement request through the official Microsoft Power Automate Ideas portal  
([Idea ID 936e0e43-420d-ef11-989b-6045bd8185cf](https://ideas.powerautomate.com/d365community/idea/936e0e43-420d-ef11-989b-6045bd8185cf)) proposing a method to dynamically obtain the Power Automate Environment ID within Power Automate Desktop.

After receiving no official response or product update from Microsoft, the author devised a practical workaround: instead of reading the Power Platform environment ID, which PAD does not expose, the flow resolves its environment from the account it runs under and a shared configuration file.  
This approach became the basis of this white paper and provides a repeatable framework for environment-aware automation. Section 8 describes its limits.


## 4. Proposed Solution: Configuration-Based Environment Resolution
The solution involves:
1. Storing environment definitions in a shared JSON configuration file (`envconfig.json`): which Windows accounts run flows in each environment, and each environment's settings.  
2. Running a PowerShell script within PAD that reads the file and matches the current Windows account.  
3. Assigning the resolved environment and its settings to PAD variables for branching.  
4. Stopping the flow when the account is not listed, instead of assuming Production.

## 5. Configuration File Structure

Example JSON configuration file (`envconfig.json`):  
*(You can add as many attributes as needed and save the file in an appropriate location e.g. a shared path accessible to all environments).*
```json
{
    "FlowName": "MyPADFlow-1",
    "DevUserList": ["dev.user1", "dev.user2"],
    "TestUserList": ["qauser", "uatadmin"],
    "ProdUserList": ["svc-pad-prod"],
    "DevURL": "https://dev.mysite.com",
    "TestURL": "https://uat.mysite.com",
    "ProdURL": "https://prod.mysite.com"
}
```

## 6. Implementation in Power Automate Desktop
Run a PowerShell script inside PAD that reads the configuration and resolves the environment for the account running the flow. The full script is in [`Resolve-PadEnvironment.ps1`](Resolve-PadEnvironment.ps1).

**PowerShell Script Example:**
```powershell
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
```

Example output:

```json
{"Environment":"Testing","SiteURL":"https://uat.mysite.com","User":"qauser","Error":null}
```

### Step 3: Integrate with PAD Flow
- Use the **Run PowerShell Script** action.  
- Store the script output in a variable, e.g. `%JSONOutput%`.
- Use 'Convert JSON to custom object action' `%JSONOutput%`.   
- Check `Environment`: if it is `Unknown`, stop the flow and report the `Error` value.  
- Otherwise use the returned values to select the right URLs, folders or connections.

**Sample Flow:**
  
This example demonstrates how to **run a PowerShell script** to read a JSON configuration file and **convert the JSON output to a custom object** in order to retrieve the environment name and the corresponding site URL.
![PAD2](https://github.com/user-attachments/assets/4d85b4f1-a0e0-49db-8547-a4bf77c20604)


**PowerShell Script (screenshot of the v1.0 script; the current script above adds the Production list and the fail-safe check):**

![PowerShellScript](https://github.com/user-attachments/assets/95717bce-1e36-4df3-97b1-ce602d1c2716)


**Custom Object Output in PAD**

After running the script and converting the JSON, your Power Automate Desktop flow will store the data in a custom object variable.  

![CustomObject](https://github.com/user-attachments/assets/c4bd4c65-4007-4bd0-a6cb-c0fd8ad752ce)


## 7. Benefits
- **Dynamic Environment Awareness:** PAD flows adapt automatically based on user or deployment context.  
- **Reduced Maintenance:** No need to modify constants across environments.  
- **Improved CI/CD Compatibility:** Enables smoother deployment via Azure DevOps pipelines.  
- **Security & Governance:** Centralizes configuration and reduces manual errors.  
- **Fail-Safe Behavior:** An account that is not listed stops the flow, so a misconfigured machine never runs against Production by accident.

## 8. Limitations

- The framework identifies the environment from the **Windows account that runs the flow**, not from the Power Platform environment ID, which PAD does not expose to flows.
- It depends on keeping `envconfig.json` current. Each account should appear in only one list; the script checks Production first, then Testing, then Development.
- The configuration file should be stored in a location where only administrators can change it, because it decides which environment a flow targets.

## 9. Conclusion
The configuration-based approach works around a limitation in Power Automate Desktop by resolving the environment at run time without hard-coded values. This framework enhances scalability, standardization, and enterprise-level governance for automation solutions across environments.

## 10. References

- [Run PowerShell Script – Scripting Actions Reference (Microsoft Power Automate Desktop)](https://learn.microsoft.com/en-us/power-automate/desktop-flows/actions-reference/scripting)

- [Variable Data Types – Microsoft Power Automate Desktop](https://learn.microsoft.com/en-us/power-automate/desktop-flows/variable-data-types)

## Change Log

- **1.1 (January 1, 2027, [DOI 10.5281/zenodo.25859594](https://doi.org/10.5281/zenodo.25859594)):** Reworded to describe configuration-based environment resolution accurately. Added an explicit Production account list, fail-safe stop for unknown accounts, configurable config path, example output and a Limitations section. Script renamed to `Resolve-PadEnvironment.ps1`.
- **1.0.0 (October 29, 2025):** First published version ([DOI 10.5281/zenodo.17470281](https://doi.org/10.5281/zenodo.17470281)).

## How to Cite

Timothy, S. D. J. (2027). *A Systems Approach to Environment-Aware Automation in Power Automate Desktop* (Version 1.1). Sysfleet Consulting LLC. https://doi.org/10.5281/zenodo.17470280

## Contact

Sam Timothy, Sysfleet Consulting LLC (Sysfleet Tech Solutions) · samt@sysfleets.com · [www.sysfleets.com](https://www.sysfleets.com)
