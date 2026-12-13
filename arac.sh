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

main() {
    bagimlilik_kontrol
    hedef_kontrol "$HEDEF_DIZIN"
    log_yaz BILGI "Araç başlatıldı, hedef dizin: $HEDEF_DIZIN"
    herkese_yazilabilir_bul "$HEDEF_DIZIN"
    herkese_yazilabilir_bul "$HEDEF_DIZIN"
    sahipsiz_bul "$HEDEF_DIZIN"
    calistirilabilir_betik_bul "$HEDEF_DIZIN"
    echo "Dosya İzin Denetçisi"
}

main "$@"
