" Run: vim -Nu NONE -n -i NONE -es -S tests/test_vimrc_functions.vim
set nocompatible noswapfile hidden noconfirm
let s:repo = expand('<sfile>:p:h:h')
let s:vimrc = get(g:, 'vimrc_under_test', s:repo . '/vimrc')
execute 'source ' . fnameescape(s:vimrc)
call timer_stopall()
call SetGeneralKeyMaps()
call ConfigureDelayedPlugin()
call ConfigureManualLoadPlugin()
set noconfirm
autocmd! Local_Autocmd_Group
let &shell = '/bin/sh'
let s:fixtures = tempname()
let s:build_prefix = executable('bear') ? ' && bear --append -- ' : ' && '
call mkdir(s:fixtures . '/.git', 'p')
call writefile(['print("test")'], s:fixtures . '/main.py')

function! s:TerminalStartup() abort
  execute 'edit ' . fnameescape(s:fixtures . '/main.py')
  setlocal number relativenumber
  for l:layout in ['tab', 'split']
    if l:layout ==# 'tab'
      call NewTab()
    else
      call ToggleTerminal(6)
      call assert_equal(6, winheight(0))
    endif
    let l:buf = bufnr()
    call assert_equal(l:buf, get(t:, 'term_buf', -1), l:layout)
    call assert_equal([0, 0], [&l:number, &l:relativenumber], l:layout)
    let l:cwd = s:fixtures . '/' . l:layout . '.cwd'
    call term_sendkeys(l:buf, 'pwd > ' . shellescape(l:cwd) . "; exit\n")
    let l:start = reltime()
    while reltimefloat(reltime(l:start)) < 3
      if l:layout ==# 'tab' ? tabpagenr('$') == 1 : term_getstatus(l:buf) =~# 'finished'
        break
      endif
      sleep 10m
    endwhile
    call assert_equal([s:fixtures], readfile(l:cwd), l:layout)
    if l:layout ==# 'tab'
      call assert_equal(1, tabpagenr('$'), 'shell exit closes its terminal tab')
    else
      call assert_match('finished', term_getstatus(l:buf))
      call assert_equal(l:buf, bufnr(), 'shell exit leaves the split visible')
    endif
  endfor
endfunction

function! s:TerminalTabs() abort
  " Catch terminal ownership that follows tab numbers instead of actual tabs.
  execute 'edit ' . fnameescape(s:fixtures . '/main.py')
  call ToggleTerminal()
  let l:first = bufnr()
  call assert_equal('terminal', &buftype)
  call ToggleTerminal()
  call NewTab('empty_tab')
  call ToggleTerminal()
  let l:second = bufnr()
  call ToggleTerminal()
  tabfirst
  call MoveTabH()
  call ToggleTerminal()
  call assert_equal(l:first, bufnr(), 'terminal follows tab moved left across boundary')
  call ToggleTerminal()
  call MoveTabL()
  execute 'bwipeout! ' . l:first
  call NewTab('empty_tab')
  tablast
  call ToggleTerminal()
  call assert_equal(l:second, bufnr(), 'dead terminal in another tab cannot steal this one')
  call ToggleTerminal()
  call MoveTabL()
  call ToggleTerminal()
  call assert_equal(l:second, bufnr(), 'terminal follows tab moved right across boundary')
  call ToggleTerminal()

  " Catch fixed-size tracking that fails as the number of tabs grows.
  for l:i in range(1, 24)
    call NewTab('empty_tab')
  endfor
  call assert_equal(27, tabpagenr('$'), 'no fixed terminal-tracking limit')
  call CloseAndBackTab()
  call assert_equal(26, tabpagenr('$'), 'close exactly one tab')
  tablast
  call ToggleTerminal()
  let l:closed = bufnr()
  call ToggleTerminal()
  call CloseAndBackTab()
  call assert_false(bufexists(l:closed), 'closing a tab terminates its tracked terminal')
endfunction

