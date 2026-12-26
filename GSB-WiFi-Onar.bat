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
# GSB WiFi onarma aracı, sürüm 3
# Şifre istemez, veri toplamaz. Sadece bağlantıyı denemek için Microsoft'un test adresine bakar.
[Threading.Thread]::CurrentThread.CurrentCulture = [Globalization.CultureInfo]::InvariantCulture
$ErrorActionPreference = 'SilentlyContinue'
$ProgressPreference = 'SilentlyContinue'
$site = 'wifi.gsb.gov.tr'
$log = Join-Path ([Environment]::GetFolderPath('Desktop')) 'gsbwifi-rapor.txt'
$store = Join-Path $env:ProgramData 'GSB-WiFi-Onar'
$saveFile = Join-Path $store 'yedek.json'
$hosts = Join-Path $env:SystemRoot 'System32\drivers\etc\hosts'
$inet = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings'
Set-Content $log "GSB WiFi raporu, sürüm 3, $(Get-Date -Format 'yyyy-MM-dd HH:mm')" -Encoding UTF8
function Say($t) { Write-Host $t; Add-Content $log $t -Encoding UTF8 }

# ---------- Yedek ----------
$save = @{}
if (Test-Path $saveFile) { (Get-Content $saveFile -Raw -Encoding UTF8 | ConvertFrom-Json).PSObject.Properties | ForEach-Object { $save[$_.Name] = $_.Value } }
function Keep($key, $value) {
  if ($save.ContainsKey($key)) { return }
  $save[$key] = $value
  New-Item $store -ItemType Directory -Force | Out-Null
  $save | ConvertTo-Json -Depth 5 | Set-Content $saveFile -Encoding UTF8
}

