#!/bin/bash
# Test için bilerek riskli izinlere sahip örnek dosyalar oluşturur
HEDEF="${1:-$HOME/test-dizin}"

mkdir -p "$HEDEF"

# Herkesin yazabildiği dosya (riskli)
touch "$HEDEF/herkes-yazar.txt"
chmod 666 "$HEDEF/herkes-yazar.txt"

# Çalıştırma izni olan betik
printf '#!/bin/bash\necho merhaba\n' > "$HEDEF/betik.sh"
chmod 755 "$HEDEF/betik.sh"

# Normal, güvenli dosya
touch "$HEDEF/normal.txt"
chmod 644 "$HEDEF/normal.txt"

echo "Test dizini hazır: $HEDEF"
