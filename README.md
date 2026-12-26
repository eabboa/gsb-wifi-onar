# GSB WiFi (KYK) giriş sayfası açılmıyor sorunu

Yurtta GSBWIFI ağına bağlanıyorsunuz ama `wifi.gsb.gov.tr` açılmıyorsa ya da tarayıcı DNS hatası veriyorsa bu script'i deneyebilirsiniz. Windows 10 ve 11 için yazıldı.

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
3. Yönetici iznini onaylayın, `1` yazıp Enter'a basın.
4. Giriş sayfası açılınca kendi hesabınızla giriş yapın.

## Ne yapıyor

Sırayla şunları dener ve sorun düzelince durur:

1. Ağa yeniden bağlanır.
2. Wi-Fi'ın DNS ayarını otomatiğe alır. Önceki DNS adresini rapora yazar.
3. VPN'leri ve GoodbyeDPI, zapret gibi araçları geçici olarak durdurur.
4. Sadece bu ağ için Windows'un rastgele MAC adresi ayarını açar. İşe yaramazsa eski haline döndürür.

Yaptıklarını masaüstündeki `gsbwifi-rapor.txt` dosyasına yazar.

## Geri alma

- Rastgele MAC adresini kapatmak için dosyayı tekrar açıp `2` yazın.
- Durdurulan VPN'ler ve araçlar için bilgisayarı yeniden başlatın. Kendiliğinden açılmayanları elle açabilirsiniz.

## Bilmeniz gerekenler

- Resmi bir araç değildir, GSB ile ilgisi yoktur.
- Şifre istemez ve veri toplamaz. Kodun tamamı `.bat` dosyasının içindedir, çalıştırmadan önce okuyabilirsiniz.
- Benim laptopumda bu sorunu script'in ilk hali çözdü. Bu sürüm sahte ağ komutlarıyla test edildi, her laptopta işe yarayacağının garantisi yoktur.
- Telefonunuzda da giriş sayfası açılmıyorsa sorun yurdun ağındadır. Yurt yönetimine haber verin.
- Kod yapay zeka yardımıyla yazıldı.
