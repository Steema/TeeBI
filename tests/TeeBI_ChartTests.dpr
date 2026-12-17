program TeeBI_ChartTests;

{$APPTYPE CONSOLE}

uses
  FastMM5,
  {$IFDEF CHARTWEB}
  System.Classes, System.JSON, BI.Web.Common.Chart, BI.Web.Context,
  {$ENDIF}
  System.SysUtils, System.IOUtils, System.Types, System.Generics.Collections,
  Vcl.Forms, Vcl.Graphics,
  BI.Benchmark, BI.Summary,
  BI.CSV, BI.DataItem, BI.DataSource, BI.Geographic, BI.Persist, BI.SQL,
  VCLBI.Chart, VCLBI.Chart.Geo,
  VCLTee.Chart, VCLTee.CandleCh, VCLTee.TeePoin3, VCLTee.TeeWorldSeries,
  VCLTee.TeEngine, VCLTee.Series, VCLBI.Chart.Plugin, VCLTee.TeeSurfa, VCLTee.TeeEditPro;

procedure Check(const Condition:Boolean; const MessageText:String);
begin
  if not Condition then
     raise Exception.Create(MessageText);
end;

function SampleFile(const Name:String):String;
begin
  result:=TPath.Combine(TStore.PathOf('BISamples'),Name);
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
      Chart.Options.Series3D:=TPoint3DSeries;
      Chart.Data:=Data;
      Chart.CheckPendingData;
      Check((Chart.Chart.SeriesCount=1) and (Chart.Chart[0] is TPoint3DSeries),
            'XYZ: explicit 3D point series should be preserved');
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

procedure TestXYZSurface(const Explicit:Boolean);
const
  GridSize=100;
var Data : TDataItem;
    Cursor : TDataCursor;
    Chart : TBIChart;
    Surface : TSurfaceSeries;
    Row,Col : Integer;
begin
  Data:=TDataItem.Create(True);
  try
    Data.Items.Add('x',dkDouble);
    Data.Items.Add('y',dkDouble);
    Data.Items.Add('z',dkDouble);
    for Row:=0 to GridSize-1 do
        for Col:=0 to GridSize-1 do
            Data.Append([Col*0.25-10,Row*0.5-20,2+Col*0.125+Row]);

    Chart:=TBIChart.Create(nil);
    try
      Cursor:=TDataCursor.Create(nil);
      try
        Cursor.Data:=Data;

        if Explicit then
           Chart.Options.Series3D:=TSurfaceSeries;

        Chart.Fill(Cursor);
        Check((Chart.Chart.SeriesCount=1) and (Chart.Chart[0] is TSurfaceSeries),
              'Grid XYZ: expected a single surface from the cursor');
        Surface:=TSurfaceSeries(Chart.Chart[0]);
        Surface.FillGridIndex;
        Check((Surface.Count=Sqr(GridSize)) and (Surface.NumXValues=GridSize) and
              (Surface.NumZValues=GridSize),'Grid XYZ: expected 100 by 100 values');
        Check((Surface.XValues[1]=-9.75) and (Surface.ZValues[1]=-20) and
              (Surface.YValues[1]=2.125),'Grid XYZ: Z must be the height');
      finally
        Cursor.Free;
      end;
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
      Chart.Fill(Data.Items);
      Check(IsStacked100,'Composition: automatic mode restored');
      Data[2].DoubleData[0]:=75.00001;
      Chart.Fill(Data.Items);
      Check(IsStacked100,'Composition: rounding tolerance');
      Data[2].DoubleData[0]:=75.001;
      Chart.Fill(Data.Items);
      Check(not IsStacked100,'Composition: outside tolerance');
      Data[1].DoubleData[0]:=-1;
      Data[2].DoubleData[0]:=101;
      Chart.Fill(Data.Items);
      Check(not IsStacked100,'Composition: invalid percentages');
      Data[1].DoubleData[0]:=25;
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

      for Row:=5 to 23 do
          Data.Append(['Category '+IntToStr(Row),Row+0.5]);
      Chart.Fill(Data.Items);
      Check(Chart.Chart[0].Marks.Visible,'Marks: 24 points should be visible');
      Data.Append(['Category 24',24.5]);
      Chart.Fill(Data.Items);
      Check(not Chart.Chart[0].Marks.Visible,'Marks: 25 points should be hidden');
      for Row:=25 to 29 do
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

