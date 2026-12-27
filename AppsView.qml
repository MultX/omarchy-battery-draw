import QtQuick
import qs.Commons as Commons
import qs.Ui

Column {
  id: root
  required property var catalog
  property var report: null
  property bool failed: false
  property var liveReport: null
  property bool liveFailed: false
  property var dischargeWatts: null
  property color ink: Commons.Color.foreground
  property string panelFont: Commons.Style.font.family
  property string range: "live"
  readonly property bool live: range === "live"
  property bool expanded: false
  property string view: "apps"
  property string activeCategory: ""
  property string cursorCategory: ""
  readonly property int previewCount: 4
  readonly property bool error: live ? liveFailed : failed
  readonly property var snapshot: error ? null : live ? liveReport : report
  readonly property bool loading: !error && !snapshot
  readonly property var entries: snapshot ? (range === "recent" ? snapshot.appsRecent : snapshot.apps) : []
  readonly property var categoryRows: snapshot ? (range === "recent" ? snapshot.categoriesRecent : snapshot.categories) : []
  readonly property string unidentifiedId: "mtx-unidentified-cpu"
  readonly property bool categoryList: view === "categories" && activeCategory === ""
  readonly property var categorySummary: categoryRows.find(row => row.app === activeCategory)
  readonly property var ranks: categoryList ? categoryRows : entries.filter(entry => entry.app !== unidentifiedId
    && (activeCategory === "" || entry.category === activeCategory))
  readonly property var unidentified: view === "apps" ? entries.find(entry => entry.app === unidentifiedId) : null
  readonly property var shown: categoryList || expanded ? ranks : ranks.slice(0, previewCount)
  signal listChanged()
  readonly property var batteryValue: live ? dischargeWatts
    : !report || failed ? null : range === "recent" ? report.recentWh : report.todayWh
  onRangeChanged: {
    expanded = false
    cursorCategory = ""
    listChanged()
  }
  onActiveCategoryChanged: {
    expanded = false
    listChanged()
  }
  onViewChanged: {
    activeCategory = ""
    cursorCategory = ""
    expanded = false
    listChanged()
  }
  spacing: Commons.Style.space(8)

  function categoryName(id) {
    return catalog.t("cpuCategory." + id)
  }

  function inspectCategory(id) {
    if (id && id !== "unidentified") activeCategory = id
  }

  function moveCursor(dx, dy) {
    if (dx < 0 && activeCategory) {
      activeCategory = ""
    } else if (dx) {
      view = dx > 0 ? "categories" : "apps"
    } else if (dy && categoryList) {
      const selectable = categoryRows.filter(row => row.app !== "unidentified")
      const position = selectable.findIndex(row => row.app === cursorCategory)
      const index = Math.min(selectable.length - 1, Math.max(0, position + dy))
      cursorCategory = index < 0 ? "" : selectable[index].app
    }
  }

  function activateCursor() {
    if (categoryList) inspectCategory(cursorCategory)
    else if (activeCategory) activeCategory = ""
    else if (ranks.length > previewCount) expanded = !expanded
  }

  function appName(id) {
    switch (id) {
      case "brave-browser": return "Brave"
      case "codex": return "Codex"
      case "claude": return "Claude CLI"
      case "opencode": return "OpenCode"
      case "com.mitchellh.ghostty": return "Ghostty"
      case "org.wezfurlong.wezterm": return "WezTerm"
      case "org.gnome.Terminal": return "GNOME Terminal"
      case "org.gnome.Console": return "GNOME Console"
      case "org.kde.konsole": return "Konsole"
      case "tsc": return "TypeScript"
      case "eslint": return "ESLint"
      case "foot": return "Foot"
      case "opensnitch-ui": return "OpenSnitch UI"
      case "chromium":
      case "org.chromium.Chromium": return "Chromium"
      case "com.google.Chrome": return "Google Chrome"
      case "firefox":
      case "org.mozilla.firefox": return "Firefox"
      case "app.zen_browser.zen": return "Zen"
      case "com.microsoft.VSCode": return "VS Code"
      case "com.anthropic.Claude": return "Claude Desktop"
      case "steam": return "Steam"
      case "com.onepassword.OnePassword":
      case "1password": return "1Password"
      case "dev.warp.Warp": return "Warp"
      default: return id
    }
  }

  function taskDescription(task) {
    const labels = { script: "pythonScript", module: "pythonModule", inline: "pythonInline", stdin: "pythonStdin" }
    const detail = catalog.t(labels[task.kind])
    const parts = [task.name ? detail.arg(task.name) : detail]
    if (task.parent) parts.push(catalog.t("pythonParent").arg(appName(task.parent)))
    if (task.scope === "gtk-launch" || task.scope === "xdg-terminal-exec")
      parts.push(catalog.t("pythonScope").arg(task.scope))
    return parts.join(" · ")
  }

  function percent(value) {
    if (value > 0 && value < 0.1) return catalog.t("underTenthPercent").arg(Commons.I18n.formatNumber(0.1, 1))
    return catalog.t("percent").arg(Commons.I18n.formatNumber(value, value > 0 && value < 1 ? 1 : 0))
  }

  function time(cpuSeconds) {
    if (cpuSeconds < 1) return catalog.t("underSecond")
    const seconds = Math.round(cpuSeconds)
    const minutes = Math.floor(seconds / 60)
    const n = value => Commons.I18n.formatNumber(value, 0)
    if (minutes >= 60) return catalog.t("hoursMinutes").arg(n(Math.floor(minutes / 60))).arg(n(minutes % 60))
    if (minutes > 0) return catalog.t("minutesSeconds").arg(n(minutes)).arg(n(seconds % 60))
    return catalog.t("seconds").arg(n(seconds))
  }

  ItemLabel {
    width: parent.width
    text: root.catalog.t("appsHeading")
    font.bold: true
    font.pixelSize: Commons.Style.font.title
  }

  Row {
    id: ranges
    width: parent.width
    spacing: Commons.Style.space(4)
    Repeater {
      model: ["live", "recent", "today"]
      delegate: Button {
        required property string modelData
        width: (ranges.width - 2 * ranges.spacing) / 3
        text: root.catalog.t(modelData === "live" ? "now" : modelData === "recent" ? "appsLast15" : "appsToday")
        fontSize: Commons.Style.font.caption
        fontFamily: root.panelFont
        foreground: root.ink
        bordered: true
        selected: root.range === modelData
        onClicked: root.range = modelData
      }
    }
  }

  ItemLabel {
    width: parent.width
    text: root.catalog.t(root.live ? "liveSnapshot" : "appHistoryCaption")
    font.pixelSize: Commons.Style.font.caption
    opacity: 0.72
  }

  ItemLabel {
    width: parent.width
    visible: typeof root.batteryValue === "number"
    text: visible ? root.catalog.t(root.live ? "laptopDraw" : "laptopEnergy").arg(
      root.catalog.t(root.live ? "watts" : "wattHours").arg(Commons.I18n.formatNumber(root.batteryValue, 1))) : ""
    font.pixelSize: Commons.Style.font.caption
  }

  ButtonGroup {
    options: [{value: "apps", label: root.catalog.t("cpuByApp")},
              {value: "categories", label: root.catalog.t("cpuByCategory")}]
    value: root.view
    fontSize: Commons.Style.font.caption
    fontFamily: root.panelFont
    foreground: root.ink
    onChanged: function (mode) { root.view = mode }
  }

  Button {
    visible: root.activeCategory !== ""
    text: root.catalog.t("cpuBackToCategories")
    fontSize: Commons.Style.font.caption
    fontFamily: root.panelFont
    foreground: root.ink
    bordered: true
    onClicked: root.activeCategory = ""
  }

  AppRow {
    visible: root.activeCategory !== ""
    entry: root.categorySummary || null
    label: visible ? root.categoryName(root.activeCategory) : ""
  }

  ItemLabel {
    width: parent.width
    visible: root.ranks.length === 0 && !root.unidentified
    text: root.catalog.t(root.error ? (root.live ? "liveError" : "journalError")
      : root.loading ? (root.live ? "liveLoading" : "journalLoading")
      : root.activeCategory ? "noAppsInCategory"
      : root.live ? "noLiveApps" : root.range === "recent" ? "noRecentAppSamples" : "noAppSamples")
  }

  Repeater {
    model: root.shown
    delegate: AppRow {
      required property var modelData
      entry: modelData
      label: root.categoryList ? root.categoryName(entry.app) : root.appName(entry.app)
      inspectable: root.categoryList && entry.app !== "unidentified"
      highlighted: inspectable && entry.app === root.cursorCategory
      onInspected: root.inspectCategory(entry.app)
    }
  }

  Button {
    visible: !root.categoryList && root.ranks.length > root.previewCount
    text: root.expanded ? root.catalog.t("showFewerApps") : root.catalog.t("showAllApps").arg(Commons.I18n.formatNumber(root.ranks.length, 0))
    fontSize: Commons.Style.font.caption
    fontFamily: root.panelFont
    foreground: root.ink
    bordered: true
    onClicked: root.expanded = !root.expanded
  }

  ItemLabel {
    width: parent.width
    visible: root.activeCategory !== "" && root.categoryRows.some(category => category.app === root.activeCategory
      && category.cpuSeconds - root.ranks.reduce((sum, row) => sum + row.cpuSeconds, 0) > 0.000001)
    text: root.catalog.t("cpuCategoryIncludesTail")
    font.pixelSize: Commons.Style.font.caption
    opacity: 0.72
  }

  PanelSeparator { foreground: root.ink }

  AppRow {
    visible: !!root.unidentified
    entry: root.unidentified || null
    label: root.catalog.t("unidentifiedCpu")
    opacity: 0.75
  }

  ItemLabel {
    width: parent.width
    text: root.catalog.t("appAttribution")
    font.pixelSize: Commons.Style.font.caption
    opacity: 0.7
  }

  component AppRow: Column {
    id: row
    required property var entry
    required property string label
    property bool inspectable: false
    property bool highlighted: false
    signal inspected()
    Accessible.role: inspectable ? Accessible.Button : Accessible.NoRole
    Accessible.name: label
    Accessible.onPressAction: if (inspectable) inspected()
    readonly property bool hasShare: !!entry && typeof entry.share === "number"
    width: root.width
    spacing: Commons.Style.space(3)

    Item {
      width: parent.width
      implicitHeight: Math.max(appLabel.implicitHeight, metric.implicitHeight)
      ItemLabel {
        id: appLabel
        anchors.left: parent.left
        anchors.right: metric.left
        anchors.rightMargin: Commons.Style.space(8)
        text: row.inspectable ? row.label + " ›" : row.label
        color: row.highlighted || hover.hovered ? Commons.Color.accent : root.ink
        font.bold: true
        wrapMode: Text.Wrap
      }
      ItemLabel {
        id: metric
        anchors.right: parent.right
        readonly property string usage: !row.entry ? "" : root.live && typeof row.entry.cpuPercent === "number"
          ? root.catalog.t("coreLoad").arg(root.percent(row.entry.cpuPercent)) : root.time(row.entry.cpuSeconds)
        text: row.hasShare ? root.catalog.t("appMetrics").arg(usage).arg(root.percent(row.entry.share * 100)) : usage
      }
    }

    HoverHandler {
      id: hover
      enabled: row.inspectable
      cursorShape: Qt.PointingHandCursor
    }

    TapHandler {
      enabled: row.inspectable
      onTapped: row.inspected()
    }

    ItemLabel {
      width: row.width
      visible: !!row.entry && row.entry.estimatedChildSeconds > 0
      text: visible ? root.catalog.t("estimatedChildShare").arg(
        root.percent(100 * row.entry.estimatedChildSeconds / row.entry.cpuSeconds)) : ""
      font.pixelSize: Commons.Style.font.caption
      opacity: 0.78
    }

    Repeater {
      model: root.live && row.entry ? row.entry.pythonTasks || [] : []
      delegate: ItemLabel {
        required property var modelData
        width: row.width
        text: root.taskDescription(modelData)
        font.pixelSize: Commons.Style.font.caption
        wrapMode: Text.Wrap
        opacity: 0.78
      }
    }

    ItemLabel {
      width: row.width
      visible: root.live && !!row.entry && row.entry.morePythonTasks > 0
      text: visible ? root.catalog.t("pythonMoreTasks").arg(Commons.I18n.formatNumber(row.entry.morePythonTasks, 0)) : ""
      font.pixelSize: Commons.Style.font.caption
      opacity: 0.78
    }

    Rectangle {
      visible: row.hasShare
      width: parent.width
      height: Commons.Style.space(4)
      radius: height / 2
      color: Qt.rgba(root.ink.r, root.ink.g, root.ink.b, 0.12)
      Rectangle {
        width: parent.width * (row.hasShare ? row.entry.share : 0)
        height: parent.height
        radius: parent.radius
        color: Commons.Color.accent
      }
    }
  }

  component ItemLabel: Text {
    textFormat: Text.PlainText
    wrapMode: Text.WordWrap
    color: root.ink
    font.family: root.panelFont
    font.pixelSize: Commons.Style.font.bodySmall
  }
}
