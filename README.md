# GSB WiFi (KYK) giriş sayfası açılmıyor sorunu

Yurtta GSBWIFI ağına bağlanıyorsunuz ama `wifi.gsb.gov.tr` açılmıyorsa ya da tarayıcı DNS hatası veriyorsa bu script'i deneyebilirsiniz. Windows 10 ve 11 için yazıldı.

[![Windows testi](https://github.com/eabboa/gsb-wifi-onar/actions/workflows/test.yml/badge.svg)](https://github.com/eabboa/gsb-wifi-onar/actions/workflows/test.yml)

- Kurulum yok, tek dosya. TC kimlik numaranızı ve şifrenizi istemez.
- Bağlantının tam olarak nerede koptuğunu söyler: Wi-Fi, IP adresi, gateway, DNS ya da giriş sunucusu.
- Sorun laptopta değilse ayarlarınızla oynamaya devam etmez, bunu size söyler.
- Kalıcı ayar değişikliklerinin çoğunu `2` yazarak geri alabilirsiniz.

Elle çözüm ve sorunun nedeni: [GSB WiFi giriş sayfası açılmıyor, çözüm sayfası](https://enesardabaydas.dev/Engineering-Projects/GSB-WiFi-Giris-Sayfasi-Acilmiyor)

## Hangi sorunlar için

- GSB WiFi bağlanıyor ama internet yok
- KYK WiFi giriş ekranı gelmiyor
- `wifi.gsb.gov.tr` açılmıyor, "Bu siteye ulaşılamıyor" yazıyor
- `DNS_PROBE_FINISHED_NXDOMAIN`, `DNS_PROBE_FINISHED_NO_INTERNET` ya da "DNS adresi bulunamadı" hatası
- KYK yurt interneti telefonda çalışıyor, laptopta çalışmıyor
- GoodbyeDPI, zapret, WARP ya da VPN kurduktan sonra GSB WiFi açılmıyor

## Nasıl kullanılır

1. [GSB-WiFi-Onar.bat](https://github.com/eabboa/gsb-wifi-onar/raw/main/GSB-WiFi-Onar.bat) dosyasını indirin. Yurt interneti açılmadığı için indirirken telefonunuzun internetini kullanabilirsiniz.
2. Dosyaya çift tıklayın. SmartScreen uyarısı çıkarsa **Ek bilgi**'ye, sonra **Yine de çalıştır**'a tıklayın. Bu uyarı, dosya imzalı olmadığı için çıkar.
3. Yönetici iznini onaylayın, `1` yazıp Enter'a basın. Hiçbir şeyi değiştirmeden sadece sorunu görmek için `3` yazın.
4. Giriş sayfası açılınca kendi hesabınızla giriş yapın.

## Ne yapıyor

Önce bağlantının nerede koptuğuna bakar: Wi-Fi, IP adresi, gateway, DNS ya da giriş sayfası. Sonra şunları sırayla dener ve sorun düzelince durur:

1. Kapalı Wi-Fi kartını ve Windows servislerini açar. Kayıtlı ağ yoksa ekler. Proxy'yi, hosts dosyasındaki GSB satırlarını ve VPN'lerden kalan DNS kurallarını (NRPT) kaldırır.
2. Elle yazılmış IP ve DNS ayarını otomatiğe alır.
3. VPN'leri ve GoodbyeDPI, zapret gibi araçları geçici olarak durdurur. Sorun giriş sunucusundaysa 3 dakika boyunca tekrar dener ve burada durur.
4. VMware, VirtualBox ve Npcap gibi programların Wi-Fi kartına eklediği sürücüleri kapatır, kartı yeniden başlatır.
5. Sadece bu ağ için rastgele MAC adresi ayarını değiştirir. Kapalıysa açar, zaten açıksa kapatır.
6. Wi-Fi bandını değiştirir (2.4 GHz ya da 5 GHz).
7. Wi-Fi kartının güç tasarrufu özelliklerini kapatır.
8. Hiçbiri olmazsa Winsock'u sıfırlar ve bilgisayarı yeniden başlatmanızı ister.

4, 5, 6 ve 7. adımlar işe yaramazsa eski haline döner. Bu sırada Wi-Fi birkaç kez kopar. En fazla 5-6 dakika sürer.

Yaptıklarını masaüstündeki `gsbwifi-rapor.txt` dosyasına yazar. Raporda önceki proxy, IP ve DNS adresleriniz olabilir, paylaşmadan önce bakın.

## Geri alma

- Dosyayı tekrar açıp `2` yazın. Proxy, DNS, NRPT, hosts, MAC adresi ve Wi-Fi kartı ayarları eski haline döner.
- Durdurulan VPN'ler ve araçlar için bilgisayarı yeniden başlatın. Kendiliğinden açılmayanları elle açabilirsiniz.
- Elle yazılmış IP adresi ve Winsock sıfırlaması otomatik geri alınmaz. Eski IP adresi raporda yazar.

## Neyi çözemez

- Yurdun ağı ya da giriş sunucusu çalışmıyorsa. Telefonunuzda da açılmıyorsa sorun büyük ihtimalle budur, yurt yönetimine haber verin.
- Kotanız dolduysa, hesabınız kapalıysa ya da başka bir cihazda oturumunuz açıksa.
- Wi-Fi kartı bozuksa ya da sürücüsü yoksa.
- Sizin yerinize giriş yapmaz ve oturumu açık tutmaz.
- Tarayıcıdaki "Güvenli DNS kullan" ayarını değiştirmez. Sayfa sadece tarayıcıda açılmıyorsa onu elle kapatın.

## Bilmeniz gerekenler

- Resmi bir araç değildir, GSB ile ilgisi yoktur.
- Şifre istemez ve veri toplamaz. İnternetin çalışıp çalışmadığını anlamak için sadece Microsoft'un test adresine bakar. Kodun tamamı `.bat` dosyasının içindedir, çalıştırmadan önce okuyabilirsiniz.
- İlk sürümü kendi laptopumda, gerçek yurt ağında denedim ve sorunu rastgele MAC adresi adımı çözdü. Güncel sürüm Windows üzerinde sahte ağ komutlarıyla test edilir, gerçek yurt ağında henüz denenmedi. Her laptopta işe yarayacağının garantisi yoktur.
- Kod yapay zeka yardımıyla yazıldı.