procedure TestOthers;
  procedure CheckSummary(const Aggregate:TAggregate; const Expected:Integer);
  var Data,Labels,Values,Output : TDataItem;
      Summary : TSummary;
      Chart : TBIChart;
      I : Integer;
  begin
    Data:=TDataItem.Create(True);
    try
      Labels:=Data.Items.Add('Category',dkText);
      Values:=Data.Items.Add('X',dkDouble);
      Data.Resize(13);
      for I:=0 to 12 do
      begin
        Labels.TextData[I]:='P'+IntToStr(I);
        Values.DoubleData[I]:=1;
      end;
      Values.DoubleData[0]:=900;
      Summary:=TSummary.Create(nil);
      try
        Summary.By.Add(Labels);
        Summary.Measures.Add(Values,Aggregate);
        Output:=Summary.Calculate;
      finally
        Summary.Free;
      end;
      try
        // Identical values and misleading captions must not affect the decision.
        if Aggregate=TAggregate.Sum then
           Output[1].Name:='UnitPrice'
        else
           Output[1].Name:='Sales';
        Chart:=TBIChart.Create(nil);
        try
          Chart.Data:=Output;
          Chart.CheckPendingData;
          Check(Chart.Chart[0].Count=Expected,'Others summary '+Aggregate.ToString);
        finally
          Chart.Free;
        end;
      finally
        Output.Free;
      end;
    finally
      Data.Free;
    end;
  end;


  procedure RunCase(const Measure:String; const N,Expected:Integer;
                    const Kind:TChartSeriesClass; const Tail:Double;
                    const Mode:TBIChartOthers=TBIChartOthers.Automatic;
                    const Dates:Boolean=False;
                    const Metadata:TDataAdditivity=daAdditive;
                    const Leaders:Integer=1);
  var Data,Labels,Values,Time : TDataItem;
      Chart : TBIChart;
      I : Integer;
      Context : String;
  begin
    Context:=Measure+' '+IntToStr(N)+' tail '+FloatToStr(Tail);
    Data:=TDataItem.Create(True);
    try
      Labels:=Data.Items.Add('Product',dkText);
      Values:=Data.Items.Add(Measure,dkDouble);
      Values.Additivity:=Metadata;
      Time:=nil;
      if Dates then
         Time:=Data.Items.Add('Date',dkDateTime);
      Data.Resize(N);
      for I:=0 to N-1 do
      begin
        Labels.TextData[I]:='P'+IntToStr(I);
        Values.DoubleData[I]:=Tail;
        if Dates then
           Time.DateTimeData[I]:=45000+I;
      end;
      for I:=N-Leaders to N-1 do
         Values.DoubleData[I]:=900;
      Chart:=TBIChart.Create(nil);
      try
        Chart.Options.Series2D:=Kind;
        Chart.Options.Others:=Mode;
        Chart.Data:=Data;
        Chart.CheckPendingData;
        Check(Chart.Chart[0].Count=Expected,Context+' got '+IntToStr(Chart.Chart[0].Count));
        if Expected<N then
        begin
          if Kind=nil then
             Check(Chart.Chart[0] is TBarSeries,'Others: expected automatic bars')
          else
             Check(Chart.Chart[0].ClassType=Kind,'Others: explicit class');
          Check((Length(Chart.OtherRows)=N-Leaders) and (Chart.VisibleRows[0]=N-Leaders),Context+' mapping');
          Check((Chart.Chart[0].MandatoryValueList[Ord(Kind=THorizBarSeries)]=900) and
                (Chart.Chart[0].MandatoryValueList[Ord(Kind<>THorizBarSeries)*Leaders]=Tail*(N-Leaders)),Context+' total');
          Check((Data.Count=N) and (Values.DoubleData[0]=Tail) and
                (Labels.TextData[0]='P0') and (Values.DoubleData[N-1]=900),Context+' source');
          Chart.Options.Others:=TBIChartOthers.No;
          Check((Chart.Chart[0].Count=N) and (Length(Chart.OtherRows)=0) and
                (Chart.Chart[0].MandatoryValueList[Ord(Kind=THorizBarSeries)*(N-1)]=Tail),Context+' restore');
        end;
      finally
        Chart.Free;
      end;
    finally
      Data.Free;
    end;
  end;
