# Geo entity sources

Geo.bi stores the schema and Geo.databi stores the values. Update both files together.
Under GEO / Entities, New IDs are text to preserve leading zeroes. Foreign keys match the parent column type, including integer province IDs in Spain and Italy.
Each foreign key references the parent table's ID through Master.

| Entity | Tables and coverage | Source and identifiers |
| --- | --- | --- |
| Andorra | Parishes (7) | [ISO 3166-2 via pycountry](https://github.com/pycountry/pycountry/blob/main/src/pycountry/databases/iso3166-2.json), full AD codes |
| Argentina | Provinces (24 including the autonomous city), Departments (529 including partidos and comunas) | [IGN via Georef](https://www.argentina.gob.ar/georef/descarga-de-la-base-completa), province and department IDs. Type preserves the category. |
| Catalonia | Vegueries (8 plus Aran, code 00), Comarques (42 plus Aran), Municipis (947) | [Idescat](https://www.idescat.cat/codis/?id=50&n=84) and [Generalitat](https://analisi.transparenciacatalunya.cat/d/5ryy-c5zw). Aiguafreda follows Law 7/2025. Anoia spans two vegueries, so use Municipis.Vegueria for municipal totals. |
| Colombia | Departments (33 including Bogotá), Municipalities (1,122 including 18 non-municipalized areas and one island) | [DANE DIVIPOLA](https://www.datos.gov.co/d/gdxc-w37w), 30 December 2024. Type distinguishes the three categories. |
| Ghana | Regions (16) | [World Bank Official Boundaries](https://datacatalog.worldbank.org/search/dataset/0038272/world-bank-official-boundaries), WB_GAD_ADM1, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). WorldBankID preserves the source identifier. ID uses ISO 3166-2 via pycountry. |
| Kenya | Counties (47) | [World Bank Official Boundaries](https://datacatalog.worldbank.org/search/dataset/0038272/world-bank-official-boundaries), WB_GAD_ADM1, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). WorldBankID preserves the source identifier. ID uses ISO 3166-2 via pycountry. |
| Senegal | Regions (14) | [World Bank Official Boundaries](https://datacatalog.worldbank.org/search/dataset/0038272/world-bank-official-boundaries), WB_GAD_ADM1, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). WorldBankID preserves the source identifier. ID uses ISO 3166-2 via pycountry. |
| Benin | Departments (12) | [World Bank Official Boundaries](https://datacatalog.worldbank.org/search/dataset/0038272/world-bank-official-boundaries), WB_GAD_ADM1, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). WorldBankID preserves the source identifier. ID uses ISO 3166-2 via pycountry. |
| Cameroon | Regions (10) | [World Bank Official Boundaries](https://datacatalog.worldbank.org/search/dataset/0038272/world-bank-official-boundaries), WB_GAD_ADM1, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). WorldBankID preserves the source identifier. ID uses ISO 3166-2 via pycountry. |
| Ethiopia | Regions (14) | [World Bank Official Boundaries](https://datacatalog.worldbank.org/search/dataset/0038272/world-bank-official-boundaries), WB_GAD_ADM1, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). World Bank IDs. ETH010 uses the label South Ethiopia. |
| Gabon | Provinces (9) | [World Bank Official Boundaries](https://datacatalog.worldbank.org/search/dataset/0038272/world-bank-official-boundaries), WB_GAD_ADM1, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). WorldBankID preserves the source identifier. ID uses ISO 3166-2 via pycountry. |
| Lesotho | Districts (10) | [World Bank Official Boundaries](https://datacatalog.worldbank.org/search/dataset/0038272/world-bank-official-boundaries), WB_GAD_ADM1, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). WorldBankID preserves the source identifier. ID uses ISO 3166-2 via pycountry. |
| Namibia | Regions (14) | [World Bank Official Boundaries](https://datacatalog.worldbank.org/search/dataset/0038272/world-bank-official-boundaries), WB_GAD_ADM1, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). WorldBankID preserves the source identifier. ID uses ISO 3166-2 via pycountry. |
| Rwanda | Provinces (5) | [World Bank Official Boundaries](https://datacatalog.worldbank.org/search/dataset/0038272/world-bank-official-boundaries), WB_GAD_ADM1, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). WorldBankID preserves the source identifier. ID uses ISO 3166-2 via pycountry. |
| Tanzania | Regions (31) | [World Bank Official Boundaries](https://datacatalog.worldbank.org/search/dataset/0038272/world-bank-official-boundaries), WB_GAD_ADM1, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). WorldBankID preserves the source identifier. ID uses ISO 3166-2 via pycountry. |
| Togo | Regions (5) | [World Bank Official Boundaries](https://datacatalog.worldbank.org/search/dataset/0038272/world-bank-official-boundaries), WB_GAD_ADM1, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). WorldBankID preserves the source identifier. ID uses ISO 3166-2 via pycountry. |
| Tunisia | Governorates (24) | [World Bank Official Boundaries](https://datacatalog.worldbank.org/search/dataset/0038272/world-bank-official-boundaries), WB_GAD_ADM1, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). WorldBankID preserves the source identifier. ID uses ISO 3166-2 via pycountry. |
| Uganda | Regions (4) | [World Bank Official Boundaries](https://datacatalog.worldbank.org/search/dataset/0038272/world-bank-official-boundaries), WB_GAD_ADM1, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). WorldBankID preserves the source identifier. ID uses ISO 3166-2 via pycountry. |
| Zambia | Provinces (10) | [World Bank Official Boundaries](https://datacatalog.worldbank.org/search/dataset/0038272/world-bank-official-boundaries), WB_GAD_ADM1, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). WorldBankID preserves the source identifier. ID uses ISO 3166-2 via pycountry. |
| Zimbabwe | Provinces (10) | [World Bank Official Boundaries](https://datacatalog.worldbank.org/search/dataset/0038272/world-bank-official-boundaries), WB_GAD_ADM1, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). WorldBankID preserves the source identifier. ID uses ISO 3166-2 via pycountry. |
| Eswatini | Regions (4) | [World Bank Official Boundaries](https://datacatalog.worldbank.org/search/dataset/0038272/world-bank-official-boundaries), WB_GAD_ADM1, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). WorldBankID preserves the source identifier. ID uses ISO 3166-2 via pycountry. |
| India | Districts (693), State links to States.ID | [Survey of India via OCHA COD-AB](https://data.humdata.org/dataset/cod-ab-ind), CC BY 3.0 IGO. ADM2 P-codes. Partial coverage excludes disputed and unsplit areas. Dadra and Nagar Haveli and Daman and Diu follow the separate Geo IDs. |
| Israel | Districts (6) | ISO 3166-2 IDs via pycountry. LocalName (Hebrew), Arabic and WikidataID via [Wikidata P300](https://www.wikidata.org/wiki/Property:P300) (CC0). WorldBankID and adapted English names from [World Bank Official Boundaries ADM1](https://datacatalog.worldbank.org/search/dataset/0038272/world-bank-official-boundaries), December 2026, CC BY 4.0. |
| Nigeria | States (37 including the Federal Capital Territory), Local Government Areas (774) | [OCHA COD-AB v01](https://data.humdata.org/dataset/cod-ab-nga), P-codes. Office for the Surveyor General of the Federation of Nigeria (OSGOF), Ehealth, United Nations Cartographic Section (UNCS). CC BY-IGO. Extracted names, codes and parent links. Ward coverage is partial and omitted. |
| Pakistan | Provinces (7 including the federal capital territory and two Pakistan-administered areas) | [ISO 3166-2 via pycountry](https://github.com/pycountry/pycountry/blob/main/src/pycountry/databases/iso3166-2.json), full PK codes. Type distinguishes the categories. |
| Poland | Voivodeships (16), Counties (380), Municipalities (2,479) | [GUS TERYT](https://eteryt.stat.gov.pl/) via [TERC snapshot](https://github.com/KGPSP/SGR-ANALIZA/tree/main/materialy_referencyjne/teryt-referencyjny-2026-07-17/csv). Concatenated codes of 2, 4 and 7 digits. Only RODZ 1–3 count as municipalities. |
| Saudi Arabia | Regions (13) | ISO 3166-2 IDs via pycountry. LocalName (Arabic) and WikidataID via [Wikidata P300](https://www.wikidata.org/wiki/Property:P300) (CC0). WorldBankID and adapted English names from [World Bank Official Boundaries ADM1](https://datacatalog.worldbank.org/search/dataset/0038272/world-bank-official-boundaries), December 2026, CC BY 4.0. |
| South Korea | Districts (250), Province links to Provinces.ID | [UNHCR via OCHA COD-AB](https://data.humdata.org/dataset/cod-ab-kor), gisdeveloper.co.kr, 2023, CC BY 3.0 IGO. ADM2 P-codes. Geo uses 49 for Jeju and 50 for Sejong. |
| Turkey | Provinces (81), Districts (973) | [TürkiyeAPI](https://api.turkiyeapi.dev/v1/provinces), two-digit province codes and district IDs. |
| United Arab Emirates | Emirates (7) | ISO 3166-2 IDs via pycountry. LocalName (Arabic) and WikidataID via [Wikidata P300](https://www.wikidata.org/wiki/Property:P300) (CC0). WorldBankID and adapted English names from [World Bank Official Boundaries ADM1](https://datacatalog.worldbank.org/search/dataset/0038272/world-bank-official-boundaries), December 2026, CC BY 4.0. |

## Europe and the South Caucasus

The 39 additional layers contain 553 entries, including six single-territory outlines. Simplified boundaries, adapted labels and WorldBankID values come from [World Bank Official Boundaries](https://datacatalog.worldbank.org/search/dataset/0038272/world-bank-official-boundaries), December 2026, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Retain attribution when redistributing. Finland, Greece, Hungary and Luxembourg use ADM2. The remaining layers use ADM1.

IDs use ISO 3166-2 via pycountry where matched, World Bank codes for unmatched subdivisions and alpha-2 codes for outlines. English labels and WikidataID use [Wikidata P300](https://www.wikidata.org/wiki/Property:P300) and [P298](https://www.wikidata.org/wiki/Property:P298) where matched (CC0). LocalName retains source names or transcriptions.

WorldBankID joins component codes with a vertical bar for Uusimaa and Madona. Finland includes Åland (FI-01, ALA001). Greece lists Mount Athos separately. Ukraine includes Crimea and Sevastopol as in the source. Montenegro uses the historical 21-unit edition. See TeeRegionalMaps.md for coverage by layer.

## Additional entities and municipal tables

English table names follow the existing schema. Name uses local spelling where available. Alias stores the Latin-script source label for bilingual rows. Coverage reflects each source edition, including historical boundaries.

### European municipalities

[Eurostat LAU workbook](https://ec.europa.eu/eurostat/web/nuts/local-administrative-units), file labelled 2025, PERIOD 2024 in the imported sheets. National codes and names were extracted and linked to Geo. [ISO 3166-2 via pycountry](https://github.com/pycountry/pycountry/blob/main/src/pycountry/databases/iso3166-2.json) supplies parent names and codes for Austria, Belgium, Denmark and Sweden.

- Austria has 9 states and 2,093 municipalities. Belgium has 3 regions and 581 municipalities. The province layer contains 10 provinces and Brussels as a separate equivalent grouping.
- Denmark has 5 regions and 98 municipalities, excluding Christiansø. Sweden has 21 counties and 290 municipalities.
- [Kartverket](https://api.kartverket.no/kommuneinfo/v1/kommuner) supplies Norway's 357 municipalities and [15 counties](https://api.kartverket.no/kommuneinfo/v1/fylker).
- Spain has 8,132 municipalities. France has 34,935 communes after excluding Saint-Martin, a separate collectivity. Department codes 971–974 and 976 were added. Existing French regions retain their historical definitions.
- Italy has 7,896 municipalities. Province 111 (Sud Sardegna) was added for this edition. Historical provinces 104–107 remain in Geo.
- Portugal has 308 municipalities from [Central de Dados](https://github.com/centraldedados/codigos_postais/blob/master/data/concelhos.csv) and 3,092 LAU parishes. Island codes 31–32 map to Madeira (30) and 41–49 to the Azores (20).

### Bilingual hierarchies

- [Bangladesh Geocode](https://github.com/nuhil/bangladesh-geocode) supplies BBS codes, Bengali and English names for 8 divisions, 64 districts and 495 upazilas.
- Algeria.Provinces48 uses historical boundaries from [World Bank Official Boundaries](https://datacatalog.worldbank.org/search/dataset/0038272/world-bank-official-boundaries), WB_GAD_ADM1, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). IDs and names follow the original 48 wilayas. WorldBankID preserves the source key.
- [Algeria Wilayas](https://github.com/islam-re/Algeria-wilayas) supplies 69 provinces, 587 districts and 1,541 municipalities under the 2026 reform. Only province IDs are source codes. District and municipality IDs are internal keys combining the parent ID and source ASCII name.
- The TeeChart Morocco layer uses [World Bank Official Boundaries](https://datacatalog.worldbank.org/search/dataset/0038272/world-bank-official-boundaries), WB_GAD_ADM1, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Western Sahara is excluded. MA-10 and MA-11 are partial and MA-12 has no geometry.
- Morocco follows ISO 3166-2, including its territorial scope, with 12 regions and 75 provinces or prefectures. ISO labels remain in Alias. Arabic forms for Morocco and Egyptian governorates and districts were transcribed for this sample and still need official spelling verification. Egyptian subdistricts use source Arabic labels. Thailand uses the source Thai labels.

### Humanitarian boundary datasets

[OCHA COD-AB](https://data.humdata.org/dataset/cod-ab-global), version 01, CC BY-IGO. Extracted names, P-codes and parent relationships. These are dataset identifiers and snapshots, not national registers. Only country-prefixed records were included. Coverage includes statistical equivalents such as cities and areas outside local jurisdiction. New Zealand's territorial areas are split by region. Venezuela's partial parish layer was omitted.

| Source | Levels and counts | Data providers |
| --- | --- | --- |
| [Chile](https://data.humdata.org/dataset/cod-ab-chl) | Regions (16), Provinces (56), Communes (345) | La Biblioteca del Congreso Nacional de Chile (BCN) |
| [Peru](https://data.humdata.org/dataset/cod-ab-per) | Departments (25), Provinces (196), Districts (1873) | Instituto Geográfico Nacional - IGN |
| [Venezuela](https://data.humdata.org/dataset/cod-ab-ven) | States (25), Municipalities (336) | Instituto Nacional de Estadística |
| [Vietnam](https://data.humdata.org/dataset/cod-ab-vnm) | Provinces (34), Communes (3317) | Vietnam Department of Surveying, Mapping and Geographic Information - Ministry of Agriculture and Environment |
| [Philippines](https://data.humdata.org/dataset/cod-ab-phl) | Regions (17), Provinces (88), Municipalities (1641), Barangays (42047) | National Mapping and Resource Information Authority (NAMRIA), Philippines Statistics Authority (PSA) |
| [Thailand](https://data.humdata.org/dataset/cod-ab-tha) | Provinces (77), Districts (928), Subdistricts (7425) | Royal Thai Survey Department |
| [Egypt](https://data.humdata.org/dataset/cod-ab-egy) | Governorates (27), Districts (402), Subdistricts (5866) | CAPMAS; SALB |
| [New Zealand](https://data.humdata.org/dataset/cod-ab-nzl) | Regions (17), Territorial Areas (80) | SALB |

### First-level subdivisions without map geometry

[ISO 3166-2 via pycountry 26.2.16](https://github.com/pycountry/pycountry/blob/26.2.16/src/pycountry/databases/iso3166-2.json) supplies the full subdivision code (ID), name or transliteration (Name) and subdivision category (Type). The six tables cover 97 entries. Capital jurisdictions are distinguished by Type.

| Entity | Table | Coverage |
| --- | --- | --- |
| Greenland | Municipalities | 5 municipalities and one aggregate of unincorporated areas. |
| Bolivia | Departments | 9 departments |
| Uruguay | Departments | 19 departments |
| Paraguay | Departments | 17 departments and Asunción |
| Ecuador | Provinces | 24 provinces |
| Mongolia | Provinces | 21 aimags and Ulaanbaatar |

### Second-level subdivisions

The parent column references the ID of the corresponding department or province in Geo. Codes are source identifiers, not ISO 3166-2 codes. Boundaries are simplified for display.

OCHA Common Operational Datasets via HDX, [CC BY 3.0 IGO](https://creativecommons.org/licenses/by/3.0/igo/), using ADM2 P-codes and ADM1 links. No endorsement implied.

* [Bolivia](https://data.humdata.org/dataset/cod-ab-bol) Ministry of Development Planning, 112 provinces.
* [Paraguay](https://data.humdata.org/dataset/cod-ab-pry) DGEEC / INE, 263 districts.
* [Ecuador](https://data.humdata.org/dataset/cod-ab-ecu) INEC, 2019 snapshot, 221 cantons. Excludes three undelimited areas without a province and predates Sevilla Don Bosco.
* [Mongolia](https://data.humdata.org/dataset/cod-ab-mng) National Statistical Office, 330 soums and nine capital districts.

[Uruguay IDE](https://visualizador.ide.uy/geonetwork/static/api/records/82c71a84-97ac-4cf1-8ac9-c0296b2383ad), municipios_20250507, Corte Electoral, [Licencia de Datos Abiertos de Uruguay](https://www.gub.uy/agencia-gobierno-electronico-sociedad-informacion-conocimiento/sites/agencia-gobierno-electronico-sociedad-informacion-conocimiento/files/documentos/publicaciones/licencia_de_datos_abiertos_0.pdf). 136 municipalities with cod_muni identifiers and normalized capitalization. Non-municipal areas are omitted.

### Guyana and Suriname

Guyana (10 regions) and Suriname (10 districts) use ISO 3166-2 identifiers and names from pycountry. Geometry from [World Bank Official Boundaries](https://datacatalog.worldbank.org/search/dataset/0038272/world-bank-official-boundaries), WB_GAD_ADM1, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/), simplified with shared borders preserved.

### Papua New Guinea and Central America

Papua New Guinea (22), Belize (6), Costa Rica (7), Guatemala (22), Honduras (18), Nicaragua (17), Panama (13) and El Salvador (14) use ISO 3166-2 identifiers and names from pycountry. Geometry from [World Bank Official Boundaries](https://datacatalog.worldbank.org/search/dataset/0038272/world-bank-official-boundaries), WB_GAD_ADM1, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/), simplified with shared borders preserved.

Papua New Guinea includes Bougainville and the National Capital District. Nicaragua includes both autonomous regions. Panama follows the 10 provinces and three indigenous regions of this source. Naso Tjër Di (PA-NT) is not separately delineated.

### Caribbean, Africa and Middle East

The following layers use [World Bank Official Boundaries](https://datacatalog.worldbank.org/search/dataset/0038272/world-bank-official-boundaries), WB_GAD_ADM1, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Shared boundaries are simplified for display.

Antigua and Barbuda (8), Bahamas (32), Cuba (16), Dominican Republic (32), Haiti (10), Jamaica (14), Saint Kitts and Nevis (14), Barbados (11), Grenada (7), Saint Lucia (10), Trinidad and Tobago (15), Saint Vincent and the Grenadines (6), Dominica (10), US Virgin Islands (3), Angola (21), Burundi (5), Botswana (10), Ivory Coast (14), DR Congo (26), Republic of the Congo (12), Djibouti (6), Guinea (8), Gambia (8), Guinea Bissau (9), Liberia (15), Madagascar (24), Mozambique (11), Mauritania (15), Malawi (3), Niger (8), Sudan (18), South Sudan (12), Sierra Leone (5), Somalia (18), Chad (23), Cabo Verde (22), Comoros (3), Afghanistan (34), Iran (31), Iraq (18), Jordan (12), Kuwait (6), Lebanon (8), Oman (11), Syria (14), Yemen (22), Turks and Caicos Islands (6).

These are source snapshots. Iraq has 18 governorates in this edition, without a separate Halabja. South Sudan includes two administrative areas alongside the states. Botswana uses the district layer. Group titles describe the main subdivision type. The Type field distinguishes exceptions.

Additional layers via OCHA HDX, [CC BY 3.0 IGO](https://creativecommons.org/licenses/by/3.0/igo/), simplified and linked to Geo. No endorsement implied.

* [Palestine](https://data.humdata.org/dataset/cod-ab-pse), Palestinian Authority Ministry of Planning, 16 governorates (ADM2). Latrun is not assigned to a governorate.
* [Qatar](https://data.humdata.org/dataset/cod-ab-qat), Qatar Planning and Statistics Authority, eight municipalities.
* [Bahrain](https://data.humdata.org/dataset/cod-ab-bhr), Bahrain Ministry of Municipalities Affairs & Urban Planning, four governorates.

Names and codes use ISO 3166-2 via pycountry where matched. Angola, Burundi, Gambia, Madagascar, South Sudan, the US Virgin Islands and the Turks and Caicos Islands use source identifiers prefixed with the country code and -WB- instead of ISO subdivision codes.

### Source license notices

The MIT License (MIT)

Copyright (c) 2014 Nuhil Mehdy

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.

MIT License

Copyright (c) 2026 islam-re

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.

## Map Explorer correspondence

- Countries uses [UN M49 and ISO identifiers](https://unstats.un.org/unsd/methodology/m49/) for TF, HM, PN, GS, SH, TL and WF. MapFeatures stores two labels from the TeeChart World layer, Indian Ocean Territories and Siachen Glacier. Its IDs are internal and imply no country assignment.
- Australia / MapAreas indexes the 1,395 main shapes in the legacy TeeChart Australia Counties layer. MAP-AU- plus the main shape index is a local key, not an administrative code. CountyCode and State are blank for the 931 shapes without a source code. The original Counties table is unchanged. AU-AS and AU-CR in Lands are legacy map keys, not ISO 3166-2 codes.
- China / Prefectures uses the legacy map labels. Hubei and Xinjiang distinguish the two Shengzhixia xingzhengdanwei records. Guangxi and Shaanxi distinguish the two Yulin Diqu records. Macau fills the previously empty final record, linked to CN-92. This is a legacy map grouping, not a statement of administrative rank.
- Greenland / Municipalities includes the map aggregate for unincorporated areas under the internal key MAP-GL-UNINC. Its Type distinguishes it from municipalities.
- USA / Counties uses [US Census Bureau changes](https://www.census.gov/content/dam/Census/newsroom/press-kits/2016/20161205_acs5yr_webinar_slidesw.pdf) for Oglala Lakota County (46113 to 46102) and Kusilvak Census Area (02270 to 02158). FIPS values are stored as integers.
