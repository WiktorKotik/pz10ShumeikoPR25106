param(
    [string]$RepoName = "pz10ShumeikoPR25106",
    [string]$Token = ""
)

# Автоматическая публикация проекта на GitHub через API.
# Токен нужен со scope "repo": https://github.com/settings/tokens/new

Write-Host "=== Публикация проекта в репозиторий $RepoName ===" -ForegroundColor Cyan

if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
    Write-Host "Git не установлен!" -ForegroundColor Red
    exit 1
}

$root = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location $root

# токен: параметр -> переменная окружения GITHUB_TOKEN -> ввод с клавиатуры
if (-not $Token) { $Token = $env:GITHUB_TOKEN }
if (-not $Token) {
    Write-Host "Нужен Personal Access Token. Создать: https://github.com/settings/tokens/new (classic, scope: repo)"
    $Token = Read-Host "Вставь токен (ghp_...)"
}
if (-not $Token) {
    Write-Host "Токен не указан — отмена." -ForegroundColor Red
    exit 1
}

$headers = @{
    Authorization = "Bearer $Token"
    Accept        = "application/vnd.github+json"
    "User-Agent"  = "pz-setup"
}

# 1. узнаём логин аккаунта
try {
    $login = (Invoke-RestMethod -Method Get -Uri "https://api.github.com/user" -Headers $headers).login
    Write-Host "Аккаунт GitHub: $login" -ForegroundColor Gray
} catch {
    Write-Host "Токен недействителен. Создай новый на https://github.com/settings/tokens (classic, scope: repo)." -ForegroundColor Red
    exit 1
}

# 2. создаём репозиторий через GitHub API (если уже есть — просто продолжаем)
$body = @{
    name        = $RepoName
    description = "ПЗ.10: фото- и видео-галерея на Jetpack Compose"
    "private"   = $false
    auto_init   = $false
} | ConvertTo-Json

try {
    Invoke-RestMethod -Method Post -Uri "https://api.github.com/user/repos" -Headers $headers -Body $body -ContentType "application/json" | Out-Null
    Write-Host "Репозиторий создан: https://github.com/$login/$RepoName" -ForegroundColor Green
} catch {
    $status = 0
    try { $status = [int]$_.Exception.Response.StatusCode } catch {}
    if ($status -eq 422) {
        Write-Host "Репозиторий $RepoName уже существует — продолжаю." -ForegroundColor Yellow
    } else {
        Write-Host "Не удалось создать репозиторий (код $status): $_" -ForegroundColor Red
        exit 1
    }
}

# 3. git: инициализация и коммит
if (-not (Test-Path ".git")) { git init | Out-Null }
git branch -M main
git add .
git commit -m "ПЗ.10: фото- и видео-галерея на Jetpack Compose"
if ($LASTEXITCODE -ne 0) {
    Write-Host "Нечего коммитить — проект уже закоммичен, отправляю как есть." -ForegroundColor Yellow
}

# 4. привязываем remote (при повторном запуске обновляем адрес)
$remotes = @(git remote)
if ($remotes -contains "origin") {
    git remote set-url origin "https://github.com/$login/$RepoName.git"
} else {
    git remote add origin "https://github.com/$login/$RepoName.git"
}

# 5. отправка (токен используется только в момент отправки, в remote не сохраняется)
git push "https://$login`:$Token@github.com/$login/$RepoName.git" main

if ($LASTEXITCODE -eq 0) {
    Write-Host "Готово! Проект загружен: https://github.com/$login/$RepoName" -ForegroundColor Green
} else {
    Write-Host "Ошибка при отправке (код $LASTEXITCODE). Проверь, что токен имеет scope repo." -ForegroundColor Red
    exit 1
}
