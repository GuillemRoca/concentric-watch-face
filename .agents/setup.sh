#!/usr/bin/env bash
set -euo pipefail

# Strip non-interactive early-return guard from ~/.bashrc so BASH_ENV exports apply.
sed -i '/case \$- in/,/esac/d' "$HOME/.bashrc" 2>/dev/null || true

BIN_DIR="$HOME/.local/bin"
WFF_DIR="$HOME/.local/share/wff-tools"
mkdir -p "$BIN_DIR" "$WFF_DIR" "$HOME/.android"

# Install Android CLI if missing.
if [ ! -x "$BIN_DIR/android" ]; then
  case "$(uname -s)-$(uname -m)" in
    Linux-x86_64)  CLI_PLATFORM="linux_x86_64" ;;
    Linux-aarch64) CLI_PLATFORM="linux_arm64" ;;
    Darwin-arm64)  CLI_PLATFORM="darwin_arm64" ;;
    Darwin-x86_64) CLI_PLATFORM="darwin_x86_64" ;;
    *) echo "Unsupported platform: $(uname -s)-$(uname -m)" >&2; exit 1 ;;
  esac
  curl -fsSL "https://dl.google.com/android/cli/latest/${CLI_PLATFORM}/install.sh" | bash
fi

# Download official Watch Face Format validator, memory footprint evaluator, and bundletool.
download_if_missing() {
  local dest="$1"
  local url="$2"
  if [ ! -s "$dest" ]; then
    local tmp
    tmp="$(mktemp "${dest}.XXXXXX")"
    curl -fsSL "$url" -o "$tmp"
    mv "$tmp" "$dest"
  fi
}

BUNDLETOOL_VERSION="1.18.3"
download_if_missing "$WFF_DIR/wff-validator.jar" \
  "https://github.com/google/watchface/releases/download/latest/wff-validator.jar"
download_if_missing "$WFF_DIR/memory-footprint.jar" \
  "https://github.com/google/watchface/releases/download/latest/memory-footprint.jar"
download_if_missing "$WFF_DIR/bundletool-all.jar" \
  "https://github.com/google/bundletool/releases/download/${BUNDLETOOL_VERSION}/bundletool-all-${BUNDLETOOL_VERSION}.jar"

# Create CLI wrappers in ~/.local/bin.
cat > "$BIN_DIR/wff-validator" << 'EOF'
#!/usr/bin/env bash
exec java -jar "$HOME/.local/share/wff-tools/wff-validator.jar" "$@"
EOF

cat > "$BIN_DIR/wff-memory-footprint" << 'EOF'
#!/usr/bin/env bash
exec java -jar "$HOME/.local/share/wff-tools/memory-footprint.jar" "$@"
EOF

cat > "$BIN_DIR/bundletool" << 'EOF'
#!/usr/bin/env bash
exec java -jar "$HOME/.local/share/wff-tools/bundletool-all.jar" "$@"
EOF

chmod +x "$BIN_DIR/wff-validator" "$BIN_DIR/wff-memory-footprint" "$BIN_DIR/bundletool"

# Ensure an Android debug keystore exists for signing local debug APKs.
if [ ! -f "$HOME/.android/debug.keystore" ]; then
  keytool -genkeypair -noprompt \
    -keystore "$HOME/.android/debug.keystore" \
    -storepass android \
    -alias androiddebugkey \
    -keypass android \
    -keyalg RSA \
    -keysize 2048 \
    -validity 10000 \
    -dname "CN=Android Debug,O=Android,C=US"
fi

# Persist environment variables and PATH in ~/.bashrc idempotently.
ANDROID_SDK="${ANDROID_HOME:-/opt/android-sdk}"
BUILD_TOOLS_DIR="$(ls -d "$ANDROID_SDK"/build-tools/* 2>/dev/null | sort -V | tail -n 1 || true)"

append_bashrc_line() {
  local line="$1"
  grep -qxF "$line" "$HOME/.bashrc" 2>/dev/null || echo "$line" >> "$HOME/.bashrc"
}

append_bashrc_line 'export ANDROID_HOME="${ANDROID_HOME:-/opt/android-sdk}"'
append_bashrc_line 'export ANDROID_SDK_ROOT="${ANDROID_SDK_ROOT:-$ANDROID_HOME}"'
append_bashrc_line 'export WFF_TOOLS_DIR="$HOME/.local/share/wff-tools"'
if [ -n "$BUILD_TOOLS_DIR" ]; then
  append_bashrc_line "export PATH=\"\$HOME/.local/bin:${BUILD_TOOLS_DIR}:\$PATH\""
else
  append_bashrc_line 'export PATH="$HOME/.local/bin:$PATH"'
fi
