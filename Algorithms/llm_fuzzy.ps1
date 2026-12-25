$typed = $args[0]
$names = @($args | Select-Object -Skip 1)
$model = 'llama3.2:6b'

$body = @{
    model      = $model
    prompt     = "Typed: '$typed'. Valid names: $($names -join ', '). Return the most likely intended name, or __none__ if nothing is similar."
    stream     = $false
    keep_alive = '30m'
    options    = @{ temperature = 0 }
    format     = @{
        type       = 'object'
        properties = @{ match = @{ type = 'string'; enum = $names + '__none__' } }
        required   = @('match')
    }
} | ConvertTo-Json -Depth 6

try {
    $response = Invoke-RestMethod -Uri 'http://localhost:11434/api/generate' -Method Post `
        -Body ([Text.Encoding]::UTF8.GetBytes($body)) -ContentType 'application/json' -TimeoutSec 60
    $match = ($response.response | ConvertFrom-Json).match
}
catch {
    if ($_.Exception.PSObject.Properties['Response'] -and $_.Exception.Response -and
        [int]$_.Exception.Response.StatusCode -eq 404) {
        Write-Warning "Model '$model' was not found. Install it with: ollama pull $model"
    }
    else {
        Write-Warning "Could not get an answer from Ollama. Is it running? $($_.Exception.Message)"
    }
    exit 1
}

$index = [array]::IndexOf($names, $match)
if ($index -ge 0) { $index }