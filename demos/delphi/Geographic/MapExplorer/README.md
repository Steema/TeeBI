# TeeChart Map Explorer

Map Explorer is a Delphi VCL demo for browsing TeeChart maps, inspecting polygons, and exploring administrative subdivisions. The executable embeds the maps and runs without a TeeBI installation or a configured data store.

## Build the demo

1. Open `MapExplorer.dproj` in Delphi. Use a TeeChart Pro version that includes `wmSpainMunicipalities`, `wmPolandMunicipalities`, `wmEU27`, and `wmG20Countries`.
2. If you build TeeChart from source, regenerate the units with the updated TeeRecompile. Add the generated `VCL` directory to the unit search, include, and resource paths. Also add `VCL\TeeWorld` to the resource path (`-R`).
3. Keep `MapHierarchy.inc` alongside `MapExplorerForm.pas`. Build and run the project.

## Browse maps

The viewer opens on **World**. Countries with their own maps appear in blue and have an arrow in the list. Countries without a map appear in grey. Use the checkbox to list only countries with maps.

Double-click a country on the map or in the list to open its main map. The map selector and map search then show only that country's layers. Use **Back to World** to restore the full gallery. The **Borders** checkbox controls the series pen and retains its setting when you switch maps.

The map selector uses the entries in `TWorldMap` and their gallery titles. Filter by map name or regional layer code. Clear the filter to see all maps in the current selection.

## Explore subdivisions

An arrow next to an entity indicates that you can open a more detailed map. Double-click the polygon or its list entry to show only its subdivisions. The map fits the selected area, and the entity list, search, and CSV export follow the same filter.

For example, open **Catalonia Vegueries**, double-click **Girona**, then double-click **Gironès** to see its 27 municipalities. **Previous level** restores the preceding map, selection, and search. If you open Anoia from a specific vegueria, you see only the municipalities that belong to that vegueria.

On the full maps of Spain's autonomous communities, provinces, and municipalities, a single click in Catalonia opens the vegueries. Use **Back to Spain** to return to the previous Spanish layer. To select a Catalan entity without switching maps, use the list.

The Canary Islands appear in an inset below the Balearic Islands. This changes their display position only. The original coordinates remain intact.

## Find and inspect entities

- Search by name or code. Exact matches take priority. Search ignores case and accents, so `Girones` finds `Gironès`. Use the arrow keys to move through matches.
- On World and country group maps, search for Spain using `ES`, `ESP`, or `724`. Use codes to distinguish entities with the same name.
- Click a polygon or list entry to highlight all its parts in orange. For regional entities, the status bar shows the code, main polygon index, and number of parts.
- Drag from left to right to zoom in. Use **Reset** to restore the initial view of the current map.
- Use **Zoom** to fit all parts of the selected entity. Double-clicking an entity without a more detailed map also zooms in.
- **Copy** places the name and codes on the clipboard. **CSV** saves the filtered rows in UTF-8. Import code columns as text to preserve leading zeros.

## Data and coverage

The historical Algeria map shows 48 wilayas. The current Geo table has 69. The Morocco map excludes Western Sahara, a disputed territory. It covers parts of MA-10 and MA-11 and omits MA-12.

Administrative divisions follow the TeeBI Geo dataset. District coverage in India is partial. The Russia layer contains 83 federal subjects and excludes Crimea and Sevastopol. The Netherlands layer covers the 12 European provinces.

`MapHierarchy.inc` stores parent-child relationships without duplicating shapefiles. US counties use FIPS codes. Some links in the legacy China and Australia maps rely on polygon overlap. Unmatched polygons remain available in the full layer.

**European Union (EU-27)** shows the 27-member group. The historical **Europe 15** and **Europe 28** views remain available. Country groups reuse the TeeWorld geometry and display only their members.

Include `TeeRegionalMaps.md` with distributions. It contains the sources and notices for the regional layers.

## Run the checks

Compile `MapExplorerChecks.dpr` with the same paths as Map Explorer and run the resulting executable. The checks render the gallery, verify country groups, simulate clicks at known coordinates, and test navigation between levels.

At Girona, the checks expect municipality code `170792`, county code `20` for Gironès, and vegueria code `02` for Girona. A failed check returns a nonzero exit code.
