#!/bin/bash

APP_NAME=AmneziaVPN
LOG_FOLDER=/var/log/$APP_NAME
LOG_FILE="$LOG_FOLDER/post-install.log"
APP_PATH=/opt/$APP_NAME

is_systemd() {
        [ -d /run/systemd/system ] && command -v systemctl >/dev/null 2>&1
}

if ! test -f $LOG_FOLDER; then
        sudo mkdir $LOG_FOLDER
        echo "AmneziaVPN log dir created at /var/log/"
fi

if ! test -f $LOG_FILE; then
        touch $LOG_FILE
        echo "AmneziaVPN log file created at /var/log/AmneziaVPN/post-install.log"
fi

date > $LOG_FILE
echo "Script started" >> $LOG_FILE
sudo killall -9 $APP_NAME 2>> $LOG_FILE || sudo pkill -9 -x $APP_NAME 2>> $LOG_FILE

if command -v steamos-readonly &> /dev/null; then
        sudo steamos-readonly disable >> $LOG_FILE
        echo "steamos-readonly disabled" >> $LOG_FILE
fi

sudo chmod -R a-w $APP_PATH/

if is_systemd; then
        if sudo systemctl is-active --quiet $APP_NAME; then
                sudo systemctl stop $APP_NAME >> $LOG_FILE
                sudo systemctl disable $APP_NAME >> $LOG_FILE
                sudo rm -rf /etc/systemd/system/$APP_NAME.service >> $LOG_FILE
        fi

        sudo cp $APP_PATH/$APP_NAME.service /etc/systemd/system/ >> $LOG_FILE

        sudo systemctl start $APP_NAME >> $LOG_FILE
        sudo systemctl enable $APP_NAME >> $LOG_FILE
elif [ -d /etc/sv ]; then
        SVDIR=""
        for dir in /var/service /run/runit/service /etc/service; do
                [ -d "$dir" ] && SVDIR=$dir && break
        done

        UPGRADE=0
        [ -n "$SVDIR" ] && [ -e "$SVDIR/$APP_NAME" ] && UPGRADE=1

        sudo mkdir -p /etc/sv/$APP_NAME/log
        sudo cp $APP_PATH/init/runit/$APP_NAME/run /etc/sv/$APP_NAME/run >> $LOG_FILE
        sudo cp $APP_PATH/init/runit/$APP_NAME/log/run /etc/sv/$APP_NAME/log/run >> $LOG_FILE
        sudo chmod 755 /etc/sv/$APP_NAME/run /etc/sv/$APP_NAME/log/run

        [ "$UPGRADE" -eq 0 ] && [ -n "$SVDIR" ] && sudo ln -s /etc/sv/$APP_NAME "$SVDIR/$APP_NAME" >> $LOG_FILE

        # runsvdir scans the supervised directory every 5 seconds.
        for attempt in 1 2 3 4 5 6 7 8; do
                [ -e /etc/sv/$APP_NAME/supervise/control ] && break
                sleep 1
        done

        sudo sv up $APP_NAME >> $LOG_FILE 2>&1
        [ "$UPGRADE" -eq 1 ] && sudo sv restart $APP_NAME >> $LOG_FILE 2>&1
elif command -v rc-service >/dev/null 2>&1; then
        sudo cp $APP_PATH/init/openrc/$APP_NAME /etc/init.d/$APP_NAME >> $LOG_FILE
        sudo chmod 755 /etc/init.d/$APP_NAME
        sudo rc-update add $APP_NAME default >> $LOG_FILE 2>&1
        sudo rc-service $APP_NAME restart >> $LOG_FILE 2>&1
else
        echo "Unsupported init system: the $APP_NAME service is not installed" >> $LOG_FILE
fi

sudo ln -sf $APP_PATH/bin/$APP_NAME /usr/local/sbin/$APP_NAME >> $LOG_FILE
sudo ln -sf $APP_PATH/bin/$APP_NAME /usr/local/bin/$APP_NAME >> $LOG_FILE

echo "user desktop creation loop started" >> $LOG_FILE
sudo cp $APP_PATH/$APP_NAME.desktop /usr/share/applications/ >> $LOG_FILE
sudo cp $APP_PATH/$APP_NAME.png /usr/share/pixmaps/ >> $LOG_FILE
sudo chmod 555 /usr/share/applications/$APP_NAME.desktop >> $LOG_FILE

echo "user desktop creation loop ended" >> $LOG_FILE

if command -v steamos-readonly &> /dev/null; then
        sudo steamos-readonly enable >> $LOG_FILE
        echo "steamos-readonly enabled" >> $LOG_FILE
fi

date >> $LOG_FILE
echo "Service status:" >> $LOG_FILE
if is_systemd; then
        sudo systemctl status $APP_NAME >> $LOG_FILE
elif [ -d /etc/sv/$APP_NAME ]; then
        sudo sv status $APP_NAME >> $LOG_FILE 2>&1
fi
date >> $LOG_FILE
echo "Script finished" >> $LOG_FILE
exit 0
