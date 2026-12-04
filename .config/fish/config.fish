if status is-interactive
    # Commands to run in interactive sessions can go here
end

set -gx EDITOR nvim
set -gx VISUAL nvim

fish_add_path $HOME/.local/bin

if status is-interactive
    if test $TMUX # could be "set -q TMUX"
        alias fzf="fzf --tmux"
    end
end

alias ls="/usr/bin/ls -l --group-directories-first --color=auto -h "
alias grep='grep --color=auto'
alias lsblk='lsblk -o name,mountpoint,label,size,uuid'
alias ncdu='ncdu --color=dark'
alias myip0='curl https://icanhazip.com'
alias myip1='curl https://ipapi.co/json'

starship init fish | source

fish_add_path ~/.local/scripts

# opencode
fish_add_path /home/ksergey/.opencode/bin

set -gx CPM_SOURCE_CACHE "$HOME/.cache/CPM"
