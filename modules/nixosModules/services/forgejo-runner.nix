{self, ...}: {
  flake.nixosModules.default = {
    imports = [self.nixosModules.services-forgejo-runner];
  };
  flake.nixosModules.services-forgejo-runner = {
    config,
    pkgs,
    lib,
    ...
  }: let
    cfgRoot = config.zelec-core;
    cfg = cfgRoot.services.forgejo-runner;
    dockerEnabled = config.zelec-core.virtualisation.docker.enable;
    podmanEnabled = config.zelec-core.virtualisation.podman.enable;
  in {
    options.zelec-core.services.forgejo-runner = {
      enable = lib.mkEnableOption "Enables Forgejo Actions Runner Service";
      name = lib.mkOption {
        type = lib.types.str;
        default = "${config.networking.hostName}";
      };
      url = lib.mkOption {
        type = lib.types.str;
        default = "https://git.tgdev.net";
      };
      cacheHost = lib.mkOption {
        type = lib.types.str;
        default = "";
      };
      runnerImageRoot = lib.mkOption {
        type = lib.types.str;
        default = "docker.tgdev.net/public/mirror/catthehacker/ubuntu";
      };
      instances = {
        base = {
          enable = lib.mkOption {
            default = cfg.enable;
            example = false;
            type = lib.types.bool;
          };
          uuid = lib.mkOption {
            type = lib.types.str;
          };
          tokenPath = lib.mkOption {
            type = lib.types.oneOf [
              lib.types.path
              lib.types.package
              lib.types.str
            ];
          };
          labels = {
            enableGeneric = lib.mkOption {
              default = true;
              example = false;
              type = lib.types.bool;
            };
            enableGenericHost = lib.mkOption {
              default = false;
              example = false;
              type = lib.types.bool;
            };
            enableSpesificHost = lib.mkOption {
              default = true;
              example = false;
              type = lib.types.bool;
            };
            enablePerSystemBuild = lib.mkOption {
              default = false;
              example = true;
              type = lib.types.bool;
            };
          };
        };
        privileged = {
          enable = lib.mkOption {
            default = false;
            example = false;
            type = lib.types.bool;
          };
          uuid = lib.mkOption {
            type = lib.types.str;
          };
          tokenPath = lib.mkOption {
            type = lib.types.oneOf [
              lib.types.path
              lib.types.package
              lib.types.str
            ];
          };
        };
      };
      containerOptions = lib.mkOption {
        type = lib.types.str;
        default = "";
      };
      hostPackages = lib.mkOption {
        type = lib.types.listOf lib.types.package;
        default = with pkgs;
          [
            bash
            coreutils
            curl
            gawk
            git
            gnused
            jq
            nix
            nodejs
            openssh
            ssh-agents
            wget
          ]
          ++ lib.optionals dockerEnabled [docker docker-compose]
          ++ lib.optionals podmanEnabled [podman podman-compose docker-compose];
      };
    };
    config = lib.mkIf cfg.enable (lib.mkMerge [
      {
        # Makes Sops work better
        users.users.forgejo-runner = {
          isSystemUser = true;
          group = "forgejo-runner";
          extraGroups =
            lib.optionals dockerEnabled ["docker"]
            ++ lib.optionals podmanEnabled ["podman"];
        };
        users.groups.forgejo-runner = {};
        systemd = {
          tmpfiles.settings = {
            "10-zelec-core-volumes" = {
              "/runners-workspace".v = {
                mode = "0755";
                user = "forgejo-runner";
                group = "forgejo-runner";
              };
            };
          };
        };
      }
      (lib.mkIf cfg.instances.base.enable {
        systemd = {
          services."forgejo-runner-base" = {
            serviceConfig = {
              User = "forgejo-runner";
              Group = "forgejo-runner";
              DynamicUser = lib.mkForce false; # fix
            };
          };
          tmpfiles.settings = {
            "20-zelec-core-volume-folders" = {
              "/runners-workspace/base".d = {
                mode = "0755";
                user = "forgejo-runner";
                group = "forgejo-runner";
              };
            };
          };
        };
        services.forgejo-runner = {
          package = pkgs.forgejo-runner;
          instances = {
            base = {
              inherit (cfg) hostPackages;
              enable = true;
              runtimes = {
                host = cfg.instances.base.labels.enableGenericHost || cfg.instances.base.labels.enableSpesificHost;
                docker = dockerEnabled;
                podman = podmanEnabled;
              };
              secrets = {
                server.connections.default.token_url = cfg.instances.base.tokenPath;
              };
              settings = {
                server.connections.default = {
                  inherit (cfg) url;
                  uuid = cfg.instances.base.uuid;
                };
                cache = {
                  enabled = true;
                  host = cfg.cacheHost;
                };
                container = {
                  force_pull = true;
                  privileged = false;
                  options = cfg.containerOptions;
                };
                host.workdir_parent = "/runners-workspace/base/";
                runner = {
                  capacity = 1;
                  timeout = "6h";
                  labels =
                    lib.optionals cfg.instances.base.labels.enableGeneric [
                      "ubuntu-latest:docker://${cfg.runnerImageRoot}:act-latest"
                      "ubuntu-22.04:docker://${cfg.runnerImageRoot}:act-22.04"
                      "ubuntu-20.04:docker://${cfg.runnerImageRoot}:act-20.04"
                      "ubuntu-18.04:docker://${cfg.runnerImageRoot}:act-18.04"
                      "nix-container:docker://docker.tgdev.net/public/nix-runner:latest"
                    ]
                    ++ lib.optionals cfg.instances.base.labels.enableSpesificHost
                    [
                      "${cfg.name}-native:host"
                      "${cfg.name}-nix-container:docker://docker.tgdev.net/public/nix-runner:latest"
                      "${cfg.name}-ubuntu-latest:docker://${cfg.runnerImageRoot}:act-latest"
                    ]
                    ++ lib.optionals cfg.instances.base.labels.enableGenericHost
                    [
                      "nix-native:host"
                    ]
                    ++ lib.optionals cfg.instances.base.labels.enablePerSystemBuild
                    [
                      "nix-container-builder-${pkgs.stdenv.hostPlatform.system}:docker://docker.tgdev.net/public/nix-runner:latest"
                    ];
                };
              };
            };
          };
        };
      })
      (lib.mkIf cfg.instances.privileged.enable {
        systemd = {
          services."forgejo-runner-privileged" = {
            serviceConfig = {
              User = "forgejo-runner";
              Group = "forgejo-runner";
              DynamicUser = lib.mkForce false; # fix
            };
          };
          tmpfiles.settings = {
            "20-zelec-core-volume-folders" = {
              "/runners-workspace/privileged".d = {
                mode = "0755";
                user = "forgejo-runner";
                group = "forgejo-runner";
              };
            };
          };
        };
        services.forgejo-runner.instances = {
          privileged = {
            enable = cfg.instances.privileged.enable;
            inherit (cfg) hostPackages;
            runtimes = {
              docker = dockerEnabled;
              podman = podmanEnabled;
            };
            secrets.server.connections.default.token_url = cfg.instances.privileged.tokenPath;
            settings = {
              server.connections.default = {
                inherit (cfg) url;
                uuid = cfg.instances.privileged.uuid;
              };
              cache = {
                enabled = true;
                host = cfg.cacheHost;
              };
              host.workdir_parent = "/runners-workspace/privileged/";
              container = {
                force_pull = true;
                privileged = true;
                options = cfg.containerOptions;
              };
              runner = {
                capacity = 1;
                timeout = "6h";
                labels = [
                  "privileged-ubuntu-latest:docker://${cfg.runnerImageRoot}:act-latest"
                  "privileged-ubuntu-22.04:docker://${cfg.runnerImageRoot}:act-22.04"
                  "privileged-ubuntu-20.04:docker://${cfg.runnerImageRoot}:act-20.04"
                  "privileged-ubuntu-18.04:docker://${cfg.runnerImageRoot}:act-18.04"
                ];
              };
            };
          };
        };
      })
    ]);
  };
}
