#!/usr/bin/bash
# Sourced by the publish steps with errexit and pipefail enabled.
source ./versions.env
repo="$REGISTRY/$IMAGE_PREFIX-$VARIANT"
candidate="candidate-$GITHUB_RUN_ID-$GITHUB_RUN_ATTEMPT-${CHANNEL:-pr}"
repos=("$repo")
if [[ $VARIANT == gnome ]]; then
  repos+=("$REGISTRY/$IMAGE_PREFIX")
fi

check_digest() {
  local actual
  actual=$(skopeo inspect --no-tags --format '{{.Digest}}' "docker://$1")
  if [[ $actual != "$2" ]]; then
    echo "$1 resolved to $actual, expected $2" >&2
    return 1
  fi
}

push_candidate() {
  local pushed target auth_env=()
  if [[ -n ${REGISTRY_AUTH_FILE:-} ]]; then
    auth_env=(env "REGISTRY_AUTH_FILE=$REGISTRY_AUTH_FILE")
  fi
  sudo "${auth_env[@]}" podman push --digestfile "$RUNNER_TEMP/digest" "$repo:$candidate" "docker://$repo:$candidate"
  pushed=$(cat "$RUNNER_TEMP/digest")
  [[ $pushed =~ ^sha256:[0-9a-f]{64}$ ]]
  for target in "${repos[@]}"; do
    if [[ $target != "$repo" ]]; then
      skopeo copy --preserve-digests "docker://$repo@$pushed" "docker://$target:$candidate"
    fi
    check_digest "$target:$candidate" "$pushed"
  done
  echo "DIGEST=$pushed" >> "$GITHUB_ENV"
}

sign_candidates() {
  local target
  test -n "$COSIGN_PRIVATE_KEY"
  for target in "${repos[@]}"; do
    cosign sign -y --key env://COSIGN_PRIVATE_KEY "$target@$DIGEST"
    cosign sign -y --new-bundle-format=false --use-signing-config=false \
      --key env://COSIGN_PRIVATE_KEY "$target@$DIGEST"
  done
}

promote() {
  local channel=${1:?} target tag day tags=()
  # matchRepository requires independent signatures for both GNOME names.
  for target in "${repos[@]}"; do
    cosign verify --key cosign.pub "$target@$DIGEST"
    cosign verify --new-bundle-format=false --key cosign.pub "$target@$DIGEST"
  done
  day=$(date -u +%Y%m%d)
  if [[ $channel == stable ]]; then
    tags=("$day" "$DEFAULT_TAG.$day" "$DEFAULT_TAG" "stable.$day" "stable")
  else
    tags=("$channel.$day" "$channel")
  fi
  for tag in "${tags[@]}"; do
    for target in "${repos[@]}"; do
      skopeo copy --preserve-digests "docker://$target@$DIGEST" "docker://$target:$tag"
      check_digest "$target:$tag" "$DIGEST"
      echo "$target:$tag -> $DIGEST"
    done
  done
}
