# TeeChart Map Explorer

Map Explorer is a Delphi VCL demo for browsing TeeChart maps, inspecting polygons, and exploring administrative subdivisions. The executable embeds the maps and runs without a TeeBI installation or a configured data store.

## Build the demo

1. Open `MapExplorer.dproj` in Delphi. Use matching TeeChart Pro and TeeBI sources. The project includes the repository’s `sources` directory in its unit search path.
2. If you build TeeChart from source, regenerate the units with the updated TeeRecompile. Add the generated `VCL` directory to the unit search, include, and resource paths. Also add `VCL\TeeWorld` to the resource path (`-R`).
3. Keep `MapHierarchy.inc` alongside `MapExplorerForm.pas`. Build and run the project.

## Explore Geo data

The **Map** tab opens in English. Use the language selector in the toolbar to switch to Catalan for the current session. Names from the map gallery and Geo data retain their source spelling. Switch to **Geo** to inspect the records for the current entity list. The first option in the table selector follows the map, including the selected administrative area and sidebar search. Select a row to highlight its polygon on the map. Selecting a sidebar entry moves the grid to the matching row.

The linked grid keeps the list order. It matches records by identifier, or by name for the legacy China prefecture layer. A missing or ambiguous match is marked **No record**. Choose a table directly to browse every record, including administrative levels without a map. The search box above the grid filters across all columns. Select **Map selection** to resume following the map.

Use the latest Geo pair for full coverage. The legacy Australia Counties map uses Australia / MapAreas. Its internal IDs refer to the main shape index and are checked against the shape name. Rebuild this table if the legacy geometry order changes. Australia / Counties remains available separately. The China layer distinguishes repeated names using the parent province and shape location. World includes two non-country records from MapFeatures. Their country-only fields stay blank.

Geo data loads on first use. Keep the matching `Geo.bi` and `Geo.databi` files beside the executable or in the repository’s `sampledata` folder. The map viewer works without these files. The grid is read-only. The sidebar CSV button exports the map list.

## Browse maps

The viewer opens on **World**. Hover over a polygon to see its name. The hand cursor marks clickable areas. Countries with their own maps appear in blue and have an arrow in the list. Countries without a map appear in grey. Use the checkbox to list only countries with maps.

Double-click a country on the map or in the list to open its main map. The map selector and map search then show only that country's layers. Use **Back to World** to restore the full gallery. The **Borders** checkbox controls the series pen and retains its setting when you switch maps.

The map selector uses the entries in `TWorldMap` and their gallery titles. Filter by map name or regional layer code. Clear the filter to see all maps in the current selection.

## Explore subdivisions

An arrow next to an entity indicates that you can open a more detailed map. Double-click the polygon or its list entry to show only its subdivisions. The map fits the selected area, and the entity list, search, and CSV export follow the same filter.

For example, open **Catalonia Vegueries**, double-click **Girona**, then double-click **Gironès** to see its 27 municipalities. **Previous level** restores the preceding map, selection, and search. If you open Anoia from a specific vegueria, you see only the municipalities that belong to that vegueria.

On the full maps of Spain's autonomous communities, provinces, and municipalities, a single click in Catalonia opens the vegueries. Use **Back to Spain** to return to the previous Spanish layer. To select a Catalan entity without switching maps, use the list.

The Canary Islands appear in an inset below the Balearic Islands. This changes their display position only. The original coordinates remain intact.

### Philippines

The four levels cover 17 regions, 88 province-level entries, 1,641 municipalities and cities, and 42,047 barangays. Double-click the National Capital Region, Metropolitan Manila First District, and City of Manila to see its 899 barangays. The last two levels use the parent P-code prefix for filtering. Use the full P-code to distinguish repeated names.

### France, UK, Netherlands and Chile

- France opens on the 27 historical regions in Geo. Select a metropolitan region, then a department to see its communes. The five overseas regions open their communes directly because the original department map covers metropolitan France only. The overseas inset changes display positions only. The municipality layer uses 2024 boundaries.
- The UK opens on 12 NUTS 1 areas grouped from the existing county layer. These reflect the historical county coverage in Geo.
- The Netherlands links European provinces to the 390 municipalities in the 2016 edition. Caribbean territories are outside this layer.
- Chile links 16 regions to 56 provinces and 345 communes.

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

## Geo coverage audit

The reverse audit compares Geo rows with the main polygons linked in Map Explorer. A match means there is a selectable entry for that record at the same level. It does not certify boundary accuracy or imply that a country has its own subdivision layer. Multipart polygons count once. Country groups and alternative views share records.

- [GeoCoverage.csv](GeoCoverage.csv) summarizes 173 geographic tables. China and South Korea type lists, USA population data, continents, and non-country map features are outside this comparison. Australian counties are matched through MapAreas.CountyCode.
- [GeoPartialLayers.csv](GeoPartialLayers.csv) lists 81 unmatched entries in 13 partially covered tables.
- [GeoMissingLevels.zip](GeoMissingLevels.zip) contains a UTF-8 CSV with the 18,880 rows in the 7 tables without a dedicated layer. Import codes as text to preserve leading zeroes.

The municipality layers for Belgium and Colombia only include matching source codes. Belgium omits Bastenaken (Bastogne) and Bertogne because the source groups them under one code. Colombia omits Nuevo Belén de Bajirá because the source lacks a separate polygon. See TeeRegionalMaps.md for attribution and other differences.

## Run the checks

Compile `MapExplorerChecks.dpr` with the same paths as Map Explorer. Make the Geo files available as described above. The checks open each Geo table and compare the linked grid with the map list. The checks render the gallery, verify country groups, simulate clicks at known coordinates, and test navigation between levels.

At Girona, the checks expect municipality code `170792`, county code `20` for Gironès, and vegueria code `02` for Girona. A failed check returns a nonzero exit code.
