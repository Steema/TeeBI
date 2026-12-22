{$IFDEF TEEPRO}
function TBIChart.TryGeometry(const Data:TDataArray):Boolean;
{$IF CompilerVersion>=27}
var Table,G,LabelField,Field:TDataItem;
    Series:TMapSeries;
    Rows:TList<TInteger>;
    I,J,Row,N:TInteger;
    Name:string;
{$IFEND}
begin
  result:=False;
  {$IF CompilerVersion>=27}
  if not (Options.Mode in [TBIChartMode.Automatic,TBIChartMode.Geographic]) then Exit;
  Table:=Data[0];
  if not Table.AsTable then Table:=Table.Parent;
  if (Table=nil) or ((Data[0]=Table) and (Data.Count<>1)) then Exit;
  if (Data[0]<>Table) and (Data.Count<>Table.Items.Count) then Exit;
  for Field in Data do
    if (Field<>Table) and (Field.Parent<>Table) then Exit;

  G:=TBIAnalyzer.Geometry(Table);
  if (G=nil) or ((Data[0]<>Table) and (Data.IndexOf(G)<0)) then Exit;
  LabelField:=nil;
  for Name in ['Name','NOM','NOMCOMAR','areaname','CITY_NAME','STATE_NAME','FeatureID'] do
  begin
    LabelField:=Table.Items.Find(Name);
    if LabelField<>nil then Break;
  end;

  if LabelField<>nil then LabelField.Load;
  // A geometry layer cannot reuse a built-in world series.
  RealMode:=TBIChartMode.XY;
  Clear;
  Series:=TMapSeries.Create(Chart);
  Chart.AddSeries(Series);
  Series.Pointer.SizeUnits:=TPointerSizeUnits.suPixels;
  Series.Pointer.SizeFloat:=3;
  Series.Pointer.Brush.Color:={$IFDEF FMX}$FF2563AD{$ELSE}$AD6325{$ENDIF};
  Rows:=StartRows(Series);
  if Index=nil then N:=G.Count else N:=Length(Index);
  Series.BeginUpdate;
  try
    for I:=0 to N-1 do
    begin
      if Index=nil then Row:=I else Row:=Index[I];
      if G.Missing[Row] then Continue;
      J:=Series.Count;
      TTeeGeoJSONSource.LoadFromText(Series,G.TextData[Row]);
      while J<Series.Count do
      begin
        if Series.Shapes[J].Points.Count=1 then
          Series.ValueColor[J]:=Series.Pointer.Brush.Color;
        if Rows<>nil then Rows.Add(Row);
        if (LabelField<>nil) and not LabelField.Missing[Row] then
          Series.Labels[J]:=LabelField.DataToString(Row);
        Inc(J);
      end;
    end;
  finally
    Series.EndUpdate;
  end;
  result:=Series.Count>0;
  if not result then
  begin
    Series.Free;
    Exit;
  end;
  RealMode:=TBIChartMode.Geographic;
  Chart.View3D:=False;
  Chart.ShowHideAxesWalls(False);
  Chart.Legend.Visible:=Options.Legend=TBIChartLegend.Show;
  {$IFEND}
end;
{$ENDIF}

procedure ApplyPointColor(const Series:TChartSeries; const Colors:TDataItem;
                          const Row:TInteger; const Point:Integer);
var Value:Double;
begin
  if (Colors=nil) or (Point<0) or Colors.Missing[Row] then Exit;
  Value:=Colors.NumberAt(Row);
  if (Value>=0) and (Value<=$FFFFFF) then
     Series.ValueColor[Point]:=Round(Value){$IFDEF FMX} or $FF000000{$ENDIF};
end;

procedure TBIChartOptions.ApplyAutoLegend;
const MaxItems=100;
var Series:TChartSeries;
begin
  if (FLegend<>TBIChartLegend.Automatic) or not IChart.Chart.Legend.Visible then Exit;

  for Series in IChart.Chart.SeriesList do
      if Series.Active and Series.CanShowInLegend and (Series.Count>MaxItems) and
         (Series.CountLegendItems>MaxItems) then
      begin
        // Palette series can describe many points with just a few entries.
        IChart.Chart.Legend.Hide;
        Exit;
      end;
