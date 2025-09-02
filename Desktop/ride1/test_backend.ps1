# Test Backend Integration
Write-Host "Testing Backend Integration..." -ForegroundColor Green

# Test health endpoint
Write-Host "`nTesting health endpoint..." -ForegroundColor Yellow
try {
    $healthResponse = Invoke-RestMethod -Uri "http://localhost:8000/health" -Method Get
    Write-Host "Health check: $($healthResponse.status)" -ForegroundColor Green
} catch {
    Write-Host "Health check failed: $($_.Exception.Message)" -ForegroundColor Red
}

# Test client registration
Write-Host "`nTesting client registration..." -ForegroundColor Yellow
$clientData = @{
    name = 'John Doe'
    phone = '+255712345678'
    email = 'john@example.com'
    password = 'password123'
}

try {
    $clientResponse = Invoke-RestMethod -Uri "http://localhost:8000/auth/register-client" -Method Post -Body $clientData
    Write-Host "Client registration successful!" -ForegroundColor Green
    Write-Host "Token: $($clientResponse.token)" -ForegroundColor Cyan
    Write-Host "Role: $($clientResponse.role)" -ForegroundColor Cyan
    Write-Host "External ID: $($clientResponse.external_id)" -ForegroundColor Cyan
} catch {
    Write-Host "Client registration failed: $($_.Exception.Message)" -ForegroundColor Red
}

# Test driver registration  
Write-Host "`nTesting driver registration..." -ForegroundColor Yellow
$driverData = @{
    name = 'Jane Smith'
    phone = '+255787654321'
    email = 'jane@example.com'
    password = 'password123'
    id_number = '12345678901'
    license_number = 'DL123456789'
    vehicle_make = 'Toyota'
    vehicle_model = 'Corolla'
    vehicle_year = '2020'
    vehicle_plate = 'T123 ABC'
    vehicle_color = 'White'
}

try {
    $driverResponse = Invoke-RestMethod -Uri "http://localhost:8000/auth/register-driver" -Method Post -Body $driverData
    Write-Host "Driver registration successful!" -ForegroundColor Green
    Write-Host "Token: $($driverResponse.token)" -ForegroundColor Cyan
    Write-Host "Role: $($driverResponse.role)" -ForegroundColor Cyan
    Write-Host "External ID: $($driverResponse.external_id)" -ForegroundColor Cyan
    Write-Host "KYC Status: $($driverResponse.kyc_status)" -ForegroundColor Cyan
} catch {
    Write-Host "Driver registration failed: $($_.Exception.Message)" -ForegroundColor Red
}

Write-Host "`nBackend integration test completed!" -ForegroundColor Green
