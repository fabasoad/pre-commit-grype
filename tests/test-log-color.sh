#!/usr/bin/env sh

TESTS_DIR=$(dirname "$(realpath "$0")")
ROOT_DIR=$(dirname "${TESTS_DIR}")
SRC_DIR="${ROOT_DIR}/src"

test_log_color_param_precedence() {
  command="${1}"
  target="${2}"
  log_color_cmd="${3}"
  log_color_env_var="${4}"
  color_expected="${5}"

  test_name="${FUNCNAME:-${0##*/}}: $@"

  grype_args="--grype-args=--quiet"
  if [ -n "${target}" ]; then
    grype_args="--grype-args=${target} --quiet"
  fi

  output=$(PRE_COMMIT_GRYPE_LOG_COLOR="${log_color_env_var}" \
    "${SRC_DIR}/main.sh" "${command}" \
    "${grype_args} --hook-args=--log-level=debug --log-color=${log_color_cmd}" \
    2>&1 >/dev/null)

  actual=$(echo "${output}" | grep '\[22m')
  if [ -z "${actual}" ] && [ "${color_expected}" = "true" ]; then
    echo "[FAIL] ${test_name} - logs are expected to be colored"
    printf "\n%s" "${output}"
    exit 1
  elif [ -n "${actual}" ] && [ "${color_expected}" = "false" ]; then
    echo "[FAIL] ${test_name} - logs are not expected to be colored"
    printf "\n%s" "${output}"
    exit 1
  fi

  echo "[PASS] ${test_name}"
}

test_log_color_env_var() {
  command="${1}"
  target="${2}"
  log_color_env_var="${3}"
  color_expected="${log_color_env_var}"

  test_name="${FUNCNAME:-${0##*/}}: $@"

  grype_args="--grype-args=--quiet"
  if [ -n "${target}" ]; then
    grype_args="--grype-args=${target} --quiet"
  fi

  output=$(PRE_COMMIT_GRYPE_LOG_COLOR="${log_color_env_var}" \
    "${SRC_DIR}/main.sh" "${command}" \
    "${grype_args} --hook-args=--log-level=debug" \
    2>&1 >/dev/null)

  actual=$(echo "${output}" | grep '\[22m')
  if [ -z "${actual}" ] && [ "${color_expected}" = "true" ]; then
    echo "[FAIL] ${test_name} - logs are expected to be colored"
    printf "\n%s" "${output}"
    exit 1
  elif [ -n "${actual}" ] && [ "${color_expected}" = "false" ]; then
    echo "[FAIL] ${test_name} - logs are not expected to be colored"
    printf "\n%s" "${output}"
    exit 1
  fi

  echo "[PASS] ${test_name}"
}

main() {
  printf "\nTesting %s...\n" "$(basename "$0")"
  test_log_color_param_precedence "grype-dir" "" "true" "false" "true"
  test_log_color_param_precedence "grype-dir" "" "false" "true" "false"
  test_log_color_env_var "grype-dir" "" "true"
  test_log_color_env_var "grype-dir" "" "false"
  test_log_color_param_precedence "grype-image" "registry:alpine:3.19" "true" "false" "true"
  test_log_color_param_precedence "grype-image" "registry:alpine:3.19" "false" "true" "false"
  test_log_color_env_var "grype-image" "registry:alpine:3.19" "true"
  test_log_color_env_var "grype-image" "registry:alpine:3.19" "false"
  printf "[PASS] Total 8 tests passed\n"
}

main "$@"