# ---------- Ağ ----------
function Get-Ssid {
  $m = netsh wlan show interfaces | Select-String '^\s*SSID\s*:\s*(.+)$' | Select-Object -First 1
  if ($m) { return $m.Matches[0].Groups[1].Value.Trim() }
  # Windows 11, konum izni kapalıyken netsh ile ağ adını göstermez
  $p = Get-NetConnectionProfile -InterfaceAlias $wifi | Select-Object -First 1
  if ($p) { return ($p.Name -replace '\s\d+$', '') }
}
function Get-WifiIp {
  (Get-NetIPAddress -InterfaceAlias $wifi -AddressFamily IPv4 | Where-Object { $_.AddressState -eq 'Preferred' -and $_.IPAddress -notlike '169.254.*' } | Select-Object -First 1).IPAddress
}
function Join-Net {
  netsh wlan disconnect | Out-Null
  Start-Sleep 3
  netsh wlan connect name="$net" ssid="$net" | Out-Null
  foreach ($i in 1..20) { Start-Sleep 1; if (Get-WifiIp) { break } }
  Start-Sleep 3
  Clear-DnsClientCache
}
function Restart-Wifi {
  Restart-NetAdapter -Name $wifi
  Start-Sleep 8
  Join-Net
}
function PortOpen($ip) {
  foreach ($p in 443, 80) {
    $c = New-Object Net.Sockets.TcpClient
    try { if ($c.ConnectAsync($ip, $p).Wait(3000) -and $c.Connected) { return $true } } catch {} finally { $c.Close() }
  }
  return $false
}
function HasInternet {
  $r = Invoke-WebRequest 'http://www.msftconnecttest.com/connecttest.txt' -UseBasicParsing -TimeoutSec 5
  return ("$($r.Content)" -eq 'Microsoft Connect Test')
}
# Bağlantının nerede koptuğunu bulur
function Check {
  if ((Get-Ssid) -ne $net) { return 'wifi' }
  if (-not (Get-WifiIp)) { return 'ip' }
  # Başka bir bağlantı (kablo, USB ile telefon) varsa internet testi Wi-Fi'ı göstermez
  $other = Get-NetRoute -DestinationPrefix '0.0.0.0/0' | Where-Object { $_.InterfaceAlias -ne $wifi }
  if (-not $other -and (HasInternet)) { return 'net' }
  $servers = @((Get-DnsClientServerAddress -InterfaceAlias $wifi -AddressFamily IPv4).ServerAddresses)
  foreach ($i in 1..3) {
    foreach ($s in $servers) {
      $a = Resolve-DnsName -Name $site -Type A -Server $s -DnsOnly -NoHostsFile -QuickTimeout | Where-Object { $_.IPAddress } | Select-Object -First 1
      if ($a) {
        if (-not (PortOpen "$($a.IPAddress)")) { return 'portal' }
        # Sunucu cevap verse de hosts ya da NRPT kuralı tarayıcıyı başka yere yollayabilir
        if (Resolve-DnsName -Name $site -Type A | Where-Object { $_.IPAddress }) { return 'ok' } else { return 'sys' }
      }
    }
    Start-Sleep 1
  }
  $gw = (Get-NetRoute -InterfaceAlias $wifi -DestinationPrefix '0.0.0.0/0' | Select-Object -First 1).NextHop
  $nb = Get-NetNeighbor -InterfaceAlias $wifi -IPAddress $gw | Select-Object -First 1
  if (-not $nb -or "$($nb.LinkLayerAddress)" -match '^(00-?){6}$|^$') { return 'arp' }
  return 'dns'
}
$why = @{
  wifi   = 'Wi-Fi ağına bağlanılamıyor.'
  ip     = 'Ağa bağlanıldı ama ağ bir IP adresi vermedi.'
  arp    = 'IP adresi alındı ama gateway cevap vermiyor.'
  dns    = 'Gateway cevap veriyor ama DNS sunucusu giriş sayfasını bulamıyor.'
  sys    = 'DNS sunucusu cevap veriyor ama Windows içindeki bir ayar bu cevabı engelliyor.'
  portal = 'Giriş sayfasının adresi bulundu ama sayfa cevap vermiyor.'
  ok     = 'Giriş sayfası cevap veriyor.'
  net    = 'İnternet çalışıyor.'
}
function Works {
  $script:last = Check
  Say "  Durum: $($why[$script:last])"
  return ($script:last -eq 'ok' -or $script:last -eq 'net')
}
# Akşam yoğunluğunda giriş sunucusu geç cevap verir. Ayar değiştirmek yerine beklenir.
function Wait-Portal {
  if ($script:last -ne 'portal') { return $false }
  Say '  Laptopunuz ağa ulaşıyor ama giriş sunucusu cevap vermiyor. Yoğunluk olabilir, 3 dakika boyunca tekrar deneniyor.'
  foreach ($i in 1..12) { Start-Sleep 12; $script:last = Check; if ($script:last -eq 'ok' -or $script:last -eq 'net') { return $true } }
  return $false
}
function Get-BlockingNrpt { @(Get-DnsClientNrptRule | Where-Object { @($_.Namespace) -contains '.' -or "$($_.Namespace)" -match 'gsb\.gov\.tr' }) }
function Done($what) {
  Say ''
  Say "DÜZELDİ: $what"
  if ($script:stopped) { Say 'Durdurulan VPN ve DPI araçları girişi bozmasın diye kapalı bırakıldı. Bilgisayar yeniden başlayınca açılabilirler.' }
  if ($script:last -eq 'net') { Say 'İnternetiniz çalışıyor, yeniden giriş yapmanıza gerek yok.' }
  else { Say 'Giriş sayfası açılıyor. Kendi hesabınızla giriş yapın.'; Start-Process "http://$site" }
  Say 'Yapılan değişiklikleri geri almak için dosyayı tekrar açıp 2 yazın.'
}

# ---------- Kayıtlı ağ ayarı ----------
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
function New-OpenProfile {
  "<?xml version=`"1.0`"?><WLANProfile xmlns=`"http://www.microsoft.com/networking/WLAN/profile/v1`"><name>$net</name><SSIDConfig><SSID><name>$net</name></SSID></SSIDConfig><connectionType>ESS</connectionType><connectionMode>manual</connectionMode><MSM><security><authEncryption><authentication>open</authentication><encryption>none</encryption><useOneX>false</useOneX></authEncryption></security></MSM></WLANProfile>"
}

