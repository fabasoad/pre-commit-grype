#!/usr/bin/env sh

TESTS_DIR=$(dirname "$(realpath "$0")")
ROOT_DIR=$(dirname "${TESTS_DIR}")
SRC_DIR="${ROOT_DIR}/src"

test_log_level_param_precedence() {
  command="${1}"
  target="${2}"
  log_level_cmd="${3}"
  log_level_env_var="${4}"
  debug_expected="${5}"

  test_name="${FUNCNAME:-${0##*/}}: $@"

  grype_args="--grype-args=--quiet"
  if [ -n "${target}" ]; then
    grype_args="--grype-args=${target} --quiet"
  fi

  output=$(PRE_COMMIT_GRYPE_LOG_LEVEL="${log_level_env_var}" \
    "${SRC_DIR}/main.sh" "${command}" \
    "${grype_args} --hook-args=--log-level=${log_level_cmd}" \
    2>&1 >/dev/null)

  actual=$(echo "${output}" | grep "debug")
  if [ -z "${actual}" ] && [ "${debug_expected}" = "true" ]; then
    echo "[FAIL] ${test_name} - debug logs are expected to be present"
    printf "\n%s" "${output}"
    exit 1
  elif [ -n "${actual}" ] && [ "${debug_expected}" = "false" ]; then
    echo "[FAIL] ${test_name} - debug logs are not expected to be present"
    printf "\n%s" "${output}"
    exit 1
  fi

  echo "[PASS] ${test_name}"
}

test_log_level_env_var() {
  command="${1}"
  target="${2}"
  log_level_env_var="${3}"
  debug_expected="${4}"

  test_name="${FUNCNAME:-${0##*/}}: $@"

  grype_args="--grype-args=--quiet"
  if [ -n "${target}" ]; then
    grype_args="--grype-args=${target} --quiet"
  fi

  output=$(PRE_COMMIT_GRYPE_LOG_LEVEL="${log_level_env_var}" \
    "${SRC_DIR}/main.sh" "${command}" \
    "${grype_args}" \
    2>&1 >/dev/null)

  actual=$(echo "${output}" | grep "debug")
  if [ -z "${actual}" ] && [ "${debug_expected}" = "true" ]; then
    echo "[FAIL] ${test_name} - debug logs are expected to be present"
    printf "\n%s" "${output}"
    exit 1
  elif [ -n "${actual}" ] && [ "${debug_expected}" = "false" ]; then
    echo "[FAIL] ${test_name} - debug logs are not expected to be present"
    printf "\n%s" "${output}"
    exit 1
  fi

  echo "[PASS] ${test_name}"
}

main() {
  printf "\nTesting %s...\n" "$(basename "$0")"
  test_log_level_param_precedence "grype-dir" "" "info" "debug" "false"
  test_log_level_param_precedence "grype-dir" "" "debug" "info" "true"
  test_log_level_env_var "grype-dir" "" "debug" "true"
  test_log_level_env_var "grype-dir" "" "info" "false"
  test_log_level_param_precedence "grype-image" "registry:alpine:3.19" "info" "debug" "false"
  test_log_level_param_precedence "grype-image" "registry:alpine:3.19" "debug" "info" "true"
  test_log_level_env_var "grype-image" "registry:alpine:3.19" "debug" "true"
  test_log_level_env_var "grype-image" "registry:alpine:3.19" "info" "false"
  printf "[PASS] Total 8 tests passed\n"
}

main "$@"
