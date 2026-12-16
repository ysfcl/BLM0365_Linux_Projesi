#!/bin/bash
set -u
PROJE_DIZINI="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
AYAR_DOSYASI="$PROJE_DIZINI/ayarlar.conf"
GEREKLI_ARACLAR=(find stat chmod chown)

if [ -f "$AYAR_DOSYASI" ]; then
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

yardim_goster() {
    echo "Kullanım: ./arac.sh [parametre]"
    echo "  --tara     Taramaları çalıştırıp ekrana yazar"
    echo "  --rapor    Raporu dosyaya yazar"
    echo "  --yardim   Bu yardım metnini gösterir"
}

main() {
    local komut="${1:-}"
    bagimlilik_kontrol
    hedef_kontrol "$HEDEF_DIZIN"
    log_yaz BILGI "Araç başlatıldı, parametre: ${komut:-yok}"

    case "$komut" in
        --tara)   tara_hepsi "$HEDEF_DIZIN" ;;
        --rapor)  rapor_uret "$HEDEF_DIZIN" ;;
        --yardim|-h|"") yardim_goster ;;
        *) hata_cik "Bilinmeyen parametre: $komut (yardım için --yardim)" ;;
    esac
}

main "$@"