# ---------- Menü ----------
Write-Host ''
Write-Host 'GSB WiFi ONARMA ARACI (resmi değildir, GSB ile ilgisi yoktur)'
Write-Host ''
Write-Host '1 = Onar. Bağlantının nerede koptuğuna bakar, çözümleri sırayla dener ve düzelince durur.'
Write-Host '    Proxy, DNS, IP, VPN, DPI araçları, Wi-Fi sürücü ayarları ve MAC adresi değişebilir.'
Write-Host '    Bu sırada Wi-Fi birkaç kez kopar. En fazla 5-6 dakika sürer.'
Write-Host '2 = Bu aracın değiştirdiği ayarları geri al'
Write-Host '3 = Sadece teşhis et, hiçbir ayarı değiştirme'
Write-Host 'Başka bir tuş = Hiçbir şey yapmadan çık'
Write-Host ''
$choice = "$(Read-Host 'Seçiminiz')".Trim()
if ($choice -notin '1', '2', '3') { Write-Host 'Hiçbir şey değiştirilmedi.'; return }

foreach ($s in 'WlanSvc', 'Dhcp', 'Dnscache') {
  if ((Get-Service $s).Status -eq 'Running') { continue }
  if ($choice -eq '3') { Say "Bu Windows servisi kapalı: $s" } else { Say "Kapalı olan Windows servisi başlatıldı: $s"; Start-Service $s }
}
$card = Get-NetAdapter -Physical | Where-Object { $_.NdisPhysicalMedium -eq 9 -or $_.Name -eq 'Wi-Fi' } | Select-Object -First 1
if (-not $card) { Say 'Wi-Fi kartı bulunamadı. Sürücüsü silinmiş ya da kart kapatılmış olabilir. Laptop üreticisinin sitesinden Wi-Fi sürücüsünü kurun.'; return }
$wifi = $card.Name
if ($card.Status -eq 'Disabled' -and $choice -eq '3') { Say 'Wi-Fi kartı kapalı. Dosyayı tekrar açıp 1 yazarsanız açılır.'; return }
if ($card.Status -eq 'Disabled') { Say 'Wi-Fi kartı kapalıydı, açıldı.'; Enable-NetAdapter -Name $wifi -Confirm:$false; Start-Sleep 8 }
$net = Get-Ssid
if ("$net" -notmatch 'GSB|KYK') { $net = 'GSBWIFI' }
$script:stopped = @()
$tools = 'goodbyedpi|zapret|winws|byedpi|ciadpi|splitwire|CloudflareWARP|Speedify|Proton ?VPN|Windscribe|WireGuardTunnel|OpenVPN|NordVPN|Surfshark|ExpressVPN|Mullvad|AdGuard'

# ---------- Teşhis ----------
if ($choice -eq '3') {
  Say "Ağ: $net"
  Works | Out-Null
  $p = Get-ItemProperty $inet
  if ($p.ProxyEnable -eq 1 -or $p.AutoConfigURL) { Say '- Proxy açık.' }
  if (Get-Content $hosts | Where-Object { $_ -match '^\s*[^#\s]\S*\s.*gsb\.gov\.tr' }) { Say '- hosts dosyasında GSB adresi için elle yazılmış satır var.' }
  if (@(Get-BlockingNrpt).Count) { Say '- VPN programından kalmış olabilecek bir DNS kuralı (NRPT) var.' }
  if ("$((Get-NetIPInterface -InterfaceAlias $wifi -AddressFamily IPv4).Dhcp)" -eq 'Disabled') { Say '- IP adresi elle yazılmış.' }
  if ("$((Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\$($card.InterfaceGuid)").NameServer)") { Say '- DNS adresi elle yazılmış.' }
  foreach ($x in Get-CimInstance Win32_Service | Where-Object { $_.State -eq 'Running' -and "$($_.Name) $($_.DisplayName) $($_.PathName)" -match $tools }) { Say "- Çalışan VPN ya da DPI aracı: $($x.Name)" }
  Say 'Teşhis bitti, hiçbir ayar değiştirilmedi. Onarmak için dosyayı tekrar açıp 1 yazın.'
  return
}

