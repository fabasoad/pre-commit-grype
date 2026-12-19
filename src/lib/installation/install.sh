#!/usr/bin/env sh

_fetch_latest_version() {
  curl -s "https://api.github.com/repos/${_UPSTREAM_FULL_REPO_NAME}/releases/latest" \
    | grep '"tag_name":' \
    | sed -E 's/.*"([^"]+)".*/\1/' \
    | sed 's/v//'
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
      # The installer always installs the binary as "grype", so remove any
      # stale copy first and rename the installed binary to the
      # version-keyed cache path afterwards
      rm -f "${CONFIG_CACHE_APP_BIN_DIR}/grype"
      curl -sSfL "https://raw.githubusercontent.com/${_UPSTREAM_FULL_REPO_NAME}/main/install.sh" | sh -s -- -b "${CONFIG_CACHE_APP_BIN_DIR}" "v${version}" >&2
      if [ ! -f "${CONFIG_CACHE_APP_BIN_DIR}/grype" ]; then
        fabasoad_log "error" "Failed to download Grype ${version} version."
        exit 1
      fi
      mv "${CONFIG_CACHE_APP_BIN_DIR}/grype" "${grype_path}"
      fabasoad_log "debug" "Downloading completed"
    fi
  fi
  echo "${grype_path}"
}
