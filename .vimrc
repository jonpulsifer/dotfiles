" Modern plugin-free Vim Configuration
set nocompatible              " Disable vi compatibility mode
set encoding=utf-8            " Set UTF-8 encoding
filetype plugin indent on     " Enable file type detection, plugins, and indentation

" Theme and Visual Settings
set background=dark           " Use dark background
syntax on                     " Enable syntax highlighting
silent! colorscheme sorbet    " Built-in Vim 9.1+ theme (silent fallback on older Vim)
if has('termguicolors')
  set termguicolors           " Enable true color support
endif

" Editor Behavior
set autoindent                " Copy indent from current line when starting new line
set smartindent               " Do smart autoindenting when starting a new line
set tabstop=2                 " Number of spaces that a <Tab> in the file counts for
set shiftwidth=2              " Number of spaces to use for each step of (auto)indent
set expandtab                 " Use spaces instead of tabs
set smarttab                  " Use 'shiftwidth' when inserting <Tab>
set number                    " Show line numbers
set relativenumber            " Show relative line numbers
set cursorline                " Highlight the screen line of the cursor
set showmatch                 " Show matching brackets/parentheses
set matchtime=2               " Tenths of a second to show the matching paren
set ignorecase                " Ignore case in search patterns
set smartcase                 " Override 'ignorecase' if pattern contains uppercase
set hlsearch                  " Highlight all matches of the last search pattern
set incsearch                 " Show where the pattern matches as it is typed
set scrolloff=8               " Keep 8 lines above/below cursor when scrolling
set sidescrolloff=8           " Keep 8 characters left/right of cursor when scrolling
set mouse=a                   " Enable mouse support in all modes
set clipboard+=unnamedplus    " Use system clipboard for all operations
set backspace=indent,eol,start " Allow backspacing over everything in insert mode
set whichwrap+=<,>,[,]        " Allow specified keys to move to the previous/next line
set list                      " Show invisible characters
set listchars=tab:→\ ,trail:·,extends:>,precedes:<,space:· " Define how to show invisible characters
set fillchars=vert:│,fold:─   " Define how to show vertical splits and folds
set nofoldenable              " Disable folding by default
set foldmethod=indent         " Fold based on indentation
set foldlevel=99              " Don't fold anything by default
set signcolumn=yes            " Always show the sign column
set laststatus=2              " Always show status line
set showcmd                   " Show (partial) command in status line
set wildmenu                  " Show command-line completion in a menu
set wildmode=list:longest,full " Command-line completion mode
set wildignore=*.o,*.obj,*.bak,*.exe,*.py[co],*.swp,*~,*.so,*.zip,*.tar.gz,*.tar.bz2
set ttimeoutlen=100           " Time in milliseconds to wait for a key code
set updatetime=300            " Time in milliseconds to wait before triggering CursorHold
set shortmess+=c              " Don't show completion messages
set noshowmode                " Mode is rendered in the custom statusline
set hidden                    " Hide buffers instead of closing them
set nobackup                  " Don't create backup files
set nowritebackup             " Don't create backup files while editing
set noswapfile                " Don't create swap files
if has('persistent_undo')
  let s:undodir = expand('~/.vim/undodir')
  if !isdirectory(s:undodir)
    call mkdir(s:undodir, 'p', 0700)
  endif
  set undofile
  let &undodir = s:undodir
  set undolevels=1000
  set undoreload=10000
endif

" VSCode-like Keybindings
nnoremap <C-s> :w<CR>
inoremap <C-s> <Esc>:w<CR>a
nnoremap <C-f> /
inoremap <C-f> <Esc>/
nnoremap <Esc><Esc> :nohlsearch<CR>
nnoremap <C-z> u
inoremap <C-z> <Esc>ua
nnoremap <C-y> <C-r>
inoremap <C-y> <Esc><C-r>a
nnoremap <C-a> ggVG
inoremap <C-a> <Esc>ggVGa
nnoremap <C-c> "+y
vnoremap <C-c> "+y
nnoremap <C-v> "+p
inoremap <C-v> <Esc>"+pa
nnoremap <C-x> "+d
vnoremap <C-x> "+d
nnoremap <C-w> :bd<CR>
nnoremap <C-t> :tabnew<CR>
nnoremap <C-Tab> :tabnext<CR>
nnoremap <C-S-Tab> :tabprevious<CR>
nnoremap <C-n> :bn<CR>
nnoremap <C-p> :bp<CR>

" Window Management
nnoremap <C-h> <C-w>h
nnoremap <C-j> <C-w>j
nnoremap <C-k> <C-w>k
nnoremap <C-l> <C-w>l
nnoremap <C-Up> <C-w>+
nnoremap <C-Down> <C-w>-
nnoremap <C-Left> <C-w><
nnoremap <C-Right> <C-w>>

" Auto Commands
augroup vimrc
  autocmd!
  " Return to last edit position when opening files
  autocmd BufReadPost *
    \ if line("'\"") > 0 && line("'\"") <= line("$") |
    \   exe "normal! g`\"" |
    \ endif

  " Strip trailing whitespace
  autocmd BufWritePre * :call <SID>StripTrailingWhitespaces()

  " Cache git branch per buffer instead of forking git on every statusline redraw
  autocmd BufEnter,FocusGained,BufWritePost * call <SID>UpdateGitBranch()
augroup END

