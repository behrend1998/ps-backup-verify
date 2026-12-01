<#
.SYNOPSIS
    Erstellt ein komprimiertes Backup mit SHA-256-Prüfsumme, führt einen automatischen Restore-Test durch und bereinigt alte Backups.
.DESCRIPTION
    Setzt zentrale Best Practices für Backup & Betriebskontinuität (3-2-1-Regel & NIS-2 Art. 21 Abs. 2 lit. c) um:
    1. Erstellt ein ZIP-Backup des Quellverzeichnisses.
    2. Berechnet den SHA-256-Hash und speichert ein Prüf-Manifest (.sha256.json).
    3. Führt optional einen echten Restore-Test in ein temporäres Verzeichnis inkl. Hash-Verifikation durch (-VerifyRestore).
    4. Entfernt veraltete Backups gemäß Aufbewahrungsfrist (-RetentionDays) mit voller -WhatIf-Unterstützung.
.PARAMETER SourcePath
    Quellverzeichnis, das gesichert werden soll.
.PARAMETER DestinationPath
    Zielverzeichnis für die Backup-Archive und Manifeste.
.PARAMETER RetentionDays
    Aufbewahrungsdauer in Tagen; ältere Backups werden automatisch bereinigt (Standard: 14).
.PARAMETER VerifyRestore
    Entpackt das erstellte Backup testweise in ein Temp-Verzeichnis und prüft die SHA-256-Integrität aller Dateien.
.EXAMPLE
    .\src\Invoke-BackupVerify.ps1 -SourcePath 'C:\Data\Docs' -DestinationPath 'D:\Backups' -VerifyRestore -WhatIf
.EXAMPLE
    .\src\Invoke-BackupVerify.ps1 -SourcePath '.\examples\demo-source' -DestinationPath '.\reports\backups' -VerifyRestore
#>

