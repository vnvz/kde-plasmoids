# Peek Desktop

A thin Windows 11-style show-desktop strip for the panel corner, replacing the
stock *Show Desktop* applet, which always takes a full panel-height square.

- 16 px wide, with a faint 1 px divider in its middle and a soft fill on hover.
- **Click:** toggles KWin's own *Show Desktop*
  (`qdbus6 org.kde.kglobalaccel /component/kwin invokeShortcut 'Show Desktop'`),
  so KWin restores the windows on the next click.

The strip is drawn as the applet's `fullRepresentation`: with only a
`compactRepresentation` and no popup, Plasma never created the compact item and
the applet stayed empty.
