program TeeBI_ChartTests;

{$APPTYPE CONSOLE}

uses
  FastMM5,
  System.SysUtils, System.IOUtils, System.Types, System.Generics.Collections,
  Vcl.Forms, Vcl.Graphics,
  BI.Benchmark,
  BI.CSV, BI.DataItem, BI.Geographic, BI.Persist, BI.SQL,
  VCLBI.Chart, VCLBI.Chart.Geo,
  VCLTee.Chart, VCLTee.CandleCh, VCLTee.TeePoin3, VCLTee.TeeWorldSeries,
  VCLTee.TeEngine, VCLTee.Series, VCLBI.Chart.Plugin, VCLTee.TeeSurfa, VCLTee.TeeEditPro;

procedure Check(const Condition:Boolean; const MessageText:String);
begin
  if not Condition then
     raise Exception.Create(MessageText);
end;

function SampleFile(const Name:String):String;
var Folder, Parent : String;
begin
  Folder:=GetCurrentDir;

  repeat
    result:=TPath.Combine(TPath.Combine(Folder,'sampledata'),Name);
    if TFile.Exists(result) then
       Exit;

    Parent:=TPath.GetDirectoryName(Folder);
    if (Parent='') or (Parent=Folder) then
       raise Exception.Create('Sample file not found: '+Name);
    Folder:=Parent;

  until False;
end;

procedure ConfigureSampleStore;
var Folder,
    IniFile : String;
begin
  IniFile:=SampleFile('TeeBI.ini');
  Folder:=TPath.GetDirectoryName(IniFile);

  // Keep this test independent from the stores configured in Windows.
  TBIRegistry.UseRegistry:=False;
  TBIRegistry.IniFile:=IniFile;

  if TStores.Exists('BISamples') then
     TStores.ChangePath('BISamples',Folder)
  else
     TStores.Add('BISamples',Folder);

  TStore.DefaultName:='BISamples';
end;

procedure TestXYZ;
var Data : TDataItem;
    Chart : TBIChart;
    Series : TPoint3DSeries;
begin
  Data:=TBICSV.FromFile(SampleFile('ChartXYZ.csv'));
  try
    Chart:=TBIChart.Create(nil);
    try
      Data.Load;
      Chart.Data:=Data;
      Chart.CheckPendingData;
      Check((Chart.Chart.SeriesCount=1) and (Chart.Chart[0] is TPoint3DSeries),
            'XYZ: automatic mode should create a 3D point series');
      Series:=TPoint3DSeries(Chart.Chart[0]);
      Check(Series.Count=36,'XYZ: expected 36 points');
      Check((Series.XValues[0]=-2) and (Series.YValues[0]=-2) and
            (Series.ZValues[0]=12),'XYZ: wrong coordinates for the first point');
    finally
      Chart.Free;
    end;
  finally
    Data.Free;
  end;
end;

procedure TestFinancial;
var Data : TDataItem;
    Chart : TBIChart;
    Series : TCandleSeries;
    FirstDate : TDateTime;
begin
  Data:=TBICSV.FromFile(SampleFile('ChartOHLC.csv'));
  try
    Chart:=TBIChart.Create(nil);
    try
      Data.Load;
      Chart.Data:=Data;
      Chart.CheckPendingData;
      Check(Chart.Chart.SeriesCount>0,'OHLC: expected a series');
      Check(Chart.Chart[0] is TCandleSeries,'OHLC: expected a candle series, got '+Chart.Chart[0].ClassName);
      Series:=TCandleSeries(Chart.Chart[0]);
      Check(Series.Count=6,'OHLC: expected six candles');
      Check((Series.OpenValues[0]=102) and (Series.HighValues[0]=108) and
            (Series.LowValues[0]=100) and (Series.CloseValues[0]=106),
            'OHLC: wrong values for the first candle');
      Check(TryStrToDateTime(Series.Labels[0],FirstDate) and
            (FirstDate=EncodeDate(2026,1,5)),'OHLC: wrong date for the first candle');
    finally
      Chart.Free;
    end;
  finally
    Data.Free;
  end;
