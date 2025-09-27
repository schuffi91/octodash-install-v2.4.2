#!/bin/bash

################## INQUIRER.SH ##################
# https://github.com/kahkhang/Inquirer.sh
# (Der gesamte Original-Code der Inquirer.sh bleibt unverändert)
# ... (alles wie in deinem Originalskript) ...
################## INQUIRER.SH ##################

if [ ! -f "/etc/debian_version" ]; then
   echo ""
   echo "OctoDash is only compatible with Debian-based Linux installations!"
   echo ""
fi

arch=$(dpkg --print-architecture)
if  [[ $arch == armhf ]]; then
  releaseURL="https://github.com/UnchartedBull/OctoDash/releases/download/v2.4.2/OctoDash_2.4.2_armv7l.deb"
elif [[ $arch == arm64 ]]; then
  releaseURL="https://github.com/UnchartedBull/OctoDash/releases/download/v2.4.2/OctoDash_2.4.2_arm64.deb"
elif [[ $arch == amd64 ]]; then
  releaseURL="https://github.com/UnchartedBull/OctoDash/releases/download/v2.4.2/OctoDash_2.4.2_amd64.deb"
fi

dependencies="libgtk-3-0 libnotify4 libnss3 libxss1 libxtst6 xdg-utils libatspi2.0-0 libuuid1 libappindicator3-1 libsecret-1-0 xserver-xorg ratpoison x11-xserver-utils xinit libgtk-3-0 bc desktop-file-utils libavahi-compat-libdnssd1 libpam0g-dev libx11-dev"

echo "Installing OctoDash v2.4.2, $arch"

echo "Installing Dependencies ..."
{
  sudo apt -qq update
  sudo apt -qq install $dependencies -y
} || {
  echo ""
  echo "Couldn't install dependenices!"
  echo "Seems like there is something wrong with the package manager 'apt'"
  echo ""
  echo "If the error is similar to: 'E: Repository 'http://raspbian.raspberrypi.org/raspbian buster InRelease' changed its 'Suite' value from 'stable' to 'oldstable''"
  echo "you can run 'sudo apt update --allow-releaseinfo-change' and then execute the OctoDash installation command again"
  exit -1
}

if [ -d "$HOME/OctoPrint/venv" ]; then
    DIRECTORY="$HOME/OctoPrint/venv"
elif [ -d "$HOME/oprint" ]; then
    DIRECTORY="$HOME/oprint"
else
    echo "Neither $HOME/OctoPrint/venv nor $HOME/oprint can be found."
    echo "If your OctoPrint instance is running on a different machine just type - in the following prompt."
    text_input "Please specify OctoPrints full virtualenv path manually (no trailing slash)." DIRECTORY
fi;

if [ $DIRECTORY == "-" ]; then
    echo "Not installing any plugins for remote installation. Please make sure to have Display Layer Progress installed."
elif [ ! -d $DIRECTORY ]; then
    echo "Can't find OctoPrint Installation, please run the script again!"
    exit 1
fi;

if [ $DIRECTORY != "-" ]; then
  plugins=( 'OctoDash Companion' 'Display Layer Progress' 'Preheat Button' 'Enclosure' 'Print Time Genius')
  checkbox_input "Which plugins should I install (you can also install them via the Octoprint UI later)?" plugins selected_plugins
  echo "Installing Plugins..."

  if [[ " ${selected_plugins[@]} " =~ "OctoDash Companion" ]]; then
      "$DIRECTORY"/bin/pip install -q --disable-pip-version-check "https://github.com/jneilliii/OctoPrint-OctoDashCompanion/archive/master.zip"
  fi;
  if [[ " ${selected_plugins[@]} " =~ "Display Layer Progress" ]]; then
      "$DIRECTORY"/bin/pip install -q --disable-pip-version-check "https://github.com/OllisGit/OctoPrint-DisplayLayerProgress/releases/latest/download/master.zip"
  fi;
  if [[ " ${selected_plugins[@]} " =~ "Preheat Button" ]]; then
      "$DIRECTORY"/bin/pip install -q --disable-pip-version-check "https://github.com/marian42/octoprint-preheat/archive/master.zip"
  fi;
  if [[ " ${selected_plugins[@]} " =~ "Enclosure" ]]; then
      "$DIRECTORY"/bin/pip install -q --disable-pip-version-check "https://github.com/vitormhenrique/OctoPrint-Enclosure/archive/master.zip"
  fi;
  if [[ " ${selected_plugins[@]} " =~ "Print Time Genius" ]]; then
      "$DIRECTORY"/bin/pip install -q --disable-pip-version-check "https://github.com/eyal0/OctoPrint-PrintTimeGenius/archive/master.zip"
  fi;
