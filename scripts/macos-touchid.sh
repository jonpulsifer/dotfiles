#!/bin/sh
set -eu

if [ "$(uname -s)" != Darwin ]; then
  echo "macos:touchid requires macOS" >&2
  exit 1
fi

config=/etc/pam.d/sudo_local
template=$config.template
rule='auth[[:space:]]+sufficient[[:space:]]+pam_tid\.so'
enabled="^[[:space:]]*${rule}([[:space:]]|$)"
disabled="^#[[:space:]]*${rule}[[:space:]]*$"

if [ ! -f "$template" ]; then
  echo "Skipping Touch ID for sudo because $template is unavailable." >&2
  exit 0
fi
if ! grep -Eq '^auth[[:space:]]+include[[:space:]]+sudo_local[[:space:]]*$' /etc/pam.d/sudo; then
  echo "Cannot enable Touch ID because /etc/pam.d/sudo does not include sudo_local." >&2
  exit 1
fi
if [ -L "$config" ] || { [ -e "$config" ] && [ ! -f "$config" ]; }; then
  echo "Refusing to modify non-regular file $config" >&2
  exit 1
fi
if [ -f "$config" ] && grep -Eq "$enabled" "$config"; then
  exit 0
fi
if ! grep -Eq "$disabled" "$template"; then
  echo "No matching Touch ID rule in $template." >&2
  exit 1
fi

if [ ! -e "$config" ]; then
  sudo /bin/cp -n "$template" "$config"
fi
if ! cmp -s "$template" "$config"; then
  echo "Custom $config left unchanged. Review the Touch ID rule in $template." >&2
  exit 1
fi
sudo /usr/bin/sed -E -i '' "/$disabled/s/^#//" "$config"
grep -Eq "$enabled" "$config"