# ---------- Geri alma ----------
if ($choice -eq '2') {
  if (-not $save.Count) { Say 'Geri alınacak bir değişiklik yok.'; return }
  if ($save.ContainsKey('net')) { $net = $save['net'] }
  if ($save.ContainsKey('proxyEnable')) { Set-ItemProperty $inet ProxyEnable ([int]$save['proxyEnable']); Say 'Proxy ayarı geri alındı.' }
  if ($save.ContainsKey('proxyScript')) { Set-ItemProperty $inet AutoConfigURL "$($save['proxyScript'])"; Say 'Proxy kurulum betiği geri alındı.' }
  if ($save.ContainsKey('dns')) { Set-DnsClientServerAddress -InterfaceAlias $wifi -ServerAddresses @("$($save['dns'])" -split ','); Say 'DNS ayarı geri alındı.' }
  if ($save.ContainsKey('hosts')) { Add-Content $hosts ("$($save['hosts'])" -split "`n"); Say 'hosts dosyasındaki satırlar geri kondu.' }
  foreach ($x in @("$($save['nrpt'])" -split ';')) { if ($x) { $ns, $servers = $x -split '\|', 2; Add-DnsClientNrptRule -Namespace @($ns -split ',') -NameServers @($servers -split ',') | Out-Null; Say 'DNS kuralı (NRPT) geri kondu.' } }
  foreach ($k in @($save.Keys | Where-Object { $_ -like 'adv:*' })) { Set-NetAdapterAdvancedProperty -Name $wifi -RegistryKeyword $k.Substring(4) -RegistryValue $save[$k]; Say "Wi-Fi kartı ayarı geri alındı: $($k.Substring(4))" }
  foreach ($c in @("$($save['bindings'])" -split ',')) { if ($c) { Enable-NetAdapterBinding -Name $wifi -ComponentID $c; Say "Sürücü geri açıldı: $c" } }
  if ($save.ContainsKey('mac')) { $x = Export-Net; if ($x -and (Import-Net (Set-Random $x "$($save['mac'])"))) { Say 'MAC adresi ayarı geri alındı.' } }
  Remove-Item $saveFile
  Say 'Geri alma bitti. Durdurulan VPN ve DPI araçları için bilgisayarı yeniden başlatın.'
  return
}

# ---------- Onarma ----------
Say "Ağ: $net"
if (Get-NetRoute -DestinationPrefix '0.0.0.0/0' | Where-Object { $_.InterfaceAlias -ne $wifi }) { Say 'Not: Wi-Fi dışında bir bağlantı daha var. Kabloyu ya da USB ile bağlı telefonu çıkarırsanız sonuç daha doğru olur.' }
Say '1/8 Temel ayarlar kontrol ediliyor'
$lines = @(Get-Content $hosts | Where-Object { $_ -match '^\s*[^#\s]\S*\s.*gsb\.gov\.tr' })
if ($lines.Count) {
  Keep 'hosts' ($lines -join "`n")
  $rest = @(Get-Content $hosts | Where-Object { $lines -notcontains $_ })
  Set-Content $hosts $rest
  Say '  hosts dosyasında GSB adresi için elle yazılmış satır vardı, kaldırıldı.'
}
$px = Get-ItemProperty $inet
if ($px.ProxyEnable -eq 1) { Keep 'proxyEnable' 1; Set-ItemProperty $inet ProxyEnable 0; Say "  Proxy açıktı, kapatıldı: $($px.ProxyServer)" }
if ($px.AutoConfigURL) { Keep 'proxyScript' $px.AutoConfigURL; Remove-ItemProperty $inet AutoConfigURL; Say '  Proxy kurulum betiği vardı, kapatıldı.' }
$nrpt = @(Get-BlockingNrpt)
if ($nrpt.Count) {
  Keep 'nrpt' (@($nrpt | ForEach-Object { "$(@($_.Namespace) -join ',')|$(@($_.NameServers) -join ',')" }) -join ';')
  foreach ($x in $nrpt) { Remove-DnsClientNrptRule -Name $x.Name -Force }
  Say '  VPN programından kalmış olabilecek DNS kuralı (NRPT) kaldırıldı.'
}
$original = Export-Net
if (-not $original) {
  Say "  Bilgisayarda kayıtlı $net ağı yoktu, eklendi."
  Import-Net (New-OpenProfile) | Out-Null
  $original = Export-Net
}
$open = $original -match '<authentication>open</authentication>'
Join-Net
if (Works) { Done 'temel ayarlar ve yeniden bağlanmak yetti.'; return }

