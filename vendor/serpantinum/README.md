# Serpantinum widget imports

Lunara bundles the 41 faces listed in Serpantinum’s widget registry at this revision, plus their shared renderers and English strings. It also uses Serpantinum’s wallpaper transition shader. GLSL and QSB files live in Lunara’s asset tree.

[Serpantinum source revision](https://github.com/ilyamiro/serpantinum/tree/916ec606ebf14aee128b2f1ba2a62f2791b86fbc) · [Upstream AGPL license](LICENSE.md)

The widget adapter uses [Serpantinum’s Matugen role aliases](https://github.com/ilyamiro/serpantinum/blob/916ec606ebf14aee128b2f1ba2a62f2791b86fbc/src/assets/matugen/templates/serpantinum_matugen_colors.json.template) with Lunara’s resolved Material colors.

Local adapters supply Lunara’s theme, clock, weather, system telemetry, and MPRIS. The visualizer reads Cava while a desktop widget requests spectrum data. The GitHub, Notes, and User faces adapt settings and actions to Lunara. The GitHub face uses the upstream contribution data sources for a username the user supplies. Lyrics uses upstream lookup services or a local lyrics file.