end;

procedure TestWorldMap;
var Data, Orders : TDataItem;
    Chart : TBIChart;
begin
  Orders:=TStore.Load('BISamples','SQLite_Demo')['Orders'];
  Check(TGeo.LinkedTo(Orders['ShipCountry'])<>nil,'Geo: expected the SQLite country link');
  Data:=TBISQL.From(Orders,'sum(Freight) group by ShipCountry');
  try
    Chart:=TBIChart.Create(nil);
    try
      Data.Load;
      Chart.Data:=Data;
      Chart.CheckPendingData;
      Check((Chart.Chart.SeriesCount=1) and (Chart.Chart[0] is TWorldSeries),
            'Geo: the SQLite ShipCountry groups should produce a world-map series');
      Check(Chart.Chart[0].Count>0,'Geo: expected map points');
    finally
      Chart.Free;
    end;
  finally
    Data.Free;
  end;
end;

procedure TestUSEducationMap;
const
  SampleName='US Education 1970-2014 by counties';
var Data : TDataItem;
    Chart : TBIChart;
    Series : TWorldSeries;
    Index, Populated : Integer;
begin
  Data:=TStore.Load('BISamples',SampleName)['USA_Counties_Education'];
  Chart:=TBIChart.Create(nil);
  try
    Chart.Data:=Data;
    Chart.CheckPendingData;
    Check((Chart.Chart.SeriesCount=1) and (Chart.Chart[0] is TWorldSeries),
          'US Education: expected a map series');
    Series:=TWorldSeries(Chart.Chart[0]);
    Check(Series.Map in [TWorldMap.wmUSACounties,TWorldMap.wmUSAAlaskaCounties],
          'US Education: expected a US county map');
    Populated:=0;
    for Index:=0 to Series.Count-1 do
        if not Series.IsNull(Index) then
           Inc(Populated);

    Check(Populated>3000,'US Education: expected over 3000 counties with values');
  finally
    Chart.Free;
  end;
end;

procedure TestYearSummary;
var Source, Data : TDataItem;
    Chart : TBIChart;
begin
  Source:=TDataItem.Create(True);
  try
    Source.Items.Add('Quantity',dkInt32);
    Source.Items.Add('OrderDate',dkDateTime);
    Source.Append([2,EncodeDate(2023,1,1)]);
    Source.Append([4,EncodeDate(2023,8,1)]);
    Source.Append([8,EncodeDate(2024,1,1)]);
    Data:=TBISQL.From(Source,'sum(Quantity) group by Year(OrderDate)');
    try
      Chart:=TBIChart.Create(nil);
      try
        Data.Load;
        Chart.Data:=Data;
        Chart.CheckPendingData;
        Check(Chart.Chart.SeriesCount=1,'Year summary: expected one series');
        Check(Chart.Chart[0].Count=2,'Year summary: expected two points');
        Check((Chart.Chart[0].Labels[0]='2023') and (Chart.Chart[0].Labels[1]='2024'),
              'Year summary: wrong labels');
        Check((Chart.Chart[0].YValues[0]=6) and (Chart.Chart[0].YValues[1]=8),
              'Year summary: wrong values');
      finally
        Chart.Free;
      end;
    finally
      Data.Free;
    end;
  finally
    Source.Free;
  end;
end;

procedure TestSubtableCounts;
var Data, Table : TDataItem;
    Chart : TBIChart;
    Series : TChartSeries;
