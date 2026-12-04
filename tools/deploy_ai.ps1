# Deploys the "ask" Edge Function and stores the Groq + Gemini keys as Supabase secrets.
# Needs SUPABASE_ACCESS_TOKEN and GEMINI_API_KEY in tools/.env. Usage: powershell -File tools/deploy_ai.ps1
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$envs = @{}
Get-Content "$PSScriptRoot\.env" | Where-Object { $_ -match '^\s*([^#=]+)=(.*)$' } | ForEach-Object {
    $envs[$Matches[1].Trim()] = $Matches[2].Trim()
}
if (-not $envs.SUPABASE_ACCESS_TOKEN) { throw 'Add SUPABASE_ACCESS_TOKEN=... to tools/.env first' }
$ref = ([uri]$envs.SUPABASE_URL).Host.Split('.')[0]
$env:SUPABASE_ACCESS_TOKEN = $envs.SUPABASE_ACCESS_TOKEN

Push-Location $root
try {
    npx --yes supabase secrets set "GROQ_API_KEY=$($envs.GROQ_API_KEY)" "GEMINI_API_KEY=$($envs.GEMINI_API_KEY)" --project-ref $ref --yes
    npx --yes supabase functions deploy ask --project-ref $ref --use-api --yes
} finally {
    Pop-Location
    Remove-Item Env:SUPABASE_ACCESS_TOKEN
}
