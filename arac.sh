#!/bin/bash
set -u
PROJE_DIZINI="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
AYAR_DOSYASI="$PROJE_DIZINI/ayarlar.conf"
GEREKLI_ARACLAR=(find stat chmod chown grep awk sort realpath id)

if [ -f "$AYAR_DOSYASI" ]; then
    # shellcheck source=ayarlar.conf
    source "$AYAR_DOSYASI"
else
    echo "Hata: ayar dosyası bulunamadı: $AYAR_DOSYASI" >&2
    exit 1
fi

# Tarihli log kaydı yazar: log_yaz SEVIYE "mesaj"
log_yaz() {
    local seviye="$1"
    shift
    echo "$(date '+%Y-%m-%d %H:%M:%S') [$seviye] $*" >> "$LOG_DOSYASI"
}

hata_cik() {
    echo "Hata: $1" >&2
    log_yaz HATA "$1"
    exit 1
}


bagimlilik_kontrol() {
    local arac
    for arac in "${GEREKLI_ARACLAR[@]}"; do
        command -v "$arac" > /dev/null 2>&1 || hata_cik "Eksik bağımlılık: $arac"
    done
}

hedef_kontrol() {
    [ -d "$1" ] || hata_cik "Hedef dizin bulunamadı: $1"
}

herkese_yazilabilir_bul() {
    local dizin="$1"
    find "$dizin" -type f -perm -0002 2>> "$LOG_DOSYASI"
}

sahipsiz_bul() {
    local dizin="$1"
    find "$dizin" \( -nouser -o -nogroup \) 2>> "$LOG_DOSYASI"
}

calistirilabilir_betik_bul() {
    local dizin="$1"
    find "$dizin" -type f \( -name "*.sh" -o -name "*.py" \) -perm /111 2>> "$LOG_DOSYASI"
}

# SUID veya SGID biti açık dosyaları listeler
suid_sgid_bul() {
    local dizin="$1"
    find "$dizin" -type f \( -perm -4000 -o -perm -2000 \) 2>> "$LOG_DOSYASI"
}

# Üç taramayı başlıklarıyla birlikte çalıştırır
tara_hepsi() {
    local dizin="$1"
    echo "--- Herkese yazılabilir dosyalar ---"
    herkese_yazilabilir_bul "$dizin"
    echo
    echo "--- Sahibi olmayan dosyalar ---"
    sahipsiz_bul "$dizin"
    echo
    echo "--- Çalıştırma izni olan betikler ---"
    calistirilabilir_betik_bul "$dizin"
    echo
    echo "--- SUID/SGID biti açık dosyalar ---"
    suid_sgid_bul "$dizin"
}

# Dizindeki dosyaları izin koduna göre sayar
izin_dagilimi() {
    local dizin="$1"
    find "$dizin" -type f -printf '%m %p\n' 2>> "$LOG_DOSYASI" \
        | grep -E '^[0-7]{3,4} ' \
        | sort \
        | awk '{adet[$1]++} END {for (izin in adet) print izin, adet[izin]}' \
        | sort -n
}

# Raporu RAPOR_DOSYASI'na yazar
rapor_uret() {
    local dizin="$1"
    {
        echo "=== Dosya İzin Denetçisi Raporu ==="
        echo "Tarih : $(date '+%Y-%m-%d %H:%M:%S')"
        echo "Dizin : $dizin"
        echo
        tara_hepsi "$dizin"
        echo
        echo "--- İzin dağılımı (izin kodu, dosya sayısı) ---"
        izin_dagilimi "$dizin"
    } > "$RAPOR_DOSYASI" 2>> "$LOG_DOSYASI"
    log_yaz BILGI "Rapor yazıldı: $RAPOR_DOSYASI"
    echo "Rapor yazıldı: $RAPOR_DOSYASI"
}

# Root olup olmadığını denetler
root_mu() {
    [ "$(id -u)" -eq 0 ]
}

# Evet/hayır onayı alır, ONAY_ATLA=1 ise sormadan evet sayar
onay_al() {
    local cevap
    [ "$ONAY_ATLA" = "1" ] && return 0
    read -r -p "$1 [e/H]: " cevap
    [[ "$cevap" =~ ^[eE]$ ]]
}

# Tek dosyanın iznini değiştirir: izin_degistir 640 dosya
izin_degistir() {
    local izin="${1:-}" dosya="${2:-}"
    [[ "$izin" =~ ^[0-7]{3,4}$ ]] || hata_cik "Geçersiz izin kodu: '$izin'"
    [ -e "$dosya" ] || hata_cik "Dosya bulunamadı: '$dosya'"
    onay_al "$dosya izni $izin yapılsın mı?" || { log_yaz BILGI "İptal edildi: $dosya"; return 0; }
    if chmod "$izin" "$dosya" 2>> "$LOG_DOSYASI"; then
        log_yaz BILGI "chmod $izin $dosya"
        echo "Tamam: $dosya -> $izin"
    else
        hata_cik "chmod başarısız: $dosya"
    fi
}

