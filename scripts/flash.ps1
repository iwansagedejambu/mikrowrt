<#
.SYNOPSIS
    Skrip flasher otomatis & aman untuk MikroWrt (Xiaomi Mi Router 4C & 3C) dari Windows PowerShell.
.DESCRIPTION
    Ditujukan untuk router yang sudah menjalankan OpenWrt dan dapat diakses via SSH.
    Alur keamanan wajib:
      1. Auto-detect model router via /tmp/sysinfo/board_name
      2. Auto-backup partisi kritis MTD (u-boot/Bootloader & factory/eeprom) dalam mode binary-exact
      3. Verifikasi SHA-256 ganda (lokal vs SHA256SUMS.txt, lalu ulang di router /tmp/fw.bin)
      4. Konfirmasi eksplisit (ketik YES) sebelum menjalankan sysupgrade -n
.EXAMPLE
    .\scripts\flash.ps1
    .\scripts\flash.ps1 -Latest -Target root@192.168.1.1
#>
[CmdletBinding()]
param(
    [string]$Target = "root@192.168.1.1",
    [string]$FirmwareDir = "",
    [switch]$Latest,
    [string]$Repo = "iwansagedejambu/mikrowrt",
    [switch]$SkipBackup
)

$ErrorActionPreference = "Stop"

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$RootDir = Split-Path -Parent $ScriptDir
if ([string]::IsNullOrWhiteSpace($FirmwareDir)) {
    $FirmwareDir = Join-Path $RootDir "dist"
}

$SshOpts = @("-o", "ConnectTimeout=8", "-o", "StrictHostKeyChecking=accept-new")
$TempDlDir = $null

