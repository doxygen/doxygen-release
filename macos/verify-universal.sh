#!/bin/bash
# Fails if a Mach-O file or static library at or below one of the given paths
# lacks an x86_64 or arm64 slice.
set -euo pipefail

count=0
failed=0
while IFS= read -r -d '' file; do
  case "$(file -b "$file")" in
    *Mach-O*|*"ar archive"*) ;;
    *) continue ;;
  esac
  count=$((count+1))
  if ! lipo "$file" -verify_arch x86_64 arm64; then
    echo "::error::$file is not universal, it only contains: $(lipo -archs "$file")"
    failed=1
  fi
done < <(find "$@" -type f \( -name '*.a' -o -name '*.o' -o -name '*.dylib' -o -perm -u+x \) -print0)

if [ "$count" -eq 0 ]; then
  echo "::error::no binaries found in: $*"
  exit 1
fi
echo "Checked $count binaries in: $*"
exit $failed