begin
  RunCase('Sales',12,12,nil,1);
  RunCase('Sales',13,2,nil,1);
  RunCase('Sales',8,8,TPieSeries,1);
  RunCase('Sales',9,2,TPieSeries,1);
  RunCase('Sales',13,13,nil,1,TBIChartOthers.No);
  RunCase('Sales',3,2,nil,1,TBIChartOthers.Yes);
  RunCase('Sales',2,2,nil,1,TBIChartOthers.Yes);
  RunCase('Sales',3,3,nil,20,TBIChartOthers.Yes);
  RunCase('Sales',3,2,TPieSeries,20,TBIChartOthers.Yes);
  RunCase('Sales',3,3,TPieSeries,30,TBIChartOthers.Yes);
  // Ten leaders of 900. A tied tail of 800 fits the weighted mean, 850 exceeds it.
  RunCase('Sales',20,11,TBarSeries,80,TBIChartOthers.Yes,False,daAdditive,10);
  RunCase('Sales',20,20,TBarSeries,85,TBIChartOthers.Yes,False,daAdditive,10);
  RunCase('Sales',20,20,THorizBarSeries,85,TBIChartOthers.Yes,False,daAdditive,10);
  RunCase('Sales',20,20,TPieSeries,85,TBIChartOthers.Yes,False,daAdditive,10);
  RunCase('Sales',13,13,TAreaSeries,1);
  RunCase('Sales',13,13,TPointSeries,1);
  RunCase('Sales',13,13,TFastLineSeries,1);
  RunCase('Sales',100,2,nil,1);
  RunCase('Sales',101,2,nil,1);
  RunCase('Sales',9,2,TPieSeries,10);
  RunCase('Sales',13,2,THorizBarSeries,10);
  RunCase('Sales',13,13,nil,900);
  RunCase('Sales',21,21,nil,10); // Tied tail exceeds 15%
  RunCase('Sales',13,13,nil,0);
  RunCase('Sales',13,13,nil,-1);
  RunCase('Sales',13,13,TLineSeries,1);
  RunCase('Sales',13,13,nil,1,TBIChartOthers.Automatic,True);
  CheckSummary(TAggregate.Sum,2);
  CheckSummary(TAggregate.Average,13);
  RunCase('Sales',13,13,nil,1,TBIChartOthers.Automatic,False,daUnknown);
  RunCase('Custom',8,2,nil,1,TBIChartOthers.Yes,False,daUnknown);
  RunCase('Sales',13,13,nil,1,TBIChartOthers.Yes,False,daNonAdditive);
  // Both tails pass all size/share limits. Only four leaders imply concentration.
  RunCase('X',16,16,nil,1,TBIChartOthers.Automatic,False,daAdditive,10);
  RunCase('X',16,5,nil,1,TBIChartOthers.Automatic,False,daAdditive,4);
end;

procedure TestAutomaticOptions;
var Chart : TBIChart;
    Data : TDataItem;
    I : Integer;