end;

// Only style ordinary bars and points. Other series own their color semantics.
procedure TBIChartOptions.ApplyAutoColors(const Axis:TDataItem);

  function Temporal(const Field:TDataItem):Boolean;
  begin
    result:=(Field<>nil) and ((Field.Kind=dkDateTime) or IsDatePart(Field));
  end;

var Series:TChartSeries;
    Bars:Boolean;
begin
  if (IChart.Chart.SeriesCount<>1) or (FItems.Group<>nil) or (FItems.Colors<>nil) then
     Exit;

  Series:=IChart.Chart[0];
  Bars:=(Series.ClassType=TBarSeries) or (Series.ClassType=THorizBarSeries);

  if not Bars then
  begin
    if Series.ClassType<>TPointSeries then Exit;
    // Enabling ColorEachPoint resets Pointer.Color in TeeChart.
    if TPointSeries(Series).Pointer.Color<>clTeeColor then Exit;
    if not HasLabels(Series) then Exit;
  end;

  if not (Temporal(Axis) or Temporal(FItems.X) or Temporal(FItems.Text) or
          Series.NotMandatoryValueList.DateTime) then
     Series.ColorEachPoint:=True;
end;

// Input is a flat summary with one row per (axis, series) intersection.
// Preserve the original summary row even when TeeChart needs null placeholders.
procedure TBIChart.FillBySeries(const Axis,Split,Measure:TDataItem);
var Rows:array of array of TInteger;
    X,S:TNativeInteger;
    I,R:TInteger;
    Values:TList<TInteger>;
    Series:TChartSeries;
    LabelText:string;
begin
  Options.Items.Clear;
  Clear;
  if Axis.Count=0 then Exit;
  Axis.Stats;
  Split.Stats;
  if (Axis.DataMap=nil) or (Split.DataMap=nil) then Exit;

  SetLength(Rows,Split.DataMap.Count,Axis.DataMap.Count);
  for I:=0 to Axis.Count-1 do
    if not Axis.Missing[I] and not Split.Missing[I] and
       Axis.FindInMap(I,X) and Split.FindInMap(I,S) then
    begin
      if Rows[S,X]<>0 then raise EArgumentException.Create('Duplicate series intersection');
      Rows[S,X]:=I+1;
    end;

  for S:=0 to High(Rows) do
  begin
    Series:=Chart.NewSeries(Options.Series2D);
    Chart.SetAxesTitles(Series,Axis.Name,Measure.Name);
    Series.Title:=Split.DataMap.AsString(S);
    Values:=StartRows(Series);
    Series.BeginUpdate;
    try
      for X:=0 to High(Rows[S]) do
      begin
        R:=Rows[S,X]-1;
        if R<0 then LabelText:=Axis.DataMap.AsString(X)
        else LabelText:=Axis.DataToString(R);
        if (R<0) or Measure.Missing[R] then
        begin
          Series.AddNull(LabelText);
          R:=-1;
        end
        else Series.Add(Measure.NumberAt(R),LabelText);
        if Values<>nil then Values.Add(R);
      end;
    finally
      Series.EndUpdate;
    end;
  end;
  Options.Finish;
end;

{$IFDEF TEEPRO}
procedure TBIChart.FillGridXYZ(const X,Y,Z:TDataItem; const SeriesClass:TChartSeriesClass);
var Rows:TList<TInteger>;
    I:TInteger;
    Previous:TChartSeriesClass;
begin
  if (Z.Count<>X.Count) or not TBIAnalyzer.FormsGrid(X,Y) then
    raise EArgumentException.Create('Expected a complete coordinate grid');
  Options.Items.Clear;
  Clear;
  Previous:=Chart.Series3D;
  try
    Chart.Series3D:=SeriesClass;
    TThreeDChart.CreateXYZ(Chart,X,Y,Z,nil,True);
  finally
    Chart.Series3D:=Previous;
  end;
  Rows:=StartRows(Chart[0]);
  if Rows<>nil then
    for I:=0 to X.Count-1 do Rows.Add(I);
end;
{$ENDIF}