# Tek dosyanın sahibini değiştirir: sahip_degistir kullanici dosya
sahip_degistir() {
    local sahip="${1:-}" dosya="${2:-}"
    root_mu || hata_cik "chown için root yetkisi gerekir, sudo ile çalıştırın"
    id "$sahip" > /dev/null 2>&1 || hata_cik "Kullanıcı bulunamadı: '$sahip'"
    [ -e "$dosya" ] || hata_cik "Dosya bulunamadı: '$dosya'"
    onay_al "$dosya sahibi $sahip yapılsın mı?" || { log_yaz BILGI "İptal edildi: $dosya"; return 0; }
    if chown "$sahip" "$dosya" 2>> "$LOG_DOSYASI"; then
        log_yaz BILGI "chown $sahip $dosya"
        echo "Tamam: $dosya sahibi -> $sahip"
    else
        hata_cik "chown başarısız: $dosya"
    fi
}

# Dizine izin şablonu uygular (dizinler DIZIN_IZNI, dosyalar DOSYA_IZNI)
sablon_uygula() {
    local dizin
    dizin="$(realpath -- "${1:-}" 2>/dev/null)" || hata_cik "Geçersiz dizin: '${1:-}'"
    [ -d "$dizin" ] || hata_cik "Dizin bulunamadı: $dizin"
    case "$dizin" in
        /|/bin|/boot|/dev|/etc|/lib*|/proc|/sbin|/sys|/usr|/var|"$HOME")
            hata_cik "Güvenlik: bu dizine şablon uygulanamaz: $dizin" ;;
    esac
    onay_al "$dizin altında dizinler $DIZIN_IZNI, dosyalar $DOSYA_IZNI yapılsın mı?" \
        || { log_yaz BILGI "Şablon iptal edildi: $dizin"; return 0; }
    find "$dizin" -type d -exec chmod "$DIZIN_IZNI" {} + 2>> "$LOG_DOSYASI"
    find "$dizin" -type f -exec chmod "$DOSYA_IZNI" {} + 2>> "$LOG_DOSYASI"
    log_yaz BILGI "Şablon uygulandı: $dizin ($DIZIN_IZNI/$DOSYA_IZNI)"
    echo "Şablon uygulandı: $dizin"
}

CRON_ISARETI="# izin-denetcisi"

# Rapor üretimini crontab'a ekler: cron_ekle "0 2 * * *"
cron_ekle() {
    local zaman="${1:-0 2 * * *}"
    command -v crontab > /dev/null 2>&1 || hata_cik "crontab bulunamadı"
    [[ "$zaman" =~ ^([0-9*/,-]+[[:space:]]+){4}[0-9*/,-]+$ ]] \
        || hata_cik "Geçersiz cron zamanı: '$zaman' (örnek: \"0 2 * * *\")"
    {
        crontab -l 2>/dev/null | grep -vF "$CRON_ISARETI"
        echo "$zaman $PROJE_DIZINI/arac.sh --rapor $CRON_ISARETI"
    } | crontab - || hata_cik "crontab güncellenemedi"
    log_yaz BILGI "Cron eklendi: $zaman"
    echo "Cron eklendi: $zaman"
}

# Araca ait cron satırını kaldırır
cron_kaldir() {
    command -v crontab > /dev/null 2>&1 || hata_cik "crontab bulunamadı"
    crontab -l 2>/dev/null | grep -vF "$CRON_ISARETI" | crontab - \
        || hata_cik "crontab güncellenemedi"
    log_yaz BILGI "Cron kaldırıldı"
    echo "Cron kaldırıldı"
}

# Araca ait cron satırını gösterir
cron_durumu() {
    local satir
    satir="$(crontab -l 2>/dev/null | grep -F "$CRON_ISARETI")"
    if [ -n "$satir" ]; then
        echo "Zamanlanmış görev var:"
        echo "$satir"
    else
        echo "Zamanlanmış görev yok"
    fi
}

# Son üretilen raporu (elle ya da cron ile) gösterir
rapor_goster() {
    [ -f "$RAPOR_DOSYASI" ] || hata_cik "Henüz rapor yok: $RAPOR_DOSYASI (önce --rapor çalıştırın)"
    cat "$RAPOR_DOSYASI"
}

