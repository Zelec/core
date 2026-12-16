{self, ...}: {
  flake.nixosModules.default = {
    imports = [self.nixosModules.programs-sdr];
  };
  flake.nixosModules.programs-sdr = {
    config,
    lib,
    pkgs,
    ...
  }: let
    cfgRoot = config.zelec-core;
    cfg = cfgRoot.programs.sdr;
  in {
    options.zelec-core.programs.sdr = {
      enable = lib.mkEnableOption "Enables Software Defined Radio";
    };
    config = lib.mkIf cfg.enable {
      hardware.rtl-sdr.enable = true;
      users.users.${config.zelec-core.base.user.name}.extraGroups = ["plugdev" "dialout"];
      environment.systemPackages = with pkgs; [
        chirp
        glfw
        # error: Cannot build '/nix/store/bizaj3lli9ljvg45myp4ckr8w1j4z0rz-gnuradio-3.10.12.0.drv'.
        #   Reason: 1 dependency failed.
        # error: Cannot build '/nix/store/67gz3dlvgm4i55gf9f6z7573a83a8gaz-python3.14-pyqtgraph-0.14.0.drv'.
        #   Reason: builder failed with exit code 1.
        #   Output paths:
        #     /nix/store/8kmwpr0avklhz4gwdx7860i0jx2a4gg9-python3.14-pyqtgraph-0.14.0-dist
        #     /nix/store/ypxp4yfra37fkdf6y6nc66flyj5gc36g-python3.14-pyqtgraph-0.14.0
        # gnuradio
        gqrx
        libusb1
        rtl-sdr
        sdrpp
        wayland-protocols
      ];
    };
  };
}
