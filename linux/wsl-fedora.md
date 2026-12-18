sudo dnf install -y git zsh wget
# also for sudo su
git config --global user.name "Huaxiao Liang"
git config --global user.email "1184903633@qq.com"
git config --global alias.logline "log --graph --abbrev-commit"
git config --global core.editor gvim
git config --global protocol.https.allow always
git config --global push.default "current"
# git config --global url."https://githubfast.com/".insteadOf "https://github.com/"
wget https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh
sh install.sh
bash -c "$(curl --fail --show-error --silent --location https://raw.githubusercontent.com/zdharma-continuum/zinit/HEAD/scripts/install.sh)"
mkdir ~/.config/nvim -p
sh -c 'curl -fLo "${XDG_DATA_HOME:-$HOME/.local/share}"/nvim/site/autoload/plug.vim --create-dirs \
       https://raw.githubusercontent.com/junegunn/vim-plug/master/plug.vim'
curl -fLo ~/.vim/autoload/plug.vim --create-dirs \
    https://raw.githubusercontent.com/junegunn/vim-plug/master/plug.vim
echo 'E:\\Users\11849\Downloads\wsl_shared_folder /home/banana/wsl_shared_folder drvfs defaults,uid=1000,gid=1000,metadata 0 0' | sudo tee -a /etc/fstab > /dev/null

# reboot
sudo shutdown -h now
ln -s ~/wsl_shared_folder/cpp_workspace ~
ln -s ~/wsl_shared_folder/from_gcc_to_cpp ~
ln -s ~/wsl_shared_folder/ubuntu18_zsh_configure ~
ln -s ~/wsl_shared_folder/configuration_file ~
ln -s ~/wsl_shared_folder/oasys_rtl_qs_ekit ~
ln -s ~/wsl_shared_folder/PDK/NangateOpenCellLibrary_45nm ~
ln -s ~/wsl_shared_folder/PDK/tsmc28_pdk ~
cp ~/wsl_shared_folder/.ssh -r ~
[ -d ~/configuration_file/terminal-backup ] && \
cp -af ~/configuration_file/terminal-backup/terminator ~/.config/ && \
cp -af ~/configuration_file/terminal-backup/konsolerc ~/.config/ && \
cp -af ~/configuration_file/terminal-backup/konsole ~/.local/share/
chmod 700 /home/banana/.ssh && \
chmod 600 /home/banana/.ssh/id_rsa 2>/dev/null || true && \
chmod 644 /home/banana/.ssh/id_rsa.pub 2>/dev/null || true && \
chmod 600 /home/banana/.ssh/config 2>/dev/null || true && \
chmod 600 /home/banana/.ssh/authorized_keys 2>/dev/null || true

# ==================== 第三阶段：字体安装 ====================
sudo dnf install -y @development-tools
sudo dnf install -y make cmake valgrind gcc g++ llvm clang clangd clang-tools-extra autoconf help2man
sudo dnf install -y --skip-unavailable \
    cppcheck \
    clang-analyzer \
    libasan \
    libubsan \
    liblsan
sudo dnf install -y glibc-static libstdc++-static
sudo dnf install -y npm nodejs bear git sqlite yarn neovim vim vim-X11
sudo dnf install -y python3 python3-pip perl flex duf pipx java python3-setuptools python3-pybind11
sudo dnf install -y p7zip p7zip-plugins 7zip-standalone-all
sudo dnf install -y ShellCheck cargo gem ruby-devel
sudo dnf install -y boost-devel tcl-devel xauth
sudo dnf install -y fd-find zoxide ripgrep bat hyperfine httpie procs
sudo dnf install -y libX11-devel libXext-devel libXrandr-devel libXcursor-devel libXinerama-devel libXi-devel libXtst-devel libxkbcommon-x11-devel libxcb-devel xcb-util-cursor-devel
sudo dnf install -y gstreamer1-plugins-base-devel gstreamer1-devel xcb-util-wm xcb-util-keysyms
sudo dnf install -y zlib-devel libpng-devel libjpeg-devel libsecret-devel
sudo dnf install -y wayland-devel libxkbcommon-devel openssl-devel mesa-libGL-devel
sudo dnf install -y kernel-headers kernel-devel
sudo dnf install -y kmodtool akmods mokutil openssl dkms
sudo dnf --enablerepo='*debug*' install -y libatomic-debuginfo libstdc++-debuginfo glibc-debuginfo libgcc-debuginfo gdb gcc g++ make cmake valgrind gcc g++ llvm clang clangd clang-tools-extra autoconf
# sudo dnf provides */xxx.so
sudo dnf install -y python3-devel libxml2-devel libxslt-devel