# whiptail ile metin kutusu gösterilir
tui_goster() {
    whiptail --title "$1" --scrolltext --msgbox " $2" 22 78
}

# whiptail ile girdi alınır, iptalde 1 döndürülür: tui_girdi "soru" "varsayılan"
tui_girdi() {
    whiptail --title "Dosya İzin Denetçisi" --inputbox "$1" 10 70 "${2:-}" 3>&1 1>&2 2>&3
}

tui_menu() {
    command -v whiptail > /dev/null 2>&1 \
        || hata_cik "whiptail bulunamadı (sudo apt install whiptail)"
    local secim cikti dosya kod kullanici dizin zaman

    while true; do
        secim=$(whiptail --title "Dosya İzin Denetçisi" --menu "Bir işlem seçin" 20 70 8 \
            1 "Tara" \
            2 "Rapor üret" \
            3 "Dosya izni değiştir" \
            4 "Dosya sahibi değiştir" \
            5 "İzin şablonu uygula" \
            6 "Cron ekle" \
            7 "Cron kaldır" \
            8 "Cron durumu" \
            9 "Son raporu göster" \
            0 "Çıkış" 3>&1 1>&2 2>&3) || break

        case "$secim" in
            1) cikti=$(tara_hepsi "$HEDEF_DIZIN" 2>&1)
               tui_goster "Tarama sonucu" "$cikti" ;;
            2) cikti=$(rapor_uret "$HEDEF_DIZIN" 2>&1)
               tui_goster "Rapor" "$cikti" ;;
            3) dosya=$(tui_girdi "Dosya yolu:" "$HEDEF_DIZIN/") || continue
               kod=$(tui_girdi "Yeni izin kodu (örnek 644):") || continue
               whiptail --yesno "$dosya izni $kod yapılsın mı?" 10 70 || continue
               cikti=$(ONAY_ATLA=1 izin_degistir "$kod" "$dosya" 2>&1)
               tui_goster "Sonuç" "$cikti" ;;
            4) dosya=$(tui_girdi "Dosya yolu:" "$HEDEF_DIZIN/") || continue
               kullanici=$(tui_girdi "Yeni sahip (kullanıcı adı):") || continue
               whiptail --yesno "$dosya sahibi $kullanici yapılsın mı?" 10 70 || continue
               cikti=$(ONAY_ATLA=1 sahip_degistir "$kullanici" "$dosya" 2>&1)
               tui_goster "Sonuç" "$cikti" ;;
            5) dizin=$(tui_girdi "Dizin yolu:" "$HEDEF_DIZIN") || continue
               whiptail --yesno "$dizin altında dizinler $DIZIN_IZNI, dosyalar $DOSYA_IZNI yapılsın mı?" 10 70 || continue
               cikti=$(ONAY_ATLA=1 sablon_uygula "$dizin" 2>&1)
               tui_goster "Sonuç" "$cikti" ;;
            6) zaman=$(tui_girdi "Cron zamanı:" "0 2 * * *") || continue
               cikti=$(cron_ekle "$zaman" 2>&1)
               tui_goster "Sonuç" "$cikti" ;;
            7) cikti=$(cron_kaldir 2>&1)
               tui_goster "Sonuç" "$cikti" ;;
            8) cikti=$(cron_durumu 2>&1)
               tui_goster "Cron durumu" "$cikti" ;;
            9) cikti=$(rapor_goster 2>&1)
               tui_goster "Son rapor" "$cikti" ;;
            0) break ;;
        esac
    done
}

# yad ile metin penceresi gösterir
gui_goster() {
    printf '%s\n' "$2" | yad --text-info --title="$1" --no-markup \
        --width=760 --height=480 --wrap --button="Tamam:0"
}

# yad ile girdi alır, iptalde 1 döner: gui_girdi "soru" "varsayılan"
gui_girdi() {
    yad --entry --title="Dosya İzin Denetçisi" --no-markup --text="$1" \
        --entry-text="${2:-}" --width=520
}

# Evet/Hayır sorar
gui_onay() {
    yad --question --title="Onay" --no-markup --text="$1" \
        --button="Evet:0" --button="Hayır:1"
}

