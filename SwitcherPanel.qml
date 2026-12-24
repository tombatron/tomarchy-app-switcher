import QtQuick
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// The row of apps, and under it the selected app's windows once Down opens
// them. It holds the keyboard while it is up, for the arrows and Escape; Tab
// arrives through Hyprland's own binding.
OverlayWindow {
  id: panel

  required property var switcher

  readonly property color foreground: Commons.Color.menu.text
  readonly property int margin: Style.spacing.panelPadding
  readonly property int iconSize: Style.space(56)
  readonly property int cellWidth: Style.space(120)
  readonly property int maxCardWidth: Math.max(cellWidth + margin * 2, width - Style.space(80))
  readonly property int columns: Math.max(1, Math.min(switcher.apps.length, Math.floor((maxCardWidth - margin * 2) / cellWidth)))
  readonly property var windows: switcher.currentApp ? switcher.currentApp.windows : []
  readonly property bool listOpen: switcher.windowIndex >= 0

  shown: switcher.shown
  WlrLayershell.namespace: "tomarchy-app-switcher"
  onShownChanged: {
    pointerGate.reset()
    if (shown) Qt.callLater(function() { keyCatcher.forceActiveFocus() })
  }

  PointerMoveGate {
    id: pointerGate
    referenceItem: backdrop
  }

  MouseArea {
    id: backdrop
    anchors.fill: parent
    onClicked: panel.switcher.cancel()
  }

  Item {
    id: keyCatcher
    focus: true

    Keys.onPressed: function(event) {
      var key = Util.readingKey(event)
      if (key === Qt.Key_Left) panel.switcher.selectApp(panel.switcher.appIndex - 1)
      else if (key === Qt.Key_Right) panel.switcher.selectApp(panel.switcher.appIndex + 1)
      else if (key === Qt.Key_Down) panel.switcher.stepWindow(1)
      else if (key === Qt.Key_Up) panel.switcher.stepWindow(-1)
      else if (key === Qt.Key_Escape) panel.switcher.cancel()
      else if (key === Qt.Key_Return || key === Qt.Key_Enter) panel.switcher.commit()
      else return
      pointerGate.reset()
      event.accepted = true
    }

    Keys.onReleased: function(event) {
      if (event.key === Qt.Key_Alt && !event.isAutoRepeat) panel.switcher.commit()
    }
  }

  BorderSurface {
    id: card
    anchors.centerIn: parent
    width: Math.max(grid.width, panel.listOpen ? windowList.width : 0) + panel.margin * 2
    height: content.height + panel.margin * 2
    radius: Style.cornerRadius
    color: Commons.Color.menu.background
    borderSpec: Border.surfaceSpec("menu", "border", Commons.Color.menu.border, Math.max(1, Style.space(2)))

    // A click between the cells is not a click outside.
    MouseArea { anchors.fill: parent }

    Column {
      id: content
      anchors.centerIn: parent
      spacing: Style.spacing.panelGap

      Grid {
        id: grid
        anchors.horizontalCenter: parent.horizontalCenter
        columns: panel.columns

        Repeater {
          model: panel.switcher.apps

          delegate: Rectangle {
            id: cell
            required property int index
            required property var modelData
            readonly property bool selected: index === panel.switcher.appIndex

            width: panel.cellWidth
            height: cellColumn.implicitHeight + Style.spacing.xxl * 2
            radius: Style.cornerRadius
            color: selected ? Commons.Color.menu.selectedBackground : "transparent"

            Column {
              id: cellColumn
              anchors.centerIn: parent
              spacing: Style.spacing.lg

              Item {
                anchors.horizontalCenter: parent.horizontalCenter
                width: panel.iconSize
                height: panel.iconSize

                Image {
                  anchors.fill: parent
                  source: cell.modelData.icon
                  sourceSize: Qt.size(width * panel.devicePixelRatio, height * panel.devicePixelRatio)
                  fillMode: Image.PreserveAspectFit
                  asynchronous: true
                }

                // How many windows Down would offer.
                Rectangle {
                  visible: cell.modelData.windows.length > 1
                  anchors.right: parent.right
                  anchors.bottom: parent.bottom
                  anchors.margins: -Style.spacing.sm
                  width: Math.max(height, count.implicitWidth + Style.spacing.lg)
                  height: count.implicitHeight + Style.spacing.sm
                  radius: Math.min(Style.cornerRadius, height / 2)
                  color: Commons.Color.menu.selectedText

                  Text {
                    id: count
                    anchors.centerIn: parent
                    textFormat: Text.PlainText
                    text: Commons.I18n.formatNumber(cell.modelData.windows.length)
                    color: Commons.Color.menu.background
                    font.family: Style.font.menuFamily
                    font.pixelSize: Style.font.caption
                    font.bold: true
                  }
                }
              }

              Text {
                width: panel.cellWidth - Style.spacing.lg * 2
                textFormat: Text.PlainText
                text: cell.modelData.name
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                color: cell.selected ? Commons.Color.menu.selectedText : panel.foreground
                font.family: Style.font.menuFamily
                font.pixelSize: Style.font.body
              }
            }

            MouseArea {
              id: cellMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onPositionChanged: function(mouse) {
                if (pointerGate.moved(cellMouse, mouse) && !cell.selected) panel.switcher.selectApp(cell.index)
              }
              onClicked: {
                if (!cell.selected) panel.switcher.selectApp(cell.index)
                panel.switcher.commit()
              }
            }
          }
        }
      }

      ListView {
        id: windowList
        readonly property int rowHeight: Style.spacing.popupRowHeight + Style.spacing.lg

        visible: panel.listOpen
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(panel.maxCardWidth - panel.margin * 2, Math.max(grid.width, Style.space(520)))
        height: Math.min(count, 10) * rowHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: panel.listOpen ? panel.windows : []

        // Keeps the selection in view in a list too long to show whole.
        Connections {
          target: panel.switcher
          function onWindowIndexChanged() {
            if (panel.listOpen) Qt.callLater(function() {
              windowList.positionViewAtIndex(panel.switcher.windowIndex, ListView.Contain)
            })
          }
        }

        delegate: Rectangle {
          id: row
          required property int index
          required property var modelData
          readonly property bool selected: index === panel.switcher.windowIndex

          width: windowList.width
          height: windowList.rowHeight
          radius: Style.cornerRadius
          color: selected ? Commons.Color.menu.selectedBackground : "transparent"

          Text {
            anchors.left: parent.left
            anchors.right: place.left
            anchors.leftMargin: Style.spacing.rowPaddingX
            anchors.rightMargin: Style.spacing.rowPaddingX
            anchors.verticalCenter: parent.verticalCenter
            horizontalAlignment: Text.AlignLeft
            textFormat: Text.PlainText
            text: panel.switcher.windowTitle(row.modelData)
            elide: Text.ElideRight
            maximumLineCount: 1
            color: row.selected ? Commons.Color.menu.selectedText : panel.foreground
            font.family: Style.font.menuFamily
            font.pixelSize: Style.font.subtitle
          }

          Text {
            id: place
            anchors.right: parent.right
            anchors.rightMargin: Style.spacing.rowPaddingX
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.PlainText
            text: panel.switcher.windowPlace(row.modelData)
            color: panel.foreground
            opacity: 0.6
            font.family: Style.font.menuFamily
            font.pixelSize: Style.font.bodySmall
          }

          MouseArea {
            id: rowMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onPositionChanged: function(mouse) {
              if (pointerGate.moved(rowMouse, mouse)) panel.switcher.windowIndex = row.index
            }
            onClicked: {
              panel.switcher.windowIndex = row.index
              panel.switcher.commit()
            }
          }
        }
      }
    }
  }
}
