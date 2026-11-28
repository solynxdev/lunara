pragma Singleton
import Quickshell
import QtQuick

QtObject {
    readonly property var apps: {
        const source = DesktopEntries.applications.values || [];
        const entries = source.filter((entry) => !entry.noDisplay);
        entries.sort((a, b) => String(a.name || a.id || "").localeCompare(String(b.name || b.id || "")));
        return entries.map((entry) => ({
            kind: "app",
            id: entry.id || entry.name || "",
            name: entry.name || entry.id || "Application",
            desc: entry.genericName || entry.comment || "Application",
            glyph: "",
            searchName: String(entry.name || entry.id || "Application").toLowerCase(),
            searchDetails: [entry.genericName || entry.comment || "Application", entry.keywords, entry.execString].join(" ").toLowerCase(),
            entry: entry
        }));
    }

    function search(query) {
        const term = query.trim().toLowerCase();
        if (!term)
            return apps;
        const matched = [];
        for (const app of apps) {
            const score = matchScore(term, app.searchName, app.searchDetails + " " + app.id.toLowerCase());
            if (score > 0)
                matched.push(Object.assign({ score }, app));
        }
        matched.sort((left, right) => right.score - left.score || left.name.localeCompare(right.name));
        return matched;
    }

    function matchScore(query, n, d) {
        if (n === query)
            return 100;
        if (n.startsWith(query))
            return 80;
        if (n.split(/[\s\-_.]+/).some((word) => word.startsWith(query)))
            return 60;
        if (n.indexOf(query) >= 0)
            return 45;
        if (d.indexOf(query) >= 0)
            return 25;
        return 0;
    }
}