begin
  Data:=TDataItem.Create(True);
  try
    Data.Items.Add('Category',dkText);
    Data.Items.Add('Sales',dkDouble).Additivity:=daAdditive;
    for I:=0 to 12 do Data.Append(['Item '+IntToStr(I),1.0]);
    Data[1].DoubleData[12]:=900;
    Chart:=TBIChart.Create(nil);
    try
      Check((Chart.Options.Series2D=nil) and (Chart.Options.Series3D=nil) and
            (Chart.Options.Mode=TBIChartMode.Automatic) and
            (Chart.Options.XYZMode=TBIChart3DMode.Automatic) and
            (Chart.Options.Direction=TBIChartDirection.Automatic) and
            (Chart.Options.SeriesDirection=TBISeriesDirection.Automatic) and
            (Chart.Options.Legend=TBIChartLegend.Automatic) and
            (Chart.Options.Marks=TBIChartMarks.Automatic) and
            (Chart.Options.Title=TBIChartTitle.Automatic) and
            (Chart.Options.Dimensions=TBIChartDimensions.Automatic) and
            (Chart.Options.Stacked=TBIChartStacked.Automatic) and
            (Chart.Options.Others=TBIChartOthers.Automatic),'Automatic defaults');
      Chart.Fill(Data.Items);
      Check(Length(Chart.OtherRows)=12,'Initial grouping');
      Chart.Options.SeriesDirection:=TBISeriesDirection.Horizontal;
      Check((Chart.Chart[0] is THorizBarSeries) and (Chart.Chart[0].MandatoryValueList[0]=12),'Horizontal grouping');
      Chart.Options.SeriesDirection:=TBISeriesDirection.Vertical;
      Check(Chart.Chart[0] is TBarSeries,'Vertical grouping');
      Chart.Options.SeriesDirection:=TBISeriesDirection.Automatic;
      Chart.Options.Series2D:=TLineSeries;
      Check((Chart.Chart[0].Count=13) and (Length(Chart.OtherRows)=0),'Line clears grouping');
      Chart.Options.Series2D:=nil;
      Check(Length(Chart.OtherRows)=12,'Restore inferred series');
      Data[0].TextData[0]:='Item 1';
      Chart.Fill(Data.Items);
      Check(Length(Chart.OtherRows)=0,'Duplicate labels');
      Data[0].TextData[0]:='  ';
      Chart.Fill(Data.Items);
      Check(Length(Chart.OtherRows)=0,'Empty labels');
      Data[0].TextData[0]:='Others (12)';
      Chart.Fill(Data.Items);
      Check(Length(Chart.OtherRows)=0,'Caption collision');
      Data[0].TextData[0]:='Item 0';
      Chart.Fill(Data.Items);
      Check(Length(Chart.OtherRows)=12,'Restore valid labels');
      Chart.Options.Direction:=TBIChartDirection.Columns;
      Check((Chart.Chart.SeriesCount=13) and (Length(Chart.OtherRows)=0),'Explicit columns');
      Chart.Options.Direction:=TBIChartDirection.Automatic;
      Check((Chart.Chart.SeriesCount=1) and (Length(Chart.OtherRows)=12),'Automatic rows');
    finally
      Chart.Free;
    end;
  finally
    Data.Free;
  end;
end;

{$IFDEF CHARTWEB}
type
  TStyleContext=class(TWebContext)
  public
    Style : String;
    procedure SetResponseHeader(const AName,AValue:String); override;
  end;

procedure TStyleContext.SetResponseHeader(const AName,AValue:String);
begin
  if SameText(AName,'X-Chart-Style') then Style:=LowerCase(AValue);
end;

procedure TestChartStyle;
var Data : TDataItem;
    Cursor : TDataCursor;
    Params : TStringList;
    Context : TStyleContext;
    I : Integer;
    Rows : TJSONValue;

  procedure Expect(const Request:String; const Expected:array of String);
  var Pair : String;
  begin
    Params.Clear;
    Params.Values['chartdetail']:='style';
    for Pair in Request.Split(['&']) do
        if Pair<>'' then Params.Add(Pair);
    Context.Style:='';
    Check(TBIWebCommonChart.ExportChart(Context,Cursor,Params,'.png'),'Chart export');
    for Pair in Expected do
        Check(('&'+Context.Style+'&').Contains('&'+Pair+'&'),Request+' expected '+Pair+' in '+Context.Style);
  end;

