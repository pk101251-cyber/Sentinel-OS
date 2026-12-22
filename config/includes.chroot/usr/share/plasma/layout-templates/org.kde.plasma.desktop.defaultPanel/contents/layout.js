// Sentinel OS default panels: a Windows 11 style layout.
//   * a centered, floating dock with the Start button and pinned/running apps
//   * a small floating panel at the bottom right with the tray and clock
// Every cosmetic property is wrapped in try/catch so an unsupported option on this Plasma
// version can never leave the user without a panel.

function safe(fn) {
    try {
        fn();
    } catch (e) {
        // ignore
    }
}

var launchers = [
    "applications:firefox-esr.desktop",
    "applications:chromium.desktop",
    "applications:org.kde.dolphin.desktop",
    "applications:org.kde.konsole.desktop",
    "applications:systemsettings.desktop"
].join(",");

// ---- Centered dock -------------------------------------------------------
var dock = new Panel();
dock.location = "bottom";
dock.height = 48;
safe(function () { dock.alignment = "center"; });
safe(function () { dock.lengthMode = "fit"; });
safe(function () { dock.floating = true; });
safe(function () { dock.hiding = "none"; });

var start = dock.addWidget("org.kde.plasma.kickoff");
safe(function () {
    start.currentConfigGroup = ["General"];
    start.writeConfig("icon", "sentinel-os");
});

var tasks = dock.addWidget("org.kde.plasma.icontasks");
safe(function () {
    tasks.currentConfigGroup = ["General"];
    tasks.writeConfig("launchers", launchers);
});

// ---- Tray and clock, bottom right ---------------------------------------
var tray = new Panel();
tray.location = "bottom";
tray.height = 48;
safe(function () { tray.alignment = "right"; });
safe(function () { tray.lengthMode = "fit"; });
safe(function () { tray.floating = true; });
safe(function () { tray.hiding = "none"; });

tray.addWidget("org.kde.plasma.systemtray");
var clock = tray.addWidget("org.kde.plasma.digitalclock");
safe(function () {
    clock.currentConfigGroup = ["Appearance"];
    clock.writeConfig("showDate", "true");
    clock.writeConfig("dateDisplayFormat", "BesideTime");
});

// ---- Wallpaper ------------------------------------------------------------
safe(function () {
    var ds = desktops();
    for (var i = 0; i < ds.length; i++) {
        ds[i].wallpaperPlugin = "org.kde.image";
        ds[i].currentConfigGroup = ["Wallpaper", "org.kde.image", "General"];
        ds[i].writeConfig("Image", "file:///usr/share/wallpapers/SentinelOS/contents/images/1920x1080.png");
    }
});
