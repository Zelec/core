attic_repo_target := "zelec-core"

# By default run ci command
default: ci

# Builds all hosts using omnix
[linux]
ci:
  om ci

# Builds and pushes attic build artifacts for all hosts
[linux]
ci-push: ci
  attic push {{attic_repo_target}} ./result

# Validates nix config
validate:
  nix flake check --option abort-on-warn false

# Runs base config in VM
test flags="":
  rm -f "/home/zelec/Temp/zelec-core-nixos-vmdisk.qcow2"
  nixos-rebuild --flake ./#Test-kde-x86_64-linux build-vm {{flags}}
  ./result/bin/run-nixos-vm

# Runs Drybuild to evaluate
test-dry-build flags="": 
  nixos-rebuild --flake ./#Test-kde-x86_64-linux dry-build {{flags}}

# Update flake inputs to their latest revisions
update:
  nix flake update

# Removes any result symlinks from the root of the project
cleanup:
  rm -f ./result*
