{ ... }:

{
  programs.starship = {
    enable = true;
    enableBashIntegration = true;
    enableZshIntegration = true;
    settings = fromTOML (builtins.readFile ../../dotfiles/starship/pastel-powerline.toml) // {};
  };

  programs.bash.enable = false;
}