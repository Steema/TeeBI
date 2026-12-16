# TeeBI minimal demo

![TeeBI Start Here demo](https://raw.github.com/Steema/BI/master/demos/start_here/TeeBI_StartHere.png)

This demo showcases TeeBI with a very small code that:

1) Imports a file into a TDataItem class

```
Data1 := TBICSV.FromFile('products.csv')
```

2) Performs a basic summary query

```
BIQuery1.Parse(Data1, 'Sum(Stock) group by Category, Color')
```

3) Displays the results at a BIGrid and BIChart

```
Data2 := BIQuery1.Calculate;  // Run the query
BIGrid1.Data  := Data2;     // Show results at Grid
BIChart1.Data := Data2;    // Show results at Chart
```

### Unattended smoke test

Run `TeeBI_StartHere.exe --autorun` with the executable's directory as the working
directory. The demo loads the sample CSV and verifies that the stock summary
returns rows. It exits with code 0 on success or 1 on error, and writes the
result to standard output or the error message to standard error when redirected.
Successful unattended runs also write a timestamped performance result to
`tests/benchmarks` and compare it with the most recent result for this demo.



