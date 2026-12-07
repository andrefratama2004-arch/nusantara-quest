# Auto-Sync Nusantara Quest -> Build + GitHub + Portofolio
# Jalankan di terminal VS Code: npm run autosync

$ErrorActionPreference = "Continue"
$repoDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$portfolioAppDir = "C:\laragon\www\portofolio\apps\nusantara-quest"
$portfolioRepoDir = "C:\laragon\www\portofolio"

Set-Location $repoDir

Write-Host "====================================================" -ForegroundColor Cyan
Write-Host "  NUSANTARA QUEST - AUTO BUILD & GITHUB SYNC AKTIF  " -ForegroundColor Yellow
Write-Host "  Simpan perubahan di VS Code -> otomatis ke GitHub " -ForegroundColor Green
Write-Host "  Tekan Ctrl + C untuk berhenti                     " -ForegroundColor DarkGray
Write-Host "====================================================" -ForegroundColor Cyan

$lastHash = ""

function Get-WatchSnapshot {
    $files = Get-ChildItem -Path $repoDir -File | Where-Object {
        $_.Name -in @("index.html", "style.css", "favicon.svg", "package.json", "README.md")
    }
    $srcFiles = Get-ChildItem -Path (Join-Path $repoDir "src") -File -Filter "*.ts" -ErrorAction SilentlyContinue
    $all = @($files) + @($srcFiles) | Sort-Object FullName
    $lines = $all | ForEach-Object { "$($_.FullName)|$($_.LastWriteTimeUtc.Ticks)|$($_.Length)" }
    return ($lines -join "`n")
}

$lastHash = Get-WatchSnapshot

while ($true) {
    Start-Sleep -Seconds 3
    $currentHash = Get-WatchSnapshot

    if ($currentHash -ne $lastHash) {
        # Tunggu sebentar (debounce) kalau masih ada file yang sedang disimpan
        Start-Sleep -Seconds 2
        $lastHash = Get-WatchSnapshot

        $stamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
        Write-Host "`n[$stamp] Perubahan terdeteksi! Menjalankan build TypeScript..." -ForegroundColor Cyan

        npm run build
        if ($LASTEXITCODE -ne 0) {
            Write-Host "[$stamp] Build gagal (ada error TypeScript). Push dibatalkan sampai error diperbaiki." -ForegroundColor Red
            continue
        }

        # 1. Commit & push repo nusantara-quest
        $status = git status --porcelain
        if ($status) {
            git add .
            git commit -m "Auto-update: $stamp"
            git push origin main
            if ($LASTEXITCODE -eq 0) {
                Write-Host "[$stamp] Berhasil push ke GitHub nusantara-quest!" -ForegroundColor Green
            } else {
                Write-Host "[$stamp] Gagal push ke nusantara-quest. Cek koneksi/autentikasi Git." -ForegroundColor Red
            }
        }

        # 2. Sinkronkan build terbaru ke folder portofolio & push juga
        if (Test-Path $portfolioRepoDir) {
            New-Item -ItemType Directory -Force -Path (Join-Path $portfolioAppDir "dist") | Out-Null
            Copy-Item (Join-Path $repoDir "index.html"), (Join-Path $repoDir "style.css"), (Join-Path $repoDir "favicon.svg") -Destination $portfolioAppDir -Force
            Copy-Item (Join-Path $repoDir "dist\*.js") -Destination (Join-Path $portfolioAppDir "dist") -Force

            $pStatus = git -C $portfolioRepoDir status --porcelain
            if ($pStatus) {
                git -C $portfolioRepoDir add apps/nusantara-quest
                git -C $portfolioRepoDir commit -m "Auto-sync Nusantara Quest: $stamp"
                git -C $portfolioRepoDir push origin main
                if ($LASTEXITCODE -eq 0) {
                    Write-Host "[$stamp] Portofolio GitHub Pages juga ikut ter-update otomatis!" -ForegroundColor Green
                }
            }
        }
    }
}
