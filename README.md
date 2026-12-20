# Dosya İzin Denetçisi
Pardus için dosya izinlerini denetleyen Bash aracı. Bir dizin ağacında riskli izinli dosyaları (herkese yazılabilir, sahibi olmayan, çalıştırma izni olan betikler, SUID/SGID) bulur, raporlar, izin ve sahip değiştirir, izin şablonu uygular ve cron ile zamanlanabilir. BLM0365 dersi 2026-2027 Güz dönemi projesidir.

## Özellikler
- Tarama: herkese yazılabilir dosyalar, sahibi olmayan dosyalar, çalıştırma izni olan betikler, SUID/SGID biti açık dosyalar
- Rapor: tarih, dizin, tarama sonuçları ve izin dağılımı
- Dosya izni ve sahibi değiştirme (onay alınır)
- İzin şablonu uygulama (dizinler 755, dosyalar 644; kritik sistem dizinleri korunur)
- Cron ile zamanlanmış rapor
- Üç kip: CLI, TUI (whiptail), GUI (yad); üçü de aynı fonksiyonları çağırır
- Tarihli log kaydı

## Ayarlar

Ayarlar `ayarlar.conf` dosyasından okunur. Her biri ortam değişkeniyle de ezilebilir:

```bash
HEDEF_DIZIN=/tmp ./arac.sh --tara
```

| Değişken | Varsayılan | Açıklama |
|---|---|---|
| HEDEF_DIZIN | ~/test-dizin | Taranacak dizin |
| LOG_DOSYASI | ~/izin-denetcisi.log | Log dosyası |
| RAPOR_DOSYASI | ~/izin-raporu.txt | Rapor dosyası |
| DIZIN_IZNI | 755 | Şablonda dizinlere verilen izin |
| DOSYA_IZNI | 644 | Şablonda dosyalara verilen izin |
| ONAY_ATLA | 0 | 1 yapılırsa onay sorulmaz |

## Bağımlılıklar
- Zorunlu (Pardus'ta hazır gelir): `find`, `stat`, `chmod`, `chown`, `grep`, `awk`, `sort`, `realpath`, `id`
- Cron için: `crontab` (`cron` paketi)
- Arayüzler için: `whiptail` (TUI), `yad` (GUI)
- Geliştirme: `shellcheck`

Testlerin gerçekleştirildiği sistem: GNU/Linux Pardus 25

## Kurulum
Kurulum adımlarını sağlayan terminal komutları aşağıdaki gibidir:
```bash
git clone https://github.com/ysfcl/BLM0365_Linux_Projesi.git
cd BLM0365_Linux_Projesi
chmod +x arac.sh test/hazirla.sh
sudo apt install yad whiptail 
```

## Kullanım
| Komut | Açıklama |
|---|---|
| `./arac.sh --yardim` | Yardım metni |
| `./arac.sh --tara` | Taramaları ekrana yazar |
| `./arac.sh --rapor` | Raporu dosyaya yazar |
| `./arac.sh --son-rapor` | Son raporu gösterir |
| `./arac.sh --izin 600 dosya` | Dosya iznini değiştirir |
| `sudo HEDEF_DIZIN=$HOME/test-dizin ./arac.sh --sahip kullanici dosya` | Dosya sahibini değiştirir (root gerekir) |
| `./arac.sh --sablon [dizin]` | İzin şablonunu uygular |
| `./arac.sh --cron-ekle "0 2 * * *"` | Raporu crontab'a ekler |
| `./arac.sh --cron-durum` | Zamanlanmış görevi gösterir |
| `./arac.sh --cron-kaldir` | Zamanlanmış görevi kaldırır |
| `./arac.sh --tui` | Terminal menüsü |
| `./arac.sh --gui` | Grafik menü |

Örnek çıktı:

```
$ ./arac.sh --tara
--- Herkese yazılabilir dosyalar ---
/home/user/test-dizin/herkes-yazar.txt
...
```

## Zorunlu özellikler tablosu
| No | Özellik | Dosya | Satır | Fonksiyon / açıklama |
|----|---------|-------|-------|----------------------|
| 1 | Üç çalışma kipi | arac.sh | 351 | main (CLI, 351), tui_menu (whiptail, 216), gui_menu (yad, 285) |
| 2 | Cron ile zamanlama | arac.sh | 166 | cron_ekle (166), cron_kaldir (180), cron_durumu (189) |
| 3 | Günlük (log) tutma | arac.sh | 16 | log_yaz (16, `>>`), hata_cik (22); tarama komutlarında `2>>` (42) |
| 4 | Fonksiyonlar | arac.sh | 16 | log_yaz (16), tara_hepsi (62), rapor_uret (88) ve diğerleri |
| 5 | Koşul ve döngüler | arac.sh | 123 | izin_degistir (if, 123), main (case, 357), bagimlilik_kontrol (for, 29), tui_menu (while, 221) |
| 6 | Dizi | arac.sh | 5 | GEREKLI_ARACLAR |
| 7 | Pipe zinciri | arac.sh | 78 | izin_dagilimi (find, grep, sort, awk, sort) |
| 8 | Düzenli ifade | arac.sh | 81 | izin_dagilimi (grep -E, 81), izin_degistir (=~, 120), cron_ekle (=~, 169) |
| 9 | Ayarlar | ayarlar.conf | 4-10 | Ayar dosyası ve ortam değişkeni |
| 10 | Hata kontrolü | arac.sh | 22 | hata_cik (22), bagimlilik_kontrol (29), hedef_kontrol (36), izin_degistir (118), sahip_degistir (132), sablon_uygula (147) |

## Kısıtlar
- `--sahip` için root gerekir. `sudo` ile çalıştırınca `$HOME` root'un ev dizinine döndüğü için hedef dizini açıkça verin (yukarıdaki örnek).
- `--sablon` dosyaları 644 yaptığı için çalıştırma ve SUID bitlerini de kaldırır.
- GUI kipi grafik ortam ister; yoksa `--tui` kullanın.

## Dosya yapısı
```
BLM0365_Linux_Projesi/
├── arac.sh          # ana betik
├── ayarlar.conf     # ayarlar
├── test/hazirla.sh  # test dizinini hazırlar
├── docs/            # ekran görüntüleri
└── README.md
```

## Ekran görüntüleri
### CLI
**Yardım**

![Yardım Kipi](docs/yardim.jpeg)

**Tarama**

![Tarama Kipi](docs/tara.jpeg)

**Rapor**

![Rapor Kipi](docs/rapor.jpeg)

**Şablon uygulama**

![Şablon Kipi](docs/sablon.jpeg)

**Cron**

![Cron Kipi](docs/cron.jpeg)

**Geçersiz parametre örneği**

![Geçersiz Kip Örneği](docs/gecersiz_kip.jpeg)

### TUI

**TUI ana menüsü**

![TUI ana menüsü](docs/tui.jpeg)

### GUI

**GUI ana menüsü**

![GUI ana menüsü](docs/gui.jpeg)

## Tanıtım videosu
[Youtube bağlantısı](https://youtu.be/er9o9lvmkno)

Geliştirme sürecinde yapay zeka araçlarından faydalanılmıştır.