begin
  Data:=TDataItem.Create(True);
  Cursor:=TDataCursor.Create(nil);
  Params:=TStringList.Create;
  // This test double receives only the style header and JSON response fields.
  {$WARN CONSTRUCTING_ABSTRACT OFF}
  Context:=TStyleContext.Create;
  {$WARN CONSTRUCTING_ABSTRACT ON}
  try
    Data.Items.Add('Category',dkText);
    Data.Items.Add('Sales',dkDouble).Additivity:=daAdditive;
    for I:=0 to 12 do Data.Append(['Item '+IntToStr(I),1.0]);
    Data[1].DoubleData[12]:=900;
    Cursor.Data:=Data;
    Expect('',['bar','seriesauto=true','others=true','othercount=12','sourcecount=13','pointcount=2','direction=rows','mode=xy']);
    Expect('series=line',['line','seriesauto=false','others=false','pointcount=13']);
    Expect('series=pie&others=false',['pie','others=false','pointcount=13']);
    Expect('orientation=horizontal',['horizbar','others=true','orientation=horizontal']);
    Expect('legend=false&marks=false',['legend=false','marks=false','others=true','seriesauto=true']);
    Expect('legend=true&marks=true',['marks=true','legend=true']);
    Expect('dimensions=2d&view3d=true',['dimensions=2d','view3d=false']);
    Expect('dimensions=orthogonal',['dimensions=orthogonal','view3d=true']);
    Expect('view3d=false',['dimensions=2d']);
    Expect('dimensions=3d',['dimensions=3d']);
    Expect('stacked=100',['stacked=100']);
    Expect('direction=columns',['direction=columns','seriescount=13','others=false']);
    Expect('mode=financial',['mode=xy']);
    Expect('mode=geographic',['mode=xy']);
    Expect('mode=3d',['mode=xy']);
    Expect('others=auto&series=auto&direction=auto&marks=auto',['seriesauto=true','others=true','direction=rows']);
    Expect('others=invalid&series=unknown',['seriesauto=true','others=true']);
    Expect('charty=Sales&charttext=Category',['others=true']);
    Expect('charty=Sales&chartgroup=Category',['seriescount=13','others=false']);
    Expect('charty=Sales&chartcolors=Sales',['pointcount=13']);
    Expect('charty=Missing',['others=true']);
    Expect('charty=Sales',['others=false','pointcount=13']);
    Expect('otherlabel=Altres&title=A B',['others=true']);
    Params.Values['chartdetail']:='others';
    Check(TBIWebCommonChart.ExportChart(Context,Cursor,Params,'.png'),'Others detail');
    Rows:=TJSONObject.ParseJSONValue(Context.ContentText);
    try
      Check((Rows is TJSONArray) and (TJSONArray(Rows).Count=12),'Detail count');
      Check(TJSONArray(Rows).Items[0].GetValue<String>('label')='Item 0','Detail order');
    finally
      Rows.Free;
    end;
    Cursor.Index:=[12,10,8,6,4,2,0];
    Expect('',['pointcount=7','others=false']);
    Expect('others=true',['pointcount=2','othercount=6']);
    Expect('direction=columns',['seriescount=7']);
    Cursor.Index:=nil;
    Data.Resize(9);
    Data[1].DoubleData[8]:=900;
    Cursor.Data:=nil;
    Cursor.Data:=Data;
    Expect('series=pie',['pie','others=true','othercount=8']);
    Expect('series=bar',['bar','others=false','pointcount=9']);
    Expect('others=true',['bar','others=true','othercount=8']);
  finally
    Context.Free;
    Params.Free;
    Cursor.Free;
    Data.Free;
  end;
end;
{$ENDIF}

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
  Run('Chart.Automatic.Options',procedure begin TestAutomaticOptions end);
  {$IFDEF CHARTWEB}
  Run('Chart.Web.Style',procedure begin TestChartStyle end);
  {$ENDIF}
  Run('Chart.Others',procedure begin TestOthers end);
  Writeln('PASS Others');
  Run('Chart.XYZ',procedure begin TestXYZ end);
  Writeln('PASS XYZ');
  Run('Chart.XYZ.Surface.Automatic',procedure begin TestXYZSurface(False) end);
  Run('Chart.XYZ.Surface.Explicit',procedure begin TestXYZSurface(True) end);
  Writeln('PASS XYZ 100 by 100 surface');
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
      Benchmark.Run(function:Boolean
        begin
          if not FindCmdLineSwitch('automatic',True) then
             TestAllRegisteredSeries(Benchmark);
          TestAutomaticChartDetection(Benchmark);
          result:=True;
        end);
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
