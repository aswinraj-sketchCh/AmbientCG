#!/bin/bash
# Sets up the story-short video toolchain in Claude Code cloud sessions:
# Blender (assets), the Nixly story-shorts skills, Python audio/caption tools
# and the Three.js packages in video/. Each step runs only when needed.
set -euo pipefail

if [ "${CLAUDE_CODE_REMOTE:-}" != "true" ]; then
  exit 0
fi

cd "${CLAUDE_PROJECT_DIR:-.}"

# ---------------------------------------------------------------- global tools
BLENDER_VERSION=5.3.0
BLENDER_SERIES=5.3
BLENDER_DIR="/opt/blender-${BLENDER_VERSION}"
if [ ! -x "${BLENDER_DIR}/blender" ]; then
  echo "Installing Blender ${BLENDER_VERSION}..." >&2
  tmp="$(mktemp -d)"
  curl -fsSL "https://download.blender.org/release/Blender${BLENDER_SERIES}/blender-${BLENDER_VERSION}-linux-x64.tar.xz" \
    | tar -xJ -C "$tmp"
  rm -rf "${BLENDER_DIR}"
  mv "$tmp/blender-${BLENDER_VERSION}-linux-x64" "${BLENDER_DIR}"
  rm -rf "$tmp"
fi
ln -sf "${BLENDER_DIR}/blender" /usr/local/bin/blender

if ! command -v ffmpeg >/dev/null 2>&1; then
  apt-get update
  apt-get install -y ffmpeg
fi

# Nixly "In this town" story skills (downloaded from Nixly, not stored in this repo)
SKILLS_DIR="${HOME}/.claude/skills"
mkdir -p "${SKILLS_DIR}"
for skill in blocky-story-shorts town-story-shorts; do
  if [ ! -f "${SKILLS_DIR}/${skill}/SKILL.md" ]; then
    echo "Installing skill ${skill}..." >&2
    tmp="$(mktemp -d)"
    curl -fsSL -o "$tmp/${skill}.zip" "https://nixlyai.com/skills/${skill}.zip"
    unzip -oq "$tmp/${skill}.zip" -d "$tmp/out"
    rm -rf "${SKILLS_DIR:?}/${skill}"
    mv "$tmp/out/${skill}" "${SKILLS_DIR}/${skill}"
    rm -rf "$tmp"
  fi
done

# ---------------------------------------------------------------- Python tools (system Python)
pyhashes="$(python3 -I -c 'import sysconfig; print(sysconfig.get_path("purelib"))')/.session-start-video.sha256"
if ! sha256sum --check --status "$pyhashes" 2>/dev/null; then
  rm -f "$pyhashes"
  python3 -m pip install --quiet -r video/requirements.txt
  sha256sum .claude/hooks/session-start.sh video/requirements.txt > "$pyhashes" || rm -f "$pyhashes"
fi

# ---------------------------------------------------------------- Three.js packages (video/node_modules)
nodehashes=video/node_modules/.session-start.sha256
if ! sha256sum --check --status "$nodehashes" 2>/dev/null; then
  rm -f "$nodehashes"
  (cd video && npm install --no-audit --no-fund --loglevel=error)
  sha256sum .claude/hooks/session-start.sh video/package.json video/package-lock.json > "$nodehashes" || rm -f "$nodehashes"
fi
