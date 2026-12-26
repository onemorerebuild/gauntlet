# A bare image: Nix and devenv, what gauntlet itself checks with, and nothing of a repository yet. What a repository needs
# is not written down here: devenv fetches that itself the first time, and make.sh keeps it.
{ nixpkgs, devenv }:
let
  pkgs = import nixpkgs { };
  inherit (pkgs) lib;

  script =
    file: pkgs.writeShellScriptBin (lib.removeSuffix ".sh" (baseNameOf file)) (builtins.readFile file);

  builders = map toString (lib.range 1 8);

  etc = lib.mapAttrsToList (name: pkgs.writeTextDir "etc/${name}") {
    # The files belong to whoever made the checkout.
    gitconfig = ''
      [safe]
        directory = *
    '';
    group = ''
      root:x:0:
      devenv:x:1000:
      nixbld:x:30000:${lib.concatMapStringsSep "," (n: "nixbld${n}") builders}
    '';
    "nix/nix.conf" = ''
      experimental-features = nix-command flakes ca-derivations
      build-users-group = nixbld
      trusted-users = root devenv
      max-substitution-jobs = 64
      http-connections = 128
      always-allow-substitutes = true
      # Otherwise a build without the rights for a sandbox goes on without one.
      sandbox-fallback = false
      # The caches of the machine, mounted while an image is made. Not an error when it is not there.
      !include /etc/nix/caches.conf
    '';
    passwd = lib.concatLines (
      [
        "root:x:0:0::/root:/bin/bash"
        "devenv:x:1000:1000::/home/devenv:/bin/bash"
      ]
      ++ map (n: "nixbld${n}:x:3000${n}:30000::/var/empty:/bin/false") builders
    );
  };
in
pkgs.dockerTools.streamLayeredImage {
  name = "bare";
  tag = "latest";
  # Docker unpacks them one after another.
  maxLayers = 3;
  includeNixDB = true;
  contents = [
    (builtins.storePath devenv)
    (script ../policy/check-devenv.sh)
    (script ./in-repo.sh)
    (script ./keep.sh)
    pkgs.bashInteractive
    pkgs.cacert
    pkgs.coreutils
    pkgs.dockerTools.usrBinEnv
    pkgs.findutils
    pkgs.gitMinimal
    pkgs.gitleaks
    pkgs.nix
  ]
  ++ etc;
  fakeRootCommands = ''
    mkdir -p env home/devenv root tmp var/tmp
    chmod 1777 tmp var/tmp
    chown 1000:1000 env home/devenv
  '';
  config = {
    Cmd = [
      "in-repo"
      "devenv"
      "--no-tui"
      "test"
    ];
    Env = [
      "HOME=/root"
      "LANG=C.UTF-8"
      "NIX_SSL_CERT_FILE=/etc/ssl/certs/ca-bundle.crt"
      "PATH=/bin"
      "SSL_CERT_FILE=/etc/ssl/certs/ca-bundle.crt"
      "USER=root"
    ];
  };
}
