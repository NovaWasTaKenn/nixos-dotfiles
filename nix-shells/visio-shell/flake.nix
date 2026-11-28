{
  description = "Django dev shell with Python 3.10, pyodbc, pycairo, zsh, FreeTDS";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-24.11";
    nixpkgs-25-05.url = "github:NixOS/nixpkgs/nixos-25.05";
  };

  outputs = inputs @ {...}: let
    system = "x86_64-linux";
    # Main packages from stable 24.11 with GLIBC 2.38+ for compatibility
    pkgs = import inputs.nixpkgs {inherit system;};
    # Newer packages from 25.05 for nvim configs
    pkgs-25-05 = import inputs.nixpkgs-25-05 {inherit system;};
    python = pkgs.python310;
    pythonPackages = pkgs.python310Packages;
  in {
    devShells.${system}.default = pkgs.mkShell {
      name = "visio-nix-shell";

      buildInputs = with pkgs; [
        python
        pythonPackages.pip
        pythonPackages.virtualenv

        gcc
        ninja
        meson
        cmake
        pkg-config

        cairo.dev
        glib.dev
        pango.dev
        gobject-introspection.dev
        libffi.dev
        freetype.dev
        fontconfig.dev
        libpng.dev

        freetds
        unixODBC
        openssl

        pkgs-25-05.azure-cli

        # agent workflow tooling: lint + secret scan (see dotfiles epic agentic-workflow)
        pkgs-25-05.ruff
        pkgs-25-05.gitleaks
        zsh
      ];

      shellHook = ''

        # azure-cli (python3.12) propagates its interpreter ahead of ours on PATH,
        # which silently built the venv on 3.12 while prod runs 3.10. Pin ours first.
        export PATH="${python}/bin:$PATH"

        envFile=$HOME/.dotfiles/nix-shells/visio-shell/.env
        if [ -f "$envFile" ]; then
          source "$envFile"
        else
          echo "visio-shell: WARNING $envFile is missing — projectPath/dbName unset, most commands will fail"
        fi

        # PKG_CONFIG_PATH for pycairo and other C libraries
        export PKG_CONFIG_PATH=$(for p in \
          ${pkgs.cairo.dev} \
          ${pkgs.glib.dev} \
          ${pkgs.pango.dev} \
          ${pkgs.gobject-introspection.dev} \
          ${pkgs.libffi.dev} \
          ${pkgs.freetype.dev} \
          ${pkgs.fontconfig.dev} \
          ${pkgs.libpng.dev}; do
            echo -n "$p/lib/pkgconfig:"
          done):$PKG_CONFIG_PATH

        # LD_LIBRARY_PATH for unixODBC, libstdc++, FreeTDS
        export LD_LIBRARY_PATH=${pkgs.unixODBC}/lib:${pkgs.stdenv.cc.cc.lib}/lib:${pkgs.freetds}/lib:$LD_LIBRARY_PATH

        # Create ODBC and FreeTDS environment variables
        export ODBCINI=$projectPath/.shell-env-nixos/odbc.ini
        export ODBCSYSINI=$projectPath/.shell-env-nixos
        export ODBCINSTINI=odbcinst.ini
        export FREETDSCONF=$projectPath/.shell-env-nixos/freetds.conf

        # Create odbc and freetds config files
        mkdir -p $ODBCSYSINI

        cat > $ODBCINI <<EOF
        [FreeTDS]
        Driver = FreeTDS
        Server = $dbName.database.windows.net
        Port = 1433
        Database = $dbName-database
        TDS_Version = 7.4
        Encrypt = yes
        EOF

        cat > "$ODBCSYSINI/$ODBCINSTINI" <<EOF
        [FreeTDS]
        Description=FreeTDS
        Driver=${pkgs.freetds}/lib/libtdsodbc.so
        UsageCount=1
        EOF

        cat > $FREETDSCONF <<EOF
        [global]
        tds version = 7.4
        encryption = require

        [$dbName-database]
        host = $dbName.database.windows.net
        database = $dbName-database
        port = 1433
        tds version = 7.4
        encryption = require

        [$dbName.database.windows.net]
        host = $dbName.database.windows.net
        database = $dbName-database
        port = 1433
        tds version = 7.4
        encryption = require
        EOF

        venvPath=$projectPath/.python-venv-nixos
        wantPy=$(python -c "import sys; print('%d.%d' % sys.version_info[:2])")
        if [ ! -d "$venvPath" ]; then
          echo "visio-shell: creating venv with $(python --version)"
          ${python}/bin/python -m venv "$venvPath"
        else
          havePy=$(sed -n "s/^version = \(.*\)\.[0-9]*$/\1/p" "$venvPath/pyvenv.cfg" 2>/dev/null)
          if [ -n "$havePy" ] && [ "$havePy" != "$wantPy" ]; then
            echo "visio-shell: WARNING venv runs Python $havePy but this shell declares $wantPy (prod runs 3.10)."
            echo "visio-shell:          rm -rf $venvPath  and re-enter the shell to rebuild."
          fi
        fi

        source $venvPath/bin/activate



        alias prs='python manage.py runserver'
        alias pcs='python manage.py collectstatic'
        alias pmm='python manage.py makemigrations'
        alias pmi='python manage.py migrate'


        echo "visio-shell ready: $(python --version 2>&1), venv $venvPath"

      '';
    };
  };
}