function Invoke-SshBinaryDownload {
    param(
        [string]$RemoteTarget,
        [string]$RemoteCmd,
        [string]$OutFile
    )
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = "ssh"
    $psi.Arguments = "-o ConnectTimeout=8 -o StrictHostKeyChecking=accept-new $RemoteTarget `"$RemoteCmd`""
    $psi.UseShellExecute = $false
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.CreateNoWindow = $false

    $proc = New-Object System.Diagnostics.Process
    $proc.StartInfo = $psi
    [void]$proc.Start()

    # Baca stderr secara asinkron SEBELUM CopyTo agar tidak deadlock jika buffer stderr penuh
    $errTask = $proc.StandardError.ReadToEndAsync()
    $fs = [System.IO.File]::Open($OutFile, [System.IO.FileMode]::Create, [System.IO.FileAccess]::Write)
    try {
        $proc.StandardOutput.BaseStream.CopyTo($fs)
    } finally {
        $fs.Close()
    }
    $stderr = $errTask.GetAwaiter().GetResult()
    $proc.WaitForExit()
    if ($proc.ExitCode -ne 0) {
        throw "SSH backup gagal (exit $($proc.ExitCode)): $stderr"
    }
}

try {
    Write-Host "[1/4] Mendeteksi model router via SSH ($Target)..." -ForegroundColor Cyan
    $boardRaw = & ssh @SshOpts $Target "cat /tmp/sysinfo/board_name 2>/dev/null"
    if ($LASTEXITCODE -ne 0) {
        throw "Gagal terhubung via SSH ke $Target."
    }
    $BoardName = ($boardRaw -join "").Trim()
    if ([string]::IsNullOrWhiteSpace($BoardName)) {
        throw "Gagal membaca /tmp/sysinfo/board_name dari $Target. Pastikan router menjalankan OpenWrt."
    }

    switch ($BoardName) {
        "xiaomi,mi-router-4c" {
            $Profile = "xiaomi_mi-router-4c"
            $ModelLabel = "Xiaomi Mi Router 4C (R4CM)"
        }
        "xiaomi,miwifi-3c" {
            $Profile = "xiaomi_miwifi-3c"
            $ModelLabel = "Xiaomi Mi Router 3C (R3L)"
        }
        default {
            throw "Model router tidak didukung: '$BoardName' (hanya mendukung xiaomi,mi-router-4c dan xiaomi,miwifi-3c)."
        }
    }
    Write-Host "      Terdeteksi: $ModelLabel (board_name=$BoardName -> profil=$Profile)" -ForegroundColor Green

    # Unduh dari GitHub Releases terbaru jika -Latest dipilih
    if ($Latest) {
        $TempDlDir = Join-Path ([System.IO.Path]::GetTempPath()) ("mikrowrt-flash-" + [System.Guid]::NewGuid().ToString("N"))
        New-Item -ItemType Directory -Path $TempDlDir -Force | Out-Null
        $FirmwareDir = $TempDlDir
        Write-Host "[dl]  Mengunduh release terbaru untuk profil $Profile dari $Repo..." -ForegroundColor Cyan

        if (Get-Command gh -ErrorAction SilentlyContinue) {
            & gh release download --repo $Repo `
                --pattern "*$Profile*sysupgrade*.bin" `
                --pattern "SHA256SUMS.txt" `
                --dir $FirmwareDir
            if ($LASTEXITCODE -ne 0) {
                throw "Gagal mengunduh release menggunakan gh CLI dari $Repo."
            }
        } else {
            $headers = @{ "User-Agent" = "MikroWrt-Flasher" }
            if ($env:GITHUB_TOKEN) {
                $headers["Authorization"] = "Bearer $($env:GITHUB_TOKEN)"
            }
            $rel = Invoke-RestMethod -Uri "https://api.github.com/repos/$Repo/releases/latest" -Headers $headers
            $binAsset = $rel.assets | Where-Object { $_.name -like "*$Profile*sysupgrade*.bin" } | Select-Object -First 1
            $sumAsset = $rel.assets | Where-Object { $_.name -eq "SHA256SUMS.txt" } | Select-Object -First 1
            if (-not $binAsset -or -not $sumAsset) {
                throw "Asset release untuk $Profile atau SHA256SUMS.txt tidak ditemukan di $Repo. (Jika repo private, login 'gh' CLI atau set GITHUB_TOKEN.)"
            }
            Invoke-WebRequest -Uri $binAsset.browser_download_url -OutFile (Join-Path $FirmwareDir $binAsset.name) -Headers $headers
            Invoke-WebRequest -Uri $sumAsset.browser_download_url -OutFile (Join-Path $FirmwareDir "SHA256SUMS.txt") -Headers $headers
        }
    }

    $FwFile = Get-ChildItem -Path $FirmwareDir -Filter "*$Profile*sysupgrade*.bin" -File -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $FwFile) {
        throw "File firmware untuk profil '$Profile' tidak ditemukan di: $FirmwareDir"
    }
    $SumFile = Join-Path $FirmwareDir "SHA256SUMS.txt"
    if (-not (Test-Path $SumFile)) {
        throw "File SHA256SUMS.txt tidak ditemukan di: $FirmwareDir"
    }

    # 2. Auto-backup partisi kritis MTD sebelum flashing
    $BackupDir = "SKIPPED (-SkipBackup)"
    if (-not $SkipBackup) {
        $Ts = Get-Date -Format "yyyyMMdd-HHmmss"
        $BackupDir = Join-Path $RootDir (Join-Path "backup" "$Profile-$Ts")
        New-Item -ItemType Directory -Path $BackupDir -Force | Out-Null
        Write-Host "[2/4] Membaca /proc/mtd & mem-backup partisi kritis ke: $BackupDir" -ForegroundColor Cyan

        $mtdLines = & ssh @SshOpts $Target "cat /proc/mtd"
        if ($LASTEXITCODE -ne 0) {
            throw "Gagal membaca /proc/mtd dari router."
        }
        $mtdLines | Set-Content -Path (Join-Path $BackupDir "proc_mtd.txt") -Encoding UTF8

        $gotBoot = $false
        $gotFactory = $false

        foreach ($line in $mtdLines) {
            if ($line -match '^(mtd\d+):\s+([0-9a-fA-F]+)\s+[0-9a-fA-F]+\s+"([^"]+)"') {
                $dev = $Matches[1]
                $hexSize = $Matches[2]
                $expectedSize = [Convert]::ToInt64($hexSize, 16)
                $label = $Matches[3].Trim()
                $labelLc = $label.ToLowerInvariant()
                $want = $false

                switch ($labelLc) {
                    { $_ -in @("u-boot", "bootloader") } { $want = $true; $gotBoot = $true }
                    { $_ -in @("factory", "eeprom") }    { $want = $true; $gotFactory = $true }
                    { $_ -in @("u-boot-env", "config", "bdata") } { $want = $true }
                }

                if ($want) {
                    $safeLbl = ($labelLc -replace '[^a-z0-9_-]', '_')
                    $outPath = Join-Path $BackupDir "${dev}_${safeLbl}.bin"
                    Write-Host "      -> Backup /dev/$dev ($label, expected $expectedSize byte)..."
                    Invoke-SshBinaryDownload -RemoteTarget $Target -RemoteCmd "dd if=/dev/$dev bs=65536 2>/dev/null" -OutFile $outPath
                    $len = (Get-Item $outPath).Length
                    if ($len -ne $expectedSize) {
                        throw "Backup /dev/$dev ($label) terpotong/tidak valid! Aktual=$len byte, Seharusnya=$expectedSize byte (0x$hexSize). Proses dibatalkan."
                    }
                    Write-Host "         OK ($len / $expectedSize byte)" -ForegroundColor Green
                }
            }
        }

        if (-not $gotBoot -or -not $gotFactory) {
            throw "Partisi kritis tidak lengkap di /proc/mtd (bootloader=$gotBoot, factory/eeprom=$gotFactory). Proses dibatalkan demi keamanan."
        }
    } else {
        Write-Host "[2/4] [WARN] Auto-backup dilewati atas permintaan -SkipBackup!" -ForegroundColor Yellow
    }

    # 3. Verifikasi SHA-256 ganda (lokal & remote /tmp/fw.bin)
    Write-Host "[3/4] Memverifikasi SHA-256 lokal & mengunggah firmware ke /tmp/fw.bin..." -ForegroundColor Cyan
    $ExpectedHash = $null
    foreach ($sumLine in Get-Content $SumFile) {
        if ($sumLine -match '^\s*([0-9a-fA-F]{64})\s+\*?(.+?)\s*$') {
            if ($Matches[2] -eq $FwFile.Name) {
                $ExpectedHash = $Matches[1].ToLowerInvariant()
                break
            }
        }
    }
    if (-not $ExpectedHash) {
        throw "Entri SHA-256 untuk '$($FwFile.Name)' tidak ditemukan di $SumFile."
    }

    $LocalHash = (Get-FileHash -Path $FwFile.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($LocalHash -ne $ExpectedHash) {
        throw "SHA-256 lokal TIDAK COCOK!`nExpected: $ExpectedHash`nActual  : $LocalHash"
    }
    Write-Host "      SHA-256 lokal cocok: $LocalHash" -ForegroundColor Green

    # Gunakan scp -O (legacy SCP) karena OpenWrt minimalis tidak memasang sftp-server
    & scp -O @SshOpts $FwFile.FullName "${Target}:/tmp/fw.bin" 2>$null
    if ($LASTEXITCODE -ne 0) {
        & scp @SshOpts $FwFile.FullName "${Target}:/tmp/fw.bin"
        if ($LASTEXITCODE -ne 0) {
            throw "Gagal mengunggah firmware via scp ke ${Target}:/tmp/fw.bin."
        }
    }

    $remoteHashRaw = & ssh @SshOpts $Target "sha256sum /tmp/fw.bin | awk '{print tolower(`$1)}'"
    $RemoteHash = ($remoteHashRaw -join "").Trim().ToLowerInvariant()
    if ($RemoteHash -ne $ExpectedHash) {
        & ssh @SshOpts $Target "rm -f /tmp/fw.bin" 2>$null | Out-Null
        throw "SHA-256 di router (/tmp/fw.bin) TIDAK COCOK! /tmp/fw.bin sudah dihapus.`nExpected: $ExpectedHash`nRemote  : $RemoteHash"
    }
    Write-Host "      SHA-256 router cocok: $RemoteHash" -ForegroundColor Green

    # 4. Ringkasan & konfirmasi eksplisit
    Write-Host ""
    Write-Host "================================================================" -ForegroundColor Yellow
    Write-Host " RINGKASAN PRA-FLASH MIKROWRT" -ForegroundColor Yellow
    Write-Host "================================================================" -ForegroundColor Yellow
    Write-Host " Target SSH   : $Target"
    Write-Host " Model Router : $ModelLabel ($BoardName)"
    Write-Host " File Firmware: $($FwFile.Name) ($($FwFile.Length) byte)"
    Write-Host " Folder Backup: $BackupDir"
    Write-Host " SHA-256      : $RemoteHash (COCOK 100%)"
    Write-Host " Perintah     : sysupgrade -n /tmp/fw.bin (reset konfigurasi lama)"
    Write-Host "================================================================" -ForegroundColor Yellow

    $confirm = Read-Host "Ketik YES (huruf besar) untuk mulai flashing"
    if ($confirm -cne "YES") {
        Write-Host "[BATAL] Konfirmasi bukan 'YES'. Membersihkan /tmp/fw.bin di router..." -ForegroundColor Yellow
        & ssh @SshOpts $Target "rm -f /tmp/fw.bin" 2>$null | Out-Null
        exit 1
    }

    Write-Host "[4/4] Menjalankan sysupgrade -n /tmp/fw.bin (JANGAN CABUT DAYA ROUTER)..." -ForegroundColor Cyan
    # Tangani exit code 255 / non-zero saat router langsung memutus SSH untuk reboot (PowerShell 7.3+ compatible)
    $prevEap = $ErrorActionPreference
    $prevNative = $null
    if (Test-Path Variable:\PSNativeCommandUseErrorActionPreference) {
        $prevNative = $PSNativeCommandUseErrorActionPreference
        $PSNativeCommandUseErrorActionPreference = $false
    }
    $ErrorActionPreference = "Continue"
    try {
        & ssh @SshOpts $Target "sysupgrade -n /tmp/fw.bin" 2>&1 | Out-Null
        if ($LASTEXITCODE -ne 0 -and $LASTEXITCODE -ne 255) {
            Write-Host "[INFO] SSH keluar dengan kode $LASTEXITCODE (wajar bila router langsung reboot)." -ForegroundColor Yellow
        }
    } catch {
        Write-Host "[INFO] Koneksi SSH terputus karena router mulai reboot." -ForegroundColor Yellow
    } finally {
        $ErrorActionPreference = $prevEap
        if ($null -ne $prevNative) {
            $PSNativeCommandUseErrorActionPreference = $prevNative
        }
    }

    Write-Host ""
    Write-Host "================================================================" -ForegroundColor Green
    Write-Host " Perintah sysupgrade telah dikirim ke router." -ForegroundColor Green
    Write-Host " Tunggu 1-2 menit hingga LED biru menyala solid, lalu jalankan:"
    Write-Host "   ssh $Target"
    Write-Host "   mikrowrt-setup"
    Write-Host "================================================================" -ForegroundColor Green
} finally {
    if ($TempDlDir -and (Test-Path $TempDlDir)) {
        Remove-Item -Recurse -Force $TempDlDir -ErrorAction SilentlyContinue
    }
}