gui_menu() {
    command -v yad > /dev/null 2>&1 \
        || hata_cik "yad bulunamadı (sudo apt install yad)"
    [ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ] \
        || hata_cik "Grafik ortam bulunamadı, terminalden --tui kullanın"
    local secim cikti dosya kod kullanici dizin zaman

    while true; do
        secim=$(yad --list --title="Dosya İzin Denetçisi" --no-markup \
            --text="Bir işlem seçin" --width=460 --height=380 \
            --column="No" --column="İşlem" --print-column=1 --separator="" \
            --button="Seç:0" --button="Çıkış:1" \
            1 "Tara" 2 "Rapor üret" 3 "Dosya izni değiştir" \
            4 "Dosya sahibi değiştir" 5 "İzin şablonu uygula" \
            6 "Cron ekle" 7 "Cron kaldır" 8 "Cron durumu"
            9 "Son raporu göster") || break
        secim="${secim%%|*}"

        case "$secim" in
            1) cikti=$(tara_hepsi "$HEDEF_DIZIN" 2>&1)
               gui_goster "Tarama sonucu" "$cikti" ;;
            2) cikti=$(rapor_uret "$HEDEF_DIZIN" 2>&1)
               gui_goster "Rapor" "$cikti" ;;
            3) dosya=$(gui_girdi "Dosya yolu:" "$HEDEF_DIZIN/") || continue
               kod=$(gui_girdi "Yeni izin kodu (örnek 644):") || continue
               gui_onay "$dosya izni $kod yapılsın mı?" || continue
               cikti=$(ONAY_ATLA=1 izin_degistir "$kod" "$dosya" 2>&1)
               gui_goster "Sonuç" "$cikti" ;;
            4) dosya=$(gui_girdi "Dosya yolu:" "$HEDEF_DIZIN/") || continue
               kullanici=$(gui_girdi "Yeni sahip (kullanıcı adı):") || continue
               gui_onay "$dosya sahibi $kullanici yapılsın mı?" || continue
               cikti=$(ONAY_ATLA=1 sahip_degistir "$kullanici" "$dosya" 2>&1)
               gui_goster "Sonuç" "$cikti" ;;
            5) dizin=$(gui_girdi "Dizin yolu:" "$HEDEF_DIZIN") || continue
               gui_onay "$dizin altında dizinler $DIZIN_IZNI, dosyalar $DOSYA_IZNI yapılsın mı?" || continue
               cikti=$(ONAY_ATLA=1 sablon_uygula "$dizin" 2>&1)
               gui_goster "Sonuç" "$cikti" ;;
            6) zaman=$(gui_girdi "Cron zamanı:" "0 2 * * *") || continue
               cikti=$(cron_ekle "$zaman" 2>&1)
               gui_goster "Sonuç" "$cikti" ;;
            7) cikti=$(cron_kaldir 2>&1)
               gui_goster "Sonuç" "$cikti" ;;
            8) cikti=$(cron_durumu 2>&1)
               gui_goster "Cron durumu" "$cikti" ;;
            9) cikti=$(rapor_goster 2>&1)
               gui_goster "Son rapor" "$cikti" ;;
        esac
    done
}

yardim_goster() {
    echo "Kullanım: ./arac.sh [parametre]"
    echo "  --tara     Taramaları çalıştırıp ekrana yazar."
    echo "  --rapor    Raporu dosyaya yazar."
    echo "  --yardim   Bu yardım metnini gösterir."
    echo "  --izin KOD DOSYA       Dosyanın iznini değiştirir."
    echo "  --sahip KULLANICI DOSYA  Dosyanın sahibini değiştirir (root)."
    echo "  --tui      Terminal menüsünü (whiptail) açar."
    echo "  --gui      Grafik menüyü (yad) açar."
    echo "  --cron-ekle [ZAMAN]   Raporu crontab'a ekler."
    echo "  --cron-kaldir         Crontab satırını kaldırır."
    echo "  --cron-durum          Zamanlanmış görevi gösterir."
    echo "  --son-rapor           Son üretilen raporu gösterir."
    echo "  --sablon [DIZIN]       İzin şablonunu uygular."
}

main() {
    local komut="${1:-}"
    bagimlilik_kontrol
    hedef_kontrol "$HEDEF_DIZIN"
    log_yaz BILGI "Araç başlatıldı, parametre: ${komut:-yok}"

    case "$komut" in
        --tara)   tara_hepsi "$HEDEF_DIZIN" ;;
        --rapor)  rapor_uret "$HEDEF_DIZIN" ;;
        --izin)   izin_degistir "${2:-}" "${3:-}" ;;
        --sahip)  sahip_degistir "${2:-}" "${3:-}" ;;
        --sablon) sablon_uygula "${2:-$HEDEF_DIZIN}" ;;
        --cron-ekle)   cron_ekle "${2:-}" ;;
        --cron-kaldir) cron_kaldir ;;
        --cron-durum) cron_durumu ;;
        --son-rapor)  rapor_goster ;;
        --tui)    tui_menu ;;
        --gui)    gui_menu ;;
        --yardim|-h|"") yardim_goster ;;
        *) hata_cik "Bilinmeyen parametre: $komut (yardım için --yardim)" ;;
    esac
}

main "$@"
