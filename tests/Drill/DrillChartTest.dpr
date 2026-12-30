program DrillChartTest;
{$IFDEF TESTFMX}{$APPTYPE CONSOLE}{$ELSE}{$APPTYPE GUI}{$ENDIF}
uses System.Zip, BI.Excel.XLSX, BI.CSV, BI.GIS, System.NetEncoding, System.SysUtils, System.Classes, DrillGeo, DrillSamples, BI.Web.Layout, BI.Gridify, BI.Analyzer, BI.Arrays, BI.DataItem, BI.DataSource, BI.DataSet, BI.Summary, BI.Expression,
{$IFDEF TESTFMX}
  FMXTee.Series.World, DrillHostFMX in 'DrillHostFMX.pas' {ComposerHost}, FMX.ListBox, FMXBI.Visualizer, FMXBI.Visualizer.Chart, FMX.Forms, FMXTee.Canvas.SVG, FMXTee.Engine, FMXTee.Series.Surface, FMXTee.Series, FMXBI.Chart.Plugin, FMXBI.Chart;
{$ELSE}
  VCLTee.TeeWorldSeries, VCLTee.TeeSurfa, Vcl.StdCtrls, VCLBI.Visualizer, VCLBI.Visualizer.Chart, Winapi.Windows, Winapi.Messages, Vcl.Controls, DrillHost in 'DrillHost.pas' {ComposerHost}, DrillChartForm in 'DrillChartForm.pas' {DrillForm}, Vcl.Forms, VCLTee.TeeSVGCanvas, VCLTee.TeEngine, VCLTee.Series, VCLBI.Chart.Plugin, VCLBI.Chart;
{$ENDIF}

type TTestChart=class(TBIChart);
     TTestField=class(TDataItem);

procedure Log(const Text:string);
{$IFDEF TESTFMX}
begin
  Writeln(Text);
{$ELSE}
var S:UTF8String;
    N:DWORD;
