# Entry point for zsh plugin managers, which look for *.plugin.zsh in the target dir:
#   antidote bundle lastfreespot/kit path:zsh/gswt
0=${(%):-%N}   # $0 is the shell's name, not this file's, under no_function_argzero
source ${0:A:h}/gswt.zsh
