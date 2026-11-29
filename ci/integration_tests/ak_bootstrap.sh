#!/usr/bin/env bash

set -eo pipefail

# Default to the Authentik version of the SDK pinned in go.mod.
if [ -z "${AUTHENTIK_TAG:-}" ]; then
  AUTHENTIK_TAG=$("$(dirname "$0")/../../scripts/version.sh" authentik)
fi
: ${AUTHENTIK_URL:="http://localhost:9000"}
: ${AK_BOOTSTRAP_CI:="false"}
: ${AK_BOOTSTRAP_WAIT:="10"}

CI_TEST_DIR=$(pwd)/ci/integration_tests
COMPOSE_FILE="$CI_TEST_DIR/docker-compose.yml"
# Compose names the project after the compose file's directory.
COMPOSE_PROJECT="${COMPOSE_PROJECT_NAME:-$(basename "$CI_TEST_DIR")}"

help() {
  echo "Usage: $0 [command]"
  echo "Commands:"
  echo "  create          Create an Authentik setup with Docker compose"
  echo "  destroy         Remove the Docker compose environment created by this script"
}

# env_value <key>: prints the key's value from an existing .env, or nothing.
env_value() {
  if [ -f "$CI_TEST_DIR/.env" ]; then
    sed -n "s/^$1=//p" "$CI_TEST_DIR/.env" | head -n 1
  fi
}

database_volume_exists() {
  [ -n "$(docker volume ls -q \
    --filter "label=com.docker.compose.project=$COMPOSE_PROJECT" \
    --filter "label=com.docker.compose.volume=database")" ]
}

# Running create again must keep the secrets of the existing environment: the
# database volume keeps the Postgres password it was initialised with, and
# Authentik needs the same secret key to read its data. Only missing secrets are
# generated; the Authentik tag and URL are always refreshed.
generate_env() {
  AUTHENTIK_SECRET_KEY=$(env_value AUTHENTIK_SECRET_KEY)
  AUTHENTIK_BOOTSTRAP_PASSWORD=$(env_value AUTHENTIK_BOOTSTRAP_PASSWORD)
  AUTHENTIK_BOOTSTRAP_TOKEN=$(env_value AUTHENTIK_BOOTSTRAP_TOKEN)
  PG_PASS=$(env_value PG_PASS)

  if [ -z "$PG_PASS" ] && database_volume_exists; then
    echo "The database volume of an earlier environment exists, but its password is gone with $CI_TEST_DIR/.env."
    echo "Remove the old environment first: $0 destroy"
    exit 1
  fi

  : ${AUTHENTIK_SECRET_KEY:=$(openssl rand -base64 60 | tr -d '\n')}
  : ${AUTHENTIK_BOOTSTRAP_PASSWORD:=$(openssl rand -base64 30 | tr -d '\n')}
  : ${AUTHENTIK_BOOTSTRAP_TOKEN:=$(openssl rand -base64 30 | tr -d '\n')}
  : ${PG_PASS:=$(openssl rand -base64 36 | tr -d '\n')}

  rm -f $CI_TEST_DIR/.env
  echo "AUTHENTIK_URL=$AUTHENTIK_URL" >> $CI_TEST_DIR/.env
  echo "AUTHENTIK_TAG=$AUTHENTIK_TAG" >> $CI_TEST_DIR/.env
  echo "AUTHENTIK_SECRET_KEY=$AUTHENTIK_SECRET_KEY" >> $CI_TEST_DIR/.env
  echo "AUTHENTIK_BOOTSTRAP_TOKEN=$AUTHENTIK_BOOTSTRAP_TOKEN" >> $CI_TEST_DIR/.env
  echo "AUTHENTIK_BOOTSTRAP_PASSWORD=$AUTHENTIK_BOOTSTRAP_PASSWORD" >> $CI_TEST_DIR/.env
  echo "PG_PASS=$PG_PASS" >> $CI_TEST_DIR/.env
  echo "CI_TEST_DIR=$CI_TEST_DIR" >> $CI_TEST_DIR/.env
}

compose() {
  docker compose -f $COMPOSE_FILE up -d
}

bootstrap_wait() {
  echo "Sleeping for $AK_BOOTSTRAP_WAIT seconds until Authentik initializes..."
  sleep $AK_BOOTSTRAP_WAIT
}

print_details() {
  if [ $AK_BOOTSTRAP_CI == "false" ]; then
    echo "####################### Details ######################"
    echo "link: $AUTHENTIK_URL"
    echo "username: akadmin"
    echo "password: $AUTHENTIK_BOOTSTRAP_PASSWORD"
    echo "api-token: $AUTHENTIK_BOOTSTRAP_TOKEN"
  else
    echo "####################### Details ######################"
    echo "link: $AUTHENTIK_URL"
  fi 
}

cleanup() {
  docker compose -f $COMPOSE_FILE down -v
  rm -f $CI_TEST_DIR/.env
}

main() {
  case "$1" in
    create)
      generate_env
      compose
      bootstrap_wait
      print_details
      ;;
    destroy)
      cleanup
      ;;
    *)
      help
      exit 1
      ;;
  esac
}

main "$@"
