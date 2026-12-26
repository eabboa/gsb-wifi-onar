<# :
@echo off
set "SELF=%~f0"
net session >nul 2>&1
if errorlevel 1 (
  powershell -NoProfile -Command "Start-Process -FilePath $env:SELF -Verb RunAs"
  exit /b
)
powershell -NoProfile -ExecutionPolicy Bypass -Command "Invoke-Expression ([IO.File]::ReadAllText($env:SELF))"
pause
exit /b
#>
# GSB WiFi onarma aracı
# Şifre istemez, internete hiçbir veri yollamaz. Kodun tamamı bu dosyadadır.
[Threading.Thread]::CurrentThread.CurrentCulture = [Globalization.CultureInfo]::InvariantCulture
$ErrorActionPreference = 'SilentlyContinue'
$ProgressPreference = 'SilentlyContinue'
$site = 'wifi.gsb.gov.tr'
$log = Join-Path ([Environment]::GetFolderPath('Desktop')) 'gsbwifi-rapor.txt'
Set-Content $log "GSB WiFi raporu $(Get-Date -Format 'yyyy-MM-dd HH:mm')" -Encoding UTF8
function Say($t) { Write-Host $t; Add-Content $log $t -Encoding UTF8 }

function Get-Ssid {
  $m = netsh wlan show interfaces | Select-String '^\s*SSID\s*:\s*(.+)$' | Select-Object -First 1
  if ($m) { $m.Matches[0].Groups[1].Value.Trim() }
}
function Join-Net {
  netsh wlan disconnect | Out-Null
  Start-Sleep 3
  netsh wlan connect name="$net" ssid="$net" | Out-Null
  foreach ($i in 1..25) {
    Start-Sleep 1
    if (Get-NetIPAddress -InterfaceAlias $wifi -AddressFamily IPv4 | Where-Object { $_.AddressState -eq 'Preferred' -and $_.IPAddress -notlike '169.254.*' }) { break }
  }
  Start-Sleep 3
  Clear-DnsClientCache
}
function Works {
  $servers = @((Get-DnsClientServerAddress -InterfaceAlias $wifi -AddressFamily IPv4).ServerAddresses)
  foreach ($i in 1..3) {
    foreach ($s in $servers) {
      if (Resolve-DnsName -Name $site -Type A -Server $s -DnsOnly -NoHostsFile -QuickTimeout | Where-Object { $_.IPAddress }) { Say '  Sonuç: giriş sayfasının adresi bulundu.'; return $true }
    }
    Start-Sleep 1
  }
  Say '  Sonuç: giriş sayfasının adresi hâlâ bulunamıyor.'
  return $false
}
function Export-Net {
  $dir = Join-Path ([IO.Path]::GetTempPath()) 'gsb-profil'
  Remove-Item $dir -Recurse -Force
  New-Item $dir -ItemType Directory | Out-Null
  netsh wlan export profile name="$net" folder="$dir" | Out-Null
  $f = Get-ChildItem $dir -Filter *.xml | Select-Object -First 1
  if ($f) { [IO.File]::ReadAllText($f.FullName) }
}
function Import-Net($xml) {
  $file = Join-Path ([IO.Path]::GetTempPath()) 'gsb-profil-yeni.xml'
  [IO.File]::WriteAllText($file, $xml)
  netsh wlan delete profile name="$net" | Out-Null
  netsh wlan add profile filename="$file" user=all | Out-Null
  $ok = $LASTEXITCODE -eq 0
  Remove-Item $file
  return $ok
}
function Set-Random($xml, $value) {
  if ($xml -match '<enableRandomization>') {
    return $xml -replace '<enableRandomization>\s*(true|false)\s*</enableRandomization>', "<enableRandomization>$value</enableRandomization>"
  }
  return $xml.Replace('</WLANProfile>', "<MacRandomization xmlns=`"http://www.microsoft.com/networking/WLAN/profile/v3`"><enableRandomization>$value</enableRandomization></MacRandomization></WLANProfile>")
}
function Done($what) {
  Say ''
  Say "DÜZELDİ: $what"
  Say 'Giriş sayfası açılıyor. Kendi hesabınızla giriş yapın.'
  Start-Process "http://$site"
}

Write-Host ''
Write-Host 'GSB WiFi ONARMA ARACI (resmi değildir, GSB ile ilgisi yoktur)'
Write-Host ''
Write-Host '1 = Onar. Sırayla şunları dener ve düzelince durur:'
Write-Host '    - DNS ayarını otomatiğe alır'
Write-Host '    - VPN ve GoodbyeDPI gibi araçları geçici olarak durdurur'
Write-Host '    - Sadece GSB ağı için rastgele MAC adresi açar'
Write-Host '2 = Rastgele MAC adresini geri kapat'
Write-Host 'Başka bir tuş = Hiçbir şey yapmadan çık'
Write-Host ''
$choice = "$(Read-Host 'Seçiminiz')".Trim()
if ($choice -ne '1' -and $choice -ne '2') { Write-Host 'Hiçbir şey değiştirilmedi.'; return }

$wifi = (Get-NetAdapter -Physical | Where-Object { $_.NdisPhysicalMedium -eq 9 -or $_.Name -eq 'Wi-Fi' } | Select-Object -First 1).Name
if (-not $wifi) { Say 'Wi-Fi kartı bulunamadı.'; return }
$net = Get-Ssid
if ("$net" -notmatch 'GSB|KYK') { $net = 'GSBWIFI' }
$original = Export-Net
if (-not $original) { Say "Bilgisayarda kayıtlı bir $net ağı yok. Önce Wi-Fi listesinden yurt ağına bağlanın, sonra bu dosyayı tekrar açın."; return }
$open = $original -match '<authentication>open</authentication>'

if ($choice -eq '2') {
  if (-not $open) { Say 'Bu ağ şifreli olduğu için kayıtlı ayarına dokunulmadı.'; return }
  if (Import-Net (Set-Random $original 'false')) { Join-Net; Say "$net için rastgele MAC adresi kapatıldı." }
  else { Import-Net $original | Out-Null; Say 'Ayar değiştirilemedi, eski hali geri yüklendi.' }
  return
}

Say "Ağ: $net"
Say '1/4 Yeniden bağlanılıyor'
Join-Net
if ((Get-Ssid) -ne $net) { Say "$net ağına bağlanılamadı. Ağa yakın bir yerde tekrar deneyin."; return }
if (Works) { Done 'ağa yeniden bağlanmak yetti.'; return }

Say '2/4 DNS ayarı otomatiğe alınıyor'
$old = @((Get-DnsClientServerAddress -InterfaceAlias $wifi -AddressFamily IPv4).ServerAddresses) -join ', '
Say "  Önceki DNS: $old"
Set-DnsClientServerAddress -InterfaceAlias $wifi -ResetServerAddresses
Join-Net
if (Works) { Done 'DNS ayarını otomatiğe almak yetti.'; return }

Say '3/4 VPN ve DPI araçları geçici olarak durduruluyor'
foreach ($p in Get-Process goodbyedpi, winws, winws2, ciadpi) { Say "  Kapatıldı: $($p.Name)"; Stop-Process -Id $p.Id -Force }
$stopped = @()
foreach ($s in Get-CimInstance Win32_Service | Where-Object { $_.State -eq 'Running' -and "$($_.Name) $($_.DisplayName) $($_.PathName)" -match 'goodbyedpi|zapret|winws|byedpi|ciadpi|splitwire|CloudflareWARP|Speedify|Proton ?VPN|Windscribe|WireGuardTunnel|OpenVPN|NordVPN|Surfshark|ExpressVPN|Mullvad' }) {
  Say "  Durduruldu: $($s.Name)"
  Stop-Service $s.Name -Force
  $stopped += $s.Name
}
foreach ($d in Get-CimInstance Win32_SystemDriver | Where-Object { $_.State -eq 'Running' -and $_.Name -match 'windivert' }) { Say "  Durduruldu: $($d.Name)"; sc.exe stop $d.Name | Out-Null }
Join-Net
if (Works) { Done 'VPN ya da DPI aracını durdurmak yetti. Bu araçlar bilgisayar yeniden başlayınca geri açılabilir.'; return }

Say '4/4 Rastgele MAC adresi açılıyor'
if (-not $open) {
  Say '  Bu ağ şifreli olduğu için bu adım atlandı.'
} elseif ($original -match '<enableRandomization>\s*true') {
  Say '  Bu ayar zaten açık.'
} else {
  ipconfig /release "$wifi" | Out-Null
  if (Import-Net (Set-Random $original 'true')) {
    Join-Net
    if (Works) {
      if ($stopped) { Say '  Durdurulan araçlar, girişi bozmasın diye kapalı bırakıldı. Bilgisayar yeniden başlayınca açılabilirler.' }
      Done 'rastgele MAC adresi açmak yetti. Geri kapatmak için dosyayı tekrar açıp 2 yazın.'
      return
    }
  }
  Import-Net $original | Out-Null
  Say '  İşe yaramadı, eski ayar geri yüklendi.'
  Join-Net
}

foreach ($n in $stopped) { Start-Service $n }
Say ''
Say 'DÜZELMEDİ. Sırayla şunlar denenebilir:'
Say '- Tarayıcıdaki "Güvenli DNS kullan" ayarını kapatın.'
Say '- Aynı ağı telefonunuzdan deneyin. Telefonda da açılmıyorsa sorun yurdun ağındadır, yurt yönetimine haber verin.'
Say '- Bilgisayarı yeniden başlatıp dosyayı bir kez daha çalıştırın.'