[CmdletBinding(SupportsShouldProcess = $true)]
param (
    [Parameter(Mandatory)]
    [string]$SourcePath,

    [Parameter(Mandatory)]
    [string]$DestinationPath,

    [Parameter()]
    [int]$RetentionDays = 14,

    [Parameter()]
    [switch]$VerifyRestore
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

try {
    if (-not (Test-Path -Path $SourcePath)) {
        throw "Quellverzeichnis nicht gefunden: $SourcePath"
    }

    $resolvedSource = (Resolve-Path -Path $SourcePath).Path
    $sourceName = Split-Path -Path $resolvedSource -Leaf
    $stamp = (Get-Date).ToString('yyyyMMdd_HHmmss')
    $zipName = "Backup_${sourceName}_${stamp}.zip"
    $zipPath = Join-Path -Path $DestinationPath -ChildPath $zipName
    $manifestPath = Join-Path -Path $DestinationPath -ChildPath "Backup_${sourceName}_${stamp}.sha256.json"

    Write-Host ''
    Write-Host '============================================================' -ForegroundColor Cyan
    Write-Host '  ps-backup-verify – Backup, SHA-256 & Restore-Test         ' -ForegroundColor Cyan
    Write-Host '============================================================' -ForegroundColor Cyan

    # 1. Quelldateien erfassen & Hashes berechnen
    $sourceFiles = @(Get-ChildItem -Path $resolvedSource -File -Recurse)
    if ($sourceFiles.Count -eq 0) {
        throw "Keine Dateien im Quellverzeichnis '$resolvedSource' gefunden."
    }

    Write-Host "[1/4] Berechne SHA-256-Prüfsummen für $($sourceFiles.Count) Datei(en)..." -ForegroundColor Gray
    $fileManifest = @(foreach ($f in $sourceFiles) {
        $relPath = $f.FullName.Substring($resolvedSource.Length).TrimStart('\')
        $hash = (Get-FileHash -Path $f.FullName -Algorithm SHA256).Hash
        [PSCustomObject]@{
            RelativePath = $relPath
            SizeBytes    = $f.Length
            Sha256       = $hash
        }
    })

    # 2. Backup-Archiv erstellen
    if ($PSCmdlet.ShouldProcess($zipPath, "ZIP-Backup von '$resolvedSource' erstellen")) {
        if (-not (Test-Path -Path $DestinationPath)) {
            New-Item -Path $DestinationPath -ItemType Directory -Force | Out-Null
        }

        Write-Host "[2/4] Erstelle Archiv '$zipName'..." -ForegroundColor Gray
        $compressParams = @{
            Path            = (Join-Path -Path $resolvedSource -ChildPath '*')
            DestinationPath = $zipPath
            CompressionLevel = 'Optimal'
            Force           = $true
        }
        Compress-Archive @compressParams

        $archiveHash = (Get-FileHash -Path $zipPath -Algorithm SHA256).Hash
        $manifestObj = [PSCustomObject]@{
            Timestamp   = (Get-Date).ToString('dd.MM.yyyy HH:mm:ss')
            SourceName  = $sourceName
            ArchiveName = $zipName
            ArchiveSha256 = $archiveHash
            FileCount   = $fileManifest.Count
            Files       = @($fileManifest)
        }
        $utf8Bom = New-Object System.Text.UTF8Encoding($true)
        [System.IO.File]::WriteAllText($manifestPath, ($manifestObj | ConvertTo-Json -Depth 5), $utf8Bom)
        Write-Host "      [OK] Archiv erstellt (SHA-256: $($archiveHash.Substring(0, 16))...)" -ForegroundColor Green
    }

    # 3. Automatischer Restore- & Integritätstest
    $restorePassed = $null
    if ($VerifyRestore -and (Test-Path -Path $zipPath)) {
        Write-Host '[3/4] Starte automatischen Restore-Test (Entpacken + SHA-256-Abgleich)...' -ForegroundColor Gray
        $tempRestoreDir = Join-Path -Path ([System.IO.Path]::GetTempPath()) -ChildPath "ps_backup_verify_$stamp"
        try {
            Expand-Archive -Path $zipPath -DestinationPath $tempRestoreDir -Force
            $mismatchCount = 0

            foreach ($entry in $fileManifest) {
                $restoredFile = Join-Path -Path $tempRestoreDir -ChildPath $entry.RelativePath
                if (-not (Test-Path -Path $restoredFile)) {
                    Write-Warning "Fehlende Datei im Restore: $($entry.RelativePath)"
                    $mismatchCount++
                    continue
                }
                $restoredHash = (Get-FileHash -Path $restoredFile -Algorithm SHA256).Hash
                if ($restoredHash -ne $entry.Sha256) {
                    Write-Warning "Hash-Abweichung bei: $($entry.RelativePath)"
                    $mismatchCount++
                }
            }

            if ($mismatchCount -eq 0) {
                $restorePassed = $true
                Write-Host "      [OK] Restore-Test bestanden ($($fileManifest.Count)/$($fileManifest.Count) Dateien verifiziert)." -ForegroundColor Green
            }
            else {
                $restorePassed = $false
                throw "Restore-Test fehlgeschlagen: $mismatchCount Datei(en) fehlerhaft!"
            }
        }
        finally {
            if (Test-Path -Path $tempRestoreDir) {
                Remove-Item -Path $tempRestoreDir -Recurse -Force -ErrorAction SilentlyContinue
            }
        }
    }
    else {
        Write-Host '[3/4] Restore-Test übersprungen (nutze -VerifyRestore zur Aktivierung).' -ForegroundColor DarkGray
    }

    # 4. Retention / Aufbewahrungsfrist anwenden
    Write-Host "[4/4] Prüfe Aufbewahrungsfrist (Retention: $RetentionDays Tage)..." -ForegroundColor Gray
    $cutoff = (Get-Date).AddDays(-$RetentionDays)
    $removedCount = 0

    if (Test-Path -Path $DestinationPath) {
        $oldFiles = @(Get-ChildItem -Path $DestinationPath -File | Where-Object {
            ($_.Name -like "Backup_${sourceName}_*") -and ($_.LastWriteTime -lt $cutoff)
        })
        foreach ($old in $oldFiles) {
            if ($PSCmdlet.ShouldProcess($old.FullName, "Veraltetes Backup (> $RetentionDays Tage) löschen")) {
                Remove-Item -Path $old.FullName -Force
                $removedCount++
            }
        }
    }
    Write-Host "      [OK] Bereinigung abgeschlossen ($removedCount alte Datei(en) entfernt)." -ForegroundColor Green
    Write-Host ''
    Write-Host "Backup-Datei : $zipPath" -ForegroundColor Cyan
    Write-Host "Manifest     : $manifestPath" -ForegroundColor Cyan
    Write-Host ''
}
catch {
    Write-Error "Backup-/Restore-Fehler: $($_.Exception.Message)"
    exit 1
}