function! s:TerminalTabMappings() abort
  let l:terminal = term_start('/bin/cat', {'curwin': 1, 'term_kill': 'term'})
  let l:terminal_win = win_getid()
  tabnew
  tabnew

  for [l:key, l:target] in [['<C-M-h>', 3], ['<C-M-j>', 3],
        \ ['<C-M-l>', 2], ['<C-M-k>', 2]]
    call win_gotoid(l:terminal_win)
    call assert_equal('t', mode(), 'switch tabs from a live terminal')
    call feedkeys(eval('"\' . l:key . '"'), 'xt')
    call assert_equal(l:target, tabpagenr(), 'switch tabs with ' . l:key)
  endfor

  call win_gotoid(l:terminal_win)
  for [l:key, l:start, l:target] in [['<M-S-h>', '0', 3], ['<M-S-l>', '$', 1]]
    execute 'tabmove ' . l:start
    call assert_equal('t', mode(), 'move a live terminal tab')
    call feedkeys(eval('"\' . l:key . '"'), 'xt')
    call assert_equal(l:target, tabpagenr(), 'move the tab with ' . l:key)
    call assert_equal(l:terminal, bufnr(), 'moving a tab keeps its terminal focused')
  endfor
endfunction

function! s:SoleTerminalWindow() abort
  " The last-window case must exit a child Vim, not the test runner.
  let l:child = s:fixtures . '/toggle-last-terminal.vim'
  call writefile([
        \ 'source ' . fnameescape(s:vimrc),
        \ 'call timer_stopall()',
        \ 'call SetGeneralKeyMaps()',
        \ 'call ConfigureDelayedPlugin()',
        \ 'set noconfirm',
        \ 'let t:term_buf = term_start("/bin/sh", {"curwin": 1, "term_kill": "term"})',
        \ 'call ToggleTerminal()',
        \ 'cquit 7',
        \ ], l:child)
  call system(join(map([exepath('vim'), '-Nu', 'NONE', '-n', '-i', 'NONE', '-es', '-S', l:child], 'shellescape(v:val)'), ' '))
  call assert_equal(0, v:shell_error, 'F8 exits when its terminal is the only window in Vim')

  let l:hidden = &hidden
  try
    set nohidden
    enew!
    let l:terminal = term_start('/bin/sh', {'curwin': 1, 'term_kill': 'term'})
    let t:term_buf = l:terminal
    let l:owner = tabpagenr()
    call NewTab()
    let l:other_terminal = bufnr()
    tabprevious
    call ToggleTerminal()
    call assert_equal(l:owner, tabpagenr(), 'hiding a sole terminal stays in its tab')
    call assert_equal(2, tabpagenr('$'), 'hiding keeps the tab open')
    call assert_equal('', &buftype, 'an empty editing buffer replaces the terminal')
    call assert_equal([''], getline(1, '$'))
    call assert_equal(l:terminal, get(t:, 'term_buf', -1), 'terminal tracking stays in its owner tab')
    call assert_equal([], win_findbuf(l:terminal), 'terminal buffer is hidden')
    call assert_equal('run', job_status(term_getjob(l:terminal)), 'hidden terminal job keeps running')
    call assert_equal(l:other_terminal, gettabvar(2, 'term_buf'), 'other tab keeps its own terminal')
    call ToggleTerminal()
    call assert_equal(l:terminal, bufnr(), 'next toggle reopens the same terminal')
    call assert_equal(2, winnr('$'), 'terminal reopens as a split')
  finally
    let &hidden = l:hidden
  endtry
endfunction

function! s:QuitPreservesSource() abort
  " Use a child Vim because the old QuitWin exits after discarding the buffer.
  let l:child = s:fixtures . '/quit.vim'
  let l:result = s:fixtures . '/quit.json'
  call writefile([
        \ 'set nocompatible noswapfile hidden noconfirm',
        \ 'source ' . fnameescape(s:vimrc),
        \ 'call timer_stopall()',
        \ 'call SetGeneralKeyMaps()',
        \ 'set noconfirm',
        \ 'file ' . fnameescape(s:fixtures . '/unsaved.py'),
        \ 'call setline(1, "unsaved source changes")',
        \ 'let g:source_buf = bufnr()',
        \ 'let g:terminal_buf = term_start("/bin/sh", {"hidden": 1, "term_kill": "term"})',
        \ 'enew',
        \ 'setlocal filetype=python',
        \ 'set nohidden',
        \ 'try',
        \ '  call QuitWin()',
        \ 'catch',
        \ 'endtry',
        \ 'call writefile([json_encode({"exists": bufexists(g:source_buf), "modified": getbufvar(g:source_buf, "&modified"), "terminal": bufexists(g:terminal_buf)})], ' . string(l:result) . ')',
        \ 'qa!',
        \ ], l:child)
  call system(join(map([exepath('vim'), '-Nu', 'NONE', '-n', '-i', 'NONE', '-es', '-S', l:child], 'shellescape(v:val)'), ' '))
  call assert_equal(0, v:shell_error, 'quit check child Vim')
  let l:saved = json_decode(join(readfile(l:result), "\n"))
  call assert_true(l:saved.exists, 'QuitWin keeps hidden source buffers')
  call assert_true(l:saved.modified, 'QuitWin keeps unsaved source changes')
  call assert_true(l:saved.terminal, 'failed last-window quit keeps hidden terminal')

  call writefile([
        \ 'source ' . fnameescape(s:vimrc),
        \ 'call timer_stopall()',
        \ 'call SetGeneralKeyMaps()',
        \ 'set noconfirm',
        \ 'let g:terminal_buf = term_start("/bin/sh", {"hidden": 1, "term_kill": "term"})',
        \ 'setlocal filetype=python',
        \ 'call QuitWin()',
        \ 'cquit 7',
        \ ], l:child)
  call system(join(map([exepath('vim'), '-Nu', 'NONE', '-n', '-i', 'NONE', '-es', '-S', l:child], 'shellescape(v:val)'), ' '))
  call assert_equal(0, v:shell_error, 'native exit handles configured hidden terminal')
endfunction

function! s:CancelledQuit() abort
  call NewTab('empty_tab')
  call ToggleTerminal()
  let l:terminal = bufnr()
  call ToggleTerminal()
  setlocal filetype=python
  call setline(1, 'unsaved source')
  set nohidden noconfirm
  let l:tab_count = tabpagenr('$')
  try
    call QuitWin()
  catch /^Vim\%((\a\+)\)\=:E37/
  endtry
  call assert_equal(l:tab_count, tabpagenr('$'), 'failed quit keeps the tab')
  call assert_true(&modified, 'failed quit keeps source changes')
  call assert_true(bufexists(l:terminal), 'failed quit keeps its terminal')
  set hidden
endfunction

function! s:CaptureConsole(text) abort
  let g:debugger_command = a:text
endfunction

function! s:DebuggerCommands() abort
  " Replace only the external adapter boundary; keep real prompt/windows.
  call mkdir(s:fixtures . '/autoload', 'p')
  call writefile([
        \ 'function! vimspector#Evaluate(expr) abort',
        \ '  let g:debugger_command = a:expr',
        \ '  call win_gotoid(g:test_console_win)',
        \ 'endfunction',
        \ 'function! vimspector#AddWatch(expr) abort',
        \ '  let g:watch_expression = a:expr',
        \ 'endfunction',
        \ 'function! vimspector#LaunchWithSettings(settings) abort',
        \ '  call add(g:launch_settings, a:settings)',
        \ 'endfunction',
        \ 'function! vimspector#ShowDisassembly() abort',
        \ '  if get(g:, "test_create_disassembly", 0)',
        \ '    let l:origin = win_getid()',
        \ '    new',
        \ '    let g:test_disassembly_win = win_getid()',
        \ '    let g:vimspector_session_windows.disassembly = win_getid()',
        \ '    nnoremenu WinBar.Disassembly :echo 1<CR>',
        \ '    call win_gotoid(l:origin)',
        \ '  endif',
        \ 'endfunction',
        \ ], s:fixtures . '/autoload/vimspector.vim')
  execute 'source ' . fnameescape(s:fixtures . '/autoload/vimspector.vim')
  enew
  let l:original_win = win_getid()
  split
  enew
  setlocal buftype=prompt
  let g:test_console_win = win_getid()
  call prompt_setcallback(bufnr(), function('s:CaptureConsole'))
  command! -nargs=1 VimspectorShowOutput call win_gotoid(g:test_console_win)
  for [l:name, l:args, l:want] in [
        \ ['ListAllBreakPoints', [], '-exec info breakpoints'],
        \ ['ControlAllChildrenProcessess', [], '-exec set detach-on-fork off'],
        \ ['DetachAllChildrenProcessess', [], '-exec set detach-on-fork on'],
        \ ['FollowChildrenProcessess', [], '-exec set follow-fork-mode child'],
        \ ['FollowParentProcessess', [], '-exec set follow-fork-mode parent'],
        \ ['ListAllProcessess', [], '-exec info inferiors'],
        \ ['SwitchToSpecificProcess', [7], '-exec inferior 7'],
        \ ['ListAllThreads', [], '-exec info threads'],
        \ ['CheckAllBacktraces', [], '-exec thread apply all backtrace'],
        \ ['CheckCurrentBacktrace', [], '-exec backtrace'],
        \ ['SetBacktraceLimit', [4], '-exec set backtrace limit 4'],
        \ ['SwitchToSpecificThread', [9], '-exec thread 9'],
        \ ['ContinueAllThreads', [], '-exec thread apply all continue'],
        \ ['StopAllThreads', [], '-exec interrupt -a']]
    call win_gotoid(l:original_win)
    let g:debugger_command = ''
    call call(function(l:name), l:args)
    call assert_equal(l:want, g:debugger_command, l:name . ' adapter command')
    call assert_equal(l:original_win, win_getid(), l:name . ' restores focus')
  endfor
  call win_gotoid(l:original_win)
  let g:vimspector_session_windows = {'watches': g:test_console_win}
  let g:watch_expression = ''
  call AddVarToWatch('items[index + 1]')
  call assert_equal('items[index + 1]', g:watch_expression, 'watch submitted through adapter API')
  call assert_equal(l:original_win, win_getid(), 'watch leaves focus unchanged')

  " A disconnected/unsupported adapter must return without polling forever.
  let l:child = s:fixtures . '/disassembly.vim'
  call writefile([
        \ 'source ' . fnameescape(s:vimrc),
        \ 'call timer_stopall()',
        \ 'call SetGeneralKeyMaps()',
        \ 'call ConfigureDelayedPlugin()',
        \ 'call ConfigureManualLoadPlugin()',
        \ 'source ' . fnameescape(s:fixtures . '/autoload/vimspector.vim'),
        \ 'let g:vimspector_session_windows = {}',
        \ 'call ShowAssembleCode()',
        \ 'qa!',
        \ ], l:child)
  call system(join(map(['timeout', '2s', exepath('vim'), '-Nu', 'NONE', '-n', '-i', 'NONE', '-es', '-S', l:child], 'shellescape(v:val)'), ' '))
  call assert_equal(0, v:shell_error, 'unsupported disassembly returns promptly')
  unlet g:vimspector_session_windows
endfunction

function! s:DebuggerLaunch() abort
  " Capture the adapter launch while exercising real JSON mode selection.
  let l:root = s:fixtures . '/debug launch'
  call mkdir(l:root . '/.git', 'p')
  call writefile(['# launch fixture'], l:root . '/main.py')
  execute 'edit ' . fnameescape(l:root . '/main.py')
  for [l:filetype, l:module, l:enabled, l:want] in [
        \ ['python', '', v:true, 'python: single-file'],
        \ ['python', 'package.main', v:false, 'python: single-file'],
        \ ['python', 'package.main', v:true, 'python: project'],
        \ ['tcl', '', v:false, 'tcl: launch'],
        \ ['c', '', v:false, 'cpp: launch'],
        \ ['cpp', '', v:false, 'cpp: launch'],
        \ ['cuda', '', v:false, '']]
    call writefile([json_encode({'configurations': {
          \ 'python: project': {'configuration': {
          \ 'module': l:module, 'enable_project_debug': l:enabled}},
          \ 'python: single-file': {}}})], l:root . '/.vimspector.json')
    let &l:filetype = l:filetype
    let g:launch_settings = []
    call LaunchVimspector()
    call assert_equal(empty(l:want) ? [] : [{'configuration': l:want}],
          \ g:launch_settings, l:filetype . ' launches the selected debug configuration once')
  endfor
  setlocal filetype=markdown
  call writefile(['int main() {}'], l:root . '/main.cpp')
  execute 'belowright split ' . fnameescape(l:root . '/main.cpp')
  let l:source = win_getid()
  let g:launch_settings = []
  call LaunchVimspector()
  call assert_equal(l:source, win_getid(), 'debug the active source even with an older Markdown split')
  call assert_equal([{'configuration': 'cpp: launch'}], g:launch_settings)
  call win_gotoid(l:source)
  only!
  belowright new
  setlocal buftype=nofile
  let g:launch_settings = []
  call LaunchVimspector()
  call assert_equal(l:source, win_getid(), 'an auxiliary window still redirects to the source')
  call assert_equal([{'configuration': 'cpp: launch'}], g:launch_settings)
  unlet g:launch_settings
endfunction

function! s:DebuggerLayout() abort
  enew
  let g:vimspector_session_windows = {'code': win_getid()}
  nnoremenu WinBar.Test :echo 1<CR>
  for l:name in ['variables', 'watches', 'output', 'terminal']
    new
    let g:vimspector_session_windows[l:name] = win_getid()
    nnoremenu WinBar.Test :echo 1<CR>
  endfor
  let l:terminal_win = win_getid()
  call term_start('/bin/sh', {'curwin': 1, 'term_kill': 'term'})
  let l:terminal_buf = bufnr()
  doautocmd User VimspectorTerminalOpened
  call assert_true(win_id2win(l:terminal_win) > 0, 'terminal callback preserves adapter window')
  call assert_equal(l:terminal_win, g:vimspector_session_windows.terminal)
  call assert_equal(l:terminal_buf, winbufnr(l:terminal_win))
  call win_gotoid(g:vimspector_session_windows.code)
  let g:test_create_disassembly = 1
  call ShowAssembleCode()
  call assert_true(win_id2win(g:test_disassembly_win) > 0, 'disassembly preserves adapter window')
  call assert_equal(g:test_disassembly_win, win_getid(), 'disassembly receives focus')
  call assert_equal(g:test_disassembly_win, g:vimspector_session_windows.disassembly)
  call assert_match('Disassembly', execute('nmenu WinBar'), 'disassembly keeps window menu')
  let g:test_create_disassembly = 0
  unlet g:vimspector_session_windows
endfunction

function! s:DebuggerWindowClosing() abort
  " Catch reversed closing order, absent/stale IDs, and crossing tab boundaries.
  enew
  let l:source = win_getid()
  unlet! g:vimspector_session_windows
  call QuitVimspectorWins()
  let g:vimspector_session_windows = {'disassembly': -1, 'terminal': -1}
  call QuitVimspectorWins()
  call assert_equal(l:source, win_getid(), 'missing and stale debugger windows leave focus unchanged')
  new
  let l:disassembly = win_getid()
  new
  let l:terminal = win_getid()
  let g:vimspector_session_windows = {'disassembly': l:disassembly, 'terminal': l:terminal}
  let g:test_closed_debugger_windows = []
  augroup Test_Debugger_Window_Closing
    autocmd!
    autocmd WinClosed * call add(g:test_closed_debugger_windows, str2nr(expand('<afile>')))
  augroup END
  try
    call QuitVimspectorWins()
    call assert_equal([l:disassembly, l:terminal], g:test_closed_debugger_windows,
          \ 'disassembly closes before terminal')
    call assert_equal(l:source, win_getid(), 'source window remains open')

    " Closing disassembly can update the adapter's terminal window reference.
    new
    let l:disassembly = win_getid()
    new
    let l:terminal = win_getid()
    let g:vimspector_session_windows = {'disassembly': l:disassembly}
    execute 'autocmd Test_Debugger_Window_Closing WinClosed ' . l:disassembly
          \ . ' let g:vimspector_session_windows.terminal = ' . l:terminal
    let g:test_closed_debugger_windows = []
    call QuitVimspectorWins()
    call assert_equal([l:disassembly, l:terminal], g:test_closed_debugger_windows,
          \ 'terminal reference is read after disassembly closes')

    " Debugger windows must also close when invoked from another tab.
    tabnew
    let l:other_tab_window = win_getid()
    let g:vimspector_session_windows = {'terminal': l:other_tab_window}
    call win_gotoid(l:source)
    call QuitVimspectorWins()
    call assert_equal([0, 0], win_id2tabwin(l:other_tab_window),
          \ 'debugger window in another tab closes')
    call assert_equal(l:source, win_getid(), 'closing the debugger tab returns to source')
  finally
    autocmd! Test_Debugger_Window_Closing
    unlet! g:vimspector_session_windows g:test_closed_debugger_windows
  endtry
endfunction

function! s:LazyPlugins() abort
  let l:child = s:fixtures . '/visual-multi.vim'
  let l:result = s:fixtures . '/visual-multi.json'
  call writefile([
        \ 'set nocompatible noswapfile',
        \ 'source ' . fnameescape(s:vimrc),
        \ 'call timer_stopall()',
        \ 'call SetGeneralKeyMaps()',
        \ 'call ConfigureDelayedPlugin()',
        \ 'call ConfigureManualLoadPlugin()',
        \ 'autocmd! Local_Autocmd_Group',
        \ 'set clipboard=',
        \ 'call setline(1, "alpha beta alpha")',
        \ 'call cursor(1, 1)',
        \ 'call feedkeys("vll\<C-n>", "xt")',
        \ 'call writefile([json_encode(VMInfos().patterns)], ' . string(l:result) . ')',
        \ 'qa!',
        \ ], l:child)
  call system(join(map([exepath('vim'), '-Nu', 'NONE', '-n', '-i', 'NONE', '-es', '-S', l:child], 'shellescape(v:val)'), ' '))
  call assert_equal(0, v:shell_error, 'visual first-use child Vim')
  call assert_equal(['alp'], json_decode(join(readfile(l:result), "\n")), 'first visual Ctrl-N keeps selection')

  " Opening QuickUI must not reset menus after their initial configuration.
  call ConfigureQuickui()
  call quickui#menu#install('&Keep', [['Test', 'echo 1']])
  call ConfigureQuickui()
  call assert_notequal(v:null, quickui#menu#section('&Keep'), 'repeated configuration keeps existing menus')
  call QuickuiOpenMenu()
  call popup_clear()
  call assert_notequal(v:null, quickui#menu#section('&Keep'), 'opening keeps existing menus')
  for l:open in ['QuickuiListBuffer', 'QuickuiPreviewTag']
    call call(function(l:open), [])
    call popup_clear()
    call assert_notequal(v:null, quickui#menu#section('&Keep'), l:open . ' keeps existing menus')
  endfor
  for l:open in ['QuickuiOpenMenu', 'QuickuiListBuffer', 'QuickuiPreviewTag']
    unlet! g:quickui_keymap_groups
    call call(function(l:open), [])
    call popup_clear()
    call assert_true(exists('g:quickui_keymap_groups'), l:open . ' initializes menus')
  endfor

  " Catch the first Ctrl-N that replays itself before loading Visual Multi.
  enew
  call setline(1, 'alpha beta alpha')
  call cursor(1, 1)
  call MultipleCursors()
  if exists('g:loaded_visual_multi')
    call feedkeys('', 'xt')
    call assert_equal(1, VMInfos().total, 'first invocation selects one real region')
    VMClear
    call ConfigureManualLoadPlugin()
    call assert_equal('<Plug>(VM-Find-Under)', maparg('<C-n>', 'n'), 'reload preserves native multiple-cursor mapping')
  else
    call assert_report('first MultipleCursors invocation did not load Visual Multi')
    nnoremap <C-n> <Nop>
    call feedkeys('', 'x')
  endif
endfunction

function! s:CheatsheetCategories() abort
  call popup_clear()
  let g:quickui_cheatsheet_folded = {'obsolete': 1}
  let l:columns = &columns
  try
    set columns=180
    call QuickuiOpenKeyMapCheatsheet()
    let l:winid = popup_list()[0]
    call assert_false(has_key(g:quickui_cheatsheet_folded, 'obsolete'), 'opening resets old fold state')
    let l:grid = [
          \ ['[a]+ AsyncRun', '[b]+ Bookmarks', '[c]+ Claude', '[d]+ COC',
          \  '[e]+ Codex', '[f]+ General', '[i]+ Git'],
          \ ['[m]+ InterestingWords', '[o]+ Markdown', '[p]+ NERDCommenter',
          \  '[s]+ NERDTree', '[t]+ Pi Agent', '[u]+ QuickUI', '[v]+ Search'],
          \ ['[w]+ TigerVNC', '[y]+ Vimspector', '[0]+ Vista',
          \  '[1]+ VisualMulti', '[2]+ WhichKey'],
          \ ]
    let l:expected = []
    for l:row in l:grid
      call add(l:expected, trim(join(map(l:row, {_, cell -> printf('%-24s', cell)}), ''), ' ', 2))
    endfor
    call assert_equal(l:expected, getbufline(winbufnr(l:winid), 4, 6),
          \ 'categories render in aligned alphabetical rows with the approved fold keys')
    let l:names = map(copy(g:quickui_keymap_groups), {_, group -> group[0]})
    " A new category must not leave the last category without a usable fold key.
    for [l:index, l:name] in items(l:names)
      let l:key = get(g:quickui_cheatsheet_toggle_keys, l:index, '?')
      call QuickuiKeyMapCheatsheetFilter(l:winid, l:key)
      call assert_false(g:quickui_cheatsheet_folded[l:name], l:name . ' unfolds with its key')
      call assert_true(index(getbufline(winbufnr(l:winid), 1, '$'),
            \ '[' . l:key . '] ' . l:name . ': [-]') >= 0, l:name . ' renders when unfolded')
      if l:name ==# 'COC'
        call assert_match('<Leader>aa \[N\]\s\+Expand Verible AUTO',
              \ join(getbufline(winbufnr(l:winid), 1, '$'), "\n"))
      endif
      call QuickuiKeyMapCheatsheetFilter(l:winid, l:key)
      call assert_true(g:quickui_cheatsheet_folded[l:name], l:name . ' folds with the same key')
    endfor
    call QuickuiKeyMapCheatsheetFilter(l:winid, 'r')
    let g:quickui_cheatsheet_folded.obsolete = 0
    let l:folded = g:quickui_cheatsheet_folded
    call QuickuiKeyMapCheatsheetFilter(l:winid, 'z')
    call assert_true(l:folded is g:quickui_cheatsheet_folded, 'fold all updates the existing dictionary')
    call assert_equal(0, get(l:folded, 'obsolete', -1), 'fold all preserves unrelated entries')
    for l:name in l:names
      call assert_equal(1, get(l:folded, l:name, 0), l:name . ' folds with z')
    endfor
  finally
    call popup_clear()
    let &columns = l:columns
  endtry
endfunction

function! s:CheatsheetSearch() abort
  let l:screen_size = [&columns, &lines]
  call QuickuiOpenKeyMapCheatsheet()
  let l:winid = popup_list()[0]
  try
    call QuickuiStartKeyMapCheatsheetSearch(l:winid, '/')
    for [l:columns, l:rows] in [[120, 40], [80, 24], [80, 35]]
      let [&columns, &lines] = [l:columns, l:rows]
      let g:quickui_cheatsheet_search_input = repeat('中', 50)
      for l:key in ['a', '中', "\<BS>", "\<C-H>"]
        call QuickuiKeyMapCheatsheetFilter(l:winid, l:key)
        let [l:expected, l:width] = QuickuiBuildKeyMapCheatsheet()
        call assert_equal(l:expected, getbufline(winbufnr(l:winid), 1, '$'),
              \ 'typing and deleting keep the complete popup text equivalent')
        let l:options = popup_getoptions(l:winid)
        call assert_equal(l:width, l:options.minwidth, 'search responds to width changes')
        call assert_equal(min([max([6, &lines - 6]), len(l:expected)]), l:options.minheight,
              \ 'search responds to height changes')
      endfor
    endfor
    for l:direction in ['/', '?']
      call QuickuiStartKeyMapCheatsheetSearch(l:winid, l:direction)
      let g:quickui_cheatsheet_search_input = 'TigerVNC'
      call QuickuiKeyMapCheatsheetFilter(l:winid, "\<CR>")
      let l:lines = getbufline(winbufnr(l:winid), 1, '$')
      let l:matches = filter(range(1, len(l:lines)), {_, n -> l:lines[n - 1] =~# 'TigerVNC'})
      call assert_false(g:quickui_cheatsheet_search_active, 'Enter closes search input')
      call assert_notmatch('^Search ', l:lines[0], 'Enter redraws normal instructions')
      call assert_equal('TigerVNC', g:quickui_cheatsheet_search_pattern)
      call quickui#core#win_execute(l:winid, 'let g:test_cheatsheet_line = line(".")')
      call assert_equal(l:direction ==# '/' ? l:matches[0] : l:matches[-1],
            \ g:test_cheatsheet_line, 'search begins at the correct end of refreshed text')
    endfor
    for l:key in ["\<BS>", "\<C-H>"]
      for [l:input, l:want] in [['', ''], ['a', ''], ['abc', 'ab'],
            \ ['中文', '中'], ["e\u0301", 'e']]
        call QuickuiStartKeyMapCheatsheetSearch(l:winid, '/')
        let g:quickui_cheatsheet_search_input = l:input
        call QuickuiKeyMapCheatsheetFilter(l:winid, l:key)
        call assert_equal(l:want, g:quickui_cheatsheet_search_input,
              \ 'Backspace removes one Unicode character, including on empty input')
        call assert_true(g:quickui_cheatsheet_search_active, 'Backspace keeps search input open')
      endfor
    endfor
    call QuickuiStartKeyMapCheatsheetSearch(l:winid, '/')
    call QuickuiKeyMapCheatsheetFilter(l:winid, "\<CR>")
    call assert_false(g:quickui_cheatsheet_search_active, 'empty Enter closes search input')
    call assert_equal('TigerVNC', g:quickui_cheatsheet_search_pattern, 'empty input keeps the previous pattern')
  finally
    call popup_clear()
    let [&columns, &lines] = l:screen_size
    unlet! g:test_cheatsheet_line
  endtry
endfunction

function! s:CheatsheetWidths() abort
  let l:saved = [&ambiwidth, &listchars, &fillchars]
  try
    set listchars= fillchars= ambiwidth=single
    for [l:text, l:width, l:expected] in [
          \ ['abcdef', 4, 'abc…'], ['中文名', 5, '中文…'],
          \ ["e\u0301xyz", 3, "e\u0301x…"], ['中', 2, '中'],
          \ ['abcdef', 1, '…'], ['abc', 0, ''], ['abc', -1, '']]
      call assert_equal(l:expected, QuickuiCheatsheetTruncate(l:text, l:width),
            \ 'truncate by display columns, preserving combining characters')
    endfor
    let l:line = QuickuiCheatsheetKeyMapLine(['中', 'desc', 'n'], 26)
    call assert_equal(16, strdisplaywidth(strpart(l:line, 0, stridx(l:line, 'desc'))),
          \ 'description starts after the full key column')
    let l:group = QuickuiCheatsheetGroup(['Test',
          \ [['中', '左', 'n'], ['right', '右', 'n']]], 62, '1')
    call assert_equal(34, strdisplaywidth(strpart(l:group[2], 0, stridx(l:group[2], 'right'))),
          \ 'second mapping stays aligned after wide text')
    set ambiwidth=double
    for [l:width, l:expected] in [[1, ''], [2, '…'], [4, '中…']]
      call assert_equal(l:expected, QuickuiCheatsheetTruncate('中文名', l:width),
            \ 'reserve the actual display width of the ellipsis')
    endfor
  finally
    let [&ambiwidth, &listchars, &fillchars] = l:saved
  endtry
endfunction

function! s:CodeBlockNames() abort
  " Catch inverted matching or changed backward searches when reusing the line.
  enew
  setlocal filetype=python
  let l:lines = ['# heading', 'def First():', '  pass', 'def Second():', '  pass']
  call setline(1, l:lines)
  for [l:line, l:want] in [[1, 'def -->'], [2, 'def --> First'],
        \ [3, 'def --> First'], [4, 'def --> Second'], [5, 'def --> Second']]
    call cursor(l:line, 3)
    let l:position = getpos('.')
    call assert_equal(l:want,
          \ trim(execute("call ShowCurrentCodeBlockName('^def\\s\\+', 'def', '(')")),
          \ 'code-block name comes from the current or nearest preceding definition')
    call assert_equal(l:position, getpos('.'), 'code-block lookup leaves the cursor in place')
  endfor
  call assert_equal(l:lines, getline(1, '$'), 'code-block lookup preserves the buffer')
endfunction

function! s:CodeBlockFiletypes() abort
  " Catch delimiter changes when combining filetype selection branches.
  let l:ignorecase = &ignorecase
  try
    for [l:kind, l:type, l:extension, l:text, l:want] in [
          \ ['Func', 'tcl', 'tcl', 'proc Work {', 'proc --> Work'],
          \ ['Func', 'tcl', 'pdl', 'iProc Work {', 'iProc --> Work'],
          \ ['Func', 'tcl', 'dofile', 'proc Work {', 'proc --> Work'],
          \ ['Func', 'tcl', 'pdl', '  proc Work {', 'proc --> Work'],
          \ ['Func', 'tcl', 'tcl', '  iProc Work {', 'iProc --> Work'],
          \ ['Func', 'perl', 'pl', 'sub Work {', 'sub --> Work'],
          \ ['Func', 'python', 'py', 'def Work():', 'def --> Work()'],
          \ ['Func', 'make', 'mk', 'define Work', 'define --> Work'],
          \ ['Func', 'vim', 'vim', 'function! Work()', 'function --> Work()'],
          \ ['Func', 'verilog', 'v', 'module Work(input x);', 'module --> Work'],
          \ ['Func', 'systemverilog', 'sv', 'module Work(input x);', 'module --> Work'],
          \ ['Func', 'icl', 'icl', 'module Work(input x) {', 'module --> Work(input x)'],
          \ ['NoneFunc', 'tcl', 'tcl', 'namespace eval Space {', 'namespace eval --> Space'],
          \ ['NoneFunc', 'perl', 'pl', 'package Space {', 'package --> Space'],
          \ ['NoneFunc', 'python', 'py', 'class Space:', 'class --> Space']]
      for [l:case, l:filetype] in [[0, l:type], [1, l:type], [1, toupper(l:type)]]
        enew!
        execute 'file ' . fnameescape(s:fixtures . '/block.' . l:extension)
        let &ignorecase = l:case
        let &l:filetype = l:filetype
        call setline(1, l:text)
        call cursor(1, 1)
        call assert_equal(l:want, trim(execute('call ShowCurrent' . l:kind . 'CodeBlockName()')),
              \ l:filetype . ' keeps its pattern, label and delimiter')
        if l:kind ==# 'Func' && l:type !=# 'icl'
          call assert_equal(l:want, trim(execute('call CallShowNearestFunction()')),
                \ l:filetype . ' dispatches the code-block shortcut')
        endif
        bwipeout!
      endfor
    endfor
    enew!
    setlocal filetype=vim
    set ignorecase
    for l:keyword in ['fu', 'fun', 'func', 'funct', 'functi', 'functio', 'function']
      for l:bang in ['', '!']
        call setline(1, '  ' . toupper(l:keyword) . l:bang . ' Work()')
        call assert_equal('function --> Work()', trim(execute('call ShowCurrentFuncCodeBlockName()')),
              \ 'legacy Vim keeps its lowercase label with ignorecase: ' . l:keyword . l:bang)
      endfor
    endfor
    for l:extension in ['tcl', 'dofile', 'pdl']
      enew!
      execute 'file ' . fnameescape(s:fixtures . '/mixed.' . l:extension)
      setlocal filetype=tcl
      call setline(1, ['proc First {} {', '  puts "proc Fake {} {"', '}',
            \ '  iProc Second {} {', '    body', '}'])
      for [l:line, l:want] in [[2, 'proc --> First {}'], [5, 'iProc --> Second {}']]
        call cursor(l:line, 3)
        let l:position = getpos('.')
        call assert_equal(l:want, trim(execute('call CallShowNearestFunction()')),
              \ 'find the nearest declaration in mixed Tcl/PDL code')
        call assert_equal(l:position, getpos('.'), 'lookup preserves the cursor')
      endfor
      silent %delete _
      call assert_equal(l:extension ==# 'tcl' ? 'proc -->' : 'iProc -->',
            \ trim(execute('call CallShowNearestFunction()')), 'missing declaration keeps the existing label')
    endfor
  finally
    let &ignorecase = l:ignorecase
  endtry
endfunction

function! s:CodeBlockDeclarations() abort
  " Match real declarations, including indentation and portless modules.
  for [l:ft, l:extension, l:lines, l:want] in [
        \ ['python', 'py', ['def real():', '    # def fake():', '    pass'], 'def --> real()'],
        \ ['python', 'py', ['def real():', '    text = "def fake():"', '    pass'], 'def --> real()'],
        \ ['python', 'py', ['class Worker:', '    async def work():', '        pass'], 'def --> work()'],
        \ ['python', 'py', ['def Work():  # TODO: check input', '    pass'], 'def --> Work()'],
        \ ['python', 'py', ['def Work(value: str = "a: # literal") -> "Result: type": # TODO:', '    pass'], 'def --> Work(value: str = "a: # literal") -> "Result: type"'],
        \ ['python', 'py', ["def Work(value='it\\\'s # text:') -> dict[str, int]: # TODO: check", '    pass'], "def --> Work(value='it\\\'s # text:') -> dict[str, int]"],
        \ ['python', 'py', ['def Work(value="""a # text:"""): # TODO: check', '    pass'], 'def --> Work(value="""a # text:""")'],
        \ ['vim', 'vim', ['vim9script', 'def Work(): number', '  return 1', 'enddef'], 'def --> Work(): number'],
        \ ['vim', 'vim', ['vim9script', '  export def Work()', '    # def Fake()', '    return', '  enddef'], 'def --> Work()'],
        \ ['vim', 'vim', ['export def Work()'], 'def --> Work()'],
        \ ['vim', 'vim', ['  function! Work()', '    " def Fake()', '    return', '  endfunction'], 'function --> Work()'],
        \ ['vim', 'vim', ['  fu! Work()', '    return', '  endfu'], 'function --> Work()'],
        \ ['vim', 'vim', ['fun Work()', '    return', 'endfun'], 'function --> Work()'],
        \ ['cpp', 'cpp', ['namespace N {', '  class Widget {', '    int x;'], 'class Widget'],
        \ ['c', 'c', ['void f() {', '  struct Local {', '    int x;'], 'struct Local'],
        \ ['verilog', 'v', ['  module Top(input x);', '    wire y;'], 'module --> Top'],
        \ ['systemverilog', 'sv', ['module tb;', '  initial $finish;'], 'module --> tb'],
        \ ['systemverilog', 'sv', ['  module tb;', '    initial $finish;'], 'module --> tb'],
        \ ['icl', 'icl', ['  Module Top {', '    ScanInPort SI;'], 'module --> Top']]
    enew!
    execute 'file ' . fnameescape(s:fixtures . '/declaration.' . l:extension)
    let &l:filetype = l:ft
    call setline(1, l:lines)
    call cursor(len(l:lines), 3)
    let l:position = getpos('.')
    call assert_equal(l:want, trim(execute('call CallShowNearestFunction()')), string(l:lines))
    call assert_equal(l:position, getpos('.'), 'declaration lookup preserves cursor')
    call assert_equal(l:lines, getline(1, '$'), 'declaration lookup preserves text')
    bwipeout!
  endfor
endfunction

function! s:WindowDirectoryContext() abort
  set noundofile
  let l:root = s:fixtures . '/window project'
  call mkdir(l:root . '/.git', 'p')
  call mkdir(l:root . '/src', 'p')
  call mkdir(l:root . '/build', 'p')
  call writefile(['text'], l:root . '/src/main.txt')
  enew!
  execute 'lcd ' . fnameescape(s:fixtures)
  let l:caller = win_getid()
  tabedit
  execute 'edit ' . fnameescape(l:root . '/src/main.txt')
  execute 'lcd ' . fnameescape(l:root . '/build')
  let l:target = win_getid()
  call win_gotoid(l:caller)
  call win_execute(l:target, 'let g:launch_path = GetCurrentBufferDirectory()')
  call assert_equal(l:root . '/src', g:launch_path, 'named target uses its file directory')
  call InitializeCwdForEachTab()
  call assert_equal(l:caller, win_getid(), 'initialization keeps caller focus')
  let [l:tab, l:win] = win_id2tabwin(l:target)
  call assert_equal(l:root . '/build', getcwd(l:win, l:tab), 'initialization preserves target cwd inside its workspace')
  " Changing one split's cwd can change the shared buffer's short filename.
  call win_gotoid(l:target)
  execute 'lcd ' . fnameescape(s:fixtures)
  belowright split
  let l:sibling = win_getid()
  call win_gotoid(l:caller)
  call InitializeCwdForEachTab()
  for l:winid in [l:target, l:sibling]
    let [l:tab, l:win] = win_id2tabwin(l:winid)
    call assert_equal(l:root, getcwd(l:win, l:tab), 'shared-buffer splits initialize from the absolute filename')
  endfor
  call win_gotoid(l:target)
  execute 'lcd ' . fnameescape(l:root . '/build')
  call win_gotoid(l:caller)
  for l:name in ['', l:root . '/missing/main.txt']
    call win_gotoid(l:target)
    enew!
    if !empty(l:name)
      execute 'file ' . fnameescape(l:name)
    endif
    call win_gotoid(l:caller)
    call win_execute(l:target, 'let g:launch_path = GetCurrentBufferDirectory()')
    call assert_equal(l:root . '/build', g:launch_path, 'unnamed or invalid target uses its own cwd')
  endfor
  call win_gotoid(l:target)
  let l:terminal = term_start(['/bin/sh', '-c', 'exit'], {'curwin': 1})
  call term_wait(l:terminal, 100)
  call assert_equal('dead', job_status(term_getjob(l:terminal)), 'terminal fixture has exited')
  call win_gotoid(l:caller)
  call win_execute(l:target, 'let g:launch_path = GetCurrentBufferDirectory()')
  call assert_equal(l:root . '/build', g:launch_path, 'exited terminal uses its own window cwd')
  call assert_equal(s:fixtures, getcwd(0), 'target queries preserve caller cwd')
endfunction

function! s:BufferDirectoryTypes() abort
  let l:root = s:fixtures . '/browser [one] project'
  call mkdir(l:root . '/.git', 'p')
  call mkdir(l:root . '/browse', 'p')
  call mkdir(l:root . '/cwd', 'p')
  enew!
  execute 'lcd ' . fnameescape(l:root . '/cwd')
  let g:netrw_home = s:fixtures
  let g:netrw_dirhistmax = 0
  let g:netrw_keepdir = 1
  packadd netrw
  execute 'edit ' . fnameescape(l:root . '/browse')
  call netrw#LocalBrowseCheck(l:root . '/browse')
  call assert_equal('netrw', &filetype, 'fixture opens the installed netrw browser')
  let l:position = getpos('.')
  let l:window = win_getid()
  call assert_equal(b:netrw_curdir, GetCurrentBufferDirectory(), 'netrw uses its browsing directory')
  call assert_equal(l:root, WorkspaceRoot(), 'netrw finds the browsing directory workspace')
  call assert_equal(l:root . '/cwd', getcwd(0), 'directory lookup does not change netrw cwd')
  call assert_equal(l:position, getpos('.'), 'directory lookup does not move netrw cursor')
  call assert_equal(l:window, win_getid(), 'directory lookup keeps the netrw window')
  call NewTab('empty_tab')
  call assert_equal(l:root . '/cwd', getcwd(0), 'new editing tab preserves cwd inside the browser workspace')
  tabclose!
  call NewTab('terminal')
  let l:terminal = bufnr('%')
  call assert_equal(l:root . '/browse', GetCurrentBufferDirectory(), 'terminal tab launches from the browsed directory')
  tabclose!
  execute 'bwipeout! ' . l:terminal

  " A netrw tree buffer's name need not track the current browsing directory.
  let b:netrw_curdir = l:root . '/cwd'
  call assert_equal(l:root . '/cwd', GetCurrentBufferDirectory(), 'netrw metadata takes priority over its buffer name')
  call writefile([''], l:root . '/cwd/Makefile')
  call assert_match('cd ' . escape(shellescape(l:root . '/cwd'), '\.^$~[]*') . s:build_prefix . 'make',
        \ CPPCompilation(), 'build discovery includes the current browsing directory')
  let b:netrw_curdir = l:root . '/missing'
  call assert_equal(getcwd(0), GetCurrentBufferDirectory(), 'invalid browser directory falls back to window cwd')
  unlet b:netrw_curdir
  call assert_equal(getcwd(0), GetCurrentBufferDirectory(), 'missing browser directory falls back to window cwd')
  let b:netrw_curdir = 'scp://example.invalid/project/'
  call assert_equal(getcwd(0), GetCurrentBufferDirectory(), 'remote browsing falls back to a local window directory')
  let b:netrw_curdir = l:root . '/browse'

  call plug#load('nerdtree')
  execute 'NERDTree ' . fnameescape(l:root . '/browse')
  call assert_equal('nerdtree', &filetype, 'fixture opens the installed NERDTree browser')
  call assert_equal(b:NERDTree.root.path.str(), GetCurrentBufferDirectory(), 'NERDTree uses its root directory')
  NERDTreeClose
  enew!
  execute 'file ' . fnameescape(l:root . '/browse')
  setlocal filetype=text
  call assert_equal(l:root . '/browse', GetCurrentBufferDirectory(), 'a directory-named buffer represents that directory')
endfunction

function! s:MultipleTerminals() abort
  enew!
  let l:source = win_getid()
  let l:first = term_start('/bin/sh', {'term_kill': 'term'})
  let l:second = term_start('/bin/sh', {'term_kill': 'term'})
  tabnew
  let l:other = term_start('/bin/sh', {'curwin': 1, 'term_kill': 'term'})
  let t:term_buf = l:other
  let l:other_win = win_getid()
  tabprevious
  call ToggleTerminal()
  call assert_equal(l:source, win_getid(), 'hiding multiple terminals returns to source')
  call assert_equal([], win_findbuf(l:first))
  call assert_equal([], win_findbuf(l:second))
  call assert_equal(l:second, t:term_buf, 'track newest terminal in this tab')
  call assert_equal([l:other_win], win_findbuf(l:other), 'other tab stays visible')
  call assert_equal(l:other, gettabvar(2, 'term_buf'), 'other tab retains ownership')
  call ToggleTerminal()
  call assert_equal(l:second, bufnr(), 'reopen the newest terminal')
endfunction

function! s:NativeHelpers() abort
  enew
  set gdefault
  setlocal expandtab tabstop=4
  call setline(1, ["a\r\rb\u200b\u200bc  \r", "\tprint('a\tb')  ", "plain\u200b"])
  call cursor(3, 3)
  call JumpToTerm(1)
  call feedkeys('', 'xt')
  call assert_equal([3, 3], [line('.'), col('.')], 'no terminal leaves the source cursor alone')
  call RetabAndDeleteTraillingUselessChars()
  call assert_equal(["a\r\rb\u200b\u200bc", "    print('a\tb')", 'plain'], getline(1, '$'),
        \ 'cleanup only changes indentation and trailing characters')
  setlocal filetype=markdown
  call setline(1, ['hard break  ', 'soft break ', '   ', "mixed\u200b ", "break  \r"])
  call RetabAndDeleteTraillingUselessChars()
  call assert_equal(['hard break  ', 'soft break', '', 'mixed', 'break  '], getline(1, '$'),
        \ 'clean mixed whitespace in one pass and keep Markdown hard breaks')

  enew!
  setlocal filetype=make noexpandtab tabstop=4
  let l:make = ['all:', '    ifeq (yes,yes)', "\t@echo ready", '    endif']
  call setline(1, l:make + ['    next:  '])
  call RetabAndDeleteTraillingUselessChars()
  call assert_equal(l:make + ['    next:'], getline(1, '$'), 'keep Make directives and targets out of recipes')

  enew!
  call setline(1, ['before', '', '  ', 'after'])
  let l:clipboard = &clipboard
  try
    set clipboard=
    call setreg('"', 'last yank')
    call DeleteBlankLine()
    call assert_equal(['before', 'after'], getline(1, '$'))
    call assert_equal('last yank', getreg('"'), 'deleting blank lines keeps the unnamed register')
  finally
    let &clipboard = l:clipboard
  endtry

  " Catch byte slicing and ignored line/block/exclusive selection modes.
  enew
  call setline(1, ['αβγ', 'abcde'])
  normal! v
  execute "normal! \<Esc>"
  call setpos("'<", [0, 1, 3, 0])
  call setpos("'>", [0, 1, 3, 0])
  set selection=inclusive
  call assert_equal('β', GetSelectedContent(), 'whole multibyte character')
  call setpos("'>", [0, 1, 5, 0])
  set selection=exclusive
  call assert_equal('β', GetSelectedContent(), 'exclusive character selection')
  normal! V
  execute "normal! \<Esc>"
  call setpos("'<", [0, 1, 3, 0])
  call setpos("'>", [0, 2, 2, 0])
  call assert_equal('αβγ abcde', GetSelectedContent(), 'complete linewise selection')
  call setline(1, ['abcde', 'ABCDE'])
  execute "normal! \<C-v>\<Esc>"
  call setpos("'<", [0, 1, 2, 0])
  call setpos("'>", [0, 2, 4, 0])
  set selection=inclusive
  call assert_equal('bcd BCD', GetSelectedContent(), 'rectangular selection')
  set selection=exclusive
  call assert_equal('bc BC', GetSelectedContent(), 'exclusive rectangular selection')
  set selection=inclusive

  " Catch directory shortcuts that compare roots rather than target paths.
  let l:root = s:fixtures . '/project | space'
  call mkdir(l:root . '/.git', 'p')
  call mkdir(l:root . '/src', 'p')
  call writefile(['print("test")'], l:root . '/src/main.py')
  execute 'edit! ' . fnameescape(l:root . '/src/main.py')
  execute 'lcd ' . fnameescape(l:root)
  call EnterIntoWorkspaceOrFilePath(0)
  call assert_equal(l:root . '/src', getcwd(), 'enter file directory inside same workspace')
  call EnterIntoWorkspaceOrFilePath()
  call assert_equal(l:root, getcwd(), 'enter workspace root from a subdirectory')
  " Workspace navigation must not overwrite Insert-mode redo.
  for l:mode in ['n', 'i', 't']
    call assert_match('EnterIntoWorkspaceOrFilePath()', maparg('<M-s>', l:mode),
          \ 'Alt-S enters the workspace in mode ' . l:mode)
  endfor
  call assert_equal('<C-O><C-R>', maparg('<M-r>', 'i'), 'Alt-R keeps Insert-mode redo')
  call EnterIntoWorkspaceOrFilePath(0)
  call feedkeys("\<M-s>", 'xt')
  call assert_equal(l:root, getcwd(), 'Alt-S actually enters the workspace')
  call NewTab('empty_tab')
  call assert_equal(l:root, getcwd(), 'empty tab preserves the previous cwd within the file workspace')
  call CloseAndBackTab()

  " A nearer marker wins even when a distant marker has higher priority.
  call writefile([''], l:root . '/src/.root')
  call assert_equal(l:root . '/src', WorkspaceRoot(l:root . '/src'),
        \ 'marker in the starting directory wins over parent Git root')
  call mkdir(l:root . '/src/nested', 'p')
  call assert_equal(l:root . '/src', WorkspaceRoot(l:root . '/src/nested'),
        \ 'nearest ancestor marker wins over parent Git root')
  call writefile(['gitdir: elsewhere'], l:root . '/src/.git')
  call assert_equal(l:root . '/src/.git', FindRootPatternPath(l:root . '/src/nested'),
        \ 'pattern order breaks ties in the nearest marked directory')
  call delete(l:root . '/src/.git')
  call delete(l:root . '/src/.root')
  " Workspace lookup uses the current window, including auxiliary buffers.
  let l:aux_root = s:fixtures . '/auxiliary'
  call mkdir(l:aux_root . '/.git', 'p')
  for l:filetype in ['help', 'VimspectorPrompt', 'vista', 'nerdtree', 'python']
    belowright new
    let &l:filetype = l:filetype
    if l:filetype ==# 'python'
      setlocal buftype=nofile
    endif
    let l:aux_win = win_getid()
    execute 'lcd ' . fnameescape(l:aux_root)
    call assert_equal(l:aux_root, WorkspaceRoot(), l:filetype . ' uses current workspace')
    call assert_equal(l:aux_win, win_getid(), l:filetype . ' keeps current focus')
    call win_execute(l:aux_win, 'close')
  endfor
  belowright split
  let l:ordinary_win = win_getid()
  call assert_equal(l:root, WorkspaceRoot())
  call assert_equal(l:ordinary_win, win_getid(), 'ordinary source split keeps focus')
  close
  execute 'lcd ' . fnameescape(s:repo)
endfunction

function! s:WorkspaceTransitions() abort
  let l:root = s:fixtures . '/transition'
  call mkdir(l:root . '/src/deep', 'p')
  call mkdir(l:root . '/.git', 'p')
  for l:mode in [0, 1]
    execute 'lcd ' . fnameescape(l:root . '/src/deep')
    call EnterIntoWorkspaceOrFilePathIfNotInWorkspace(l:mode, getcwd())
    call assert_equal(l:root . '/src/deep', getcwd(), 'equal paths preserve cwd')
    execute 'lcd ' . fnameescape(s:fixtures)
    call EnterIntoWorkspaceOrFilePathIfNotInWorkspace(l:mode, l:root . '/src')
    call assert_equal(l:mode ? l:root : l:root . '/src', getcwd(), 'different workspaces respect directory mode')
  endfor
  execute 'lcd ' . fnameescape(l:root . '/src/deep')
  call EnterIntoWorkspaceOrFilePathIfNotInWorkspace(1, getcwd())
  call writefile([''], l:root . '/src/.root')
  call EnterIntoWorkspaceOrFilePathIfNotInWorkspace(1, l:root)
  call assert_equal(l:root, getcwd(), 'new marker is discovered on the next call')
  let l:unmarked = tempname()
  call mkdir(l:unmarked, 'p')
  let l:root_patterns = g:root_patterns
  try
    " Ignore ambient ancestor markers such as /tmp/.git for this unmarked fixture.
    let g:root_patterns = ['.vimrc-test-root']
    execute 'lcd ' . fnameescape(l:unmarked)
    let l:output = execute('call EnterIntoWorkspaceOrFilePathIfNotInWorkspace(1, getcwd())')
    call assert_equal(2, len(split(trim(l:output), '\n')), 'preserve both missing-root diagnostics')
    call assert_equal(l:unmarked, getcwd())
  finally
    let g:root_patterns = l:root_patterns
    execute 'lcd ' . fnameescape(s:repo)
    call delete(l:unmarked, 'rf')
  endtry
endfunction

function! CaptureAsyncRun(opts) abort
  let g:build_command = a:opts.cmd
endfunction

function! s:AsyncRunPaths() abort
  " Keep the real Ex/AsyncRun parser; capture only its process-launch boundary.
  let g:asyncrun_mode = 10
  let g:asyncrun_hook = 'CaptureAsyncRun'
  let l:file = s:fixtures . "/main ' % # $ ( ) |.py"
  call writefile(['print("PATH PASS")'], l:file)
  execute 'edit ' . fnameescape(l:file)
  setlocal filetype=python
  call CompileAndExecute()
  let l:output = system(g:build_command)
  call assert_equal(0, v:shell_error, 'real AsyncRun handles special filenames')
  call assert_equal("PATH PASS\n", l:output)
  unlet g:asyncrun_mode g:asyncrun_hook
endfunction

function! s:InterpreterCommands() abort
  " Keep AsyncRun's parser; capture its process boundary without launching interpreters.
  let g:asyncrun_mode = 10
  let g:asyncrun_hook = 'CaptureAsyncRun'
  let l:ignorecase = &ignorecase
  try
    for [l:filetype, l:interpreter] in [
          \ ['python', 'python3'], ['sh', 'bash'], ['csh', 'csh'],
          \ ['perl', 'perl'], ['tcl', 'tclsh'], ['zsh', 'zsh']]
      let l:file = s:fixtures . "/script ' % # $ ( ) |." . l:filetype
      call writefile(['# interpreter fixture'], l:file)
      execute 'edit ' . fnameescape(l:file)
      let &l:filetype = l:filetype
      let g:build_command = ''
      call CompileAndExecute()
      call assert_equal('/usr/bin/env ' . l:interpreter . ' ' . shellescape(l:file),
            \ trim(g:build_command), l:filetype . ' keeps interpreter and quoted filename')
      let g:build_command = ''
      call CompileCommand()
      call assert_equal('', g:build_command, 'compile-only does not execute standalone ' . l:filetype)
    endfor

    for l:name in ['tool.xdc', 'tool.dofile', 'tool.tessent_startup', '.tessent_startup', '.dofile', '.xdc']
      let l:file = s:fixtures . '/' . l:name
      call writefile(['# tool-specific commands'], l:file)
      execute 'edit ' . fnameescape(l:file)
      setlocal filetype=tcl
      let g:build_command = ''
      call CompileAndExecute()
      call assert_equal('', g:build_command, 'do not run ' . l:name . ' with tclsh')
    endfor

    " Invoking Bash as sh enables POSIX mode and changes errexit in substitutions.
    let l:file = s:fixtures . '/bash-mode.sh'
    call writefile(['#!/usr/bin/env bash', 'set -e',
          \ 'result=$(false; printf "ok")', 'printf "%s\n" "$result"'], l:file)
    execute 'edit ' . fnameescape(l:file)
    setlocal filetype=sh
    call CompileAndExecute()
    let l:output = system(g:build_command)
    call assert_equal(0, v:shell_error, 'shell execution retains Bash semantics')
    call assert_equal("ok\n", l:output, 'Bash command substitution completes')

    " SCons exceptions apply to Python, while the original comparisons honor ignorecase.
    let l:root = s:fixtures . '/scons project'
    call mkdir(l:root . '/.git', 'p')
    call writefile(['# scons fixture'], l:root . '/SConstruct')
    for l:name in ['SConstruct', 'SConscript', 'sconstruct']
      let l:file = l:root . '/' . l:name
      call writefile(['# scons fixture'], l:file)
      execute 'edit ' . fnameescape(l:file)
      setlocal filetype=python
      set ignorecase
      let g:build_command = ''
      call s:CaptureBuild('CompileAndExecute')
      call assert_match(s:build_prefix . 'scons -j12', g:build_command, l:name . ' uses SCons')
      setlocal filetype=sh
      call s:CaptureBuild('CompileAndExecute')
      call assert_match(s:build_prefix . 'scons -j12', g:build_command,
            \ 'project build takes priority over another interpreter')
    endfor

    execute 'edit ' . fnameescape(s:fixtures . '/main.py')
    let &l:filetype = 'Python'
    for l:ignore in [0, 1]
      let &ignorecase = l:ignore
      let g:build_command = ''
      call CompileAndExecute()
      call assert_equal(l:ignore ? '/usr/bin/env python3 ' . shellescape(s:fixtures . '/main.py') : '',
            \ trim(g:build_command), 'filetype comparisons honor ignorecase')
    endfor
  finally
    let &ignorecase = l:ignorecase
    unlet g:asyncrun_mode g:asyncrun_hook
  endtry
endfunction

function! s:BuildRootFallback() abort
  let l:root = s:fixtures . '/unmarked [project]'
  call mkdir(l:root . '/src/deep', 'p')
  call writefile(['int main() {}'], l:root . '/src/deep/main.cpp')
  execute 'edit ' . fnameescape(l:root . '/src/deep/main.cpp')
  let l:patterns = g:root_patterns
  try
    " Ignore ambient .git and .root markers above the temporary directory.
    let g:root_patterns = ['.vimrc-test-root']
    for [l:file, l:tool] in [['CMakeLists.txt', 'cmake'], ['Makefile', 'make'],
          \ ['makefile', 'make'], ['GNUmakefile', 'make'], ['app.pro', 'qmake'], ['SConstruct', 'scons']]
      call writefile([], l:root . '/' . l:file)
      call assert_equal(l:root, WorkspaceRoot(), l:file . ' locates the parent project')
      let l:info = {}
      call assert_match(l:tool, CPPCompilation(l:info), l:file . ' selects the project build')
      call assert_equal([l:root, l:file], [get(l:info, 'root', ''), get(l:info, 'marker', '')],
            \ 'fallback identifies the build file that supplied the workspace')
      call delete(l:root . '/' . l:file)
    endfor
    call writefile([], l:root . '/CMakeLists.txt')
    call writefile([], l:root . '/src/Makefile')
    call assert_equal(l:root . '/src', WorkspaceRoot(), 'nearest build file wins without markers')
    call writefile([], l:root . '/.vimrc-test-root')
    call assert_equal(l:root, WorkspaceRoot(), 'explicit markers outrank closer build files')
    call assert_match('cmake --build', CPPCompilation())
    let g:root_patterns = ['SConstruct']
    call writefile([], l:root . '/SConstruct')
    call assert_match('cmake --build', CPPCompilation(), 'SConstruct as a marker keeps CMake priority')

    " The home directory is never searched as an ancestor, but can itself be built.
    let l:home = $HOME
    let l:sudo_user = getenv('SUDO_USER')
    try
      let $HOME = l:root . '/src'
      unlet $SUDO_USER
      call assert_equal($HOME . '/deep', WorkspaceRoot())
      execute 'edit ' . fnameescape($HOME . '/main.cpp')
      call assert_match(s:build_prefix . 'make -j12', CPPCompilation(), 'build in the current home directory')
    finally
      let $HOME = l:home
      call setenv('SUDO_USER', l:sudo_user)
    endtry
  finally
    let g:root_patterns = l:patterns
  endtry
endfunction

function! s:BuildToolFixture(dir, tool) abort
  let l:path = a:dir . '/' . a:tool
  call writefile(['#!/bin/sh', 'exit 1'], l:path)
  call setfperm(l:path, 'rwx------')
endfunction

" Only command capture gets stand-ins. Integration checks use the real PATH.
function! s:CaptureBuild(action) abort
  let l:bin = s:fixtures . '/build-tools'
  if !isdirectory(l:bin)
    call mkdir(l:bin)
    for l:tool in ['scons', 'make', 'g++', 'nvcc', 'iverilog', 'vvp']
      call s:BuildToolFixture(l:bin, l:tool)
    endfor
  endif
  let l:path = $PATH
  try
    let $PATH .= ':' . l:bin
    call call(a:action, [])
  finally
    let $PATH = l:path
  endtry
endfunction

function! s:MissingBuildTools() abort
  command! -bang -nargs=* AsyncRun let g:build_command = <q-args>
  let l:root = s:fixtures . '/missing tools'
  call mkdir(l:root . '/.git', 'p')
  call mkdir(l:root . '/bin')
  let l:path = $PATH
  try
    let $PATH = l:root . '/bin'
    for [l:name, l:ft, l:marker, l:tool] in [
          \ ['a.c', 'c', '', 'gcc'], ['a.cpp', 'cpp', '', 'g++'],
          \ ['a.cu', 'cuda', '', 'nvcc'], ['a.v', 'verilog', '', 'iverilog'],
          \ ['a.c', 'c', 'CMakeLists.txt', 'cmake'], ['a.c', 'c', 'Makefile', 'make'],
          \ ['a.c', 'c', 'SConstruct', 'scons'], ['a.c', 'c', 'app.pro', 'qmake']]
      call writefile([], l:root . '/' . l:name)
      execute 'edit! ' . fnameescape(l:root . '/' . l:name)
      let &l:filetype = l:ft
      if !empty(l:marker)
        call writefile([], l:root . '/' . l:marker)
      endif
      for l:action in ['CompileCommand', 'CompileAndExecute']
        let g:build_command = ''
        let l:message = execute('call ' . l:action . '()')
        call assert_equal('', g:build_command, l:action . ' skips missing ' . l:tool)
        call assert_match('Missing build tool: ' . l:tool, l:message)
      endfor
      if !empty(l:marker)
        call delete(l:root . '/' . l:marker)
      endif
    endfor
    call s:BuildToolFixture($PATH, 'qmake')
    call writefile([], l:root . '/app.pro')
    call assert_match('Missing build tool: make', execute('call CompileCommand()'))
    call delete(l:root . '/app.pro')
    call s:BuildToolFixture($PATH, 'iverilog')
    execute 'edit! ' . fnameescape(l:root . '/a.v')
    setlocal filetype=verilog
    let g:build_command = ''
    call CompileCommand()
    call assert_match('iverilog ', g:build_command, 'compile-only needs no simulator')
    let g:build_command = ''
    call assert_match('Missing build tool: vvp', execute('call CompileAndExecute()'))
    call assert_equal('', g:build_command)
    setlocal filetype=python
    call CompileAndExecute()
    call assert_match('/usr/bin/env python3', g:build_command, 'scripts require no compiler')
  finally
    let $PATH = l:path
  endtry
endfunction

function! s:BuildCommands() abort
  call s:MissingBuildTools()
  call s:BuildRootFallback()
  " Capture the external AsyncRun boundary instead of launching compilers.
  command! -bang -nargs=* AsyncRun let g:build_command = <q-args>
  let l:root = s:fixtures . '/build [one] project'
  call mkdir(l:root . '/.git', 'p')
  call mkdir(l:root . '/src', 'p')
  call writefile(['module main; endmodule'], l:root . '/src/main.v')
  execute 'edit ' . fnameescape(l:root . '/src/main.v')
  setlocal filetype=verilog
  let g:build_command = ''
  try
    call s:CaptureBuild('CompileCommand')
  catch
    call assert_report('compile-only Verilog: ' . v:exception)
  endtry
  if !empty(g:build_command)
    call assert_match('cd ' . escape(shellescape(l:root . '/src'), '\.^$~[]*') . ' && iverilog', g:build_command, 'valid Verilog command after cd')
    call assert_notmatch('&& vvp\|gtkwave', g:build_command, 'compile-only does not simulate or open waveforms')
    call assert_match('JumpToTerm(1)', g:build_command, 'compile-only terminal behavior')
  endif

  call writefile(['int main() { return 0; }'], l:root . '/src/main.cpp')
  execute 'edit ' . fnameescape(l:root . '/src/main.cpp')
  setlocal filetype=cpp
  for [l:marker, l:want] in [['CMakeLists.txt', 'cmake'], ['app.pro', 'qmake'], ['Makefile', 'make'], ['makefile', 'make'], ['GNUmakefile', 'make'], ['SConstruct', 'scons']]
    call writefile([''], l:root . '/' . l:marker)
    let l:info = {}
    let l:command = CPPCompilation(l:info)
    call assert_match('cd ' . escape(shellescape(l:root), '\.^$~[]*') . ' &&', l:command, 'quoted build root')
    call assert_match(l:want, l:command, l:marker . ' selects its build tool')
    call assert_equal(1, l:info.project, l:marker . ' selects project execution')
    call assert_equal([l:root, '.git'], [get(l:info, 'root', ''), get(l:info, 'marker', '')],
          \ 'the workspace marker is independent of the selected build file')
    if l:marker ==# 'CMakeLists.txt'
      call assert_match(s:build_prefix . 'cmake --build build --parallel 12', l:command,
            \ 'CMake delegates to its generator with optional Bear capture')
    elseif l:marker ==# 'app.pro'
      call assert_match('mkdir -p build && qmake -o build/Makefile', l:command, 'first Qt build')
    endif
    let l:path = $PATH
    try
      let g:build_jobs = 3
      let l:flag = l:want ==# 'cmake' ? '--parallel ' : '-j'
      call assert_true(stridx(CPPCompilation(), l:flag . '3') >= 0, l:marker . ' uses g:build_jobs')
      let g:build_jobs = 0
      call assert_true(stridx(CPPCompilation(), l:flag . '12') >= 0, 'invalid job count falls back to 12')
      let $PATH = l:root
      let l:plain = CPPCompilation()
      call assert_notmatch('bear --append', l:plain, l:marker . ' works without Bear')
      call assert_match(l:want, l:plain)
    finally
      unlet! g:build_jobs
      let $PATH = l:path
    endtry
    call delete(l:root . '/' . l:marker)
  endfor
  call writefile([''], l:root . '/Makefile')
  call writefile([''], l:root . '/src/CMakeLists.txt')
  call assert_match(s:build_prefix . 'make -j12', CPPCompilation(), 'root build wins over nested build')
  call delete(l:root . '/Makefile')
  call delete(l:root . '/src/CMakeLists.txt')
  " Parent build files still win over deeper files when the root has none.
  let l:deep = l:root . '/src/nested/deep'
  call mkdir(l:deep, 'p')
  call writefile(['int main() { return 0; }'], l:deep . '/main.cpp')
  execute 'edit ' . fnameescape(l:deep . '/main.cpp')
  call assert_equal(l:root, WorkspaceRoot(), 'deep source keeps its workspace root')
  call writefile([''], l:root . '/src/Makefile')
  call writefile([''], l:deep . '/CMakeLists.txt')
  call assert_match('cd ' . escape(shellescape(l:root . '/src'), '\.^$~[]*') . s:build_prefix . 'make -j12',
        \ CPPCompilation(), 'parent build wins over deeper CMake build')
  call delete(l:root . '/src/Makefile')
  call assert_match('cd ' . escape(shellescape(l:deep), '\.^$~[]*') . ' && cmake',
        \ CPPCompilation(), 'source directory is included in build discovery')
  call delete(l:deep . '/CMakeLists.txt')
  call writefile(['int main() { return 0; }'], l:root . '/src/main file.cpp')
  execute 'edit ' . fnameescape(l:root . '/src/main file.cpp')
  call assert_match("'main file.cpp' -o 'main file.exe'", CPPCompilation(), 'quoted single-file compiler arguments')
  call s:CaptureBuild('CompileAndExecute')
  call assert_match("&& '\./main file.exe'", g:build_command, 'quoted compiled-program invocation')
  for [l:filetype, l:extension, l:want] in [
        \ ['c', 'c', 'gcc -fsanitize=address,undefined,leak -g -pedantic-errors'
        \ . " -Wall -Wextra -Wconversion -Wsign-conversion -Wshadow 'main file.c' -o 'main file.exe'"],
        \ ['cuda', 'cu', "nvcc -g 'main file.cu' -o 'main file.exe'"],
        \ ['verilog', 'v', "iverilog './main file.v' './main.v' -o 'main file.out'"]]
    let l:file = l:root . '/src/main file.' . l:extension
    call writefile([''], l:file)
    execute 'edit ' . fnameescape(l:file)
    let &l:filetype = l:filetype
    call assert_equal(' cd ' . shellescape(l:root . '/src') . ' && ' . l:want,
          \ CPPCompilation(), l:filetype . ' keeps its compiler and quoted output')
    if l:filetype ==# 'cuda'
      let g:build_command = ''
      call s:CaptureBuild('CompileCommand')
      call assert_match("nvcc -g 'main file.cu' -o 'main file.exe'", g:build_command,
            \ 'compile-only submits the standalone CUDA command')
      call assert_match('JumpToTerm(1)', g:build_command, 'CUDA compile-only terminal behavior')
      call assert_notmatch("&& '\./main file.exe'", g:build_command, 'compile-only does not run CUDA output')
    endif
  endfor
endfunction

function! s:ProjectBuildsForAllFiletypes() abort
  command! -bang -nargs=* AsyncRun let g:build_command = <q-args>
  command! -nargs=* CocCommand let g:preview_command = <q-args>
  let l:root = s:fixtures . '/all filetypes project'
  call mkdir(l:root . '/.git', 'p')
  call mkdir(l:root . '/src', 'p')
  call writefile([''], l:root . '/Makefile')
  for l:name in ['test.zsh', 'tool.xdc', 'tool.dofile', '.tessent_startup']
    execute 'edit ' . fnameescape(l:root . '/src/' . l:name)
    let &l:filetype = l:name ==# 'test.zsh' ? 'zsh' : 'tcl'
    let g:build_command = ''
    call s:CaptureBuild('CompileAndExecute')
    call assert_match(s:build_prefix . 'make -j12', g:build_command, l:name . ' keeps the project build')
  endfor
  call writefile(['source'], l:root . '/src/main.txt')
  execute 'edit ' . fnameescape(l:root . '/src/main.txt')
  for l:filetype in ['python', 'sh', 'csh', 'perl', 'tcl', 'markdown', 'verilog', 'systemverilog', 'text', 'make', 'cpp', 'cuda']
    let &l:filetype = l:filetype
    for l:function in ['CompileCommand', 'CompileAndExecute']
      let g:preview_command = ''
      let g:build_command = ''
      try
        call s:CaptureBuild(l:function)
      catch
        call assert_report(l:function . ' for ' . l:filetype . ': ' . v:exception)
      endtry
      if l:filetype ==# 'markdown' && l:function ==# 'CompileCommand'
        call assert_equal('markdown-preview-enhanced.openPreview', g:preview_command, 'preview project Markdown')
        call assert_equal('', g:build_command, 'Markdown preview skips the project build')
        continue
      endif
      call assert_equal('', g:preview_command, 'project build skips preview')
      call assert_match('cd ' . escape(shellescape(l:root), '\.^$~[]*') . s:build_prefix . 'make -j12',
            \ g:build_command, l:function . ' prefers the project for ' . l:filetype)
      call assert_notmatch('/usr/bin/env\|iverilog\|gtkwave', g:build_command,
            \ 'project build bypasses standalone handling: ' . l:filetype)
      if l:function ==# 'CompileCommand'
        call assert_notmatch(' && if ', g:build_command, 'compile-only omits executable launch')
      else
        call assert_match(' && if ', g:build_command, 'compile-and-run includes executable launch')
      endif
    endfor
  endfor

  " Auxiliary classification wins even when its filetype has a standalone command.
  setlocal filetype=text
  let l:source = win_getid()
  belowright new
  setlocal buftype=nofile filetype=python
  let l:auxiliary = win_getid()
  for l:function in ['CompileCommand', 'CompileAndExecute']
    call win_gotoid(l:auxiliary)
    let g:build_command = ''
    call s:CaptureBuild(l:function)
    call assert_equal(l:source, win_getid(), l:function . ' redirects to the source window')
    call assert_match(s:build_prefix . 'make -j12', g:build_command, 'auxiliary buffer uses source project')
  endfor
  call win_gotoid(l:auxiliary)
  close!
  setlocal filetype=vim
  let g:build_command = ''
  call CompileCommand()
  call assert_equal('', g:build_command, 'Vim compile-only is exempt from project dispatch')
  let g:compile_vim_reloaded = 0
  augroup VimrcCompileTest_Group
    autocmd!
    autocmd SourceCmd */.vim/vimrc let g:compile_vim_reloaded = 1
  augroup END
  try
    call CompileAndExecute()
    call assert_equal(1, g:compile_vim_reloaded, 'Vim compile-and-run retains its configuration reload')
    call assert_equal('', g:build_command, 'Vim reload bypasses the project build')
  finally
    autocmd! VimrcCompileTest_Group
  endtry
  call delete(l:root . '/Makefile')
  setlocal filetype=markdown
  for l:function in ['CompileCommand', 'CompileAndExecute']
    let g:preview_command = ''
    let g:build_command = ''
    call call(function(l:function), [])
    call assert_equal('markdown-preview-enhanced.openPreview', g:preview_command, l:function)
    call assert_equal('', g:build_command, 'standalone Markdown skips build')
  endfor
  call assert_match('CompileAndExecute()', maparg(',<F2>', 'n'))
  call assert_true(exists('*CompileAndExecute'))
  call assert_false(exists('*CompileAndExcute'), 'remove the misspelled alias')
endfunction

function! s:BuildRoutingIgnoresFilenames() abort
  " Keep real AsyncRun parsing, replacing only the external compiler process.
  command! -bang -nargs=+ -range=0 -complete=file AsyncRun
        \ call asyncrun#run('<bang>', '', <q-args>, <count>, <line1>, <line2>)
  let g:asyncrun_mode = 10
  let g:asyncrun_hook = 'CaptureAsyncRun'
  let l:saved_path = $PATH
  let l:bin = s:fixtures . '/routing-bin'
  call mkdir(l:bin)
  call writefile(['#!/bin/sh', 'printf "#!/bin/sh\necho NEW_PROGRAM\n" > main.exe',
        \ 'chmod +x main.exe'], l:bin . '/gcc')
  call setfperm(l:bin . '/gcc', 'rwx------')
  let $PATH = l:bin . ':' . $PATH
  try
    " The second path also defeats searching for a longer command substring.
    for l:name in ['bear-project', 'project && bear --append -- make']
      let l:root = s:fixtures . '/' . l:name
      call mkdir(l:root . '/.git', 'p')
      call mkdir(l:root . '/build')
      call writefile(['int main(void) { return 0; }'], l:root . '/main.c')
      call writefile(['#!/bin/sh', 'echo STALE_PROGRAM'], l:root . '/build/main.exe')
      call setfperm(l:root . '/build/main.exe', 'rwx------')
      execute 'edit ' . fnameescape(l:root . '/main.c')
      setlocal filetype=c
      call CompileAndExecute()
      let l:output = system(g:build_command)
      call assert_equal(0, v:shell_error, 'successful compiler fixture')
      call assert_equal("NEW_PROGRAM\n", l:output, 'run the new single-file executable: ' . l:name)
      call writefile([''], l:root . '/main.h')
      execute 'edit ' . fnameescape(l:root . '/main.h')
      setlocal filetype=c
      let g:build_command = ''
      call CompileCommand()
      call assert_equal('', g:build_command, 'a path containing bear must not enable standalone header compilation')
      call writefile([''], l:root . '/kernel.cuh')
      execute 'edit ' . fnameescape(l:root . '/kernel.cuh')
      setlocal filetype=cuda
      for l:action in ['CompileCommand', 'CompileAndExecute']
        let g:build_command = ''
        call call(function(l:action), [])
        call assert_equal('', g:build_command, l:action . ' skips standalone CUDA headers')
      endfor
      call writefile([''], l:root . '/Makefile')
      call s:CaptureBuild('CompileCommand')
      call assert_match(s:build_prefix . 'make -j12', g:build_command, 'CUDA headers still build the project')
      execute 'edit ' . fnameescape(l:root . '/main.h')
      setlocal filetype=c
      let g:build_command = ''
      call s:CaptureBuild('CompileCommand')
      call assert_match(s:build_prefix . 'make -j12', g:build_command,
            \ 'a real project build still compiles from a header')
    endfor
  finally
    let $PATH = l:saved_path
    unlet g:asyncrun_mode g:asyncrun_hook
  endtry
endfunction

function! s:ProjectExecutableLocations() abort
  " Run the generated shell branch: catch missing locations, quoting and .exe precedence.
  command! -bang -nargs=* AsyncRun let g:build_command = <q-args>
  let l:root = s:fixtures . '/run [one] project'
  call mkdir(l:root . '/.git', 'p')
  call mkdir(l:root . '/build', 'p')
  call mkdir(l:root . '/src', 'p')
  call writefile([''], l:root . '/Makefile')
  call writefile(['int main(void) { return 0; }'], l:root . '/src/main file.c')
  execute 'edit ' . fnameescape(l:root . '/src/main file.c')
  call s:CaptureBuild('CompileAndExecute')
  let l:run = strpart(g:build_command, stridx(g:build_command, ' && if ') + 4)
  let l:shells = ['/bin/sh'] + (executable('zsh') ? [exepath('zsh')] : [])
  for l:location in ['build/', '', 'src/']
    let l:native = l:root . '/' . l:location . 'main file'
    call writefile(['#!/bin/sh', 'echo NATIVE_PROGRAM'], l:native)
    call setfperm(l:native, 'rwx------')
    for l:exe in [0, 1]
      if l:exe
        call writefile(['#!/bin/sh', 'echo EXE_PROGRAM'], l:root . '/main file.exe')
        call setfperm(l:root . '/main file.exe', 'rwx------')
      endif
      for l:shell in l:shells
        let l:output = system(shellescape(l:shell) . ' -c '
              \ . shellescape('cd ' . shellescape(l:root) . ' && ' . l:run))
        call assert_equal(0, v:shell_error, l:location . ' execution with ' . l:shell)
        call assert_equal(l:exe ? "EXE_PROGRAM\n" : "NATIVE_PROGRAM\n", l:output,
              \ 'named .exe priority and extensionless fallback: ' . l:location)
      endfor
    endfor
    call delete(l:native)
    call delete(l:root . '/main file.exe')
  endfor
  let l:output = system('cd ' . shellescape(l:root) . ' && ' . l:run)
  call assert_equal(0, v:shell_error, 'successful project without a generated executable does not fail')
  call assert_equal('', l:output, 'no executable means no launch')
  for l:shell in l:shells
    let l:cmd = shellescape(l:shell) . ' -c ' . shellescape('cd ' . shellescape(l:root) . ' && ' . l:run)
    let l:blocked = l:root . '/build/main file.exe'
    let l:native = l:root . '/build/main file'
    let l:other = l:root . '/src/other name.exe'
    call writefile(['not executable'], l:blocked)
    call writefile(['#!/bin/sh', 'echo NATIVE'], l:native)
    call setfperm(l:native, 'rwx------')
    call assert_equal("NATIVE\n", system(l:cmd), 'skip non-executable .exe: ' . l:shell)
    call delete(l:native)
    call writefile(['#!/bin/sh', 'echo "OTHER $#"', 'exit 17'], l:other)
    call setfperm(l:other, 'rwx------')
    let l:output = system(l:cmd)
    call assert_equal(17, v:shell_error, 'fallback preserves status')
    call assert_equal("OTHER 0\n", l:output, 'unique fallback receives no arguments')
    call delete(l:blocked)
    call writefile(['#!/bin/sh', 'echo WRONG'], l:root . '/build/other.exe')
    call setfperm(l:root . '/build/other.exe', 'rwx------')
    call assert_equal('', system(l:cmd), 'ambiguous across directories: ' . l:shell)
    call rename(l:root . '/build/other.exe', l:root . '/src/second.exe')
    call assert_equal('', system(l:cmd), 'two executables in one directory: ' . l:shell)
    call delete(l:root . '/src/second.exe')
    call delete(l:other)
  endfor
  call writefile(['#!/bin/sh', 'echo UNIQUE'], l:root . '/another.exe')
  call setfperm(l:root . '/another.exe', 'rwx------')
  execute 'edit ' . fnameescape(l:root . '/Makefile')
  call s:CaptureBuild('CompileAndExecute')
  let l:run = strpart(g:build_command, stridx(g:build_command, ' && if ') + 4)
  call assert_equal("UNIQUE\n", system('cd ' . shellescape(l:root) . ' && ' . l:run),
        \ 'shared project and source directory counts only once')
  call assert_equal(-1, stridx(l:run, l:root), 'do not probe the project directory twice')

  call rename(l:root . '/Makefile', l:root . '/src/Makefile')
  call mkdir(l:root . '/src/build')
  for l:dir in [l:root . '/src', l:root . '/src/build']
    execute 'edit ' . fnameescape(l:dir . '/main file.c')
    call s:CaptureBuild('CompileAndExecute')
    let l:run = strpart(g:build_command, stridx(g:build_command, ' && if ') + 4)
    call assert_equal(-1, stridx(l:run, l:dir), 'skip duplicate probes under nested Makefile: ' . l:dir)
  endfor
endfunction

function! s:ProjectBuilds() abort
  " Catch generator mismatches and skipped GNUmakefiles with real builds and LSP databases.
  for l:tool in ['cmake', 'make', 'gcc']
    if !executable(l:tool)
      call writefile(['SKIP: project integration builds require ' . l:tool], '/dev/stdout')
      return
    endif
  endfor
  for l:generator in ['Ninja', 'Unix Makefiles', 'GNUmakefile']
    if l:generator ==# 'Ninja' && !executable('ninja')
      call writefile(['SKIP: Ninja generator unavailable'], '/dev/stdout')
      continue
    endif
    let l:root = s:fixtures . '/project ' . l:generator
    call mkdir(l:root . '/.git', 'p')
    call writefile(['#ifndef PROJECT_BUILD', '#error Missing project flags', '#endif',
          \ 'int main(void) { return 0; }'], l:root . '/main.c')
    if l:generator ==# 'GNUmakefile'
      call writefile(['all:', "\tgcc -DPROJECT_BUILD main.c -o main.exe"], l:root . '/GNUmakefile')
    else
      call writefile(['cmake_minimum_required(VERSION 3.16)', 'project(Audit C)',
            \ 'add_executable(main main.c)', 'target_compile_definitions(main PRIVATE PROJECT_BUILD)'],
            \ l:root . '/CMakeLists.txt')
    endif
    execute 'edit ' . fnameescape(l:root . '/main.c')
    let l:command = CPPCompilation()
    if l:generator !=# 'GNUmakefile'
      " Set the generator only for this subprocess; leave the test environment intact.
      let l:command = 'export CMAKE_GENERATOR=' . shellescape(l:generator) . '; ' . l:command
    endif
    let l:output = system(l:command)
    call assert_equal(0, v:shell_error, l:generator . ' builds with project flags: ' . l:output)
    " Execute the real run branch after the build, including extensionless CMake outputs.
    command! -bang -nargs=* AsyncRun let g:build_command = <q-args>
    call CompileAndExecute()
    let l:run = strpart(g:build_command, stridx(g:build_command, ' && if ') + 4)
    let l:output = system('cd ' . shellescape(l:root) . ' && ' . l:run)
    call assert_equal(0, v:shell_error, l:generator . ' executes the built program: ' . l:output)
    if !executable('bear')
      continue
    endif
    let l:database = l:root . '/compile_commands.json'
    call assert_true(filereadable(l:database), l:generator . ' creates the LSP database at the root')
    if filereadable(l:database)
      let l:entries = json_decode(join(readfile(l:database), "\n"))
      call assert_false(empty(filter(l:entries,
            \ {_, entry -> fnamemodify(entry.file, ':t') ==# 'main.c'})),
            \ l:generator . ' records the source compilation')
    endif
  endfor
endfunction

function! s:SystemVerilogBuild() abort
  command! -bang -nargs=* AsyncRun let g:build_command = <q-args>
  let l:root = s:fixtures . '/systemverilog [one] project'
  call mkdir(l:root . '/.git', 'p')
  for [l:ext, l:ft] in [['v', 'verilog'], ['sv', 'systemverilog']]
    let l:header = l:root . '/only.' . l:ext . 'h'
    call writefile(['// header'], l:header)
    execute 'edit! ' . fnameescape(l:header)
    let &l:filetype = l:ft
    let g:build_command = ''
    call CompileCommand()
    call assert_equal('', g:build_command, l:ext . ' header alone has no compile inputs')
    call CompileAndExecute()
    call assert_equal('', g:build_command, l:ext . ' header alone cannot simulate')
    execute 'edit ' . fnameescape(l:root . '/first.' . l:ext)
    let &l:filetype = l:ft
    call setline(1, 'module first; endmodule')
    let g:build_command = ''
    call s:CaptureBuild('CompileCommand')
    call assert_match('iverilog ', g:build_command, 'first unsaved .' . l:ext . ' can compile')
  endfor
  bwipeout!
  let l:hidden = l:root . '/.active file.v'
  call writefile(['module hidden; initial $display("HIDDEN"); endmodule'], l:hidden)
  call writefile(['module visible; endmodule'], l:root . '/visible.v')
  execute 'edit ' . fnameescape(l:hidden)
  let l:command = CPPCompilation()
  call assert_match("iverilog './visible.v' './.active file.v' -o ", l:command)
  if executable('iverilog') && executable('vvp')
    call assert_equal("HIDDEN\n", system(l:command . " && vvp './.active file.out'"),
          \ 'the active hidden source participates in a plain Verilog build')
  endif
  call delete(l:root . '/visible.v')
  let l:source = l:root . '/top file.sv'
  call writefile(['module top;', 'initial begin',
        \ 'string message;', 'message = "SV PASS";', '$display("%s", message);',
        \ 'end', 'endmodule'], l:source)
  execute 'edit ' . fnameescape(l:source)
  setlocal filetype=systemverilog
  for l:mixed in [0, 1]
    if l:mixed
      call writefile(['module helper;', 'initial $display("V PASS");', 'endmodule'],
            \ l:root . '/helper file.v')
    endif
    let l:command = CPPCompilation()
    call assert_match('iverilog -g2012 ', l:command, 'enable SystemVerilog syntax')
    call assert_true(stridx(l:command, shellescape('./top file.sv', 1)) >= 0,
          \ 'compile the SystemVerilog source with its spaced filename')
    let g:build_command = ''
    call s:CaptureBuild('CompileCommand')
    call assert_match('iverilog -g2012 ', g:build_command, 'compile shortcut runs SystemVerilog')
    call assert_match('JumpToTerm(1)', g:build_command, 'compile shortcut keeps terminal behavior')
    call assert_notmatch('&& vvp\|gtkwave', g:build_command, 'SystemVerilog compile-only does not simulate')
    let g:build_command = ''
    call s:CaptureBuild('CompileAndExecute')
    call assert_match('iverilog -g2012 ', g:build_command, 'run shortcut runs SystemVerilog')
    call assert_match('&& vvp', g:build_command, 'run shortcut simulates after compiling')
    call assert_match("gtkwave 'top file.vcd'", g:build_command, 'run shortcut opens its waveform')
    if executable('iverilog') && executable('vvp')
      let l:output = system(l:command . ' && vvp ' . shellescape(l:root . '/top file.out'))
      call assert_equal(0, v:shell_error, 'compile and run SystemVerilog: ' . l:output)
      call assert_equal(l:mixed ? ['SV PASS', 'V PASS'] : ['SV PASS'],
            \ sort(split(l:output, "\n")), 'SV-only and mixed-language sources run')
    endif
  endfor
  execute 'edit ' . fnameescape(l:root . '/helper file.v')
  setlocal filetype=verilog
  call s:CaptureBuild('CompileAndExecute')
  let l:cmd = strpart(g:build_command, stridx(g:build_command, ' cd '))
  call assert_match('iverilog -g2012 ', l:cmd, 'Verilog sees adjacent SystemVerilog')
  if executable('iverilog') && executable('vvp')
    let l:bin = l:root . '/bin'
    call mkdir(l:bin)
    call writefile(['#!/bin/sh', 'echo "VIEW $1"'], l:bin . '/gtkwave')
    call setfperm(l:bin . '/gtkwave', 'rwx------')
    let l:cmd = 'export PATH=' . shellescape(l:bin) . ':$PATH; ' . l:cmd
    let l:out = system(l:cmd)
    call assert_equal(0, v:shell_error, l:out)
    call assert_equal(['SV PASS', 'V PASS'], sort(split(l:out, "\n")), 'no VCD skips viewer')
    call writefile(['waveform'], l:root . '/helper file.vcd')
    call assert_match('VIEW helper file.vcd', system(l:cmd))
    let l:viewer = strpart(l:cmd, stridx(l:cmd, "&& vvp"))
    let l:viewer = strpart(l:viewer, stridx(l:viewer, ' && ') + 4)
    let l:out = system('cd ' . shellescape(l:root) . ' && PATH=/nonexistent; ' . l:viewer)
    call assert_equal(0, v:shell_error, 'missing viewer does not fail simulation: ' . l:out)
  endif
  " Headers contain module-local statements and are only valid through an include.
  for l:ext in ['vh', 'svh']
    let l:header = l:root . '/logic.' . l:ext
    call writefile(['assign y = a;'], l:header)
    call writefile(['module inc(input a, output y);', '`include "logic.' . l:ext . '"',
          \ 'endmodule'], l:root . '/include.sv')
    execute 'edit ' . fnameescape(l:header)
    let &l:filetype = l:ext ==# 'vh' ? 'verilog' : 'systemverilog'
    let l:cmd = CPPCompilation()
    call assert_equal(-1, stridx(l:cmd, 'logic.' . l:ext), 'never compile a .' . l:ext . ' header separately')
    if executable('iverilog')
      let l:output = system(l:cmd)
      call assert_equal(0, v:shell_error, 'build from .' . l:ext . ' buffer: ' . l:output)
    endif
  endfor
  " AsyncRun saves the buffer after CPPCompilation() constructs its command.
  let l:unsaved = l:root . '/new file.sv'
  execute 'edit ' . fnameescape(l:unsaved)
  call setline(1, ['module unsaved;', 'initial $display("NEW PASS");', 'endmodule'])
  let l:command = CPPCompilation()
  call assert_true(stridx(l:command, shellescape('./new file.sv', 1)) >= 0,
        \ 'include the new source before AsyncRun saves it')
  write
  if executable('iverilog') && executable('vvp')
    let l:output = system(l:command . ' && vvp ' . shellescape(l:root . '/new file.out'))
    call assert_equal(0, v:shell_error, 'compile the newly saved source: ' . l:output)
    call assert_equal(['NEW PASS', 'SV PASS', 'V PASS'], sort(split(l:output, "\n")))
  endif
endfunction

try
  for s:check in ['TerminalStartup', 'TerminalTabs', 'TerminalTabMappings', 'SoleTerminalWindow', 'MultipleTerminals', 'QuitPreservesSource', 'CancelledQuit', 'DebuggerCommands', 'DebuggerLaunch', 'DebuggerLayout', 'DebuggerWindowClosing', 'LazyPlugins', 'CheatsheetCategories', 'CheatsheetSearch', 'CheatsheetWidths', 'CodeBlockNames', 'CodeBlockFiletypes', 'CodeBlockDeclarations', 'WindowDirectoryContext', 'BufferDirectoryTypes', 'NativeHelpers', 'WorkspaceTransitions', 'AsyncRunPaths', 'InterpreterCommands', 'BuildCommands', 'ProjectBuildsForAllFiletypes', 'BuildRoutingIgnoresFilenames', 'ProjectExecutableLocations', 'ProjectBuilds', 'SystemVerilogBuild']
    try
      call call(function('s:' . s:check), [])
    catch
      call assert_report(s:check . ': ' . v:exception . ' at ' . v:throwpoint)
    finally
      silent! tabonly!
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
call writefile(['PASS: Vimrc terminals, quitting, debugger, plugins, selections, directories and builds'], '/dev/stdout')
qa!
