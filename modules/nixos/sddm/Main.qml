import QtQuick
import QtQuick.Controls.Basic
import QtNetwork

Rectangle {
    id: root
    width: Screen.width
    height: Screen.height
    color: "white"

    // Measurements are in logical pixels on the 1336 × 868 reference display.
    readonly property real unit: Math.max(0.72, Math.min(1.6, height / 868, width / 600))
    readonly property string face: "Pretendard JP"
    function randomImageIndex() { return Math.floor(Math.random() * Number(config.BackgroundCount)) }
    readonly property int wallpaper: randomImageIndex()
    readonly property int avatar: randomImageIndex()
    property date now: new Date()
    property bool pending: false
    property string feedback: ""
    readonly property string account: manual.visible ? manual.text.trim() : users.currentValue || ""

    function submit() {
        if (pending || !account || sessions.currentIndex < 0 || !password.length)
            return
        pending = true
        feedback = ""
        sddm.login(account, password.text, sessions.currentIndex)
        password.clear()
    }

    function resetInput() {
        password.clear()
        feedback = ""
        focusInput()
    }

    function focusInput() {
        const target = manual.visible && !account ? manual : password
        target.forceActiveFocus()
    }

    Connections {
        target: sddm
        function onLoginFailed() {
            root.pending = false
            root.resetInput()
            root.feedback = "암호를 확인하고 다시 시도하십시오."
            shake.restart()
        }
        function onInformationMessage(message) { root.feedback = message }
    }

    // Recalculate at minute boundaries so waking from suspend corrects drift.
    Timer {
        interval: 60000 - (root.now.getTime() % 60000)
        running: true
        repeat: true
        onTriggered: root.now = new Date()
    }

    Image {
        width: parent.width
        // The lowest illustration ends at 89% of the square, above the portrait.
        height: Math.min(parent.height * 0.84, (parent.height - 208 * root.unit) / 0.89)
        source: "background-" + root.wallpaper + ".png"
        fillMode: Image.PreserveAspectFit
        asynchronous: true
        sourceSize.width: Math.min(1254, Math.ceil(Math.min(width, height) * Screen.devicePixelRatio))
    }

    // The four light illustrations need contrast only behind the white controls.
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: "#a650627e" }
            GradientStop { position: 0.22; color: "#845e6e87" }
            GradientStop { position: 0.47; color: "#00404a57" }
            GradientStop { position: 0.56; color: "#00352e32" }
            GradientStop { position: 0.84; color: "#9846393f" }
            GradientStop { position: 1; color: "#c0362d38" }
        }
    }

    component Caption: Text {
        color: "white"
        font.family: root.face
        font.weight: Font.DemiBold
        textFormat: Text.PlainText
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        style: Text.Raised
        styleColor: "#40000000"
    }

    Caption {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height * 0.107 - height / 2
        text: root.now.toLocaleDateString(Qt.locale("ko_KR"), "M월 d일 (ddd)")
        font.pixelSize: Math.round(24 * root.unit)
        color: "#f6ffffff"
    }
    ClockDigits {
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.max(parent.height * 0.188, parent.height * 0.107 + 66 * root.unit) - height / 2
        time: Qt.formatTime(root.now, "h:mm")
        scale: root.unit
    }

    component IconButton: AbstractButton {
        width: 32
        height: 28
        hoverEnabled: true
        background: Rectangle {
            radius: 7
            color: parent.down ? "#50000000" : parent.hovered || parent.visualFocus ? "#44ffffff" : "transparent"
        }
    }

    Row {
        anchors.right: parent.right
        anchors.rightMargin: 24 * root.unit
        transformOrigin: Item.TopRight
        scale: root.unit
        spacing: 8

        IconButton {
            width: 64
            Accessible.name: "키보드 및 세션 선택"
            onClicked: settings.open()
            contentItem: Row {
                spacing: 6
                Caption {
                    height: parent.height
                    width: 36
                    horizontalAlignment: Text.AlignRight
                    font.pixelSize: 14
                    text: {
                        const current = keyboard.layouts[keyboard.currentLayout]
                        return current && current.shortName !== "us" ? current.shortName.toUpperCase() : "ABC"
                    }
                }
                Image { anchors.verticalCenter: parent.verticalCenter; source: "keyboard.svg" }
            }
        }

        Loader {
            id: battery
            active: config.Battery === "true"
            anchors.verticalCenter: parent.verticalCenter
            source: "Battery.qml"
            onLoaded: item.refresh()
            Connections {
                target: root
                function onNowChanged() { if (battery.item) battery.item.refresh() }
            }
        }

        Image {
            anchors.verticalCenter: parent.verticalCenter
            source: "network.svg"
            width: 30
            fillMode: Image.Pad
            opacity: NetworkInformation.reachability === NetworkInformation.Reachability.Disconnected ? 0.45 : 1
        }

        IconButton {
            Accessible.name: "전원"
            onClicked: power.open()
            contentItem: Image { source: "power.svg"; fillMode: Image.Pad }
        }
    }

    component MenuPanel: Popup {
        x: root.width - width - 20
        y: Math.ceil(30 * root.unit)
        width: Math.min(270, root.width - 40)
        padding: 12
        modal: true
        dim: false
        focus: true
        background: Rectangle {
            color: "#f5343438"
            radius: 16
            border.color: "#57ffffff"
        }
        font.family: root.face
        font.pixelSize: 14
        palette.window: "#39393c"
        palette.text: "white"
        palette.buttonText: "white"
        palette.dark: "white"
        onClosed: root.focusInput()
    }

    component MenuBackground: Rectangle {
        implicitHeight: 34
        radius: 9
        color: parent.down || parent.hovered ? "#45ffffff" : "#20ffffff"
        border.color: parent.visualFocus ? "#98ccff" : "#13ffffff"
    }

    component Selector: ComboBox {
        width: parent.width
        enabled: !root.pending
        background: MenuBackground {}
        indicator: Caption {
            x: parent.width - 28
            width: 20
            height: parent.height
            text: "⌄"
            font.pixelSize: 17
        }
        rightPadding: 30
    }

    component MenuAction: Button {
        width: parent.width
        opacity: enabled ? 1 : 0.45
        background: MenuBackground {}
    }

    MenuPanel {
        id: settings
        contentItem: Column {
            spacing: 8
            Caption { text: "키보드"; visible: layouts.visible }
            Selector {
                id: layouts
                visible: count > 0
                model: keyboard.layouts
                textRole: "longName"
                currentIndex: keyboard.currentLayout
                onActivated: index => keyboard.currentLayout = index
            }
            Caption { text: "세션" }
            Selector {
                id: sessions
                model: sessionModel
                textRole: "name"
                currentIndex: count > 0 ? Math.max(0, sessionModel.lastIndex) : -1
                onActivated: settings.close()
            }
            Caption { text: "사용자" }
            Selector {
                id: users
                model: userModel
                textRole: "name"
                valueRole: "name"
                currentIndex: count > 0 ? Math.max(0, userModel.lastIndex) : -1
                onActivated: {
                    other.checked = false
                    root.resetInput()
                    settings.close()
                }
            }
            MenuAction {
                id: other
                enabled: users.count > 0 && !root.pending
                text: checked ? "사용자 목록에서 선택" : "다른 사용자로 로그인"
                checkable: true
                checked: !users.count
                onClicked: {
                    settings.close()
                    manual.clear()
                    root.resetInput()
                }
            }
        }
    }

    MenuPanel {
        id: power
        contentItem: Column {
            spacing: 4
            MenuAction { text: "잠자기"; enabled: sddm.canSuspend; onClicked: { power.close(); sddm.suspend() } }
            MenuAction { text: "재시동"; enabled: sddm.canReboot; onClicked: sddm.reboot() }
            MenuAction { text: "시스템 종료"; enabled: sddm.canPowerOff; onClicked: sddm.powerOff() }
        }
    }

    Item {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 34 * root.unit
        width: 320
        height: 162
        transformOrigin: Item.Bottom
        scale: root.unit

        IconButton {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 43
            height: 43
            Accessible.name: "사용자 선택"
            onClicked: settings.open()
            contentItem: Image { source: "avatar-" + root.avatar + ".png" }
            background: Rectangle { radius: width / 2; color: "transparent"; border.color: parent.visualFocus ? "white" : "transparent" }
        }
        Caption {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 57
            height: 24
            width: parent.width
            text: users.currentText
            elide: Text.ElideRight
            visible: !manual.visible
            font.pixelSize: 16
            font.weight: Font.Bold
        }
        TextField {
            id: manual
            anchors.horizontalCenter: parent.horizontalCenter
            y: 54
            width: 168
            height: 30
            visible: other.checked || !users.count
            enabled: !root.pending
            placeholderText: "사용자 이름"
            color: "white"
            placeholderTextColor: "#cbffffff"
            leftPadding: 14
            background: Rectangle { radius: 15; color: "#88000000" }
            onAccepted: password.forceActiveFocus()
        }

        Item {
            id: field
            x: 76
            y: 93
            width: 168
            height: 30
            SequentialAnimation on x {
                id: shake
                running: false
                NumberAnimation { to: 66; duration: 55 }
                NumberAnimation { to: 85; duration: 75 }
                NumberAnimation { to: 70; duration: 65 }
                NumberAnimation { to: 76; duration: 50 }
            }
            TextField {
                id: password
                anchors.fill: parent
                focus: true
                readOnly: root.pending
                echoMode: TextInput.Password
                passwordMaskDelay: 0
                inputMethodHints: Qt.ImhHiddenText | Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
                placeholderText: "암호 입력"
                Accessible.name: placeholderText
                font.family: root.face
                font.pixelSize: length ? 12 : 14
                font.letterSpacing: length ? 1 : 0
                color: "white"
                placeholderTextColor: "#bfffffff"
                leftPadding: 14
                rightPadding: keyboard.capsLock ? 30 : 12
                onAccepted: root.submit()
                onTextEdited: root.feedback = ""
                Keys.onEscapePressed: root.resetInput()
                background: Rectangle {
                    radius: height / 2
                    color: "#88322929"
                    border.color: "#26ffffff"
                }
            }
            Caption {
                anchors.right: parent.right
                anchors.rightMargin: 9
                anchors.verticalCenter: parent.verticalCenter
                text: "⇪"
                font.pixelSize: 17
                visible: keyboard.capsLock
            }
            IconButton {
                x: parent.width + 5
                height: 30
                width: 30
                enabled: !root.pending
                Accessible.name: password.length ? "로그인" : "암호 도움말"
                onClicked: {
                    if (password.length) root.submit()
                    else {
                        root.feedback = "Caps Lock과 키보드 입력 언어를 확인하십시오."
                        password.forceActiveFocus()
                    }
                }
                background: Rectangle {
                    anchors.centerIn: parent
                    width: 22
                    height: 22
                    radius: 11
                    border.width: 2
                    border.color: "#cfffffff"
                    color: parent.hovered || parent.visualFocus ? "#44ffffff" : "transparent"
                }
                contentItem: Caption {
                    text: password.length ? "→" : "?"
                    font.pixelSize: 16
                }
            }
        }
        Caption {
            y: 130
            anchors.horizontalCenter: parent.horizontalCenter
            width: 245
            height: 32
            font.pixelSize: 12
            wrapMode: Text.Wrap
            text: root.feedback || (root.pending ? "로그인 중…" : "로그인하려면\n사용자 암호가 필요합니다.")
        }
    }

    Shortcut { sequence: "F2"; onActivated: settings.open() }
    Component.onCompleted: resetInput()
}
