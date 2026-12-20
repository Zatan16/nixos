{ ... }:

{
  powerManagement.enable = true;
  powerManagement.powertop.enable = true;
  services.thermald.enable = true;

  networking.networkmanager.wifi.powersave = true;
  hardware.bluetooth.powerOnBoot = false;
  services.intel-lpmd.enable = true;

  boot.kernelParams = [
    "pcie_aspm.policy=powersupersave"
  ];

  # zramSwap.enable = true;

  # services.tuned = {
  #   enable = true;
  #   ppdSupport = true;             # enables tuned-ppd (power-profiles-daemon API)

  #   ppdSettings = {
  #     main = {
  #       default = "balanced";
  #       battery_detection = true;  # use the [battery] mapping when on battery
  #     };
  #     profiles = {
  #       power-saver = "my-saver";
  #       balanced    = "balanced";
  #       performance = "throughput-performance";
  #     };
  #     battery = {
  #       balanced = "balanced-battery";   # balanced maps to this on battery
  #     };
  #   };
  # 
  #   profiles.my-saver = {
  #     main.include = "powersave";
  #     cpu = {
  #       energy_performance_preference = "power";
  #       no_turbo = true;               # disable boost
  #     };
  #     sysfs = {
  #       "/sys/module/pcie_aspm/parameters/policy" = "powersupersave";
  #     };
  #     video.radeon_powersave = "dpm-battery";
  #   };
  # };

  services.tlp = {
    enable = true;
    pd.enable = true;

    settings = {
      CPU_SCALING_GOVERNOR_ON_AC = "performance";
      CPU_SCALING_GOVERNOR_ON_BAT = "powersave";

      CPU_ENERGY_PERF_POLICY_ON_BAT = "power";
      CPU_ENERGY_PERF_POLICY_ON_AC = "performance";

      CPU_MIN_PERF_ON_AC = 0;
      CPU_MAX_PERF_ON_AC = 100;
      CPU_MIN_PERF_ON_BAT = 0;
      CPU_MAX_PERF_ON_BAT = 20;

      # Battery charge thresholds are handled by hp-charge-limit-rs
      # (this laptop has no sysfs charge threshold interface for TLP).
      # START_CHARGE_THRESH_BAT1 = 40;
      # STOP_CHARGE_THRESH_BAT1 = 80;
    };
  };

  services.auto-cpufreq = {
    enable = true;
    settings = {
      battery = {
        governor = "powersave";
        turbo = "never";
      };
      charger = {
        governor = "performance";
        turbo = "auto";
      };
    };
  };
}