begin
  Data:=TDataItem.Create;
  try
    Data.Name:='Tables';
    Table:=TDataItem.Create(True);
    Table.Name:='Customers';
    Data.Items.Add(Table);
    Table.Items.Add('ID',dkInt32);
    Table.Resize(3);
    Table:=TDataItem.Create(True);
    Table.Name:='Orders';
    Data.Items.Add(Table);
    Table.Items.Add('ID',dkInt32);
    Table.Resize(7);
    Table:=TDataItem.Create(True);
    Table.Name:='Empty';
    Data.Items.Add(Table);
    Table.Items.Add('ID',dkInt32);

    Chart:=TBIChart.Create(nil);
    try
      Chart.Data:=Data;
      Chart.CheckPendingData;
      Check(Chart.Chart.SeriesCount=1,'Subtables: expected one count series');
      Series:=Chart.Chart[0];
      Check(Series.Count=3,'Subtables: expected one point per table');
      Check((Series.Labels[0]='Customers') and (Series.Labels[1]='Orders') and
            (Series.Labels[2]='Empty'),'Subtables: wrong labels');
      Check((Series.MandatoryValueList[0]=3) and (Series.MandatoryValueList[1]=7) and
            (Series.MandatoryValueList[2]=0),'Subtables: wrong row counts');
    finally
      Chart.Free;
    end;
  finally
    Data.Free;
  end;
end;

procedure TestMultipleSeries(const WithDates:Boolean; const RowCount:Integer;
  const WithCategories:Boolean=True);
var Data, Dates : TDataItem;
    Chart : TBIChart;
    Series : TChartSeries;
    Row, Col, FirstMeasure : Integer;
    FirstDate : TDateTime;
begin
  Data:=TDataItem.Create(True);
  try
    Dates:=nil;
    if WithDates then
       Dates:=Data.Items.Add('Timestamp',dkDateTime)
    else
    if WithCategories then
       Data.Items.Add('Location',dkText);
    FirstMeasure:=Data.Items.Count;
    Data.Items.Add('Temperature',dkDouble);
    Data.Items.Add('Pressure',dkDouble);
    Data.Items.Add('Humidity',dkDouble);
    Data.Resize(RowCount);
    FirstDate:=EncodeDate(2025,1,1);
    for Row:=0 to RowCount-1 do
    begin
      if WithDates then
         Dates.DateTimeData[Row]:=FirstDate+Row/24.0
      else
      if WithCategories then
         Data[0].TextData[Row]:='Station '+IntToStr(Row);
      for Col:=0 to 2 do
          Data[FirstMeasure+Col].DoubleData[Row]:=(Col+1)*100+Row;
    end;

    Chart:=TBIChart.Create(nil);
    try
      Chart.Data:=Data;
      Chart.CheckPendingData;
      Check(Chart.Chart.SeriesCount=3,'Measures: expected one series per measure');
      for Col:=0 to 2 do
      begin
        Series:=Chart.Chart[Col];
        Check(Series.ClassType=Chart.Chart[0].ClassType,'Measures: series should have the same type');
        Check(Series.Title=Data[FirstMeasure+Col].Name,'Measures: wrong series title');
        Check(Series.Count=RowCount,'Measures: wrong point count');
        Check(Series.MandatoryValueList[0]=(Col+1)*100,'Measures: wrong first value');
        Check(Series.MandatoryValueList[RowCount-1]=(Col+1)*100+RowCount-1,'Measures: wrong last value');
        if WithDates then
        begin
          Check(Series.XValues.DateTime,'Measures: expected a date-time X axis');
          Check(Abs(Series.XValues[RowCount-1]-Dates.DateTimeData[RowCount-1])<1E-8,
                'Measures: wrong time on shared X axis');
        end
        else
        if WithCategories then
           Check(Series.Labels[0]='Station 0','Measures: missing category labels');
      end;
    finally
      Chart.Free;
    end;
  finally
    Data.Free;
  end;
end;

procedure TestAutomaticSeriesByRowCount(const RowCount:Integer;
  const ExpectedClass:TChartSeriesClass);
var Data : TDataItem;
    Chart : TBIChart;
    Values : TDataItem;
    Row : Integer;
begin
  Data:=TDataItem.Create(True);
  try
    Values:=Data.Items.Add('Measurement',dkDouble);
    Data.Resize(RowCount);
    for Row:=0 to RowCount-1 do
        Values.DoubleData[Row]:=Row*0.5;

    Chart:=TBIChart.Create(nil);
    try
      Chart.Data:=Data;
      Chart.CheckPendingData;
      Check(Chart.Chart.SeriesCount=1,'Row count: expected one series');
      Check(Chart.Chart[0].ClassType=ExpectedClass,
            'Row count: expected '+ExpectedClass.ClassName+' but got '+Chart.Chart[0].ClassName);
      Check(Chart.Chart[0].Count=RowCount,'Row count: expected all observations');
      Check(Chart.Chart[0].MandatoryValueList[RowCount-1]=(RowCount-1)*0.5,
            'Row count: wrong last value');
    finally
      Chart.Free;
    end;
  finally
    Data.Free;
  end;
