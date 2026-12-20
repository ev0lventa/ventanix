{ config, lib, ... }: {
  programs.zsh = {
    enable = true;
    enableCompletion = true;
    history = {
      path = "${config.home.homeDirectory}/.zsh_history";
      size = 50000;
      save = 50000;
      ignoreDups = true;
      ignoreSpace = false;
      share = true;
    };

    initContent = ''
      zstyle ':completion:*' menu select
      zstyle ':completion:*' matcher-list 'm:{a-z}={A-Z}'

      autoload -Uz up-line-or-beginning-search down-line-or-beginning-search
      zle -N up-line-or-beginning-search
      zle -N down-line-or-beginning-search

      bindkey '^[[A' up-line-or-beginning-search
      bindkey '^[OA' up-line-or-beginning-search
      bindkey '^[[B' down-line-or-beginning-search
      bindkey '^[OB' down-line-or-beginning-search

      bindkey '^[[1;5D' backward-word
      bindkey '^[[1;5C' forward-word
      bindkey '^[[H'    beginning-of-line
      bindkey '^[[F'    end-of-line
      bindkey '^[[3~'   delete-char

      _wallpaper_prompt() {
        local accent
        local file=${lib.escapeShellArg "${config.xdg.configHome}/zsh/accent"}
        if [[ ! -r $file ]] || ! read -r accent < "$file" ||
          [[ $accent != \#[[:xdigit:]][[:xdigit:]][[:xdigit:]][[:xdigit:]][[:xdigit:]][[:xdigit:]] ]]; then
          accent='#c9beff'
        fi
        PROMPT="%F{$accent}[%f %~ %F{$accent}]%f -> "
      }

      autoload -Uz add-zsh-hook
      add-zsh-hook precmd _wallpaper_prompt
    '';
  };
}