" Functions
function! <SID>StripTrailingWhitespaces()
  let l = line(".")
  let c = col(".")
  %s/\s\+$//e
  call cursor(l, c)
endfunction

function! <SID>UpdateGitBranch()
  let l:dir = expand('%:p:h')
  if empty(l:dir) || !isdirectory(l:dir)
    let b:git_status = ''
    return
  endif
  let l:git_dir = system('git -C ' . shellescape(l:dir) . ' rev-parse --show-toplevel 2>/dev/null')
  if v:shell_error
    let b:git_status = ''
    return
  endif
  let l:repo_name = fnamemodify(substitute(l:git_dir, '\n$', '', ''), ':t')
  let l:branch = substitute(
    \ system('git -C ' . shellescape(l:dir) . ' rev-parse --abbrev-ref HEAD 2>/dev/null'),
    \ '\n$', '', '')
  if v:shell_error || empty(l:branch)
    let b:git_status = l:repo_name
  elseif l:branch ==# 'HEAD'
    let b:git_status = l:repo_name . '  detached'
  else
    let b:git_status = l:repo_name . '  ' . l:branch
  endif
endfunction

function! MyFileSizeStatusline()
  if !filereadable(expand('%:p'))
    return ''
  endif
  let l:size = getfsize(expand('%:p'))
  if l:size < 0
    return ''
  elseif l:size < 1024
    return l:size . 'B'
  elseif l:size < 1024*1024
    return printf('%.1fK', l:size/1024.0)
  elseif l:size < 1024*1024*1024
    return printf('%.1fM', l:size/1024.0/1024.0)
  else
    return printf('%.1fG', l:size/1024.0/1024.0/1024.0)
  endif
endfunction

function! MyModeStatusline()
  let l:m = mode()
  return l:m ==# 'n' ? 'NORMAL' :
        \ l:m ==# 'i' ? 'INSERT' :
        \ l:m ==# 'R' ? 'REPLACE' :
        \ l:m ==# 'Rv' ? 'V-REPLACE' :
        \ l:m ==# 'v' ? 'VISUAL' :
        \ l:m ==# 'V' ? 'V-LINE' :
        \ l:m ==# "\x16" ? 'V-BLOCK' :
        \ l:m ==# 'c' ? 'COMMAND' :
        \ l:m ==# 't' ? 'TERMINAL' :
        \ l:m ==# 's' ? 'SELECT' :
        \ l:m ==# 'S' ? 'S-LINE' :
        \ l:m ==# "\x13" ? 'S-BLOCK' :
        \ l:m ==# '!' ? 'SHELL' :
        \ l:m ==# 'r' ? 'PROMPT' :
        \ l:m ==# 'rm' ? 'MORE' :
        \ l:m ==# 'r?' ? 'CONFIRM' :
        \ l:m ==# 'cv' ? 'VIM EX' :
        \ l:m ==# 'ce' ? 'EX' :
        \ l:m ==# 'ni' || l:m ==# 'niV' || l:m ==# 'niR' ? 'N-PENDING' :
        \ l:m ==# 'no' || l:m ==# 'nov' ? 'OP-PENDING' :
        \ 'UNKNOWN'
endfunction

" Enhanced Status Line
set statusline=
set statusline+=%#StatusLineNC#%{MyModeStatusline()}%#StatusLine#\ 
set statusline+=%#StatusLineNC#%{get(b:,'git_status','')}%#StatusLine#\ 
set statusline+=%#StatusLineNC#%{&modified?'[+]':''}%{&readonly?'[RO]':''}%#StatusLine#\ 
set statusline+=%#StatusLineNC#%f%#StatusLine#\ 
set statusline+=%#StatusLineNC#%{&filetype!=''?'['.&filetype.']':''}%#StatusLine#\ 
set statusline+=%#StatusLineNC#%{MyFileSizeStatusline()}%#StatusLine#
set statusline+=%=
set statusline+=%#StatusLineNC#%{&fileformat}%#StatusLine#
set statusline+=\ %#StatusLineNC#%{&fileencoding}%#StatusLine#
set statusline+=\ %#StatusLineNC#%l/%L:%v%#StatusLine#
set statusline+=\ %#StatusLineNC#%P%#StatusLine#

" Status line colors
hi StatusLine   ctermfg=231 ctermbg=238 guifg=#f8f8f2 guibg=#44475a
hi StatusLineNC ctermfg=231 ctermbg=238 guifg=#6272a4 guibg=#44475a

" Terminal Settings
if has('nvim')
  tnoremap <Esc> <C-\><C-n>
  tnoremap <C-h> <C-\><C-n><C-w>h
  tnoremap <C-j> <C-\><C-n><C-w>j
  tnoremap <C-k> <C-\><C-n><C-w>k
  tnoremap <C-l> <C-\><C-n><C-w>l
endif

" Tmux Integration
if $TMUX == ''
  set clipboard+=unnamed
endif

" Language-specific settings
augroup filetype_specific
  autocmd!
  autocmd FileType gitcommit setlocal textwidth=72 spell
  autocmd FileType markdown setlocal spell textwidth=80
  autocmd FileType python setlocal tabstop=4 shiftwidth=4
  autocmd FileType javascript,typescript setlocal tabstop=2 shiftwidth=2
  autocmd FileType yaml setlocal tabstop=2 shiftwidth=2
augroup END