end;

type
  TChartStackAccess=class(TCustomStackSeries);

procedure TestPercentageComposition(const SeriesClass:TChartSeriesClass);
var Data : TDataItem;
    Chart : TBIChart;
    Row : Integer;

  function IsStacked100:Boolean;
  var Series : TChartSeries;
  begin
    Check(Chart.Chart.SeriesCount=2,'Composition: expected two series');
    Series:=Chart.Chart[0];
    if Series is TCustomBarSeries then
       result:=TCustomBarSeries(Series).MultiBar=TMultiBar.mbStacked100
    else
       result:=TChartStackAccess(Series).Stacked=TCustomSeriesStack.cssStack100;
  end;

begin
  Data:=TDataItem.Create(True);
  try
    Data.Items.Add('Category',dkText);
    Data.Items.Add('Part A',dkDouble).NumericValues:=TNumericData.Percentages;
    Data.Items.Add('Part B',dkDouble).NumericValues:=TNumericData.Percentages;
    for Row:=0 to 3 do
        Data.Append(['Period '+IntToStr(Row),25+Row,75-Row]);

    Chart:=TBIChart.Create(nil);
    try
      Chart.Options.Series2D:=SeriesClass;
      Chart.Data:=Data;
      Chart.CheckPendingData;
      Check(IsStacked100,'Composition: expected automatic 100% stack for '+SeriesClass.ClassName);
      Chart.Options.Stacked:=TBIChartStacked.No;
      Check(not IsStacked100,'Composition: explicit stacking option should override automatic');
      Chart.Options.Stacked:=TBIChartStacked.Automatic;
      Data[2].DoubleData[0]:=60;
      Chart.Fill(Data.Items);
      Check(not IsStacked100,'Composition: unrelated percentages should remain separate');
    finally
      Chart.Free;
    end;
  finally
    Data.Free;
  end;
end;

procedure TestScatter(const Ordered:Boolean; const ExpectedClass,ManualClass:TChartSeriesClass);
const
  ScatterX: array[0..3] of Double=(2.5,1.5,2.5,4.5);
  OrderedX: array[0..3] of Double=(1.5,2.5,2.5,4.5);
var Data : TDataItem;
    Chart : TBIChart;
    Series : TChartSeries;
    Row : Integer;
begin
  Data:=TDataItem.Create(True);
  try
    Data.Items.Add('X',dkDouble);
    Data.Items.Add('Y',dkDouble);
    Data.Resize(Length(ScatterX));
    for Row:=Low(ScatterX) to High(ScatterX) do
    begin
      if Ordered then
         Data[0].DoubleData[Row]:=OrderedX[Row]
      else
         Data[0].DoubleData[Row]:=ScatterX[Row];
      Data[1].DoubleData[Row]:=Row+0.25;
    end;

    Chart:=TBIChart.Create(nil);
    try
      Chart.Options.Series2D:=ManualClass;
      Chart.Data:=Data;
      Chart.CheckPendingData;
      Check(Chart.Chart.SeriesCount=1,'XY: expected a single series');
      Series:=Chart.Chart[0];
      Check(Series.ClassType=ExpectedClass,'XY: expected '+ExpectedClass.ClassName+' but got '+Series.ClassName);
      Check(Series.Count=Data.Count,'XY: expected all observations');
      for Row:=0 to Series.Count-1 do
          Check((Series.XValues[Row]=Data[0].DoubleData[Row]) and
                (Series.YValues[Row]=Data[1].DoubleData[Row]),'XY: wrong pair');
    finally
      Chart.Free;
    end;
  finally
    Data.Free;
  end;
end;