begin
  S:=UTF8String(Text+#13#10);
  WriteFile(GetStdHandle(STD_OUTPUT_HANDLE),S[1],Length(S),N,nil);
{$ENDIF}
end;

procedure Check(OK:Boolean; const Msg:String);
begin
  if not OK then raise Exception.Create(Msg);
end;

procedure CheckComposer;
var Sales,Counties,Towns:TDataItem;
    Items:TStringList;
    Composer:TBIComposer;
    Host:TComposerHost;
    I:Integer;
    Total:Int64;
    Selected:Integer;
    Dates:TDataItem;

  {$IFNDEF TESTFMX}
  procedure CheckTabs;
  var Plot,Detail:TBIChart;
      X,Y,Index,Attempt:Integer;
      Row:TInteger;
      Series:TChartSeries;
      Pos:LPARAM;
  begin
    Host.Left:=-30000;
    Host.Show;
    Application.ProcessMessages;
    Plot:=Composer.SummaryPages.Pages[0].Controls[0] as TBIChart;
    Detail:=Composer.DetailPages.Pages[0].Controls[0] as TBIChart;
    Check((Plot.Chart[0].Count=3) and (Detail.Chart[0].Count=3),'Both charts');
    TBIDataset(TGroupGrid(Composer.Main).Grid.DataSource.DataSet).Cursor.Index:=[1,2,0];
    Plot.Chart.TeeCreateBitmap.Free;
    for Y:=1 to Plot.Chart.Height div 5 do
      for X:=1 to Plot.Chart.Width div 5 do
      begin
        Series:=Plot.Chart.SeriesList.Clicked(X*5,Y*5,Index);
        if not Plot.PointToRow(Series,Index,Row) or (Row<>2) then Continue;
        Pos:=MakeLParam(X*5,Y*5);
        Plot.Chart.Perform(WM_LBUTTONDOWN,MK_LBUTTON,Pos);
        Plot.Chart.Perform(WM_LBUTTONUP,0,Pos);
        Check(TGroupGrid(Composer.Main).Grid.CurrentRow=1,'Chart to sorted grid');
        Check(System.Pos(Composer.Data.Items[0].DataToString(Row),Detail.Chart.Title.Caption)=1,
          'Chart to detail');
        Composer.DetailPages.ActivePageIndex:=1;
        Plot.Chart.Perform(WM_LBUTTONDBLCLK,MK_LBUTTON,Pos);
        Plot.Chart.Perform(WM_LBUTTONUP,0,Pos);
        for Attempt:=1 to 50 do
        begin
          Sleep(5);
          Application.ProcessMessages;
          if Composer.DrillLevel=1 then Break;
        end;
        Check(Composer.DrillLevel=1,'Chart double click');
        Check(Composer.DrillUp and (Composer.DetailPages.ActivePageIndex=1) and
              (Composer.SummaryPages.ActivePageIndex=0),'Keep tabs');
        Composer.SummaryPages.ActivePageIndex:=1;
        Log('OK  Chart point, sorted grid, double click, independent tabs');
        Exit;
      end;
    raise Exception.Create('No clickable bar');
  end;
  {$ENDIF}

  procedure Choose(Box:TComboBox; const Name:string);
  var N:Integer;
  begin
    N:=Box.Items.IndexOf(Name);
    Check(N>=0,'Missing option '+Name);
    Box.ItemIndex:=N;
    {$IFNDEF TESTFMX}
    Box.OnChange(Box);
    {$ENDIF}
  end;

  {$IFNDEF TESTFMX}
  procedure CheckPoints(D:TDataItem; Cells:Integer);
  var Plot:TBIChart;
      I,J,N:Integer;
      R:TInteger;
      S:TChartSeries;
      Seen:array of Boolean;
  begin
    Plot:=Composer.SummaryPages.Pages[0].Controls[0] as TBIChart;
    SetLength(Seen,Cells);
    N:=0;
    for I:=0 to Plot.Chart.SeriesCount-1 do
    begin
      S:=Plot.Chart[I];
      for J:=0 to S.Count-1 do
        if Plot.PointToRow(S,J,R) then
        begin
          Check(not Seen[R] and (S.Title=D.Items[1].DataToString(R)) and
            (S.Labels[J]=D.Items[0].DataToString(R)) and
            (Abs(S.YValue[J]-D.Items[2].NumberAt(R))<0.0001),'Series row');
          Seen[R]:=True;
          Inc(N);
        end
        else Check(S.IsNull(J),'Missing intersection');
    end;
    Check(N=Cells,'Mapped sales points');
    if Cells=10 then Check((Plot.Chart.SeriesCount=3) and (Plot.Chart[0].Count=5),'Sparse matrix');
  end;
  {$ENDIF}

  procedure CheckSales(const Name:string; Cells:Integer; Expected,Bikes:Double);
  var R:Integer;
      Total,Selected:Double;
      Layout,Period,Category:string;
      D:TDataItem;
  begin
    Choose(Composer.TableBox,Name);
    D:=Composer.Data;
    Log(Name+' '+Composer.DimensionBox.Text+' '+Composer.SeriesBox.Text+' '+Composer.MeasureBox.Text+' '+IntToStr(D.Count));
    Check((D.Items.Count=3) and (D.Count=Cells),'Sales intersections');
    Check(Pos('"grain": "Day"',Composer.WebLayout('_sample_AdventureWorksDW'))>0,'Daily detail');
    Check(Pos('EnglishProductCategoryName',Composer.WebLayout('_sample_AdventureWorksDW'))>0,'Master series export');
    Total:=0;
    Selected:=0;
    for R:=0 to D.Count-1 do
    begin
      Total:=Total+D.Items[2].NumberAt(R);
      if (D.Items[0].DataToString(R)='2013') and (D.Items[1].DataToString(R)='Bikes') then
        Selected:=D.Items[2].NumberAt(R);
    end;
    Check(Abs(Total-Expected)<0.0001,'Sales total '+FloatToStr(Total));
    Check(Abs(Selected-Bikes)<0.0001,'Bikes 2013 '+FloatToStr(Selected));
    for R:=0 to 5 do
    begin
      Choose(Composer.ChartBox,Composer.ChartBox.Items[R]);
      {$IFNDEF TESTFMX}
      CheckPoints(D,Cells);
      {$ENDIF}
    end;
    Selected:=D.Items[2].NumberAt(0);
    Period:=D.Items[0].DataToString(0);
    Category:=D.Items[1].DataToString(0);
    Check(Composer.DrillDown,'Sales detail');
    Layout:=TNetEncoding.URL.Decode(Composer.WebLayout('_sample_AdventureWorksDW'));
    Check(Pos('"grain": "Day"',Layout)>0,'Continue calendar drill from exported quarter');
    Check((Length(Layout.Split(['calendarpath='+Period+'&']))=3) and
      (Length(Layout.Split(['EnglishProductCategoryName']))=5) and
      (Length(Layout.Split([Category]))=3),'Chart and table keep year and category');
    D:=Composer.Data;
    Total:=0;
    for R:=0 to D.Count-1 do Total:=Total+D.Items[1].NumberAt(R);
    Check(Abs(Total-Selected)<0.0001,'Quarter total '+FloatToStr(Total));
    Period:=Period+'/'+IntToStr(D.Items[0].Int32Data[0]);
    Check(Composer.DrillDown,'Month detail');
    Check(Pos('calendarpath='+Period+'&',Composer.WebLayout('_sample_AdventureWorksDW'))>0,
      'Keep year and quarter');
    Check(Composer.DrillUp and
      (TNetEncoding.URL.Decode(Composer.WebLayout('_sample_AdventureWorksDW'))=Layout),
      'Restore quarter layout');
    Check(Composer.DrillUp and (Pos('calendarpath=',Composer.WebLayout('_sample_AdventureWorksDW'))=0),
      'Restore root layout');
    Choose(Composer.SeriesBox,'None');
    Check(Composer.Data.Items.Count=2,'Remove series');
  end;

  procedure CheckTourism(DB:TDataItem);
  var D:TDataItem;
      R:Integer;
      Total,Spain,Selected:Int64;
  begin
    Check(Composer.Explore(DB),'Eurostat');
    Check(Pos('"grain": "Month"',Composer.WebLayout('_sample_Eurostat'))>0,'Monthly detail');
    Check(Composer.WebLayout('_sample_Eurostat')=TBIWebLayout.Explore(DB,'_sample_Eurostat'),'Eurostat web parity');
    Choose(Composer.ChartBox,'Summary: Stacked 100%');
    Check(Pos('stacked=100',Composer.WebLayout('_sample_Eurostat'))>0,'Manual stack export');
    Choose(Composer.ChartBox,'Summary: Line');
    D:=Composer.Data;
    Check((Composer.TableBox.Text='Tourism') and (Composer.SeriesBox.Text='Countries.Country') and
          (Composer.ChartBox.Text='Summary: Line') and (D.Count=50),'Eurostat defaults '+Composer.TableBox.Text+' '+Composer.SeriesBox.Text+' '+Composer.ChartBox.Text);
    Total:=0;
    Spain:=0;
    for R:=0 to D.Count-1 do
    begin
      Inc(Total,Round(D.Items[2].NumberAt(R)));
      if (D.Items[0].DataToString(R)='2024') and (D.Items[1].DataToString(R)='Spain') then
        Spain:=Round(D.Items[2].NumberAt(R));
    end;
    Check((Total=16611201265) and (Spain=505085423),'Eurostat totals '+IntToStr(Total));
    {$IFNDEF TESTFMX}
    CheckPoints(D,50);
    {$ENDIF}
    Selected:=Round(D.Items[2].NumberAt(0));
    Check(Composer.DrillDown and (Composer.Data.Count=4),'Eurostat quarters');
    Total:=0;
    for R:=0 to 3 do Inc(Total,Round(Composer.Data.Items[1].NumberAt(R)));
    Check(Total=Selected,'Eurostat filtered year');
    Check(Composer.DrillDown and (Composer.Data.Count=3),'Eurostat months');
    Log('OK  Eurostat: 50 country-years, 16611201265 nights, quarters and months');
  end;

  {$IFNDEF TESTFMX}
  procedure CheckGridPlot(const D:TDataItem);
  var Plot:TBIChart;
      S:TCustom3DSeries;
      J:Integer;
      Row:TInteger;
  begin
    Plot:=Composer.SummaryPages.Pages[0].Controls[0] as TBIChart;
    Plot.Chart.TeeCreateBitmap.Free;
    S:=Plot.Chart[0] as TCustom3DSeries;
    Check(Plot.Chart.View3D and (S.Count=D.Count),'Grid size');
    for J:=0 to S.Count-1 do
      Check(Plot.PointToRow(S,J,Row) and (Row=J) and
        (Abs(S.XValue[J]-D.Items[0].NumberAt(Row))<1e-8) and
        (Abs(S.ZValue[J]-D.Items[1].NumberAt(Row))<1e-8) and
        (S.YValue[J]=D.Items[2].NumberAt(Row)),'Grid point '+IntToStr(J));
  end;
  {$ENDIF}

  procedure CheckDuplicateCell;
  var Table,X,Y:TDataItem;
  begin
    Table:=TDataItem.Create(True);
    try
      X:=Table.Items.Add('Longitude',dkDouble);
      Y:=Table.Items.Add('Latitude',dkDouble);
      Table.Resize(4);
      X.DoubleData[2]:=1;
      X.DoubleData[3]:=1;
      Y.DoubleData[1]:=1;
      // (1,0) appears twice and (1,1) is absent.
      Check(not TBIAnalyzer.FormsGrid(nil,Y) and not TBIAnalyzer.FormsGrid(X,nil),'Reject missing axes');
      Check(not TBIAnalyzer.FormsGrid(X,Y),'Reject duplicate grid cell');
    finally
      Table.Free;
    end;
  end;

  procedure CheckTerrain(DB:TDataItem);
  var D:TDataItem;
      R,I:Integer;
      Total:Int64;
  begin
    CheckDuplicateCell;
    Check(Composer.Explore(DB),'GEBCO');
    Check(Pos('"drill"',Composer.WebLayout('_sample_GEBCO'))=0,'No calendar for surface');
    Check(Composer.WebLayout('_sample_GEBCO')=TBIWebLayout.Explore(DB,'_sample_GEBCO'),'Surface web parity');
    D:=Composer.Data;
    Log(Composer.ChartBox.Text+' '+IntToStr(D.Count)+' '+D.Items[0].DataToString(0)+' '+D.Items[1].DataToString(0));
    Check((D.Count=1517) and (Composer.ChartBox.Text='Summary: Surface'),'Surface default');
    Total:=0;
    for R:=0 to D.Count-1 do
    begin
      I:=Round((D.Items[1].NumberAt(R)-27.902083333333337)*48)*41+
         Round((D.Items[0].NumberAt(R)+16.947916666666657)*48);
      Check((I>=0) and (I<DB.Count) and
        (DB['Longitude'].NumberAt(I)=D.Items[0].NumberAt(R)) and
        (DB['Latitude'].NumberAt(I)=D.Items[1].NumberAt(R)) and
        (DB['Elevation'].NumberAt(I)=D.Items[2].NumberAt(R)),'Original cell '+IntToStr(R));
      Inc(Total,Round(D.Items[2].NumberAt(R)));
    end;
    Check(Total=-1268986,'Elevation checksum');
    {$IFNDEF TESTFMX}CheckGridPlot(D);{$ENDIF}
    Choose(Composer.ChartBox,'Summary: Tower');
    Check(Pos('series=tower',Composer.WebLayout('_sample_GEBCO'))>0,'Tower export');
    {$IFNDEF TESTFMX}CheckGridPlot(D);{$ENDIF}
    Choose(Composer.ChartBox,'Summary: Line');
    Choose(Composer.ChartBox,'Summary: Surface');
    Log('OK  GEBCO: 1517 original coordinates and elevations');
  end;

  procedure CheckTables;
  var Samples:TDrillSamples;
      DB,Table:TDataItem;
      Layout:string;
      J:Integer;
  begin
    Samples:=TDrillSamples.Create;
    try
      DB:=Samples.Load('SQLite_Demo');
      Check(Composer.Explore(DB),'Container');
      Check((Composer.TableBox<>nil) and (Composer.TableBox.Items.Count=11),'SQLite tables');
      Check(Composer.TableBox.Items[Composer.TableBox.ItemIndex]='Orders','Initial table');
      Check((Composer.SeriesBox.Text='Shippers.CompanyName') and (Composer.Data.Count=9),'Orders by shipper');
      Check(Composer.WebLayout('_sample_SQLite_Demo')=TBIWebLayout.Explore(DB,'_sample_SQLite_Demo'),'Shipper web parity');
      Check(Composer.DrillDown,'Container drill');
      for J:=0 to Composer.TableBox.Items.Count-1 do
      begin
        Table:=TDataItem(Composer.TableBox.Items.Objects[J]);
        Choose(Composer.TableBox,Table.Name);
        Check((Composer.DrillLevel=0) and (Composer.Data.Count>0),Table.Name);
        Check(Composer.MeasureBox.Items.IndexOf(Table.Name)>=0,'Count '+Table.Name);
      end;
      Choose(Composer.TableBox,'Customers');
      Check(Composer.DimensionBox.Items.IndexOf('Continents.Name')>=0,'External master');
      Composer.Analyzer.Measure(DB['"Order Details"']['Quantity'],TAggregate.Sum);
      Check(Composer.Explore(DB),'Table override');
      Check(Composer.TableBox.Items[Composer.TableBox.ItemIndex]='"Order Details"','Preferred by override');
      Log('OK  SQLite_Demo: 11 tables, external masters, manual preference');
      Composer.Clear;
      Composer.Analyzer.Reset;
      DB:=Samples.Load('AdventureWorksDW');
      Check(Composer.Explore(DB),'AdventureWorks');
      Check(Composer.WebLayout('_sample_AdventureWorksDW')=TBIWebLayout.Explore(DB,'_sample_AdventureWorksDW'),'Sales web parity');
      Log('Initial '+Composer.TableBox.Text);
      CheckSales('FactInternetSales',10,29358677.2207,15359502.3600);
      CheckSales('FactResellerSales',16,80450596.9823,26942691.1543);
      Choose(Composer.TableBox,'FactInternetSales');
      Choose(Composer.SeriesBox,'None');
      Choose(Composer.DimensionBox,'DimProductCategory.EnglishProductCategoryName');
      Layout:=Composer.WebLayout('_sample_AdventureWorksDW');
      Check((Pos('EnglishProductSubcategoryName',Layout)>0) and
        (Pos('EnglishProductName',Layout)>Pos('EnglishProductSubcategoryName',Layout)),
        'Category to subcategory to product');
      Choose(Composer.SeriesBox,'DimSalesTerritory.SalesTerritoryGroup');
      Layout:=Composer.WebLayout('_sample_AdventureWorksDW');
      Check((Pos('SalesTerritoryGroup',Layout)>0) and
        (Pos('EnglishProductSubcategoryName',Layout)>0) and
        (Pos('EnglishProductName',Layout)>0),'Keep product levels with territory series');
      Composer.Clear;
      CheckTourism(Samples.Load('Eurostat'));
      Composer.Clear;
      CheckTerrain(Samples.Load('GEBCO'));
    finally
      Composer.Clear;
      Composer.Analyzer.Reset;
      Samples.Free;
    end;
  end;

  procedure CheckSelectors;
  var Row,J,Count:Integer;
      Sum:Double;
  begin
    Check(Composer.MeasureBox.Items[Composer.MeasureBox.ItemIndex]='Vendes','Initial measure');
    Check(Composer.DrillDown,'Before aggregate switch');
    Choose(Composer.AggregateBox,'Average');
    Check(Composer.DrillLevel=0,'New aggregate resets history');
    Choose(Composer.DimensionBox,'Mes');
    Check(Composer.Data.Items[0].Master=Sales['Mes'],'Changed dimension');
    for Row:=0 to Composer.Data.Count-1 do
    begin
      Sum:=0;
      Count:=0;
      for J:=0 to Sales.Count-1 do
        if Sales['Mes'].TextData[J]=Composer.Data.Items[0].TextData[Row] then
        begin
          Sum:=Sum+Sales['Vendes'].NumberAt(J);
          Inc(Count);
        end;
      Check(Abs(Composer.Data.Items[1].NumberAt(Row)-Sum/Count)<0.00001,'Preserve average');
    end;
    Choose(Composer.AggregateBox,'Minimum');
    for Row:=0 to Composer.Data.Count-1 do
      Check(Composer.Data.Items[1].NumberAt(Row)=10,'Minimum sales');
    Choose(Composer.AggregateBox,'Maximum');
    for Row:=0 to Composer.Data.Count-1 do
      Check(Composer.Data.Items[1].NumberAt(Row)=739,'Maximum sales');
    Choose(Composer.AggregateBox,'CountDistinct');
    for Row:=0 to Composer.Data.Count-1 do
      Check(Composer.Data.Items[1].NumberAt(Row)=730,'Distinct sales');
    Choose(Composer.MeasureBox,'Rows');
    Check((Composer.AggregateBox.Items.Count=1) and not Composer.AggregateBox.Enabled,'Count only');
    Choose(Composer.MeasureBox,'Vendes');
    Check(Composer.AggregateBox.Items[Composer.AggregateBox.ItemIndex]='Sum','Suggested sum');
    Check(Composer.Explore(Sales),'Restore automatic exploration');
    Log('OK  Dimension, measure, aggregate, monthly averages');
  end;

  function SummaryTotal:Int64;
  var Row:Integer;
  begin
    result:=0;
    for Row:=0 to Composer.Data.Count-1 do
      Inc(result,Round(Composer.Data.Items[1].NumberAt(Row)));
  end;

begin
  Sales:=GeoSales(Counties,Towns);
  Items:=TStringList.Create;
  try
    TBIVisualizerUI.AddGroupByItems(Items,Sales['Municipi'],0);
    Check((Items.Count=3) and (Items.Objects[1]=Towns['Name']) and
          (Items.Objects[2]=Counties['Name']),'Composer Geo');
    Host:=TComposerHost.Create(nil);
    try
      Composer:=Host.Composer;
      Check(Composer.Explore(Sales),'Automatic exploration');
      Check(Composer.TableBox=nil,'No table selector for one table');
      CheckSelectors;
      Check((Composer.SummaryPages<>nil) and (Composer.DetailPages<>nil),'Chart tabs');
      {$IFDEF TESTFMX}
      Check((Composer.SummaryPages.TabCount=2) and (Composer.DetailPages.TabCount=2),'FMX tabs');
      Composer.DetailPages.TabIndex:=1;
      {$ELSE}
      CheckTabs;
      {$ENDIF}
      Check((Composer.Data.Count=3) and (Composer.Main<>nil),'Product summary');
      Total:=0;
      for I:=0 to Sales.Count-1 do Inc(Total,Sales['Vendes'].Int32Data[I]);
      Check(SummaryTotal=Total,'Sales total');
      Check((Composer.DrillLevel=0) and (Composer.PreviewData<>nil),'Initial preview');
      Check(Composer.PreviewData.Count=3,'Month preview');
      {$IFNDEF TESTFMX}
      TGroupGrid(Composer.Main).Grid.CurrentRow:=0;
      {$ENDIF}
      {$IFDEF TESTFMX}
      Selected:=0;
      {$ELSE}
      TBIDataset(TGroupGrid(Composer.Main).Grid.DataSource.DataSet).Cursor.Index:=[1,2,0];
      TGroupGrid(Composer.Main).Grid.CurrentRow:=1;
      Selected:=2;
      {$ENDIF}
      Total:=0;
      for I:=0 to Composer.PreviewData.Count-1 do
        Inc(Total,Round(Composer.PreviewData.Items[1].NumberAt(I)));
      Check(Total=Round(Composer.Data.Items[1].NumberAt(Selected)),
        'Preview total');
      {$IFDEF TESTFMX}
      Check(Composer.DrillDown,'Down');
      {$ELSE}
      TGroupGrid(Composer.Main).Grid.OnDblClick(TGroupGrid(Composer.Main).Grid);
      {$ENDIF}
      Check(Composer.DrillLevel=1,'Down level');
      {$IFDEF TESTFMX}
      Check((Composer.DetailPages.TabIndex=1) and (Composer.SummaryPages.TabIndex=0),'Keep FMX tabs');
      {$ENDIF}
      Check(SummaryTotal=Total,'Down matches preview');
      Check(Composer.DrillUp and (Composer.DrillLevel=0),'Up');
      {$IFNDEF TESTFMX}
      Check(TGroupGrid(Composer.Main).Grid.CurrentRow=Selected,'Restore row');
      {$ENDIF}
      Check(Composer.DrillDown,'Down again');
      Check(Composer.DrillDown and (Composer.DrillLevel=2),'Second level');
      Check(Pos('&filters=',Composer.WebLayout('Sales'))>0,'Nested layout filters');
      Composer.DrillReset;
      Check((Composer.DrillLevel=0) and not Composer.DrillUp,'Reset');
      Total:=SummaryTotal;
      Log('OK  Preview, Down, Up, Reset');
      Composer.Analyzer.Ignore(Sales['Producte']);
      Check(Composer.Explore(Sales) and (Composer.Data.Count=3),'Month summary');
      Check(Composer.Data.Items[0].Master=Sales['Mes'],'Manual override');
      Check(SummaryTotal=Total,'Monthly total');
      Composer.Analyzer.Ignore(Sales['Vendes']);
      Check(Composer.Explore(Sales) and (SummaryTotal=Sales.Count),'Count fallback');
      Check(not Composer.Explore(nil) and (SummaryTotal=Sales.Count),'Keep previous view');
      Composer.Data:=nil;
      Check((Composer.PreviewData=nil) and not Composer.DrillDown,'Disconnect');
      Log('OK  Explore: Producte, Mes, Sum, Count');
      CheckTables;
      Dates:=TDataItem.Create(True);
      try
        Dates.Items.Add('Date',dkDateTime);
        Dates.Items.Add('Sales',dkInt32);
        Dates.Resize(366);
        for I:=0 to Dates.Count-1 do
        begin
          Dates['Date'].DateTimeData[I]:=EncodeDate(2024,1,1)+I;
          Dates['Sales'].Int32Data[I]:=1;
        end;
        Check(Composer.Explore(Dates) and (Composer.PreviewData.Count=4),'Quarters');
        Check(Composer.DrillDown and (Composer.PreviewData.Count=3),'Months');
        Check(Composer.DrillDown and (Composer.PreviewData.Count=31),'Days');
        Check(Composer.DrillDown and (Composer.PreviewData=nil),'Leaf');
        Check(not Composer.DrillDown,'Stop at leaf');
        Composer.DrillReset;
        Check((Composer.DrillLevel=0) and (SummaryTotal=366),'Calendar reset');
        Composer.Clear;
        Log('OK  Year, quarter, month, day');
      finally
        Dates.Free;
      end;
    finally
      Host.Free;
    end;
    Log('OK  BIComposer: '+Items[1]+' / '+Items[2]);
  finally
    Items.Free;
    Sales.Free;
  end;
end;

procedure CheckWorkbook;
var Stream:TMemoryStream;
    Zip:TZipFile;
    Reader:TBIExcelXLSX;
    D:TDataItem;

  procedure Part(const Path,Text:string);
  var Bytes:TBytesStream;
  begin
    Bytes:=TBytesStream.Create(TEncoding.UTF8.GetBytes(Text));
    try
      Zip.Add(Bytes,'xl/'+Path);
    finally
      Bytes.Free;
    end;
  end;

begin
  Stream:=TMemoryStream.Create;
  try
    Zip:=TZipFile.Create;
    try
      Zip.Open(Stream,zmWrite);
      Part('workbook.xml','<workbook xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'+
        '<sheets><sheet name="Blocks" r:id="r2"/><sheet name="Sales" r:id="r1"/></sheets></workbook>');
      Part('_rels/workbook.xml.rels','<Relationships>'+
        '<Relationship Id="r1" Type="test/worksheet" Target="/xl/worksheets/sales.xml"/>'+
        '<Relationship Id="r2" Type="test/worksheet" Target="worksheets/blocks.xml"/></Relationships>');
      Part('sharedStrings.xml','<sst><si><r><t>Pr</t></r><r><t>ice</t></r></si></sst>');
      Part('styles.xml','<styleSheet><cellXfs><xf numFmtId="0"/><xf numFmtId="14"/></cellXfs></styleSheet>');
      Part('worksheets/blocks.xml','<worksheet><sheetData>'+
        '<row r="3"><c r="B3" t="s"><v>0</v></c><c r="C3" s="1"/><c r="D3" t="inlineStr"><is><t>Flag</t></is></c></row>'+
        '<row r="4"><c r="B4"><v>123</v></c><c r="D4" t="b"><v>1</v></c></row>'+
        '<row r="19"><c r="A19"><v>23</v></c></row></sheetData></worksheet>');
      Part('worksheets/sales.xml','<worksheet><sheetData>'+
        '<row r="3"><c r="A3" t="inlineStr"><is><t>Day</t></is></c></row>'+
        '<row r="4"><c r="A4" s="1"><f>TODAY()</f><v>46378</v></c></row></sheetData></worksheet>');
      Zip.Close;
    finally
      Zip.Free;
    end;
    Stream.Position:=0;
    Reader:=TBIExcelXLSX.Create;
    try
      D:=Reader.ImportStream('test.xlsx',Stream).ToItem;
      try
        Check((D.Items.Count=2) and (D.Items[0].Name='Blocks'),'XLSX sheet order');
        Check(D['Blocks'].Items.Count=3,'XLSX separate tables');
        Check(D['Blocks']['B3']['Price'].DoubleData[0]=123,'XLSX shared strings');
        Check(D['Blocks']['D3']['Flag'].BooleanData[0],'XLSX Boolean');
        Check(D['Blocks']['A19']['A'].DoubleData[0]=23,'XLSX numeric first row');
        Check(D['Sales']['Day'].DateTimeData[0]=46378,'XLSX cached date');
      finally
        D.Free;
      end;
    finally
      Reader.Free;
    end;
  finally
    Stream.Free;
  end;
  Log('OK  XLSX workbook');
end;

procedure CheckSheetText;
var D:TDataItem;
begin
  D:=TBIExcelXLSX.ImportSheetText(#9#9#13#10+
    #9'Name'#9'Price'#9#9'Code'#9'Active'#13#10+
    #9'"A'#9'B"'#9'12,50'#9#9'0012'#9'TRUE'#13#10+
    #9'"One ""two""'#10'three"'#9'4'#13#10#13#10+
    'City'#9'Value'#10'Girona'#9'23','text');
  try
    Check(D.Items.Count=3,'Clipboard table count');
    Check(D['B2']['Name'].TextData[0]='A'#9'B','Quoted tab');
    Check(D['B2']['Name'].TextData[1]='One "two"'#10'three','Quoted newline');
    Check(D['B2']['Price'].DoubleData[0]=12.5,'Decimal comma');
    Check(D['E2']['Code'].TextData[0]='0012','Leading zeroes');
    Check(D['E2']['Active'].BooleanData[0],'Boolean');
    Check(D['A6']['City'].TextData[0]='Girona','Second band');
  finally
    D.Free;
  end;
  Log('OK  XLSX clipboard');
end;

procedure CheckSheetCSV;
var CSV:TBICSV;
    D:TDataItem;
    C:TTestChart;
begin
  CSV:=TBICSV.Create;
  try
    D:=CSV.ImportText(',,'#10',,'#10',Name,Value'#10',One,123'#10',Two,456');
    try
      Check((D.Count=2) and (D.Items.Count=2),'CSV sheet margins');
      Check((D['Name'].TextData[0]='One') and (D['Value'].DataToString(1)='456'),'CSV sheet values');
      C:=TTestChart.Create(nil);
      try
        C.Fill(D.Items.AsArray);
        Check((C.Chart.SeriesCount=1) and (C.Chart[0].Count=2),'CSV sheet chart');
      finally
        C.Free;
      end;
    finally
      D.Free;
    end;
  finally
    CSV.Free;
  end;

  CSV:=TBICSV.Create;
  try
    D:=CSV.ImportText(',,'#10',Name,Value'#10',One,123'#10'X,Two,456');
    try
      Check((D.Items.Count=3) and (D.Items[0].DataToString(1)='X'),'Keep untitled CSV column');
    finally
      D.Free;
    end;
  finally
    CSV.Free;
  end;
  Log('OK  CSV sheet');
end;

procedure CheckPointMap;
var C:TTestChart;
    Host:TForm;
    D:TDataItem;
    Exporter:TSVGExportFormat;
    Row:TInteger;

  procedure Test(const Geo:string; Parts:Integer; Expected:TWorldMap=wmWorld);
  begin
    D:=TBIGeoJSON.ImportText(Geo);
    try
      C.Fill(D.Items.AsArray);
      Check(C.Chart.SeriesCount=Parts,'GIS territory detection '+Geo);
      Check(C.PointToRow(C.Chart[Parts-1],0,Row) and (Row=0),'GIS point row');
      if Parts=2 then
      begin
        Check(TWorldSeries(C.Chart[0]).Map=Expected,'GIS map selection '+Geo);
        Check(not C.PointToRow(C.Chart[0],0,Row),'GIS background row');
      end;
      Exporter.SVG.Free;
    finally
      D.Free;
    end;
  end;

begin
  Host:=TForm.CreateNew(nil);
  Exporter:=TSVGExportFormat.Create;
  try
    C:=TTestChart.Create(Host);
    C.Parent:=Host;
    C.TrackRows:=True;
    Exporter.Panel:=C.Chart;
    Exporter.Width:=800;
    Exporter.Height:=600;
    Test('{"type":"Point","coordinates":[2.17,41.39]}',2,wmCataloniaComarques);
    Test('{"type":"Point","coordinates":[3.5,40.5]}',1);
    Test('{"type":"Point","coordinates":[-3.70,40.42]}',2,wmSpainRegions);
    Test('{"type":"Point","coordinates":[2.35,48.86]}',2,wmFranceRegions);
    Test('{"type":"MultiPoint","coordinates":[[2.17,41.39],[-3.70,40.42]]}',2,wmSpainRegions);
    Test('{"type":"MultiPoint","coordinates":[[2.17,41.39],[2.35,48.86]]}',2,wmEurope);
    Test('{"type":"MultiPoint","coordinates":[[2.17,41.39],[-73.98,40.75]]}',2,wmWorld);
    Test('{"type":"MultiPoint","coordinates":[[-87.63,41.88],[-79.38,43.65]]}',2,wmNorthAmerica);
    Test('{"type":"MultiPoint","coordinates":[[-46.63,-23.55],[-58.38,-34.60]]}',2,wmSouthAmerica);
    Test('{"type":"MultiPoint","coordinates":[[31.24,30.04],[36.82,-1.29]]}',2,wmAfrica);
    Test('{"type":"MultiPoint","coordinates":[[116.4,39.9],[139.7,35.69]]}',2,wmAsia);
    Test('{"type":"MultiPoint","coordinates":[[144.96,-37.81],[172.63,-43.53]]}',2,wmAustralia);
    Test('{"type":"MultiPoint","coordinates":[[2.17,41.39],[3.5,40.5]]}',1);
    Test('{"type":"MultiPoint","coordinates":[[2.17,41.39],[200,100]]}',1);
    Test('{"type":"Point","coordinates":[12.49,41.89]}',2,wmItalyRegions);
    Test('{"type":"Point","coordinates":[-46.63,-23.55]}',2,wmBrazilStates);
    Test('{"type":"Point","coordinates":[-73.98,40.75]}',2,wmUSA);
    Test('{"type":"Point","coordinates":[-87.63,41.88]}',2,wmUSA);
    Test('{"type":"Point","coordinates":[-0.12,51.51]}',2,wmUKNUTS);
    Test('{"type":"Point","coordinates":[116.40,39.90]}',2,wmChinaProvinces);
    Test('{"type":"Point","coordinates":[144.96,-37.81]}',2,wmAustraliaStates);
    Test('{"type":"Point","coordinates":[-152.004,63.084]}',2,wmUSA);
    Test('{"type":"Point","coordinates":[-157.85,21.32]}',2,wmUSA);
    Test('{"type":"MultiPoint","coordinates":[[-90.51,14.63],[-84.09,9.93]]}',2,wmCentralAmerica);
    Test('{"type":"MultiPoint","coordinates":[[44.36,33.31],[46.68,24.71]]}',2,wmMiddleEast);
    Test('{"type":"MultiPoint","coordinates":[[2.17,41.39],[2.35,48.86],[-73.98,40.75]]}',2,wmWorld);
    Log('OK  GIS point backgrounds');
  finally
    Exporter.Free;
    Host.Free;
  end;
end;

procedure CheckAutoAxes;
var C:TTestChart;
    Host:TForm;
    D:TDataItem;
    I:Integer;
    Exporter:TSVGExportFormat;

  procedure Draw;
  begin
    Exporter.SVG.Free;
  end;

begin
  Host:=TForm.CreateNew(nil);
  D:=TDataItem.Create(True);
  Exporter:=TSVGExportFormat.Create;
  try
    C:=TTestChart.Create(Host);
    C.Parent:=Host;
    Exporter.Panel:=C.Chart;
    C.Options.Others:=TBIChartOthers.No;
    C.Options.Direction:=TBIChartDirection.Rows;
    C.Options.Series2D:=TBarSeries;
    D.Items.Add('Label',dkText);
    for I:=1 to 4 do D.Items.Add('Value'+IntToStr(I),dkDouble);
    D.Append(['A',-10.0,10000.0,12.0,9000.0]);
    D.Append(['B',-20.0,20000.0,15.0,11000.0]);
    C.Fill(D.Items.AsArray);
    Check(C.Chart.SeriesCount=4,'Four measures');
    Check((C.Chart[0].VertAxis=aLeftAxis) and (C.Chart[1].VertAxis=aRightAxis) and
      (C.Chart[2].VertAxis=aLeftAxis) and (C.Chart[3].VertAxis=aRightAxis),'Group nonadjacent scales');
    Draw;
    Check(not C.Chart.Axes.Right.Grid.Visible,'No overlapping right grid');
    C.Chart.Axes.Left.Visible:=False;
    Draw;
    Check(C.Chart.Axes.Right.Grid.Visible,'Restore right grid');
    C.Chart.Axes.Left.Visible:=True;
    C.Chart.Axes.Bottom.Grid.Hide;
    C.Options.Series2D:=THorizBarSeries;
    C.Fill(D.Items.AsArray);
    Check((C.Chart[0].HorizAxis=aBottomAxis) and (C.Chart[1].HorizAxis=aTopAxis) and
      (C.Chart[2].HorizAxis=aBottomAxis) and (C.Chart[3].HorizAxis=aTopAxis),'Horizontal scales');
    Draw;
    Check(C.Chart.Axes.Bottom.Grid.Visible and not C.Chart.Axes.Left.Grid.Visible,'Horizontal value grid');
    Check(not C.Chart.Axes.Top.Grid.Visible,'No overlapping top grid');
    C.Options.Stacked:=TBIChartStacked.Yes;
    C.Fill(D.Items.AsArray);
    Check(C.Chart[1].HorizAxis=aBottomAxis,'Keep stacked measures together');
    C.Options.Stacked:=TBIChartStacked.No;
    C.Options.Series2D:=TLineSeries;
    C.Fill([D.Items[0],D.Items[1],D.Items[3]]);
    Check(C.Chart[1].VertAxis=aLeftAxis,'Similar scales');
    C.Chart[1].VertAxis:=aRightAxis;
    Draw;
    Check(C.Chart.Axes.Left.Grid.Visible and not C.Chart.Axes.Bottom.Grid.Visible,'Restore vertical grid');
    Check(not C.Chart.Axes.Right.Grid.Visible,'Manual dual axes');
  finally
    Exporter.Free;
    Host.Free;
    D.Free;
  end;
  Log('OK  automatic axes');
end;

procedure CheckAutoLegend;
var C:TTestChart;
    Palette:TSurfaceSeries;
    S:TChartSeries;
    I:Integer;
begin
  C:=TTestChart.Create(nil);
  try
    S:=C.Chart.AddSeries(TLineSeries);
    for I:=1 to 100 do S.Add(I);
    C.Chart.Legend.Visible:=True;
    C.Options.ApplyAutoLegend;
    Check(C.Chart.Legend.Visible,'Legend at 100');
    S.Add(101);
    C.Options.ApplyAutoLegend;
    Check(not C.Chart.Legend.Visible,'Legend above 100');
    S.Active:=False;
    Palette:=C.Chart.AddSeries(TSurfaceSeries) as TSurfaceSeries;
    Palette.UsePalette:=True;
    for I:=0 to 120 do Palette.AddXYZ(I mod 11,I,I div 11);
    Palette.CreateDefaultPalette(8);
    Check((Palette.CountLegendItems>0) and (Palette.CountLegendItems<100),'Small palette');
    C.Chart.Legend.Visible:=True;
    C.Options.ApplyAutoLegend;
    Check(C.Chart.Legend.Visible,'Keep short palette for dense surface');
    S.Active:=True;
    C.Options.Legend:=TBIChartLegend.Show;
    C.Options.ApplyAutoLegend;
    Check(C.Chart.Legend.Visible,'Explicit legend');
  finally
    C.Free;
  end;
  Log('OK  automatic legend');
end;

procedure CheckPivotSeries(const Kind:TDataKind);
var Source,Pivot,Measure:TDataItem;
    Items:TChartSeriesArray;
    First:TChartSeries;
    I:Integer;

  procedure AddPoint(const Year:Word; const Person:String; const Amount:Integer);
  begin
    case Kind of
      dkText: Source.Append([IntToStr(Year),Person,Amount]);
      dkDateTime: Source.Append([EncodeDate(Year,1,1),Person,Amount]);
    else Source.Append([Integer(Year),Person,Amount]);
    end;
  end;

begin
  Source:=TDataItem.Create(True);
  try
    Source.Items.Add('Period',Kind);
    Source.Items.Add('Person',dkText);
    Source.Items.Add('Amount',dkInt32);
    AddPoint(2023,'Angela',10);
    AddPoint(2023,'Mike',30);
    AddPoint(2024,'Angela',20);
    AddPoint(2024,'Claire',40);
    AddPoint(2024,'Mike',60);
    Pivot:=TGridify.From(Source,'Amount','Period','Person');
    try
      Measure:=Pivot.Items[1];
      Items:=TChartData.From(Pivot,TLineSeries,nil);
      try
        Check(Length(Items)=3,'#19 one series per pivot column');
        for I:=0 to High(Items) do
        begin
          Check(Items[I] is TLineSeries,'#19 series class');
          Check((Items[I].Count=2) and not Items[I].IsNull(1),'#19 second point');
          case Kind of
            dkText: Check((Items[I].Labels[0]='2023') and (Items[I].Labels[1]='2024'),'#19 labels');
            dkDateTime: Check(Items[I].XValues.DateTime and
                              (Items[I].XValue[0]=EncodeDate(2023,1,1)) and
                              (Items[I].XValue[1]=EncodeDate(2024,1,1)),'#19 dates');
          else Check((Items[I].XValue[0]=2023) and (Items[I].XValue[1]=2024),'#19 years');
          end;
          if Items[I].Title='Claire' then
             Check(Items[I].IsNull(0) and (Items[I].YValue[1]=40),'#19 missing cell')
          else if Items[I].Title='Angela' then
             Check(Items[I].YValue[0]=10,'#19 Angela')
          else Check((Items[I].Title='Mike') and (Items[I].YValue[1]=60),'#19 Mike');
        end;

        First:=TChartData.From(Pivot,TComponent(nil),TLineSeries);
        try
          Check((First.Title=Items[0].Title) and (First.XValue[1]=Items[0].XValue[1]),'#19 single series');
        finally
          First.Free;
        end;
        Check((Pivot.Items.Count=2) and (Pivot.Items[1]=Measure) and
              (Measure.Items[0].Items.Count=3),'#19 pivot structure preserved');
      finally
        for I:=0 to High(Items) do Items[I].Free;
      end;
    finally
      Pivot.Free;
    end;
  finally
    Source.Free;
  end;
end;

procedure Test;
var D,L,V,G,Dates,Years,Colors:TDataItem;
    C:TTestChart;
    Cursor:TDataCursor;
    I,J:Integer;
    R:TInteger;
begin
  D:=TDataItem.Create(True);
  C:=TTestChart.Create(nil);
  Cursor:=TDataCursor.Create(nil);
  try
    L:=D.Items.Add('Product',dkText);
    V:=D.Items.Add('Sales',dkDouble);
    G:=D.Items.Add('Group',dkText);
    Dates:=D.Items.Add('Date',dkDateTime);
    Years:=D.Items.Add('Period',dkInt32);
    TTestField(Years).SetInternalDate(TDateTimePart.Year);
    Colors:=D.Items.Add('Colors',dkInt32);
    D.Resize(13);
    for I:=0 to 12 do
    begin
      L.TextData[I]:='P'+IntToStr(I);
      V.DoubleData[I]:=100+I;
      G.TextData[I]:=IntToStr(I mod 2);
      Dates.DateTimeData[I]:=EncodeDate(2025,1,I+1);
      Years.Int32Data[I]:=2000+I;
      Colors.Int32Data[I]:=$225500+I;
    end;
    C.Options.Series2D:=THorizBarSeries;
    C.Options.Others:=TBIChartOthers.No;
    C.Options.Direction:=TBIChartDirection.Rows;
    Cursor.Data:=D;
    Cursor.Index:=[2,9,5,0];
    C.Fill(Cursor,[L,V]);
    Check(C.Chart[0].ColorEachPoint,'Single bar palette');
    Check(not C.PointToRow(C.Chart[0],0,R),'disabled');
    C.TrackRows:=True;
    C.Fill(Cursor,[L,V]);
    Check(C.PointToRow(C.Chart[0],0,R) and (R=0),'reverse');
    Check(C.PointToRow(C.Chart[0],3,R) and (R=2),'reverse end');
    Check(not C.PointToRow(C.Chart[0],4,R),'invalid index');
    C.Options.Items.Group:=G;
    C.DirectRefresh;
    Check(C.Chart.SeriesCount=2,'groups');
    Check(not (C.Chart[0].ColorEachPoint or C.Chart[1].ColorEachPoint),'Group palette');
    for I:=0 to 1 do
      for J:=0 to 1 do
      begin
        Check(C.PointToRow(C.Chart[I],J,R),'group row');
        Check(C.Chart[I].MandatoryValueList[J]=100+R,'group value');
      end;
    Log('OK  Cursor, barres horitzontals i grups');
    C.Options.Items.Group:=nil;
    C.Options.Direction:=TBIChartDirection.Columns;
    C.Fill(Cursor,[L,V]);
    Check((C.Chart.SeriesCount=1) and (C.Chart[0].Count=4),'Single category series');
    Check(C.Chart[0].Marks.Style=smsValue,'Numeric bar marks');
    for I:=0 to 3 do
    begin
      Check(C.PointToRow(C.Chart[0],I,R) and (R=Cursor.Index[3-I]),'column row');
      Check(C.Chart[0].Labels[I]=L.TextData[R],'category label');
      Check(C.Chart[0].MandatoryValueList[I]=100+R,'category value');
    end;
    C.Fill(Cursor,[L,V,Colors]);
    Check(C.Chart.SeriesCount=4,'Multiple measures retain column direction');
    Log('OK  Series per columnes');
    Cursor.Index:=nil;
    C.Options.Direction:=TBIChartDirection.Rows;
    C.Options.Others:=TBIChartOthers.Yes;
    for I:=0 to 11 do V.DoubleData[I]:=1;
    V.DoubleData[12]:=900;
    C.Fill(Cursor,[L,V]);
    Check(Length(C.OtherRows)=12,'others count');
    Check(not C.PointToRow(C.Chart[0],0,R),'others is not a single row');
    Check(C.PointToRow(C.Chart[0],1,R) and (R=12),'visible row');
    Log('OK  Altres i fila visible');
    Check(C.Chart[0].ColorEachPoint,'Others palette');
    C.Options.Items.Colors:=Colors;
    C.DirectRefresh;
    Check(C.Chart[0].ValueColor[0]={$IFDEF TESTFMX}$FF909090{$ELSE}$00909090{$ENDIF},'Others gray');
    Check(C.Chart[0].ValueColor[1]={$IFDEF TESTFMX}$FF22550C{$ELSE}$0022550C{$ENDIF},'Retained color');
    C.Options.Items.Colors:=nil;
    C.Options.Others:=TBIChartOthers.No;
    C.Options.Series2D:=TBarSeries;
    C.Fill(Cursor,[Dates,V]);
    Check(not C.Chart[0].ColorEachPoint,'Temporal bar color');
    C.Fill(Cursor,[L,V]);
    Check(C.Chart[0].ColorEachPoint,'Category bar colors');
    C.Options.Items.Colors:=Colors;
    C.DirectRefresh;
    Check(not C.Chart[0].ColorEachPoint,'No automatic palette with explicit colors');
    Check(C.Chart[0].ValueColor[0]={$IFDEF TESTFMX}$FF225500{$ELSE}$00225500{$ENDIF},'Explicit color');
    C.Options.Items.Colors:=nil;
    C.Fill(Cursor,[Years,V]);
    Check(not C.Chart[0].ColorEachPoint,'Calendar part');
    C.Options.Series2D:=TPointSeries;
    C.Fill(Cursor,[L,V]);
    Check(C.Chart[0].ColorEachPoint,'Category point colors');
    C.Fill(Cursor,[Dates,V]);
    Check(not C.Chart[0].ColorEachPoint,'Temporal point color');
    C.Options.Series2D:=TAreaSeries;
    C.Fill(Cursor,[L,V]);
    Check(not C.Chart[0].ColorEachPoint,'Area color');
    C.Options.Series2D:=TPieSeries;
    C.Fill(Cursor,[L,V]);
    Check(C.Chart[0].ColorEachPoint,'Native pie colors');
    Log('OK  Automatic colors');
    C.TrackRows:=False;
    Check(not C.PointToRow(C.Chart[0],0,R),'disable');
  finally
    C.Free;
    Cursor.Free;
    D.Free;
  end;
end;

procedure CheckDrillChoices;
var DB,Sales,City,Product:TDataItem;
    Layout:string;

  function Dimension(const Name:string):TDataItem;
  begin
    result:=TDataItem.Create(True);
    DB.Items.Add(result);
    result.Name:=Name;
    result.Items.Add('ID',dkInt32);
    result.Items.Add(Name+'Name',dkText);
    Sales.Items.Add(Name+'ID',dkInt32).Master:=result['ID'];
  end;

begin
  DB:=TDataItem.Create(False);
  try
    Sales:=TDataItem.Create(True);
    DB.Items.Add(Sales);
    Sales.Name:='Sales';
    Sales.Items.Add('Country',dkText);
    Sales.Items.Add('Amount',dkDouble);
    City:=Dimension('City');
    Product:=Dimension('Product');
    Layout:=TBIWebLayout.Dashboard('Sales','',[Sales['Country']],Sales['Amount'],TAggregate.Sum);
    Check((Pos('"choices"',Layout)>0) and (Pos('CityName',Layout)>0) and
      (Pos('ProductName',Layout)>0),'Alternative dimensions');
    Sales.Items.Add('OtherCity',dkInt32).Master:=City['ID'];
    Layout:=TBIWebLayout.Dashboard('Sales','',[Sales['Country']],Sales['Amount'],TAggregate.Sum);
    Check((Pos('"choices"',Layout)=0) and (Pos('CityName',Layout)=0) and
      (Pos('ProductName',Layout)>0),'Exclude ambiguous dimension');
    Layout:=TBIWebLayout.Dashboard('Sales','',[Sales['Country']],Sales['Amount'],
      TAggregate.Sum,False,0,Product['ProductName']);
    Check(Pos('"levels"',Layout)=0,'Exclude series dimension');
    Log('OK  Master drill choices');
  finally
    DB.Free;
  end;
end;

{$IFNDEF TESTFMX}
var Main:TDrillForm;
{$ENDIF}
begin
  try
    Application.Initialize;
    {$IFNDEF TESTFMX}
    if not SameText(ParamStr(1),'--batch') then
    begin
      Application.CreateForm(TDrillForm,Main);
      Application.Run;
      Exit;
    end;
    {$ENDIF}
    CheckDrillChoices;
    CheckWorkbook;
    CheckSheetText;
    CheckSheetCSV;
    CheckPointMap;
    CheckAutoAxes;
    CheckAutoLegend;
    CheckPivotSeries(dkInt32);
    CheckPivotSeries(dkText);
    CheckPivotSeries(dkDateTime);
    Log('OK  #19 nested pivot series');
    Test;
    CheckComposer;
    {$IFNDEF TESTFMX}
    Main:=TDrillForm.Create(nil);
    try
      Main.Verify;
      Log('OK  VCL: tres tipus de grafic, descens, enrere i inici');
      Log('OK  TBIGrid: pestanyes, ordre, seleccio i canvi de detall');
      Log('OK  Geo: comarques, municipis i retorn a la mostra');
    finally
      Main.Free;
    end;
    {$ENDIF}
  except
    on E:Exception do
    begin
      if SameText(ParamStr(1),'--batch') then Log('ERROR  '+E.Message)
      else Application.ShowException(E);
      ExitCode:=1;
    end;
  end;
end.
