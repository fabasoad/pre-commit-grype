#!/usr/bin/env sh

_fetch_latest_version() {
  curl -s "https://api.github.com/repos/${_UPSTREAM_FULL_REPO_NAME}/releases/latest" \
    | grep '"tag_name":' \
    | sed -E 's/.*"([^"]+)".*/\1/' \
    | sed 's/v//'
}

_sha256_file() {
  if command -v sha256sum > /dev/null 2>&1; then
    sha256sum "${1}" | cut -d ' ' -f 1
  elif command -v shasum > /dev/null 2>&1; then
    shasum -a 256 "${1}" | cut -d ' ' -f 1
  else
    err_msg="Neither sha256sum nor shasum is available to verify"
    err_msg="${err_msg} the Grype download."
    fabasoad_log "error" "${err_msg}"
    exit 1
  fi
}

# Downloads the Grype release archive for the current OS/architecture
# directly from GitHub releases and verifies it against the
# upstream-published checksums file. Fails closed: any download error,
# missing checksum entry or checksum mismatch aborts the hook instead of
# running an unverified binary.
_download_grype() {
  version="${1}"
  target_path="${2}"

  case "$(uname -s)" in
    Linux*)
      os="linux"
      ;;
    Darwin*)
      os="darwin"
      ;;
    MINGW* | MSYS* | CYGWIN* | Windows*)
      os="windows"
      ;;
    *)
      fabasoad_log "error" "Unsupported operating system: $(uname -s)"
      exit 1
      ;;
  esac

  case "$(uname -m)" in
    x86_64 | amd64)
      arch="amd64"
      ;;
    aarch64 | arm64)
      arch="arm64"
      ;;
    ppc64le)
      arch="ppc64le"
      ;;
    s390x)
      arch="s390x"
      ;;
    *)
      fabasoad_log "error" "Unsupported architecture: $(uname -m)"
      exit 1
      ;;
  esac

  if [ "${os}" = "windows" ]; then
    ext="zip"
    binary="grype.exe"
  else
    ext="tar.gz"
    binary="grype"
  fi

  filename="grype_${version}_${os}_${arch}.${ext}"
  checksums_filename="grype_${version}_checksums.txt"
  base_url="https://github.com/${_UPSTREAM_FULL_REPO_NAME}"
  base_url="${base_url}/releases/download/v${version}"
  archive_path="${CONFIG_CACHE_APP_BIN_DIR}/${filename}"
  checksums_path="${CONFIG_CACHE_APP_BIN_DIR}/${checksums_filename}"

  if ! curl -sSfL "${base_url}/${filename}" -o "${archive_path}"; then
    fabasoad_log "error" "Failed to download ${filename} from ${base_url}."
    rm -f "${archive_path}"
    exit 1
  fi
  if ! curl -sSfL "${base_url}/${checksums_filename}" -o "${checksums_path}"; then
    err_msg="Failed to download ${checksums_filename}"
    err_msg="${err_msg} from ${base_url}."
    fabasoad_log "error" "${err_msg}"
    rm -f "${archive_path}" "${checksums_path}"
    exit 1
  fi

  expected_checksum=$(awk -v filename="${filename}" \
    '$2 == filename { print $1 }' "${checksums_path}")
  if [ -z "${expected_checksum}" ]; then
    err_msg="Checksum for ${filename} not found"
    err_msg="${err_msg} in ${checksums_filename}."
    fabasoad_log "error" "${err_msg}"
    rm -f "${archive_path}" "${checksums_path}"
    exit 1
  fi
  actual_checksum="$(_sha256_file "${archive_path}")"
  if [ "${actual_checksum}" != "${expected_checksum}" ]; then
    err_msg="Checksum mismatch for ${filename}."
    err_msg="${err_msg} Expected: ${expected_checksum}."
    err_msg="${err_msg} Actual: ${actual_checksum}."
    fabasoad_log "error" "${err_msg}"
    rm -f "${archive_path}" "${checksums_path}"
    exit 1
  fi
  fabasoad_log "debug" "Checksum verified for ${filename}: ${actual_checksum}"

  # The archive contains the binary as "grype" (or "grype.exe"), so remove
  # any stale copy first and rename the extracted binary to the
  # version-keyed cache path afterwards
  rm -f "${CONFIG_CACHE_APP_BIN_DIR}/${binary}"
  if [ "${ext}" = "zip" ]; then
    unzip -qq -o "${archive_path}" "${binary}" -d "${CONFIG_CACHE_APP_BIN_DIR}"
  else
    tar -xzf "${archive_path}" -C "${CONFIG_CACHE_APP_BIN_DIR}" "${binary}"
  fi
  rm -f "${archive_path}" "${checksums_path}"
  if [ ! -f "${CONFIG_CACHE_APP_BIN_DIR}/${binary}" ]; then
    fabasoad_log "error" "Failed to extract Grype ${version} version."
    exit 1
  fi
  mv "${CONFIG_CACHE_APP_BIN_DIR}/${binary}" "${target_path}"
  chmod +x "${target_path}"
}

install() {
  fabasoad_log "debug" "Verifying Grype installation"
  if command -v grype &> /dev/null; then
    grype_path="$(which grype)"
    fabasoad_log "debug" "Grype is found at ${grype_path}. Installation skipped"
  else
    if [ -f "${CONFIG_CACHE_APP_BIN_DIR}" ]; then
      err_msg="${CONFIG_CACHE_APP_BIN_DIR} existing file prevents from creating"
      err_msg="${err_msg} a cache directory with the same name. Please either"
      err_msg="${err_msg} remove this file or install grype globally manually."
      fabasoad_log "error" "${err_msg}"
      exit 1
    fi
    version="${PRE_COMMIT_GRYPE_GRYPE_VERSION}"
    if [ "${version}" = "latest" ]; then
      version="$(_fetch_latest_version)"
    fi
    if [ -z "${version}" ]; then
      fabasoad_log "error" "Failed to fetch the latest Grype version."
      exit 1
    fi
    # Cache file name is keyed by version, so that a binary cached for one
    # Grype version is never reused when another version is requested
    grype_path="${CONFIG_CACHE_APP_BIN_DIR}/grype-${version}"
    mkdir -p "${CONFIG_CACHE_APP_BIN_DIR}"
    if [ -f "${grype_path}" ]; then
      fabasoad_log "debug" "Grype is found at ${grype_path}. Installation skipped"
    else
      fabasoad_log "debug" "Grype is not found. Downloading ${version} version:"
      _download_grype "${version}" "${grype_path}"
      fabasoad_log "debug" "Downloading completed"
    fi
  fi
  echo "${grype_path}"
}
