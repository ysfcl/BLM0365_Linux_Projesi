# Dosya İzin Denetçisi
Pardus için dosya izinlerini denetleyen Bash aracı.

## Özellikler
- Tarama
- Rapor
- İzin / Sahip Değiştirme
- Şablon
- Cron 

## Kurulum
```bash
Kurulum adımlarını sağlayan terminal komutları aşağıdaki gibidir:
git clone https://github.com/ysfcl/BLM0365_Linux_Projesi.git
cd BLM0365_Linux_Projesi
chmod +x arac.sh test/hazirla.sh
sudo apt install yad whiptail 
```

## Kullanım
- ./arac.sh --tara
- ./arac.sh --rapor
- ./arac.sh --izin 600 dosya
- ./arac.sh --sahip kullanici dosya   (root olması gerekir)
- ./arac.sh --sablon [dizin]
- ./arac.sh --cron-ekle "0 2 * * *"
- ./arac.sh --cron-kaldir

## Bağımlılıklar
- find
- stat
- chmod
- chown
- crontab

Sistemin Test Edildiği Sürüm: GNU/Linux Pardus 25 

## Zorunlu özellikler tablosu
| No | Özellik | Dosya / fonksiyon |
|----|---------|-------------------|
| 1 | Üç çalışma kipi | arac.sh: cron_ekle, cron_kaldir |
| 2 | Cron ile zamanlama | arac.sh: cron_ekle, cron_kaldir |
| 3 | Günlük (log) tutma | arac.sh: log_yaz, hata_cik |
| 4 | Fonksiyonlar | arac.sh |
| 5 | Koşul ve döngüler | arac.sh: bagimlilik_kontrol (for), hedef_kontrol (if), main (case) |
| 6 | Dizi | arac.sh: GEREKLI_ARACLAR |
| 7 | Pipe zinciri | arac.sh: izin_dagilimi (find, grep, sort, awk, sort) |
| 8 | Düzenli ifade | arac.sh: izin_dagilimi (grep -E), cron_ekle (=~), izin_degistir (=~) |
| 9 | Ayarlar | ayarlar.conf |
| 10 | Hata kontrolü | arac.sh: hata_cik, bagimlilik_kontrol, hedef_kontrol, izin_degistir, sahip_degistir, sablon_uygula (girdi doğrulama, root kontrolü) |

## Ekran görüntüleri
## Tanıtım videosu
