# Gerçek ağa dokunmadan, sahte komutlarla her arıza türünü dener
param($fixAt,$choice='1',[switch]$keepstate)
$ErrorActionPreference='Continue'
$tmp=Join-Path ([IO.Path]::GetTempPath()) 'gsb-test'
$Q=[ordered]@{nrpt='10.2.0.1';proxy=1;pac='http://x/p.pac';dnsman='8.8.8.8';dhcp='Disabled';vpn=$true;bind=$true;band='0';coal='1';winsock=$false;adapter='Disabled'}
$global:Q=$Q; $global:joined=$false
$global:xml=if($fixAt -eq 'noprofile'){''}elseif($fixAt -eq 'macoff'){'<WLANProfile><name>GSBWIFI</name><authentication>open</authentication><MacRandomization><enableRandomization>true</enableRandomization></MacRandomization></WLANProfile>'}else{'<WLANProfile><name>GSBWIFI</name><authentication>open</authentication></WLANProfile>'}
if(-not $keepstate){Remove-Item "$tmp/pd" -Recurse -Force -EA 0}; New-Item "$tmp/pd","$tmp/sr/System32/drivers/etc" -ItemType Directory -Force|Out-Null
$env:ProgramData="$tmp/pd";$realRoot=$env:SystemRoot;$env:SystemRoot="$tmp/sr"
function good{ switch($fixAt){'noprofile'{$global:xml -ne ''}'dns'{$Q.dnsman -eq ''}'vpn'{!$Q.vpn}'bind'{!$Q.bind}'mac'{$global:xml -match 'ization>true'}'macoff'{$global:xml -match 'ization>false'}'portal'{$true}'band'{$Q.band -eq '2'}'coal'{$Q.coal -eq '0'}default{$false}}}
function Start-Sleep{};function Read-Host{$choice};function Start-Process($u){"OPEN $u"}
function Get-Service($n){[pscustomobject]@{Status=if($n -eq 'Dhcp'){'Stopped'}else{'Running'}}}
function Start-Service($n){"START $n"|Out-Host}
function Get-NetAdapter{[pscustomobject]@{Name='Wi-Fi';NdisPhysicalMedium=9;Status=$Q.adapter;InterfaceGuid='{g}'}}
function Enable-NetAdapter{$Q.adapter='Up'};function Restart-NetAdapter{}
function netsh{$a=$args -join ' ';$global:LASTEXITCODE=0
 if($a -match 'show interfaces'){'    SSID                   : GSBWIFI'}
 elseif($a -match 'export' -and $global:xml){$d=($args|?{"$_" -match '^folder='}) -replace '^folder=','';[IO.File]::WriteAllText((Join-Path $d 'x.xml'),$global:xml)}
 elseif($a -match 'add profile'){$f=($args|?{"$_" -match '^filename='}) -replace '^filename=','';$global:xml=[IO.File]::ReadAllText($f)}
 elseif($a -match 'winsock'){$Q.winsock=$true}}