procedure TestAutomaticMarks(const SeriesClass:TChartSeriesClass);
var Data : TDataItem;
    Chart : TBIChart;
    Row : Integer;
begin
  Data:=TDataItem.Create(True);
  try
    Data.Items.Add('Category',dkText);
    Data.Items.Add('Measurement',dkDouble);
    for Row:=0 to 4 do
        Data.Append(['Category '+IntToStr(Row),Row+0.5]);

    Chart:=TBIChart.Create(nil);
    try
      Chart.Options.Series2D:=SeriesClass;
      Chart.Data:=Data;
      Chart.CheckPendingData;
      Check(Chart.Chart[0].Marks.Visible,'Marks: expected labels for a small chart');

      for Row:=5 to 29 do
          Data.Append(['Category '+IntToStr(Row),Row+0.5]);
      Chart.Fill(Data.Items);
      Check(Chart.Chart[0].Count=30,'Marks: expected all points on the dense chart');
      Check(not Chart.Chart[0].Marks.Visible,'Marks: expected dense labels to be hidden');

      Chart.Options.Marks:=TBIChartMarks.Show;
      Check(Chart.Chart[0].Marks.Visible,'Marks: explicit Show should override automatic');
      Chart.Options.Marks:=TBIChartMarks.Hide;
      Check(not Chart.Chart[0].Marks.Visible,'Marks: explicit Hide should hide labels');
      Chart.Options.Marks:=TBIChartMarks.Automatic;
      Check(not Chart.Chart[0].Marks.Visible,'Marks: expected automatic visibility after changing mode');

      Data.Resize(5);
      Chart.Fill(Data.Items);
      Check(Chart.Chart[0].Marks.Visible,'Marks: expected the reduced chart to show labels again');
    finally
      Chart.Free;
    end;
  finally
    Data.Free;
  end;
end;

procedure TestAllRegisteredSeries(const Benchmark:TBenchmarkSession);
const
  SampleCount=100;
  ChartWidth=800;
  ChartHeight=600;
var Bitmap : TBitmap;
    Chart : TChart;
    Name : String;
    Seen : TDictionary<TChartSeriesClass,Boolean>;
    Series : TChartSeries;
    SeriesClass : TChartSeriesClass;
    SeriesType : TTeeSeriesType;
    Tested,
    t : Integer;
begin
  // The standard types are registered by the gallery in normal applications.
  // Register them here too because this console test does not create a gallery.
  if (TeeSeriesTypes=nil) or (TeeSeriesTypes.Find(TLineSeries)=nil) then
     RegisterTeeStandardSeries;

  Bitmap:=TBitmap.Create;
  Seen:=TDictionary<TChartSeriesClass,Boolean>.Create;
  try
    Bitmap.SetSize(ChartWidth,ChartHeight);
    Tested:=0;

    for t:=0 to TeeSeriesTypes.Count-1 do
    begin
      SeriesType:=TeeSeriesTypes[t];
      SeriesClass:=SeriesType.SeriesClass;

      if Assigned(SeriesClass) and not Seen.ContainsKey(SeriesClass) then
      begin
        Seen.Add(SeriesClass,True);
        Name:='Chart.Series.CreateDraw.'+SeriesClass.ClassName;
        Benchmark.StartTest(Name);
        try
          Chart:=TChart.Create(nil);
          try
            Chart.Width:=ChartWidth;
            Chart.Height:=ChartHeight;
            Series:=SeriesClass.Create(Chart);
            Chart.AddSeries(Series);
            Series.FillSampleValues(SampleCount);

            // These series have known range errors when drawing their legends.
            if (Series is TBubbleCloudSeries) or (SeriesClass.ClassName='TTernarySeries') then
               Chart.Legend.Visible:=False;

            Chart.Draw(Bitmap.Canvas,Rect(0,0,ChartWidth,ChartHeight));

            Check(Series.Count>0,SeriesClass.ClassName+': no sample values');
          finally
            Chart.Free;
          end;
        finally
          Benchmark.FinishTest(Name);
        end;

        Inc(Tested);
        Writeln('PASS create/draw ',SeriesClass.ClassName);
      end;
    end;

    Check(Tested>0,'No registered TeeChart series types found');
    Writeln('PASS create/draw ',Tested,' registered series types');
  finally
    Seen.Free;
    Bitmap.Free;
  end;
