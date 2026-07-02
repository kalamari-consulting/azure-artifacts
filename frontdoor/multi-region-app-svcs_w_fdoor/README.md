# Azure Front Door Web App Template

This template deploys a highly available web application footprint across two Azure regions and exposes it through Azure Front Door Standard.

It creates:
- Two Linux App Service Plans (one per region)
- Two Linux Web Apps (one per region)
- One Azure Front Door profile, endpoint, origin group, and route
- Two Front Door origins mapped to the regional web apps

## What This Template Is Doing

The design separates regional compute from global routing:
- Regional layer: App Service Plan + Linux Web App in a primary and secondary region
- Global layer: Azure Front Door routes user traffic to healthy origins

Web App access is locked down so traffic should only come through Front Door:
- `ip_restriction_default_action = "Deny"`
- `ip_restriction` allows only `AzureFrontDoor.Backend`
- `x_azure_fdid` is validated against the Front Door profile GUID (`resource_guid`)

This prevents direct internet access to the origin apps (except traffic matching Front Door backend service tag and expected FDID header).

## Architecture

```mermaid
flowchart LR
	U[Client] --> FD[Azure Front Door Endpoint]
	FD --> OG[Front Door Origin Group]
	OG --> O1[Primary Region Linux Web App]
	OG --> O2[Secondary Region Linux Web App]

	subgraph Security
		S1[Allow AzureFrontDoor.Backend]
		S2[Match x_azure_fdid to Front Door GUID]
	end

	O1 -. protected by .-> Security
	O2 -. protected by .-> Security
```

## Failover Behavior

The variable `front_door_failover_config_type_for_webapp` controls origin priority:
- `active-active`: both origins use priority `1` and can receive traffic
- `active-passive`: primary uses priority `1`, secondary uses priority `2`

Health probes run every 60 seconds (`GET /` over HTTP), and Front Door load balancing settings determine failover responsiveness.

## Files In This Folder

- `main.tf`: all Azure resources (App Service + Front Door)
- `variables.tf`: template input variables and validation
- `locals.tf`: derived values (origin count and secondary priority)
- `outputs.tf`: exported values
- `providers.tf`: Terraform + provider versions
- `backend.tf`: remote state backend configuration (Azure Storage)

## Prerequisites

- Terraform >= 1.5.0
- Azure subscription and permissions to create:
	- App Service Plans and Web Apps
	- Azure Front Door Standard resources
- Existing resource groups referenced by:
	- `main_region_rg`
	- `secondary_region_rg`
- Azure authentication configured for Terraform (Azure CLI or workload identity)

## Usage

From this folder:

```powershell
terraform init
terraform validate
terraform plan -out tfplan
terraform apply tfplan
```

To destroy:

```powershell
terraform destroy
```

## Inputs

| Name | Type | Default | Description |
|---|---|---|---|
| `main_region_rg` | `object({ name = string, location = string })` | n/a | Primary region resource group name and location |
| `secondary_region_rg` | `object({ name = string, location = string })` | n/a | Secondary region resource group name and location |
| `app_name_prefix` | `string` | `fdoor-webapp` | Prefix used in resource naming |
| `svc_plan_config` | `object({ sku = string, os_type = string })` | n/a | App Service Plan SKU and OS type |
| `front_door_failover_config_type_for_webapp` | `string` | `active-active` | Failover mode: `active-active` or `active-passive` |
| `tags` | `map(string)` | `{ environment = "dev", project = "front-door-webapp" }` | Tags applied to resources |

## Outputs

| Name | Description |
|---|---|
| `front_door_endpoint_url` | Front Door endpoint hostname |

## Security Notes

- Origin lockdown is configured at the web app level using App Service access restrictions.
- The expected Front Door ID header is sourced from `azurerm_cdn_frontdoor_profile.fd_profile.resource_guid`.
- TLS forwarding to origins is enabled by route protocol support and origin HTTPS port.

## Operational Notes

- Current route sends all paths (`/*`) with `forwarding_protocol = "MatchRequest"`.
- `certificate_name_check_enabled = false` is currently set on origins. This is sometimes used during initial setup, but enabling certificate name checks is recommended when your origin hostname/certificates are aligned.
- `backend.tf` is environment-specific. For multi-environment use, keep backend config per environment and avoid committing secrets.

## Recommended Next Improvements

- Add custom domain and managed certificate for Front Door endpoint
- Add WAF policy and attach to Front Door
- Add diagnostic settings for Front Door and App Service to Log Analytics
- Add health endpoint path (for example `/healthz`) and adjust probe config
- Consider removing unused provider declarations if no longer required