fi;

if [ $DIRECTORY == "-" ]; then
  if "$DIRECTORY"/bin/octoprint config get --yaml "api.allowCrossOrigin" | grep -q 'false'; then
    echo "Enabling CORS in OctoPrint..."
    "$DIRECTORY"/bin/octoprint config set --bool "api.allowCrossOrigin" true
  fi
else
  echo "Note: please make sure to enable CORS in OctoPrint (Settings > API > CORS > Allow CORS)."
fi;

echo "Installing OctoDash v2.4.2, $arch ..."
cd ~
wget -O octodash.deb $releaseURL -q --show-progress

sudo dpkg -i octodash.deb
rm octodash.deb

yes_no=( 'yes' 'no' )

list_input "Should I setup OctoDash to automatically start on boot?" yes_no auto_start

echo $auto_start
if [ $auto_start == 'yes' ]; then
    echo "Setting up Autostart ..."
    cat <<EOF > ~/.xinitrc
#!/bin/sh

xset s off
xset s noblank
xset -dpms

ratpoison&
octodash --no-sandbox
EOF

    cat <<EOF >> ~/.bashrc
if [ -z "\$SSH_CLIENT" ] || [ -z "\$SSH_TTY" ]; then
    xinit -- -nocursor
fi
EOF

    cat <<EOF >> ~/.ratpoisonrc
startup_message off
EOF

    echo "Setting up Console Autologin ..."
    sudo systemctl set-default multi-user.target
    sudo ln -fs /lib/systemd/system/getty@.service /etc/systemd/system/getty.target.wants/getty@tty1.service
    if [ ! -d /etc/systemd/system/getty@tty1.service.d ]
      then sudo mkdir -p /etc/systemd/system/getty@tty1.service.d
    fi
    sudo bash -c 'cat > /etc/systemd/system/getty@tty1.service.d/autologin.conf' << EOF
[Service]
ExecStart=
ExecStart=-/sbin/agetty --autologin $USER --noclear %I \$TERM
EOF

    echo "Setting Permissions ..."
    sudo chmod +x ~/.xinitrc
    sudo chmod ug+s /usr/lib/xorg/Xorg

    echo "OctoDash will start automatically on next reboot. Please ensure that auto-login is enabled!"
fi

list_input "Should I setup the update script? This will allow installing '~/tmp/octodash.deb' without sudo or root access. For more info visit the Update section of the wiki. " yes_no update
if [ $update == 'yes' ]; then
    mkdir -p ~/scripts
    echo "Setting up update script ..."
    cat <<EOF > ~/scripts/update-octodash
#!/bin/bash

dpkg -i /tmp/octodash.deb
rm /tmp/octodash.deb
EOF

    sudo chmod +x ~/scripts/update-octodash

    sudo bash -c 'cat >> /etc/sudoers.d/update-octodash' <<EOF
$USER ALL=NOPASSWD: $HOME/scripts/update-octodash
EOF
fi

list_input "Shall I reboot your Pi now?" yes_no reboot
echo "OctoDash has been successfully installed! :)"
if [ $reboot == 'yes' ]; then
    sudo reboot
fi
