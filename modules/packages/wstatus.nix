# Wrapper for systemctl status to watch a service's logs
# journalctl -fu works just as well, but this is so I can keep an eye on the service's logs
# along with it's network usage, disk usage, memory usage, etc
{
  perSystem = {pkgs, ...}: let
    wstatus-bin = pkgs.writeShellApplication {
      name = "wstatus";
      runtimeInputs = [pkgs.procps pkgs.systemd];
      text = ''
        WSTATUS_INTERVAL=''${WSTATUS_INTERVAL:-2}
        exec watch -n "''${WSTATUS_INTERVAL}" -c SYSTEMD_COLORS=1 SYSTEMD_URLIFY=0 systemctl status "$@"
      '';
    };
  in {
    packages = {
      wstatus = pkgs.symlinkJoin {
        name = "wstatus";
        paths = [wstatus-bin];
        nativeBuildInputs = [pkgs.installShellFiles];
        postBuild = ''
          cat << 'EOF' > wstatus.bash
          _wstatus() {
            local systemd_comp="${pkgs.systemd}/share/bash-completion/completions/systemctl"

            if ! declare -F _systemctl >/dev/null; then
              if declare -F _completion_loader >/dev/null; then
                _completion_loader systemctl 2>/dev/null || true
              fi
            fi
            if ! declare -F _systemctl >/dev/null && [[ -r "$systemd_comp" ]]; then
              # shellcheck source=/dev/null
              source "$systemd_comp" 2>/dev/null || true
            fi

            if ! declare -F _systemctl >/dev/null; then
              compopt -o default 2>/dev/null || true
              return 0
            fi

            local -a orig_words=("''${COMP_WORDS[@]}")
            local orig_cword=$COMP_CWORD

            COMP_WORDS=(systemctl status "''${orig_words[@]:1}")
            COMP_CWORD=$((orig_cword + 1))
            COMP_LINE="systemctl status ''${orig_words[*]:1}"
            COMP_POINT=''${#COMP_LINE}

            _systemctl systemctl

            COMP_WORDS=("''${orig_words[@]}")
            COMP_CWORD=$orig_cword
          }
          complete -o filenames -F _wstatus wstatus
          EOF
          installShellCompletion --bash --name wstatus wstatus.bash
        '';
      };
    };
  };
}