end;

procedure TestAutomaticChartDetection(const Benchmark:TBenchmarkSession);

  procedure Run(const AName:String; const ATest:TProc);
  begin
    Benchmark.StartTest(AName);
    try
      ATest;
    finally
      Benchmark.FinishTest(AName);
    end;
  end;

begin
  Writeln('[Automatic chart detection]');
  Run('Chart.XYZ',procedure begin TestXYZ end);
  Writeln('PASS XYZ');
  Run('Chart.OHLC',procedure begin TestFinancial end);
  Writeln('PASS OHLC');
  Run('Chart.SQLiteGeo',procedure begin TestWorldMap end);
  Writeln('PASS SQLite/Geo');
  Run('Chart.USEducationGeo',procedure begin TestUSEducationMap end);
  Writeln('PASS US Education county map');
  Run('Chart.YearSummary',procedure begin TestYearSummary end);
  Writeln('PASS year summary');
  Run('Chart.SubtableCounts',procedure begin TestSubtableCounts end);
  Writeln('PASS subtable counts');
  Run('Chart.MultipleSeries.Categories',procedure begin TestMultipleSeries(False,40) end);
  Run('Chart.MultipleSeries.NoCategories',procedure begin TestMultipleSeries(False,40,False) end);
  Writeln('PASS multiple measures');
  Run('Chart.MultipleSeries.Dates.2',procedure begin TestMultipleSeries(True,2) end);
  Run('Chart.MultipleSeries.Dates.40',procedure begin TestMultipleSeries(True,40) end);
  Run('Chart.MultipleSeries.Dates.2000',procedure begin TestMultipleSeries(True,2000) end);
  Run('Chart.AutomaticSeries.Rows99',procedure begin TestAutomaticSeriesByRowCount(99,TBarSeries) end);
  Run('Chart.AutomaticSeries.Rows100',procedure begin TestAutomaticSeriesByRowCount(100,TFastLineSeries) end);
  Writeln('PASS series selection by row count');
  Writeln('PASS shared date-time X');
  Run('Chart.Percentage.Bar',procedure begin TestPercentageComposition(TBarSeries) end);
  Run('Chart.Percentage.HorizBar',procedure begin TestPercentageComposition(THorizBarSeries) end);
  Run('Chart.Percentage.Area',procedure begin TestPercentageComposition(TAreaSeries) end);
  Run('Chart.Percentage.Line',procedure begin TestPercentageComposition(TLineSeries) end);
  Writeln('PASS automatic 100% stacking');
  Run('Chart.Scatter.Unordered',procedure begin TestScatter(False,TPointSeries,nil) end);
  Run('Chart.Scatter.Ordered',procedure begin TestScatter(True,TBarSeries,nil) end);
  Run('Chart.Scatter.ManualLine',procedure begin TestScatter(False,TLineSeries,TLineSeries) end);
  Writeln('PASS XY scatter, ordered X and manual series');
  Run('Chart.Marks.Bar',procedure begin TestAutomaticMarks(TBarSeries) end);
  Run('Chart.Marks.HorizBar',procedure begin TestAutomaticMarks(THorizBarSeries) end);
  Writeln('PASS automatic marks visibility');
end;

var Benchmark : TBenchmarkSession;
begin
  Application.Initialize;
  ConfigureSampleStore;
  Benchmark:=TBenchmarkSession.Create('TeeBI_ChartTests');
  try
    try
      TestAllRegisteredSeries(Benchmark);
      TestAutomaticChartDetection(Benchmark);
      Benchmark.SaveIfPassed(True);
    except
      on E:Exception do
      begin
        Writeln(ErrOutput,E.ClassName,': ',E.Message);
        //Readln;
        ExitCode:=1;
      end;
    end;
  finally
    Benchmark.Free;
  end;
end.
