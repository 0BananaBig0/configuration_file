" Run: vim -Nu NONE -n -i NONE -es -S tests/test_vimrc_configuration.vim
set nocompatible noswapfile
let s:repo = expand('<sfile>:p:h:h')
execute 'source ' . fnameescape(get(g:, 'vimrc_under_test', s:repo . '/vimrc'))
call timer_stopall()
call assert_false(empty(maparg(',w', 'n')), 'save works before delayed plugin setup')
call assert_false(empty(maparg(',<F2>', 'n')), 'compile mapping is available during startup')
" Plugin helpers become available in their owning configuration phase.
let s:vimrc_sid = filter(getscriptinfo(),
      \ {_, script -> script.name ==# fnamemodify(get(g:, 'vimrc_under_test', s:repo . '/vimrc'), ':p')})[0].sid
for s:helper in ['ConfigureMarkdownPlugin', 'ConfigureWhichKey',
      \ '<SNR>' . s:vimrc_sid . '_ShortcutGroups',
      \ '<SNR>' . s:vimrc_sid . '_WhichKeyMap',
      \ '<SNR>' . s:vimrc_sid . '_ShowVisualWhichKey']
  call assert_false(exists('*' . s:helper), s:helper . ' waits for plugin configuration')
endfor
call assert_equal(call(function('<SNR>' . s:vimrc_sid . '_UserHome'), []) . '/.vim/undodir',
      \ &undodir, 'undo setup has the home helper before plugin configuration')
call SetGeneralKeyMaps()
call ConfigureDelayedPlugin()
call assert_true(exists('*ConfigureMarkdownPlugin'), 'delayed Markdown helper is available')
call assert_true(exists('*ConfigureWhichKey'), 'delayed WhichKey helper is available')
call assert_true(exists('*<SNR>' . s:vimrc_sid . '_ShortcutGroups'), 'shared metadata is available after delayed configuration')
call assert_true(exists('*<SNR>' . s:vimrc_sid . '_WhichKeyMap'), 'WhichKey builder is available after delayed configuration')
call ConfigureManualLoadPlugin()
call assert_true(exists('*<SNR>' . s:vimrc_sid . '_UserHome'), 'manual home helper is available')
set hidden noconfirm
let s:fixtures = tempname()
call mkdir(s:fixtures . '/.git', 'p')

function! s:ManualConfigurationReload() abort
  " Reconfiguration must replace its handler without clearing CoC's handler.
  let l:coc = autocmd_get({'group': 'Coc_Group', 'event': 'CursorHold'})
  call assert_false(empty(l:coc), 'CoC highlight handler exists before reconfiguration')
  call assert_notmatch('augroup', l:coc[0].cmd, 'CursorHold only runs the highlight command')
  call assert_match("diagnosticToggle')", maparg('[g', 'n'), 'global diagnostics toggle both ways')
  call ConfigureManualLoadPlugin()
  call assert_equal(1, len(autocmd_get({'group': 'Vimspector_Group',
        \ 'event': 'User', 'pattern': 'VimspectorTerminalOpened'})),
        \ 'manual reconfiguration registers the terminal handler once')
  call assert_equal(l:coc, autocmd_get({'group': 'Coc_Group',
        \ 'event': 'CursorHold'}), 'manual reconfiguration preserves CoC highlighting')
endfunction

function! s:FiletypeLoading() abort
  call assert_false(has_key(g:plugs, 'automatic-verilog'))
  call assert_match('antoinemadec/vim-verilog-instance\%(\.git\)\?$',
        \ g:plugs['vim-verilog-instance'].uri)
  call assert_equal(['verilog', 'systemverilog'], g:plugs['vim-verilog-instance'].for)
  call assert_false(exists(':VerilogInstance'), 'instance plugin stays lazy at startup')
  call writefile(['module first; endmodule'], s:fixtures . '/first.sv')
  execute 'edit! ' . fnameescape(s:fixtures . '/first.sv')
  call assert_equal('systemverilog', &filetype)
  call assert_match('\VCocActionAsync(''codeAction'', ''currline'', [''refactor.rewrite''])',
        \ maparg('\aa', 'n'))
  call assert_true(exists(':VerilogInstance'), 'SystemVerilog loads vim-verilog-instance first')
  call assert_equal([1, 1, 1], [g:verilog_instance_skip_last_coma,
        \ g:verilog_instance_keep_comments, g:verilog_instance_keep_empty_lines])
  call setline(1, ['input clk, // clock', '', 'output ack'])
  1,3VerilogInstance
  call assert_equal(['.clk (clk),  // clock', '', '.ack (ack)'], getline(1, '$'))
  " The explicit *.v override also applies to files with Coq content.
  call writefile(['Definition answer := 42.'], s:fixtures . '/coq.v')
  execute 'edit! ' . fnameescape(s:fixtures . '/coq.v')
  call assert_equal('verilog', &filetype)
  call assert_match('refactor\.rewrite', maparg('\aa', 'n'))
  call assert_match('/vim-verilog-instance', &runtimepath)
  call mkdir(s:fixtures . '/include', 'p')
  let l:loaded = stridx(&runtimepath, '/vim-c-cpp-modern') >= 0
  call writefile(['ordinary content'], s:fixtures . '/include/existing')
  execute 'edit! ' . fnameescape(s:fixtures . '/include/existing')
  call assert_equal('', &filetype, 'existing file keeps native detection')
  call assert_equal(l:loaded, stridx(&runtimepath, '/vim-c-cpp-modern') >= 0,
        \ 'existing file preserves plugin runtime-path state')
endfunction

function! s:UnicodeFiles() abort
  " Catch a BOM being decoded with the wrong byte order before ucs-bom runs.
  for [l:name, l:bytes, l:encoding] in [
        \ ['utf16le', 0zFFFE680065006C006C006F000A00, 'utf-16le'],
        \ ['utf32le', 0zFFFE000068000000650000006C0000006C0000006F0000000A000000, 'ucs-4le'],
        \ ['utf8', 0zEFBBBF68656C6C6F0A, 'utf-8']]
    let l:path = s:fixtures . '/' . l:name . '.txt'
    call writefile(l:bytes, l:path)
    execute 'edit! ' . fnameescape(l:path)
    call assert_equal('hello', getline(1), l:name . ' decodes correctly')
    call assert_true(&bomb, l:name . ' retains its BOM')
    call assert_equal(l:encoding, &fileencoding, l:name . ' detects byte order')
  endfor
  " Legacy Chinese bytes must not be accepted as BOM-less UTF-16 or Shift-JIS.
  let l:path = s:fixtures . '/gb18030.txt'
  call writefile(0zC4E3BAC3, l:path)
  execute 'edit! ' . fnameescape(l:path)
  call assert_equal('你好', getline(1), 'GB18030 text decodes correctly')
  call assert_equal('gb18030', &fileencoding, 'GB18030 is detected without a BOM')
endfunction

function! s:ExistingFileTypes() abort
  " Catch files losing their configured syntax after saving and reopening.
  for [l:ext, l:want] in [['dofile', 'tcl'], ['pdl', 'pdl'], ['vh', 'verilog'],
        \ ['pdl.test', 'pdl'], ['upf', 'upf'], ['sdc', 'sdc'], ['tessent_startup', 'tcl'], ['stil', 'stil'],
        \ ['launch', 'xml'], ['qrc', 'xml'], ['conf', 'xml']]
    let l:path = s:fixtures . '/existing.' . l:ext
    call writefile(['ordinary content'], l:path)
    execute 'edit! ' . fnameescape(l:path)
    call assert_equal(l:want, &filetype, 'existing ' . l:ext . ' detection')
    execute 'edit! ' . fnameescape(s:fixtures . '/new.' . l:ext)
    call assert_equal(l:want, &filetype, 'new ' . l:ext . ' detection')
  endfor
endfunction

function! s:NewFileFormats() abort
  for l:ext in ['xml', 'qrc', 'launch', 'csv', 'json']
    execute 'edit! ' . fnameescape(s:fixtures . '/data.' . l:ext)
    call assert_equal([''], getline(1, '$'), l:ext . ' starts without a decorative header')
  endfor
  for l:ext in ['upf', 'sdc', 'xdc', 'pdl.test']
    execute 'edit! ' . fnameescape(s:fixtures . '/constraints.' . l:ext)
    call assert_match('File Name:', join(getline(1, '$')), l:ext)
    call assert_equal([], filter(getline(1, '$'), 'v:val !~# "^#" && !empty(v:val)'), l:ext . ' Tcl comments')
  endfor
endfunction

function! s:LargeFiles() abort
  let g:large_file_bytes = 32
  try
    for l:name in ['test.log', 'large file.vcd', 'ordinary.cpp']
      let l:file = s:fixtures . '/' . l:name
      call writefile([repeat('x', 64)], l:file)
      execute 'edit! ' . fnameescape(l:file)
      call assert_equal(0, get(b:, 'matchup_matchparen_enabled', 1))
      call assert_equal(l:name ==# 'ordinary.cpp', get(b:, 'coc_enabled', 1), l:name)
      let v:errmsg = ''
      silent! call ConfigureLargeFileBuffer()
      call assert_equal('', v:errmsg, 'manual large-file check outside BufReadPre')
      call writefile(['short'], l:file)
      edit!
      call assert_false(exists('b:matchup_matchparen_enabled'), 'restore inherited Matchup for ' . l:name)
      call assert_false(exists('b:coc_enabled'), 'restore inherited Coc for ' . l:name)
      call assert_equal([1, 1, 1], [&l:wrap, &l:list, &l:cursorline], 'restore small-file display')
    endfor
    let l:netlist = s:fixtures . '/chip.netlist.v'
    call writefile([repeat('x', 64)], l:netlist)
    execute 'edit! ' . fnameescape(l:netlist)
    call assert_equal(0, get(b:, 'coc_enabled', 1))
    execute 'saveas ' . fnameescape(s:fixtures . '/chip.v')
    call assert_false(exists('b:coc_enabled'), 'restore inherited Coc on saveas')
    call assert_equal([0, 0, 0, 0], [&wrap, &list, &cursorline, b:matchup_matchparen_enabled])
    edit!
    call assert_false(exists('b:coc_enabled'), 'ordinary large source stays enabled on reread')
    let b:coc_enabled = 0
    execute 'file ' . fnameescape(s:fixtures . '/copy.netlist.v')
    execute 'file ' . fnameescape(s:fixtures . '/copy.v')
    call assert_equal(0, b:coc_enabled, 'keep explicit disable across renames')
    let l:path = s:fixtures . '/test.log'
    execute 'edit! ' . fnameescape(l:path)
    setlocal nowrap nolist
    let b:coc_enabled = 0
    let b:matchup_matchparen_enabled = 1
    split
    setlocal wrap list nocursorline
    call writefile([repeat('x', 64)], l:path)
    edit!
    call ConfigureLargeFileBuffer()
    call assert_equal([0, 0, 0], [&l:wrap, &l:list, &l:cursorline])
    let l:source = win_getid()
    split
    call win_execute(l:source, 'close')
    call assert_false(has_key(b:large_file_restore.windows, l:source), 'forget closed split settings')
    new
    let l:temporary = win_getid()
    close
    call assert_false(has_key(b:large_file_restore.windows, l:temporary), 'forget a split that changed buffers')
    tab split
    call writefile(['short'], l:path)
    edit!
    call assert_equal([1, 1, 0], [&l:wrap, &l:list, &l:cursorline], 'tab split inherits the source display settings')
    tabclose
    call assert_equal([1, 1, 0], [&l:wrap, &l:list, &l:cursorline], 'new split inherits its source display settings')
    close
    call assert_equal([0, 0, 1], [&l:wrap, &l:list, &l:cursorline], 'preserve pre-existing display settings')
    call assert_equal(0, b:coc_enabled, 'keep explicitly disabled Coc')
    call assert_equal(1, b:matchup_matchparen_enabled, 'restore explicitly enabled Matchup')
  finally
    unlet g:large_file_bytes
  endtry
endfunction

function! s:CocSettings() abort
  let l:cfg = json_decode(join(readfile(s:repo . '/coc-settings.json'), "\n"))
  call assert_equal(g:root_patterns, l:cfg['workspace.rootPatterns'], 'Coc and Vim agree on workspace markers')
  for [l:name, l:server] in items(l:cfg.languageserver)
    call assert_false(has_key(l:server, 'rootPatterns'), l:name . ' uses the global root markers')
  endfor
  call assert_equal('<Plug>(coc-codeaction-refactor-selected)', maparg('[f', 'x'))
  call assert_equal('<Plug>(coc-refactor)', maparg('[f', 'n'))
  call assert_equal(95, get(l:cfg, 'snippets.priority', 90))
  call assert_equal('S', get(l:cfg, 'snippets.shortcut', ''))
  call assert_false(get(l:cfg, 'workspace.workspaceFolderCheckCwd', 1), 'cwd cannot override nearer markers')
  let l:bottom_up = get(l:cfg, 'workspace.bottomUpFiletypes', [])
  for l:ft in ['c', 'cpp', 'verilog', 'systemverilog', 'python']
    call assert_true(index(l:bottom_up, '*') >= 0 || index(l:bottom_up, l:ft) >= 0, l:ft . ' uses nearest marker')
  endfor
  call assert_true(l:cfg['suggest.noselect'])
  call assert_false(has_key(l:cfg, 'suggest.selection'), 'manual selection needs no preselection policy')
  let l:sv = l:cfg.languageserver.svlangserver.settings
  call assert_notmatch('1364-2005', l:sv['systemverilog.launchConfiguration'])
  call assert_match('\<vh\>', join(l:sv['systemverilog.includeIndexing']))
  call assert_false(empty(l:sv['systemverilog.excludeIndexing']))
  call assert_equal('verible-verilog-ls', l:cfg.languageserver.verible.command)
  call assert_equal(['systemverilog', 'verilog'], l:cfg.languageserver.verible.filetypes)
  let l:disabled = get(l:cfg.languageserver.verible, 'disabledFeatures', [])
  call assert_equal(-1, index(l:disabled, 'codeAction'))
  call assert_true(index(l:disabled, 'definition') >= 0)
  call assert_true(index(l:disabled, 'documentSymbol') >= 0)
  call assert_equal(-1, index(l:disabled, 'references'))
  call assert_equal(v:false, l:cfg['diagnostic.enable'], 'global diagnostics start disabled')
  call assert_false(get(l:cfg['markdownlint.config'].MD013, 'code_blocks', 1))
  call assert_false(get(l:cfg, 'suggest.triggerAfterInsertEnter', 0))
  call assert_equal(18, l:cfg['suggest.maxCompleteItemCount'])
  for l:key in ['suggest.highPrioritySourceLimit', 'suggest.lowPrioritySourceLimit']
    call assert_false(has_key(l:cfg, l:key), 'omit ineffective limit ' . l:key)
  endfor
  call assert_equal('', get(l:cfg, 'perl.logFile', ''))
  call assert_equal(-1, index(l:cfg['clangd.arguments'], '--pretty'))
  call assert_true(index(l:cfg['clangd.arguments'], '--j=6') >= 0)
endfunction

function! s:Bookmarks() abort
  let l:home = $HOME
  let l:user = $SUDO_USER
  try
    let $HOME = s:fixtures . '/home with spaces'
    let $SUDO_USER = ''
    execute 'edit! ' . fnameescape(s:fixtures . '/test file.txt')
    let l:file = BMWorkDirFileLocation()
    call assert_equal($HOME . '/.vim/.vim-bookmarks' . s:fixtures . '/test file.txt.bookmarks', l:file)
    call writefile(['keep'], l:file)
    call assert_equal(['keep'], readfile(BMWorkDirFileLocation()))
    call assert_notmatch('chown -R', execute('function BMWorkDirFileLocation'))
  finally
    let $HOME = l:home
    let $SUDO_USER = l:user
  endtry
endfunction

function! s:GitLazyLoading() abort
  enew!
  setlocal filetype=python shiftwidth=7
  call LoadAndSetGitPlugin()
  call assert_equal(4, &shiftwidth, 'first Git load replays FileType')
  call assert_equal(2, exists(':Git'), 'manual loading preserves the exact Fugitive command')
  call assert_true(exists('*GitGutterGetHunkSummary'), 'GitGutter loads with Fugitive')
  call assert_match('/git-blame.vim', &runtimepath)
  setlocal shiftwidth=7
  call LoadAndSetGitPlugin()
  call assert_equal(7, &shiftwidth, 'subsequent Git loads preserve local settings')
endfunction

function! s:LocalOptions() abort
  " Catch filetype-specific formatting leaking into unrelated new buffers.
  let l:saved = &g:textwidth
  try
    for l:ft in ['vim', 'cmake']
      enew!
      setglobal textwidth=72
      let &l:filetype = l:ft
      call assert_equal(0, &l:textwidth, l:ft . ' disables wrapping locally')
      call assert_equal(72, &g:textwidth, l:ft . ' preserves the default')
      enew!
      call assert_equal(72, &l:textwidth, 'unrelated buffer keeps wrapping')
    endfor
  finally
    let &g:textwidth = l:saved
  endtry

  " Catch the Enter helper changing paste mode, including on editing errors.
  for l:paste in [0, 1]
    enew!
    call setline(1, '  abc')
    call cursor(1, 4)
    let &paste = l:paste
    call EnterWithoutTraillingComment()
    call assert_equal(['  a', '  bc'], getline(1, '$'), 'split without comment continuation')
    call assert_equal(l:paste, &paste, 'Enter restores paste mode')
  endfor
  enew!
  setlocal nomodifiable
  set nopaste
  try
    call EnterWithoutTraillingComment()
  catch
  endtry
  call assert_false(&paste, 'failed Enter restores paste mode')
  setlocal modifiable
  set nopaste
endfunction

function! s:EnterIndentation() abort
  " Catch tabs becoming spaces and display columns being used as byte columns.
  let l:path = s:fixtures . '/Makefile'
  for l:helper in ['InsertEnterInNormalMode', 'EnterWithoutTraillingComment']
    for [l:prefix, l:expandtab, l:expected] in [
          \ ["\t", 0, "\t"], ["\t  ", 0, "\t  "],
          \ ['    ', 1, '    '], ["\t", 1, '    ']]
      call writefile(['all:', l:prefix . '@echo one'], l:path)
      execute 'edit! ' . fnameescape(l:path)
      let &l:expandtab = l:expandtab
      call cursor(2, strlen(getline(2)) + 1)
      call call(function(l:helper), [])
      call assert_equal(l:expected, getline(3), l:helper . ' preserves indentation policy')
      call assert_equal(strlen(l:expected) + 1, col('.'), l:helper . ' cursor follows indentation')
      normal! i@echo two
      call assert_equal(l:expected . '@echo two', getline(3), l:helper . ' inserts after indentation')
      if !l:expandtab && executable('make')
        write
        let l:output = system('make -n -f ' . shellescape(l:path))
        call assert_equal(0, v:shell_error, l:helper . ' keeps valid Make recipes: ' . l:output)
        call assert_equal("echo one\necho two\n", l:output)
      endif
    endfor
  endfor
endfunction

function! s:AltEnterIndentation() abort
  " Splitting within indentation must not duplicate the retained whitespace.
  for l:insert in [0, 1]
    for [l:prefix, l:expandtab, l:expected] in [
          \ ['    ', 1, '    '], ["\t", 0, "\t"],
          \ ["\t  ", 0, "\t  "], ["\t  ", 1, '      ']]
      for l:column in range(1, strlen(l:prefix) + 1)
        enew!
        setlocal filetype=python
        let &l:expandtab = l:expandtab
        call setline(1, ['if True:', l:prefix . 'print("test")'])
        call cursor(2, l:column)
        call feedkeys((l:insert ? 'i' : '') . "\<M-CR>"
              \ . (l:insert ? '' : 'i') . "X\<Esc>", 'xt')
        call assert_equal(['if True:', strpart(l:prefix, 0, l:column - 1),
              \ l:expected . 'Xprint("test")'], getline(1, '$'),
              \ 'Alt+Enter preserves indentation and insertion position: '
              \ . string([l:insert, l:prefix, l:expandtab, l:column]))
      endfor
    endfor
    enew!
    setlocal filetype=python expandtab
    call setline(1, '    first  second')
    call cursor(1, 10)
    call feedkeys((l:insert ? 'i' : '') . "\<M-CR>"
          \ . (l:insert ? '' : 'i') . "X\<Esc>", 'xt')
    call assert_equal(['    first', '    X  second'], getline(1, '$'),
          \ 'Alt+Enter retains spaces after code at the split')
  endfor
endfunction

function! s:HeaderWidth() abort
  " Catch presentation mode and hidden column guides breaking file headers.
  let l:saved = &colorcolumn
  try
    for [l:label, l:columns] in [['presentation', '0'], ['no-guide', '']]
      enew!
      let &colorcolumn = l:columns
      execute 'edit! ' . fnameescape(s:fixtures . '/' . l:label . '.sh')
      call assert_equal('#!/usr/bin/env bash', getline(1), 'header keeps shebang')
      call assert_equal(80, strdisplaywidth(getline(2)), l:label . ' header width')
      call assert_match('File Name:', getline(3), l:label . ' contains filename')
    endfor
  finally
    let &colorcolumn = l:saved
  endtry
endfunction

function! s:HeaderFileKinds() abort
  execute 'edit! ' . fnameescape(s:fixtures . '/example.vim')
  call assert_equal(repeat('"', 80), getline(1), 'Vim comment border excludes the format placeholder')
  call assert_match('^""".*File Name: example.vim.*"""$', getline(2))

  " Catch changed extension checks dropping shebangs, comments, or includes.
  for [l:name, l:filetype, l:comment, l:shebang, l:tail] in [
        \ ['header.h', 'cpp', '// %s', '', ['#pragma once', '#include <iostream>']],
        \ ['header.H', 'cpp', '// %s', '', ['#pragma once', '#include <iostream>']],
        \ ['main.cpp', 'cpp', '// %s', '', ['#include <iostream>']],
        \ ['kernel.cl', 'opencl', '// %s', '', []],
        \ ['kernel.cu', 'cuda', '// %s', '', ['#include <iostream>', '#include <cuda_runtime.h>']],
        \ ['view.qml', 'qml', '// %s', '', []],
        \ ['main.tcl', 'tcl', '# %s', '#!/usr/bin/env tclsh', []],
        \ ['commands.pdl', 'tcl', '# %s', '', []]]
    enew!
    execute 'file ' . fnameescape(s:fixtures . '/' . l:name)
    let &l:filetype = l:filetype
    let &l:commentstring = '# %s'
    call SetTitle()
    call assert_equal(l:comment, &l:commentstring, l:name . ' keeps comment style')
    if !empty(l:shebang)
      call assert_equal(l:shebang, getline(1), l:name . ' keeps shebang')
    else
      call assert_notmatch('^#!', getline(1), l:name . ' has no added shebang')
    endif
    if !empty(l:tail)
      call assert_equal(l:tail, getline(line('$') - len(l:tail), line('$') - 1),
            \ l:name . ' keeps generated includes and header guard')
    endif
    call assert_equal('', getline('$'), l:name . ' keeps final blank line')
    call assert_equal(line('$'), line('.'), l:name . ' leaves the cursor on the last line')
    call assert_equal(line('$'), line("'\""), l:name . ' pins the restart mark to the last line')
  endfor
endfunction

function! s:SourceWindow() abort
  " Catch selecting an old auxiliary window instead of the actual source.
  let l:cwd = getcwd()
  enew!
  setlocal buftype=nofile filetype=help
  let l:aux = win_getid()
  belowright new
  let l:source = win_getid()
  call writefile(['print("test")'], s:fixtures . '/source.py')
  execute 'edit! ' . fnameescape(s:fixtures . '/source.py')
  call win_gotoid(l:aux)
  call JumpToTheMainWin()
  call assert_equal(l:source, win_getid(), 'old auxiliary window is skipped')
  call win_gotoid(l:aux)
  let l:aux_root = s:fixtures . '/auxiliary'
  call mkdir(l:aux_root . '/.git', 'p')
  execute 'lcd ' . fnameescape(l:aux_root)
  call assert_equal(l:aux_root, WorkspaceRoot(), 'workspace comes from current window')
  call assert_equal(l:aux, win_getid(), 'workspace lookup preserves focus')
  call win_gotoid(l:source)
  " Screen order must not replace the existing lowest-window-ID preference.
  leftabove new
  setlocal buftype= filetype=python
  let l:newer_source = win_getid()
  call assert_equal(1, JumpToTheMainWin(), 'an eligible source is found')
  call assert_equal(l:source, win_getid(), 'oldest eligible window wins over screen order')
  call win_execute(l:newer_source, 'close!')
  call win_gotoid(l:source)
  close!
  call assert_equal(0, JumpToTheMainWin(), 'no source window has an explicit result')
  " Both compile helpers must terminate when no eligible window exists.
  call CompileCommand()
  call CompileAndExecute()
  execute 'lcd ' . fnameescape(l:cwd)
endfunction

function! s:InitializeDirectoriesPreservesWindow() abort
  let l:windows = []
  for l:name in ['first', 'second']
    let l:root = s:fixtures . '/' . l:name
    call mkdir(l:root . '/.git', 'p')
    call writefile(['text'], l:root . '/main.txt')
    execute 'tabedit ' . fnameescape(l:root . '/main.txt')
    call add(l:windows, [win_getid(), l:root])
    belowright split
    call add(l:windows, [win_getid(), l:root])
  endfor
  call win_gotoid(l:windows[0][0])
  call InitializeCwdForEachTab()
  call assert_equal(l:windows[0][0], win_getid(), 'directory initialization restores the original split and tab')
  for [l:winid, l:root] in l:windows
    let [l:tabnr, l:winnr] = win_id2tabwin(l:winid)
    call assert_equal(l:root, getcwd(l:winnr, l:tabnr), 'each source window gets its workspace directory')
  endfor
  " A new pass must not reuse either the buffer or cwd result from a prior pass.
  let l:root = l:windows[0][1]
  call mkdir(l:root . '/src')
  call writefile(['text'], l:root . '/src/new.txt')
  execute 'edit! ' . fnameescape(l:root . '/src/new.txt')
  call InitializeCwdForEachTab()
  call assert_equal(l:root, getcwd())
  call writefile([], l:root . '/src/.root')
  call InitializeCwdForEachTab()
  call assert_equal(l:root . '/src', getcwd(), 'a subsequent pass sees new markers')
  belowright new
  setlocal buftype=nofile
  let l:aux = win_getid()
  call InitializeCwdForEachTab()
  call assert_equal(l:aux, win_getid(), 'directory initialization restores auxiliary-window focus')
endfunction

function! s:LiteralRootMarkers() abort
  " Catch treating bracket characters in directory names as glob patterns.
  let l:root = s:fixtures . '/project [one]'
  call mkdir(l:root . '/.git', 'p')
  call mkdir(l:root . '/src', 'p')
  call writefile([''], l:root . '/src/.root')
  enew!
  call assert_equal(l:root . '/src', WorkspaceRoot(l:root . '/src'),
        \ 'literal paths select the nearer .root marker')
endfunction

function! s:VisualWhichKey() abort
  " Exercise the prefix's emitted command through the installed WhichKey parser.
  enew!
  call setline(1, ['alpha beta', 'ABCDE'])
  nnoremap [f :let g:whichkey_selection = 'normal'<CR>
  xnoremap [f :<C-u>let g:whichkey_selection = GetSelectedContent()<CR>
  let l:command = substitute(maparg('[', 'x'), '^:<C-U>\|<CR>$', '', 'g')
  for [l:column, l:keys, l:want] in [[1, 'vll', 'alp'], [3, 'vhh', 'alp'],
        \ [1, 'Vj', 'alpha beta ABCDE'], [1, "\<C-v>jl", 'al AB']]
    call cursor(1, l:column)
    execute 'normal! ' . l:keys
    execute "normal! \<Esc>"
    call assert_equal(l:want, GetSelectedContent(), 'fixture establishes the selection')
    let g:whichkey_selection = ''
    call feedkeys('f', 't')
    execute l:command
    call feedkeys('', 'xt')
    call assert_equal(l:want, g:whichkey_selection, 'WhichKey keeps selection type and extent')
  endfor
  call popup_clear()
  call ConfigureDelayedPlugin()
endfunction

function! s:VimVisualNavigation() abort
  " Catch changed search flags, regex escaping, and lost Visual selections.
  let l:selection = &selection
  try
    for l:setting in ['inclusive', 'exclusive']
      let &selection = l:setting
      for l:visual in ['vll', 'Vj', "\<C-V>jl"]
        for [l:line, l:key, l:want] in [[2, 'ks', 1], [2, 'js', 8],
              \ [2, 'jc', 5], [9, 'kc', 6]]
          enew!
          call setline(1, ['function! First()', '  let x = 1', 'endfunction', '',
                \ '" first comment', '" continued comment', 'let x = 0',
                \ 'function! Second()', '  let y = 2', 'endfunction', '',
                \ '" last comment', 'let z = 3'])
          setlocal filetype=vim
          " Mapping dispatch distinguishes modes even when -es makes mode() return ce.
          nnoremap <buffer> <F12> <Cmd>let g:vim_navigation_selection = ['normal', getpos('v')]<CR>
          xnoremap <buffer> <F12> <Cmd>let g:vim_navigation_selection = ['visual', getpos('v')]<CR>
          call cursor(l:line, 2)
          let g:vim_navigation_selection = []
          call feedkeys(l:visual . ',' . l:key . "\<F12>", 'xt')
          call assert_equal(l:want, line('.'), l:key . ' keeps its search direction')
          call assert_equal('visual', g:vim_navigation_selection[0],
                \ l:key . ' keeps Visual mode active')
          call assert_equal(l:line, g:vim_navigation_selection[1][1],
                \ l:key . ' preserves the selection anchor')
          execute "normal! \<Esc>"
        endfor
      endfor
    endfor
    for [l:line, l:key] in [[2, 'je'], [9, 'ke']]
      call cursor(l:line, 2)
      call feedkeys('vll,' . l:key, 'xt')
      call assert_equal(3, line('.'), l:key . ' finds the nearest function end')
      execute "normal! \<Esc>"
    endfor
  finally
    let &selection = l:selection
    unlet! g:vim_navigation_selection
  endtry
endfunction

function! s:MarkdownLazyLoading() abort
  " First load applies filetype defaults; later requests must skip the replay.
  call writefile(['print("test")'], s:fixtures . '/toc-other.py')
  call writefile(['# Title', '', '## Section'], s:fixtures . '/toc.md')
  execute 'edit! ' . fnameescape(s:fixtures . '/toc-other.py')
  setlocal shiftwidth=8
  let l:other = win_getid()
  execute 'split ' . fnameescape(s:fixtures . '/toc.md')
  call assert_false(exists('b:coc_diagnostic_disable'), 'Coc owns the buffer toggle')
  for [l:request, l:shiftwidth] in [['first load', 4], ['already loaded', 8]]
    call LoadMarkdownToc(':GenTocGFM')
    call assert_false(exists('b:coc_diagnostic_disable'), 'TOC loading preserves the buffer toggle')
    call assert_equal(l:shiftwidth, getwinvar(l:other, '&shiftwidth'),
          \ l:request . ' replays filetype defaults only during initialization')
    call win_execute(l:other, 'setlocal shiftwidth=8')
  endfor
  call CreateMarkdownMenu()
  call assert_true(index(getline(1, '$'), '- [Title](#title)') >= 0,
        \ 'named Markdown file still generates a TOC')
endfunction

function! s:MarkdownMenu() abort
  " Catch first-use TOC loading after an unnamed buffer's FileType event.
  enew!
  setlocal filetype=markdown
  call setline(1, ['# Title', '', '## Section', 'body'])
  call cursor(3, 2)
  call CreateMarkdownMenu()
  call assert_equal('markdown', &l:filetype, 'TOC loading restores the Markdown filetype')
  call assert_true(index(getline(1, '$'), '- [Title](#title)') >= 0,
        \ 'Markdown menu contains the heading link')
  call assert_equal(['# Title', '', '## Section', 'body'], getline(line('$') - 3, '$'),
        \ 'Markdown menu preserves the document')
  call assert_equal('## Section', getline('.'), 'Markdown menu restores the source line')
  call assert_equal(2, col('.'), 'Markdown menu restores the source column')
  enew!
  setlocal filetype=text
  call LoadMarkdownToc(':UpdateToc')
  call assert_equal('text', &l:filetype, 'TOC loading preserves other filetypes')
endfunction

function! s:MarkdownUpdatePosition() abort
  for l:grow in [0, 1]
    for l:where in ['above', 'below', 'inside']
      enew!
      setlocal filetype=markdown
      call LoadMarkdownToc(':GenTocGFM')
      call setline(1, ['Introduction', '', '## First', 'First body'])
      if !l:grow
        call append('$', ['## Second', 'Second body'])
      endif
      call cursor(2, 1)
      GenTocGFM
      if l:grow
        call append('$', ['## Second', 'Second body'])
      else
        call cursor(1, 1)
        call search('^## Second$', 'W')
        silent .,$delete _
      endif
      call cursor(1, 3)
      if l:where !=# 'above'
        call search(l:where ==# 'below' ? '^First body$' : '^- \[First\]', 'W')
        call cursor(line('.'), 3)
      endif
      let l:text = getline('.')
      call UpdateMarkdownMenu()
      if l:where !=# 'inside'
        call assert_equal(l:text, getline('.'), 'TOC update keeps the source line ' . l:where)
        call assert_equal(3, col('.'), 'TOC update keeps the source column ' . l:where)
      endif
      call assert_equal(l:grow, index(getline(1, '$'), '- [Second](#second)') >= 0,
            \ 'TOC update adds or removes the heading link')
    endfor
  endfor
endfunction

function! s:WhichKeyLeaves(node, prefix) abort
  let l:keys = []
  for [l:key, l:value] in items(a:node)
    if l:key ==# 'name'
      continue
    endif
    let l:full_key = a:prefix . l:key
    if type(l:value) == v:t_dict
      call extend(l:keys, s:WhichKeyLeaves(l:value, l:full_key))
    else
      call add(l:keys, l:full_key)
    endif
  endfor
  return l:keys
endfunction

function! s:ShortcutHelp() abort
  enew!
  setlocal filetype=vim
  let l:local_map = call(function('<SNR>' . s:vimrc_sid . '_LocalWhichKeyMap'), ['n'])
  " Keep each plugin's own shortcut descriptions and hierarchy.
  call assert_equal('+COC_VERIBLE_EXPAND', g:leader_key_map.a.name)
  call assert_equal('Expand Verible AUTO', g:leader_key_map.a.a)
  call assert_false(has_key(g:leader_key_map.a, 'p'))
  call assert_equal(0, get(maparg('\aa', 'n', 0, 1), 'buffer', -1),
        \ 'AUTO uses a global mapping like the other CoC actions')
  for l:key in ['ai', 'app', 'apv', 'ar', 'aw', 'ad']
    call assert_equal('', maparg('\' . l:key, 'n'), 'retired generator ' . l:key)
  endfor
  call assert_equal('Load Git plugins', g:leader_key_map.g.i.t)
  call assert_equal('Restore editor appearance', g:leader_key_map.p.e.r)
  call assert_equal('Clear all word highlights', g:leader_key_map.w.H)
  call assert_equal('Next unmatched delimiter', g:local_key_map.j.d)
  call assert_equal('Previous function start', l:local_map.k.s)
  call assert_equal('Previous function end', l:local_map.k.e)
  call assert_equal('Previous comment block', l:local_map.k.c)
  " Matchup kd/jd are mirrored flat with [cmd, desc] after their maps are defined.
  call assert_equal('Previous unmatched delimiter', g:local_key_map.kd[1])
  call assert_equal('Next unmatched delimiter', g:local_key_map.jd[1])
  call assert_match('^call feedkeys(', g:local_key_map.kd[0])
  " j/k groups stay dispatchable but hidden from the ',' menu; flat js/ke/... rows show instead.
  call assert_equal('which_key_ignore', g:local_key_map.j.name)
  call assert_equal('which_key_ignore', g:local_key_map.k.name)
  call assert_equal('Set advanced line breakpoint', g:right_bracket_key_map['<S-F4>'])
  call assert_equal('Enable Python project debugging', g:right_bracket_key_map.m.p)
  call assert_equal('Refactor selection or symbol', g:left_bracket_key_map.f)
  " Mirror-flat bracket entries carry [cmd, desc]; desc lives in index 1.
  call assert_equal('Open declaration in a new tab', g:left_bracket_key_map.tc[1])
  call assert_equal('Open definition in a new tab', g:left_bracket_key_map.td[1])
  call assert_equal('Open implementation in a new tab', g:left_bracket_key_map.ti[1])
  call assert_equal('Previous diagnostic', g:left_bracket_key_map.kd[1])
  call assert_equal('Previous error diagnostic', g:left_bracket_key_map.ke[1])
  call assert_equal('Next diagnostic', g:left_bracket_key_map.jd[1])
  call assert_equal('Next error diagnostic', g:left_bracket_key_map.je[1])
  call assert_match('^call feedkeys(', g:left_bracket_key_map.tc[0])
  call assert_match('^call feedkeys(', g:left_bracket_key_map.je[0])
  " Tree membership is insufficient when the renderer hides a parent group.
  call ConfigureWhichKey()
  let l:whichkey_sid = filter(getscriptinfo(),
        \ {_, script -> script.name =~# '/autoload/which_key.vim$'})[0].sid
  call call(function('<SNR>' . l:whichkey_sid . '_cache_key'), ['n', ']'])
  let l:runtime = call(function('<SNR>' . l:whichkey_sid . '_create_runtime'), ['n', ']'])
  let g:which_key_origin_winid = win_getid()
  let l:right_menu = join(which_key#renderer#prepare(l:runtime)[1], "\n")
  for l:key in ['mp', 'ms', 'pc', 'pd', 'pf', 'pp', 'pi', 'ps', 'ta', 'tb', 'tl', 'ts', 'tc', 'tt']
    call assert_match('\<' . l:key . '\>', l:right_menu, '] menu displays ' . l:key)
  endfor
  call call(function('<SNR>' . l:whichkey_sid . '_cache_key'), ['v', ']'])
  let l:visual_runtime = call(function('<SNR>' . l:whichkey_sid . '_create_runtime'), ['v', ']'])
  let l:visual_keys = s:WhichKeyLeaves(l:visual_runtime, ']')
  for l:key in [']mp', ']ms']
    call assert_equal(-1, index(l:visual_keys, l:key), 'Normal-only shortcut is absent from Visual WhichKey: ' . l:key)
  endfor
  function! ControlAllChildrenProcessess()
    let g:test_whichkey_process_action = 1
  endfunction
  try
    let g:test_whichkey_process_action = 0
    call feedkeys('pc', 't')
    call which_key#start(0, 0, ']')
    call feedkeys('', 'xt')
    call assert_equal(1, g:test_whichkey_process_action, ']pc dispatches from WhichKey')
  finally
    call which_key#window#close()
    unlet! g:test_whichkey_process_action
    call ConfigureManualLoadPlugin()
  endtry
  call QuickuiInstallKeyMapMenus()
  call assert_equal(['Refactor symbol', 'Refactor selection'], map(filter(deepcopy(g:quickui_keymap_groups),
        \ {_, group -> group[0] ==# 'COC'})[0][1]->filter({_, row -> row[0] ==# '[f'}),
        \ {_, row -> row[1]}))
  " Catch defined shortcuts disappearing from either help view, including lazy maps.
  let l:documented = {}
  let l:prefix_keys = {}
  for [l:prefix, l:tree] in [['<Leader>', g:leader_key_map],
        \ ['<LocalLeader>', l:local_map], ['[', g:left_bracket_key_map],
        \ [']', g:right_bracket_key_map]]
    let l:prefix_keys[l:prefix] = s:WhichKeyLeaves(l:tree, '')
  endfor
  for l:group in g:quickui_keymap_groups
    for l:row in l:group[1]
      if index(['CLI', 'Win'], get(l:row, 3, '')) >= 0
        continue
      endif
      let l:key = substitute(l:row[0], '<[^>]*>', '\L&', 'g')
      let l:documented[l:key] = get(l:documented, l:key, '')
            \ . get(l:row, 3, l:row[2] ==# 'x' ? 'V' : toupper(l:row[2]))
    endfor
  endfor
  for l:line in readfile(get(g:, 'vimrc_under_test', s:repo . '/vimrc'))
    let l:map = matchlist(l:line,
          \ '^\s*\([nvxsoictl]\?noremap\|[nvxsoictl]\?map\)\s\+\(.*\)')
    if empty(l:map)
      continue
    endif
    let l:key = matchstr(substitute(l:map[2],
          \ '^\%(<\%(silent\|buffer\|expr\|nowait\|script\|unique\)>\s*\)\+', '', ''), '^\S\+')
    let l:normalized = substitute(l:key, '<[^>]*>', '\L&', 'g')
    call assert_true(has_key(l:documented, l:normalized), 'QuickUI documents ' . l:key)
    if l:map[1] =~# '^[vxoit]'
      let l:mode = l:map[1][0] =~# '[vx]' ? 'V' : toupper(l:map[1][0])
      call assert_match(l:mode, get(l:documented, l:normalized, ''), 'QuickUI mode for ' . l:key)
    endif
    for l:prefix in keys(l:prefix_keys)
      if stridx(l:key, l:prefix) == 0 && l:key !=# l:prefix
        let l:suffix = substitute(strpart(l:key, strlen(l:prefix)), '<S-\([a-z]\)>', '\U\1', 'g')
        call assert_true(index(l:prefix_keys[l:prefix], l:suffix) >= 0, 'WhichKey documents ' . l:key)
      endif
    endfor
  endfor
  for l:number in range(0, 9)
    call assert_match('N/I/T', get(l:documented, '<m-' . l:number . '>', ''), 'generated tab shortcut')
  endfor
  let l:prompt_keys = map(filter(deepcopy(g:quickui_keymap_groups),
        \ {_, group -> group[0] ==# 'Vimspector'})[0][1], {_, row -> row[0]})
  for l:key in ['<Tab>', '<S-Tab>', '<CR>', '<C-x><C-o>']
    call assert_true(index(l:prompt_keys, l:key) >= 0, 'debugger completion documents ' . l:key)
  endfor
  " Removed Vim-file shortcuts must not reappear through native mapping parsing.
  enew!
  setfiletype vim
  let l:removed = ['[[', ']]', '[]', '][', '["', ']"']
  for l:key in l:removed
    call assert_false(has_key(l:documented, l:key), 'QuickUI omits removed ' . l:key)
    call assert_equal('', maparg(l:key, 'n'), 'removed Normal mapping ' . l:key)
    call assert_equal('', maparg(l:key, 'x'), 'removed Visual mapping ' . l:key)
  endfor
  for l:mode in ['n', 'v']
    for l:prefix in ['[', ']']
      call call(function('<SNR>' . l:whichkey_sid . '_cache_key'), [l:mode, l:prefix])
      let l:runtime = call(function('<SNR>' . l:whichkey_sid . '_create_runtime'), [l:mode, l:prefix])
      let l:runtime_keys = s:WhichKeyLeaves(l:runtime, l:prefix)
      for l:key in l:removed
        call assert_equal(-1, index(l:runtime_keys, l:key), 'WhichKey omits removed ' . l:mode . ' ' . l:key)
      endfor
    endfor
  endfor
  call setline(1, 'hello_world')
  call cursor(1, 2)
  call assert_equal('hello_world', expand('<cword>'), 'keyword cleanup retains letters')
endfunction

try
  for s:check in ['ManualConfigurationReload', 'FiletypeLoading', 'UnicodeFiles', 'ExistingFileTypes', 'NewFileFormats',
        \ 'LargeFiles', 'CocSettings', 'Bookmarks', 'LocalOptions',
        \ 'EnterIndentation', 'AltEnterIndentation', 'HeaderWidth', 'HeaderFileKinds', 'SourceWindow', 'LiteralRootMarkers', 'VisualWhichKey',
        \ 'InitializeDirectoriesPreservesWindow', 'VimVisualNavigation', 'MarkdownLazyLoading', 'MarkdownMenu', 'MarkdownUpdatePosition', 'ShortcutHelp', 'GitLazyLoading']
    try
      call call(function('s:' . s:check), [])
    catch
      call assert_report(s:check . ': ' . v:exception . ' at ' . v:throwpoint)
    finally
      silent! tabonly!
      silent! only!
      silent! %bwipeout!
    endtry
  endfor
finally
  call delete(s:fixtures, 'rf')
endtry
if !empty(v:errors)
  call writefile(v:errors, '/dev/stdout')
  cquit
endif
call writefile(['PASS: Vimrc encodings, filetypes, option isolation, headers, source windows and Visual WhichKey'], '/dev/stdout')
qa!