Say '2/8 IP ve DNS otomatiğe alınıyor'
if ("$((Get-NetIPInterface -InterfaceAlias $wifi -AddressFamily IPv4).Dhcp)" -eq 'Disabled') {
  Say "  Elle yazılmış IP vardı, otomatiğe alındı: $(Get-WifiIp)"
  Remove-NetRoute -InterfaceAlias $wifi -DestinationPrefix '0.0.0.0/0' -Confirm:$false
  Set-NetIPInterface -InterfaceAlias $wifi -AddressFamily IPv4 -Dhcp Enabled
}
$guid = (Get-NetAdapter -Name $wifi).InterfaceGuid
$manual = "$((Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\$guid").NameServer)"
if ($manual) { Keep 'dns' (@($manual -split '[,\s]+' | Where-Object { $_ }) -join ','); Say "  Elle yazılmış DNS vardı: $manual" }
Set-DnsClientServerAddress -InterfaceAlias $wifi -ResetServerAddresses
ipconfig /release "$wifi" | Out-Null
Join-Net
ipconfig /renew "$wifi" | Out-Null
if (Works) { Done 'IP ve DNS ayarını otomatiğe almak yetti.'; return }

Say '3/8 VPN ve DPI araçları geçici olarak durduruluyor'
foreach ($p in Get-Process goodbyedpi, winws, winws2, ciadpi) { Say "  Kapatıldı: $($p.Name)"; Stop-Process -Id $p.Id -Force }
foreach ($s in Get-CimInstance Win32_Service | Where-Object { $_.State -eq 'Running' -and "$($_.Name) $($_.DisplayName) $($_.PathName)" -match $tools }) {
  Say "  Durduruldu: $($s.Name)"
  Stop-Service $s.Name -Force
  $script:stopped += $s.Name
}
foreach ($d in Get-CimInstance Win32_SystemDriver | Where-Object { $_.State -eq 'Running' -and $_.Name -match 'windivert' }) { Say "  Durduruldu: $($d.Name)"; sc.exe stop $d.Name | Out-Null; $script:stopped += $d.Name }
Join-Net
if (Works) { Done 'VPN ya da DPI aracını durdurmak yetti.'; return }
if (Wait-Portal) { Done 'giriş sunucusu yoğundu, bekleyince cevap verdi.'; return }
if ($script:last -eq 'portal') {
  foreach ($n in $script:stopped) { Start-Service $n }
  Say ''
  Say 'SORUN LAPTOPUNUZDA GÖRÜNMÜYOR. Ağ ve DNS çalışıyor ama GSB giriş sunucusu cevap vermiyor.'
  Say 'Kalan adımlar bunu düzeltemeyeceği için atlandı. Biraz sonra tekrar deneyin, devam ederse yurt yönetimine haber verin.'
  return
}

Say '4/8 Wi-Fi kartına eklenen sürücüler geçici olarak kapatılıyor'
$off = @(Get-NetAdapterBinding -Name $wifi | Where-Object { $_.Enabled -and $_.ComponentID -notlike 'ms_*' })
foreach ($b in $off) { Say "  Kapatıldı: $($b.DisplayName)"; Disable-NetAdapterBinding -Name $wifi -ComponentID $b.ComponentID }
Restart-Wifi
if (Works) { if ($off.Count) { Keep 'bindings' (@($off | ForEach-Object { $_.ComponentID }) -join ',') }; Done 'Wi-Fi kartını yeniden başlatmak ve ek sürücüleri kapatmak yetti.'; return }
foreach ($b in $off) { Enable-NetAdapterBinding -Name $wifi -ComponentID $b.ComponentID }
if ($off.Count) { Say '  İşe yaramadı, geri açıldı.'; Start-Sleep 5 }

Say '5/8 MAC adresi ayarı değiştiriliyor'
if (-not $open) { Say '  Bu ağ şifreli olduğu için bu adım atlandı.' }
else {
  # Ayar kapalıysa açar, zaten açıksa gerçek adresi dener
  $before = if ($original -match '<enableRandomization>\s*true') { 'true' } else { 'false' }
  $after = if ($before -eq 'true') { 'false' } else { 'true' }
  ipconfig /release "$wifi" | Out-Null
  if (Import-Net (Set-Random $original $after)) {
    Join-Net
    if (Works) {
      Keep 'net' $net; Keep 'mac' $before
      if ($after -eq 'true') { Done 'sadece bu ağ için rastgele MAC adresi açmak yetti.' } else { Done 'bu ağ için rastgele MAC adresini kapatmak yetti.' }
      return
    }
  }
  Import-Net $original | Out-Null
  Say '  İşe yaramadı, eski ayar geri yüklendi.'
}

