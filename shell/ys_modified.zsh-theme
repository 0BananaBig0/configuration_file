# Clean, simple, compatible and meaningful.
# Tested on Linux, Unix and Windows under ANSI colors.
# It is recommended to use with a dark background.
# Colors: black, red, green, yellow, *blue, magenta, cyan, and white.
#
# Mar 2013 Yad Smood

# Shared version-control colors and status markers
YS_VCS_PROMPT_PREFIX1=" %{$reset_color%}on%{$fg[white]%} "
YS_VCS_PROMPT_PREFIX2=":%{$fg[cyan]%}"
YS_VCS_PROMPT_SUFFIX="%{$reset_color%}"
YS_VCS_PROMPT_DIRTY=" %{$fg[red]%}x"
YS_VCS_PROMPT_CLEAN=" %{$fg[green]%}o"

# Git
local git_info='$(git_prompt_info)'
ZSH_THEME_GIT_PROMPT_PREFIX="${YS_VCS_PROMPT_PREFIX1}git${YS_VCS_PROMPT_PREFIX2}"
ZSH_THEME_GIT_PROMPT_SUFFIX="$YS_VCS_PROMPT_SUFFIX"
ZSH_THEME_GIT_PROMPT_DIRTY="$YS_VCS_PROMPT_DIRTY"
ZSH_THEME_GIT_PROMPT_CLEAN="$YS_VCS_PROMPT_CLEAN"

# Subversion
local svn_info='$(svn_prompt_info)'
ZSH_THEME_SVN_PROMPT_PREFIX="${YS_VCS_PROMPT_PREFIX1}svn${YS_VCS_PROMPT_PREFIX2}"
ZSH_THEME_SVN_PROMPT_SUFFIX="$YS_VCS_PROMPT_SUFFIX"
ZSH_THEME_SVN_PROMPT_DIRTY="$YS_VCS_PROMPT_DIRTY"
ZSH_THEME_SVN_PROMPT_CLEAN="$YS_VCS_PROMPT_CLEAN"

# Mercurial
local hg_info='$(ys_hg_prompt_info)'

ys_hg_prompt_info() {
  # Only show Mercurial info when the current directory contains .hg.
  if [ -d '.hg' ]; then
    echo -n "${YS_VCS_PROMPT_PREFIX1}hg${YS_VCS_PROMPT_PREFIX2}"
    echo -n $(hg branch 2>/dev/null)

    if [[ "$(hg config oh-my-zsh.hide-dirty 2>/dev/null)" != "1" ]]; then
      if [ -n "$(hg status 2>/dev/null)" ]; then
        echo -n "$YS_VCS_PROMPT_DIRTY"
      else
        echo -n "$YS_VCS_PROMPT_CLEAN"
      fi
    fi

    echo -n "$YS_VCS_PROMPT_SUFFIX"
  fi
}

# Python virtual environment
local venv_info='$(virtenv_prompt)'
YS_THEME_VIRTUALENV_PROMPT_PREFIX=" %{$fg[green]%}"
YS_THEME_VIRTUALENV_PROMPT_SUFFIX=" %{$reset_color%}%"

virtenv_prompt() {
  [[ -n "${VIRTUAL_ENV:-}" ]] || return
  echo "${YS_THEME_VIRTUALENV_PROMPT_PREFIX}${VIRTUAL_ENV:t}${YS_THEME_VIRTUALENV_PROMPT_SUFFIX}"
}

# Zsh displays the leading space and C:<status> only after a command fails.
local exit_code="%(?,, C:%{$fg[red]%}%?%{$reset_color%})"

# First line shows user@host, directory, VCS, virtualenv, time, and exit status.
# Adjacent quoted segments form one string, with a newline before the input line.
PROMPT="%{$terminfo[bold]$fg[blue]%}#%{$reset_color%}"\
"%(#,%{$bg[yellow]%}%{$fg[black]%}%n%{$reset_color%},%{$fg[cyan]%}%n)"\
"%{$reset_color%}@%{$fg[green]%}%m %{$reset_color%}in "\
"%{$terminfo[bold]$fg[yellow]%}%~%{$reset_color%} "\
"${hg_info}${git_info}${svn_info}${venv_info}"\
"%{$terminfo[bold]$fg[blue]%}[%{$terminfo[bold]$fg[cyan]%}%D{%m/%d/%Y}"\
"%{$terminfo[bold]$fg[blue]%}-%{$terminfo[bold]$fg[cyan]%}%D{%a}%f"\
"%{$terminfo[bold]$fg[blue]%}-%{$terminfo[bold]$fg[cyan]%}%D{%H:%M:%S}"\
"%{$terminfo[bold]$fg[blue]%}]%{$reset_color%}$exit_code"$'\n'\
"%{$terminfo[bold]$fg[yellow]%}$ %{$reset_color%}"
