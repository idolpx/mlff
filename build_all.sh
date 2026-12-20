#!/usr/bin/env bash
# Build MLFF for each target and each partition table, and copy the binaries
# to bin/ using the names bootloader.<target>.<size>.bin, update.<target>.<size>.bin,
# partitions.<size>.bin and nvs.bin.
set -euo pipefail

cd "$(dirname "$0")"

OUT_DIR="bin"
TARGETS="esp32 esp32s3"

if ! command -v idf.py >/dev/null 2>&1; then
    echo "Error: idf.py not found. Export the ESP-IDF environment first." >&2
    exit 1
fi

shopt -s nullglob
PARTITION_TABLES=(partitions.*.csv)
shopt -u nullglob
if [ ${#PARTITION_TABLES[@]} -eq 0 ]; then
    echo "Error: no partitions.*.csv files found." >&2
    exit 1
fi

echo "Cleaning $OUT_DIR/ ..."
rm -rf "$OUT_DIR"
mkdir -p "$OUT_DIR"

for target in $TARGETS; do
    echo "=== Preparing target $target ==="
    rm -rf build
    rm -f sdkconfig
    idf.py set-target "$target"

    for table in "${PARTITION_TABLES[@]}"; do
        size=${table#partitions.}
        size=${size%.csv}
        size_upper=$(echo "$size" | tr '[:lower:]' '[:upper:]')B

        echo "=== Building $target with $table ==="

        sed -i.bak -E \
            -e 's/^CONFIG_ESPTOOLPY_FLASHSIZE_([A-Z0-9]+)=y$/# CONFIG_ESPTOOLPY_FLASHSIZE_\1 is not set/' \
            -e "s/^# CONFIG_ESPTOOLPY_FLASHSIZE_${size_upper} is not set$/CONFIG_ESPTOOLPY_FLASHSIZE_${size_upper}=y/" \
            -e "s|^CONFIG_PARTITION_TABLE_CUSTOM_FILENAME=.*|CONFIG_PARTITION_TABLE_CUSTOM_FILENAME=\"$table\"|" \
            sdkconfig
        rm -f sdkconfig.bak

        idf.py build

        cp build/bootloader/bootloader.bin "$OUT_DIR/bootloader.$target.$size.bin"
        cp build/partition_table/partition-table.bin "$OUT_DIR/partitions.$size.bin"
        cp build/nvs.bin "$OUT_DIR/nvs.bin"
        cp build/Meatloaf_File_Flasher.bin "$OUT_DIR/update.$target.$size.bin"
    done
done

echo "Done. Binaries are in $OUT_DIR/."