function Get-NetIPAddress{[pscustomobject]@{AddressState='Preferred';IPAddress='10.1.1.1'}}
function Clear-DnsClientCache{};function ipconfig{}
function Get-DnsClientServerAddress{[pscustomobject]@{ServerAddresses=@('9.9.9.9')}}
function Set-DnsClientServerAddress([string]$InterfaceAlias,$ServerAddresses,[switch]$ResetServerAddresses){$Q.dnsman=if($ResetServerAddresses){''}else{$ServerAddresses -join ','}}
function Get-NetIPInterface{[pscustomobject]@{Dhcp=$Q.dhcp}};function Set-NetIPInterface{$Q.dhcp='Enabled'};function Remove-NetRoute{}
function Get-ItemProperty($p){if("$p" -match 'Tcpip'){[pscustomobject]@{NameServer=$Q.dnsman}}else{[pscustomobject]@{ProxyEnable=$Q.proxy;ProxyServer='1.2.3.4:80';AutoConfigURL=$Q.pac}}}
function Set-ItemProperty($p,$n,$v){if($n -eq 'ProxyEnable'){$Q.proxy=$v}else{$Q.pac=$v}};function Remove-ItemProperty{$Q.pac=''}
function Get-Process{};function Stop-Service{$Q.vpn=$false}
function Get-CimInstance($c){if($c -eq 'Win32_Service'){[pscustomobject]@{Name='CloudflareWARP';DisplayName='';PathName='';State='Running'}}}
function Get-NetAdapterBinding{[pscustomobject]@{ComponentID='vmware_bridge';DisplayName='VMware Bridge';Enabled=$Q.bind};[pscustomobject]@{ComponentID='ms_tcpip';DisplayName='IP';Enabled=$true}}
function Disable-NetAdapterBinding{$Q.bind=$false};function Enable-NetAdapterBinding{$Q.bind=$true}
function Get-NetAdapterAdvancedProperty{[pscustomobject]@{RegistryKeyword='RoamingPreferredBandType';DisplayName='Preferred Band';RegistryValue=@($Q.band);ValidRegistryValues=@('0','1','2')};[pscustomobject]@{RegistryKeyword='*PacketCoalescing';DisplayName='Packet Coalescing';RegistryValue=@($Q.coal);ValidRegistryValues=@('0','1')}}
function Set-NetAdapterAdvancedProperty($Name,$RegistryKeyword,$RegistryValue,[switch]$NoRestart){if($RegistryKeyword -match 'Coal'){$Q.coal="$RegistryValue"}else{$Q.band="$RegistryValue"}}
function Invoke-WebRequest{};function Get-NetRoute{[pscustomobject]@{NextHop='10.0.0.1';InterfaceAlias='Wi-Fi'}}
function Get-NetNeighbor{[pscustomobject]@{LinkLayerAddress='00-00-00-00-00-00'}}
function Resolve-DnsName{if(good){[pscustomobject]@{IPAddress='127.0.0.1'}}}
function Get-DnsClientNrptRule{if($Q.nrpt){[pscustomobject]@{Name='r1';Namespace=@('.');NameServers=@('10.2.0.1')}}}
function Remove-DnsClientNrptRule{$Q.nrpt=''};function Add-DnsClientNrptRule($Namespace,$NameServers){$Q.nrpt="$NameServers"}
$src=[IO.File]::ReadAllText((Join-Path $PSScriptRoot '../GSB-WiFi-Onar.bat')).Replace('System32\drivers\etc\hosts','System32/drivers/etc/hosts').Replace('function PortOpen($ip) {','function PortOpen($ip) { return $global:portalUp }; function Old($ip) {')
$global:portalUp=($fixAt -ne 'portal')
Set-Content "$tmp/sr/System32/drivers/etc/hosts" "127.0.0.1 localhost","1.1.1.1 wifi.gsb.gov.tr"
$start=$Q|ConvertTo-Json -Compress
$out=Invoke-Expression $src *>&1 | Out-String
$fails=@()
function must($ok,$t){if(-not $ok){$script:fails+=$t}}
$mid=$Q|ConvertTo-Json -Compress
if($choice -eq '1'){ must ($Q.nrpt -eq '') 'nrpt kaldirilmadi'; must ($Q.proxy -eq 0 -and $Q.pac -eq '') 'proxy kapatilmadi'; must (-not ((Get-Content "$tmp/sr/System32/drivers/etc/hosts") -match 'gsb')) 'hosts temizlenmedi' }
if($choice -eq '3'){ must ($mid -eq $start) 'teshis ayar degistirdi'; must ($out -match 'Wi-Fi kartı kapalı') 'teshis mesaji yok' }
elseif($fixAt -eq 'none'){ must ($out -match 'HENÜZ DÜZELMEDİ') 'son mesaj yok'; must $Q.winsock 'winsock yok'; must ($Q.bind -and $Q.band -eq '0' -and $Q.coal -eq '1') 'ise yaramayan ayar geri alinmadi' }
elseif($fixAt -eq 'portal'){ must ($out -match 'SORUN LAPTOPUNUZDA GÖRÜNMÜYOR') 'portal mesaji yok'; must (-not $Q.winsock) 'gereksiz winsock'; must ($Q.bind) 'gereksiz surucu' }
else{ must ($out -match 'DÜZELDİ:') 'duzelmedi'; must (-not $Q.winsock) 'gereksiz winsock' }
if($choice -eq '1'){
  $choice='2'; $undo=Invoke-Expression $src *>&1 | Out-String
  must ($Q.proxy -eq 1 -and $Q.pac -ne '' -and $Q.nrpt -ne '' -and $Q.dnsman -eq '8.8.8.8' -and $Q.bind -and $Q.band -eq '0' -and $Q.coal -eq '1') "geri alma eksik: $($Q|ConvertTo-Json -Compress)"
  must (($global:xml -match 'ization>true') -eq ($fixAt -eq 'macoff')) 'mac geri alinmadi'
  must ((Get-Content "$tmp/sr/System32/drivers/etc/hosts") -match '1.1.1.1') 'hosts geri alinmadi'
}
if($fails.Count){ "HATA  $fixAt : $($fails -join ' ; ')"; $out; $undo; exit 1 } else { "TAMAM $fixAt $(($out -split "`n" | Select-String 'DÜZELDİ|HENÜZ|SORUN|Teşhis bitti').Line)"; exit 0 }
