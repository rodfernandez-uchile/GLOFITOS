"""Independent synthetic data checks. Requires Python 3 and openpyxl. No MATLAB execution."""
from pathlib import Path
from openpyxl import load_workbook

ROOT = Path(__file__).resolve().parents[1]


def read(name):
    rows = load_workbook(ROOT / 'examples' / name, data_only=True).active.values
    headers = next(rows)
    return [dict(zip(headers, row)) for row in rows]


def clusters(rows):
    runs = []
    for row in rows:
        if not runs or row['ID'] - runs[-1][-1]['ID'] > 1:
            runs.append([])
        runs[-1].append(row)
    return runs


def reference_river(rows, use_dates):
    positives = clusters([r for r in rows if r['dLdT'] > 1])
    negatives = clusters([r for r in rows if r['dLdT'] < -1])
    assert [max(c, key=lambda r: r['dLdT'])['ID'] for c in positives] == [1101, 1300, 1450]
    assert [min(c, key=lambda r: r['dLdT'])['ID'] for c in negatives] == [1125, 1304, 1454]
    out = []
    for p in positives:
        for n in negatives:
            a, b = p[-1], n[0]
            gap = ((b['Datetime'] - a['Datetime']).total_seconds() / 3600 if use_dates
                   else b['ID'] - a['ID'])
            if not 0 < gap <= 24:
                continue
            negatives.remove(n)
            first, last = p[0]['ID'], n[-1]['ID']
            span = [r for r in rows if first <= r['ID'] <= last]
            def peak(name):
                valid = [r for r in span if r[name] is not None]
                return max(valid, key=lambda r: r[name]) if valid else {'ID': None}
            if peak('XCorr')['XCorr'] >= .2:
                out.append((first, last, peak('Level')['ID'], peak('RawLevel')['ID'], peak('XCorr')['ID']))
            break
    return out


def area_peaks(rows, basis="rows", limit=1, merge_runs=True):
    """Independent C0 reference with a strict coordinate check."""
    if basis in ("hours", "days"):
        scale = 3600 if basis == "hours" else 86400
        coords = [(r["Datetime"] - rows[0]["Datetime"]).total_seconds()/scale for r in rows]
    elif basis == "ID units":
        coords = [r["ID"] for r in rows]
    elif basis == "rows":
        coords = list(range(len(rows)))
    else:
        raise ValueError(basis)
    if any(b <= a for a, b in zip(coords, coords[1:])):
        raise ValueError("Coordinates must increase")
    indices = [i for i, r in enumerate(rows) if r["dAdT"] < -1]
    def group(points, positions, gap):
        groups = []
        for i in points:
            if not groups or positions[i] - positions[groups[-1][-1]] > gap:
                groups.append([])
            groups[-1].append(i)
        return [min(g, key=lambda k: rows[k]["dAdT"]) for g in groups]
    if merge_runs:
        indices = group(indices, range(len(rows)), 1)
    return [rows[i] for i in group(indices, coords, limit)]


def reference_area(rows):
    output = []
    for r in area_peaks(rows):
        passes = abs(r['dA']) > r['dA_Error'] and 0 < r['dT'] < 5
        value, error = r['dAdT'], r['dAdT_Error']
        status = ''
        if passes and value < -1-error:
            status = 'GLOF'
        elif passes and value < -1-error/2:
            status = 'potential'
        output.append((r['ID'], status))
    return output


if __name__ == '__main__':
    river = read('river.xlsx')
    area = read('area.xlsx')
    assert len(river) == len(area) == 600
    expected = [(1100, 1126, 1110, 1111, 1112), (1300, 1304, 1302, None, 1303)]
    assert reference_river(river, False) == expected
    assert reference_river(river, True) == expected[:1]
    assert reference_area(area) == [(2100, 'GLOF'), (2200, 'potential'), (2300, ''), (2400, '')]
    for units, limit in [("hours", 4800), ("days", 200)]:
        assert [r["ID"] for r in area_peaks(area, units, limit)] == [2100, 2400]
    assert len(area_peaks(area, "days", 199)) == 4
    assert len(area_peaks(area, "days", 1, False)) == 5
    gappy = [dict(r, ID=3*r["ID"]) for r in area]
    assert len(area_peaks(gappy, "ID units", 100)) == 4
    assert [r["ID"] for r in area_peaks(area, "ID units", 100)] == [2100]
    assert len(area_peaks(gappy, "rows", 100)) == 1
    from datetime import datetime, timedelta
    sequence = [dict(ID=i, Datetime=datetime(2024, 1, 1) + timedelta(days=day),
                     dAdT=rate, dT=step)
                for i, (day, rate, step) in enumerate([(0, 0, 0), (1, -2, 1), (3, -3, 2)], 1)]
    single = area_peaks(sequence, "days", 2, False)
    assert [r['ID'] for r in single] == [3]
    assert 0 < single[0]['dT'] < 3 and not (0 < single[0]['dT'] < 2)
    assert len(area_peaks(sequence, "days", 1, False)) == 2
    assert area_peaks(sequence, "days", 1, True) == single
    print('PASS  River and area reference cases, including uneven image spacing.')