Say '6/8 Wi-Fi bandı değiştiriliyor'
$band = Get-NetAdapterAdvancedProperty -Name $wifi | Where-Object { $_.RegistryKeyword -match 'PreferredBand|RoamingPreferredBandType' -or $_.DisplayName -match '^Preferred Band$|Tercih edilen bant' } | Select-Object -First 1
if ($band) {
  $was = @($band.RegistryValue)[0]
  foreach ($v in @($band.ValidRegistryValues | Where-Object { "$_" -ne "$was" })) {
    Set-NetAdapterAdvancedProperty -Name $wifi -RegistryKeyword $band.RegistryKeyword -RegistryValue $v
    Start-Sleep 8
    Join-Net
    if (Works) { Keep "adv:$($band.RegistryKeyword)" $was; Done 'Wi-Fi bandını değiştirmek yetti.'; return }
  }
  Set-NetAdapterAdvancedProperty -Name $wifi -RegistryKeyword $band.RegistryKeyword -RegistryValue $was
  Say '  İşe yaramadı, eski ayar geri yüklendi.'
  Start-Sleep 5
} else { Say '  Bu kartta bant ayarı yok.' }

Say '7/8 Wi-Fi kartının güç tasarrufu özellikleri kapatılıyor'
$adv = @(Get-NetAdapterAdvancedProperty -Name $wifi | Where-Object { $_.RegistryKeyword -in '*PacketCoalescing', '*PMARPOffload', '*PMNSOffload' -and "$(@($_.RegistryValue)[0])" -ne '0' })
if ($adv.Count) {
  foreach ($p in $adv) { Set-NetAdapterAdvancedProperty -Name $wifi -RegistryKeyword $p.RegistryKeyword -RegistryValue 0 -NoRestart }
  Restart-Wifi
  if (Works) { foreach ($p in $adv) { Keep "adv:$($p.RegistryKeyword)" @($p.RegistryValue)[0] }; Done 'Wi-Fi kartının güç tasarrufu özelliklerini kapatmak yetti.'; return }
  foreach ($p in $adv) { Set-NetAdapterAdvancedProperty -Name $wifi -RegistryKeyword $p.RegistryKeyword -RegistryValue @($p.RegistryValue)[0] -NoRestart }
  Restart-NetAdapter -Name $wifi
  Say '  İşe yaramadı, eski ayarlar geri yüklendi.'
} else { Say '  Kapatılacak bir özellik yok.' }

Say '8/8 Windows ağ bileşeni (Winsock) sıfırlanıyor'
netsh winsock reset | Out-Null
foreach ($n in $script:stopped) { Start-Service $n }
Say ''
Say "HENÜZ DÜZELMEDİ. Son durum: $($why[$script:last])"
Say 'Şimdi bilgisayarı yeniden başlatın ve dosyayı bir kez daha çalıştırın. Winsock sıfırlaması ancak o zaman etkili olur.'
Say 'Yine olmazsa:'
switch ($script:last) {
  'wifi'   { Say '- Ağa daha yakın bir yerde deneyin ve Wi-Fi listesinde ağın göründüğüne bakın. Uçak modu kapalı olmalı.' }
  'portal' { Say '- Giriş sunucusu cevap vermiyor. Biraz sonra tekrar deneyin, devam ederse yurt yönetimine haber verin.' }
  default  { Say '- Laptopu başka bir katta ya da odada deneyin. Orada çalışıyorsa sorun odanızdaki Wi-Fi cihazındadır.' }
}
Say '- Aynı ağı telefonunuzdan mobil veri kapalıyken deneyin. Telefonda da açılmıyorsa sorun yurdun ağındadır, yurt yönetimine haber verin.'
Say '- Sayfa sadece tarayıcıda açılmıyorsa tarayıcıdaki "Güvenli DNS kullan" ayarını kapatın ve bilgisayarın saatini kontrol edin.'
Say '- Kota dolduysa ya da başka bir cihazda oturumunuz açıksa bu araç yardımcı olmaz.'