cp /home/banana/configuration_file/.gdbinit ~
cp /home/banana/configuration_file/coc-settings.json ~/.vim
cp /home/banana/configuration_file/.vimrc ~
cp /home/banana/configuration_file/.c_cpp ~/.vim -r
cp /home/banana/configuration_file/.zshrc ~
cp /home/banana/configuration_file/ys_modified.zsh-theme ~/.oh-my-zsh/custom
cp /home/banana/configuration_file/init.vim ~/.config/nvim
cp /home/banana/configuration_file/.tessent_startup ~
source ~/.zshrc
install_font_all
sudo mkdir -p /usr/share/fonts/win11
sudo ln -sf /mnt/c/Windows/Fonts/* /usr/share/fonts/win11/ 2>/dev/null || true
sudo fc-cache -fv

python3 -m pip config set global.index-url https://mirrors.tuna.tsinghua.edu.cn/pypi/web/simple
python3 -m pip uninstall -y cmake-language-server cmakelang pyright pylint tclint vim-vint \
    scons yapf autopep8 black you-get cppman fonttools sphinx sphinx-rtd-theme
python3 -m pip install --user ipdb pysnooper neovim ply pyverilog ijson cryptography pygments
pipx install cmake-language-server cmakelang
pipx install pyright
pipx install pylint
pipx install tclint
pipx install vim-vint
pipx install scons
pipx install pylint
pipx install yapf
pipx install autopep8
pipx install black
pipx install you-get
pipx install cppman
pipx install fonttools
pipx install sphinx
pipx inject sphinx sphinx-rtd-theme      # ← theme must live in sphinx's own venv
cargo install du-dust bottom cargo-cache asm-lsp eza ltop --locked

# also for root
yarn config set registry https://registry.npmmirror.com/ --global  && \
yarn config set sass_binary_site https://cdn.npmmirror.com/binaries/node-sass --global  && \
yarn config set electron_mirror https://registry.npmmirror.com/binary.html?path=electron/ --global  && \
yarn config set puppeteer_download_host https://registry.npmmirror.com/binary.html --global  && \
yarn config set chromedriver_cdnurl https://cdn.npmmirror.com/binaries/chromedriver --global  && \
yarn config set operadriver_cdnurl https://cdn.npmmirror.com/binaries/operadriver --global  && \
yarn config set phantomjs_cdnurl https://cdn.npmmirror.com/binaries/phantomjs --global  && \
yarn config set selenium_cdnurl https://cdn.npmmirror.com/binaries/selenium --global  && \
yarn config set node_inspector_cdnurl https://cdn.npmmirror.com/binaries/node-inspector --global

npm config set coc.nvim:registry https://registry.npmmirror.com
npm config set registry https://registry.npmmirror.com/ && \
npm cache clean --force
sudo npm config set coc.nvim:registry https://registry.npmmirror.com
sudo npm config set registry https://registry.npmmirror.com/ && \
sudo npm cache clean --force
sudo npm install -g neovim
gem install neovim --bindir=$HOME/.local/bin

# cd ~/wsl_shared_folder/fedora_pack
# wget https://mirrors.tuna.tsinghua.edu.cn/gnu/bison/bison-3.3.tar.gz
# x bison-3.3.tar.gz
# rm bison-3.3.tar.gz
# cd bison-3.3
# ./configure
# make
# sudo make install

sudo dnf install -y perl-AnyEvent perl-Data-Dump perl-JSON perl-Moose perl-PadWalker perl-Scalar-List-Utils
sudo dnf install -y perl-App-cpanminus perl-Coro perl-AnyEvent perl-Class-Refresh perl-YAML perl-Data-Dump
sudo dnf install -y perl-IO-AIO perl-JSON perl-Mo-Moose perl-PadWalker perl-Scalar-List-Utils perl-CPAN-DistnameInfo
sudo dnf install -y perl-CPAN perl-Spreadsheet-ParseExcel perl-Spreadsheet-WriteExcel perl-Spreadsheet-XLSX
sudo dnf install -y perl-LWP-Protocol-https perl-Path-Tiny perl-IO-Async perl-Module-Build perl-Module-Build-XSUtil
sudo dnf install -y perl-Module-Build-Tiny perl-ExtUtils-Config perl-ExtUtils-Install perl-ExtUtils-Helpers
sudo dnf install -y perl-Devel-CheckCompiler perl-Test-Requires perl-Cwd-Guard perl-Capture-Tiny
sudo dnf install -y perl-File-Copy-Recursive-Reduced perl-Future perl-Struct-Dumb perl-Metrics-Any
sudo dnf install -y perl-Test-Metrics-Any perl-Test-Future-IO-Impl perl-Devel-Symdump
sudo dnf install -y perl-Pod-Coverage perl-Test-Pod-Coverage perl-Test-Pod perl-Class-Accessor
# cpanm --local-lib=~/.local/perl5 Moose
cpanm --local-lib=~/.local/perl5 Perl::LanguageServer Hash::SafeKeys Compiler::Lexer
cpanm --local-lib=~/.local/perl5 --force Neovim::Ext

sudo rpm --import https://packages.microsoft.com/keys/microsoft.asc
sudo sh -c 'echo -e "[code]\nname=Visual Studio Code\nbaseurl=https://packages.microsoft.com/yumrepos/vscode\nenabled=1\ngpgcheck=1\ngpgkey=https://packages.microsoft.com/keys/microsoft.asc" > /etc/yum.repos.d/vscode.repo'
sudo dnf update
sudo dnf install -y code

sudo dnf install -y gdouros-symbola-fonts # For special symbols or emojis, like 🌪.
sudo cp ~/configuration_file/local.conf /etc/fonts/ # or modify 40-nonlatin.conf, but difficult
sudo dnf install -y ocl-icd-devel ocl-icd opencl-headers clinfo pocl pocl-devel

sudo ln /mnt/c/Program\ Files/Mozilla\ Firefox/firefox.exe /usr/bin/firefox -s
sudo dnf install -y verilator verilator-devel iverilog yosys
sudo npm install -g @imc-trading/svlangserver
sudo dnf -y copr enable rezso/HDL
sudo dnf install -y verible

# for a special tool
# sudo dnf install -y ksh ncurses-devel libXdmcp-devel ncurses-compat-libs
# sudo dnf install -y libasan libubsan csh libXScrnSaver-devel
# sudo dnf install -y qt5-qtbase-devel-5.15.16 pulseaudio-libs-glib2

# If WSL2 fails to start via MobaXterm after initial setup, adjust the session's Run Method setting by replacing Autodetection with Native Connector.

# for calibre2023
# mkdir ~/wsl_shared_folder/fedora_pack -p
# cd ~/wsl_shared_folder/fedora_pack
# wget https://archives.boost.io/release/1.66.0/source/boost_1_66_0.tar.gz
# x boost_1_66_0.tar.gz
# rm boost_1_66_0.tar.gz
# cd boost_1_66_0
# ./bootstrap.sh --with-python=/usr/bin/python3.13
# ./b2 -j24
# sudo ./b2 install

# cd ~/wsl_shared_folder/fedora_pack
# wget https://github.com/unicode-org/icu/releases/download/release-60-3/icu4c-60_3-src.tgz
# tar xvf icu4c-60_3-src.tgz
# cd icu/source
# ./configure
# make -j24
# sudo make install

# for compiling libnsl-1.3.0
# for calibre2024
# for vcs2023 and verdi2024
# sudo dnf install -y libxslt-devel lsb_release
# sudo dnf install -y libtirpc-devel
# cd ~/wsl_shared_folder/fedora_pack
# wget https://github.com/thkukuk/libnsl/releases/download/v1.3.0/libnsl-1.3.0.tar.xz
# x libnsl-1.3.0.tar.xz
# cd libnsl
# ./configure --prefix=/EDA/library
# make -j24
# make install
sudo dnf install konsole terminator -y


export CODEX_HOME="$HOME/.local/.codex_home/codex"
mkdir -p $HOME/.local/bin
curl -fsSL https://chatgpt.com/codex/install.sh -o $HOME/.local/bin/install_codex.sh
sh $HOME/.local/bin/install_codex.sh
ensure_dracula_konsole() {
    local target="${1:-$HOME/.local/share/konsole/Dracula.colorscheme}"

    if [[ -f "$target" ]]; then
        echo "Dracula theme already installed at: $target"
        return 0
    fi

    echo "Dracula theme not found. Installing..."

    local tmpdir
    tmpdir=$(mktemp -d) || { echo "Failed to create temp dir" >&2; return 1; }

    git clone --depth 1 https://github.com/dracula/konsole "$tmpdir/konsole" 2>/dev/null || {
        echo "Failed to clone repository" >&2
        rm -rf "$tmpdir"
        return 1
    }

    mkdir -p "$(dirname "$target")"
    mv "$tmpdir/konsole/Dracula.colorscheme" "$target"
    rm -rf "$tmpdir"

    echo "Dracula theme installed at: $target"
}
ensure_dracula_konsole


# 安装PonyTail插件
codex plugin marketplace add DietrichGebert/ponytail
codex

# 然后在Codex的插件界面中：
# 1. 打开 /plugins
# 2. 选择 Ponytail marketplace
# 3. 安装 Ponytail
# 4. 打开 /hooks，审查并信任它的两个生命周期钩子
# 5. 开始新的对话

# for openai to call some tools
sudo dnf install -y libreoffice-writer libreoffice-calc libreoffice-impress firefox

# install podman to replace docker
# 1. 更新元数据
sudo dnf update -y
# 2. 装 Podman 引擎 + 辅助包（rootless 网络/挂载用）
sudo dnf install -y podman podman-compose fuse-overlayfs
# 3. 验证
podman --version
podman run --rm docker.io/library/hello-world
# 建系统级 symlink
sudo ln -sf /usr/bin/podman /usr/local/bin/docker
sudo ln -sf /usr/bin/podman-compose /usr/local/bin/docker-compose

# mount FedoraLinux into win11 persistently, execute the following commands in powershell
net use F: \\wsl.localhost\FedoraLinux /persistent:yes
# unmount FedoraLinux
net use F: /delete
# mount FedoraLinux into win11 temporarily, execute the following commands in powershell
subst G: "\\wsl.localhost\FedoraLinux\home\banana"

# install ssh for connection from other devices in the internal network.
# 1. 安装服务端（客户端一般已带）
sudo dnf install -y openssh-server openssh-clients
# 2. 启动并设置开机自启
sudo sed -i 's/^#Port 22/Port 2222/' /etc/ssh/sshd_config
sudo systemctl enable --now sshd
# 3. 确认服务状态
sudo systemctl status sshd
# 应看到 Active: active (running)
# 4. 确认 2222 端口在监听
sudo ss -tlnp | grep :2222
# 5. enable 2222 in win shell
New-NetFirewallRule -DisplayName "WSL SSH (2222)" -Direction Inbound -Protocol TCP -LocalPort 2222 -Action Allow

# For not warn that nothing depends on this file but can't be removed
sudo dnf mark user grub2-tools-minimal
sudo dnf autoremove

sudo dnf install -y sshfs

# install qwen, not good enough, always blinks ⚠
curl -fsSL https://qwen-code-assets.oss-cn-hangzhou.aliyuncs.com/installation/install-qwen-standalone.sh | bash
# install Antigravity CLI, no a valid account to use it.
curl -fsSL https://antigravity.google/cli/install.sh | bash

export CLAUDE_CONFIG_DIR="${HOME}/.local/.codex_home/claude"
sudo tee /etc/yum.repos.d/claude-code.repo <<'EOF'
[claude-code]
name=Claude Code
baseurl=https://downloads.claude.ai/claude-code/rpm/stable
enabled=1
gpgcheck=1
gpgkey=https://downloads.claude.ai/keys/claude-code.asc
EOF
sudo dnf install claude-code -y

export PI_HOME="${HOME}/.local/.codex_home/pi"
export PI_CODING_AGENT_DIR="${PI_HOME}/agent"              # 叶子目录，值原样使用
export PI_CODING_AGENT_SESSION_DIR="${PI_HOME}/sessions"   # 会话单独拆出，备份时可跳过
mkdir -p "${PI_HOME}/agent" "${PI_HOME}/sessions"
curl -fsSL https://pi.dev/install.sh | sh
pi --version        # 出版本号即成功

# install hapi
sudo npm install -g @twsxtd/hapi@0.37.3 --registry=https://registry.npmjs.org
# win 11
New-NetFirewallRule -DisplayName "HAPI (3006)" -Direction Inbound -Protocol TCP -LocalPort 3006 -Action Allow

# ===== 0. 变量与前置检查 =====
ps -p 1 -o comm= | grep -q systemd || { echo "systemd 没启用，先配 /etc/wsl.conf [boot] systemd=true"; exit 1; }
command -v hapi >/dev/null || { echo "hapi 没装或不在 PATH"; exit 1; }

export HAPI_HOME=/home/banana/.local/.codex_home/hapi
OLD_HOME="$HOME/hapi"
NEW_HOME="$HAPI_HOME"
HAPI_BIN="$(readlink -f "$(command -v hapi)")"
UNIT="$HOME/.config/systemd/user/hapi-hub.service"

echo "HAPI_BIN = $HAPI_BIN"
echo "新目录   = $NEW_HOME"

# ===== 1. 先停掉正在跑的 hub（搬 SQLite 前必须停） =====
systemctl --user stop hapi-hub 2>/dev/null || true
if ss -lntp 2>/dev/null | grep -q ':3006'; then
  echo "⚠️ 3006 仍被占用 —— 多半是终端里手跑的 hapi hub，请去那个窗口 Ctrl+C，再重跑本段"
  exit 1
fi

# ===== 2. 建新目录 + 条件搬迁 =====
mkdir -p "$NEW_HOME"
chmod 700 "$NEW_HOME"

if [ -f "$NEW_HOME/settings.json" ]; then
  echo "→ 新目录已有 settings.json（之前搬过），跳过搬迁，token 保持原样"
elif [ -f "$OLD_HOME/settings.json" ]; then
  cp -a "$OLD_HOME/." "$NEW_HOME/"
  echo "→ 已搬：$OLD_HOME → $NEW_HOME（settings.json / hapi.db / runner.state.json / logs 全部带走）"
elif [ -d "$OLD_HOME" ]; then
  echo "→ 旧目录存在但没有 settings.json，按全新初始化处理"
else
  echo "→ 旧目录 $OLD_HOME 不存在，全新初始化；首次启动会生成新 token，手机 PWA 需重新登录"
fi

# ===== 3. 用 node 合并写 settings.json（保留 cliApiToken，不手改文件） =====
node - <<'NODE'
const fs = require('fs');
const p = process.envhapi_HOME + '/settings.json';
let s = {};
try { s = JSON.parse(fs.readFileSync(p, 'utf8')); } catch (e) {}
s['$schema'] = 'https://hapi.run/docs/schemas/settings.schema.json';
s.listenHost = '0.0.0.0';
s.listenPort = 3006;
fs.writeFileSync(p, JSON.stringify(s, null, 2) + '\n');
console.log('settings.json 写好，token:', s.cliApiToken ? '已保留' : '首次启动生成');
NODE
chmod 600 "$NEW_HOME/settings.json"

# ===== 4. HAPI_HOME 写进 shell（幂等：先删旧行再追加） =====
{ grep -v '^export HAPI_HOME=' "$HOME/.bashrc" || true; } > "$HOME/.bashrc.tmp"
mv "$HOME/.bashrc.tmp" "$HOME/.bashrc"
echo "export HAPI_HOME=$HAPI_HOME" >> "$HOME/.bashrc"
echo "$HAPI_HOME 已写入 ~/.bashrc；当前 shell 也已 export"

# ===== 5. 写 systemd user unit（不加 --relay，走 VPN 私网） =====
mkdir -p "$(dirname "$UNIT")"
cat > "$UNIT" <<EOF
[Unit]
Description=HAPI hub
After=network.target

[Service]
Type=simple
Environment=HAPI_HOME=$HAPI_HOME
Environment=HOME=$HOME
Environment=PATH=/usr/local/bin:/usr/bin:/bin
ExecStart=$HAPI_BIN hub
Restart=always
RestartSec=5

[Install]
WantedBy=default.target
EOF
echo "unit → $UNIT"

# ===== 6. linger：让用户级服务在没有登录会话时也常驻 =====
sudo loginctl enable-linger "$(id -un)"
loginctl show-user "$(id -un)" -p Linger

# ===== 7. 启用并立刻起一次 =====
systemctl --user daemon-reload
systemctl --user enable --now hapi-hub

# ===== 8.1 复用变量（新开终端也能直接跑） =====
export HAPI_HOME=/home/banana/.local/.codex_home/hapi
HAPI_BIN="$(readlink -f "$(command -v hapi)")"
RUNNER_UNIT="$HOME/.config/systemd/user/hapi-runner.service"

# hub 必须已经在跑，runner 才连得上
systemctl --user is-active --quiet hapi-hub || { echo "hub 没在跑，先执行上一轮第 7 步"; exit 1; }

# ===== 8.2 清掉可能存在的「手动 detached runner」，避免和 systemd 抢锁 =====
# 只在 unit 尚未 active 时停；已 active 就留给下面的 restart 刷新环境
if ! systemctl --user is-active --quiet hapi-runner; then
  hapi runner stop 2>/dev/null || true
  echo "→ 已清理手动 runner（hapi runner stop 会保留已有会话）"
else
  echo "→ runner 已由 systemd 管理，跳过 stop"
fi

# ===== 8.3 写 unit =====
mkdir -p "$(dirname "$RUNNER_UNIT")"
cat > "$RUNNER_UNIT" <<EOF
[Unit]
Description=HAPI runner
After=network.target hapi-hub.service

[Service]
Type=simple
Environment=HAPI_HOME=$HAPI_HOME
Environment=HOME=$HOME
Environment=PATH=/usr/local/bin:/usr/bin:/bin
Environment=HAPI_RUNNER_SUPERVISED=1
ExecStart=$HAPI_BIN runner start-sync
KillMode=process
Restart=always
RestartSec=5

[Install]
WantedBy=default.target
EOF
echo "unit → $RUNNER_UNIT"

# 想限制可浏览/派生会话的目录，把上行改成（可重复）：
# ExecStart=$HAPI_BIN runner start-sync --workspace-root /home/banana/your-project

# ===== 8.4 启用（restart 而非 enable --now：保证重跑时也用新环境重新 fork） =====
systemctl --user daemon-reload
systemctl --user enable hapi-runner
systemctl --user restart hapi-runner
