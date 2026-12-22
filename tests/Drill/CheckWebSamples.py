"""Read-only smoke test of the deployed BIWeb sample designs. Run with Python 3."""
import hashlib
import json
import re
import xml.etree.ElementTree as ET
from pathlib import Path
from urllib.parse import urlencode
from urllib.request import urlopen


def fetch(path):
    with urlopen("https://berneda.com" + path, timeout=30) as response:
        return response.read()


def check_bar_palette():
    svg = ET.fromstring(fetch("/bi/?folder=_sample_AdventureWorksDW&format=.svg"))
    colors = {bar.get("fill") for bar in svg.iter("{http://www.w3.org/2000/svg}rect")
              if bar.get("id", "").startswith("Series_") and bar.get("fill") not in (None, "none")}
    assert len(colors) > 1, colors


def check_grid(chart_url):
    # Digest of the sorted NOAA CSV triples from ImportGEBCO, at 8 decimal places.
    axes = [dict(field=n, path=["GEBCO", n], direccio="vertical")
            for n in ("Longitude", "Latitude")]
    measure = dict(field="Elevation", path=["GEBCO", "Elevation"], operation="average")
    params = dict(folder="_sample_GEBCO", format=".json", max=1517,
                  rows=json.dumps(axes), measures=json.dumps([measure]))
    rows = json.loads(fetch("/bi/?" + urlencode(params)))
    points = sorted((round(r["Longitude"], 8), round(r["Latitude"], 8),
                     r["Average of Elevation"]) for r in rows)
    assert len(points) == len({(x, y) for x, y, z in points}) == 1517
    digest = hashlib.sha256(json.dumps(points).encode()).hexdigest()
    assert digest == "8dc0dfdf5ed4cafd09b35d6d8ffac70e6f69e77de991cd94fbbf38b7c5e1978b", digest
    svg = fetch(chart_url.replace("format=.png", "format=.svg"))
    # 41 x 37 points enclose 40 x 36 quadrilateral faces.
    assert svg.count(b'<polygon id="Series_') == 1440
    print("GEBCO coordinates and elevations", len(points))


def check(name, expected):
    page = fetch("/layout.php?sample=" + name).decode()
    design = json.loads(re.search(r"const databaseLayout = (.*);", page)[1])
    assert design == json.loads(Path(__file__).with_name(name + ".json").read_text(encoding="utf-8"))
    assert "const isPublicDesign = true;" in page
    chart, table = design["children"][-1]["children"]
    assert fetch(chart["url"]).startswith(b"\x89PNG\r\n\x1a\n")
    assert b"<table" in fetch(table["url"])
    url = table["url"].replace("format=table", "format=.json")
    rows = json.loads(fetch(url))
    values = [list(row.values())[-1] for row in rows]
    if name == "GEBCO":
        assert len(rows) == 41 and len({row["Longitude"] for row in rows}) == 41
        assert abs(sum(values) * 37 - expected) < 0.0001
        check_grid(chart["url"])
    else:
        svg = fetch(chart["url"].replace("format=.png", "format=.svg") +
                    "&width=669&height=510&otherlabel=Altres")
        assert ET.fromstring(svg).tag == "{http://www.w3.org/2000/svg}svg"
        assert abs(sum(values) - expected) < 0.0001, (name, values)
        f = design["children"][0]["children"][0]["field"]
        condition = dict(field=f["name"], path=f["path"], kind=f["kind"], logic="and",
                         comparator="equal", operandType="value", operand="ES" if name == "Eurostat" else "1")
        filtered = json.loads(fetch(url + "&" + urlencode({"filters": json.dumps([condition])})))
        series_url = chart["url"].replace("format=.png", "format=.json")
        series = json.loads(fetch(series_url))
        selected = json.loads(fetch(series_url + "&" + urlencode({"filters": json.dumps([condition])})))
        if name == "Eurostat":
            assert len(series) == len(rows) == 10
            for record, total in zip(series, rows):
                countries = record["Sum of Nights"]["Country"]
                assert set(countries) == {"Germany", "Spain", "France", "Italy", "Portugal"}
                assert record["Year of Period"] == total["Year of Period"]
                assert sum(countries.values()) == total["Sum of Nights"]
            assert selected[-1]["Sum of Nights"]["Country"] == {"Spain": 505085423}
            assert filtered[-1] == {"Year of Period": 2024, "Sum of Nights": 505085423}
        else:
            assert len(series) == len(rows) == 5
            for record, total in zip(series + selected, rows + filtered):
                categories = record["Sum of SalesAmount"]["EnglishProductCategoryName"]
                assert record["Year of OrderDate"] == total["Year of OrderDate"]
                amount = sum(v for v in categories.values() if v != "NULL")
                assert abs(amount - total["Sum of SalesAmount"]) < 0.0001
            bikes = series[-2]["Sum of SalesAmount"]["EnglishProductCategoryName"]["Bikes"]
            assert abs(bikes - 15359502.36) < 0.0001
            assert series[-1]["Sum of SalesAmount"]["EnglishProductCategoryName"]["Bikes"] == "NULL"
            assert abs(filtered[-1]["Sum of SalesAmount"] - 9091.81) < 0.0001
            reseller = json.loads(fetch(url.replace("FactInternetSales", "FactResellerSales")))
            assert abs(sum(row["Sum of SalesAmount"] for row in reseller) - 80450596.9823) < 0.0001
    print(name, len(rows), sum(values))


if __name__ == "__main__":
    check_bar_palette()
    check("AdventureWorksDW", 29358677.2207)
    check("Eurostat", 16611201265)
    check("GEBCO", -1268986)
